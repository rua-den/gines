extends SceneTree
## Headless regression check for the sequential Campaign mode.
##
## The campaign owns nine self-contained map stages and advances only when the
## current stage reports a boss defeat. Most campaign cases drive the real
## scene by calling _process() directly; feeding uses ordinary keyboard events
## through the stage's real player and physics. Pure verdict rules have named
## negative fixtures.
##
## Run:
##   godot --headless --audio-driver Dummy --path game \
##     --script res://tests/campaign_check.gd
## Exit code 0 = all cases pass, 1 = at least one failure.

const EXPECTED_CASES := 15
const CAMPAIGN_SCENE := "res://scenes/campaign.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

const EXPECTED_PATHS: Array[String] = [
	"res://scenes/map01.tscn",
	"res://scenes/map02.tscn",
	"res://scenes/map03.tscn",
	"res://scenes/map04.tscn",
	"res://scenes/map05.tscn",
	"res://scenes/map06.tscn",
	"res://scenes/map07.tscn",
	"res://scenes/map08.tscn",
	"res://scenes/map09.tscn",
]

var _passed := 0
var _failed := 0
var _campaign: Node = null


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("[T] %s %-46s %s" % ["PASS" if ok else "FAIL", label, detail])


func _guard(label: String) -> bool:
	if _campaign == null or not is_instance_valid(_campaign):
		_check(label, false, "<campaign scene missing>")
		return false
	return true


func _make_campaign() -> Node:
	var packed: PackedScene = load(CAMPAIGN_SCENE)
	if packed == null:
		return null
	var c: Node = packed.instantiate()
	# Test seams: never change the real scene tree and drive _process() only
	# from this script, so stage advancement is deterministic.
	c.set("change_scene_on_request", false)
	c.set_process(false)
	get_root().add_child(c)
	return c


func _count_class(root: Node, type_name: String) -> int:
	var count := 0
	var scr = root.get_script()
	if scr != null and scr.get_global_name() == type_name:
		count += 1
	for child in root.get_children():
		count += _count_class(child, type_name)
	return count


func _count_current_cameras(root: Node) -> int:
	var count := 0
	if root is Camera2D and (root as Camera2D).is_current():
		count += 1
	for child in root.get_children():
		count += _count_current_cameras(child)
	return count


## Pump the campaign's own _process() with a fixed delta. No frame wait needed.
func _pump(c: Node, steps: int, delta: float = 0.2) -> void:
	for i in steps:
		c.call("_process", delta)


## Mark the current stage cleared the same way a real boss defeat is observed.
func _force_clear(c: Node) -> void:
	var stage: Node = c.get("current_stage")
	if stage == null or not is_instance_valid(stage):
		return
	stage.set("boss_defeated", true)
	if stage.get("completion_reported") != null:
		stage.set("completion_reported", true)


## Force one stage to clear, then pump until the index moves or the run ends.
func _advance_one(c: Node) -> void:
	var start := int(c.get("stage_index"))
	_force_clear(c)
	for i in 20:
		if int(c.get("stage_index")) != start or bool(c.get("finished")):
			return
		_pump(c, 1)


func _has(failures: Array, rule: String) -> bool:
	for f in failures:
		if str(f).begins_with(rule):
			return true
	return false


func _evaluate(c: Node, facts: Dictionary) -> Array:
	var value: Variant = c.call("evaluate_campaign", facts)
	return value if value is Array else []


# ------------------------------------------------------------------- cases

func _case_map_paths_exact() -> void:
	if not _guard("MAP_PATHS lists map01..map09 in order"):
		return
	var paths: Array = cpaths(_campaign)
	var ok: bool = paths.size() == EXPECTED_PATHS.size()
	if ok:
		for i in EXPECTED_PATHS.size():
			if str(paths[i]) != EXPECTED_PATHS[i] or not ResourceLoader.exists(str(paths[i])):
				ok = false
				break
	_check("MAP_PATHS lists map01..map09 in order", ok,
		"count=%d paths=%s" % [paths.size(), paths])


func cpaths(c: Node) -> Array:
	var value: Variant = c.get("MAP_PATHS")
	return value if value is Array else []


func _case_initial_stage() -> void:
	if not _guard("campaign starts at map01 with one player/camera"):
		return
	var stage: Node = _campaign.get("current_stage")
	var players := _count_class(_campaign, "PlayerController")
	var cameras := _count_current_cameras(_campaign)
	var paths := cpaths(_campaign)
	var ok: bool = int(_campaign.get("stage_index")) == 0 \
		and not bool(_campaign.get("finished")) \
		and stage != null and is_instance_valid(stage) \
		and paths.size() > 0 and str(stage.get("map_id")) == "map01" \
		and players == 1 and cameras == 1
	_check("campaign starts at map01 with one player/camera", ok,
		"index=%d stage=%s players=%d cameras=%d" % [
			int(_campaign.get("stage_index")),
			stage.get("map_id") if stage != null else "<none>", players, cameras])


