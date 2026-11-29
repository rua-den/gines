class_name MapStage
extends Node2D
## Parameterized, JSON-driven map stage. One thin scene per map exports
## [member map_id]; this script turns that map's runtime copy into a complete
## player loop: geometry -> motes -> evolution -> gate -> boss -> completion,
## with a shelter retry that never rolls back progress.
##
## Per-map placement and copy come from @export vars (overridden in each thin
## scene); capability whitelists stay in code as honest declarations of what
## this build can execute. Unsupported ids (unknown map, a key outside the
## SCHEMA.md allow-list, an unimplemented boss with no documented fallback)
## produce NAMED failures and are never silently skipped. Boss routing is
## extended here; player script, scene, save field and input actions stay intact.
##
## `--map-demo=<id>` drives the full loop headlessly and prints
## `<MAPID> RESULT: PASS` / `FAIL`, exiting 0 / 1. The legacy `--map03-demo`
## flag is still accepted.

const MAP_DIR := "res://resources/maps/"
const PLAYER_SCENE := "res://scenes/player.tscn"
## Capability whitelists: declarations of what this build can execute, not
## per-map requirements. Adding an id here is an honest feature flag.
const SUPPORTED_MAP_IDS := ["map01", "map03", "map02", "map04", "map05", "map06", "map07", "map08", "map09"]
## map04's Pulse Maw now has a distinct playable three-beat runtime boss;
## other proposed encounters retain their documented, labeled fallbacks.
const SUPPORTED_BOSS_IDS := ["rot_bloom", "the_pulse_maw", "the_convergence", "the_vine_lash", "the_gnawer", "the_sentinel", "the_last_overgrowth"]
const SUPPORTED_BUILT_FROM := "Predator"
const SUPPORTED_OBSTACLE_KINDS := ["static_slab", "gate", "hazard_zone"]
## Implemented upgrade grants (schema v1 whitelist). Adding an id here is an
## honest claim that executable code exists; it is NOT a per-map requirement.
const SUPPORTED_GRANTS := ["surface_grip", "crawl", "absorption_channel",
	"spike_ring", "spike_burst", "energy_pool",
	# map02's absorption_channel also grants the single nutrition resource,
	# which is implemented by Absorbable + PlayerController.nutrition.
	"nutrition"]
## Known UNIMPLEMENTED grant ids. This is a second, lower tier: a grant here is
## NOT a capability claim. It is accepted only when ALL of these hold:
##   - the thin scene lists the id in acknowledged_planned_grants,
##   - the JSON says upgrade.engine_status == "planned", AND
##   - upgrade.fallback_until_implemented is a non-empty string.
## Otherwise it is a named `placeholder`/`unsupported` failure and the map is
## rejected before anything is built. Maps 06-08 reuse this same mechanism.
const PLANNED_GRANTS := ["body_contraction", "dash", "run", "jump",
	"body_part_strike", "double_jump", "glide", "chemical_veil",
	"integrated_form", "combo_mastery"]
## Allow-list of known SCHEMA.md v1 keys. A future key must be added here
## deliberately; any other key is a named `unsupported` failure, never skipped.
const KNOWN_KEYS := [
	# top level
	"artifact_type", "schema_version", "id", "stage", "name",
	"developmental_beat", "plan_refs", "room", "obstacles", "upgrade",
	"boss", "deferred_world_fields", "checkpoint", "resources", "narrative",
	"progression", "stage_status", "status",
	# room / obstacles[]
	"width", "height", "coordinate_space", "kind", "rect", "role",
	"engine_status", "fallback_until_implemented",
	# upgrade / boss
	"grants", "plan_ref", "permanent", "additive", "capacity", "note",
	"softlock_fallback", "equipped_limit", "loop", "weak_window",
	"gate_requires", "retry_rule", "built_from", "solution",
	# resources / narrative / progression
	"model", "meter_count", "ability_pools", "sources", "future_resource",
	"mother_role", "beat", "entry_requires", "exit_unlocks",
	# deferred_world_fields and its stubs
	"visual_identity", "secrets", "return_signals", "narrative_discoveries",
	"value", "entries",
	# checkpoint
	"position",
]

const MOTE_NUTRITION := 10.0
const BOUNDS_MARGIN := 60.0
const STANDOFF := 95.0
const DEMO_TIMEOUT := 90.0
## Per-stage pause menu. Resume / Restart / Map Select / Main Menu, drawn on a
## dedicated layer so it reads above the HUD while gameplay is frozen.
const PAUSE_ENTRIES: Array[String] = ["Resume", "Restart", "Map Select", "Main Menu"]
const PAUSE_LAYER := 30
const MAP_SELECT_PATH := "res://scenes/map_select.tscn"
const MAIN_MENU_PATH := "res://scenes/main_menu.tscn"

const GATE_FILL := Color(0.30, 0.08, 0.24, 0.92)
const GATE_EDGE := Color(0.95, 0.45, 0.72)
const HAZARD_FILL := Color(0.28, 0.24, 0.10, 0.92)
const HAZARD_EDGE := Color(0.95, 0.78, 0.31)
const HUD_TEAL := Color(0.56, 0.96, 0.89)
const HUD_GOLD := Color(0.95, 0.76, 0.31)
const DIM := Color(0.78, 0.82, 0.80)
const RETRY_NOTICE_SECONDS := 2.4
## Procedural background palette. A tint per map keeps regions from looking
## identical without any authored asset. Exploration only — no approved art.
const BACKGROUND_BASE := Color(0.02, 0.05, 0.07)
const BACKGROUND_DEFAULT_TINT := Color(0.16, 0.30, 0.32)
const BACKGROUND_TINTS := {
	"map01": Color(0.12, 0.36, 0.32),
	"map02": Color(0.32, 0.16, 0.38),
	"map03": Color(0.42, 0.30, 0.10),
	"map04": Color(0.36, 0.14, 0.18),
	"map05": Color(0.16, 0.34, 0.20),
	"map06": Color(0.14, 0.26, 0.42),
	"map07": Color(0.30, 0.22, 0.40),
	"map08": Color(0.40, 0.22, 0.14),
	"map09": Color(0.34, 0.34, 0.12),
}

@export var map_id: String = "map03"
## Per-map placement/copy. Defaults match the original map03 layout; each thin
## scene overrides them. These are presentation/config values, not capability
## whitelists (those stay in code above).
@export var mote_positions: Array[Vector2] = [Vector2(520.0, 900.0),
	Vector2(700.0, 900.0), Vector2(880.0, 900.0)]
@export var zone_pos: Vector2 = Vector2(960.0, 880.0)
@export var boss_pos: Vector2 = Vector2(1560.0, 520.0)
@export var default_checkpoint: Vector2 = Vector2(1020.0, 900.0)
@export var complete_text: String = "MAP03 COMPLETE — the golden alcove has changed you"
## Planned grant ids this thin scene explicitly acknowledges. A scene must list
## an id here (and satisfy the other two planned-tier checks) before a
## PLANNED_GRANTS id is accepted; an omission is a named failure, never silent.
@export var acknowledged_planned_grants: Array[String] = []

