## THE SURVEY's SYSTEM board as the scene authors it (universe.tscn, Tiers/System), for suites that run
## the Survey without the scene. universe_test checks the scene still equals it.
## By index: 0 EARTH, 1 THE MOON, 2 MERCURY, 3 MARS, 4 PLUTO, 5 GANYMEDE, 6 TITAN, 7 VENUS, 8 URANUS,
## 9 NEPTUNE, 10 SATURN, 11 JUPITER, 12 THE SUN (the boss, last). Real masses in Earths (the Sun absorbs
## the rest so the board sums to TOTAL) and the authored resistance (contract §2.2).

const MASS: Array[float] = [1.0, 0.0123, 0.0553, 0.107, 0.0022, 0.0248, 0.0225, 0.815, 14.5,
		17.1, 95.2, 317.8, 333003.3609]
const R0: Array[float] = [100.0, 1.25, 5.0, 15.0, 50.0, 150.0, 150.0, 500.0, 1500.0, 1800.0,
		6000.0, 20000.0, 150000.0]
const TITLE: Array[String] = ["EARTH", "THE MOON", "MERCURY", "MARS", "PLUTO", "GANYMEDE", "TITAN", "VENUS",
		"URANUS", "NEPTUNE", "SATURN", "JUPITER", "THE SUN"]
const TOTAL := 333450.0
const SUN := 12


## Puts the SYSTEM board on `survey` (no orbits) and returns it.
static func on(survey: Survey) -> Survey:
	survey.set_board(PackedFloat64Array(MASS), PackedFloat64Array(R0), [], PackedStringArray(TITLE))
	return survey
