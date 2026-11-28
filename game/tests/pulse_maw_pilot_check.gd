extends SceneTree
## Focused named runtime gates for the isolated one-cycle Pulse Maw pilot.
## Run: godot --headless --audio-driver Dummy --path game --script res://tests/pulse_maw_pilot_check.gd

const PILOT_SCENE := "res://scenes/pulse_maw_pilot.tscn"
var _passed := 0
var _failed := 0
var _pilot: PulseMawPilot


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, ok: bool, detail := "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("[PULSE_MAW_TEST] %s %s %s" % ["PASS" if ok else "FAIL", label, detail])


func _run() -> void:
	_pilot = load(PILOT_SCENE).instantiate() as PulseMawPilot
	root.add_child(_pilot)
	await process_frame
	_pilot.set_process(false)
	var pack_ok := _pilot._pack_valid and _pilot.validate_pack() == "" and _pilot.validate_loaded_resources() == ""
	_check("strict genuine pack import", pack_ok, _pilot._pack_error)
	# Keep deterministic gameplay gates runnable even while the genuine asset
	# archive is outstanding. This synthetic logic fixture is never asset or
	# rendered evidence; strict asset integration remains a required test gate.
	if not pack_ok:
		_pilot.player = load("res://scenes/player.tscn").instantiate() as PlayerController
		_pilot.player.position = Vector2(330, 270)
		_pilot.player.process_mode = Node.PROCESS_MODE_PAUSABLE
		_pilot.add_child(_pilot.player)
		_pilot.player.restore_evolved(true)
		_pilot.boss = PulseMawTarget.new()
		_pilot.boss.position = Vector2(700, 270)
		_pilot.add_child(_pilot.boss)
	_pilot._pack_valid = true
	_check("missing pack is rejected", _pilot.validate_pack("/tmp/pulse-maw-intentionally-missing").contains("missing manifest"))
	_case_warning_center_locks()
	_case_outside_circle_is_safe()
	_case_impact_is_single_and_inside_only()
	_case_exact_one_cycle_timing()
	await _case_boss_damage_is_inhale_only_once()
	await _case_pause_and_retry_cancel_stale_state()
	await _case_low_energy_recovers()
	print("PULSE_MAW_PILOT RESULT: %s (%d passed, %d failed)" % ["PASS" if _failed == 0 else "FAIL", _passed, _failed])
	await create_timer(0.5).timeout
	_pilot.free()
	quit(0 if _failed == 0 else 1)


func _case_warning_center_locks() -> void:
	_pilot.player.position = Vector2(300, 250)
	_pilot.phase_elapsed = 0.0
	_pilot._start_warning()
	var locked := _pilot.warning_center
	_pilot.player.position = Vector2(600, 250)
	_pilot.step_timeline(PulseMawPilot.WARN_SECONDS - 0.01)
	_check("warning center remains locked after player moves", _pilot.warning_center == locked and _pilot.phase == PulseMawPilot.Phase.WARN)


func _case_outside_circle_is_safe() -> void:
	_pilot.player.revive()
	_pilot.player._invuln = 0.0
	_pilot.warning_center = Vector2(300, 250)
	_pilot.player.global_position = _pilot.warning_center + Vector2(PulseMawPilot.HIT_RADIUS + 0.01, 0)
	_pilot._resolve_beat()
	_check("outside-radius negative: player takes no damage", not _pilot.last_player_hit and _pilot.player.health == PlayerController.MAX_HEALTH)


func _case_impact_is_single_and_inside_only() -> void:
	_pilot.player.revive()
	_pilot.player._invuln = 0.0
	_pilot.player.global_position = Vector2(300, 250)
	_pilot._start_warning()
	_pilot.player.global_position = _pilot.warning_center + Vector2(PulseMawPilot.HIT_RADIUS, 0)
	_pilot._resolve_beat()
	_pilot._resolve_beat()
	_check("boundary is inside and one beat resolves one hit", _pilot.last_player_hit and _pilot.player.health == PlayerController.MAX_HEALTH - 1 and _pilot.beat_evaluations == 1)


func _case_exact_one_cycle_timing() -> void:
	_pilot.player.revive()
	_pilot.player._invuln = 0.0
	_pilot.player.position = Vector2(300, 250)
	_pilot._start_cycle()
	_pilot.step_timeline(PulseMawPilot.READY_SECONDS)
	var warned := _pilot.phase == PulseMawPilot.Phase.WARN and _pilot.warning_center == Vector2(300, 250)
	_pilot.player.position += Vector2(PulseMawPilot.HIT_RADIUS + 1.0, 0)
	_pilot.step_timeline(PulseMawPilot.WARN_SECONDS)
	var beated := _pilot.phase == PulseMawPilot.Phase.BEAT and _pilot.beat_evaluations == 1 and not _pilot.last_player_hit
	_pilot.step_timeline(PulseMawPilot.BEAT_SECONDS)
	var inhale := _pilot.phase == PulseMawPilot.Phase.INHALE
	_pilot.step_timeline(PulseMawPilot.INHALE_SECONDS)
	_check("one game-clock cycle follows READY/WARN/BEAT/1.4s INHALE", warned and beated and inhale and _pilot.phase == PulseMawPilot.Phase.READY and _pilot.cycle_number == 1)


