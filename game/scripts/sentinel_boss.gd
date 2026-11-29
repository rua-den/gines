class_name SentinelBoss
extends BloomBoss
## Map07's proposed tracking enemy, integrated as a playable engineering
## experiment. The only ranged attack is the exact finite segment shown in the
## warning: it locks once, is clipped by real layer-2 cover, and can hit once.

const SENTINEL_MAX_HEALTH := 6
const ENGAGE_RANGE := 620.0
const BEAM_RANGE := 680.0
const BEAM_HALF_WIDTH := 10.0
const PLAYER_HIT_RADIUS := 55.0
const SEGMENT_EPSILON := 0.001
const READY_TIME := 0.4
const LOCK_TIME := 0.65
const FIRE_TIME := 0.24
const RECOIL_TIME := 1.5
const BEAM_DAMAGE := 1

var locked_target := Vector2.ZERO
var beam_start := Vector2.ZERO
var beam_end := Vector2.ZERO
var beam_active := false
var beam_clipped := false
var clipped_by := ""
var _beam_hit := false
var _sentinel_time := 0.0


func _init() -> void:
	health = SENTINEL_MAX_HEALTH


func max_health() -> int:
	return SENTINEL_MAX_HEALTH


func _ready() -> void:
	super._ready()
	queue_redraw()


func _build_visual() -> void:
	# A graphic, triangular sensor eye with three antennae; no placeholder bloom.
	queue_redraw()


func phase_name() -> String:
	if is_defeated:
		return "quiet"
	if phase == "exposed":
		if is_instance_valid(player) and player.global_position.distance_to(global_position) <= PlayerController.BURST_RANGE \
				and player.can_attack():
			return "iris open — J now"
		return "iris open — move close / wait for charge"
	match phase:
		"idle":
			return "watching — approach to engage"
		"telegraph":
			return "beam locked — swim off line or get behind cover"
		"attack":
			return "firing — evade the locked beam"
		"exposed":
			return "iris recalibrating — J when close + charged"
	return phase


func lock_target(at: Vector2) -> void:
	## Captures the target exactly once at warning onset. Kept public so the
	## focused stage test can assert the actual cover ray and locked line.
	if is_defeated:
		return
	locked_target = at
	beam_start = global_position
	beam_end = beam_start + (at - beam_start).limit_length(BEAM_RANGE)
	beam_clipped = false
	clipped_by = ""
	var ray := PhysicsRayQueryParameters2D.create(beam_start, beam_end, 2)
	ray.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		beam_end = hit.get("position", beam_end)
		beam_clipped = true
		var collider: Object = hit.get("collider")
		clipped_by = str(collider.name) if collider != null else "unknown"
	beam_active = true
	_beam_hit = false
	_sentinel_time = 0.0
	phase = "telegraph"
	phase_changed.emit(phase_name())
	queue_redraw()


func beam_hits_point(point: Vector2, radius: float = PLAYER_HIT_RADIUS) -> bool:
	## The beam has no circular endcaps. Projection must be on the actual finite
	## segment, preventing a body behind a clipped wall from taking splash damage.
	var segment := beam_end - beam_start
	var length := segment.length()
	if length <= 0.001:
		return false
	var direction := segment / length
	var projection := (point - beam_start).dot(direction)
	if projection < -SEGMENT_EPSILON or projection > length + SEGMENT_EPSILON:
		return false
	var closest := beam_start + direction * clampf(projection, 0.0, length)
	return closest.distance_to(point) <= maxf(radius, 0.0) + BEAM_HALF_WIDTH


func is_vulnerable() -> bool:
	return phase == "exposed" and not is_defeated


func take_damage(amount: int) -> bool:
	var landed := super.take_damage(amount)
	if landed and is_defeated:
		beam_active = false
		queue_redraw()
	return landed


