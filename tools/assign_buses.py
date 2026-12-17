"""Puts every sound in every scene on its table's bus (research/sound-mix-plan.md).

Rerunnable and idempotent: run from anywhere, `python tools/assign_buses.py`. It rewrites every
`bus = &"..."` and `sound_bus = &"..."` line naming SFX, War or a table bus (Sfx*) in each .tscn by the
scene's folder (FOLDERS, first match wins) with a short hand-checked override list (FILES, NODES), and
gives every instanced upgrade tree a `sound_bus` for its scene. Music, Radio, WarMusic and Master lines
are left alone. The lock test (tests/every_sound_follows_a_volume_slider_test.gd) catches any miss.
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
DIRS = ["entities", "ui", "worlds", "globalScripts", "full"]
UPGRADE_TREE = "res://entities/components/upgrade_tree/upgrade_tree.tscn"

# (path prefix, bus): first match wins.
FOLDERS = [
    ("entities/map_table/", "SfxMap"),
    ("entities/war/", "SfxMap"),
    ("entities/farm_tv/", "SfxFarm"),
    ("entities/farm_screen/", "SfxFarm"),
    ("entities/farm_tree/", "SfxFarm"),
    ("entities/telescope/", "SfxSpace"),
    ("entities/rocket/", "SfxSpace"),
    ("ui/", "SfxUi"),
    ("globalScripts/", "SfxUi"),
    ("", "SfxDesk"),
]
# Whole scenes off their folder's bus.
FILES = {
    "entities/telescope/telescope.tscn": "SfxDesk",  # The telescope standing on the desk.
    "entities/telescope/final_directive.tscn": "SfxDesk",  # Its beam lands on the desk.
    "entities/cabbage_gun/cabbage_gun.tscn": "SfxUi",  # The ending's own: clear of its silence.
    "entities/cabbage_gun/leaf_burst.tscn": "SfxUi",
    "entities/boss_report/boss_report.tscn": "SfxUi",  # Screen overlays, shown at any table.
    "entities/milestone/milestone_memo.tscn": "SfxUi",
}
# (scene, node name): single players off their scene's bus.
NODES = {
    ("worlds/MainStoryWorld.tscn", "Ambience"): "SfxRoom",  # The room tone, heard at every table.
    ("entities/farm_tv/farm_tv.tscn", "Thud"): "SfxDesk",  # The remote lands on the desk.
    ("entities/farm_tv/farm_tv.tscn", "DeskClick"): "SfxDesk",  # The remote pressed on the desk.
    ("entities/farm_tv/farm_tv.tscn", "DeskHover"): "SfxDesk",  # The remote hovered on the desk.
    ("entities/map_table/map_table.tscn", "ViewIn"): "SfxDesk",  # Its lamp clicks as the pan leaves the desk.
}

REWRITTEN = re.compile(r'^(sound_bus|bus) = &"(SFX|War|Sfx\w*)"$')
HEADER = re.compile(r'^\[node name="([^"]+)"')
EXT = re.compile(r'^\[ext_resource [^\]]*path="([^"]+)"[^\]]* id="([^"]+)"')


def bus_for(rel: str, node: str) -> str:
    if (rel, node) in NODES:
        return NODES[(rel, node)]
    if rel in FILES:
        return FILES[rel]
    return next(bus for prefix, bus in FOLDERS if rel.startswith(prefix))


def assign(text: str, rel: str) -> str:
    lines = text.split("\n")
    trees = {m.group(2) for m in map(EXT.match, lines) if m and m.group(1) == UPGRADE_TREE}
    out = []
    node = None
    for at, line in enumerate(lines):
        header = HEADER.match(line)
        if line.startswith("["):
            node = header.group(1) if header else None
        m = REWRITTEN.match(line)
        if m and node is not None:
            line = '%s = &"%s"' % (m.group(1), bus_for(rel, node))
        out.append(line)
        if header and any('instance=ExtResource("%s")' % t in line for t in trees) and not has_sound_bus(lines, at):
            out.append('sound_bus = &"%s"' % bus_for(rel, node))  # The tree's own sounds follow its scene.
    return "\n".join(out)


def has_sound_bus(lines: list, header: int) -> bool:
    for line in lines[header + 1:]:
        if line.startswith("["):
            return False
        if line.startswith("sound_bus = "):
            return True
    return False


def main() -> None:
    changed = 0
    for d in DIRS:
        for path in sorted((ROOT / d).rglob("*.tscn")):
            raw = path.read_bytes().decode("utf-8")
            new = assign(raw, path.relative_to(ROOT).as_posix())
            if new != raw:
                path.write_bytes(new.encode("utf-8"))
                changed += 1
    print("assign_buses: %d scene(s) changed" % changed)


def _check() -> None:
    scene = "\n".join([
        '[ext_resource type="PackedScene" path="%s" id="t"]' % UPGRADE_TREE,
        '[node name="A" type="AudioStreamPlayer" parent="."]',
        'bus = &"War"',
        '[node name="Ambience" type="AudioStreamPlayer" parent="."]',
        'bus = &"SFX"',
        '[node name="Song" type="AudioStreamPlayer" parent="."]',
        'bus = &"Music"',
        '[node name="Tree" parent="." instance=ExtResource("t")]',
        'layout_mode = 2',
    ])
    once = assign(scene, "worlds/MainStoryWorld.tscn")
    assert 'bus = &"SfxDesk"' in once and 'bus = &"SfxRoom"' in once and 'bus = &"Music"' in once, once
    assert once.count('sound_bus = &"SfxDesk"') == 1, once
    assert assign(once, "worlds/MainStoryWorld.tscn") == once  # Idempotent.
    assert 'bus = &"SfxMap"' in assign(scene, "entities/war/depot/depot_sheet.tscn")


if __name__ == "__main__":
    _check()
    main()
