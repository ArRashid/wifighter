class_name FriendPanel
extends Control
## Over a friend battle: which fighter is the own one, and waiting for the friend.

## Ticks without the friend's inputs until the fight says that it waits.
const WAIT_SHOWN: int = 30

var link: FriendLink
var game: NetMatch
var camera: Camera3D

## A question or the result is open and needs the place.
var quiet: bool = false

var _clock: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	if quiet:
		return
	var waits: bool = game.waiting > WAIT_SHOWN or not game.started
	if waits and not game.over and link.state == FriendLink.State.FIGHT:
		var line: String = "Waiting for %s" % link.friend_name()
		if link.friend_away:
			line = "%s has another app open" % link.friend_name()
		UiTheme.draw_comic(self, line + ".".repeat(1 + int(_clock * 2.0) % 3), Vector2(size.x / 2.0, size.y * 0.5), 46, UiTheme.BLUE)
		if link.patience() < NetConfig.LOST_AFTER - NetConfig.RECONNECT_AFTER:
			UiTheme.draw_comic(self, "The fight waits %d more seconds" % ceili(link.patience()), Vector2(size.x / 2.0, size.y * 0.5 + 46.0), 28, Color.WHITE, UiTheme.heading())
	if game.sim.phase == FightSim.Phase.INTRO:
		_point_at_own_fighter()


## A bouncing arrow at the start of a round: the guest stands on the right.
func _point_at_own_fighter() -> void:
	var fighter: FighterState = game.sim.fighters[link.me]
	var at: Vector3 = Vector3(fighter.x / 1000.0, 2.05, 0.0)
	if camera == null or camera.is_position_behind(at):
		return
	var tip: Vector2 = camera.unproject_position(at) + Vector2(0, -8.0 + 7.0 * sin(_clock * 6.0))
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-20, -28), tip + Vector2(20, -28)]), UiTheme.YELLOW)
	UiTheme.draw_comic(self, "YOU", tip + Vector2(0, -50), 40, UiTheme.YELLOW)
