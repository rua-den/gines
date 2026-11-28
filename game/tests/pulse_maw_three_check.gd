extends SceneTree
## Real scene/actor integration for the isolated three-beat encounter.

const SCENE := preload("res://scenes/pulse_maw_three_beat.tscn")
const READY := PulseMawPilot.READY_SECONDS
const WARN := PulseMawPilot.WARN_SECONDS
const BEAT := PulseMawPilot.BEAT_SECONDS
const INHALE := PulseMawPilot.INHALE_SECONDS
const RADIUS := PulseMawPilot.HIT_RADIUS
const END_EDGE := 0.005

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(name: String, value: bool) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print("[PULSE_THREE_TEST] %s %s" % ["PASS" if value else "FAIL", name])


func _run() -> void:
	var pilot := SCENE.instantiate() as PulseMawThreeBeat
	root.add_child(pilot)
	pilot.set_process(false)
	var valid := pilot._pack_valid and pilot.boss is PulseMawThreeTarget and pilot.player != null
	_check("genuine strict archive resources available through three-beat scene", valid)
	if not valid:
		quit(1)
		return
	_check("missing-pack negative rejected", pilot.validate_pack("res://does-not-exist") == "missing manifest.json")
	_sequence_edges(pilot)
	_hitch_gate(pilot)
	await _pause_and_retry(pilot)
	await _live_route(pilot)
	print("PULSE_THREE_RESULT: %s (%d passed, %d failed)" % ["PASS" if failed == 0 else "FAIL", passed, failed])
	pilot.set_process(false)
	pilot.retry()
	pilot.queue_free()
	for _frame in 8:
		OS.delay_msec(30)
		await process_frame
	quit(0 if failed == 0 else 1)


func _sequence_edges(pilot: PulseMawThreeBeat) -> void:
	var p := pilot.player
	var target := pilot.boss
	var centers: Array[Vector2] = [Vector2(330, 270), Vector2(410, 240), Vector2(520, 300)]
	var locks_correct := true
	var timing_correct := true
	var one_eval_and_cue := true
	var outside_window_closed := true
	var shell_states := true
	pilot.step_timeline(READY - END_EDGE)
	timing_correct = timing_correct and pilot.phase == PulseMawPilot.Phase.READY
	p.global_position = centers[0]
	pilot.step_timeline(END_EDGE)
	for i in 3:
		timing_correct = timing_correct and pilot.phase == PulseMawPilot.Phase.WARN and pilot.beat_index == i + 1
		locks_correct = locks_correct and pilot.warning_center == centers[i]
		shell_states = shell_states and (target as PulseMawThreeTarget).shell_stage == i + 1
		outside_window_closed = outside_window_closed and not target.take_damage(1) and pilot.inhale_windows == 0
		p.global_position = centers[i] + Vector2(RADIUS + (1.0 if i == 1 else 0.0), 0.0)
		p._invuln = 0.4 if i == 2 else 0.0
		pilot.step_timeline(WARN - END_EDGE)
		timing_correct = timing_correct and pilot.phase == PulseMawPilot.Phase.WARN
		locks_correct = locks_correct and pilot.warning_center == centers[i]
		pilot.step_timeline(END_EDGE)
		timing_correct = timing_correct and pilot.phase == PulseMawPilot.Phase.BEAT
		one_eval_and_cue = one_eval_and_cue and pilot.beat_player.playing
		outside_window_closed = outside_window_closed and not target.take_damage(1)
		pilot.step_timeline(BEAT - END_EDGE)
		timing_correct = timing_correct and pilot.phase == PulseMawPilot.Phase.BEAT
		one_eval_and_cue = one_eval_and_cue and pilot.evaluations_by_beat[i] == 1 and pilot.cues_by_beat[i] == 1
		if i < 2:
			p.global_position = centers[i + 1]
		pilot.step_timeline(END_EDGE)
	_check("strict READY / WARN / BEAT phase edges and no early inhale", timing_correct and pilot.phase == PulseMawPilot.Phase.INHALE)
	_check("fresh locked centers remain fixed within each warning", locks_correct and pilot.locked_centers == centers)
	_check("shell ordinal advances 1, 2, 3 without changing geometry", shell_states)
	_check("edge hit, outside safe, and invulnerable stock player protected", pilot.player_hits_by_beat == [true, false, false] and p.health == PlayerController.MAX_HEALTH - 1)
	_check("exactly one hit evaluation and imported audio start per beat", one_eval_and_cue and pilot.evaluations_by_beat == [1, 1, 1] and pilot.cues_by_beat == [1, 1, 1])
	_check("target rejects damage until the third beat finishes", outside_window_closed and pilot.inhale_windows == 1)
	# PlayerController still owns range, cooldown, and energy. Force the stock
	# clock to known setup values only when isolating each rejection case.
	p.global_position = target.global_position + Vector2(PlayerController.BURST_RANGE + 1.0, 0.0)
	p._burst_cooldown = 0.0
	p.energy = PlayerController.MAX_ENERGY
	var out_of_range := p.spike_burst() and target.accepted_hits == 0
	p.global_position = target.global_position - Vector2(100, 0)
	p._burst_cooldown = 0.0
	p.energy = 0.0
	var starved := not p.spike_burst() and target.accepted_hits == 0
	p.energy = PlayerController.MAX_ENERGY
	var accepted := p.spike_burst() and target.accepted_hits == 1 and p.energy == PlayerController.MAX_ENERGY - PlayerController.BURST_ENERGY_COST
	var cooldown_retained := not p.spike_burst()
	p._burst_cooldown = 0.0
	var repeated_refused := p.spike_burst() and target.accepted_hits == 1
	_check("real Burst honors range, energy, cooldown and exactly one accepted hit", out_of_range and starved and accepted and cooldown_retained and repeated_refused)
	pilot.step_timeline(INHALE - END_EDGE)
	var held_window := pilot.phase == PulseMawPilot.Phase.INHALE
	pilot.step_timeline(END_EDGE)
	_check("only one 1.40 second inhale, then closed READY", held_window and pilot.inhale_windows == 1
		and pilot.phase == PulseMawPilot.Phase.READY and pilot.cycle_number == 1 and not target.take_damage(1))


