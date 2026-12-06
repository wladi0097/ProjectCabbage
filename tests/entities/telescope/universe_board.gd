## THE SURVEY's UNIVERSE board (tools/survey_sim.py universe_board, same indices), for suites that run
## the Survey without the scene; universe.tscn's Tiers/Universe authors the same numbers and titles. 37 nodes:
## 0 is home (LOCAL GROUP at the centre, r0 100, carrying GALAXY's 5e17 Earths), then 36 clusters on 8
## filaments (spokes 45 degrees apart). Each normal cluster's RANK (by depth from LOCAL GROUP) sets
## r0 = 1e17 · 20^rank (×SPREAD per earlier cluster of its rank) and mass = 10^(18 + 8 · rank / 27) Earths. THE HOLDINGS (HOLDING, smallest
## first) carry r0 1e300 (resistance only) and SHARE of 1e30; the largest takes the rest. LANES are the
## filaments (both ways). ANGLE (degrees, the Planet's rotation.y) and DEPTH (hops from home; the
## orbit distance is 10 per hop) place each node.
## Doubled 2026-11-29 (tools/make_universe_board.py): 36 cheap clusters appended at index 37 on (the old
## 37 keep their indices, so old saves keep their owners): CHICKPEA (37-52) an inner belt 2 hops out at
## ranks 0-3, ASPARAGUS (53-72) an outer belt at ranks 6-17, both far below the holdings. 73 nodes.

const TITLE: Array[String] = ["LOCAL GROUP (HEAD OFFICE)", "BEETCO 262", "VIRGOURD HOLDINGS", "BEETCO 347", "TURNIP & SONS",
		"BEETCO 400", "OKRA-COMA HOLDINGS", "BEETCO 426", "BEETCO 496", "BEETCO 3558 (SUBSIDIARY)",
		"PARSNIP-PISCES HOLDINGS", "BEETCO 539", "BEETCO 1060", "BEETCO 3571 (SUBSIDIARY)",
		"HYDRA-CELERIAC HOLDINGS", "BEETCO 1367", "BEETCO 1644", "BEETCO 3627 (SUBSIDIARY)", "HERCULEEKS HOLDINGS",
		"BEETCO 1795", "BEETCO 2063", "BEETCO 3667 (SUBSIDIARY)", "BEETCO 2147", "SHALLOT & SHAPLEY", "BEETCO 2199",
		"BEETCO 2634", "BEETCO 4038 (SUBSIDIARY)", "BEETCO 3526", "AUBERGINE CAPITAL (PARENT COMPANY)",
		"LENTIL 5044 GROUP", "LENTIL 4636 GROUP", "LENTIL 1399 GROUP", "LENTIL 5846 GROUP", "LENTIL 7619 GROUP",
		"LENTIL 2563 GROUP", "LENTIL 4325 GROUP", "LENTIL 533 GROUP", "CHICKPEA 7", "CHICKPEA 16", "CHICKPEA 31",
		"CHICKPEA 40", "CHICKPEA 44", "CHICKPEA 51", "CHICKPEA 62", "CHICKPEA 68", "CHICKPEA 79 (DORMANT ACCOUNT)",
		"CHICKPEA 87", "CHICKPEA 90", "CHICKPEA 92 (PETTY CASH)", "CHICKPEA 95", "CHICKPEA 97", "CHICKPEA 98",
		"CHICKPEA 100 (SHELL COMPANY)", "ASPARAGUS 85", "ASPARAGUS 119", "ASPARAGUS 133", "ASPARAGUS 194", "ASPARAGUS 223 (BRANCH)",
		"ASPARAGUS 370", "ASPARAGUS 478", "ASPARAGUS 520", "ASPARAGUS 754", "ASPARAGUS 851 (UNDER AUDIT)", "ASPARAGUS 1185",
		"ASPARAGUS 1314", "ASPARAGUS 1656 (BRANCH)", "ASPARAGUS 1689", "ASPARAGUS 1835", "ASPARAGUS 2029",
		"ASPARAGUS 2142 (UNDER AUDIT)", "ASPARAGUS 2218", "ASPARAGUS 2256", "ASPARAGUS 2319 (BRANCH)"]
## -1: home or a holding.
const RANK: Array[int] = [-1, 0, -1, 1, -1, 2, -1, 3, 16, 21, -1, 4, 17, 22, -1, 5, 18, 23, -1, 6, 19, 24, 26, -1, 7, 20, 25, 27,
		-1, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3, 6, 13, 8, 15, 10, 17,
		12, 7, 14, 9, 16, 11, 6, 13, 8, 15, 10, 17, 12, 7]