func _case_forcing_defeat_advances() -> void:
	if not _guard("forcing boss_defeated advances a stage"):
		return
	_advance_one(_campaign)
	var stage: Node = _campaign.get("current_stage")
	var players := _count_class(_campaign, "PlayerController")
	var cameras := _count_current_cameras(_campaign)
	var ok: bool = int(_campaign.get("stage_index")) == 1 \
		and stage != null and str(stage.get("map_id")) == "map02" \
		and players == 1 and cameras == 1 and not bool(_campaign.get("finished"))
	_check("forcing boss_defeated advances a stage", ok,
		"index=%d stage=%s players=%d cameras=%d finished=%s" % [
			int(_campaign.get("stage_index")),
			stage.get("map_id") if stage != null else "<none>",
			players, cameras, bool(_campaign.get("finished"))])


func _case_predator_objective_only_in_campaign() -> void:
	if not _guard("Predator objective is scoped to Campaign"):
		return
	var stage := _campaign.get("current_stage") as MapStage
	var standalone := (load(EXPECTED_PATHS[0]) as PackedScene).instantiate() as MapStage
	get_root().add_child(standalone)
	stage.call("_update_hud")
	var closed_ok := stage.hud_status.text.contains("gate closed")
	for map: MapStage in [stage, standalone]:
		map.player.nutrition = PlayerController.EVOLVE_COST
		map.player.evolve()
	var full := stage.hud_status.text
	var foe := stage.boss as Predator
	foe.take_damage(1)
	stage.call("_update_hud")
	var hurt := stage.hud_status.text
	var fit := stage.hud_status.get_minimum_size().x <= 896.0
	var unchanged := standalone.hud_status.text == standalone.boss_fallback_label \
		and not standalone.boss_fallback_label.is_empty() \
		and not standalone.has_node("UI/CampaignRetryNotice")
	_check("Predator objective is scoped to Campaign", closed_ok and fit and unchanged \
		and full == "Predator: 2/2 HP  •  J: Burst when close, then back off" \
		and hurt == "Predator: 1/2 HP  •  J: Burst when close, then back off",
		"gate_closed=%s initial='%s' hurt='%s' fits=%s standalone='%s'" % [
			closed_ok, full, hurt, fit, standalone.hud_status.text])
	standalone.free()


func _case_predator_retry_notice() -> void:
	var short_run := _make_campaign()
	var stage := short_run.get("current_stage") as MapStage
	var notice := stage.get_node_or_null("UI/CampaignRetryNotice") as Label
	if notice == null:
		_check("Predator contact loss reports shelter retry", false, "<notice missing>")
		short_run.free()
		return
	var starts_hidden := not notice.visible
	stage.player.nutrition = PlayerController.EVOLVE_COST
	stage.player.evolve()
	var foe := stage.boss as Predator
	foe.take_damage(1)
	var hit := stage.player.take_damage(PlayerController.MAX_HEALTH, foe.global_position)
	var right_notice := notice.visible and notice.text == \
		"Back at shelter  •  Evolution kept  •  Predator recovered"
	var revived := not stage.player.dead and stage.player.evolved \
		and foe.health == Predator.MAX_HEALTH
	stage.on_pause()
	stage.call("_process", 3.0)
	var stays_while_paused := notice.visible
	stage.on_resume()
	stage.call("_process", 3.0)
	var hides := not notice.visible
	stage.restart()
	var fresh := stage.get_node("UI/CampaignRetryNotice") as Label
	var no_restart_message := not fresh.visible
	stage.player.take_damage(PlayerController.MAX_HEALTH, stage.boss.global_position)
	var no_false_evolve := fresh.visible \
		and fresh.text == "Back at shelter  •  Predator recovered"
	_check("Predator contact loss reports shelter retry", starts_hidden and hit and right_notice \
		and revived and stays_while_paused and hides and no_restart_message and no_false_evolve,
		"death=%s revive=%s pause=%s timeout=%s restart_hidden=%s unevolved_copy=%s" % [
			right_notice, revived, stays_while_paused, hides, no_restart_message, no_false_evolve])
	short_run.free()