func _hitch_gate(pilot: PulseMawThreeBeat) -> void:
	pilot.retry()
	pilot.step_timeline(11.0)
	_check("large render hitch cannot fast-forward unseen attacks", pilot.phase == PulseMawPilot.Phase.WARN
		and pilot.beat_index == 1 and pilot.evaluations_by_beat == [0] and pilot.cues_by_beat == [0]
		and pilot.phase_elapsed <= PulseMawThreeBeat.MAX_CARRY_SECONDS)


func _pause_and_retry(pilot: PulseMawThreeBeat) -> void:
	pilot.retry()
	pilot.step_timeline(READY)
	pilot.step_timeline(WARN)
	pilot.step_timeline(BEAT)
	pilot.step_timeline(0.12)
	var second_warn := pilot.beat_index == 2 and pilot.phase == PulseMawPilot.Phase.WARN
	var p := pilot.player
	p.demo_active = true
	p.demo_dir = Vector2.RIGHT
	pilot.set_paused(true)
	var start_pos := p.global_position
	var start_frame := pilot.telegraph_sprite.frame
	var start_clock := pilot.phase_elapsed
	var start_center := pilot.warning_center
	for _frame in 12:
		await physics_frame
	pilot.step_timeline(2.0)
	_check("mid-sequence pause freezes player, sprite and warning clock", second_warn and p.global_position == start_pos
		and pilot.telegraph_sprite.frame == start_frame and pilot.phase_elapsed == start_clock and pilot.warning_center == start_center)
	pilot.set_paused(false)
	pilot.step_timeline(WARN)
	var cue_started := pilot.beat_player.playing and pilot.beat_index == 2 and pilot.phase == PulseMawPilot.Phase.BEAT
	p.nutrition = 37.0
	p.demo_attack_pressed = true
	pilot.retry()
	_check("mid-sequence retry cancels cues, lock and queued demo input but keeps progression",
		cue_started and not pilot.beat_player.playing and not pilot.telegraph_sprite.visible and not p.demo_attack_pressed
		and pilot.beat_index == 0 and pilot.phase == PulseMawPilot.Phase.READY and pilot.phase_elapsed == 0.0
		and pilot.locked_centers.is_empty() and pilot.evaluations_by_beat.is_empty() and pilot.cues_by_beat.is_empty()
		and p.evolved and p.nutrition == 37.0 and p.position == Vector2(330, 270))


func _live_route(pilot: PulseMawThreeBeat) -> void:
	pilot.retry()
	# The actual cue is still requested three times, but audibility is not
	# coupled to input, dodge timing, or the vulnerability window.
	pilot.beat_player.volume_db = -80.0
	var route := PulseMawThreeDemoInput.new()
	pilot.set_process(true)
	for _frame in 360:
		await process_frame
		route.drive(pilot)
		if pilot.cycle_number == 1:
			break
	pilot.set_process(false)
	_check("playable entry drives three directional dodges and one accepted inhale Burst", route.achieved(pilot))
	_check("complete route is unchanged with muted beat cue", pilot.beat_player.volume_db == -80.0
		and pilot.cues_by_beat == [1, 1, 1] and route.achieved(pilot))