const HOLDING: Array[int] = [2, 4, 6, 10, 14, 18, 23, 28]
const SHARE: Array[float] = [0.002, 0.006, 0.015, 0.03, 0.06, 0.12, 0.27]
const LANES := [[1, 3, 5, 7, 11, 15, 19, 24, 29, 30, 31, 32, 33, 34, 35, 36], [0, 2, 29, 36, 37, 52], [1],
		[0, 4, 31, 32, 42, 43], [3], [0, 6, 34, 35, 48, 49], [5], [0, 8, 29, 30, 38, 39], [7, 9, 10, 55],
		[8, 56, 57], [8], [0, 12, 32, 33, 44, 45], [11, 13, 14, 63], [12, 63, 64], [12],
		[0, 16, 35, 36, 50, 51], [15, 17, 18, 69, 70], [16, 70, 71], [16], [0, 20, 30, 31, 40, 41],
		[19, 21, 22], [20, 58, 59], [20, 23, 57, 58], [22], [0, 25, 33, 34, 46, 47], [24, 26, 27],
		[25, 66, 67], [25, 28, 65, 66], [27], [0, 1, 7, 37, 38], [0, 7, 19, 39, 40], [0, 3, 19, 41, 42],
		[0, 3, 11, 43, 44], [0, 11, 24, 45, 46], [0, 5, 24, 47, 48], [0, 5, 15, 49, 50], [0, 1, 15, 51, 52],
		[1, 29], [7, 29], [7, 30], [19, 30], [19, 31], [3, 31], [3, 32, 61], [11, 32], [11, 33], [24, 33],
		[24, 34, 67], [5, 34], [5, 35], [15, 35, 69], [15, 36], [1, 36], [54, 72], [53, 55], [8, 54], [9, 57],
		[9, 22, 56], [21, 22, 59], [21, 58, 60], [59, 61], [43, 60, 62], [61], [12, 13], [13, 65], [27, 64],
		[26, 27], [26, 47, 68], [67, 69], [16, 50, 68], [16, 17], [17, 72], [53, 71]]
const ANGLE: Array[float] = [0.0, 0.0, 0.0, 135.0, 135.0, 270.0, 270.0, 45.0, 45.0, 57.0, 45.0, 180.0, 180.0, 192.0, 180.0, 315.0,
		315.0, 327.0, 315.0, 90.0, 90.0, 102.0, 90.0, 90.0, 225.0, 225.0, 237.0, 225.0, 225.0, 22.5, 67.5,
		112.5, 157.5, 202.5, 247.5, 292.5, 337.5, 13.0, 32.0, 58.0, 77.0, 103.0, 122.0, 148.0, 167.0, 193.0,
		212.0, 238.0, 257.0, 283.0, 302.0, 328.0, 347.0, 3.6, 20.0, 37.1, 55.2, 74.5, 94.4, 114.2, 133.0,
		150.6, 167.4, 182.9, 196.2, 211.1, 229.0, 250.9, 275.5, 299.3, 319.4, 335.8, 349.8]
const DEPTH: Array[int] = [0, 1, 2, 1, 2, 1, 2, 1, 2, 3, 3, 1, 2, 3, 3, 1, 2, 3, 3, 1, 2, 3, 3, 4, 1, 2, 3,
		3, 4, 1, 1, 1, 1, 1, 1, 1, 1]
## The appended clusters (index 37 on) sit at their own distance (10 a hop, as DEPTH), not HOP · DEPTH.
const DISTANCE: Array[float] = [14.3263, 16.2481, 16.2481, 14.3263, 14.3263, 16.2481, 16.2481, 14.3263, 14.3263, 16.2481, 16.2481,
		14.3263, 14.3263, 16.2481, 16.2481, 14.3263, 34.9260, 37.0586, 30.1883, 38.1489, 28.4967, 33.8258,
		31.9613, 35.4069, 30.5975, 40.8281, 31.4110, 36.2713, 31.2730, 30.3688, 23.2499, 29.6278, 24.0732,
		31.8152, 32.4935, 37.0296]
const HOP := 10.0
## Every cluster its own r0 (2026-12-06): the n-th cluster of a rank (by index, from 0) takes ×SPREAD^n.
const SPREAD := 1.5
const TOTAL := 1.0e30
const HOME_MASS := 5.0e17


static func r0(i: int) -> float:
	if i == 0:
		return 100.0
	if RANK[i] < 0:
		return 1.0e300
	return 1.0e17 * pow(20.0, RANK[i]) * pow(SPREAD, RANK.slice(0, i).count(RANK[i]))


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
		distance.append(HOP * DEPTH[i] if i < DEPTH.size() else DISTANCE[i - DEPTH.size()])
		phase.append(deg_to_rad(ANGLE[i]))
		still.append(0.0)
		parent.append(-1)
	survey.set_board(masses, r0s, lanes, PackedStringArray(TITLE))
	survey.set_orbits(distance, still, phase, parent)
	return survey