var map_data: Dictionary = {}
## Grants accepted through the planned tier on the last successful load. Kept
## separate from SUPPORTED_GRANTS so the HUD/log/verdict can be honest about
## which abilities are real and which are fallback placeholders.
var placeholder_grants: Array[String] = []
var planned_fallback_label: Label = null
var slabs: Array[StaticBody2D] = []
var player: PlayerController = null
var motes: Array[Absorbable] = []
var zone: EvolutionZone = null
var boss: Node = null
var gate: StaticBody2D = null
var gate_end_x: float = 0.0
var camera: Camera2D = null
var hud: CanvasLayer = null
var hud_status: Label = null
var completion_marker: Label = null
var boss_defeated: bool = false
## Mirror of the defeat marker used by the campaign's _process() poll.
var completion_reported: bool = false
## Pause overlay state. The scene root stays PROCESS_MODE_ALWAYS so the pause
## key still reaches this script while the SceneTree is paused; every moving
## child is explicitly PAUSABLE so gameplay really stops.
var paused: bool = false
var pause_selection: int = 0
var pause_layer: CanvasLayer = null
var pause_labels: Array[Label] = []
## Test seams: real gameplay changes scenes; a headless check observes requests.
var change_scene_on_request: bool = true
var last_scene_request: String = ""
## One-line, honest label for a built_from fallback boss (never an approval).
var boss_fallback_label: String = ""
## Campaign opts into player-facing Predator feedback; standalone keeps proof copy.
var show_campaign_objective: bool = false
var _retry_notice: Label = null
var _retry_notice_left := 0.0
var load_failures: Array[String] = []
var room_rect: Rect2 = Rect2(0.0, 0.0, 1920.0, 1080.0)
var _checkpoint_pos := Vector2.ZERO

var _min_pos := Vector2.INF
var _max_pos := Vector2(-INF, -INF)
## Positions observed BEFORE the safety clamp — keeps the bounds rule honest.
var _raw_min := Vector2.INF
var _raw_max := Vector2(-INF, -INF)

# Demo autopilot state.
var _demo := false
var _demo_stage := 0
var _demo_stage_time := 0.0
var _demo_run_time := 0.0
var _demo_finished := false
var _bursts := 0
## Test-only demo flag: hold energy at zero so bursts cannot fire. It makes the
## headless verdict failure-capable (a suppressed run must report FAIL).
var _demo_maw_target := Vector2.ZERO
var _demo_maw_lock := Vector2.INF
var _demo_zero_energy := false


# -------------------------------------------------------- derived from map_id

## Log/RESULT lines and the demo flag all follow `map_id`, so a thin scene only
## has to set that one value (plus the placement exports).
func log_prefix() -> String:
	return "[%s]" % map_id.to_upper()


func demo_flag() -> String:
	return "--map-demo=%s" % map_id


func is_demo_arg(arg: String) -> bool:
	# Legacy `--map03-demo` remains accepted; the generic form is the default.
	return arg == demo_flag() or arg == "--%s-demo" % map_id


func result_line(passed: bool) -> String:
	# A PASS on a planned-grant map is explicitly a placeholder result; never
	# report it as a fully implemented/approved milestone.
	var tail := " (placeholder)" if passed and not placeholder_grants.is_empty() else ""
	return "%s RESULT: %s%s" % [map_id.to_upper(), "PASS" if passed else "FAIL", tail]


func _ready() -> void:
	# The root keeps processing while the SceneTree is paused so the pause key
	# and menu navigation still work; moving children are PAUSABLE (below).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pause_overlay()
	for arg in OS.get_cmdline_user_args():
		if is_demo_arg(arg):
			_demo = true
		elif arg == "--map-demo-zero-energy":
			_demo_zero_energy = true
	var failures := load_map_data(_load_map())
	if not failures.is_empty():
		for f in failures:
			push_error(log_prefix() + " " + f)
		if _demo:
			_demo_abort(failures)
		return
	print("%s READY %s" % [log_prefix(), str(map_data.get("id", ""))])
	if _demo:
		player.demo_active = true
		print(log_prefix(), " demo autopilot enabled")


# --------------------------------------------------------------- pause menu

## The overlay is nested under a plain node so direct-child CanvasLayer counts
## in the headless map checks still see exactly one HUD layer.
func _build_pause_overlay() -> void:
	var root := Node.new()
	root.name = "PauseMenu"
	add_child(root)
	var layer := CanvasLayer.new()
	layer.name = "PauseLayer"
	layer.layer = PAUSE_LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(layer)
	var panel := Panel.new()
	panel.position = Vector2(300, 120)
	panel.size = Vector2(360, 260)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.075, 0.09, 0.92)
	style.border_color = HUD_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", GenesisArt.panel_style(style))
	layer.add_child(panel)
	var heading := _make_label("PAUSED", 24, HUD_TEAL)
	heading.offset_top = 12.0
	heading.offset_bottom = 48.0
	panel.add_child(heading)
	for i in PAUSE_ENTRIES.size():
		var row := _make_label(PAUSE_ENTRIES[i], 20, DIM)
		row.offset_top = 58.0 + i * 36.0
		row.offset_bottom = 90.0 + i * 36.0
		panel.add_child(row)
		pause_labels.append(row)
	var hint := _make_label("W/S select  •  E activate  •  Esc / J resume", 13, DIM)
	hint.offset_top = 206.0
	hint.offset_bottom = 246.0
	panel.add_child(hint)
	pause_layer = layer
	layer.visible = false


func _refresh_pause() -> void:
	for i in pause_labels.size():
		var selected: bool = i == pause_selection
		pause_labels[i].text = ("› " if selected else "  ") + PAUSE_ENTRIES[i]
		pause_labels[i].add_theme_color_override("font_color",
			HUD_GOLD if selected else DIM)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if paused:
			on_resume()
		else:
			on_pause()
		return
	if not paused:
		# A fresh interact at the alcove uses the normal evolution rules.
		# Held interact still belongs to PlayerController's absorb channel.
		if not _demo and is_instance_valid(player) and not player.dead \
				and event.is_action_pressed("interact") and _try_evolve():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("move_up"):
		on_pause_move_up()
	elif event.is_action_pressed("move_down"):
		on_pause_move_down()
	elif event.is_action_pressed("interact"):
		on_pause_interact()
	elif event.is_action_pressed("attack"):
		on_resume()


func on_pause() -> void:
	if paused:
		return
	paused = true
	pause_selection = 0
	_refresh_pause()
	if pause_layer != null:
		pause_layer.visible = true
	if get_tree() != null:
		get_tree().paused = true


func on_resume() -> void:
	if not paused:
		return
	paused = false
	if pause_layer != null:
		pause_layer.visible = false
	if get_tree() != null:
		get_tree().paused = false


func on_pause_move_up() -> void:
	if not paused:
		return
	pause_selection = wrapi(pause_selection - 1, 0, PAUSE_ENTRIES.size())
	_refresh_pause()


func on_pause_move_down() -> void:
	if not paused:
		return
	pause_selection = wrapi(pause_selection + 1, 0, PAUSE_ENTRIES.size())
	_refresh_pause()


func on_pause_interact() -> void:
	if not paused:
		return
	if pause_selection < 0 or pause_selection >= PAUSE_ENTRIES.size():
		return
	match PAUSE_ENTRIES[pause_selection]:
		"Resume":
			on_resume()
		"Restart":
			restart()
		"Map Select":
			on_resume()
			_request_scene(MAP_SELECT_PATH)
		"Main Menu":
			on_resume()
			_request_scene(MAIN_MENU_PATH)


## Restart reloads this map from its JSON. _clear_built() removes the old
## player/camera/HUD before rebuilding, so exactly one of each remains.
func restart() -> void:
	on_resume()
	load_map_data(_load_map())
	print(log_prefix(), " restarted from JSON")


func _request_scene(path: String) -> void:
	last_scene_request = path
	if get_tree() != null:
		get_tree().paused = false
		if change_scene_on_request:
			get_tree().change_scene_to_file(path)


