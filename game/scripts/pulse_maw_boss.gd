class_name PulseMawBoss
extends BloomBoss
## Map04's proposed Pulse Maw. Three independently snapshotted warning zones,
## a brief impact in each, then a 1.4 s exposed core. The ordinary player J
## burst, energy cost, cooldown, group, health, and defeat signal stay inherited.

const BEAT_COUNT := 3
const READY_SECONDS := 0.40
const WARN_SECONDS := 0.80
const IMPACT_SECONDS := 0.20
const INHALE_SECONDS := 1.40
const HIT_RADIUS := 120.0
const WARN_COLOR := Color("ffd84d")
const CORE_COLOR := Color("62f1c6")
const SHELL_COLOR := Color("37202e")

var beat_index := 0
var warning_center := Vector2.ZERO
var _timeline_elapsed := 0.0
var _impact_applied := false
var _player: PlayerController
var _status_label: Label
var _reset_epoch := 0


func _ready() -> void:
	super._ready()
	_player = player
	phase = "ready"
	_last_phase = phase
	beat_index = 0
	_timeline_elapsed = 0.0
	_status_label = Label.new()
	_status_label.name = "PulseMawStatus"
	_status_label.position = Vector2(-118, -112)
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("eff9f7"))
	add_child(_status_label)
	_update_status()
	queue_redraw()


## Public deterministic seam shared by ordinary physics and regression checks.
func step_timeline(delta: float) -> void:
	if is_defeated or delta <= 0.0:
		return
	if _player == null or not _player.evolved or _player.dead \
			or _player.global_position.distance_to(global_position) > 420.0:
		if phase != "ready" or _timeline_elapsed > 0.0:
			_reset_pattern()
		return
	_timeline_elapsed += delta
	var duration := READY_SECONDS
	match phase:
		"telegraph": duration = WARN_SECONDS
		"attack": duration = IMPACT_SECONDS
		"exposed": duration = INHALE_SECONDS
	if _timeline_elapsed < duration:
		return
	_timeline_elapsed = maxf(_timeline_elapsed - duration, 0.0)
	match phase:
		"ready":
			_lock_next_beat()
		"telegraph":
			phase = "attack"
			_impact_applied = false
			phase_changed.emit("attack:beat_%d" % beat_index)
			var epoch := _reset_epoch
			_apply_impact()
			# A lethal hit can synchronously trigger shelter retry and reset this
			# boss from PlayerController.died. Do not advance the reset timeline.
			if epoch != _reset_epoch:
				return
		"attack":
			if beat_index < BEAT_COUNT:
				_lock_next_beat()
			else:
				phase = "exposed"
				phase_changed.emit("exposed:inhale")
		"exposed":
			beat_index = 0
			phase = "ready"
			phase_changed.emit("ready")
	_update_status()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	step_timeline(delta)


func _lock_next_beat() -> void:
	beat_index += 1
	_impact_applied = false
	# Lock a snapshot; later player movement never drags the warning.
	warning_center = _player.global_position if _player != null else global_position
	phase = "telegraph"
	phase_changed.emit("telegraph:beat_%d_locked" % beat_index)


func _apply_impact() -> void:
	if _impact_applied:
		return
	_impact_applied = true
	if _player != null and not _player.dead \
			and _player.global_position.distance_to(warning_center) <= HIT_RADIUS:
		_player.take_damage(ATTACK_DAMAGE, warning_center)


func phase_name() -> String:
	match phase:
		"ready": return "Get ready"
		"telegraph": return "Beat %d/3: swim out" % beat_index
		"attack": return "Beat %d/3: impact" % beat_index
		"exposed": return "Inhale: core open — J when close + charged"
	return phase


func max_health() -> int:
	return MAX_HEALTH


func take_damage(amount: int) -> bool:
	var landed: bool = super.take_damage(amount)
	if landed and is_defeated:
		_update_status()
		queue_redraw()
	return landed


func reset() -> void:
	super.reset()
	_reset_pattern()
	_reset_epoch += 1


