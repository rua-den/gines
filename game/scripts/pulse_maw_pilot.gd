class_name PulseMawPilot
extends Node2D
## Opt-in, one-cycle gameplay proof for the Pulse Maw telegraph contract.
## This is deliberately not wired into Map04 or the campaign.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PACK_ROOT := "res://assets/genesis/pulse_maw"
const MANIFEST_PATH := PACK_ROOT + "/manifest.json"
const TELEGRAPH_RESOURCE := PACK_ROOT + "/telegraph.tres"
const BEAT_AUDIO := PACK_ROOT + "/beat.wav"
const TELEGRAPH_IMAGE := PACK_ROOT + "/telegraph.png"

const WARN_SECONDS := 0.80
const BEAT_SECONDS := 0.20
const INHALE_SECONDS := 1.40
const READY_SECONDS := 0.40
const HIT_RADIUS := 120.0
const PLAYER_DAMAGE := 1
const PILOT_SAFE_MIN := Vector2(140.0, 145.0)
const PILOT_SAFE_MAX := Vector2(820.0, 395.0)

const BG := Color("07151c")
const TEXT := Color("eff9f7")
const WARN := Color("ffd84d")
const BEAT := Color("fff5d6")
const INHALE := Color("62f1c6")
const MUTED := Color("84a4ab")

enum Phase { READY, WARN, BEAT, INHALE }

var player: PlayerController
var boss: PulseMawTarget
var phase: Phase = Phase.READY
var phase_elapsed := 0.0
var warning_center := Vector2.ZERO
var paused := false
var marker_label: Label
var status_label: Label
var telegraph_sprite: AnimatedSprite2D
var beat_player: AudioStreamPlayer
var last_player_hit := false
var beat_resolved := false
var beat_evaluations := 0
var cycle_number := 0
var _pack_valid := false
var _pack_error := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pack_error = validate_pack(PACK_ROOT)
	if _pack_error.is_empty():
		_pack_error = validate_loaded_resources()
	_pack_valid = _pack_error.is_empty()
	if not _pack_valid:
		push_error("PULSE_MAW_PACK_INVALID: " + _pack_error)
		return
	_build_arena()
	_start_cycle()


func _build_arena() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.position = Vector2.ZERO
	bg.size = Vector2(960, 540)
	bg.z_index = -20
	add_child(bg)
	player = load(PLAYER_SCENE).instantiate() as PlayerController
	player.name = "PilotPlayer"
	player.position = Vector2(330, 270)
	player.demo_active = false
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	# The encounter pilot assumes the M3 offensive form so it tests boss timing,
	# not evolution progression. This does not touch a save or campaign state.
	add_child(player)
	player.restore_evolved(true)
	boss = PulseMawTarget.new()
	boss.name = "PulseMaw"
	boss.position = Vector2(700, 270)
	add_child(boss)
	var canvas := CanvasLayer.new()
	canvas.name = "PilotHUD"
	add_child(canvas)
	marker_label = Label.new()
	marker_label.position = Vector2(24, 20)
	marker_label.add_theme_font_size_override("font_size", 20)
	marker_label.add_theme_color_override("font_color", TEXT)
	canvas.add_child(marker_label)
	status_label = Label.new()
	status_label.position = Vector2(24, 484)
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", MUTED)
	status_label.text = "Move: WASD / arrows    Burst: J    Pause: P    Retry: R"
	canvas.add_child(status_label)
	telegraph_sprite = AnimatedSprite2D.new()
	telegraph_sprite.name = "GeneratedTelegraph"
	telegraph_sprite.sprite_frames = load(TELEGRAPH_RESOURCE) as SpriteFrames
	telegraph_sprite.process_mode = Node.PROCESS_MODE_PAUSABLE
	telegraph_sprite.visible = false
	telegraph_sprite.z_index = 4
	add_child(telegraph_sprite)
	beat_player = AudioStreamPlayer.new()
	beat_player.name = "GeneratedBeatCue"
	beat_player.stream = load(BEAT_AUDIO) as AudioStream
	beat_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(beat_player)