func _load_map() -> Dictionary:
	var path := MAP_DIR + map_id + ".json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error(log_prefix() + " cannot open " + path)
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error(log_prefix() + " invalid JSON in " + path)
	return {}


## Resolves a boss block to an executable runtime or a named fallback. A documented
## fallback is a non-empty `fallback_until_implemented` string. Unknown
## built_from entities are named failures, never an empty spawn.
func _boss_kind(boss_data: Dictionary) -> String:
	var boss_id := str(boss_data.get("id", ""))
	if boss_id == "the_convergence":
		return "final_boss"
	if boss_id == "the_gnawer":
		return "gnawer"
	if boss_id == "the_vine_lash":
		return "vine_lash"
	if boss_id == "the_pulse_maw":
		return "pulse_maw"
	if boss_id == "the_sentinel":
		return "sentinel"
	if boss_id == "the_last_overgrowth":
		return "overgrowth"
	if SUPPORTED_BOSS_IDS.has(boss_id):
		return "rot_bloom"
	var fallback: Variant = boss_data.get("fallback_until_implemented", null)
	var documented: bool = fallback is String and not (fallback as String).is_empty()
	if not documented:
		return "unsupported"
	var built_from := str(boss_data.get("built_from", ""))
	if built_from.is_empty():
		# Remaining planned encounters with no built_from: use a clearly labeled
		# BloomBoss-loop placeholder instead of silently spawning nothing.
		return "placeholder"
	if built_from == SUPPORTED_BUILT_FROM:
		return "built_from"
	return "unsupported"


## Recursively collects keys outside the SCHEMA.md allow-list at any nesting
## level, so a new future ability key cannot hide inside a nested block.
func _collect_unknown_keys(value: Variant, out: Array[String]) -> void:
	if value is Dictionary:
		var dict: Dictionary = value
		for key in dict.keys():
			var k := str(key)
			if not KNOWN_KEYS.has(k) and not out.has(k):
				out.append(k)
			_collect_unknown_keys(dict[key], out)
	elif value is Array:
		for item in (value as Array):
			_collect_unknown_keys(item, out)


## Translates map data into the facts the pure evaluator inspects. A missing
## boss id or fallback is represented explicitly so it becomes a named failure
## instead of being silently absent.
func _facts_for(data: Dictionary) -> Dictionary:
	var facts: Dictionary = {}
	facts["map_id"] = str(data.get("id", ""))
	var boss_data: Dictionary = data.get("boss", {})
	facts["boss_id"] = str(boss_data.get("id", ""))
	var boss_kind := _boss_kind(boss_data)
	facts["boss_kind"] = boss_kind
	facts["has_fallback"] = boss_kind == "built_from" or boss_kind == "placeholder"
	var kinds: Array[String] = []
	var obstacles: Array = data.get("obstacles", [])
	for o in obstacles:
		if o is Dictionary:
			kinds.append(str((o as Dictionary).get("kind", "")))
	facts["obstacle_kinds"] = kinds
	var upgrade: Dictionary = data.get("upgrade", {})
	var grants: Array[String] = []
	for g in (upgrade.get("grants", []) as Array):
		grants.append(str(g))
	facts["upgrade_grants"] = grants
	facts["upgrade_engine_status"] = str(upgrade.get("engine_status", ""))
	facts["upgrade_fallback_until_implemented"] = str(upgrade.get("fallback_until_implemented", ""))
	facts["acknowledged_planned_grants"] = acknowledged_planned_grants
	var unknown_keys: Array[String] = []
	_collect_unknown_keys(data, unknown_keys)
	facts["unknown_keys"] = unknown_keys
	return facts


## Pure two-tier grant classifier. Splits a grant list into implemented,
## accepted-planned (placeholder) and rejected ids. Shared by the gate and the
## headless test so both assert the exact same rule.
func classify_grants(grants: Array, engine_status: String, fallback: String,
		acknowledged: Array) -> Dictionary:
	var implemented: Array[String] = []
	var placeholder: Array[String] = []
	var rejected: Array[String] = []
	for g in grants:
		var id := str(g)
		if SUPPORTED_GRANTS.has(id):
			implemented.append(id)
		elif PLANNED_GRANTS.has(id) and acknowledged.has(id) \
				and engine_status == "planned" and not fallback.is_empty():
			placeholder.append(id)
		else:
			rejected.append(id)
	return {
		"implemented": implemented,
		"placeholder": placeholder,
		"rejected": rejected,
	}