func _reset_pattern() -> void:
	phase = "ready"
	_last_phase = phase
	beat_index = 0
	warning_center = Vector2.ZERO
	_timeline_elapsed = 0.0
	_impact_applied = false
	_update_status()
	queue_redraw()


func set_player(value: PlayerController) -> void:
	super.set_player(value)
	_player = value


func _art_key() -> String:
	return ""


func _build_visual() -> void:
	# No bloom artwork: the distinct ribbed shell and core are drawn below.
	_body = null
	_core = null


func _update_visual() -> void:
	_update_status()


func _update_status() -> void:
	if _status_label == null:
		return
	if is_defeated:
		_status_label.text = "PULSE MAW  •  QUIET — passage clear"
		_status_label.add_theme_color_override("font_color", CORE_COLOR)
		return
	match phase:
		"ready":
			_status_label.text = "PULSE MAW  •  prepare"
		"telegraph":
			_status_label.text = "BEAT %d / %d  •  LOCKED — MOVE OUT" % [beat_index, BEAT_COUNT]
		"attack":
			_status_label.text = "BEAT %d / %d  •  IMPACT" % [beat_index, BEAT_COUNT]
		"exposed":
			_status_label.text = "CORE OPEN  •  J WHEN CLOSE + CHARGED"
	_status_label.add_theme_color_override("font_color",
		CORE_COLOR if phase == "exposed" else Color("eff9f7"))


func _draw() -> void:
	if is_defeated:
		draw_circle(Vector2.ZERO, 41.0, Color("101d29"))
		draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 56, Color("43555a"), 3.0, true)
		return
	var open := phase == "exposed"
	var edge := CORE_COLOR if open else Color("edb8a2")
	draw_circle(Vector2.ZERO, 43.0, Color("101d29"))
	draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 56, edge, 3.0, true)
	for side in [-1.0, 1.0]:
		var lift := 17.0 if open else 0.0
		var spread := 1.0 + 0.045 * (beat_index - 1)
		var points := PackedVector2Array([
			Vector2(0, -14), Vector2(18, -31), Vector2(32, -23),
			Vector2(43, -3), Vector2(33, 24), Vector2(12, 33),
			Vector2(0, 14), Vector2(6, 0)
		])
		for i in points.size():
			points[i].x = (points[i].x * spread + lift) * side
		draw_colored_polygon(points, SHELL_COLOR)
		points.append(points[0])
		draw_polyline(points, edge, 2.5, true)
	if open:
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -21), Vector2(18, 0), Vector2(0, 21), Vector2(-18, 0)
		]), Color("86ead9"))
		draw_circle(Vector2.ZERO, 7.0, Color("f5ffff"))
	else:
		match beat_index:
			1:
				draw_polyline(PackedVector2Array([
					Vector2(-8, -33), Vector2(0, -62), Vector2(8, -33)
				]), edge, 3.0, true)
			2:
				for side in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([
						Vector2(8 * side, -31), Vector2(25 * side, -58), Vector2(31 * side, -26)
					]), edge, 3.0, true)
			3:
				for x in [-21.0, 0.0, 21.0]:
					draw_polyline(PackedVector2Array([
						Vector2(x - 5, -31), Vector2(x - 5, -54),
						Vector2(x + 5, -54), Vector2(x + 5, -31)
					]), edge, 3.0, true)
	if not open and phase in ["telegraph", "attack"]:
		var center := warning_center - global_position
		var color := WARN_COLOR if phase == "telegraph" else Color("fff5d6")
		draw_arc(center, HIT_RADIUS, 0.0, TAU, 80, color, 4.0, true)
		draw_arc(center, HIT_RADIUS - 9.0, 0.0, TAU, 80, Color(color, 0.48), 2.0, true)
	for i in BEAT_COUNT:
		draw_circle(Vector2(-15 + i * 15, 59), 4.5,
			CORE_COLOR if i < beat_index else Color("43555a"))