func _case_stage_complete_overlay() -> void:
	if not _guard("STAGE N COMPLETE overlay is shown"):
		return
	var c2 := _make_campaign()
	await _frames(1)
	_force_clear(c2)
	_pump(c2, 1)
	var text := str(c2.get("overlay_label").get("text")) if c2.get("overlay_label") != null else ""
	var hint := c2.find_child("EndingPrompt", true, false) as Label
	var matte := c2.find_child("EndingMatte", true, false) as ColorRect
	var ok: bool = text.contains("STAGE 1 COMPLETE") \
		and (hint == null or not hint.is_visible_in_tree()) \
		and (matte == null or not matte.is_visible_in_tree())
	_check("STAGE N COMPLETE overlay is shown", ok, "overlay='%s'" % text)
	c2.free()


func _case_pause_freezes_campaign_timer() -> void:
	if not _guard("pause freezes the campaign timer"):
		return
	var c2 := _make_campaign()
	await _frames(1)
	_force_clear(c2)
	_pump(c2, 1)
	# This test script itself extends SceneTree.
	var paused: SceneTree = self
	paused.paused = true
	_pump(c2, 12, 0.2)
	var held: bool = int(c2.get("stage_index")) == 0 and not bool(c2.get("finished"))
	paused.paused = false
	_pump(c2, 5, 0.2)
	var resumed: bool = int(c2.get("stage_index")) == 1
	_check("pause freezes the campaign timer", held and resumed,
		"held=%s resumed=%s stage_index=%d" % [held, resumed, int(c2.get("stage_index"))])
	c2.free()


func _case_all_nine_advance() -> void:
	if not _guard("all nine stages advance to the ending"):
		return
	for i in 9:
		_advance_one(_campaign)
	var finished: bool = bool(_campaign.get("finished"))
	var players := _count_class(_campaign, "PlayerController")
	var cameras := _count_current_cameras(_campaign)
	var label: Node = _campaign.get("overlay_label")
	var text := str(label.get("text")) if label != null else ""
	var ok: bool = finished and _campaign.get("current_stage") == null \
		and players == 0 and cameras == 0 and text.contains("THE PATH OPENS TOWARD BIRTH")
	_check("all nine stages advance to the ending", ok,
		"finished=%s players=%d cameras=%d overlay='%s'" % [finished, players, cameras, text])


func _case_ending_only_after_map09() -> void:
	if not _guard("ending is unreachable before map09"):
		return
	var c3 := _make_campaign()
	await _frames(1)
	# Pump far past the overlay duration on map01 without clearing the boss.
	_pump(c3, 30)
	var premature_state: bool = bool(c3.get("finished"))
	var rule := _evaluate(c3, {
		"finished": true, "stage_index": 0, "all_stages_cleared": false,
	})
	var ok: bool = not premature_state and int(c3.get("stage_index")) == 0 \
		and _has(rule, "ending:")
	_check("ending is unreachable before map09", ok,
		"finished=%s index=%d rule=%s" % [
			premature_state, int(c3.get("stage_index")), rule])
	c3.free()


func _case_ending_layout() -> void:
	if not _guard("ending is centered and readable after resize"):
		return
	var label := _campaign.get("overlay_label") as Label
	var panel := label.get_parent() as Control
	while panel != null and not (panel is Panel or panel is PanelContainer):
		panel = panel.get_parent() as Control
	var hint := _campaign.find_child("EndingPrompt", true, false) as Label
	var matte := _campaign.find_child("EndingMatte", true, false) as ColorRect
	var previous := get_root().size
	var passed_sizes := true
	var measured: Array[String] = []
	for size in [Vector2i(960, 540), Vector2i(1280, 800)]:
		get_root().size = size
		await _frames(4) # let containers and viewport complete their layout
		var viewport := get_root().get_visible_rect()
		var rect := panel.get_global_rect() if panel != null else Rect2()
		var label_rect := label.get_global_rect()
		var title_ok := label.is_visible_in_tree() and rect.encloses(label_rect) \
			and label_rect.size.x >= label.get_minimum_size().x
		var hint_ok := hint != null and hint.is_visible_in_tree() \
			and hint.position.y > label.position.y \
			and hint.text == "E / Space — return to title" \
			and rect.encloses(hint.get_global_rect()) \
			and hint.get_global_rect().size.x >= hint.get_minimum_size().x
		var centered := rect.get_center().distance_to(viewport.get_center()) <= 1.0
		var matte_ok := matte != null and matte.is_visible_in_tree() and matte.get_global_rect() == viewport
		passed_sizes = passed_sizes and viewport.encloses(rect) and centered and title_ok and hint_ok and matte_ok
		measured.append("%s viewport=%s panel=%s center=%s title=%s prompt=%s matte=%s" % [
			size, viewport, rect, centered, title_ok, hint_ok, matte_ok])
	get_root().size = previous
	_check("ending is centered and readable after resize", passed_sizes, str(measured))