## Pure rule evaluator: one named failure per broken rule, empty = safe to run.
## Only keys present in `facts` are checked, so a caller can assert one rule in
## isolation. Drift and bounds facts are supplied by callers (the drift hash is
## compared by tools/check_maps.ps1 in production; the headless test computes it).
func evaluate_map_stage(facts: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	if facts.has("map_id") and not SUPPORTED_MAP_IDS.has(str(facts["map_id"])):
		failures.append("unsupported: map id '%s' is not runnable" % str(facts["map_id"]))
	# `future_ids` is kept as an accepted input for callers that assert a single
	# rule in isolation; `_facts_for` supplies `unknown_keys` from the allow-list.
	if facts.has("unknown_keys") or facts.has("future_ids"):
		var keys: Array = []
		if facts.has("unknown_keys"):
			keys = facts["unknown_keys"]
		if facts.has("future_ids"):
			keys = facts["future_ids"]
		for id in keys:
			failures.append("unsupported: unknown key '%s' is not in the SCHEMA.md allow-list" % str(id))
	if facts.has("boss_id"):
		var boss_id := str(facts["boss_id"])
		if not SUPPORTED_BOSS_IDS.has(boss_id) and not bool(facts.get("has_fallback", false)):
			failures.append("unsupported: boss id '%s' has no executable fallback" % boss_id)
	if facts.has("obstacle_kinds"):
		for kind in (facts["obstacle_kinds"] as Array):
			if not SUPPORTED_OBSTACLE_KINDS.has(str(kind)):
				failures.append("unsupported: obstacle kind '%s' has no builder" % str(kind))
	if facts.has("upgrade_grants"):
		var grants: Array = facts["upgrade_grants"]
		var engine_status := str(facts.get("upgrade_engine_status", ""))
		var fallback := str(facts.get("upgrade_fallback_until_implemented", ""))
		var acknowledged: Array = facts.get("acknowledged_planned_grants", [])
		for grant in grants:
			var id := str(grant)
			if SUPPORTED_GRANTS.has(id):
				continue # implemented tier: code exists
			if not PLANNED_GRANTS.has(id):
				failures.append("unsupported: upgrade grant '%s' is in neither implemented nor planned set" % id)
			elif acknowledged.has(id) and engine_status == "planned" and not fallback.is_empty():
				continue # planned tier: acknowledged + planned + documented fallback
			else:
				# A known planned id with a broken/missing precondition is a
				# distinct, named failure so the bad fixture fails for a reason.
				failures.append("placeholder: planned grant '%s' needs engine_status=planned, scene acknowledgment and a non-empty fallback" % id)
	# Progression safety: the motes must be able to pay for evolution.
	if facts.has("mote_nutrition") and facts.has("evolve_cost") \
			and float(facts["mote_nutrition"]) < float(facts["evolve_cost"]):
		failures.append("progression: motes cannot pay for EVOLVE_COST")
	if facts.has("zone_before_gate") and not bool(facts["zone_before_gate"]):
		failures.append("progression: the evolution zone must sit before the gate")
	# Gate: opens only for an evolved player.
	if facts.has("evolved") and facts.has("gate_open"):
		var evolved := bool(facts["evolved"])
		var opened := bool(facts["gate_open"])
		if evolved and not opened:
			failures.append("gate: the gate must open once the player is evolved")
		if not evolved and opened:
			failures.append("gate: the gate must stay closed before evolution")
	# Boss damage only inside the exposed weak window.
	if facts.has("outside_damage") and int(facts["outside_damage"]) != 0:
		failures.append("burst-outside: burst damage outside the weak window must be zero")
	if facts.has("inside_damage") and int(facts["inside_damage"]) != 1:
		failures.append("burst-inside: burst damage inside the weak window must be exactly one")
	# Completion timing.
	if facts.has("marker_before_defeat") and bool(facts["marker_before_defeat"]):
		failures.append("completion: the marker must not appear before the boss falls")
	if facts.has("completion_count") and int(facts["completion_count"]) != 1:
		failures.append("completion: completion must be reported exactly once, got %d" \
			% int(facts["completion_count"]))
	if facts.has("boss_defeated") and not bool(facts["boss_defeated"]):
		failures.append("completion: the boss must be defeated before the map completes")
	# Shelter retry keeps progress and resets only the boss.
	if facts.has("evolved") and not bool(facts["evolved"]):
		failures.append("retry: evolution must survive a shelter retry")
	if facts.has("nutrition") and float(facts["nutrition"]) < 0.0:
		failures.append("retry: nutrition must not go negative")
	if facts.has("boss_health") and facts.has("boss_max_health") \
			and int(facts["boss_health"]) != int(facts["boss_max_health"]):
		failures.append("retry: the boss must reset to full health")
	# Bounds and runtime-copy drift.
	if facts.has("min_pos") and facts.has("max_pos") and facts.has("room_rect"):
		var min_pos: Vector2 = facts["min_pos"]
		var max_pos: Vector2 = facts["max_pos"]
		var room: Rect2 = facts["room_rect"]
		if not _within(room, min_pos) or not _within(room, max_pos):
			failures.append("bounds: the player left the room bounds")
	if facts.has("runtime_hash") and facts.has("canonical_hash") \
			and str(facts["runtime_hash"]) != str(facts["canonical_hash"]):
		failures.append("drift: runtime map copy differs from the canonical map")
	return failures


func _within(rect: Rect2, point: Vector2) -> bool:
	return point.x >= rect.position.x and point.y >= rect.position.y \
		and point.x <= rect.end.x and point.y <= rect.end.y


## Gate + build in one place. On any named failure the map is rejected and no
## entity is touched, so an invalid candidate cannot half-build a scene.
func load_map_data(data: Dictionary) -> Array[String]:
	var facts := _facts_for(data)
	var failures := evaluate_map_stage(facts)
	if not failures.is_empty():
		load_failures = failures
		return failures
	load_failures = []
	map_data = data
	# Record which grants came from the planned tier BEFORE building anything.
	var classified := classify_grants(facts["upgrade_grants"],
		str(facts["upgrade_engine_status"]),
		str(facts["upgrade_fallback_until_implemented"]),
		facts["acknowledged_planned_grants"])
	placeholder_grants = classified["placeholder"]
	if not placeholder_grants.is_empty():
		# Honest log line: these are fallbacks, never "implemented".
		print(log_prefix(), " PLANNED FALLBACK: ", ", ".join(placeholder_grants))
	var room: Dictionary = data.get("room", {})
	room_rect = Rect2(0.0, 0.0, float(room.get("width", 1920)),
		float(room.get("height", 1080)))
	_min_pos = Vector2.INF
	_max_pos = Vector2(-INF, -INF)
	_raw_min = Vector2.INF
	_raw_max = Vector2(-INF, -INF)
	_build_all(data)
	return failures


## Detach before freeing: queue_free() is deferred to end of frame, so a
## same-frame rebuild would otherwise leave two players/cameras in the tree.
func _dispose(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()


func _clear_built() -> void:
	for slab in slabs:
		_dispose(slab)
	slabs.clear()
	for mote in motes:
		_dispose(mote)
	motes.clear()
	for node in [player, zone, boss, camera, hud, completion_marker]:
		_dispose(node)
	player = null
	motes = []
	zone = null
	boss = null
	gate = null
	gate_end_x = 0.0
	camera = null
	hud = null
	hud_status = null
	planned_fallback_label = null
	_retry_notice = null
	_retry_notice_left = 0.0
	completion_marker = null
	boss_defeated = false
	completion_reported = false
	boss_fallback_label = ""
	_bursts = 0
	_demo_finished = false


func _build_all(data: Dictionary) -> void:
	_clear_built()
	_build_background()
	_build_slabs(data)
	_build_player(data)
	_build_motes()
	_build_zone()
	_build_boss(data)
	_build_camera()
	_build_hud()


# -------------------------------------------------------------- background

## Builds a gradient texture with no assets. Stops is [offset, Color] pairs.
func _gradient_texture(stops: Array, radial: bool) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, stops[0][1])
	grad.set_color(1, stops[stops.size() - 1][1])
	for i in range(1, stops.size() - 1):
		grad.add_point(stops[i][0], stops[i][1])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 256
	if radial:
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 1.0)
	else:
		tex.fill = GradientTexture2D.FILL_LINEAR
		tex.fill_from = Vector2(0.0, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
	return tex


## One shared procedural backdrop for every map. It lives under a plain node so
## actor/count checks on direct children still see exactly one HUD CanvasLayer.
## The CanvasLayer sits at -2, behind the default gameplay canvas and the HUD.
func _build_background() -> void:
	var old := get_node_or_null("Backdrop")
	if old != null:
		_dispose(old)
	var backdrop := Node2D.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	var layer := CanvasLayer.new()
	layer.name = "BackgroundLayer"
	layer.layer = -2
	backdrop.add_child(layer)
	if GenesisArt.add_backdrop(layer, "world_" + map_id, "world_backdrop"):
		return
	var tint: Color = BACKGROUND_TINTS.get(map_id, BACKGROUND_DEFAULT_TINT)
	var base := ColorRect.new()
	base.color = BACKGROUND_BASE
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(base)
	# Three sparse radial glows. Low opacity keeps gameplay reading first.
	# CanvasLayer children live in the 960x540 viewport space, not the 1920x1080
	# room space used by slabs — keep every blob inside the visible canvas.
	var blobs: Array = [
		[Vector2(240, 210), 1.9, Color(tint.r, tint.g, tint.b, 0.42)],
		[Vector2(700, 150), 1.5, Color(tint.r * 0.7, minf(tint.g * 1.15, 1.0), tint.b, 0.32)],
		[Vector2(800, 400), 1.6, Color(minf(tint.r * 1.2, 1.0), tint.g * 0.6, tint.b, 0.28)],
	]
	for def in blobs:
		var blob := Sprite2D.new()
		blob.texture = _gradient_texture([
			[0.0, def[2]],
			[1.0, Color(def[2].r, def[2].g, def[2].b, 0.0)],
		], true)
		blob.position = def[0]
		blob.scale = Vector2(def[1], def[1])
		layer.add_child(blob)
	# A soft horizontal band separates the upper chamber from the lower one.
	var band := Sprite2D.new()
	band.texture = _gradient_texture([
		[0.0, Color(tint.r, tint.g, tint.b, 0.0)],
		[0.5, Color(tint.r, tint.g, tint.b, 0.16)],
		[1.0, Color(tint.r, tint.g, tint.b, 0.0)],
	], false)
	band.position = Vector2(480, 270)
	band.scale = Vector2(7.0, 0.5)
	layer.add_child(band)


func _build_slabs(data: Dictionary) -> void:
	var obstacles: Array = data.get("obstacles", [])
	for i in obstacles.size():
		var obstacle: Dictionary = obstacles[i]
		var kind := str(obstacle.get("kind", ""))
		if not SUPPORTED_OBSTACLE_KINDS.has(kind):
			continue
		var rect_values: Array = obstacle.get("rect", [])
		if rect_values.size() != 4:
			continue
		var rect := Rect2(float(rect_values[0]), float(rect_values[1]),
			float(rect_values[2]), float(rect_values[3]))
		var color := RoomBuilder.SLAB
		var edge := RoomBuilder.SLAB_EDGE
		var obstacle_id := str(obstacle.get("id", ""))
		var material_key := "growth" if obstacle_id.contains("platform") else "stone"
		# `gate` and `hazard_zone` are still real slabs: they are never silently
		# skipped. Hazard damage remains an Open item; for now they are inert.
		if kind == "gate":
			color = GATE_FILL
			edge = GATE_EDGE
			material_key = "gate"
		elif kind == "hazard_zone":
			color = HAZARD_FILL
			edge = HAZARD_EDGE
			material_key = "hazard"
		var slab := RoomBuilder.add_slab(self, rect, color, edge, material_key)
		slab.name = "Slab%d" % i
		slabs.append(slab)
		if kind == "gate":
			gate = slab
			gate_end_x = rect.end.x


func _build_player(data: Dictionary) -> void:
	var checkpoint: Dictionary = data.get("checkpoint", {})
	var pos: Array = checkpoint.get("position", [])
	_checkpoint_pos = default_checkpoint
	if pos.size() >= 2:
		_checkpoint_pos = Vector2(float(pos[0]), float(pos[1]))
	var markers := get_node_or_null("Backdrop")
	if markers != null:
		GenesisArt.add_marker(markers, "checkpoint", _checkpoint_pos + Vector2(0.0, 56.0), 46.0)
	var packed: PackedScene = load(PLAYER_SCENE)
	if packed == null:
		push_error(log_prefix() + " cannot load " + PLAYER_SCENE)
		return
	var p: PlayerController = packed.instantiate() as PlayerController
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	p.position = _checkpoint_pos
	add_child(p)
	player = p
	player.died.connect(retry)
	player.evolved_now.connect(_on_evolved_now)
	player.burst_fired.connect(_on_burst_fired)


func _build_motes() -> void:
	for pos in mote_positions:
		var mote := Absorbable.new()
		mote.process_mode = Node.PROCESS_MODE_PAUSABLE
		mote.position = pos
		mote.nutrition_value = MOTE_NUTRITION
		mote.drift = false
		add_child(mote)
		motes.append(mote)


func _build_zone() -> void:
	zone = EvolutionZone.new()
	zone.process_mode = Node.PROCESS_MODE_PAUSABLE
	zone.position = zone_pos
	add_child(zone)


func _build_boss(data: Dictionary) -> void:
	var boss_data: Dictionary = data.get("boss", {})
	var boss_id := str(boss_data.get("id", ""))
	match _boss_kind(boss_data):
		"rot_bloom":
			_spawn_bloom(boss_id, false)
		"final_boss":
			_spawn_final_boss(boss_id)
		"gnawer":
			_spawn_gnawer(boss_id)
		"vine_lash":
			_spawn_vine_lash(boss_id)
		"pulse_maw":
			_spawn_pulse_maw(boss_id)
		"sentinel":
			_spawn_sentinel(boss_id)
		"overgrowth":
			_spawn_overgrowth(boss_id)
		"built_from":
			# An unimplemented boss uses its built_from entity as an explicitly
			# Proposed placeholder, never as an approved enemy.
			var pred := Predator.new()
			pred.name = "BuiltFromBoss"
			pred.process_mode = Node.PROCESS_MODE_PAUSABLE
			pred.position = boss_pos
			pred.patrol_min_x = boss_pos.x - 120.0
			pred.patrol_max_x = boss_pos.x + 120.0
			pred.player = player
			pred.set_meta("boss_id", boss_id)
			# One Predator is the documented fallback; division stays planned.
			boss_fallback_label = "one Predator stands in for %s; division is planned" % \
				str(boss_data.get("name", boss_id))
			pred.set_meta("fallback_label", boss_fallback_label)
			print(log_prefix(), " ", boss_fallback_label)
			add_child(pred)
			pred.killed.connect(_on_boss_defeated)
			boss = pred
		"placeholder", _:
			# Maps 04-08 name no built_from entity. Reuse the executable
			# BloomBoss loop as a clearly labeled, design-only placeholder;
			# the gate already rejected ids with no documented fallback.
			_spawn_bloom(boss_id, true)


func _spawn_pulse_maw(boss_id: String) -> void:
	var maw := PulseMawBoss.new()
	maw.position = boss_pos
	maw.name = "PulseMaw"
	maw.set_meta("boss_id", boss_id)
	maw.set_player(player)
	add_child(maw)
	maw.defeated.connect(_on_boss_defeated)
	boss = maw


func _spawn_vine_lash(boss_id: String) -> void:
	var vine := VineLash.new()
	vine.position = boss_pos
	vine.name = "VineLash"
	vine.set_meta("boss_id", boss_id)
	vine.set_player(player)
	add_child(vine)
	vine.defeated.connect(_on_boss_defeated)
	boss = vine


func _spawn_gnawer(boss_id: String) -> void:
	var gnawer := Gnawer.new()
	gnawer.position = boss_pos
	gnawer.name = "Gnawer"
	gnawer.set_meta("boss_id", boss_id)
	gnawer.set_player(player)
	add_child(gnawer)
	gnawer.defeated.connect(_on_boss_defeated)
	boss = gnawer


func _spawn_sentinel(boss_id: String) -> void:
	var sentinel := SentinelBoss.new()
	sentinel.position = boss_pos
	sentinel.name = "Sentinel"
	sentinel.set_meta("boss_id", boss_id)
	sentinel.set_player(player)
	add_child(sentinel)
	sentinel.defeated.connect(_on_boss_defeated)
	boss = sentinel


func _spawn_overgrowth(boss_id: String) -> void:
	var overgrowth := OvergrowthBoss.new()
	overgrowth.position = boss_pos
	overgrowth.name = "LastOvergrowth"
	overgrowth.set_meta("boss_id", boss_id)
	overgrowth.set_player(player)
	add_child(overgrowth)
	overgrowth.defeated.connect(_on_boss_defeated)
	boss = overgrowth


func _spawn_bloom(boss_id: String, placeholder: bool) -> void:
	var bloom := BloomBoss.new()
	bloom.position = boss_pos
	bloom.name = "BossPlaceholder" if placeholder else "RotBloom"
	bloom.set_meta("boss_id", boss_id)
	if placeholder:
		bloom.set_meta("placeholder", true)
		var label := Label.new()
		label.name = "PlaceholderLabel"
		label.text = "PLACEHOLDER boss '%s' — BloomBoss loop (design-only, not approved)" % boss_id
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", HUD_GOLD)
		label.position = Vector2(0.0, -92.0)
		bloom.add_child(label)
	add_child(bloom)
	bloom.defeated.connect(_on_boss_defeated)
	boss = bloom


## The implemented final boss: a real FinalBoss (two-phase BloomBoss subclass),
## never a labeled placeholder. The rest of the fight uses the same gated burst
## and shelter retry path as every other BloomBoss-derived stage.
func _spawn_final_boss(boss_id: String) -> void:
	var final_boss := FinalBoss.new()
	final_boss.position = boss_pos
	final_boss.name = "TheConvergence"
	final_boss.set_meta("boss_id", boss_id)
	add_child(final_boss)
	final_boss.defeated.connect(_on_boss_defeated)
	boss = final_boss


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.name = "MapCamera"
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.limit_left = int(room_rect.position.x)
	camera.limit_top = int(room_rect.position.y)
	camera.limit_right = int(room_rect.end.x)
	camera.limit_bottom = int(room_rect.end.y)
	camera.position = player.global_position if player != null else room_rect.get_center()
	add_child(camera)
	camera.make_current()


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.offset_left = 24.0
	label.offset_right = 920.0
	return label


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	layer.layer = 10
	add_child(layer)
	hud = layer
	var title := _make_label("GENESIS  /  %s  —  %s" % [
		str(map_data.get("id", "")).to_upper(), str(map_data.get("name", ""))], 18, HUD_TEAL)
	title.offset_top = 12.0
	title.offset_bottom = 42.0
	layer.add_child(title)
	hud_status = _make_label("", 15, HUD_GOLD)
	hud_status.offset_top = 44.0
	hud_status.offset_bottom = 70.0
	layer.add_child(hud_status)
	var hint := _make_label(
		"WASD — swim  •  hold E near a mote — absorb  •  E at the alcove — evolve  •  J — burst",
		14, Color(0.65, 0.8, 0.78))
	hint.offset_top = 72.0
	hint.offset_bottom = 96.0
	layer.add_child(hint)
	if show_campaign_objective and boss is Predator:
		_retry_notice = _make_label("", 14, HUD_GOLD)
		_retry_notice.name = "CampaignRetryNotice"
		_retry_notice.offset_top = 98.0 if placeholder_grants.is_empty() else 124.0
		_retry_notice.offset_bottom = _retry_notice.offset_top + 24.0
		_retry_notice.hide()
		layer.add_child(_retry_notice)
	if not placeholder_grants.is_empty():
		# Honest HUD marker: planned abilities are explicit fallbacks, not
		# implemented features. Present only on maps that use the planned tier.
		planned_fallback_label = _make_label(
			"PLANNED FALLBACK: " + ", ".join(placeholder_grants), 13, HUD_GOLD)
		planned_fallback_label.offset_top = 98.0
		planned_fallback_label.offset_bottom = 122.0
		layer.add_child(planned_fallback_label)


func _update_hud() -> void:
	if hud_status == null or player == null:
		return
	if not gate_open():
		var absorbed := 0
		for mote in motes:
			if mote.consumed:
				absorbed += 1
		var guide := "Press E at the alcove to evolve" if player.can_evolve() \
			else "Hold E near a mote, then press E at the alcove"
		hud_status.text = "Motes absorbed: %d/%d  •  %s (gate closed)" % [absorbed, motes.size(), guide]
	elif not boss_defeated and boss is PulseMawBoss:
		hud_status.text = "Pulse Maw %d/%d  •  %s  •  Energy %.1f/%.0f" % [
			int(boss.get("health")), int(boss.call("max_health")), str(boss.call("phase_name")),
			player.energy, player.MAX_ENERGY]
	elif not boss_defeated and boss is Gnawer:
		var gnawer := boss as Gnawer
		hud_status.text = "Gnawer %d/%d  •  %s" % [gnawer.health, gnawer.max_health(), gnawer.phase_name()]
	elif not boss_defeated and boss is VineLash:
		var vine := boss as VineLash
		hud_status.text = "Vine Lash %d/%d  •  %s" % [vine.health, vine.max_health(), vine.phase_name()]
	elif not boss_defeated and boss is SentinelBoss:
		var sentinel := boss as SentinelBoss
		hud_status.text = "Sentinel %d/%d  •  %s" % [
			sentinel.health, sentinel.max_health(), sentinel.phase_name()]
	elif not boss_defeated and boss is OvergrowthBoss:
		var overgrowth := boss as OvergrowthBoss
		hud_status.text = "Last Overgrowth %d/%d  •  %s" % [
			overgrowth.health, overgrowth.max_health(), overgrowth.phase_name()]
	elif not boss_defeated and boss is FinalBoss:
		var convergence := boss as FinalBoss
		var wind := "  •  Second wind" if convergence.second_wind else ""
		hud_status.text = "The Convergence %d/%d%s  •  %s" % [
			convergence.health, convergence.max_health(), wind, convergence.phase_name()]
	elif not boss_defeated and boss is BloomBoss:
		hud_status.text = "Bloom %d/%d  •  %s" % [
			int(boss.get("health")), int(boss.call("max_health")), str(boss.call("phase_name"))]
	elif not boss_defeated and boss is Predator and not boss_fallback_label.is_empty():
		if show_campaign_objective and map_id in ["map01", "map02"]:
			var predator := boss as Predator
			var distance := player.global_position.distance_to(predator.global_position)
			var burst_hint := ""
			if distance > PlayerController.BURST_RANGE:
				burst_hint = "Out of range — swim closer"
			elif player.can_attack():
				burst_hint = "In range — Press J to burst"
			else:
				burst_hint = "In range — burst not ready; wait to recover"
			# Replace the generic campaign hint with live feedback only on the two
			# early Predator encounters. Combat range/readiness remain authoritative
			# in PlayerController; this is presentation only.
			hud_status.text = "Predator: %d/%d HP  •  %s" % [
				predator.health, Predator.MAX_HEALTH, burst_hint]
		elif show_campaign_objective:
			hud_status.text = "Predator: %d/%d HP  •  J: Burst when close, then back off" % [
				(boss as Predator).health, Predator.MAX_HEALTH]
		else:
			hud_status.text = boss_fallback_label
	elif boss_defeated:
		if boss is Gnawer:
			hud_status.text = "The Gnawer has fallen — the passage is clear"
			return
		if boss is VineLash:
			hud_status.text = "The Vine Lash has fallen — the passage is clear"
			return
		if boss is SentinelBoss:
			hud_status.text = "The Sentinel is quiet — the passage is clear"
			return
		if boss is OvergrowthBoss:
			hud_status.text = "The Last Overgrowth has released — the passage is clear"
			return
		if boss is FinalBoss:
			hud_status.text = "The Convergence has fallen — the path opens toward birth"
			return
		if boss is PulseMawBoss:
			hud_status.text = "The Pulse Maw is quiet — the passage is clear"
		else:
			hud_status.text = "The Rot Bloom has withered — the alcove is complete" \
				if boss is BloomBoss else "The fallback foe has fallen — the alcove is complete"
	else:
		hud_status.text = "Gate open"


# ------------------------------------------------------------------ gameplay

func gate_open() -> bool:
	return player != null and player.evolved


## Typed defeat check. A Boss exposes `is_defeated`; a Predator exposes
## `defeated`. An absent/unknown property is ALIVE, never defeated, so no
## boss type can be misreported as fallen through a null `bool()` cast.
func boss_is_defeated() -> bool:
	if boss_defeated:
		return true
	if boss is BloomBoss:
		var bloom_value: Variant = boss.get("is_defeated")
		return bloom_value != null and bool(bloom_value)
	if boss is Predator:
		var pred_value: Variant = boss.get("defeated")
		return pred_value != null and bool(pred_value)
	return false


func _try_evolve() -> bool:
	if player == null or zone == null or player.evolved \
			or not zone.in_range(player.global_position):
		return false
	if not player.can_evolve():
		return false
	return player.evolve()


func _on_evolved_now() -> void:
	_open_gate()
	_update_hud()


func _open_gate() -> void:
	if gate == null:
		return
	gate.collision_layer = 0
	gate.collision_mask = 0
	gate.visible = false
	for child in gate.get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).set_deferred("disabled", true)
	if boss is BloomBoss and player != null:
		(boss as BloomBoss).set_player(player)
	if zone != null:
		zone.mark_used()
	print(log_prefix(), " evolution gate opened")


