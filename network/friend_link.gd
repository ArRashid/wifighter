class_name FriendLink
extends Node
## The connection to one friend: host or join, lobby, matches, leaving. Two devices talk
## directly over ENet (UDP). Knows no scenes; the screens and the fight listen to it.
##
## Channel 0, reliable: small JSON messages, so that even another version gets a clear answer.
## Channel 1, unreliable: packets of NetMatch, and a sign of life in the lobby.

signal changed
signal match_started
## The connection is over; the text says why and is made for the player.
signal ended(reason: String)

enum State { OFF, HOSTING, JOINING, LOBBY, FIGHT }

const CONTROL: int = 0
const QUICK: int = 1
const ALIVE: int = 2
const MAX_MESSAGE: int = 1024
const ALIVE_EVERY: float = 0.25
## A closed connection is served this long, so that the goodbye arrives.
const LINGER: float = 1.0
const REASONS: Dictionary[String, String] = {
	"version": "Different game versions. Install the same WiFighter on both devices.",
	"full": "Two players are already in this fight.",
	"left": "%s has left.",
	"differs": "The two devices saw different fights, so this one was stopped. Please start it again.",
}

static var _shared: FriendLink

var state: State = State.OFF
## 0 is the host and stands on the left, 1 the guest. The same on both devices.
var me: int = 0
var names: Array[String] = ["", ""]
var fighters: Array[StringName] = [Fighters.MODI, Fighters.GANDHI]
var ready_marks: Array[bool] = [false, false]
var token: int = 0
var port: int = 0
var current: NetMatch
## The fight scene is loaded and wants inputs.
var playing: bool = false
## The friend's phone shows another app or is still loading.
var friend_away: bool = false
## Other devices cannot find this host by themselves; address and QR code still work.
var hidden: bool = false
## Why the last connection ended, for a screen that opens later.
var last_reason: String = ""

var _host: ENetConnection
var _friend: ENetPacketPeer
## Connected to the host but not greeted yet -> seconds
var _strangers: Dictionary[ENetPacketPeer, float] = {}
var _lingering: Array[Array] = []
var _responder: LanResponder
var _other_addresses: PackedStringArray = []
var _count: int = 0
var _silence: float = 0.0
var _joining_for: float = 0.0
var _alive_clock: float = 0.0
var _sent: bool = false


## The one the game uses; it outlives every scene.
static func shared(tree: SceneTree) -> FriendLink:
	if not is_instance_valid(_shared):
		_shared = FriendLink.new()
		_shared.name = "FriendLink"
		tree.root.add_child.call_deferred(_shared)
	return _shared


func _process(delta: float) -> void:
	poll()
	_serve_lingering(delta)
	# A phone that was away must not blame the friend for its own pause.
	_watch_time(minf(delta, 0.1 * maxf(1.0, Engine.time_scale)))


func _physics_process(_delta: float) -> void:
	if current != null and playing and not _sent:
		send_inputs()
	_sent = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		if _friend != null:
			_tell(_friend, {t = "away", on = what == NOTIFICATION_APPLICATION_PAUSED})
			_host.flush()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_close_now()


# --- Connection -------------------------------------------------------------

func is_host() -> bool:
	return me == 0 and state in [State.HOSTING, State.LOBBY, State.FIGHT]


func friend_name() -> String:
	return names[1 - me]