func _tap_end_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	get_root().push_input(key)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	get_root().push_input(release)


func _case_interact_returns_to_menu() -> void:
	if not _guard("interact at the ending requests Main Menu"):
		return
	# _campaign is already finished by the all-nine case.
	_tap_end_key(KEY_J)
	var unrelated_ignored := str(_campaign.get("last_scene_request")).is_empty()
	_tap_end_key(KEY_E)
	var e_request := str(_campaign.get("last_scene_request"))
	_campaign.set("last_scene_request", "")
	_tap_end_key(KEY_SPACE)
	var space_request := str(_campaign.get("last_scene_request"))
	var ok: bool = bool(_campaign.get("finished")) and unrelated_ignored \
		and e_request == MENU_SCENE and space_request == MENU_SCENE
	_check("E and Space at ending return to title; J is ignored", ok,
		"finished=%s unrelated_ignored=%s E=%s Space=%s" % [
			bool(_campaign.get("finished")), unrelated_ignored, e_request, space_request])


func _case_negative_fixtures() -> void:
	if not _guard("named negative fixtures fail evaluate_campaign"):
		return
	var bad_path := _evaluate(_campaign, {"stage_path": "res://scenes/not_a_map.tscn"})
	var bad_index := _evaluate(_campaign, {"stage_index": 99, "stage_count": 9})
	var bad_count := _evaluate(_campaign, {"stage_count": 8})
	var premature := _evaluate(_campaign, {
		"finished": true, "stage_index": 2, "all_stages_cleared": false,
	})
	var good := _evaluate(_campaign, {
		"stage_path": "res://scenes/map01.tscn",
		"stage_count": 9,
		"stage_index": 0,
		"all_stages_cleared": false,
		"finished": false,
	})
	var ok: bool = _has(bad_path, "stage:") and _has(bad_index, "stage:") \
		and _has(bad_count, "stage:") and _has(premature, "ending:") \
		and good.is_empty()
	_check("named negative fixtures fail evaluate_campaign", ok,
		"path=%s index=%s count=%s premature=%s good=%s" % [
			bad_path, bad_index, bad_count, premature, good])


func _case_pure_verdict_on_real_state() -> void:
	if not _guard("pure verdict is empty for a real cleared run"):
		return
	var facts := {
		"stage_path": str(cpaths(_campaign)[0]),
		"stage_count": cpaths(_campaign).size(),
		"stage_index": 8,
		"all_stages_cleared": true,
		"finished": true,
		"overlay_text": str(_campaign.get("overlay_label").get("text")),
		"menu_request": str(_campaign.get("last_scene_request")),
	}
	var failures := _evaluate(_campaign, facts)
	_check("pure verdict is empty for a real cleared run", failures.is_empty(),
		"facts=%s failures=%s" % [facts, failures])


# ------------------------------------------------------------------- entry

func _feed_key(code: Key, pressed: bool) -> void:
	if Input.is_physical_key_pressed(code) == pressed:
		return
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _release_swim_keys() -> void:
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_feed_key(key, false)


func _swim_to(p: PlayerController, target: Vector2) -> bool:
	for i in range(390):
		var seek := target - p.global_position - p.velocity * 0.18
		_feed_key(KEY_A, seek.x < -5.0)
		_feed_key(KEY_D, seek.x > 5.0)
		_feed_key(KEY_W, seek.y < -5.0)
		_feed_key(KEY_S, seek.y > 5.0)
		if p.global_position.distance_to(target) <= 10.0:
			_release_swim_keys()
			return true
		await physics_frame
	_release_swim_keys()
	return false


