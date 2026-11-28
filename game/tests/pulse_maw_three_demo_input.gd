class_name PulseMawThreeDemoInput
extends RefCounted
## Deterministic evidence route using the existing PlayerController demo inputs.
## No assignments to player movement, damage, phase, or game clock.

const DODGES := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
var fired := false


func drive(pilot: PulseMawThreeBeat) -> void:
	var player := pilot.player
	player.demo_active = true
	player.demo_dir = Vector2.ZERO
	if pilot.phase == PulseMawPilot.Phase.WARN:
		player.demo_dir = DODGES[pilot.beat_index - 1]
	elif pilot.phase == PulseMawPilot.Phase.INHALE and not fired:
		var to_boss := pilot.boss.global_position - player.global_position
		if to_boss.length() > 100.0:
			player.demo_dir = to_boss.normalized()
		else:
			player.demo_attack_pressed = true
			fired = true


func achieved(pilot: PulseMawThreeBeat) -> bool:
	var health_complete := pilot.player.health == PlayerController.MAX_HEALTH
	var movement_bounded := Rect2(PulseMawPilot.PILOT_SAFE_MIN, PulseMawPilot.PILOT_SAFE_MAX - PulseMawPilot.PILOT_SAFE_MIN).grow(0.01).has_point(pilot.player.position)
	return (fired and health_complete and movement_bounded and pilot.cycle_number == 1
		and pilot.player_hits_by_beat == [false, false, false]
		and pilot.evaluations_by_beat == [1, 1, 1] and pilot.cues_by_beat == [1, 1, 1]
		and pilot.inhale_windows == 1 and pilot.boss.accepted_hits == 1)