func _case_boss_damage_is_inhale_only_once() -> void:
	_pilot.boss.reset_target()
	_pilot.player.position = _pilot.boss.position - Vector2(80, 0)
	_pilot.player.restore_evolved(true)
	_pilot.player.energy = 3.0
	_pilot.player._burst_cooldown = 0.0
	_pilot._set_phase(PulseMawPilot.Phase.WARN)
	var energy_before: float = _pilot.player.energy
	var outside_fired: bool = _pilot.player.spike_burst()
	var outside_blocked := _pilot.boss.health == 3 and is_equal_approx(_pilot.player.energy, energy_before - PlayerController.BURST_ENERGY_COST)
	_pilot.player._burst_cooldown = 0.0
	_pilot._set_phase(PulseMawPilot.Phase.INHALE)
	_pilot.player.energy = 0.0
	var starved := not _pilot.player.spike_burst() and _pilot.boss.health == 3
	_pilot.player.energy = 3.0
	_pilot.player.position = _pilot.boss.position - Vector2(PlayerController.BURST_RANGE + 1.0, 0)
	_pilot.player._burst_cooldown = 0.0
	var out_of_range_fired: bool = _pilot.player.spike_burst()
	var out_of_range_blocked := _pilot.boss.health == 3
	_pilot.player.position = _pilot.boss.position - Vector2(80, 0)
	_pilot.player.energy = 2.0
	_pilot.player._burst_cooldown = 0.0
	_pilot._set_phase(PulseMawPilot.Phase.INHALE)
	var accepted: bool = _pilot.player.spike_burst()
	var damage_after_first := _pilot.boss.health
	var immediate_duplicate := _pilot.player.spike_burst()
	var duplicate := _pilot.boss.take_damage(1)
	_check("real player burst honors inhale, range, energy and cooldown; target accepts one hit", outside_fired and outside_blocked and starved and out_of_range_fired and out_of_range_blocked and accepted and not immediate_duplicate and not duplicate and damage_after_first == 2 and _pilot.boss.health == 2 and _pilot.boss.accepted_hits == 1)


func _case_pause_and_retry_cancel_stale_state() -> void:
	_pilot._set_phase(PulseMawPilot.Phase.WARN)
	_pilot.player.velocity = Vector2.ZERO
	_pilot.player.global_position = Vector2(330, 270)
	_pilot.phase_elapsed = 0.7
	for _frame in 12: await process_frame
	var frame_before := _pilot.telegraph_sprite.frame if _pilot.telegraph_sprite != null else 0
	Input.action_press("move_right")
	_pilot.set_paused(true)
	_pilot.step_timeline(2.0)
	var pos_before := _pilot.player.global_position
	for _frame in 12: await physics_frame
	var physics_frozen := _pilot.player.global_position == pos_before
	var sprite_frozen := true
	if _pilot.telegraph_sprite != null:
		sprite_frozen = _pilot.telegraph_sprite.frame == frame_before
	var frozen := is_equal_approx(_pilot.phase_elapsed, 0.7) and _pilot.phase == PulseMawPilot.Phase.WARN and physics_frozen and sprite_frozen
	_pilot.set_paused(false)
	for _frame in 3: await physics_frame
	var resumed := _pilot.player.global_position.x > pos_before.x
	Input.action_release("move_right")
	_pilot._set_phase(PulseMawPilot.Phase.BEAT)
	var audio_frozen := true
	if _pilot.beat_player != null:
		await process_frame
		var audio_before := _pilot.beat_player.get_playback_position()
		var audio_was_playing := _pilot.beat_player.playing
		_pilot.set_paused(true)
		# Let the mixer drain the already-submitted buffer before recording the
		# paused position; playback can advance by a few milliseconds at pause.
		await create_timer(0.03, true, false, true).timeout
		var audio_pause_settled := _pilot.beat_player.get_playback_position()
		var stream_paused := _pilot.beat_player.stream_paused
		await create_timer(0.12, true, false, true).timeout
		# Dummy can report one last 512-sample mixer quantum (~11.61 ms at
		# 44.1 kHz) even after settling. Allow 20 ms, not the full 120 ms.
		var paused_delta := absf(_pilot.beat_player.get_playback_position() - audio_pause_settled)
		audio_frozen = (
			audio_was_playing and stream_paused and _pilot.beat_player.stream_paused
			and audio_pause_settled >= audio_before and paused_delta <= 0.02
		)
	_pilot.set_paused(false)
	_pilot.player.nutrition = 19.0
	_pilot.player._invuln = 0.0
	_pilot.player.take_damage(1, _pilot.boss.global_position)
	var player_cue_started := false
	for child in _pilot.player.get_children():
		if child is AudioStreamPlayer and child.name.begins_with("GeneratedAudio_"):
			player_cue_started = player_cue_started or (child as AudioStreamPlayer).playing
	_pilot.retry()
	var clean := _pilot.phase == PulseMawPilot.Phase.READY and _pilot.phase_elapsed == 0.0 and not _pilot.paused and _pilot.warning_center == Vector2.ZERO and _pilot.boss.health == 3
	var kept := _pilot.player.evolved and is_equal_approx(_pilot.player.nutrition, 19.0)
	var visuals_clean := (_pilot.telegraph_sprite == null or not _pilot.telegraph_sprite.visible) and (_pilot.beat_player == null or not _pilot.beat_player.playing)
	var player_cue_clean := true
	for child in _pilot.player.get_children():
		if child is AudioStreamPlayer and child.name.begins_with("GeneratedAudio_"):
			player_cue_clean = player_cue_clean and not (child as AudioStreamPlayer).playing
	_check("pause freezes real movement/sprite/audio and retry clears stale cues/state but preserves progression", frozen and resumed and audio_frozen and clean and kept and visuals_clean and player_cue_started and player_cue_clean)


func _case_low_energy_recovers() -> void:
	_pilot.player.energy = 0.0
	await physics_frame
	await physics_frame
	_check("zero-energy route recovers through normal player regeneration", _pilot.player.energy > 0.0 and not _pilot.player.dead)
