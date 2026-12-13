# Full-game-only content

Everything in this folder ships in the full game only: the demo export ("Windows Demo" in
export_presets.cfg, feature tag `demo`) excludes `full/*` (see globalScripts/demo.gd,
FULL_ONLY, which lists the other full-only files too: the later chapters' entity folders and assets).

`late_game.tscn` holds the later chapters' desk pieces (farm TV, map table, field line, telescope,
final directive, the ending). `worlds/components/late_game.gd` (LateGame, a node in
MainStoryWorld) places them in the world at start in the full game only, and is the one way
chapter-1 code reaches full-only files (`LateGame.rules`, null in the demo or when missing).
Never name a full-only class or path from shared code; `tests/globalScripts/demo_test.gd` checks it.