func reset() -> void:
	super.reset()
	locked_target = Vector2.ZERO
	beam_start = Vector2.ZERO
	beam_end = Vector2.ZERO
	beam_active = false
	beam_clipped = false
	clipped_by = ""
	_beam_hit = false
	_sentinel_time = 0.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_defeated:
		beam_active = false
		_fade(delta)
		queue_redraw()
		return
	if not is_instance_valid(player) or player.dead or not player.evolved:
		if phase != "idle" or _sentinel_time != 0.0:
			phase = "idle"
			_sentinel_time = 0.0
			locked_target = Vector2.ZERO
			beam_start = Vector2.ZERO
			beam_end = Vector2.ZERO
			beam_active = false
			beam_clipped = false
			clipped_by = ""
			phase_changed.emit(phase_name())
		queue_redraw()
		return
	_sentinel_time += delta
	match phase:
		"idle":
			if global_position.distance_to(player.global_position) <= ENGAGE_RANGE \
					and _sentinel_time >= READY_TIME:
				lock_target(player.global_position)
			elif global_position.distance_to(player.global_position) > ENGAGE_RANGE:
				_sentinel_time = 0.0
		"telegraph":
			if _sentinel_time >= LOCK_TIME:
				phase = "attack"
				_sentinel_time = 0.0
				_beam_hit = false
				phase_changed.emit(phase_name())
		"attack":
			if not _beam_hit and beam_hits_point(player.global_position):
				_beam_hit = true
				player.take_damage(BEAM_DAMAGE, beam_start)
				# A fatal beam can synchronously make the stage call reset().
				if phase != "attack":
					queue_redraw()
					return
			if _sentinel_time >= FIRE_TIME:
				phase = "exposed"
				_sentinel_time = 0.0
				beam_active = false
				phase_changed.emit(phase_name())
		"exposed":
			if _sentinel_time >= RECOIL_TIME:
				phase = "idle"
				_sentinel_time = 0.0
				locked_target = Vector2.ZERO
				beam_start = Vector2.ZERO
				beam_end = Vector2.ZERO
				beam_clipped = false
				clipped_by = ""
				phase_changed.emit(phase_name())
	queue_redraw()


func _draw() -> void:
	var dark := Color("171824") if not is_defeated else Color("27262c")
	var rim := Color("9574db") if not is_defeated else Color("4d4858")
	var sensor := _iris_color()
	# The precise endpoints used by beam_hits_point() are also the only rendered
	# path. Warning and fire differ only in color/brightness, never geometry.
	if beam_active:
		var line := Color("ffd66e", 0.82) if phase == "telegraph" else Color("ff4b42", 0.9)
		draw_line(to_local(beam_start), to_local(beam_end), line, BEAM_HALF_WIDTH * 2.0, true)
		draw_line(to_local(beam_start), to_local(beam_end), Color("fff5c9"), 2.0, true)
		if phase == "telegraph":
			# Reticle sits at the actual clipped/range-limited endpoint, never at
			# an unreachable target hidden on the far side of the slab.
			draw_circle(to_local(beam_end), 15.0, Color(1.0, 0.84, 0.42, 0.34))
	# Angular shell with an exposed central iris and paired antennae.
	var shell := PackedVector2Array([Vector2(0, -44), Vector2(43, -5),
		Vector2(30, 34), Vector2(-30, 34), Vector2(-43, -5)])
	draw_colored_polygon(shell, dark)
	draw_polyline(PackedVector2Array([shell[0], shell[1], shell[2], shell[3],
		shell[4], shell[0]]), rim, 4.0, true)
	draw_line(Vector2(-18, -31), Vector2(-34, -58), rim, 4.0, true)
	draw_line(Vector2(0, -38), Vector2(0, -68), rim, 4.0, true)
	draw_line(Vector2(18, -31), Vector2(34, -58), rim, 4.0, true)
	draw_circle(Vector2.ZERO, 17.0, Color("272833"))
	draw_circle(Vector2.ZERO, 10.0, sensor)
	draw_circle(Vector2.ZERO, 4.0, Color("45444d") if is_defeated else Color("fff5d0"))
	draw_arc(Vector2.ZERO, 25.0, -PI * 0.85, -PI * 0.15, 24, sensor, 3.0, true)


func _iris_color() -> Color:
	if is_defeated:
		return Color("30313a")
	if phase == "exposed":
		return Color("bfff9b")
	if phase == "attack":
		return Color("ff5549")
	return Color("ffdc73")
