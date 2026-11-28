extends SceneTree
## Contract-first unit test for a Map05, plain-swim Vine Lash experiment.
## Timing and lane dimensions are Proposed, not owner-approved feel.
const SCRIPT := preload("res://scripts/vine_lash.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(name: String, condition: bool) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
	printerr("[T] %s %s" % ["PASS" if condition else "FAIL", name])

func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame

func _player(at: Vector2) -> PlayerController:
	var player: PlayerController = load("res://scenes/player.tscn").instantiate()
	player.demo_active = true
	player.evolved = true
	player.demo_dir = Vector2.ZERO
	player.position = at
	get_root().add_child(player)
	return player

func _run() -> void:
	var player := _player(Vector2(980, 560))
	var boss = SCRIPT.new()
	boss.position = Vector2(1080, 560)
	boss.set_player(player)
	get_root().add_child(boss)
	await _physics_frames(2)
	check("distinct identity and MapStage protocol", boss is BloomBoss and boss.max_health() == 6 and boss.phase == "idle")
	check("existing spike-burst group sees boss", boss.is_in_group("predator"))
	check("readable lane matches horizontal sweep geometry", boss.attack_lane.size.x >= 260.0 and boss.attack_lane.size.y <= 90.0)
	check("Map05's ordinary approach remains inside burst reach", boss.attack_lane.has_point(boss.to_local(Vector2(980, 560))) and Vector2(980, 560).distance_to(boss.global_position) < PlayerController.BURST_RANGE)
	check("telegraph has a perpendicular swim exit", boss.attack_lane.has_point(boss.to_local(Vector2(1080, 560))) and not boss.attack_lane.has_point(boss.to_local(Vector2(1080, 680))))
	check("dodge above the sweep still leaves J in reach", not boss.attack_lane.has_point(boss.to_local(Vector2(980, 640))) and Vector2(980, 640).distance_to(boss.global_position) < PlayerController.BURST_RANGE)
	check("proposed attack rhythm makes a usable recoil", is_equal_approx(boss._duration_for("telegraph"), 0.8) and is_equal_approx(boss._duration_for("attack"), 0.2) and is_equal_approx(boss._duration_for("exposed"), 1.2))
	# The proxy still executes PlayerController.take_damage, but stays detached to
	# avoid opening a real audio device in this headless mechanics-only test.
	get_root().remove_child(player)

	boss.phase = "telegraph"
	player.position = Vector2(1080, 560)
	var before: int = player.health
	boss._try_hit_player()
	check("telegraph itself never damages", player.health == before)
	boss.phase = "attack"
	boss._try_hit_player()
	check("same-geometry lane damages a player inside sweep", player.health == before - 1)
	player._invuln = 0.0
	boss._try_hit_player()
	check("sweep cannot damage twice in one telegraphed attack", player.health == before - 1)
	boss.reset()
	player.health = PlayerController.MAX_HEALTH
	player._invuln = 0.0
	player.position = Vector2(1080, 560 + boss.attack_lane.size.y)
	boss.phase = "attack"
	boss._try_hit_player()
	check("ordinary vertical swim outside the visible lane evades", player.health == PlayerController.MAX_HEALTH)
	boss.reset()
	player.health = PlayerController.MAX_HEALTH
	player._invuln = 0.0
	player.position = Vector2(1080, 650)
	boss.phase = "attack"
	boss._physics_process(0.01)
	check("active sweep does not hurt a player still outside the lane", player.health == PlayerController.MAX_HEALTH)
	player.position = Vector2(1080, 560)
	boss._physics_process(0.01)
	check("entering the still-active visible sweep later takes one hit", player.health == PlayerController.MAX_HEALTH - 1)
	boss.reset()
	player.position = Vector2(980, 560)
	boss.phase = "exposed"
	var damage_allowed: bool = boss.take_damage(1)
	check("only recoil accepts J burst damage", damage_allowed and boss.health == 5)
	boss.phase = "attack"
	check("J outside recoil is rejected", not boss.take_damage(1) and boss.health == 5)
	boss.phase = "exposed"
	check("defeat becomes a quiet inert core rather than an exposed one",
		boss.take_damage(5) and boss.is_defeated and boss.phase_name() == "quiet" and not boss.take_damage(1))
	boss.reset()
	check("shelter reset clears boss state", boss.health == boss.max_health() and boss.phase == "idle" and not boss.is_defeated and not boss._lane_visual)
	print("VINE LASH RESULT: %d passed, %d failed" % [passed, failed])
	boss.free()
	player.free()
	await _physics_frames(1)
	quit(1 if failed else 0)