func _case_feeding_count_from_real_keys() -> void:
	var run := _make_campaign()
	var stage := run.get("current_stage") as MapStage
	var p := stage.player
	var motes := stage.motes
	await _frames(3)
	var first_text := stage.hud_status.text
	var first_row_fits := stage.hud_status.get_minimum_size().x <= stage.hud_status.size.x \
		and stage.hud_status.get_minimum_size().y <= stage.hud_status.size.y
	var normal_input := not p.demo_active
	var approached_edge := await _swim_to(p, motes[0].global_position + Vector2(-68.0, 0.0))
	await _frames(10)
	_feed_key(KEY_E, true)
	await _frames(10)
	var partial_count := stage.hud_status.text
	var partial := motes[0].progress > 0.0 and not motes[0].consumed and p.nutrition == 0.0

	# Keep E held but swim out before the 0.75s channel completes.
	_feed_key(KEY_A, true)
	await _frames(30)
	_feed_key(KEY_A, false)
	_feed_key(KEY_E, false)
	await _frames(2)
	var cancelled_count := stage.hud_status.text
	var cancelled := is_zero_approx(motes[0].progress) and not motes[0].consumed and p.nutrition == 0.0

	var reached := true
	var after_each: Array[String] = []
	var kept := false
	for i in range(motes.size()):
		var mote := motes[i]
		var got_to_mote := await _swim_to(p, mote.global_position)
		reached = reached and got_to_mote
		_feed_key(KEY_E, true)
		await _frames(49)
		_feed_key(KEY_E, false)
		await _frames(2)
		after_each.append(stage.hud_status.text)
		reached = reached and mote.consumed
		if i == 0:
			var retry_triggered := p.take_damage(PlayerController.MAX_HEALTH, stage.boss.global_position)
			await _frames(2)
			kept = retry_triggered and not p.evolved and not p.dead and mote.consumed \
				and p.global_position.distance_to(Vector2(300.0, 500.0)) <= 1.0 \
				and is_equal_approx(p.nutrition, 10.0) and stage.hud_status.text == after_each[0]

	var reached_alcove := await _swim_to(p, stage.zone.global_position)
	_feed_key(KEY_E, true)
	await _frames(3)
	_feed_key(KEY_E, false)
	var evolved_hint := stage.hud_status.text
	var before := "Motes absorbed: 0/3  •  Hold E near a mote, then press E at the alcove (gate closed)"
	var first := "Motes absorbed: 1/3  •  Hold E near a mote, then press E at the alcove (gate closed)"
	var second := "Motes absorbed: 2/3  •  Hold E near a mote, then press E at the alcove (gate closed)"
	var ready := "Motes absorbed: 3/3  •  Press E at the alcove to evolve (gate closed)"
	var ok := normal_input and first_row_fits and approached_edge and partial and cancelled \
		and first_text == before and partial_count == before and cancelled_count == before \
		and reached and after_each == [first, second, ready] and kept and reached_alcove \
		and p.evolved and evolved_hint == "Predator: 2/2 HP  •  J: Burst when close, then back off"
	_check("mote HUD follows real keyboard channel, retry and evolution", ok,
		"initial=%s partial=%s cancellation=%s after=%s retry=%s evolved=%s fit=%s paths=%s" % [
			first_text, partial, cancelled, after_each, kept, evolved_hint, first_row_fits,
			[approached_edge, reached, reached_alcove]])
	run.free()


func _case_feeding_total_from_stage_data() -> void:
	var stage := (load(EXPECTED_PATHS[0]) as PackedScene).instantiate() as MapStage
	stage.mote_positions.append(Vector2(460.0, 420.0))
	get_root().add_child(stage)
	await _frames(3)
	var initial := stage.hud_status.text
	stage.player.nutrition = PlayerController.EVOLVE_COST
	await _frames(2)
	var separate := stage.hud_status.text
	var ok := stage.motes.size() == 4 \
		and initial == "Motes absorbed: 0/4  •  Hold E near a mote, then press E at the alcove (gate closed)" \
		and separate == "Motes absorbed: 0/4  •  Press E at the alcove to evolve (gate closed)"
	_check("feeding total comes from the stage and nutrition is not a count", ok,
		"initial=%s ready-with-nutrition=%s" % [initial, separate])
	stage.free()


func _init() -> void:
	await _frames(2)
	_campaign = _make_campaign()
	await _frames(2)
	await _case_map_paths_exact()
	await _case_initial_stage()
	await _case_predator_objective_only_in_campaign()
	await _case_predator_retry_notice()
	await _case_forcing_defeat_advances()
	await _case_stage_complete_overlay()
	await _case_pause_freezes_campaign_timer()
	await _case_all_nine_advance()
	await _case_ending_only_after_map09()
	await _case_ending_layout()
	await _case_interact_returns_to_menu()
	await _case_negative_fixtures()
	await _case_pure_verdict_on_real_state()
	if _campaign != null and is_instance_valid(_campaign):
		_campaign.free()
	await _frames(2)
	await _case_feeding_count_from_real_keys()
	await _case_feeding_total_from_stage_data()
	await _frames(2)
	if _passed + _failed != EXPECTED_CASES:
		_failed += 1
		print("[T] FAIL only %d of %d cases reported" % [_passed + _failed, EXPECTED_CASES])
	print("[T] campaign_check: ", "ALL PASS" if _failed == 0 else "%d FAILED" % _failed)
	quit(0 if _failed == 0 else 1)
