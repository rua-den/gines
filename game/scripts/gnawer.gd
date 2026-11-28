class_name Gnawer
extends BloomBoss
## Proposed Map06 boss, self-contained. A tracked ripple travels across the
## open upper corridor toward a committed, bounded bite. No contact collider.
const READY_TIME := 0.4
const BURROW_TIME := 0.8
const BITE_TIME := 0.22
const UNDERSIDE_TIME := 1.3
const BITE_RADII := Vector2(56.0, 36.0)
const ENGAGE_RADIUS := 350.0
const MAX_APPROACH_LEFT := 130.0
const MAX_APPROACH_RIGHT := 74.0

var bite_at := Vector2.ZERO
var _home := Vector2.ZERO
var _home_world := Vector2.ZERO
var _burrow_from := Vector2.ZERO
var _retreat_from := Vector2.ZERO


func _ready() -> void:
	super._ready()
	_home = position
	_home_world = global_position
	bite_at = global_position
	_retreat_from = _home
	_burrow_from = global_position


func _build_visual() -> void:
	queue_redraw()


func phase_name() -> String:
	match phase:
		"idle":
			return "approach the upper passage" if not _can_engage() else "diving"
		"telegraph":
			return "burrow locked — swim up or down"
		"attack":
			return "bite — stay outside the jaws"
		"exposed":
			return "underside open — J when close & charged"
	return phase


func bite_contains(at: Vector2) -> bool:
	return ((at - bite_at) / BITE_RADII).length_squared() <= 1.0


func take_damage(amount: int) -> bool:
	var landed := super.take_damage(amount)
	if landed and is_defeated:
		queue_redraw()
	return landed


func _can_engage() -> bool:
	return is_instance_valid(player) and player.evolved and not player.dead \
		and _home_world.distance_to(player.global_position) <= ENGAGE_RADIUS


func reset() -> void:
	super.reset()
	_clear_attack()


func _clear_attack() -> void:
	phase = "idle"
	_phase_time = 0.0
	_attack_hit = false
	position = _home
	bite_at = global_position
	_burrow_from = global_position
	_retreat_from = _home
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if not _can_engage():
		if phase != "idle" or _phase_time > 0.0:
			_clear_attack()
		return
	_phase_time += delta
	match phase:
		"idle":
			position = _retreat_from.lerp(_home, clampf(_phase_time / READY_TIME, 0.0, 1.0))
			if _phase_time >= READY_TIME:
				_burrow_from = global_position
				var home_world := global_position
				var target_x := player.global_position.x if is_instance_valid(player) and not player.dead else home_world.x
				bite_at = Vector2(clampf(target_x, home_world.x - MAX_APPROACH_LEFT,
					home_world.x + MAX_APPROACH_RIGHT), home_world.y)
				_enter("telegraph")
		"telegraph":
			global_position.x = lerpf(_burrow_from.x,
				bite_at.x, clampf(_phase_time / BURROW_TIME, 0.0, 1.0))
			if _phase_time >= BURROW_TIME:
				global_position = bite_at
				_enter("attack")
		"attack":
			if not _attack_hit and bite_contains(player.global_position):
				_attack_hit = true
				player.take_damage(ATTACK_DAMAGE, bite_at)
				# Lethal damage can call reset() synchronously.
				if phase != "attack":
					return
			if _phase_time >= BITE_TIME:
				_enter("exposed")
		"exposed":
			if _phase_time >= UNDERSIDE_TIME:
				_retreat_from = position
				_enter("idle")
	queue_redraw()


func _enter(next: String) -> void:
	phase = next
	_phase_time = 0.0
	_attack_hit = false
	phase_changed.emit(phase_name())


func _draw() -> void:
	if is_defeated:
		return
	var ink := Color(0.13, 0.12, 0.20)
	var armor := Color(0.77, 0.37, 0.40)
	var bright := Color(1.0, 0.68, 0.43)
	if phase == "telegraph" or phase == "attack":
		var outline := PackedVector2Array()
		for i in range(49):
			outline.append(to_local(bite_at) + Vector2.from_angle(TAU * float(i) / 48.0) * BITE_RADII)
		var bite_color := Color(1.0, 0.64, 0.24) if phase == "telegraph" else Color(1.0, 0.29, 0.22)
		draw_colored_polygon(PackedVector2Array(outline.slice(0, 48)), Color(bite_color, 0.20 if phase == "telegraph" else 0.48))
		draw_polyline(outline, bite_color, 3.0, true)
		if phase == "telegraph":
			draw_dashed_line(Vector2.ZERO, to_local(bite_at), bright, 3.0, 12.0, true)
			draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 32, bright, 4.0, true)
			draw_arc(Vector2.ZERO, 35.0, -0.35, 0.35, 12, bright, 3.0, true)
			return
	# Segmented shell with jaws curling apart to reveal the actual burst center.
	for i in range(5):
		var center := Vector2((i - 2) * 12, -12 + abs(i - 2) * 3)
		draw_circle(center, 13.0, ink)
		draw_circle(center + Vector2(0, -3), 9.0, armor)
	var jaw_gap := 16.0 if phase == "exposed" else 5.0
	for direction in [-1, 1]:
		var jaw := PackedVector2Array([Vector2(direction * 28, -7),
			Vector2(direction * jaw_gap, 12), Vector2(direction * 26, 24)])
		draw_polyline(jaw, bright, 5.0, true)
	if phase == "exposed":
		draw_circle(Vector2.ZERO, 13.0, Color(0.90, 1.0, 0.56))
		draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 32, Color(0.80, 1.0, 0.49), 3.0, true)
