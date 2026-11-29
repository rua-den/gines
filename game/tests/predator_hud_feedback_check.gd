extends SceneTree
## Regression check for live Map01/02 campaign Predator burst guidance.

const MAPS := ["res://scenes/map01.tscn", "res://scenes/map02.tscn"]
var passed := 0
var failed := 0


func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		passed += 1
	else:
		failed += 1
	print("[T] %s %-44s %s" % ["PASS" if condition else "FAIL", label, detail])


func _make_stage(path: String, campaign: bool = true) -> Node:
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var stage := packed.instantiate()
	stage.set("show_campaign_objective", campaign)
	root.add_child(stage)
	await process_frame
	return stage


func _status(stage: Node) -> String:
	stage.call("_update_hud")
	var label := stage.get("hud_status") as Label
	return label.text if label != null else ""


func _exercise_campaign_map(path: String, map_name: String) -> void:
	var stage := await _make_stage(path)
	if stage == null:
		_check("%s scene loads" % map_name, false)
		return
	var player := stage.get("player") as Node2D
	var boss := stage.get("boss") as Node2D
	if player == null or boss == null or not (boss is Predator):
		_check("%s campaign Predator fixture" % map_name, false)
		stage.queue_free()
		return
	var gate_guide := _status(stage)
	_check("%s closed gate keeps evolution guide" % map_name,
		gate_guide.contains("gate closed") and not gate_guide.contains("Press J"), gate_guide)
	player.set("evolved", true)
	player.set("energy", float(player.get("MAX_ENERGY")))
	player.set("_burst_cooldown", 0.0)
	player.global_position = boss.global_position + Vector2(-PlayerController.BURST_RANGE - 1.0, 0.0)
	_check("%s outside radius explains distance" % map_name,
		_status(stage).to_lower().contains("out of range"), _status(stage))
	player.global_position = boss.global_position + Vector2(-PlayerController.BURST_RANGE, 0.0)
	_check("%s exact radius offers J" % map_name,
		_status(stage).contains("Press J"), _status(stage))
	player.set("energy", 0.0)
	_check("%s low energy is not ready" % map_name,
		_status(stage).to_lower().contains("not ready"), _status(stage))
	player.set("energy", float(player.get("MAX_ENERGY")))
	player.set("_burst_cooldown", 1.0)
	_check("%s cooldown is not ready" % map_name,
		_status(stage).to_lower().contains("not ready"), _status(stage))
	stage.queue_free()
	await process_frame


func _initialize() -> void:
	for i in MAPS.size():
		await _exercise_campaign_map(MAPS[i], "Map0%d" % (i + 1))
	var standalone := await _make_stage(MAPS[0], false)
	if standalone != null:
		var standalone_player := standalone.get("player") as Node2D
		if standalone_player != null:
			standalone_player.set("evolved", true)
		var expected_fallback: String = standalone.get("boss_fallback_label")
		_check("standalone Map01 keeps fallback proof copy",
			_status(standalone) == expected_fallback, _status(standalone))
		standalone.queue_free()
	else:
		_check("standalone Map01 scene loads", false)
	var later := await _make_stage("res://scenes/map03.tscn", true)
	if later != null:
		var later_player := later.get("player") as Node2D
		if later_player != null:
			later_player.set("evolved", true)
		var before := _status(later)
		_check("later boss status stays its phase HUD",
			before.begins_with("Bloom ") and not before.contains("Press J"), before)
		later.queue_free()
	else:
		_check("later boss scene loads", false)
	await process_frame
	print("[T] predator_hud_feedback_check: ", "ALL PASS" if failed == 0 else "%d FAILED" % failed)
	quit(0 if failed == 0 else 1)
