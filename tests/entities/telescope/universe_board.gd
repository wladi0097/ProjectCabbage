## THE SURVEY's UNIVERSE board (tools/survey_sim.py universe_board, same indices), for suites that run
## the Survey without the scene; universe.tscn's Tiers/Universe authors the same numbers and titles. 37 nodes:
## 0 is home (LOCAL GROUP at the centre, r0 100, carrying GALAXY's 5e17 Earths), then 36 clusters on 8
## filaments (spokes 45 degrees apart). Each normal cluster's RANK (by depth from LOCAL GROUP) sets
## r0 = 1e17 · 20^rank and mass = 10^(18 + 8 · rank / 27) Earths. THE HOLDINGS (HOLDING, smallest
## first) carry r0 1e300 (resistance only) and SHARE of 1e30; the largest takes the rest. LANES are the
## filaments (both ways). ANGLE (degrees, the Planet's rotation.y) and DEPTH (hops from home; the
## orbit distance is 10 per hop) place each node.

const TITLE: Array[String] = ["LOCAL GROUP (HEAD OFFICE)", "ABELL 262", "VIRGO HOLDINGS", "ABELL 347",
		"FORNAX HOLDINGS", "ABELL 400", "COMA HOLDINGS", "ABELL 426", "ABELL 496", "ABELL 3558 (SUBSIDIARY)",
		"PERSEUS-PISCES HOLDINGS", "ABELL 539", "ABELL 1060", "ABELL 3571 (SUBSIDIARY)",
		"HYDRA-CENTAURUS HOLDINGS", "ABELL 1367", "ABELL 1644", "ABELL 3627 (SUBSIDIARY)", "HERCULES HOLDINGS",
		"ABELL 1795", "ABELL 2063", "ABELL 3667 (SUBSIDIARY)", "ABELL 2147", "SHAPLEY HOLDINGS", "ABELL 2199",
		"ABELL 2634", "ABELL 4038 (SUBSIDIARY)", "ABELL 3526", "LANIAKEA HOLDINGS (PARENT COMPANY)",
		"NGC 5044 GROUP", "NGC 4636 GROUP", "NGC 1399 GROUP", "NGC 5846 GROUP", "NGC 7619 GROUP",
		"NGC 2563 GROUP", "NGC 4325 GROUP", "NGC 533 GROUP"]
## -1: home or a holding.
const RANK: Array[int] = [-1, 0, -1, 1, -1, 2, -1, 3, 16, 21, -1, 4, 17, 22, -1, 5, 18, 23, -1, 6, 19, 24,
		26, -1, 7, 20, 25, 27, -1, 8, 9, 10, 11, 12, 13, 14, 15]
const HOLDING: Array[int] = [2, 4, 6, 10, 14, 18, 23, 28]
const SHARE: Array[float] = [0.002, 0.006, 0.015, 0.03, 0.06, 0.12, 0.27]
const LANES := [[1, 3, 5, 7, 11, 15, 19, 24, 29, 30, 31, 32, 33, 34, 35, 36], [0, 2, 29, 36], [1],
		[0, 4, 31, 32], [3], [0, 6, 34, 35], [5], [0, 8, 29, 30], [7, 9, 10], [8], [8], [0, 12, 32, 33],
		[11, 13, 14], [12], [12], [0, 16, 35, 36], [15, 17, 18], [16], [16], [0, 20, 30, 31], [19, 21, 22],
		[20], [20, 23], [22], [0, 25, 33, 34], [24, 26, 27], [25], [25, 28], [27], [0, 1, 7], [0, 7, 19],
		[0, 3, 19], [0, 3, 11], [0, 11, 24], [0, 5, 24], [0, 5, 15], [0, 1, 15]]
const ANGLE: Array[float] = [0.0, 0.0, 0.0, 135.0, 135.0, 270.0, 270.0, 45.0, 45.0, 57.0, 45.0, 180.0,
		180.0, 192.0, 180.0, 315.0, 315.0, 327.0, 315.0, 90.0, 90.0, 102.0, 90.0, 90.0, 225.0, 225.0, 237.0,
		225.0, 225.0, 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5]
const DEPTH: Array[int] = [0, 1, 2, 1, 2, 1, 2, 1, 2, 3, 3, 1, 2, 3, 3, 1, 2, 3, 3, 1, 2, 3, 3, 4, 1, 2, 3,
		3, 4, 1, 1, 1, 1, 1, 1, 1, 1]
const HOP := 10.0
const TOTAL := 1.0e30
const HOME_MASS := 5.0e17


static func r0(i: int) -> float:
	if i == 0:
		return 100.0
	return 1.0e300 if RANK[i] < 0 else 1.0e17 * pow(20.0, RANK[i])


static func mass(i: int) -> float:
	if i == 0:
		return HOME_MASS
	var h := HOLDING.find(i)
	if h < 0:
		return pow(10.0, 18.0 + 8.0 * RANK[i] / 27.0)
	if h < SHARE.size():
		return SHARE[h] * TOTAL
	var rest := TOTAL
	for k in TITLE.size():
		if k != i:
			rest -= mass(k)
	return rest


## Puts the UNIVERSE board on `survey`, with its positions (orbits that never turn), and returns it.
static func on(survey: Survey) -> Survey:
	var masses := PackedFloat64Array()
	var r0s := PackedFloat64Array()
	var lanes: Array[PackedInt32Array] = []
	var distance := PackedFloat64Array()
	var phase := PackedFloat64Array()
	var still := PackedFloat64Array()
	var parent := PackedInt32Array()
	for i in TITLE.size():
		masses.append(mass(i))
		r0s.append(r0(i))
		lanes.append(PackedInt32Array(LANES[i]))
		distance.append(HOP * DEPTH[i])
		phase.append(deg_to_rad(ANGLE[i]))
		still.append(0.0)
		parent.append(-1)
	survey.set_board(masses, r0s, lanes, PackedStringArray(TITLE))
	survey.set_orbits(distance, still, phase, parent)
	return survey
