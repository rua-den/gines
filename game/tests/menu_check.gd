extends SceneTree
## Headless regression check: the procedural Main Menu flow.
##
## Contract (see main_menu.gd):
##   * A fresh menu is on TITLE with selection 0.
##   * interact on TITLE opens MAIN on Campaign; move_up/move_down wrap.
##   * Reset Prototype Progress needs two interact presses: first confirms,
##     the second clears the save and opens MAP_SELECT. attack/pause cancels.
##   * Continue with no save stays on MAIN and reports a named failure.
##   * MAP_SELECT lists every stage with an honest status marker and routes each
##     entry to its real res://scenes/... path; attack/pause returns to MAIN.
##   * evaluate_menu(facts) is pure and returns one named failure per broken rule.
##
## Run:
##   godot --headless --audio-driver Dummy --path game \
##     --script res://tests/menu_check.gd
## Exit code 0 = all cases pass, 1 = at least one failure.

const EXPECTED_CASES := 15

# Reset Prototype Progress / Continue Region Slice / Campaign / Map Select / Quit.
const EXPECTED_MAIN_COUNT := 5
# Region Slice + map01..map09 = 10 entries.
const EXPECTED_MAP_COUNT := 10

# Ten paths exist today: region_slice, the full-loop map01 stage, and map02..map09.
# map_runner.tscn remains the JSON data-path proof but is not a menu entry.
const EXPECTED_PATHS: Array[String] = [
	"res://scenes/region_slice.tscn",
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

const ALLOWED_STATUS := ["code exists", "placeholder", "proposed placeholder"]

const SAVE_PATH := "user://test_menu_save.cfg"

var _passed := 0
var _failed := 0


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tap_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	get_root().push_input(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	get_root().push_input(release)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("[T] %s %-46s %s" % ["PASS" if ok else "FAIL", label, detail])


func _make_menu() -> MainMenu:
	SaveState.clear(SAVE_PATH)
	var menu: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	# Test seams: never change the real scene tree or quit the test runner.
	menu.change_scene_on_request = false
	menu.quit_on_request = false
	menu.save_path = SAVE_PATH
	get_root().add_child(menu)
	return menu


func _dispose(menu: MainMenu) -> void:
	SaveState.clear(SAVE_PATH)
	menu.free()
	await _frames(2)


func _case_fresh_is_title() -> void:
	var menu := _make_menu()
	await _frames(2)
	var ok: bool = menu.panel == "TITLE" and menu.selection == 0 \
		and not menu.confirming_new_game
	_check("fresh menu is on TITLE with selection 0", ok,
		"panel=%s selection=%d confirming=%s" % [menu.panel, menu.selection, menu.confirming_new_game])
	await _dispose(menu)


func _case_title_interact_opens_main() -> void:
	var menu := _make_menu()
	await _frames(2)
	_tap_key(KEY_E)
	var ok: bool = menu.panel == "MAIN" and menu.selection == 2
	_check("E on TITLE opens MAIN focused on Campaign", ok,
		"panel=%s selection=%d" % [menu.panel, menu.selection])
	await _dispose(menu)


func _case_navigation_wraps() -> void:
	var menu := _make_menu()
	await _frames(2)
	menu.on_interact() # MAIN
	menu.selection = menu.MAIN_ENTRIES.size() - 1
	menu.on_move_down()
	var wrapped_down: bool = menu.selection == 0
	menu.on_move_up()
	var wrapped_up: bool = menu.selection == menu.MAIN_ENTRIES.size() - 1
	_check("move_down/move_up wrap at MAIN ends", wrapped_down and wrapped_up,
		"after_down=%d after_up=%d count=%d" % [
			0 if wrapped_down else -1, menu.selection, menu.MAIN_ENTRIES.size()])
	await _dispose(menu)


func _case_new_game_first_interact_only_confirms() -> void:
	var menu := _make_menu()
	await _frames(2)
	SaveState.write(SAVE_PATH, {"evolved": true, "nutrition": 30.0})
	menu.on_interact() # MAIN
	menu.on_move_up()
	menu.on_move_up() # Reset Prototype Progress
	menu.on_interact() # first confirmation press
	var note: Label = menu.get("_main_note")
	var clear_warning := note.text.contains("Erase prototype save") \
		and note.text.contains("open Map Select") \
		and _fits_main_panel(note)
	var ok: bool = menu.confirming_new_game and menu.panel == "MAIN" \
		and not SaveState.read(SAVE_PATH).is_empty() and clear_warning
	_check("first reset press warns and leaves save intact", ok,
		"confirming=%s panel=%s warning=%s warning_size=%s/%s save=%s" % [
			menu.confirming_new_game, menu.panel, clear_warning,
			note.get_minimum_size(), note.size, SaveState.read(SAVE_PATH)])
	await _dispose(menu)


func _case_new_game_second_interact_clears_and_routes() -> void:
	var menu := _make_menu()
	await _frames(2)
	SaveState.write(SAVE_PATH, {"evolved": true, "nutrition": 30.0})
	menu.on_interact() # MAIN
	menu.on_move_up()
	menu.on_move_up() # Reset Prototype Progress
	menu.on_interact() # confirm
	menu.on_interact() # second press: clear + Map Select
	var ok: bool = not menu.confirming_new_game and menu.panel == "MAP_SELECT" and menu.selection == 0 \
		and SaveState.read(SAVE_PATH).is_empty()
	_check("second reset press clears save and opens Map Select", ok,
		"confirming=%s panel=%s save_empty=%s" % [
			menu.confirming_new_game, menu.panel, SaveState.read(SAVE_PATH).is_empty()])
	await _dispose(menu)


func _case_attack_cancels_confirmation() -> void:
	var menu := _make_menu()
	await _frames(2)
	SaveState.write(SAVE_PATH, {"evolved": true, "nutrition": 30.0})
	menu.on_interact() # MAIN
	menu.on_move_up()
	menu.on_move_up() # Reset Prototype Progress
	menu.on_interact() # confirm
	menu.on_back() # attack/pause cancels
	var ok: bool = not menu.confirming_new_game and menu.panel == "MAIN" \
		and not SaveState.read(SAVE_PATH).is_empty()
	_check("attack cancels reset confirmation", ok,
		"confirming=%s panel=%s save=%s" % [
			menu.confirming_new_game, menu.panel, SaveState.read(SAVE_PATH)])
	await _dispose(menu)


func _case_continue_without_save_stays() -> void:
	var menu := _make_menu()
	await _frames(2)
	menu.on_interact() # MAIN
	menu.on_move_up() # Continue Region Slice
	menu.on_interact()
	var failures := menu.evaluate_menu({"continue_without_save": menu.no_progress_shown})
	var named: bool = not failures.is_empty() and failures[0].begins_with("continue:")
	_check("Continue without a save stays on MAIN",
		menu.panel == "MAIN" and named and menu.last_scene_request.is_empty(),
		"panel=%s no_progress=%s failures=%s" % [
			menu.panel, menu.no_progress_shown, failures])
	await _dispose(menu)


func _case_continue_with_save_requests_region_slice() -> void:
	var menu := _make_menu()
	await _frames(2)
	SaveState.write(SAVE_PATH, {"evolved": true, "nutrition": 30.0})
	var before := SaveState.read(SAVE_PATH)
	_tap_key(KEY_E) # TITLE -> MAIN
	_tap_key(KEY_W) # Continue Region Slice
	_tap_key(KEY_E)
	var path := menu.last_scene_request
	_check("Continue with a save routes to Region Slice",
		path == "res://scenes/region_slice.tscn" and SaveState.read(SAVE_PATH) == before,
		"path=%s save=%s" % [path, SaveState.read(SAVE_PATH)])
	await _dispose(menu)


func _case_map_select_entries_honest() -> void:
	var menu := _make_menu()
	await _frames(2)
	var entries: Array = menu.MAP_ENTRIES
	var count_ok: bool = entries.size() == EXPECTED_MAP_COUNT
	var status_ok := true
	var wording_ok := true
	for e in entries:
		if not ALLOWED_STATUS.has(str(e.get("status", ""))):
			status_ok = false
		var line: String = "%s %s" % [str(e.get("name", "")), str(e.get("status", ""))]
		if line.contains("Approved") or line.contains("final"):
			wording_ok = false
	_check("Map Select has 10 honest entries", count_ok and status_ok and wording_ok,
		"count=%d expected=%d status_ok=%s wording_ok=%s" % [
			entries.size(), EXPECTED_MAP_COUNT, status_ok, wording_ok])
	await _dispose(menu)


func _case_map_select_paths_correct() -> void:
	var menu := _make_menu()
	await _frames(2)
	var entries: Array = menu.MAP_ENTRIES
	var paths: Array[String] = []
	for e in entries:
		paths.append(str(e.get("path", "")))
	var all_known := true
	for p in paths:
		if not EXPECTED_PATHS.has(p) or not ResourceLoader.exists(p):
			all_known = false
	_check("all 10 map paths are correct and exist",
		paths.size() == EXPECTED_MAP_COUNT and all_known,
		"paths=%d known=%s" % [paths.size(), paths])
	await _dispose(menu)


func _case_selecting_entry_requests_scene() -> void:
	var menu := _make_menu()
	await _frames(2)
	menu.on_interact() # MAIN
	menu.selection = 3 # Map Select
	menu.on_interact()
	menu.selection = 0
	menu.on_interact()
	var first: String = menu.last_scene_request
	menu.selection = 1
	menu.on_interact()
	var second: String = menu.last_scene_request
	var ok: bool = first == "res://scenes/region_slice.tscn" \
		and second == "res://scenes/map01.tscn"
	_check("selecting an entry emits the scene request", ok,
		"first=%s second=%s" % [first, second])
	await _dispose(menu)


func _case_back_and_quit() -> void:
	var menu := _make_menu()
	await _frames(2)
	menu.on_interact() # MAIN
	menu.selection = 3 # Map Select
	menu.on_interact()
	menu.on_back() # attack/pause returns to MAIN
	var back_ok: bool = menu.panel == "MAIN" and menu.selection == 0
	menu.selection = 4 # Quit
	menu.on_interact()
	var ok: bool = back_ok and menu.quit_requested
	_check("back returns to MAIN and Quit is callable", ok,
		"panel_after_back=%s quit_requested=%s" % ["MAIN" if back_ok else menu.panel, menu.quit_requested])
	await _dispose(menu)


func _fits_main_panel(label: Label) -> bool:
	var pane := label.get_parent() as Panel
	var minimum := label.get_minimum_size()
	return minimum.x <= label.size.x and minimum.y <= label.size.y \
		and Rect2(Vector2.ZERO, pane.size).encloses(Rect2(label.position, label.size)) \
		and Rect2(0, 0, 960, 540).encloses(Rect2(pane.position, pane.size))


func _case_main_has_campaign_entry() -> void:
	var menu := _make_menu()
	await _frames(2)
	SaveState.write(SAVE_PATH, {"evolved": true, "nutrition": 30.0})
	var before := SaveState.read(SAVE_PATH)
	_tap_key(KEY_E) # TITLE -> MAIN
	var labels: Array = menu.get("_main_labels")
	var label_ok: bool = labels.size() == EXPECTED_MAIN_COUNT \
		and str(labels[0].text).strip_edges() == "Reset Prototype Progress" \
		and str(labels[1].text).strip_edges() == "Continue Region Slice" \
		and str(labels[2].text) == "› Campaign (Maps 01–09)"
	var fit_ok := true
	for row: Label in labels:
		fit_ok = fit_ok and _fits_main_panel(row)
	var note: Label = menu.get("_main_note")
	fit_ok = fit_ok and _fits_main_panel(note) \
		and labels[-1].position.y + labels[-1].size.y <= note.position.y
	_tap_key(KEY_E) # actual default selection; no direct state writes
	var path := str(menu.last_scene_request)
	var route_ok: bool = path == "res://scenes/campaign.tscn" \
		and ResourceLoader.exists(path)
	var rule := menu.evaluate_menu({"path": path})
	_check("highlighted Campaign E opens its scene without touching save",
		label_ok and fit_ok and route_ok and rule.is_empty() and SaveState.read(SAVE_PATH) == before,
		"labels=%d wording=%s fit=%s path=%s rule=%s" % [labels.size(), label_ok, fit_ok, path, rule])
	await _dispose(menu)


func _case_map_select_scene_opens_directly() -> void:
	var packed: PackedScene = load("res://scenes/map_select.tscn")
	if packed == null:
		_check("map_select.tscn opens directly on MAP_SELECT", false, "<scene missing>")
		return
	var direct: MainMenu = packed.instantiate() as MainMenu
	direct.change_scene_on_request = false
	direct.quit_on_request = false
	direct.save_path = SAVE_PATH
	get_root().add_child(direct)
	await _frames(2)
	var initial_ok: bool = direct.initial_panel == "MAP_SELECT"
	var panel_ok: bool = direct.panel == "MAP_SELECT" and direct.selection == 0
	var entries_ok: bool = direct.MAP_ENTRIES.size() == EXPECTED_MAP_COUNT
	_check("map_select.tscn opens directly on MAP_SELECT", initial_ok and panel_ok and entries_ok,
		"initial=%s panel=%s maps=%d" % [
			direct.initial_panel, direct.panel, direct.MAP_ENTRIES.size()])
	SaveState.clear(SAVE_PATH)
	direct.free()
	await _frames(2)


func _case_negative_fixture() -> void:
	var menu := _make_menu()
	await _frames(2)
	var bad_panel := menu.evaluate_menu({"panel": "NO_SUCH_PANEL"})
	var bad_path := menu.evaluate_menu({"path": "res://scenes/not_a_map.tscn"})
	var bad_status := menu.evaluate_menu({"status": "Approved"})
	var ok: bool = not bad_panel.is_empty() and bad_panel[0].begins_with("panel:") \
		and not bad_path.is_empty() and bad_path[0].begins_with("path:") \
		and not bad_status.is_empty() and bad_status[0].begins_with("status:")
	_check("named negative fixture fails for the right reason", ok,
		"panel=%s path=%s status=%s" % [bad_panel, bad_path, bad_status])
	await _dispose(menu)


func _init() -> void:
	await _frames(2)
	await _case_fresh_is_title()
	await _case_title_interact_opens_main()
	await _case_navigation_wraps()
	await _case_new_game_first_interact_only_confirms()
	await _case_new_game_second_interact_clears_and_routes()
	await _case_attack_cancels_confirmation()
	await _case_continue_without_save_stays()
	await _case_continue_with_save_requests_region_slice()
	await _case_map_select_entries_honest()
	await _case_map_select_paths_correct()
	await _case_selecting_entry_requests_scene()
	await _case_back_and_quit()
	await _case_main_has_campaign_entry()
	await _case_map_select_scene_opens_directly()
	await _case_negative_fixture()
	if _passed + _failed != EXPECTED_CASES:
		_failed += 1
		print("[T] FAIL only %d of %d cases reported" % [_passed + _failed, EXPECTED_CASES])
	print("[T] menu_check: ", "ALL PASS" if _failed == 0 else "%d FAILED" % _failed)
	quit(0 if _failed == 0 else 1)
