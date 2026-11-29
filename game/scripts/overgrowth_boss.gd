class_name OvergrowthBoss
extends BloomBoss
## Map08's proposed runtime encounter. The two world-space rectangles returned by
## constriction_rects() are the only painted and damaging regions; they do not
## add colliders or shorten The Passage's existing traversal gap.

const READY_TIME := 0.40
const WARN_TIME := 0.90
const CLOSE_TIME := 0.28
const OPEN_TIME := 1.60
const ENGAGE_RANGE := 365.0
const UPPER_OFFSET := -105.0
const LOWER_OFFSET := 105.0
const GAP_HALF_HEIGHT := 85.0
const REGION := Rect2(-390.0, -310.0, 470.0, 620.0)
const PLAYER_RADIUS := 55.0

var gap_center_y: float:
	get:
		return global_position.y + (LOWER_OFFSET if _lower_gap else UPPER_OFFSET)

var _constriction_time := 0.0
var _lower_gap := false
var _constriction_hit := false


func _build_visual() -> void:
	queue_redraw()


func phase_name() -> String:
	if is_defeated:
		return "quiet"
	match phase:
		"idle":
			return "approach and watch the edges"
		"telegraph":
			return "swim into the lower gap" if _lower_gap else "swim into the upper gap"
		"attack":
			return "constricting — stay in the clear gap"
		"exposed":
			if is_instance_valid(player) and player.can_attack() \
					and player.global_position.distance_to(global_position) <= PlayerController.BURST_RANGE:
				return "core open — J now"
			return "core open — move close / wait for charge"
	return phase


func gap_active() -> bool:
	return not is_defeated and (phase == "telegraph" or phase == "attack")


func constriction_rects() -> Array[Rect2]:
	if not gap_active():
		return []
	var region := Rect2(global_position + REGION.position, REGION.size)
	var gap_top := gap_center_y - GAP_HALF_HEIGHT
	var gap_bottom := gap_center_y + GAP_HALF_HEIGHT
	return [
		Rect2(region.position, Vector2(region.size.x, gap_top - region.position.y)),
		Rect2(region.position.x, gap_bottom, region.size.x, region.end.y - gap_bottom),
	]


func constriction_hits(point: Vector2, radius: float = PLAYER_RADIUS) -> bool:
	## A finite circle/rectangle intersection. An exactly tangent body fits
	## without damage; at radius zero the query tests the visible region itself.
	for region in constriction_rects():
		var closest := point.clamp(region.position, region.end)
		if (region.has_point(point) if radius <= 0.0 else point.distance_squared_to(closest) < radius * radius):
			return true
	return false


func _change_phase(next: String) -> void:
	phase = next
	_constriction_time = 0.0
	phase_changed.emit(phase_name())


func reset() -> void:
	super.reset()
	_constriction_time = 0.0
	_lower_gap = false
	_constriction_hit = false
	queue_redraw()


func take_damage(amount: int) -> bool:
	var landed := super.take_damage(amount)
	if landed and is_defeated:
		queue_redraw()
	return landed


func _physics_process(delta: float) -> void:
	if is_defeated:
		queue_redraw()
		return
	if not is_instance_valid(player) or player.dead or not player.evolved:
		if phase != "idle" or not is_zero_approx(_constriction_time) or _lower_gap:
			reset()
		return
	_constriction_time += delta
	match phase:
		"idle":
			if global_position.distance_to(player.global_position) > ENGAGE_RANGE:
				_constriction_time = 0.0
			elif _constriction_time >= READY_TIME:
				_change_phase("telegraph")
		"telegraph":
			if _constriction_time >= WARN_TIME:
				_constriction_hit = false
				_change_phase("attack")
		"attack":
			if not _constriction_hit and constriction_hits(player.global_position):
				var landed := player.take_damage(ATTACK_DAMAGE, global_position)
				# Death emits synchronously and the stage resets our phase.
				if phase != "attack":
					return
				_constriction_hit = landed
			if _constriction_time >= CLOSE_TIME:
				_change_phase("exposed")
		"exposed":
			if _constriction_time >= OPEN_TIME:
				_lower_gap = not _lower_gap
				_change_phase("idle")
	queue_redraw()


func _draw() -> void:
	var firing := phase == "attack"
	for occupied in constriction_rects():
		var local := Rect2(to_local(occupied.position), occupied.size)
		var fill := Color("ea384050") if firing else Color("f6af392c")
		var edge := Color("ff6b59") if firing else Color("ffd77e")
		draw_rect(local, fill)
		draw_rect(local, edge, false, 2.0)
		# The high-contrast edges delineate precisely where the clear gap starts.
		var y := local.end.y if occupied.position.y < gap_center_y else local.position.y
		draw_line(Vector2(local.position.x, y), Vector2(local.end.x, y), edge, 4.0, true)
		for rib in range(1, 11):
			var x := local.position.x + rib * local.size.x / 11.0
			var inward := -13.0 if occupied.position.y < gap_center_y else 13.0
			draw_line(Vector2(x, y + inward), Vector2(x - 6, y + inward * 0.25), edge, 2.0, true)
	var shell := Color("b65b55") if not is_defeated else Color("5a4444")
	var open := is_vulnerable()
	for i in range(10):
		var a := TAU * float(i) / 10.0
		var ray := Vector2.from_angle(a)
		var r := 42.0 + float((i * 7) % 19)
		draw_line(ray * 18.0, ray * r, shell.darkened(0.42), 15.0, true)
		draw_circle(ray * r, 15.0, shell.darkened(0.18))
		draw_circle(ray * r, 8.0, shell.lightened(0.12))
	draw_circle(Vector2.ZERO, 31.0, Color("29191e"))
	draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 40, shell, 4.0, true)
	draw_circle(Vector2.ZERO, 18.0 if open else 9.0, Color("caffae") if open else shell.darkened(0.42))
	if open:
		draw_circle(Vector2.ZERO, 7.0, Color("fff3c2"))
