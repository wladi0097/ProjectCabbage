## A small lane board for the suites that test the lane rules (routes, walkouts, raids, clashes, the
## autopilot, the seal) without the scene: GALAXY as it was before the 48-node board (2026-11-28), 16
## nodes. 0 is home (r0 100, carrying SYSTEM's 333,450 Earths), 15 the boss (last). Every other node's
## RANK sets r0 = 3e6 · 10^rank and mass = 10^(6.5 + 0.6 · rank) Earths; the boss takes the rest of 5e17.
## LANES are each node's neighbours (both ways). The real GALAXY is galaxy_board.gd.

const TITLE: Array[String] = ["ORION SPUR (BRANCH OFFICE)", "PEA-SEUS A", "PEA-SEUS B", "PEA-SEUS C",
		"SAGITTARADISH A", "SAGITTARADISH B", "SAGITTARADISH C", "SPUDUM-CENTAURUS A", "SPUDUM-CENTAURUS B",
		"SPUDUM-CENTAURUS C", "TOMATO ACCOUNTS A", "TOMATO ACCOUNTS B", "TOMATO ACCOUNTS C", "CORN ACCOUNTS A",
		"CORN ACCOUNTS B", "CENTRAL FENNELING"]
const RANK: Array[int] = [-1, 0, 4, 8, 1, 5, 9, 2, 6, 10, 3, 7, 11, 12, 13, 14]
const LANES := [[1, 4], [0, 2, 10], [1, 3, 11], [2, 12, 13], [0, 5, 7], [4, 6, 8], [5, 9, 14], [4, 8],
		[7, 5, 9], [8, 6, 15], [1, 11], [10, 2, 12], [11, 3, 15], [3, 14, 15], [6, 13, 15], [9, 12, 13, 14]]
const TOTAL := 5.0e17
const HOME_MASS := 333450.0
const BOSS := 15


static func r0(i: int) -> float:
	return 100.0 if RANK[i] < 0 else 3.0e6 * pow(10.0, RANK[i])


static func mass(i: int) -> float:
	if RANK[i] < 0:
		return HOME_MASS
	if i == BOSS:
		var rest := TOTAL
		for k in BOSS:
			rest -= mass(k)
		return rest
	return pow(10.0, 6.5 + 0.6 * RANK[i])


## Puts the GALAXY board on `survey` and returns it.
static func on(survey: Survey) -> Survey:
	var masses := PackedFloat64Array()
	var r0s := PackedFloat64Array()
	var lanes: Array[PackedInt32Array] = []
	for i in TITLE.size():
		masses.append(mass(i))
		r0s.append(r0(i))
		lanes.append(PackedInt32Array(LANES[i]))
	survey.set_board(masses, r0s, lanes, PackedStringArray(TITLE))
	return survey
