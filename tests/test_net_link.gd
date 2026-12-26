extends TestCase
## Several links in one process, talking over real local sockets.

## Own ports for each run: other copies of the project may be tested on this PC at the same time.
static var PORT: int = 44100 + (OS.get_process_id() % 2500) * 2
static var DISCOVERY: int = PORT + 1

var _nodes: Array[Node] = []
var _why: Array[String] = []


func _add(node: Node) -> Node:
	tree.root.add_child(node)
	_nodes.append(node)
	return node


func _link() -> FriendLink:
	return _add(FriendLink.new())


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			if node is FriendLink:
				node.leave()
				node._drop_lingering()
			node.free()
	await tree.process_frame


## Host on the left, guest on the right, both in the lobby.
func _pair(port: int = PORT) -> Array[FriendLink]:
	var host: FriendLink = _link()
	equal(host.host_fight("Host", PORT, DISCOVERY), OK, "host opens")
	var guest: FriendLink = _link()
	guest.fighters[1] = Fighters.MODI
	equal(guest.join(["127.0.0.1"], "  Ann\n ", port), OK, "guest starts")
	await until(func() -> bool: return guest.state == FriendLink.State.LOBBY, "guest is in")
	return [host, guest]


func _start(pair: Array[FriendLink]) -> void:
	for link: FriendLink in pair:
		link.set_ready(true)
	await until(func() -> bool: return pair.all(func(l: FriendLink) -> bool: return l.state == FriendLink.State.FIGHT), "match starts")
	for link: FriendLink in pair:
		link.begin_playing()


func _listen(link: FriendLink) -> void:
	link.ended.connect(func(reason: String) -> void: _why.append(reason))


func test_lobby_and_start() -> void:
	var pair: Array[FriendLink] = await _pair()
	var host: FriendLink = pair[0]
	var guest: FriendLink = pair[1]
	equal(host.names, ["Host", "Ann"] as Array[String], "names at the host, cleaned")
	equal(guest.names, host.names, "names at the guest")
	equal([host.me, guest.me], [0, 1], "sides")
	equal(host.fighters[1], Fighters.MODI, "the guest's fighter arrives")
	host.choose(Fighters.GANDHI)
	guest.choose(Fighters.GANDHI)
	await until(func() -> bool: return host.fighters == guest.fighters and host.fighters[1] == Fighters.GANDHI, "same fighter allowed")
	guest.set_ready(true)
	await until(func() -> bool: return host.ready_marks[1], "ready arrives")
	guest.choose(Fighters.MODI)
	await until(func() -> bool: return not host.ready_marks[1], "another fighter takes ready back")
	host.set_ready(true)
	equal(host.state, FriendLink.State.LOBBY, "does not start alone")
	guest.set_ready(true)
	await until(func() -> bool: return guest.state == FriendLink.State.FIGHT, "starts")
	equal(guest.current.sim.defs[1].id, Fighters.MODI, "the chosen fighter fights")
	equal(guest.current.sim.save(), host.current.sim.save(), "same beginning")


func test_match_and_rematch_over_a_bad_line() -> void:
	var proxy: NetProxy = _add(NetProxy.new())
	proxy.open(PORT + 2, PORT, 25.0, 25.0, 0.1)
	var pair: Array[FriendLink] = await _pair(PORT + 2)
	for round_number: int in 2:
		await _start(pair)
		if not failures.is_empty():
			return
		equal(pair[1].current.number, round_number + 1, "match number")
		var players: Array[Computer] = [Computer.new(Computer.Level.HARD, 0, 5), Computer.new(Computer.Level.HARD, 1, 6)]
		var wins: Array[int] = [0, 0]
		# Shorter: nearly beaten from the start, the same on both devices.
		for link: FriendLink in pair:
			for fighter: FighterState in link.current.sim.fighters:
				fighter.health = 200
				fighter.wins = 1
			link.current._saves[0] = link.current.sim.save()
		var end: int = Time.get_ticks_msec() + 60000
		while Time.get_ticks_msec() < end and pair.any(func(l: FriendLink) -> bool: return l.state == FriendLink.State.FIGHT):
			await tree.physics_frame
			for i: int in 2:
				if pair[i].current == null:
					continue
				for event: Array in pair[i].play(players[i].input(pair[i].current.sim)):
					wins[i] += int(event[0] == FightSim.Event.MATCH_WON)
		equal(wins, [1, 1] as Array[int], "one result each")
		check(pair[0].current != null and pair[1].current != null and pair[0].current.sim.save() == pair[1].current.sim.save(), "same end")
		if pair[0].current == null or pair[1].current == null:
			return
		print("     %d ticks, went back at most %d, waited %d, ping %d ms" % [pair[0].current.sim.tick, pair[0].current.longest_again, pair[0].current.waited, pair[0].ping()])
		equal(pair[0].ready_marks, [false, false] as Array[bool], "ready again needs a press")


