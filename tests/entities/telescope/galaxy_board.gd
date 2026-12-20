## THE SURVEY's GALAXY board (tools/make_galaxy_board.py, tools/survey_sim.py GALAXY_NODES), for suites that
## run the Survey without the scene; universe.tscn's Tiers/Galaxy authors the same numbers. 38 nodes (48 until
## 2026-12-20: 10 filler trimmed, Survey.GALAXY_48) in three rough rings round home (0, ORION SPUR, r0 100, carrying
## SYSTEM's 333,450 Earths); 37 is the boss (CENTRAL FENNELING, last), reached only through CORN ACCOUNTS A (35, from
## TOMATO ACCOUNTS) and B (36, from SPUDUM-CENTAURUS).
## Every other node's RANK in the intended capture order (the 48-node board's: the trim kept them) sets r0 = 1e5 · 3e15^(rank/46) (CENTRAL FENNELING, rank 46,
## at 3e20) and mass = 10^(6.5 + MASS_STEP · rank) Earths; the boss takes the rest of 5e17. LANES are each
## node's neighbours (both ways).

const TITLE: Array[String] = ["ORION SPUR (BRANCH OFFICE)", "SAGITTARADISH A", "SAGITTARADISH B", "SAGITTARADISH C", "SAGITTARADISH D", "SAGITTARADISH E", "SAGITTARADISH F", "SAGITTARADISH H", "SAGITTARADISH J", "SAGITTARADISH K", "SPUDUM-CENTAURUS A", "SPUDUM-CENTAURUS B", "SPUDUM-CENTAURUS C", "SPUDUM-CENTAURUS E", "SPUDUM-CENTAURUS H", "SPUDUM-CENTAURUS I", "SPUDUM-CENTAURUS J", "TOMATO ACCOUNTS A", "TOMATO ACCOUNTS B", "TOMATO ACCOUNTS C", "TOMATO ACCOUNTS D", "TOMATO ACCOUNTS E", "TOMATO ACCOUNTS F", "TOMATO ACCOUNTS G", "TOMATO ACCOUNTS I", "PEA-SEUS A", "PEA-SEUS B", "PEA-SEUS C", "PEA-SEUS D", "PEA-SEUS E", "PEA-SEUS F", "PEA-SEUS H", "PEA-SEUS I", "PEA-SEUS J", "PEA-SEUS K", "CORN ACCOUNTS A", "CORN ACCOUNTS B", "CENTRAL FENNELING"]
const RANK: Array[int] = [-1, 15, 4, 30, 23, 20, 34, 39, 32, 42, 2, 16, 5, 25, 36, 38, 41, 6, 7, 22, 9, 17, 31, 28, 18, 0, 1, 11, 3, 10, 8, 27, 13, 21, 24, 44, 45, 46]
const LANES := [[10, 18, 25, 26], [2, 3, 4, 26], [1, 5, 6, 10], [1, 4, 30], [1, 3, 5, 7], [2, 4, 6, 9], [2, 5, 8, 12], [4, 8], [6, 7, 9], [5, 8], [0, 2, 11, 12], [10, 13], [6, 10], [11, 14, 15, 19], [13, 15], [13, 14, 16, 36], [15, 36], [18, 19, 20], [0, 17, 20, 21], [13, 17, 20, 22], [17, 18, 19, 21], [18, 20, 23, 24, 27], [19, 23, 35], [21, 22, 24, 35], [21, 23], [0, 26, 27, 28], [0, 1, 25, 29, 30], [21, 25, 28], [25, 27, 29, 31], [26, 28, 30, 32, 34], [3, 26, 29, 33], [28, 32], [29, 31, 33], [30, 32, 34], [29, 33], [22, 23, 36, 37], [15, 16, 35, 37], [35, 36]]
const TOTAL := 5.0e17
const HOME_MASS := 333450.0
const BOSS := 37
const CORE: Array[int] = [35, 36]
const R0_BASE := 1.0e5
const MASS_STEP := 0.6 * 14.0 / 46.0


static func r0(i: int) -> float:
	return 100.0 if RANK[i] < 0 else R0_BASE * pow(3.0e15, RANK[i] / 46.0)


static func mass(i: int) -> float:
	if RANK[i] < 0:
		return HOME_MASS
	if i == BOSS:
		var rest := TOTAL
		for k in BOSS:
			rest -= mass(k)
		return rest
	return pow(10.0, 6.5 + MASS_STEP * RANK[i])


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
