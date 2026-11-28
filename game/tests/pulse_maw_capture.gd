extends SceneTree
## Rendered, input-driven capture of one opt-in pilot cycle. The gameplay
## clock and PlayerController run normally; capture never sets damage or phase.

const PILOT := preload("res://scenes/pulse_maw_pilot.tscn")
const CAPTURE_SIZE := Vector2i(960, 540)
const THRESHOLDS := {
	PulseMawPilot.Phase.WARN: [0.75, "01-warning.png"],
	PulseMawPilot.Phase.BEAT: [0.08, "02-beat.png"],
	PulseMawPilot.Phase.INHALE: [0.68, "03-inhale.png"],
}


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("PULSE_RENDER_FAIL: " + message)
	quit(1)


func _capture(name: String, frame: Image, folder: String) -> bool:
	return frame.save_png(folder.path_join(name)) == OK


func _run() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		_fail("a real display renderer is required")
		return
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pulse-evidence-dir="):
			output = arg.trim_prefix("--pulse-evidence-dir=")
	if not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):
		_fail("provide an existing absolute --pulse-evidence-dir")
		return
	var video_dir := output.path_join("movie-frames")
	if DirAccess.make_dir_absolute(video_dir) != OK:
		_fail("unable to create fresh movie-frames directory")
		return
	var pilot := PILOT.instantiate() as PulseMawPilot
	root.add_child(pilot)
	if not pilot._pack_valid:
		_fail(pilot._pack_error)
		return
	# Use the existing demo input seam; movement, energy and damage still go
	# through the unchanged PlayerController and the live pilot clock.
	pilot.player.demo_active = true
	var saved: Dictionary = {}
	var movie_index := 0
	var attacked := false
	var moving := false
	# Run at --fixed-fps 60 (normal 60-Hz physics); save every other draw for
	# an optional 30-fps clip. Hard frame cap rejects unfinished cycles.
	for frame in 210:
		await process_frame
		await RenderingServer.frame_post_draw
		var phase := pilot.phase
		if phase == PulseMawPilot.Phase.WARN and not moving:
			pilot.player.demo_dir = Vector2.RIGHT
			moving = true
		if phase == PulseMawPilot.Phase.INHALE and not attacked:
			if pilot.player.global_position.distance_to(pilot.boss.global_position) <= 100.0:
				pilot.player.demo_dir = Vector2.ZERO
				pilot.player.demo_attack_pressed = true
				attacked = true
		var sample: Array = THRESHOLDS.get(phase, [])
		var save_phase := not sample.is_empty() and not saved.has(phase) and pilot.phase_elapsed >= float(sample[0])
		if frame % 2 == 0 or save_phase:
			var img := root.get_texture().get_image()
			if img == null or img.get_size() != CAPTURE_SIZE:
				_fail("expected a real 960x540 frame")
				return
			if frame % 2 == 0:
				if not _capture("%04d.png" % movie_index, img, video_dir):
					_fail("could not write movie frame")
					return
				movie_index += 1
			if save_phase:
				# Sample after the 8-frame, 12 FPS clip finishes, but before the
				# 0.80 s impact. The semantic locked ring must outlive the clip.
				if phase == PulseMawPilot.Phase.WARN and pilot.telegraph_sprite.is_playing():
					_fail("warning strip was still playing at the late warning sample")
					return
				if not _capture(str(sample[1]), img, output):
					_fail("could not write phase frame")
					return
				saved[phase] = true
				print("[PULSE_RENDER] file=%s elapsed=%.3f player=%s locked=%s" % [
					sample[1], pilot.phase_elapsed, pilot.player.global_position, pilot.warning_center])
		if pilot.cycle_number == 1:
			if saved.size() != 3 or pilot.last_player_hit or pilot.beat_evaluations != 1 or pilot.boss.accepted_hits != 1:
				_fail("capture must show one dodge, one accepted burst and all three phases")
				return
			print("PULSE_RENDER_OK: warning/beat/inhale; %d frames at 30 FPS; one dodge and one hit" % movie_index)
			pilot.set_process(false)
			pilot.retry() # Stop the real cue players before tearing down.
			pilot.queue_free()
			# Fixed simulation frames can finish before the audio mixer processes
			# its wall-clock queue. Drain only after the last saved movie frame.
			for _drain_frame in 8:
				OS.delay_msec(30)
				await process_frame
			quit(0)
			return
	_fail("timed out before first completed cycle")