func test_other_versions_are_refused() -> void:
	var host: FriendLink = _link()
	host.host_fight("Host", PORT, DISCOVERY)
	var guest: FriendLink = _link()
	_listen(guest)
	NetRules._known = "other rules!"
	guest.join(["127.0.0.1"], "Old", PORT)
	# The guest writes its greeting with the other rules, then the host reads with the real ones.
	await until(func() -> bool: guest.poll(); return guest._friend != null and guest._friend.get_state() == ENetPacketPeer.STATE_CONNECTED, "connected")
	NetRules._known = ""
	await until(func() -> bool: return _why.size() == 1, "is told")
	equal(_why, [FriendLink.REASONS["version"]] as Array[String], "reason")
	equal(host.state, FriendLink.State.HOSTING, "the host still waits")


func test_third_player_and_leaving() -> void:
	var pair: Array[FriendLink] = await _pair()
	var third: FriendLink = _link()
	_listen(third)
	third.join(["127.0.0.1"], "Third", PORT)
	await until(func() -> bool: return _why.size() == 1, "third is told")
	equal(_why, [FriendLink.REASONS["full"]] as Array[String], "reason")
	equal(pair[0].names[1], "Ann", "the guest stays")
	await _start(pair)
	_why.clear()
	_listen(pair[0])
	pair[1].leave()
	await until(func() -> bool: return _why.size() == 1, "host hears it")
	equal(_why, ["Ann has left."] as Array[String], "reason")
	equal(pair[0].state, FriendLink.State.OFF, "over")
	equal(pair[0].host_fight("Host", PORT, DISCOVERY), OK, "can host again at once")


func test_wifi_drops_and_comes_back() -> void:
	var proxy: NetProxy = _add(NetProxy.new())
	proxy.open(PORT + 2, PORT, 2.0, 2.0, 0.0)
	var pair: Array[FriendLink] = await _pair(PORT + 2)
	await _start(pair)
	for link: FriendLink in pair:
		_listen(link)
	await _play_for(pair, 1.0)
	proxy.cut = true
	await _play_for(pair, 3.0)
	check(pair[0].current != null and pair[0].current.waiting > 60, "waits")
	proxy.cut = false
	var tick: int = pair[0].current.sim.tick
	await _play_for(pair, 1.5)
	check(pair[0].current.sim.tick > tick + 30 and pair[1].current.sim.tick > tick + 30, "goes on")
	equal(_why.size(), 0, "nobody gave up")
	proxy.cut = true
	for link: FriendLink in pair:
		link._silence = NetConfig.LOST_AFTER - 1.0
	await _play_for(pair, 2.0)
	equal(_why, ["The connection to Ann was lost.", "The connection to Host was lost."] as Array[String], "both are told")


## Fights, does `harm`, waits, and looks whether the same fight goes on without anybody touching it.
func _survives(what: String, seconds: float, harm: Callable, heal: Callable) -> void:
	var proxy: NetProxy = _add(NetProxy.new())
	proxy.open(PORT + 2, PORT, 2.0, 2.0, 0.0)
	var pair: Array[FriendLink] = await _pair(PORT + 2)
	await _start(pair)
	for link: FriendLink in pair:
		_listen(link)
	await _play_for(pair, 1.0)
	harm.call(proxy, pair)
	await _play_for(pair, seconds)
	heal.call(proxy, pair)
	var tick: int = pair[0].current.sim.tick if pair[0].current != null else 0
	await _play_for(pair, 7.0)
	equal(_why.size(), 0, "%s: nobody gave up" % what)
	if _why.is_empty():
		check(pair[0].current.sim.tick > tick + 60 and pair[1].current.sim.tick > tick + 60, "%s: goes on" % what)
		check(not pair[0].current.broken and not pair[1].current.broken, "%s: the same fight" % what)