## Milliseconds to the friend and back.
func ping() -> int:
	return 0 if _friend == null else int(_friend.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


## Lost packets, 0 to 1.
func loss() -> float:
	return 0.0 if _friend == null else _friend.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / 65536.0


func host_fight(player_name: String, on_port: int = NetConfig.GAME_PORT,
		discovery_port: int = NetConfig.DISCOVERY_PORT) -> Error:
	leave()
	_drop_lingering()
	_host = ENetConnection.new()
	var error: Error = _host.create_host_bound("*", on_port, 6, 2)
	if error != OK:
		_host = null
		return error
	me = 0
	port = on_port
	token = randi()
	names = [NetConfig.clean_name(player_name), ""]
	state = State.HOSTING
	_responder = LanResponder.new()
	_responder.link = self
	add_child(_responder)
	hidden = _responder.open(discovery_port) != OK
	changed.emit()
	return OK


## Several addresses can belong to the same host, for example Wi-Fi and mobile data.
func join(addresses: PackedStringArray, player_name: String, to_port: int = NetConfig.GAME_PORT) -> Error:
	leave()
	if addresses.is_empty():
		return ERR_INVALID_PARAMETER
	_host = ENetConnection.new()
	var error: Error = _host.create_host(1, 2)
	if error == OK:
		_friend = _host.connect_to_host(addresses[0], to_port, 2)
		error = OK if _friend != null else ERR_CANT_CONNECT
	if error != OK:
		_host = null
		return error
	me = 1
	port = to_port
	names = ["", NetConfig.clean_name(player_name)]
	_other_addresses = addresses.slice(1)
	_joining_for = 0.0
	state = State.JOINING
	changed.emit()
	return OK


## Says goodbye and forgets everything. Safe to call at any time.
func leave() -> void:
	if _friend != null and state in [State.LOBBY, State.FIGHT]:
		_tell(_friend, {t = "bye", why = "left"})
	_close()


func _close() -> void:
	if _host != null:
		for peer: ENetPacketPeer in _strangers.keys() + ([_friend] if _friend != null else []):
			peer.peer_disconnect_later()
		_host.flush()
		_lingering.append([_host, LINGER])
	if _responder != null:
		_responder.queue_free()
		_responder = null
	_host = null
	_friend = null
	_strangers.clear()
	_other_addresses = []
	current = null
	playing = false
	friend_away = false
	ready_marks = [false, false]
	_silence = 0.0
	_count = 0
	state = State.OFF


func _finish(reason: String) -> void:
	_close()
	last_reason = reason
	ended.emit(reason)


## The program ends: no time to linger.
func _close_now() -> void:
	if _friend != null and _host != null:
		_tell(_friend, {t = "bye", why = "left"})
		_host.flush()
	_drop_lingering()


func _serve_lingering(delta: float) -> void:
	for k: int in range(_lingering.size() - 1, -1, -1):
		var old: ENetConnection = _lingering[k][0]
		for i: int in 20:
			if old.service(0)[0] <= ENetConnection.EVENT_NONE:
				break
		_lingering[k][1] -= delta
		if _lingering[k][1] <= 0.0:
			old.destroy()
			_lingering.remove_at(k)


func _drop_lingering() -> void:
	for entry: Array in _lingering:
		(entry[0] as ENetConnection).destroy()
	_lingering.clear()


func _watch_time(delta: float) -> void:
	for peer: ENetPacketPeer in _strangers.keys():
		_strangers[peer] += delta
		if _strangers[peer] > NetConfig.HELLO_TIMEOUT:
			_strangers.erase(peer)
			peer.peer_disconnect_now()
	if state == State.JOINING:
		_joining_for += delta
		if _joining_for > NetConfig.JOIN_TIMEOUT:
			_try_next_address()
	elif state == State.LOBBY or state == State.FIGHT:
		_silence += delta
		_alive_clock += delta
		if _alive_clock > ALIVE_EVERY and not (playing and current != null):
			_alive_clock = 0.0
			_friend.send(QUICK, PackedByteArray([ALIVE]), ENetPacketPeer.FLAG_UNSEQUENCED)
		var loading: bool = state == State.FIGHT and not current.started
		if _silence > (NetConfig.LOST_AFTER_AWAY if friend_away or loading else NetConfig.LOST_AFTER):
			_finish("The connection to %s was lost." % friend_name())


func _try_next_address() -> void:
	var rest: PackedStringArray = _other_addresses
	if rest.is_empty():
		_finish("Nobody answered. Are both devices on the same Wi-Fi?")
	else:
		var to_port: int = port
		if join(rest, names[1], to_port) != OK:
			_finish("Could not start the connection.")


# --- Receiving --------------------------------------------------------------

## Handles everything that arrived. Also called by the fight, to use the newest inputs.
func poll() -> void:
	for i: int in 500:
		if _host == null:
			return
		var event: Array = _host.service(0)
		var peer: ENetPacketPeer = event[1]
		match event[0]:
			ENetConnection.EVENT_CONNECT:
				_on_connected(peer)
			ENetConnection.EVENT_DISCONNECT:
				_on_disconnected(peer)
			ENetConnection.EVENT_RECEIVE:
				_on_packet(peer, event[3], peer.get_packet())
			_:
				return


func _on_connected(peer: ENetPacketPeer) -> void:
	# Never throw inputs away by itself, and leave the decision about a lost friend to _watch_time.
	peer.throttle_configure(5000, 32, 0)
	peer.set_timeout(64, 26000, 32000)
	peer.ping_interval(200)
	if me == 0:
		_strangers[peer] = 0.0
	else:
		_tell(peer, {
			t = "hello", protocol = NetConfig.PROTOCOL, rules = NetRules.fingerprint(),
			name = names[1], fighter = fighters[1],
		})


func _on_disconnected(peer: ENetPacketPeer) -> void:
	_strangers.erase(peer)
	if peer != _friend:
		return
	if state == State.JOINING:
		_try_next_address()
	else:
		_finish(REASONS["left"] % friend_name())


func _on_packet(peer: ENetPacketPeer, channel: int, data: PackedByteArray) -> void:
	if peer == _friend:
		_silence = 0.0
	if channel == QUICK:
		if peer == _friend and current != null:
			_take_inputs(data)
		return
	if data.size() > MAX_MESSAGE:
		return
	var json: JSON = JSON.new()
	if json.parse(data.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return
	var message: Dictionary = json.data
	if me == 0 and peer != _friend:
		if NetConfig.same(message.get("t"), "hello") and _strangers.has(peer):
			_greet(peer, message)
	elif peer == _friend:
		_on_message(message)


func _take_inputs(data: PackedByteArray) -> void:
	# Before the own scene is loaded they would only pile up; the friend repeats them.
	if playing and current.take(data):
		friend_away = false
		if current.broken:
			_stop_broken()


func _stop_broken() -> void:
	_tell(_friend, {t = "bye", why = "differs"})
	_finish(REASONS["differs"])


func _fits(message: Dictionary) -> bool:
	return NetConfig.same(message.get("protocol"), float(NetConfig.PROTOCOL)) \
			and NetConfig.same(message.get("rules"), NetRules.fingerprint())


func _greet(peer: ENetPacketPeer, message: Dictionary) -> void:
	_strangers.erase(peer)
	var refusal: String = ""
	if not _fits(message):
		refusal = "version"
	elif _friend != null:
		refusal = "full"
	if refusal != "":
		_tell(peer, {t = "refuse", why = refusal})
		peer.peer_disconnect_later()
		return
	_friend = peer
	_silence = 0.0
	names[1] = NetConfig.clean_name(str(message.get("name", "")))
	fighters[1] = _fighter_from(message, fighters[1])
	ready_marks = [false, false]
	state = State.LOBBY
	_tell(peer, {
		t = "welcome", protocol = NetConfig.PROTOCOL, rules = NetRules.fingerprint(),
		name = names[0], fighter = fighters[0],
	})
	changed.emit()


func _on_message(message: Dictionary) -> void:
	match message.get("t"):
		"welcome" when state == State.JOINING:
			if not _fits(message):
				_finish(REASONS["version"])
				return
			names[0] = NetConfig.clean_name(str(message.get("name", "")))
			fighters[0] = _fighter_from(message, fighters[0])
			ready_marks = [false, false]
			_silence = 0.0
			state = State.LOBBY
			changed.emit()
		"refuse" when state == State.JOINING:
			_finish(REASONS["full" if NetConfig.same(message.get("why"), "full") else "version"])
		"choice" when NetConfig.same(message.get("round"), float(_count)):
			fighters[1 - me] = _fighter_from(message, fighters[1 - me])
			ready_marks[1 - me] = NetConfig.same(message.get("ready"), true)
			changed.emit()
			_start_if_ready()
		"start" when me == 1 and state != State.JOINING and message.get("round") is float:
			var chosen: Variant = message.get("fighters")
			var delay: Variant = message.get("delay")
			if chosen is Array and chosen.size() == 2 and Fighters.ALL.has(StringName(str(chosen[0]))) \
					and Fighters.ALL.has(StringName(str(chosen[1]))) and delay is float and delay >= 1 and delay <= 6:
				fighters = [StringName(str(chosen[0])), StringName(str(chosen[1]))]
				_begin(int(message["round"]), int(delay))
		"away":
			friend_away = NetConfig.same(message.get("on"), true)
			changed.emit()
		"bye":
			_finish(REASONS["differs"] if NetConfig.same(message.get("why"), "differs") else REASONS["left"] % friend_name())


func _fighter_from(message: Dictionary, otherwise: StringName) -> StringName:
	var id: StringName = StringName(str(message.get("fighter", "")))
	return id if Fighters.ALL.has(id) else otherwise


func _tell(peer: ENetPacketPeer, message: Dictionary) -> void:
	if peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		peer.send(CONTROL, JSON.stringify(message).to_utf8_buffer(), ENetPacketPeer.FLAG_RELIABLE)


# --- Lobby ------------------------------------------------------------------

func choose(fighter: StringName) -> void:
	fighters[me] = fighter
	ready_marks[me] = false
	_share_choice()


## Also "Play again" after a match.
func set_ready(on: bool) -> void:
	if state == State.LOBBY:
		ready_marks[me] = on
		_share_choice()
		_start_if_ready()


func _share_choice() -> void:
	if state == State.LOBBY:
		_tell(_friend, {t = "choice", round = _count, fighter = fighters[me], ready = ready_marks[me]})
	changed.emit()


func _start_if_ready() -> void:
	if me != 0 or state != State.LOBBY or not (ready_marks[0] and ready_marks[1]):
		return
	# On a slow line a little more delay means fewer wrong guesses.
	var delay: int = 2 if ping() < 60 else 3
	_tell(_friend, {t = "start", round = _count + 1, fighters = fighters, delay = delay})
	_begin(_count + 1, delay)


# --- Match ------------------------------------------------------------------

func _begin(count: int, delay: int) -> void:
	_count = count
	ready_marks = [false, false]
	playing = false
	current = NetMatch.new(fighters[0], fighters[1], me, count, delay)
	state = State.FIGHT
	match_started.emit()


## The fight scene calls this once when it is loaded.
func begin_playing() -> void:
	playing = true
	_silence = 0.0


## One tick of the fight: newest inputs in, own input out. Returns the events to show.
func play(bits: int) -> Array[Array]:
	poll()
	if current == null or not playing:
		return []
	var news: Array[Array] = current.advance(bits)
	if current.broken:
		_stop_broken()
		return news
	send_inputs()
	_sent = true
	if current.over and state == State.FIGHT:
		# The packets go on, because the friend may still need the last inputs.
		state = State.LOBBY
		changed.emit()
	return news


func send_inputs() -> void:
	_friend.send(QUICK, current.packet(), ENetPacketPeer.FLAG_UNSEQUENCED)
	_host.flush()
