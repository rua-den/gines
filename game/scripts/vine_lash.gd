class_name VineLash
extends BloomBoss
## Map05 Vine Lash gameplay exploration. All mechanics/art values are Proposed.
## It preserves BloomBoss's damage/defeat contract so the current campaign,
## shelter and player burst paths can own it without introducing new inputs.
## Horizontal sweep lane is the exact geometry that the warning renders.

const VINE_MAX_HEALTH := 6
const VINE_IDLE_TIME := 0.4
const WINDUP_TIME := 0.8
const SWEEP_TIME := 0.2
const RECOIL_TIME := 1.2
const VISUAL_HALF_LENGTH := 160.0
const LANE_HALF_HEIGHT := 34.0

## Local coordinates centered on boss: swim above/below this stripe to avoid it.
var attack_lane := Rect2(-VISUAL_HALF_LENGTH, -LANE_HALF_HEIGHT,
	VISUAL_HALF_LENGTH * 2.0, LANE_HALF_HEIGHT * 2.0)
var _lane_visual: bool = false
var _sweep_hit: bool = false


func max_health() -> int:
	return VINE_MAX_HEALTH


func phase_name() -> String:
	if is_defeated:
		return "quiet"
	match phase:
		"idle":
			return "coiling"
		"telegraph":
			return "warning: sweep lane — swim above/below"
		"attack":
			return "sweeping"
		"exposed":
			return "recoil — J when close + charged"
	return phase


func _art_key() -> String:
	# Keep this experiment deterministic; there is no art-pack requirement.
	return ""


func _build_visual() -> void:
	# A branching horizontal tendon and bright hinge replace Bloom's radial petals.
	queue_redraw()


func _draw() -> void:
	if is_defeated:
		draw_polyline(PackedVector2Array([Vector2(-117, 15), Vector2(-58, 17),
			Vector2(-26, 4), Vector2.ZERO]), Color("3a2233"), 9.0, true)
		draw_circle(Vector2.ZERO, 22.0, Color("262733"))
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 40, Color("72556a"), 2.0, true)
		return
	var shell := Color(0.82, 0.24, 0.54, 0.98)
	var vein := Color(1.0, 0.73, 0.54, 1.0)
	var core := Color(0.73, 1.0, 0.67, 1.0) if phase == "exposed" \
		else Color(0.07, 0.14, 0.10, 1.0)
	# Same shape as the sweep's danger rectangle, no hidden mismatch.
	if _lane_visual:
		var fill := Color(0.95, 0.18, 0.24, 0.26) if phase == "telegraph" \
			else Color(1.0, 0.34, 0.15, 0.50)
		draw_rect(attack_lane, fill, true)
		draw_rect(attack_lane, Color(1.0, 0.46, 0.32, 0.95), false, 3.0)
		for x in range(-140, 150, 40):
			draw_line(Vector2(x, -LANE_HALF_HEIGHT - 3),
				Vector2(x + 18, LANE_HALF_HEIGHT + 3), Color(1.0, 0.78, 0.47, 0.7), 2.0)
	# Tendril; three side roots and a narrow hinge make its sweep direction clear.
	draw_line(Vector2(-145, 0), Vector2(-6, 0), shell, 18.0, true)
	draw_line(Vector2(-118, -2), Vector2(-20, 1), vein, 3.0, true)
	draw_line(Vector2(-70, -7), Vector2(-94, -49), shell, 8.0, true)
	draw_line(Vector2(8, -4), Vector2(25, -53), shell, 9.0, true)
	draw_line(Vector2(-44, 6), Vector2(-67, 48), shell, 8.0, true)
	draw_circle(Vector2.ZERO, 29.0, shell)
	draw_circle(Vector2.ZERO, 19.0, core)
	if phase == "exposed":
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 48, Color(0.68, 1.0, 0.61, 0.9), 3.0)
	draw_circle(Vector2(-6, -7), 5.0, Color(1.0, 1.0, 0.82, 0.9) if phase == "exposed" else Color(0.22, 0.28, 0.20))


func _duration_for(current: String) -> float:
	match current:
		"idle":
			return VINE_IDLE_TIME
		"telegraph":
			return WINDUP_TIME
		"attack":
			return SWEEP_TIME
		"exposed":
			return RECOIL_TIME
	return VINE_IDLE_TIME


func _next_phase() -> String:
	match phase:
		"idle":
			return "telegraph"
		"telegraph":
			return "attack"
		"attack":
			return "exposed"
		"exposed":
			return "idle"
	return "idle"


func _phase_label() -> String:
	return phase_name()


func _on_enter_phase() -> void:
	_phase_time = 0.0
	_attack_hit = false
	_sweep_hit = false
	_lane_visual = phase == "telegraph" or phase == "attack"
	queue_redraw()
	phase_changed.emit(_phase_label())


func _physics_process(delta: float) -> void:
	if not is_defeated and (player == null or not player.evolved or player.dead \
			or global_position.distance_to(player.global_position) > 350.0):
		if phase != "idle" or _phase_time > 0.0:
			_clear_sweep()
		return
	super._physics_process(delta)
	# Bloom marks its one shot even on a miss. This visibly live stripe can
	# catch a late entrant, but the Vine-specific latch still caps the sweep.
	if phase == "attack" and _last_phase == "attack":
		_try_hit_player()


func _clear_sweep() -> void:
	phase = "idle"
	_last_phase = "idle"
	_phase_time = 0.0
	_attack_hit = false
	_lane_visual = false
	_sweep_hit = false
	queue_redraw()


func _try_hit_player() -> void:
	if phase != "attack" or _sweep_hit or player == null or not player.evolved or player.dead:
		return
	# The indicator rectangle and live hit rule intentionally share one shape.
	if attack_lane.has_point(to_local(player.global_position)):
		_sweep_hit = true
		player.take_damage(ATTACK_DAMAGE, global_position)


func _update_visual() -> void:
	# Redraw the sweep precisely when telegraph/attack begins or ends.
	var should_draw_lane: bool = phase == "telegraph" or phase == "attack"
	if _lane_visual != should_draw_lane:
		_lane_visual = should_draw_lane
		queue_redraw()


func take_damage(amount: int) -> bool:
	var landed := super.take_damage(amount)
	if landed and is_defeated:
		queue_redraw()
	return landed


func reset() -> void:
	super.reset()
	_clear_sweep()