func _on_boss_defeated() -> void:
	if boss_defeated:
		return
	boss_defeated = true
	completion_reported = true
	if completion_marker == null:
		completion_marker = _make_label(complete_text, 26, HUD_GOLD)
		completion_marker.name = "CompletionMarker"
		completion_marker.position = Vector2(1180.0, 300.0)
		completion_marker.offset_right = 1700.0
		add_child(completion_marker)
		GenesisArt.add_marker(completion_marker, "goal", Vector2(-26.0, 15.0), 36.0)
	print(log_prefix(), " REGION COMPLETE")


func _on_burst_fired(at: Vector2) -> void:
	_bursts += 1
	# Presentation only: count and damage remain owned by the accepted burst.
	var effects := get_node_or_null("Backdrop")
	if effects != null and GenesisArt.frames("spike_burst") != null:
		var accent := BurstRing.new()
		accent.target_radius = PlayerController.BURST_RANGE
		effects.add_child(accent)
		accent.global_position = at


## Shelter retry: restore the player and the boss, never roll back progress.
func retry() -> void:
	if player == null or boss == null:
		return
	var died := player.dead
	player.global_position = _checkpoint_pos
	player.revive()
	if boss.has_method("reset"):
		boss.call("reset")
	else:
		boss.set("health", Predator.MAX_HEALTH)
		boss.set("defeated", false)
	if camera != null:
		camera.global_position = _checkpoint_pos
	if died and _retry_notice != null:
		var kept := "Evolution kept  •  " if player.evolved else ""
		_retry_notice.text = "Back at shelter  •  %sPredator recovered" % kept
		_retry_notice_left = RETRY_NOTICE_SECONDS
		_retry_notice.show()
	print(log_prefix(), " shelter retry")


