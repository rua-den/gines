class_name PulseMawThreeBeat
extends PulseMawPilot
## Three-beat opt-in prototype. No writes or changes to the approved one-beat pilot.

const BEAT_COUNT := 3
const FORM_NAMES := ["CLOSED SHELL", "CRESTED", "FORKED", "TRIDENT"]
# Keep short-tick remainder without allowing a stalled frame to consume
# multiple phases before the player sees them.
const MAX_CARRY_SECONDS := 1.0 / 60.0
const TIME_EPSILON := 0.000001

var beat_index := 0
var locked_centers: Array[Vector2] = []
var evaluations_by_beat: Array[int] = []
var cues_by_beat: Array[int] = []
var player_hits_by_beat: Array[bool] = []
var inhale_windows := 0
var counter_label: Label


func _build_arena() -> void:
	super._build_arena()
	var shell := PulseMawThreeTarget.new()
	shell.position = boss.position
	boss.free()
	boss = shell
	boss.name = "PulseMaw"
	add_child(boss)
	counter_label = Label.new()
	counter_label.position = Vector2(24, 52)
	counter_label.add_theme_font_size_override("font_size", 16)
	counter_label.add_theme_color_override("font_color", TEXT)
	marker_label.get_parent().add_child(counter_label)


func step_timeline(delta: float) -> void:
	if not _pack_valid or paused or delta <= 0.0:
		return
	var duration := READY_SECONDS
	match phase:
		Phase.WARN: duration = WARN_SECONDS
		Phase.BEAT: duration = BEAT_SECONDS
		Phase.INHALE: duration = INHALE_SECONDS
	phase_elapsed += delta
	if phase_elapsed + TIME_EPSILON < duration:
		return
	phase_elapsed = clampf(phase_elapsed - duration, 0.0, MAX_CARRY_SECONDS)
	match phase:
		Phase.READY:
			_reset_sequence()
			_warn_next_beat()
		Phase.WARN:
			_resolve_beat()
			_set_phase(Phase.BEAT)
		Phase.BEAT:
			if beat_index < BEAT_COUNT:
				_warn_next_beat()
			else:
				inhale_windows += 1
				_set_phase(Phase.INHALE)
		Phase.INHALE:
			cycle_number += 1
			beat_index = 0
			_set_phase(Phase.READY)


func _reset_sequence() -> void:
	beat_index = 0
	locked_centers.clear()
	evaluations_by_beat.clear()
	cues_by_beat.clear()
	player_hits_by_beat.clear()
	inhale_windows = 0


func _warn_next_beat() -> void:
	beat_index += 1
	# Use the parent to lock once and restart the exact generated warning.
	_start_warning()
	locked_centers.append(warning_center)
	evaluations_by_beat.append(0)
	cues_by_beat.append(0)
	player_hits_by_beat.append(false)


func _resolve_beat() -> void:
	if beat_resolved:
		return
	super._resolve_beat()
	evaluations_by_beat[beat_index - 1] += 1
	player_hits_by_beat[beat_index - 1] = last_player_hit


func _set_phase(next: Phase) -> void:
	super._set_phase(next)
	if next == Phase.BEAT:
		# One voice, actual start occurs once in the parent phase transition.
		cues_by_beat[beat_index - 1] += 1
	var shell := boss as PulseMawThreeTarget
	if shell != null:
		shell.shell_stage = beat_index
		shell.queue_redraw()
	if counter_label != null:
		var pips := ""
		for i in BEAT_COUNT:
			pips += ("◆  " if i < beat_index else "◇  ")
		var form: String = "EXPOSED CORE" if next == Phase.INHALE else FORM_NAMES[beat_index]
		counter_label.text = pips + "  %d / %d  •  %s" % [beat_index, BEAT_COUNT, form]
	print("[PULSE_THREE][PHASE] %s cycle=%d beat=%d center=(%.2f,%.2f)" % [
		phase_name(next), cycle_number, beat_index, warning_center.x, warning_center.y])


func _phase_copy(value: Phase) -> String:
	match value:
		Phase.READY: return "PULSE MAW   /   THREE BEATS"
		Phase.WARN: return "BEAT %d / %d   /   LOCKED WARNING — SWIM OUT" % [beat_index, BEAT_COUNT]
		Phase.BEAT:
			var outcome := "HIT" if last_player_hit else "IMPACT RESOLVED"
			return "BEAT %d / %d   /   %s" % [beat_index, BEAT_COUNT, outcome]
		Phase.INHALE: return "INHALE   /   CORE EXPOSED — BURST NOW (J)"
	return "PULSE MAW"


func _draw() -> void:
	super._draw()
	if phase != Phase.WARN and phase != Phase.BEAT:
		return
	# Strokes sit inside the exact damage radius and outlive the non-looping
	# Rust clip. Ring geometry and stock damage eligibility are unchanged.
	var color := WARN if phase == Phase.WARN else BEAT
	for i in beat_index:
		var rad := (float(i) - (beat_index - 1) * 0.5) * 0.25 - PI * 0.5
		var radial := Vector2.from_angle(rad)
		var center := warning_center + radial * (HIT_RADIUS - 22.0)
		var side := radial.orthogonal() * 6.0
		draw_polyline(PackedVector2Array([center - side, center + radial * 8.0,
			center + side, center - radial * 8.0, center - side]), color, 2.5, true)


func retry() -> void:
	_reset_sequence()
	if player != null:
		player.demo_dir = Vector2.ZERO
		player.demo_attack_pressed = false
	super.retry()
