extends SceneTree
## Proposed standalone mechanics, not a Map06 integration or owner playtest.
const SCRIPT := "res://scripts/gnawer.gd"
const HOME := Vector2(1740, 180)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(label: String, passed: bool) -> void:
	if not passed:
		failures += 1
	print("[T] %s %s" % ["PASS" if passed else "FAIL", label])

func _run() -> void:
	var data: Script = load(SCRIPT) if ResourceLoader.exists(SCRIPT) else null
	check("standalone Gnawer runtime exists", data != null)
	if data == null:
		quit(1)
		return
	var p: PlayerController = load("res://scenes/player.tscn").instantiate()
	p.position = Vector2(1635, 180)
	root.add_child(p)
	p.set_physics_process(false)
	var b = data.new()
	b.position = HOME
	root.add_child(b)
	b.set_physics_process(false)
	b.set_player(p)
	p.evolved = true
	check("stock Bloom stage and ordinary J group contract", b is BloomBoss and b.is_in_group("predator"))
	check("guard rejects early damage", not b.take_damage(1))
	b._physics_process(0.4)
	var lock_at: Vector2 = b.bite_at
	check("bite locks to ordinary Map06 approach on horizontal corridor", b.phase == "telegraph" and lock_at == Vector2(1635, 180))
	p.position.y = 260.0
	b._physics_process(0.4)
	check("body advances on visible fixed corridor without re-targeting", b.position.x < HOME.x and b.position.x > lock_at.x and b.position.y == HOME.y and b.bite_at == lock_at)
	check("same visible ellipse excludes perpendicular swim target", b.bite_contains(lock_at) and not b.bite_contains(p.position))
	check("ellipse edge is exact at x=56 and y=36", b.bite_contains(lock_at + Vector2(56, 0)) and not b.bite_contains(lock_at + Vector2(56.1, 0)) and b.bite_contains(lock_at + Vector2(0, 36)) and not b.bite_contains(lock_at + Vector2(0, 36.1)))
	check("burrow animation deals no damage", p.health == p.MAX_HEALTH)
	b._physics_process(0.4)
	check("at bite the body is at warned point; perpendicular dodge keeps health", b.phase == "attack" and b.position == lock_at and p.health == p.MAX_HEALTH)
	p.position = lock_at
	b._physics_process(0.05)
	check("bite hits once if inside its active drawn shape", p.health == p.MAX_HEALTH - 1)
	p._invuln = 0.0
	b._physics_process(0.05)
	check("same bite cannot hit twice", p.health == p.MAX_HEALTH - 1)
	b._physics_process(0.13)
	p.position = lock_at + Vector2(0, 80)
	p.evolved = true
	check("ordinary J hits real traceable group in recoil", b.phase == "exposed" and p.spike_burst() and b.health == b.max_health() - 1)
	b._physics_process(1.29)
	check("underside exposed until 1.3 seconds", b.is_vulnerable())
	b._physics_process(0.02)
	check("recoil closes after 1.3 s", not b.is_vulnerable())
	b.reset()
	check("shelter reset purges the locked bite, restores anchor/health", b.phase == "idle" and b.position == HOME and b.bite_at == HOME and b.health == b.max_health() and not b.is_defeated)
	p.position = Vector2(1500, 180)
	b._physics_process(0.4)
	check("far targets are clamped to the clear upper corridor", b.bite_at == Vector2(1610, 180))
	b.reset()
	# Reset from within take_damage's signal stack as MapStage retry does.
	p.position = lock_at
	p.health = 1
	p._invuln = 0.0
	p.died.connect(b.reset, CONNECT_ONE_SHOT)
	b._physics_process(0.4)
	b._physics_process(0.8)
	b._physics_process(0.01)
	check("reentrant shelter reset during bite does not leak old phase", b.phase == "idle" and b.health == b.max_health() and b.position == HOME)
	var defeats := [0]
	b.defeated.connect(func(): defeats[0] += 1)
	b.phase = "exposed"
	check("stock defeat emits once and later hits are ignored", b.take_damage(b.max_health()) and b.is_defeated and not b.take_damage(1) and defeats[0] == 1)
	for item in p.get_children():
		if item is AudioStreamPlayer:
			item.stop()
	await create_timer(0.4).timeout
	p.free()
	b.free()
	print("[T] Gnawer result: %d failed" % failures)
	quit(1 if failures else 0)