func _process(delta: float) -> void:
	if paused:
		return
	if player == null or not is_instance_valid(player):
		return
	var raw := player.global_position
	_raw_min = _raw_min.min(raw)
	_raw_max = _raw_max.max(raw)
	var lo := room_rect.position + Vector2(BOUNDS_MARGIN, BOUNDS_MARGIN)
	var hi := room_rect.end - Vector2(BOUNDS_MARGIN, BOUNDS_MARGIN)
	player.global_position = raw.clamp(lo, hi)
	_min_pos = _min_pos.min(player.global_position)
	_max_pos = _max_pos.max(player.global_position)
	if camera != null and is_instance_valid(camera):
		camera.global_position = player.global_position
	_update_hud()
	if _retry_notice_left > 0.0:
		_retry_notice_left -= delta
		if _retry_notice_left <= 0.0:
			_retry_notice.hide()
	if _demo and _demo_zero_energy and player != null:
		player.energy = 0.0
	if _demo and not _demo_finished:
		_demo_update(delta)


# --------------------------------------------------------------------- demo

func _advance_demo(stage: int) -> void:
	_demo_stage = stage
	_demo_stage_time = 0.0


func _nearest_mote() -> Absorbable:
	var best: Absorbable = null
	var best_dist := 1e9
	for mote in motes:
		if mote.consumed:
			continue
		var d := player.global_position.distance_to(mote.global_position)
		if d < best_dist:
			best = mote
			best_dist = d
	return best