func test_long_gap_in_a_fight() -> void:
	await _survives("gap", 14.0, func(proxy: NetProxy, _pair_: Array[FriendLink]) -> void: proxy.cut = true,
		func(proxy: NetProxy, _pair_: Array[FriendLink]) -> void: proxy.cut = false)


func test_guest_comes_back_on_another_way() -> void:
	await _survives("other way", 4.0, func(proxy: NetProxy, pair: Array[FriendLink]) -> void:
		proxy.cut = true
		pair[1].port = PORT, func(_proxy: NetProxy, _pair_: Array[FriendLink]) -> void: pass)


## Without the proxy: it cannot tell the old and the new connection of the guest apart.
func test_host_opens_again() -> void:
	var pair: Array[FriendLink] = await _pair()
	await _start(pair)
	for link: FriendLink in pair:
		_listen(link)
	await _play_for(pair, 1.0)
	pair[0]._open_again()
	var tick: int = pair[0].current.sim.tick
	await _play_for(pair, 7.0)
	equal(_why.size(), 0, "nobody gave up")
	check(pair[1].current != null and pair[1].current.sim.tick > tick + 60, "goes on")


## The old connection hears again but cannot answer: only a new one helps.
func test_a_gap_always_ends_with_a_new_connection() -> void:
	var pair: Array[FriendLink] = await _pair()
	await _start(pair)
	var old: ENetPacketPeer = pair[1]._friend
	pair[1]._silence = NetConfig.RECONNECT_AFTER + 0.5
	await _play_for(pair, 2.0)
	check(pair[1]._friend != old and not pair[1]._gap, "new connection")
	check(pair[1].current.sim.tick > 60, "the fight goes on")


## Only one of the two hears nothing: it says so, and the other one makes the new connection.
func test_one_way_gap() -> void:
	for deaf: int in 2:
		var pair: Array[FriendLink] = await _pair(PORT)
		await _start(pair)
		var old: ENetPacketPeer = pair[1]._friend
		pair[deaf]._friend.send(FriendLink.QUICK, PackedByteArray([FriendLink.DEAF]), ENetPacketPeer.FLAG_UNSEQUENCED)
		await _play_for(pair, 0.2)
		check(pair[1 - deaf]._gap or pair[1]._friend != old, "%d is heard" % deaf)
		if deaf == 0:
			await _play_for(pair, 2.0)
			check(pair[1]._friend != old, "new connection")
		for link: FriendLink in pair:
			link.leave()
			link._drop_lingering()
			link.free()
		_nodes.clear()


## Many tries of the guest wait at the host when it wakes up.
func test_host_was_asleep() -> void:
	var pair: Array[FriendLink] = await _pair()
	await _start(pair)
	for link: FriendLink in pair:
		_listen(link)
	pair[0].process_mode = Node.PROCESS_MODE_DISABLED
	await _play_for([pair[1]], 20.0)
	pair[0].process_mode = Node.PROCESS_MODE_INHERIT
	var tick: int = pair[1].current.sim.tick
	await _play_for(pair, 7.0)
	equal(_why.size(), 0, "nobody gave up")
	check(pair[1].current != null and pair[1].current.sim.tick > tick + 60, "goes on")


func test_gap_while_the_match_starts() -> void:
	var proxy: NetProxy = _add(NetProxy.new())
	proxy.open(PORT + 2, PORT, 2.0, 2.0, 0.0)
	var pair: Array[FriendLink] = await _pair(PORT + 2)
	pair[1].set_ready(true)
	await until(func() -> bool: return pair[0].ready_marks[1], "ready arrives")
	proxy.cut = true
	pair[0].set_ready(true)
	equal(pair[0].state, FriendLink.State.FIGHT, "host starts")
	pair[0].begin_playing()
	await _play_for([pair[0]], 6.0)
	proxy.cut = false
	await until(func() -> bool: return pair[1].state == FriendLink.State.FIGHT, "the guest hears of it", 8.0)
	pair[1].begin_playing()
	await _play_for(pair, 1.0)
	check(pair[1].current.sim.tick > 30, "they fight")


