class_name ChapterSelect
extends Control
## After the ending (unlock(), when the end card starts) the main menu shows CHAPTERS: this page, one
## start per chapter. Loading one overwrites the save (after a confirmation), so the unlock lives in
## the Profile (globalScripts/profile.gd), outside it. The starts ship in every export
## (chapter_starts/), apart from the debug-only start points (ui/sub/debug_starts), and load the same way.
## The demo has no chapter starts (Demo.FULL_ONLY), so it never shows CHAPTERS.

signal exited

const DebugStarts := preload("res://ui/sub/debug_starts.gd")
const Demo := preload("res://globalScripts/demo.gd")
## One start per chapter, in order (the page's buttons, same order); "" is chapter 1: a new game.
## 3A is the home map (PROCURE MARKET INTELLIGENCE in the tray, the Findings to stamp it), 3B the world
## map just stamped (EXTEND THE MAPS BEYOND THE BORDER). Chapter 4 also starts at each survey tier (4B
## SYSTEM just after the launch, 4C GALAXY just after SYSTEM files itself, 4D UNIVERSE just after GALAXY
## files itself). 5 THE OFFICE: the universe converted, FINAL DIRECTIVE played, the gun card dealt.
const STARTS := [
	"",
	"res://ressources/save/chapter_starts/2_the_farm.tres",
	"res://ressources/save/chapter_starts/3_the_map.tres",
	"res://ressources/save/chapter_starts/3b_the_world.tres",
	"res://ressources/save/chapter_starts/4_the_stars.tres",
	"res://ressources/save/chapter_starts/4a_the_system.tres",
	"res://ressources/save/chapter_starts/4b_the_galaxy.tres",
	"res://ressources/save/chapter_starts/4c_the_universe.tres",
	"res://ressources/save/chapter_starts/5_the_office.tres",
]

## The chapter picked, waiting for its confirmation (STARTS).
var chapter := 0


static func unlock() -> void:
	Profile.write("chapter_select", "unlocked", true)


static func is_unlocked() -> bool:
	return not Demo.active() and Profile.read("chapter_select", "unlocked", false)


## Overwrites the save with chapter `index`'s start (0 is chapter 1) and reloads the world.
static func start(index: int) -> void:
	if STARTS[index].is_empty():
		SaveManager.reset_save()
	else:
		DebugStarts.start(STARTS[index])


func _unhandled_input(event: InputEvent) -> void:
	if visible && event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()


func enable() -> void:
	show()


func go_back() -> void:
	if !visible:
		return
	%ChapterConfirm.hide()
	hide()
	exited.emit()


func _on_chapter_clicked(index: int) -> void:
	chapter = index
	%ChapterConfirm.show()


func _on_chapter_confirmed() -> void:
	start(chapter)