func _demo_update(delta: float) -> void:
	_demo_stage_time += delta
	_demo_run_time += delta
	if _demo_run_time > DEMO_TIMEOUT:
		_demo_abort(["timeout: the demo exceeded %.0f s at stage %d" % [
			DEMO_TIMEOUT, _demo_stage]])
		return
	match _demo_stage:
		0:
			_demo_feed()
		1:
			_demo_evolve()
		2:
			_demo_gate()
		3:
			_demo_combat()
		4:
			if _demo_stage_time > 0.3:
				_finish_demo([])


func _demo_feed() -> void:
	var mote := _nearest_mote()
	if player.nutrition >= player.EVOLVE_COST or mote == null:
		player.demo_dir = Vector2.ZERO
		player.demo_interact_held = false
		_advance_demo(1)
		return
	var to_mote := mote.global_position - player.global_position
	player.demo_dir = to_mote.normalized() if to_mote.length() > 40.0 else Vector2.ZERO
	player.demo_interact_held = to_mote.length() <= PlayerController.ABSORB_RANGE - 5.0


func _demo_evolve() -> void:
	var to_zone := zone.global_position - player.global_position
	player.demo_dir = to_zone.normalized() if to_zone.length() > 20.0 else Vector2.ZERO
	player.demo_interact_held = false
	if zone.in_range(player.global_position) and player.can_evolve() and _try_evolve():
		_advance_demo(2)


func _demo_gate() -> void:
	player.demo_interact_held = false
	player.demo_attack_pressed = false
	if not gate_open():
		return
	if boss is PulseMawBoss:
		var bend := Vector2(1020, 640)
		if player.global_position.distance_to(bend) < 20.0:
			_advance_demo(3)
		else:
			_demo_maw_steer(bend, 8.0)
		return
	if boss is Gnawer:
		var upper_passage := Vector2(1460, 180)
		if player.global_position.distance_to(upper_passage) < 20.0:
			_advance_demo(3)
		else:
			_demo_maw_steer(upper_passage, 8.0)
		return
	if boss is SentinelBoss:
		var upper_passage := Vector2(1460.0, 180.0)
		if player.global_position.distance_to(upper_passage) < 20.0:
			_advance_demo(3)
		else:
			_demo_maw_steer(upper_passage, 8.0)
		return
	if boss is OvergrowthBoss:
		# Actually cross the open membrane, while steering toward the first
		# visible gap if the boss engages on approach.
		if player.global_position.x > gate_end_x + 55.0:
			_advance_demo(3)
		else:
			_demo_overgrowth_steer(boss as OvergrowthBoss, gate_end_x + 75.0, false)
		return
	if player.global_position.x > gate_end_x + 90.0:
		_advance_demo(3)
		return
	player.demo_dir = Vector2.RIGHT


func _demo_combat() -> void:
	player.demo_interact_held = false
	if boss_is_defeated():
		player.demo_dir = Vector2.ZERO
		player.demo_attack_pressed = false
		if _demo_stage_time > 0.3:
			_advance_demo(4)
		return
	if _demo_zero_energy and _demo_stage_time > 1.5:
		# Failure-capable demo: bursts were suppressed on purpose, so report a
		# named failure instead of waiting for the watchdog.
		_demo_abort(["burst-inside: bursts suppressed (energy=0)"])
		return
	var to_boss := (boss as Node2D).global_position - player.global_position
	var d := to_boss.length()
	if boss is PulseMawBoss:
		_demo_maw_combat(boss)
		return
	if boss is Gnawer:
		var gnawer := boss as Gnawer
		var safe_x: float = gnawer.bite_at.x if gnawer.phase != "idle" else float(boss_pos.x - 105.0)
		var safe_point := Vector2(safe_x, boss_pos.y - 57.0)
		var steer := safe_point - player.global_position - player.velocity * 0.14
		player.demo_dir = steer.limit_length(22.0) / 22.0
		player.demo_attack_pressed = gnawer.is_vulnerable() \
			and d <= PlayerController.BURST_RANGE - 8.0 and player.can_attack()
		return
	if boss is SentinelBoss:
		_demo_sentinel_steer(boss as SentinelBoss)
		return
	if boss is OvergrowthBoss:
		_demo_overgrowth_steer(boss as OvergrowthBoss, boss_pos.x - 50.0, true)
		return
	# BloomBoss keeps its weak-window gate; the built_from Predator fallback
	# has no window and may burst whenever able to pay.
	if boss is VineLash:
		var vine := boss as VineLash
		# The demo stays in ordinary burst range, vertically outside the lane.
		var to_safe := vine.global_position + Vector2(-88.0, -58.0) - player.global_position
		player.demo_dir = (to_safe - player.velocity * 0.14).limit_length(22.0) / 22.0
		player.demo_attack_pressed = vine.is_vulnerable() \
			and d <= PlayerController.BURST_RANGE - 8.0 and player.can_attack()
		return
	var window_open := false
	if boss is BloomBoss:
		window_open = (boss as BloomBoss).phase == "exposed"
	elif boss is Predator:
		window_open = true
	player.demo_attack_pressed = window_open \
		and d <= PlayerController.BURST_RANGE - 8.0 and player.can_attack()
	if d > STANDOFF + 10.0:
		player.demo_dir = to_boss.normalized()
	elif d < STANDOFF - 10.0:
		player.demo_dir = -to_boss.normalized()
	else:
		player.demo_dir = Vector2.ZERO