func test_only_the_guest_can_come_back() -> void:
	var pair: Array[FriendLink] = await _pair()
	var thief: FriendLink = _link()
	_listen(thief)
	thief._pass = "wrong"
	thief.join(["127.0.0.1"], "Thief", PORT)
	thief._pass = "wrong"
	await until(func() -> bool: return _why.size() == 1, "is refused")
	equal(pair[0].state, FriendLink.State.LOBBY, "the guest stays")
	equal(pair[0].names[1], "Ann", "the same guest")


## The goodbye was lost: the guest learns it when it comes back.
func test_host_left_during_a_gap() -> void:
	var proxy: NetProxy = _add(NetProxy.new())
	proxy.open(PORT + 2, PORT, 2.0, 2.0, 0.0)
	var pair: Array[FriendLink] = await _pair(PORT + 2)
	_listen(pair[1])
	proxy.cut = true
	pair[0].leave()
	pair[0]._drop_lingering()
	equal(pair[0].host_fight("Host", PORT, DISCOVERY), OK, "hosts anew")
	await _play_for([], 3.0)
	proxy.cut = false
	await until(func() -> bool: return _why.size() == 1, "is told", 8.0)
	equal(_why, ["Host has left."] as Array[String], "reason")
	equal(pair[0].state, FriendLink.State.HOSTING, "the new fight is free")


