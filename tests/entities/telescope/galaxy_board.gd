## THE SURVEY's GALAXY board (tools/make_galaxy_board.py, tools/survey_sim.py GALAXY_NODES), for suites that
## run the Survey without the scene; universe.tscn's Tiers/Galaxy authors the same numbers. 48 nodes in three
## rough rings round home (0, ORION SPUR, r0 100, carrying SYSTEM's 333,450 Earths); 47 is the boss (CENTRAL
## FENNELING, last), reached only through CORN ACCOUNTS A (45, from TOMATO ACCOUNTS) and B (46, from SPUDUM-CENTAURUS).
## Every other node's RANK in the intended capture order sets r0 = 1e5 · 3e15^(rank/46) (CENTRAL FENNELING, rank 46,
## at 3e20) and mass = 10^(6.5 + MASS_STEP · rank) Earths; the boss takes the rest of 5e17. LANES are each
## node's neighbours (both ways).

const TITLE: Array[String] = ["ORION SPUR (BRANCH OFFICE)", "SAGITTARADISH A", "SAGITTARADISH B", "SAGITTARADISH C", "SAGITTARADISH D", "SAGITTARADISH E", "SAGITTARADISH F", "SAGITTARADISH G", "SAGITTARADISH H", "SAGITTARADISH I", "SAGITTARADISH J", "SAGITTARADISH K", "SAGITTARADISH L", "SPUDUM-CENTAURUS A", "SPUDUM-CENTAURUS B", "SPUDUM-CENTAURUS C", "SPUDUM-CENTAURUS D", "SPUDUM-CENTAURUS E", "SPUDUM-CENTAURUS F", "SPUDUM-CENTAURUS G", "SPUDUM-CENTAURUS H", "SPUDUM-CENTAURUS I", "SPUDUM-CENTAURUS J", "TOMATO ACCOUNTS A", "TOMATO ACCOUNTS B", "TOMATO ACCOUNTS C", "TOMATO ACCOUNTS D", "TOMATO ACCOUNTS E", "TOMATO ACCOUNTS F", "TOMATO ACCOUNTS G", "TOMATO ACCOUNTS H", "TOMATO ACCOUNTS I", "TOMATO ACCOUNTS J", "PEA-SEUS A", "PEA-SEUS B", "PEA-SEUS C", "PEA-SEUS D", "PEA-SEUS E", "PEA-SEUS F", "PEA-SEUS G", "PEA-SEUS H", "PEA-SEUS I", "PEA-SEUS J", "PEA-SEUS K", "PEA-SEUS L", "CORN ACCOUNTS A", "CORN ACCOUNTS B", "CENTRAL FENNELING"]
const RANK: Array[int] = [-1, 15, 4, 30, 23, 20, 34, 33, 39, 40, 32, 42, 37, 2, 16, 5, 29, 25, 19, 43, 36, 38, 41, 6, 7, 22, 9, 17, 31, 28, 26, 18, 35, 0, 1, 11, 3, 10, 8, 14, 27, 13, 21, 24, 12, 44, 45, 46]
const LANES := [[13, 24, 33, 34], [2, 3, 4, 34], [1, 5, 6, 13], [1, 4, 7, 38], [1, 3, 5, 8], [2, 4, 6, 9, 11], [2, 5, 10, 12, 15], [3, 8], [4, 7, 9], [5, 8, 10], [6, 9, 11], [5, 10, 12], [6, 11], [0, 2, 14, 15], [13, 16, 17], [6, 13, 16, 18], [14, 15, 17, 19, 22], [14, 16, 20, 21, 25], [15, 19], [16, 18, 20], [17, 19, 21], [17, 20, 22, 46], [16, 21, 46], [24, 25, 26], [0, 23, 26, 27], [17, 23, 26, 28], [23, 24, 25, 27, 30], [24, 26, 29, 31, 32, 35], [25, 29, 45], [27, 28, 30, 45], [26, 29, 31], [27, 30, 32], [27, 31], [0, 34, 35, 36], [0, 1, 33, 37, 38], [27, 33, 36, 39], [33, 35, 37, 40], [34, 36, 38, 41, 43], [3, 34, 37, 42, 44], [35, 40], [36, 39, 41], [37, 40, 42], [38, 41, 43], [37, 42, 44], [38, 43], [28, 29, 46, 47], [21, 22, 45, 47], [45, 46]]
const TOTAL := 5.0e17
const HOME_MASS := 333450.0
const BOSS := 47
const CORE: Array[int] = [45, 46]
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