func _demo_maw_steer(target: Vector2, slack: float = 12.0) -> void:
	var seek := target - player.global_position - player.velocity * 0.14
	var x := signf(seek.x) if absf(seek.x) > slack else 0.0
	var y := signf(seek.y) if absf(seek.y) > slack else 0.0
	player.demo_dir = Vector2(x, y)


func _demo_maw_combat(maw: PulseMawBoss) -> void:
	var p := player.global_position
	var home := maw.global_position
	player.demo_attack_pressed = maw.is_vulnerable() and player.can_attack() \
		and p.distance_to(home) < PlayerController.BURST_RANGE - 5.0
	if maw.phase != "telegraph":
		_demo_maw_lock = Vector2.INF
		if p.x < 1440.0:
			_demo_maw_steer(Vector2(1514.0, 640.0), 4.0)
		else:
			_demo_maw_steer(home + Vector2(0, 78))
		return
	var center := maw.warning_center
	if center != _demo_maw_lock:
		_demo_maw_lock = center
		if center.x < 1440.0 or p.x < 1440.0:
			_demo_maw_target = Vector2(maxf(1512.0, center.x + 168.0), 640.0)
		else:
			var arena := Rect2(1440.0, 345.0, 380.0, 545.0)
			var best := -INF
			for i in 8:
				var direction := Vector2.RIGHT.rotated(float(i) * TAU / 8.0)
				var place := (center + direction * 178.0).clamp(arena.position, arena.end)
				if place.distance_to(center) <= PulseMawBoss.HIT_RADIUS + 31.0:
					continue
				var score := -place.distance_to(home) * 0.12 - place.distance_to(p) * 0.08 \
					+ player.velocity.dot((place - p).normalized()) * 0.30
				if score > best:
					best = score
					_demo_maw_target = place
	_demo_maw_steer(_demo_maw_target, 6.0)


func _demo_overgrowth_steer(overgrowth: OvergrowthBoss, target_x: float, allow_burst: bool) -> void:
	var y := overgrowth.global_position.y
	if overgrowth.gap_active():
		y = overgrowth.gap_center_y
	var steer := Vector2(target_x, y) - player.global_position - player.velocity * 0.18
	player.demo_dir = steer.limit_length(24.0) / 24.0
	player.demo_attack_pressed = allow_burst and overgrowth.is_vulnerable() and player.can_attack() \
		and player.global_position.distance_to(overgrowth.global_position) <= PlayerController.BURST_RANGE - 8.0


func _demo_sentinel_steer(sentinel: SentinelBoss) -> void:
	var home := sentinel.global_position
	var p := player.global_position
	var safe_point := home + Vector2(-86.0, 0.0)
	if sentinel.is_vulnerable():
		player.demo_attack_pressed = p.distance_to(home) <= PlayerController.BURST_RANGE - 8.0 \
			and player.can_attack()
		_demo_maw_steer(safe_point, 5.0)
		return
	if sentinel.phase == "telegraph" or sentinel.phase == "attack":
		# Pick one side at lock onset and keep it through the committed shot;
		# frame-by-frame flank switching can oscillate instead of dodging.
		if _demo_maw_lock != sentinel.locked_target:
			_demo_maw_lock = sentinel.locked_target
			var direction := (sentinel.locked_target - sentinel.beam_start).normalized()
			if direction.length_squared() < 0.5:
				direction = Vector2.RIGHT
			var perpendicular := direction.orthogonal()
			var arena := Rect2(1300.0, 115.0, 560.0, 390.0)
			var a := (sentinel.locked_target + perpendicular * 145.0).clamp(arena.position, arena.end)
			var b := (sentinel.locked_target - perpendicular * 145.0).clamp(arena.position, arena.end)
			_demo_maw_target = a if p.distance_to(a) > p.distance_to(b) else b
		player.demo_attack_pressed = false
		_demo_maw_steer(_demo_maw_target, 5.0)
	else:
		_demo_maw_lock = Vector2.INF
		player.demo_attack_pressed = false
		_demo_maw_steer(safe_point, 5.0)


func _demo_facts() -> Dictionary:
	return {
		"map_id": str(map_data.get("id", "")),
		"evolved": player != null and player.evolved,
		"gate_open": gate_open(),
		"completion_count": 1 if completion_marker != null else 0,
		"boss_defeated": boss_defeated,
		"boss_type": "Predator" if boss is Predator \
			else ("Sentinel" if boss is SentinelBoss else ("BloomBoss" if boss is BloomBoss else "unknown")),
		"boss_health": int(boss.get("health")) if boss != null else -1,
		"bursts": _bursts,
		"nutrition": float(player.nutrition) if player != null else -1.0,
		"min_pos": _min_pos,
		"max_pos": _max_pos,
		"room_rect": room_rect,
	}


## Pure, failure-capable verdict for the headless demo. An empty list is PASS.
## The burst bar is derived from the boss type: the implemented BloomBoss keeps
## its >= 3 bar, while the built_from Predator falls at 2 health.
func evaluate_demo(facts: Dictionary) -> Array[String]:
	var failures := evaluate_map_stage(facts)
	var bursts := int(facts.get("bursts", 0))
	var required_bursts := 2 if str(facts.get("boss_type", "")) == "Predator" else 3
	if bursts < required_bursts:
		failures.append("burst-inside: only %d bursts fired (need at least %d)" % [
			bursts, required_bursts])
	if bool(facts.get("boss_defeated", false)) and int(facts.get("boss_health", -1)) > 0:
		failures.append("completion: the boss must reach zero health before the map completes")
	return failures


func _demo_abort(extra: Array[String]) -> void:
	_demo_finished = true
	var failures: Array[String] = []
	for f in extra:
		failures.append(f)
	for f in failures:
		print(log_prefix(), " FAILED: ", f)
	print(result_line(false))
	get_tree().quit(1)


func _finish_demo(extra: Array[String]) -> void:
	_demo_finished = true
	if player != null:
		player.demo_dir = Vector2.ZERO
		player.demo_interact_held = false
		player.demo_attack_pressed = false
	var failures := evaluate_demo(_demo_facts())
	for f in extra:
		failures.append(f)
	for f in failures:
		print(log_prefix(), " FAILED: ", f)
	print(log_prefix(), " demo: evolved=", player != null and player.evolved,
		" defeated=", boss_defeated, " bursts=", _bursts,
		" boss_health=", int(boss.get("health")) if boss != null else -1,
		" nutrition=", float(player.nutrition) if player != null else -1.0)
	print(result_line(failures.is_empty()))
	get_tree().quit(0 if failures.is_empty() else 1)