func _process(delta: float) -> void:
	if player == null or boss == null:
		return
	if Input.is_action_just_pressed("pause"):
		set_paused(not paused)
	if paused:
		return
	step_timeline(delta)
	_constrain_preview_bounds()
	_update_view()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		retry()


## Public deterministic seam: production and tests use the same game-clock steps.
func step_timeline(delta: float) -> void:
	if not _pack_valid or paused or delta <= 0.0:
		return
	phase_elapsed += delta
	while true:
		match phase:
			Phase.READY:
				if phase_elapsed < READY_SECONDS: break
				phase_elapsed -= READY_SECONDS
				_start_warning()
			Phase.WARN:
				if phase_elapsed < WARN_SECONDS: break
				phase_elapsed -= WARN_SECONDS
				_resolve_beat()
				_set_phase(Phase.BEAT)
			Phase.BEAT:
				if phase_elapsed < BEAT_SECONDS: break
				phase_elapsed -= BEAT_SECONDS
				_set_phase(Phase.INHALE)
			Phase.INHALE:
				if phase_elapsed < INHALE_SECONDS: break
				phase_elapsed -= INHALE_SECONDS
				_set_phase(Phase.READY)
				cycle_number += 1
		if phase_elapsed < 0.000001:
			break


func _start_cycle() -> void:
	cycle_number = 0
	phase_elapsed = 0.0
	_set_phase(Phase.READY)


func _start_warning() -> void:
	# Snapshot once. Never recomputed in process or presentation code.
	warning_center = player.global_position
	last_player_hit = false
	beat_resolved = false
	beat_evaluations = 0
	boss.phase = Phase.WARN
	_set_phase(Phase.WARN)


func _resolve_beat() -> void:
	# The simulation clock owns hit evaluation; audio and sprite frames do not.
	if beat_resolved:
		return
	beat_resolved = true
	beat_evaluations += 1
	if player.global_position.distance_to(warning_center) <= HIT_RADIUS:
		last_player_hit = player.take_damage(PLAYER_DAMAGE, boss.global_position)
	else:
		last_player_hit = false


func _set_phase(next: Phase) -> void:
	phase = next
	if boss != null:
		if next == Phase.INHALE:
			boss.begin_inhale()
		else:
			boss.phase = next
			boss.queue_redraw()
	var code := phase_name(next)
	print("[PULSE_MAW][PHASE] %s cycle=%d center=(%.1f,%.1f)" % [code, cycle_number, warning_center.x, warning_center.y])
	if marker_label != null:
		marker_label.text = _phase_copy(next)
	if telegraph_sprite != null:
		telegraph_sprite.visible = next == Phase.WARN
		if next == Phase.WARN:
			telegraph_sprite.global_position = warning_center
			telegraph_sprite.stop()
			telegraph_sprite.frame = 0
			telegraph_sprite.frame_progress = 0.0
			telegraph_sprite.play(&"default")
		elif telegraph_sprite.is_playing():
			telegraph_sprite.stop()
	if next == Phase.BEAT and beat_player != null:
		beat_player.play()
	queue_redraw()


func phase_name(value: Phase) -> String:
	match value:
		Phase.READY: return "READY"
		Phase.WARN: return "WARN"
		Phase.BEAT: return "BEAT"
		Phase.INHALE: return "INHALE"
	return "UNKNOWN"


func _phase_copy(value: Phase) -> String:
	match value:
		Phase.READY: return "PULSE MAW  •  READY"
		Phase.WARN: return "WARNING — MOVE OUT OF THE LOCKED RING"
		Phase.BEAT: return "BEAT — DODGE RESOLVED"
		Phase.INHALE: return "INHALE — HIT NOW (J)"
	return "PULSE MAW"


func _update_view() -> void:
	queue_redraw()


