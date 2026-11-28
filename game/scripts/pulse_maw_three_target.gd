class_name PulseMawThreeTarget
extends PulseMawTarget
## Presentation only. Stock target group, health and vulnerability are inherited.

var shell_stage := 0


func _draw() -> void:
	var open := phase == INHALE_PHASE
	var edge := Color("9cfbdd") if open else Color("edb8a2")
	var shell := Color("37202e")
	draw_circle(Vector2.ZERO, 43.0, Color("101d29"))
	draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 56, edge, 3.0, true)
	if open:
		var core := PackedVector2Array([Vector2(0, -20), Vector2(18, -1),
			Vector2(0, 21), Vector2(-18, -1)])
		draw_colored_polygon(core, Color("86ead9"))
		draw_circle(Vector2(0, -1), 7.0, Color("f5ffff"))
	for side in [-1.0, 1.0]:
		var lift := 17.0 if open else 0.0
		var spread := 1.0 + 0.045 * (shell_stage - 1)
		var points := PackedVector2Array()
		for p in [Vector2(0, -14), Vector2(18, -31), Vector2(32, -23), Vector2(43, -3),
				Vector2(33, 24), Vector2(12, 33), Vector2(0, 14), Vector2(6, 0)]:
			points.append(Vector2((p.x * spread + lift) * side, p.y))
		draw_colored_polygon(points, shell)
		points.append(points[0])
		draw_polyline(points, edge, 2.5, true)
	if not open:
		_draw_crown(edge)
	for i in 3:
		draw_circle(Vector2(-15 + i * 15, 59), 4.5, edge if i < health else Color("43555a"))


func _draw_crown(edge: Color) -> void:
	match shell_stage:
		1: # Crested: one tall central fin.
			draw_polyline(PackedVector2Array([Vector2(-8, -33), Vector2(0, -62),
				Vector2(8, -33)]), edge, 3.0, true)
		2: # Forked: outward vanes, with a conspicuous central gap.
			for side in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([Vector2(8 * side, -31),
					Vector2(25 * side, -58), Vector2(31 * side, -26)]), edge, 3.0, true)
		3: # Trident: three short, squared ridges.
			for x in [-21.0, 0.0, 21.0]:
				draw_polyline(PackedVector2Array([Vector2(x - 5, -31), Vector2(x - 5, -54),
					Vector2(x + 5, -54), Vector2(x + 5, -31)]), edge, 3.0, true)