func _play_for(pair: Array[FriendLink], seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await tree.physics_frame
		for link: FriendLink in pair:
			link.play(0)


func test_app_in_the_background() -> void:
	var pair: Array[FriendLink] = await _pair()
	pair[1].notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await until(func() -> bool: return pair[0].friend_away, "host knows")
	pair[1].notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await until(func() -> bool: return not pair[0].friend_away, "and knows when it is back")


func test_different_fights_are_stopped() -> void:
	var pair: Array[FriendLink] = await _pair()
	await _start(pair)
	for link: FriendLink in pair:
		_listen(link)
	pair[0].current.sim.fighters[0].x += 1
	pair[0].current._saves[0] = pair[0].current.sim.save()
	await _play_for(pair, 1.5)
	equal(_why, [FriendLink.REASONS["differs"], FriendLink.REASONS["differs"]] as Array[String], "both are told")


func test_nobody_there_and_second_address() -> void:
	var guest: FriendLink = _link()
	_listen(guest)
	guest.join(["127.0.0.1"], "Ann", PORT + 5)
	await until(func() -> bool: return _why.size() == 1, "nobody", NetConfig.JOIN_TIMEOUT + 2.0)
	check(_why.size() == 1 and _why[0].begins_with("Nobody answered"), "reason")
	var host: FriendLink = _link()
	host.host_fight("Host", PORT, DISCOVERY)
	guest.join(["127.0.0.9", "127.0.0.1"], "Ann", PORT + 5)
	guest.port = PORT # Only the second try goes to the right port.
	await until(func() -> bool: return guest.state == FriendLink.State.LOBBY, "second address", NetConfig.JOIN_TIMEOUT + 3.0)


func test_rubbish_from_the_network() -> void:
	var pair: Array[FriendLink] = await _pair()
	var guest: FriendLink = pair[1]
	for text: String in ["", "x", "[]", "{}", '{"t":5}', '{"t":"start"}', '{"t":"choice","round":0,"fighter":7,"ready":"yes"}',
			'{"t":"start","round":1,"fighters":["modi","nobody"],"delay":2}', '{"t":"start","round":1,"fighters":["modi","modi"],"delay":900}',
			'{"t":"bye2","why":4}', '{"t":"choice","round":"0","fighter":[],"ready":1}', '{"t":"away","on":"no"}', '{"t":"hello","protocol":"1","rules":3}',
			'{"t":"welcome","protocol":[],"rules":{}}', '{"t":"start","round":{},"fighters":{},"delay":[]}']:
		for link: FriendLink in pair:
			link._on_packet(link._friend, FriendLink.CONTROL, text.to_utf8_buffer())
	for link: FriendLink in pair:
		equal(link.state, FriendLink.State.LOBBY, "still in the lobby")
		equal(link.ready_marks, [false, false] as Array[bool], "nobody is ready")
	guest.set_ready(true)
	await until(func() -> bool: return pair[0].ready_marks[1], "still works")


func test_search() -> void:
	var host: FriendLink = _link()
	host.host_fight("Ann", PORT, DISCOVERY)
	check(not host.hidden, "can be found")
	var scanner: LanScanner = _add(LanScanner.new())
	equal(scanner.open(DISCOVERY), OK, "scanner opens")
	if not await until(func() -> bool: return scanner.hosts.size() == 1, "is found"):
		return
	var found: Dictionary = scanner.hosts.values()[0]
	equal([found["host"], found["port"], found["open"], found["fits"]], ["Ann", PORT, true, true], "what it says")
	var own: LanScanner = _add(LanScanner.new())
	own.own_token = host.token
	own.open(DISCOVERY)
	for bad: String in ["", "[]", '{"game":4}', '{"game":"wifighter","protocol":1,"token":8,"port":[]}', '{"game":"nearfire","protocol":10,"token":1,"port":24570}', '{"game":"wifighter","protocol":"x"}',
			'{"game":"wifighter","protocol":1,"token":8,"port":80}']:
		own._add_reply(bad, "192.168.1.5")
	own._add_reply('{"game":"wifighter","protocol":99,"token":9,"port":24670,"open":"yes","rules":4,"host":["New"]}', "192.168.1.9")
	var guest: FriendLink = _link()
	guest.join([found["address"]], "Bob", found["port"])
	await until(func() -> bool: return not scanner.hosts.values()[0]["open"], "shows as taken")
	equal(own.hosts.size(), 1, "a host does not find itself, nor rubbish")
	equal(own.hosts[9]["fits"], false, "another version is marked")
	host.leave()
	await until(func() -> bool: return scanner.hosts.is_empty(), "forgotten", LanScanner.HOST_EXPIRY + 3.0)


func test_rules_have_a_fingerprint() -> void:
	var from: int = Time.get_ticks_msec()
	var before: String = NetRules.calculate()
	print("     fingerprint %s in %d ms" % [before, Time.get_ticks_msec() - from])
	equal(NetRules.calculate(), before, "always the same")
	var move: Move = Fighters.get_def(Fighters.MODI).moves[Move.Id.KICK]
	move.damage += 1
	check(NetRules.calculate() != before, "a changed number is noticed")
	move.damage -= 1
	equal(NetRules.calculate(), before, "back again")
	await tree.process_frame


func test_links_and_codes() -> void:
	var text: String = JoinLink.build(["10.0.0.5", "192.168.43.1", "172.16.0.9"])
	equal(QrDecoder.read_still(QrEncoder.image(text)), text, "the code can be read")
	var frame: Image = Image.create_empty(1280, 720, false, Image.FORMAT_L8)
	frame.fill(Color(0.45, 0.45, 0.45))
	var code: Image = QrEncoder.image(text, 8)
	frame.blit_rect(code, Rect2i(Vector2i.ZERO, code.get_size()), Vector2i(500, 200))
	equal(QrDecoder.read_frame(frame, 0), text, "from a camera picture")
	var link: JoinLink = JoinLink.parse(text)
	equal([link.port, link.protocol], [NetConfig.GAME_PORT, NetConfig.PROTOCOL], "port and version")
	equal(link.ordered_for(["192.168.43.77"])[0], "192.168.43.1", "own network first")
	equal(JoinLink.build([]), "", "no network, no code")
	for bad: String in ["", "https://example.com", "nearfire://join/10/24570/10.0.0.1", "wifighter://join/1/24670/8.8.8.8",
			"wifighter://join/1/80/10.0.0.1", "wifighter://join/1/24670/", "wifighter://join/1/24670/10.0.0.1/more"]:
		check(JoinLink.parse(bad) == null, "refuses '%s'" % bad)
	await tree.process_frame