func _constrain_preview_bounds() -> void:
	# Keep the full locked ring in the opt-in preview viewport without changing
	# any canonical Map04 collision or geometry.
	var old := player.global_position
	var bounded := Vector2(clampf(old.x, PILOT_SAFE_MIN.x, PILOT_SAFE_MAX.x), clampf(old.y, PILOT_SAFE_MIN.y, PILOT_SAFE_MAX.y))
	if bounded != old:
		player.global_position = bounded
		if not is_equal_approx(old.x, bounded.x): player.velocity.x = 0.0
		if not is_equal_approx(old.y, bounded.y): player.velocity.y = 0.0


func _draw() -> void:
	# Frame-independent, accessible semantic telegraph held until the impact.
	if phase == Phase.WARN:
		draw_arc(warning_center, HIT_RADIUS, 0.0, TAU, 80, WARN, 5.0, true)
		draw_arc(warning_center, HIT_RADIUS - 9.0, 0.0, TAU, 80, Color(WARN, 0.45), 2.0, true)
		_draw_cross(warning_center, WARN)
	elif phase == Phase.BEAT:
		draw_circle(warning_center, HIT_RADIUS, Color(BEAT, 0.28))
		draw_arc(warning_center, HIT_RADIUS, 0.0, TAU, 80, BEAT, 8.0, true)
		_draw_cross(warning_center, BEAT)
	elif phase == Phase.INHALE:
		draw_arc(boss.position, PlayerController.BURST_RANGE, 0.0, TAU, 80, INHALE, 4.0, true)


func _draw_cross(center: Vector2, color: Color) -> void:
	draw_line(center + Vector2(-12, 0), center + Vector2(12, 0), color, 3.0, true)
	draw_line(center + Vector2(0, -12), center + Vector2(0, 12), color, 3.0, true)


func set_paused(value: bool) -> void:
	paused = value
	get_tree().paused = value
	if status_label != null:
		status_label.text = "PAUSED — press P to resume    Retry: R" if paused else "Move: WASD / arrows    Burst: J    Pause: P    Retry: R"


func retry() -> void:
	if player == null or boss == null:
		return
	# Reset timeline and transient presentation, but deliberately preserve the
	# player's evolved flag and nutrition.
	var had_evolved := player.evolved
	var nutrition_before := player.nutrition
	if telegraph_sprite != null:
		telegraph_sprite.stop()
		telegraph_sprite.visible = false
	if beat_player != null:
		beat_player.stop()
	for child in player.get_children():
		if child is AudioStreamPlayer and child.name.begins_with("GeneratedAudio_"):
			(child as AudioStreamPlayer).stop()
	player.position = Vector2(330, 270)
	player.revive()
	if had_evolved:
		player.restore_evolved(true)
	player.nutrition = nutrition_before
	boss.reset_target()
	paused = false
	warning_center = Vector2.ZERO
	phase_elapsed = 0.0
	last_player_hit = false
	beat_resolved = false
	beat_evaluations = 0
	cycle_number = 0
	_set_phase(Phase.READY)
	get_tree().paused = false
	queue_redraw()


