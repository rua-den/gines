extends SceneTree
## Windowed evidence from the opt-in scene and actual gameplay actor.
## Run with --fixed-fps 60 on a real display (Xvfb works).

const SCENE := preload("res://scenes/pulse_maw_three_beat.tscn")
const CAPTURE_SIZE := Vector2i(960, 540)
const WARN_SAMPLE := 0.75
const BEAT_SAMPLE := 0.08
const INHALE_SAMPLE := 0.95


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("PULSE_THREE_RENDER_FAIL: " + message)
	quit(1)


func _run() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		_fail("a real display renderer is required")
		return
	var output := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--pulse-evidence-dir="):
			output = argument.trim_prefix("--pulse-evidence-dir=")
	if not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):
		_fail("provide an existing absolute --pulse-evidence-dir")
		return
	var movie_dir := output.path_join("movie-frames")
	if DirAccess.make_dir_absolute(movie_dir) != OK:
		_fail("unable to create fresh movie-frames directory")
		return
	var pilot := SCENE.instantiate() as PulseMawThreeBeat
	root.add_child(pilot)
	if not pilot._pack_valid:
		_fail(pilot._pack_error)
		return
	var route := PulseMawThreeDemoInput.new()
	var saved: Dictionary = {}
	var movie_index := 0
	for frame in 350:
		await process_frame
		route.drive(pilot)
		await RenderingServer.frame_post_draw
		var phase_file := _sample_name(pilot)
		var sample_now := not phase_file.is_empty() and not saved.has(phase_file)
		if frame % 2 == 0 or sample_now:
			var img := root.get_texture().get_image()
			if img == null or img.get_size() != CAPTURE_SIZE:
				_fail("expected a real 960x540 viewport frame")
				return
			if frame % 2 == 0:
				if img.save_png(movie_dir.path_join("%04d.png" % movie_index)) != OK:
					_fail("could not write movie frame")
					return
				movie_index += 1
			if sample_now:
				if pilot.phase == PulseMawPilot.Phase.WARN and pilot.telegraph_sprite.is_playing():
					_fail("warning clip did not finish before the late WARN sample")
					return
				if img.save_png(output.path_join(phase_file)) != OK:
					_fail("could not write phase frame")
					return
				saved[phase_file] = true
				print("[PULSE_THREE_RENDER] file=%s elapsed=%.3f player=%s locked=%s" % [
					phase_file, pilot.phase_elapsed, pilot.player.global_position, pilot.warning_center])
		if pilot.cycle_number == 1:
			if saved.size() != 7 or not route.achieved(pilot):
				_fail("capture must show all seven frames, three dodges and one accepted Burst")
				return
			print("PULSE_THREE_RENDER_OK: 7 phase frames; %d movie frames; three dodges; one Burst" % movie_index)
			pilot.set_process(false)
			pilot.retry()
			pilot.queue_free()
			for _drain in 8:
				OS.delay_msec(30)
				await process_frame
			quit(0)
			return
	_fail("timed out before first complete three-beat cycle")


func _sample_name(pilot: PulseMawThreeBeat) -> String:
	match pilot.phase:
		PulseMawPilot.Phase.WARN:
			if pilot.phase_elapsed >= WARN_SAMPLE:
				return "%02d-beat-%d-late-warning.png" % [pilot.beat_index * 2 - 1, pilot.beat_index]
		PulseMawPilot.Phase.BEAT:
			if pilot.phase_elapsed >= BEAT_SAMPLE:
				return "%02d-beat-%d-impact.png" % [pilot.beat_index * 2, pilot.beat_index]
		PulseMawPilot.Phase.INHALE:
			if pilot.phase_elapsed >= INHALE_SAMPLE:
				return "07-inhale-open-core.png"
	return ""
