class_name PulseMawTarget
extends Node2D
## Minimal opt-in boss target for the one-cycle pilot. No campaign wiring.

const INHALE_PHASE := 3 # PulseMawPilot.Phase.INHALE; avoids preload cycle.
var phase := 0
var health := 3
var accepted_hits := 0
var rejected_hits := 0
var accepted_this_inhale := false


func _ready() -> void:
	add_to_group("predator")
	queue_redraw()


func take_damage(amount: int) -> bool:
	if phase != INHALE_PHASE or accepted_this_inhale or amount <= 0 or health <= 0:
		rejected_hits += 1
		return false
	var applied := mini(amount, health)
	health -= applied
	accepted_hits += applied
	accepted_this_inhale = true
	queue_redraw()
	return true


func begin_inhale() -> void:
	phase = INHALE_PHASE
	accepted_this_inhale = false
	queue_redraw()


func reset_target() -> void:
	phase = 0
	health = 3
	accepted_hits = 0
	rejected_hits = 0
	accepted_this_inhale = false
	queue_redraw()


func _draw() -> void:
	# Temporary silhouette for functional readability; generated pack's authored
	# telegraph remains the visual centerpiece under review.
	var accent := Color("62f1c6") if phase == INHALE_PHASE else Color("b44f63")
	draw_circle(Vector2.ZERO, 44.0, Color("17282f"))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 48, accent, 5.0, true)
	var maw := PackedVector2Array([
		Vector2(-22, -18), Vector2(-4, -28), Vector2(18, -20), Vector2(30, 0),
		Vector2(16, 11), Vector2(0, 5), Vector2(-14, 12), Vector2(-28, 1)])
	draw_colored_polygon(maw, Color("e8e1c9"))
	draw_line(Vector2(-17, 14), Vector2(18, 14), accent, 4.0, true)
	for i in 3:
		var x := -9.0 + i * 9.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3, 10), Vector2(x + 3, 10), Vector2(x, 19)]), Color("f3eddb"))
	for i in 3:
		var col := Color("62f1c6") if i < health else Color("43555a")
		draw_circle(Vector2(-15 + i * 15, 58), 4.5, col)
