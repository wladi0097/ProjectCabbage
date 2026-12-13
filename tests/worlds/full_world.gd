extends RefCounted
## The full game's world for tests: MainStoryWorld.tscn with the later chapters placed (LateGame), as
## the full game has it once ready; not in the tree yet, so no _ready has run.

const WORLD := "res://worlds/MainStoryWorld.tscn"


static func instance() -> Node3D:
	var world := (load(WORLD) as PackedScene).instantiate() as Node3D
	(world.get_node("LateGame") as LateGame).place()
	return world