## Returns an empty string only when every pack file/path/hash/metadata is valid.
## Supplying a different root is used by the named missing-pack negative test.
func validate_pack(root: String = PACK_ROOT) -> String:
	var manifest_file := root.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_file): return "missing manifest.json"
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(manifest_file))
	if typeof(parsed) != TYPE_DICTIONARY: return "manifest is not a JSON object"
	var manifest: Dictionary = parsed
	if manifest.get("schema_version") != 1: return "schema_version must be 1"
	if manifest.get("pack_id") != "pulse_maw_pilot": return "pack_id mismatch"
	var seed_value = manifest.get("seed")
	if (typeof(seed_value) != TYPE_INT and typeof(seed_value) != TYPE_FLOAT) or not is_finite(float(seed_value)) or float(seed_value) <= 0.0 or floorf(float(seed_value)) != float(seed_value):
		return "seed must be a positive integer"
	if str(manifest.get("generator_commit", "")).length() != 40: return "generator_commit must be 40 hex characters"
	for c in str(manifest.get("generator_commit", "")):
		if "0123456789abcdef".find(c.to_lower()) < 0: return "generator_commit must be hex"
	var files: Dictionary = {}
	var file_ids: Dictionary = {}
	var entries = manifest.get("files", [])
	if typeof(entries) != TYPE_ARRAY: return "files must be an array"
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY: return "invalid file record"
		var rel := str(entry.get("path", ""))
		var file_id := str(entry.get("id", ""))
		if rel.is_empty() or rel.begins_with("/") or rel.contains("..") or rel.contains("\\"):
			return "unsafe file path"
		if files.has(rel) or file_ids.has(file_id): return "duplicate manifest path or logical id"
		files[rel] = str(entry.get("sha256", ""))
		file_ids[file_id] = rel
	var required := ["assets/genesis/pulse_maw/telegraph.png", "assets/genesis/pulse_maw/telegraph.tres", "assets/genesis/pulse_maw/beat.wav"]
	if files.size() != required.size(): return "manifest must list exactly the three pilot files"
	if file_ids != {"telegraph": required[0], "telegraph_frames": required[1], "beat": required[2]}: return "manifest file ids or paths mismatch"
	for rel in required:
		if not files.has(rel): return "manifest omits " + rel
		var abs_path := ProjectSettings.globalize_path("res://" + rel) if root.begins_with("res://") else root.path_join(rel)
		if not FileAccess.file_exists(abs_path): return "missing " + rel
		var expected_hash := str(files[rel])
		if expected_hash.length() != 64: return "invalid SHA256 " + rel
		for character in expected_hash:
			if "0123456789abcdef".find(character) < 0: return "invalid SHA256 " + rel
		if FileAccess.get_sha256(abs_path) != expected_hash: return "SHA256 mismatch " + rel
	var visuals = manifest.get("visual", manifest.get("visual_metadata", {}))
	if typeof(visuals) != TYPE_DICTIONARY: return "visual metadata missing"
	var anchor = visuals.get("anchor")
	if typeof(anchor) != TYPE_ARRAY or anchor.size() != 2 or anchor[0] != 128 or anchor[1] != 128: return "telegraph anchor metadata mismatch"
	if visuals.get("frame_width") != 256 or visuals.get("frame_height") != 256 or visuals.get("frames") != 8 or visuals.get("fps") != 12 or visuals.get("loop") != false: return "telegraph metadata mismatch"
	var audio = manifest.get("audio", manifest.get("audio_metadata", {}))
	if typeof(audio) != TYPE_DICTIONARY: return "audio metadata missing"
	if audio.get("channels") != 1 or audio.get("sample_rate") != 44100: return "beat metadata mismatch"
	return ""


func validate_loaded_resources() -> String:
	var tres_text := FileAccess.get_file_as_string(TELEGRAPH_RESOURCE)
	if not tres_text.contains("res://assets/genesis/pulse_maw/telegraph.png"):
		return "telegraph.tres references unexpected texture path"
	var frames := load(TELEGRAPH_RESOURCE) as SpriteFrames
	if frames == null or not frames.has_animation(&"default"):
		return "telegraph.tres is not usable SpriteFrames"
	if frames.get_frame_count(&"default") != 8 or frames.get_animation_speed(&"default") != 12.0 or frames.get_animation_loop(&"default"):
		return "telegraph animation does not match 8 frames at 12fps, non-loop"
	var image := load(TELEGRAPH_IMAGE) as Texture2D
	if image == null or image.get_width() != 2048 or image.get_height() != 256:
		return "telegraph texture must be 2048x256 (8 cells of 256x256)"
	for i in frames.get_frame_count(&"default"):
		var atlas := frames.get_frame_texture(&"default", i) as AtlasTexture
		if atlas == null or atlas.atlas == null or atlas.atlas.resource_path != TELEGRAPH_IMAGE or atlas.region.size != Vector2(256, 256) or atlas.region.position != Vector2(i * 256, 0):
			return "telegraph frame %d must match the expected horizontal 256x256 atlas cell" % i
	var wav := load(BEAT_AUDIO) as AudioStreamWAV
	if wav == null or wav.stereo or wav.mix_rate != 44100:
		return "beat.wav must import mono at 44100Hz"
	return ""
