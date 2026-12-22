class_name Cabbage
extends RigidBody3D
## One unit of stock, and heavy: held, it accelerates toward the hand with capped force and
## speed, so a throw needs a deliberate drag. Let go and it keeps the momentum it built up.
## Out through the window gap is a sale; the SaleWindow marks it sold, or sends it out and back
## when the street refuses it (`away` meanwhile). Every cabbage is in the "cabbages" group.
## A rotten one (set before it enters the tree) is grey and slumped: sold, it is fined (SaleWindow);
## binned, it is gone (RottenBin). A mid-air catch calls `caught` on the "catch_combo" group; a
## chute unit that lands uncaught (on the desk, or at rest atop something) calls `missed` (a mini
## falling from upstairs never does).

signal bumped(speed: float)

const MESHES: Array[Mesh] = [
	preload("res://assets/meshes/Props/cabbage_a.res"),
	preload("res://assets/meshes/Props/cabbage_b.res"),
	preload("res://assets/meshes/Props/cabbage_c.res"),
]
const HOLD_HEIGHT := 0.9
## The held cabbage stays on the room side of the window wall.
const NEAREST_WALL_Z := -0.68
## Each cabbage is up to this much smaller or bigger (mesh, collider and mass).
const SIZE_SPREAD := 0.1
## A grab squeezes it GRIP narrower along the camera's screen-horizontal (the pinch, the way the
## glove closes on it), deeper and taller to keep its volume: in over GRIP_IN seconds, then back
## critically damped (never past round) by GRIP_TIME. A firm squeeze, not jelly.
const GRIP := 0.33
const GRIP_IN := 0.05
const GRIP_TIME := 0.2
## Held, it leans its top toward where it is dragged: up to TILT (rad) at max_speed, eased in at TILT_RATE.
const TILT := deg_to_rad(8.0)
const TILT_RATE := 10.0
## Let go, it stretches up to STRETCH longer along the throw (full at STRETCH_FULL m/s), relaxing in STRETCH_TIME.
const STRETCH := 0.03
const STRETCH_FULL := 5.0
const STRETCH_TIME := 0.12
## A bump squashes it along the world's up: BUMP_SQUASH.x at the Bump sound's softest audible speed,
## BUMP_SQUASH.y at its loudest (m/s, BUMP_SPEED), gone in BUMP_TIME, no rebound.
const BUMP_SQUASH := Vector2(0.02, 0.06)
const BUMP_SPEED := Vector2(0.4, 3.0)
const BUMP_TIME := 0.08
## Hovered (and not held), it lifts HOVER_LIFT m, easing up at LIFT_RATE.x and down at LIFT_RATE.y.
const HOVER_LIFT := 0.01
const LIFT_RATE := Vector2(30.0, 20.0)
## Hovering cabbages rustle at most once in this many seconds over all of them (sweeping a pile).
const RUSTLE_GAP := 0.15
## A mid-air catch turns it a quarter turn (rad) in the hand over CATCH_SPIN_TIME seconds, easing out.
const CATCH_TURN := TAU / 4.0
const CATCH_SPIN_TIME := 0.45
const ROTTEN_MATERIAL := preload("res://assets/materials/cabbage_rotten.tres")
## A rotten one sags: this much lower, a little wider.
const SLUMP := Vector3(1.08, 0.78, 1.08)
## A mini unit's linear size (mesh, collider; mass goes with its cube, about a quarter).
const MINI_SCALE := 0.63
## A research unit: a cold cyan lab glow, and a faint light of the same tint (RESEARCH_GLOW strong) on the
## mat around it. Calm (2026-12-22): brighter, four or five of them outshone the green cabbages.
const RESEARCH_MATERIAL := preload("res://assets/materials/cabbage_research.tres")
const RESEARCH_LIGHT := Color(0.45, 0.9, 1.0)
const RESEARCH_GLOW := 0.25
## A golden unit (desk card golden_cabbage): cold metallic gold, the one exception to the palette.
const GOLD_MATERIAL := preload("res://assets/materials/cabbage_gold.tres")
## A mini: the plain look (PLAIN_MATERIAL, the scene's) 20% less saturated, so the full cabbage
## stays the greenest thing on the desk.
const MINI_MATERIAL := preload("res://assets/materials/cabbage_mini.tres")
const PLAIN_MATERIAL := preload("res://assets/materials/cabbage.tres")
## A condensed cabbage (`units` over 1) is denser, never bigger (decision 2026-11-14: one holding 16
## is the size of a plain one; only its count tells): its mass is units times, and it drags behind
## the hand: its carry acceleration is divided by units ^ CONDENSED_WEIGHT (2: ×0.8, 4: ×0.63).
## It also sounds heavier: its bump, grab, chute roll and sale play units ^ -CONDENSED_PITCH lower
## (2: ×0.87, 4: ×0.76). Weight and pitch stop growing at HEFT_MAX cabbages in one (×0.5, ×0.66).
const HEFT_MAX := 8
const CONDENSED_WEIGHT := 0.33
const CONDENSED_PITCH := 0.2
## What it holds shows as a number projected onto its leaves (the Number decal, only on the cabbage
## render layer), upright to the camera however it rolls: white digits (DIGITS, DIGIT_W wide, set
## DIGIT_STEP apart) on a NUMBER_SIZE square, tinted by count_colour.
const DIGITS := preload("res://assets/textures/cabbage_number/cabbage_number_digits.png")
const DIGIT_W := 120
const DIGIT_STEP := 96
const NUMBER_SIZE := 256
## The decal sits this far toward the camera from the centre, so it prints the near side only.
const NUMBER_LIFT := 0.1
## The number's tint by count: 2-3, 4-7, 8-15, 16-31, 32 and up. Cold pale inks, bright, never loud.
const COUNT_COLOURS: Array[Color] = [
	Color(0.93, 0.95, 0.94),  # paper white
	Color(0.56, 0.78, 1.0),  # ice blue
	Color(1.0, 0.8, 0.44),  # docket amber
	Color(1.0, 0.56, 0.5),  # warning salmon
	Color(0.78, 0.62, 1.0),  # carbon-copy lilac
]
## Let go by the hand near the bin (RottenBin.let_go_over), it may drop in for this long (a drop or
## a short toss lands by then).
const BIN_GRACE := 1.0
## With no carry weight (save.carry_weight 0) a held unit keeps up with the hand, up to this speed (m/s).
## 11.2: 20% under the first 14, which the user found too hardcore (2026-11-16); still 2x max_speed.
const FREE_SPEED := 11.2
## A flying unit touching something with its centre this high or lower has landed. The desk top is
## at 0.76, so the biggest unit lies on it at 0.88 (tools/_combo_probe.gd saw desk landings at
## 0.84-0.90); the chute's lip grazes a unit at 1.06 as it is flung.
const LANDED_Y := 0.95
## Slower than this (m/s) for REST_TIME seconds, a flying unit has come to rest wherever it is.
const REST_SPEED := 0.3
const REST_TIME := 0.3
## Once SHIELD_CARD is stamped rotten cabbages are quarantined: a rotten one and a regular one (any
## kind that is not rotten) pass through each other (a collision exception both ways, quarantine), so
## no throw or roll knocks a rotten one out of the window; a rotten one and the coin robots pass through
## each other too. Everything else (desk, walls, the hands, the player, other rotten ones) it still
## meets as before; its layers and mass never change.
const SHIELD_CARD := "rotten_shield"
## The coin robots' bodies (CoinVacuums), which a quarantined rotten one passes through.
const VACUUM_GROUP := &"vacuum_units"
## Once projector node ROT_EXEMPT is bought a rotten one landing uncaught is no miss (_land).
const ROT_EXEMPT := "combo_rot_exempt"
## A rotten one left on the desk bursts after FUSE seconds (held by any hand the count pauses; binned
## or sold it never bursts): a grey-green puff (ROT_PUFF) and the same fine as selling it
## (SaleWindow.fine). Its last SWELL_FROM seconds it swells up to SWELL bigger and shakes harder
## (shake_at), its last QUIVER_FROM seconds a fast quiver.
const FUSE := 180.0
const SWELL_FROM := 30.0
const SWELL := 0.25
const QUIVER_FROM := 5.0
## Seconds before the burst its swelling creaks (the creak runs into the pop).
const CREAK_FROM := 2.4
## Shake: the mesh's sway (m) as the swelling starts and at the burst, and how fast it shakes
## (rad/s) while swelling and in the quiver.
const SHAKE := Vector2(0.002, 0.008)
const QUIVER := 0.012
const SHAKE_SPEED := Vector2(14.0, 60.0)
const ROT_PUFF := preload("res://entities/cabbage/rot_puff.tscn")
## A rotten one gives off faint stink lines (STINK_LINES), so it reads as rotten from above; at most
## STINK_CAP on the desk at once (later ones go without, the frame time stays flat). The lines ride
## with the head (flicked, carried, pulled out) but not its tumble, face the camera and rise along the
## desk camera's up, so on screen they rise straight up from the head whichever way it rolls.
const STINK_LINES := preload("res://entities/components/stink_lines.tscn")
const STINK_CAP := 12
## Pulled out through the window gap it stretches up to PULL_STRETCH longer along the pull (a refused
## one PULL_STRETCH_REFUSED), as if drawn through a pneumatic tube; on the drawn mesh only.
const PULL_STRETCH := 0.08
const PULL_STRETCH_REFUSED := 0.04
## Thrown back by the street, it looks "returned goods" (RETURNED, an overlay toward the mat's grey)
## for RETURNED_HOLD s, easing back over RETURNED_FADE s.
const RETURNED := preload("res://entities/cabbage/returned_goods.tres")
const RETURNED_HOLD := 1.2
const RETURNED_FADE := 0.6

## How hard it is pulled toward the hand per metre of lag.
@export var follow := 18.0
## Acceleration cap (m/s²): the weight. Lower = heavier.
@export var max_accel := 60.0
## Carry speed cap (m/s). The window needs about 3.5 from the bottom half of the mat.
@export var max_speed := 5.5

var sold := false
var rotten := false
## Seconds left before a rotten one bursts (FUSE).
var fuse := FUSE
## A mini unit (entities/mini_drop/): a quarter-size free one, sold at save.mini_value of the price.
## Never rotten. Set before it enters the tree, like rotten.
@warning_ignore("shadowed_global_identifier")
var mini := false
## Grown from a mini in the growing station (grow): a full-size unit that is still no stock, sold at
## the full price and counted as sold.
var grown := false
## A research unit: glows a cold cyan, yields save.research_mult times the Findings in the QA bay. Never rotten.
var research := false
## A golden unit from a golden farm square: stock (save.golden_stock), sold for save.golden_sale times
## the price or analysed for save.golden_lab times the Findings. Never rotten, mini or research.
var golden := false
## How many cabbages from stock it holds: 1, or more for a condensed one (desk card condense,
## CabbageFeeder.condensed): it leaves the stock, sells, is analysed and is counted as that many, and
## shows a number (2) on its leaves. Set before it enters the tree, like rotten. Minis and rotten ones: always 1.
var units := 1
## The number shown on its leaves (shown_count): its units, or for a rotten one the condense it stakes.
var _shown := 1
## Last thrown by a hired hand (Associate._throw), not the player: SaleWindow counts its sale as the hand's.
var lobbed := false
## Sent by the mini tube (MiniDrop), into the window gap or the research lab, not thrown by the player.
var tubed := false
## Out of the window or on its way back after a refusal: the SaleWindow leaves it alone.
var away := false
## Seconds the SaleWindow has seen it off the mat in a row.
var stray_time := 0.0
## Flung off the chute and not landed yet (lands_on, settled): grabbing it now is a catch.
var in_flight := false:
	set(flying):
		in_flight = flying
		_still = 0.0
		$Interactable.catchable = flying
## It has touched the desk (lands_on) or come to rest somewhere (settled) since it left the chute:
## a lit-crate hit before that pays double once WindowTargets.DIRECT_NODE is bought.
var touched_desk := false
## Seconds in a row a flying unit has been nearly still (settled).
var _still := 0.0
var _held := false
## It has left save.stock (leave_stock).
var _left_stock := false
## Until this tick (msec) the RottenBin may take it (aim_for_bin).
var _bin_until := 0
var _look := Basis()
## Seconds since the grab, the throw and the last bump (each shapes it for a moment: grip_at,
## stretch_at, bump_at), the axes they act along and how hard.
var _grip_t := INF
var _throw_t := INF
var _bump_t := INF
var _pinch := Vector3.RIGHT
var _throw_dir := Vector3.FORWARD
var _throw_power := 0.0
var _bump := 0.0
## The pull through the gap: its direction (world) and how far it is stretched along it now.
var _pull_dir := Vector3.FORWARD
var _pull_stretch := 0.0
## The held lean (axis * angle, world) and the hover lift (m), both eased.
var _tilt := Vector3.ZERO
var _lift := 0.0
var _hovered := false
## A swelling rotten one's sway (m, world).
var _shake := Vector3.ZERO
## When any cabbage last rustled under the hand (msec).
static var _rustled_at := -100000
## Caught in mid-air: the turn (rad, about the world's up) of its little spin in the hand.
var _spin := 0.0:
	set(angle):
		_spin = angle
		_pose()
var _spinning: Tween
## Its collision exceptions with the other kind are set (quarantine).
var _quarantined := false
## How much bigger a swelling rotten one is drawn (swell_at).
var _swell := 1.0
## One digits texture per count shown so far, shared by every cabbage holding that many.
static var _count_textures := {}


## A condensed cabbage's count (top level: placed every frame, it never rolls with the body).
@onready var _number: Decal = $Number
@onready var _layer := collision_layer
@onready var _mask := collision_mask


func _ready() -> void:
	add_to_group(&"cabbages")
	$Mesh.mesh = MESHES[randi() % MESHES.size()]
	var size := randf_range(1.0 - SIZE_SPREAD, 1.0 + SIZE_SPREAD) * (MINI_SCALE if mini else 1.0)
	mass *= size * size * size * heft(units)
	max_accel /= pow(heft(units), CONDENSED_WEIGHT)
	_shown = shown_count(units, rotten, SaveManager.save.condense)
	_number.visible = _shown > 1
	set_process(_shown > 1)
	if _shown > 1:
		_number.texture_albedo = count_texture(_shown)
		_number.texture_emission = _number.texture_albedo
		_number.modulate = count_colour(_shown)
	_look = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * 1.5 * size)
	if rotten:
		$Mesh.material_override = ROTTEN_MATERIAL
		_look = Basis.from_scale(SLUMP) * _look
		if get_tree().get_nodes_in_group(&"stink_lines").size() < STINK_CAP:
			add_child(STINK_LINES.instantiate())
	elif golden:
		$Mesh.material_override = GOLD_MATERIAL
	elif research:
		$Mesh.material_override = RESEARCH_MATERIAL
		var glow := OmniLight3D.new()
		glow.light_color = RESEARCH_LIGHT
		glow.light_energy = RESEARCH_GLOW
		glow.omni_range = 0.35
		add_child(glow)
	elif mini:
		$Mesh.material_override = MINI_MATERIAL
	$Mesh.basis = _look
	var ball := $Shape.shape.duplicate() as SphereShape3D
	ball.radius *= size
	$Shape.shape = ball
	$Interactable.grabbed.connect(_on_grabbed)
	$Interactable.released.connect(_on_released)
	$Interactable.hovered.connect(_on_hovered.bind(true))
	$Interactable.unhovered.connect(_on_hovered.bind(false))
	body_entered.connect(func(body: Node) -> void:
		if lands_on(body, global_position.y):
			touched_desk = true
			if in_flight:
				_land()
		bumped.emit(linear_velocity.length()))
	$Bump.pitch_scale = heavy_pitch(units)
	$Grab.pitch_scale = heavy_pitch(units)
	bumped.connect(func(speed: float) -> void: $Bump.cue(global_position, speed))
	bumped.connect(_on_bumped)
	$Interactable.grabbed.connect(func() -> void: $Grab.cue(global_position))
	if SaveManager.save.stamped.has(SHIELD_CARD):
		quarantine()


## The number a cabbage holding `count` shows: `count`; a `rotten` one save.`condense`, the stake its fine
## (SaleWindow.fine_for) and its bin rebate (RottenBin.rebate) are counted in, though it holds one.
static func shown_count(count: int, is_rotten: bool, condense: int) -> int:
	return maxi(condense, 1) if is_rotten else count


## The cabbages a cabbage holding `count` weighs and sounds like: `count`, at most HEFT_MAX.
static func heft(count: int) -> int:
	return clampi(count, 1, HEFT_MAX)


## How much lower a cabbage holding `count` cabbages sounds than a plain one (a pitch scale).
static func heavy_pitch(count: int) -> float:
	return pow(heft(count), -CONDENSED_PITCH)


## The tint of the number on a cabbage holding `count`: one colour per doubling (COUNT_COLOURS).
static func count_colour(count: int) -> Color:
	var doublings := String.num_int64(maxi(count, 2), 2).length() - 2  # 2-3: 0, 4-7: 1, 8-15: 2 ...
	return COUNT_COLOURS[mini(doublings, COUNT_COLOURS.size() - 1)]


## The digits of `count`, white, centred on a square (made once per count, then shared). Three
## digits or more (chapter 4's CONDENSE past 96) are set at full size, then shrunk to fit the width.
static func count_texture(count: int) -> Texture2D:
	if not _count_textures.has(count):
		var digits := DIGITS.get_image()
		digits.convert(Image.FORMAT_RGBA8)
		var text := str(count)
		var wide := DIGIT_W + DIGIT_STEP * (text.length() - 1)
		var line := Image.create_empty(maxi(wide, NUMBER_SIZE), digits.get_height(), false, Image.FORMAT_RGBA8)
		for i in text.length():
			line.blend_rect(digits, Rect2i(text[i].to_int() * DIGIT_W, 0, DIGIT_W, digits.get_height()),
					Vector2i(int((line.get_width() - wide) / 2.0) + i * DIGIT_STEP, 0))
		if line.get_width() > NUMBER_SIZE:
			line.resize(NUMBER_SIZE, roundi(line.get_height() * float(NUMBER_SIZE) / line.get_width()), Image.INTERPOLATE_LANCZOS)
		var square := Image.create_empty(NUMBER_SIZE, NUMBER_SIZE, false, Image.FORMAT_RGBA8)
		square.blend_rect(line, Rect2i(Vector2i.ZERO, line.get_size()), Vector2i(0, int((NUMBER_SIZE - line.get_height()) / 2.0)))
		square.generate_mipmaps()
		_count_textures[count] = ImageTexture.create_from_image(square)
	return _count_textures[count]


## The number's turn for a camera turned `view`: it projects along the view (decal -y away from the
## camera) with the digits' tops toward the camera's up.
static func number_basis(view: Basis) -> Basis:
	var turn := view.orthonormalized()
	return Basis(turn.x, turn.z, -turn.y)


## A condensed cabbage's number, every frame: just in front of its centre, facing the camera. And
## while it is being handled (grip, lean, stretch, bump, hover lift) its shape; once all of that has
## settled a plain cabbage stops processing until the next touch (_wake).
func _process(delta: float) -> void:
	if _shown > 1:
		var camera := get_viewport().get_camera_3d()
		var level := Basis.IDENTITY if camera == null else number_basis(camera.global_basis)
		_number.global_transform = Transform3D(level, global_position + level.y * NUMBER_LIFT)
	_grip_t += delta
	_throw_t += delta
	_bump_t += delta
	var lean := tilt_toward(linear_velocity, max_speed) if _held else Vector3.ZERO
	_tilt = _tilt.lerp(lean, 1.0 - exp(-TILT_RATE * delta))
	var up := HOVER_LIFT if _hovered and not _held else 0.0
	_lift = lerpf(_lift, up, 1.0 - exp(-(LIFT_RATE.x if up > _lift else LIFT_RATE.y) * delta))
	var resting := not _held and not _hovered and _grip_t >= GRIP_TIME and _throw_t >= STRETCH_TIME \
			and _bump_t >= BUMP_TIME and _tilt.length() < 0.001 and _lift < 0.0002
	if resting:
		_tilt = Vector3.ZERO
		_lift = 0.0
	_pose()
	if resting:
		set_process(_shown > 1)


## Something started shaping it: process until it has settled again.
func _wake() -> void:
	set_process(true)


## Whether it came out of the stock (and so leaves it when sold, binned or analysed): minis and
## grown ones never did.
func is_stock() -> bool:
	return not mini and not grown


## Still counted in save.stock: a stock unit that hasn't left it yet (out of the chute, it can't pay
## a card: UpgradeDesk.units_out).
func in_stock() -> bool:
	return is_stock() and not _left_stock


## It leaves the stock (sold, binned or analysed), once: its `units` off save.stock (one, or what a
## condensed one holds), and off golden_stock if golden, never below 0. Minis and grown ones never were stock.
func leave_stock(save: SaveGame) -> void:
	if not in_stock():
		return
	_left_stock = true
	save.stock = maxi(save.stock - units, 0)
	if golden:
		save.golden_stock = maxi(save.golden_stock - units, 0)


## The growing station's work, out of sight in the tube: the mini becomes a full-size unit (mesh,
## collider and mass back up from MINI_SCALE), still no stock.
func grow() -> void:
	if not mini:
		return
	mini = false
	grown = true
	if $Mesh.material_override == MINI_MATERIAL:
		$Mesh.material_override = PLAIN_MATERIAL
	resize(1.0 / MINI_SCALE)


## Grows (or shrinks) it `factor` times: mesh, collider, and the mass with its cube. The cabbage gun
## drops one sized to the object it converted (Convertible).
func resize(factor: float) -> void:
	_look = Basis.from_scale(Vector3.ONE * factor) * _look
	$Mesh.basis = _look
	var ball := $Shape.shape.duplicate() as SphereShape3D
	ball.radius *= factor
	$Shape.shape = ball
	mass *= factor * factor * factor


## A flight ends when it lands (lands_on, or settles off the desk): a miss unless it is a mini, or
## a rotten one once ROT_EXEMPT is bought.
func _land() -> void:
	in_flight = false
	touched_desk = true
	if not mini and not (rotten and SaveManager.save.tree_bought.has(ROT_EXEMPT)):
		for combo: CatchCombo in get_tree().get_nodes_in_group(&"catch_combo"):
			combo.missed()


## Whether touching `body` with its centre at `height` lands a flying unit: anything but another
## cabbage (flying, held or lying about), down at desk level. Higher up (grazing the ramp's lip, the
## chute's walls, atop a pile) it is still in the air and catchable; there only coming to rest ends it.
static func lands_on(body: Node, height: float) -> bool:
	return not body is Cabbage and height <= LANDED_Y


## Whether a flying unit has come to rest: below REST_SPEED for `still` seconds (atop a pile, on a
## ledge), so no flight stays catchable forever.
static func settled(still: float) -> bool:
	return still >= REST_TIME


func _physics_process(delta: float) -> void:
	if rotten and not _quarantined and SaveManager.save.stamped.has(SHIELD_CARD):
		quarantine()  # The card was stamped while it lay out.
	if burning():
		_tick_fuse(delta)
	if in_flight:
		_still = _still + delta if linear_velocity.length() < REST_SPEED else 0.0
		if settled(_still):
			_land()
	if not _held:
		return
	var target := Hand.point_on_height(HOLD_HEIGHT)
	target.z = maxf(target.z, NEAREST_WALL_Z)
	linear_velocity = held_velocity(SaveManager.save.carry_weight, linear_velocity, target - global_position,
			delta, follow, max_accel, max_speed)


## Its fuse is burning: rotten, out on the desk and in nobody's hand (the player's, or a hired hand
## carrying it to the bin: frozen, like rolling down the ramp or being pulled into the bin).
func burning() -> bool:
	return rotten and not sold and not away and not _held and not freeze


## A rotten one on the desk burns `delta` of its fuse: in the last SWELL_FROM seconds it swells and
## shakes, at 0 it bursts.
func _tick_fuse(delta: float) -> void:
	fuse -= delta
	if fuse <= CREAK_FROM and fuse + delta > CREAK_FROM:
		$Creak.play()
	if fuse <= 0.0:
		burst()
	elif fuse <= SWELL_FROM:
		_swell = swell_at(fuse)
		var speed := SHAKE_SPEED.y if fuse <= QUIVER_FROM else SHAKE_SPEED.x
		var time := Time.get_ticks_msec() / 1000.0 * speed
		_shake = Vector3(sin(time * 1.3), 0.0, cos(time)) * shake_at(fuse)
		_pose()


## How much bigger a rotten one is drawn with `left` seconds of fuse: 1 until SWELL_FROM, then
## slowly at first up to 1 + SWELL at the burst.
static func swell_at(left: float) -> float:
	return 1.0 + SWELL * pow(1.0 - clampf(left / SWELL_FROM, 0.0, 1.0), 2.0)


## How far (m) a rotten one shakes with `left` seconds of fuse: still until SWELL_FROM, then harder
## toward the burst, QUIVER in the last QUIVER_FROM seconds.
static func shake_at(left: float) -> float:
	if left > SWELL_FROM:
		return 0.0
	if left <= QUIVER_FROM:
		return QUIVER
	return lerpf(SHAKE.x, SHAKE.y, 1.0 - (left - QUIVER_FROM) / (SWELL_FROM - QUIVER_FROM))


## The fuse ran out on the desk: a grey-green puff where it lay, the fine as for a sale (the
## sales desk's notice says it burst), and it is gone. It pushes nothing on its way out.
func burst() -> void:
	sold = true
	collision_layer = 0
	collision_mask = 0
	var puff := ROT_PUFF.instantiate() as Node3D
	get_parent().add_child(puff)
	puff.global_position = global_position
	var window := get_tree().get_first_node_in_group(&"sale_window") as SaleWindow
	if window != null:
		window.fine(self, true)
	else:
		leave_stock(SaveManager.save)
	queue_free()


## Rotten and regular cabbages stop colliding: this one and every cabbage of the other kind out now
## (a cabbage coming later does the same in its _ready). A rotten one also passes through the coin
## robots' bodies (group VACUUM_GROUP; a robot bought later does the same, CoinVacuums._add_unit).
func quarantine() -> void:
	_quarantined = true
	for other: Cabbage in get_tree().get_nodes_in_group(&"cabbages"):
		if other != self and other.rotten != rotten:
			add_collision_exception_with(other)
			other.add_collision_exception_with(self)
	if rotten:
		for robot: PhysicsBody3D in get_tree().get_nodes_in_group(VACUUM_GROUP):
			add_collision_exception_with(robot)
			robot.add_collision_exception_with(self)


## Freed (sold, binned, burst): the bodies it passed through drop their exception to it, or Jolt keeps
## a dead entry that get_collision_exceptions() hands back as null (CoinVacuum._settle reads them).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _quarantined and is_inside_tree():
		# The groups, not get_collision_exceptions(): that one errors on a robot freed first.
		for other: PhysicsBody3D in get_tree().get_nodes_in_group(VACUUM_GROUP) + get_tree().get_nodes_in_group(&"cabbages"):
			if other != self:
				other.remove_collision_exception_with(self)


## How much narrower the grip squeezes it `time` seconds after the grab: eased in to GRIP by
## GRIP_IN, then back critically damped, never past round, exactly 0 from GRIP_TIME on.
static func grip_at(time: float) -> float:
	if time < 0.0 or time >= GRIP_TIME:
		return 0.0
	if time < GRIP_IN:
		return GRIP * (1.0 - pow(1.0 - time / GRIP_IN, 2.0))
	var tail := _damped(GRIP_TIME - GRIP_IN)
	return GRIP * (_damped(time - GRIP_IN) - tail) / (1.0 - tail)


## A critically damped return from 1 toward 0, `u` seconds in.
static func _damped(u: float) -> float:
	return (1.0 + 30.0 * u) * exp(-30.0 * u)


## How much longer the throw stretches it `time` seconds after letting go at full power: STRETCH,
## relaxing smoothly to 0 by STRETCH_TIME.
static func stretch_at(time: float) -> float:
	return STRETCH * pow(1.0 - time / STRETCH_TIME, 2.0) if time >= 0.0 and time < STRETCH_TIME else 0.0


## How hard a bump at `speed` (m/s) squashes it: nothing under BUMP_SPEED.x (the Bump sound is silent
## there too), BUMP_SQUASH.x to .y up to BUMP_SPEED.y.
static func bump_squash(speed: float) -> float:
	if speed < BUMP_SPEED.x:
		return 0.0
	return lerpf(BUMP_SQUASH.x, BUMP_SQUASH.y, clampf(inverse_lerp(BUMP_SPEED.x, BUMP_SPEED.y, speed), 0.0, 1.0))


## A bump's squash `time` seconds in: `amount` at the hit, easing off to 0 by BUMP_TIME, no rebound.
static func bump_at(time: float, amount: float) -> float:
	return amount * pow(1.0 - time / BUMP_TIME, 2.0) if time >= 0.0 and time < BUMP_TIME else 0.0


## Squeezed `amount` narrower along the unit `axis` (negative: stretched), evenly fatter across it
## so its volume stays the same.
static func squeeze(axis: Vector3, amount: float) -> Basis:
	var along := 1.0 - amount
	var across := 1.0 / sqrt(along)
	var bulge := axis * (along - across)
	return Basis(Vector3(across, 0, 0) + bulge * axis.x, Vector3(0, across, 0) + bulge * axis.y,
			Vector3(0, 0, across) + bulge * axis.z)


## The lean (axis * angle) of a held cabbage moving at `velocity`: its top toward where it goes
## across the desk, TILT at `top_speed` and over, upright when still.
static func tilt_toward(velocity: Vector3, top_speed: float) -> Vector3:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() < 0.05:
		return Vector3.ZERO
	return Vector3.UP.cross(flat.normalized()) * TILT * clampf(flat.length() / top_speed, 0.0, 1.0)


## Whether a hovered cabbage may rustle at `now` (msec) when one last rustled at `last`: once in RUSTLE_GAP.
static func may_rustle(now: int, last: int) -> bool:
	return now - last >= RUSTLE_GAP * 1000.0


static func carry_velocity(velocity: Vector3, to_target: Vector3, delta: float, pull: float,
		accel: float, top_speed: float) -> Vector3:
	return velocity.move_toward((to_target * pull).limit_length(top_speed), accel * delta)


## A held unit's velocity at carry weight `weight`: 1 the full lag (carry_velocity), 0 none
## (free_velocity), and in between a blend of the two (FRICTIONLESS HANDLING leaves 0.4).
static func held_velocity(weight: float, velocity: Vector3, to_target: Vector3, delta: float, pull: float,
		accel: float, top_speed: float) -> Vector3:
	if weight <= 0.0:
		return free_velocity(to_target, delta)
	var heavy := carry_velocity(velocity, to_target, delta, pull, accel, top_speed)
	return heavy if weight >= 1.0 else free_velocity(to_target, delta).lerp(heavy, weight)


## Weightless (no carry weight): the speed that closes `to_target` in one step, up to FREE_SPEED.
static func free_velocity(to_target: Vector3, delta: float) -> Vector3:
	return (to_target / maxf(delta, 0.001)).limit_length(FREE_SPEED)


## A golden unit was sold: its cold bell and coin pour plays from where it went out. The player is
## handed to the cabbage's parent first, since the cabbage is freed at the window mid-sound.
func ring_golden_sale() -> void:
	var ring: SoundCue = $GoldSale
	ring.reparent(get_parent())
	ring.finished.connect(ring.queue_free)
	ring.cue(global_position)
	if not ring.playing:  # Dropped by the game-wide cap.
		ring.queue_free()


## Sold: the hand lets go, nothing can grab it, and it is pulled out through the gap to `to`
## (out of sight in the street) instead of dropping onto the pavement.
func suck_out(to: Vector3, time: float) -> void:
	sold = true
	_pull_out(to, time).chain().tween_callback(queue_free)


## Refused: pulled out of the window like a sale, but kept (`away`) for throw_in to bring back.
func send_away(to: Vector3, time: float) -> void:
	away = true
	_pull_out(to, time, -INF, PULL_STRETCH_REFUSED)


## Thrown back in by the street from `from` at `velocity`. It passes through the window wall for
## `clear` seconds, can't be grabbed for a moment, and is the window's again after `landed` seconds.
func throw_in(from: Vector3, velocity: Vector3, clear: float, landed: float) -> void:
	global_position = from
	visible = true
	_pull_stretch = 0.0
	_pose()
	freeze = false
	gravity_scale = 1.0
	collision_layer = _layer
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	# One tween on the cabbage itself, so nothing fires after it is freed.
	var steps := create_tween().set_parallel()
	steps.tween_callback(func() -> void: collision_mask = _mask).set_delay(clear)
	steps.tween_callback(func() -> void: $Interactable.enabled = true).set_delay(0.3)
	steps.tween_callback(func() -> void: away = false).set_delay(landed)


## Binned: like suck_out, but hopped in from the top: lifted to `over_y` (over the rim), across,
## then dropped straight down to `to` (hop_at).
func drop_into(to: Vector3, over_y: float, time: float) -> void:
	sold = true
	_pull_out(to, time, over_y, 0.0).chain().tween_callback(queue_free)


## The hop from `from` over `over_y` down into `to`, `t` (0..1) of the way: it rises first and
## moves across while high, so the last part is a straight drop.
static func hop_at(from: Vector3, to: Vector3, over_y: float, t: float) -> Vector3:
	var flat := from.lerp(to, smoothstep(0.1, 0.7, t))
	var rise := 1.0 - pow(1.0 - minf(t / 0.45, 1.0), 2.0)
	var fall := pow(maxf(t - 0.45, 0.0) / 0.55, 2.0)
	flat.y = lerpf(lerpf(from.y, maxf(over_y, from.y), rise), to.y, fall)
	return flat


## Thrown back in by the street after a refusal: "returned goods" for a moment (returned_at), then
## its own look again (the overlay is only there meanwhile).
func mark_returned() -> void:
	$Mesh.material_overlay = RETURNED
	var mesh: GeometryInstance3D = $Mesh
	var fading := create_tween()
	fading.tween_method(func(t: float) -> void: mesh.set_instance_shader_parameter(&"returned", returned_at(t)),
			0.0, RETURNED_HOLD + RETURNED_FADE, RETURNED_HOLD + RETURNED_FADE)
	fading.tween_callback(func() -> void: mesh.material_overlay = null)


## How "returned" a thrown-back cabbage looks `t` s after it comes back: fully for RETURNED_HOLD,
## then easing back to its own look over RETURNED_FADE.
static func returned_at(t: float) -> float:
	return 1.0 - clampf((t - RETURNED_HOLD) / RETURNED_FADE, 0.0, 1.0)


## How much longer a unit pulled through the gap is drawn `t` (0..1) of the way out, at most `peak`:
## easing in with the pull's own QUAD-in.
static func pull_stretch_at(t: float, peak: float) -> float:
	return peak * clampf(t, 0.0, 1.0) * clampf(t, 0.0, 1.0)


## Torn from the hand, out of reach and out of the physics, pulled to `to` over `time` (hopped over
## `over_y` when given), stretching up to `stretch` along the pull.
func _pull_out(to: Vector3, time: float, over_y := -INF, stretch := PULL_STRETCH) -> Tween:
	_held = false
	$Interactable.enabled = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	var tween := create_tween().set_parallel()
	var from := global_position
	if over_y > -INF:
		tween.tween_method(func(t: float) -> void: global_position = hop_at(from, to, over_y, t), 0.0, 1.0, time)
	else:
		tween.tween_property(self, "global_position", to, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "rotation", rotation + Vector3(-TAU, randf_range(-1, 1), 0), time)
	if stretch > 0.0 and from.distance_to(to) > 0.001:
		_pull_dir = from.direction_to(to)
		tween.tween_method(func(t: float) -> void:
			_pull_stretch = pull_stretch_at(t, stretch)
			_pose(), 0.0, 1.0, time)
	return tween


## Shaped in the world's frame, however the body is turned: spun about the up (catch), swollen
## (rotten), squashed by a bump, stretched along the throw, squeezed by the grip across the screen,
## leaned while held, and lifted and shaken (hover, rotten).
func _pose() -> void:
	var turn := global_basis.orthonormalized()
	var lean := Basis() if _tilt.is_zero_approx() else Basis(_tilt.normalized(), _tilt.length())
	var shape := lean * squeeze(_pinch, grip_at(_grip_t)) * squeeze(_throw_dir, -stretch_at(_throw_t) * _throw_power) * squeeze(_pull_dir, -_pull_stretch) \
			* squeeze(Vector3.UP, bump_at(_bump_t, _bump)) * Basis(Vector3.UP, _spin) * Basis.from_scale(Vector3.ONE * _swell)
	$Mesh.basis = turn.inverse() * shape * turn * _look
	$Mesh.position = turn.inverse() * (_shake + Vector3.UP * _lift)


## Last thrown by the player: no hired hand lobbed it and the tube did not send it (managerial work,
## save.own_sale and own_lab).
func by_player() -> bool:
	return not lobbed and not tubed


## The catch spin's turn (rad) `t` (0..1) of the way through: CATCH_TURN, fast first, settling.
static func catch_spin_at(t: float) -> float:
	return CATCH_TURN * (1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0))


func _on_grabbed() -> void:
	var camera := get_viewport().get_camera_3d()
	_pinch = Vector3.RIGHT if camera == null else camera.global_basis.x.normalized()
	_grip_t = 0.0
	_wake()
	lobbed = false
	tubed = false
	SaveManager.save.hands_off = 0.0  # The player's hand touched a cabbage: the patience clock starts over.
	var puff := get_tree().get_first_node_in_group(&"grab_puff") as GrabPuff
	if puff != null:
		puff.fire(global_position, in_flight)
	if in_flight:
		in_flight = false
		SaveManager.save.catches += 1
		for combo: CatchCombo in get_tree().get_nodes_in_group(&"catch_combo"):
			combo.caught(global_position)
		if _spinning != null:
			_spinning.kill()
		_spinning = create_tween()
		# Turns on from where the last catch left it, so a second catch doesn't snap back first.
		var from := fposmod(_spin, TAU)
		_spinning.tween_method(func(t: float) -> void: _spin = from + catch_spin_at(t), 0.0, 1.0, CATCH_SPIN_TIME)
		_spinning.tween_callback(_keep_spin)
	_held = true
	gravity_scale = 0.0
	angular_velocity *= 0.3


## The finished catch turn becomes part of its look, in the body's frame, so the mesh rolls with the
## body again. Left as a turn about the world's up (_pose), it would stay applied in the world's frame
## after the body rolls on: the mesh then turns about the wrong axes, and stuck at a stale angle
## once _process stops.
func _keep_spin() -> void:
	var turn := global_basis.orthonormalized()
	_look = turn.inverse() * Basis(Vector3.UP, _spin) * turn * _look
	_spin = 0.0


func _on_released() -> void:
	_held = false
	gravity_scale = 1.0
	# A flick swishes, louder the faster it leaves the hand; a gentle let-go is silent (Throw's silent_strength).
	$Throw.cue(global_position, linear_velocity.length())
	if linear_velocity.length() > 0.1:
		_throw_dir = linear_velocity.normalized()
		_throw_power = clampf(linear_velocity.length() / STRETCH_FULL, 0.0, 1.0)
		_throw_t = 0.0
		_wake()
	# Only let go near the bin (or, rotten, flicked at it): one dropped elsewhere that later rolls in is popped back out.
	var bin := get_tree().get_first_node_in_group(&"rotten_bin") as RottenBin
	if bin != null and bin.visible:
		var grace := bin_grace(rotten, bin.global_position, global_position, linear_velocity, bin.mouth_reach())
		if grace > 0.0:
			aim_for_bin(grace)


## How long the bin standing at `bin` (mouth `reach` wide) may take a unit let go at `at` moving at
## `velocity`, or -1 if it was not aimed at it: BIN_GRACE when let go over the mouth; a `rotten` one
## may also be flicked at it from across the mat (RottenBin.flick_eta: its flight, then BIN_GRACE).
## Any other kind must be let go over the mouth, on purpose.
static func bin_grace(is_rotten: bool, bin: Vector3, at: Vector3, velocity: Vector3, reach: float) -> float:
	if RottenBin.let_go_over(bin, at, reach):
		return BIN_GRACE
	var eta := RottenBin.flick_eta(bin, at, velocity, reach) if is_rotten else -1.0
	return eta + BIN_GRACE if eta >= 0.0 else -1.0


## Let go by the player or thrown by a hired hand: the RottenBin takes it for `seconds` from now.
## A unit only rolled or bumped into the mouth is never binned (meant_for_bin is false).
func aim_for_bin(seconds: float) -> void:
	_bin_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func meant_for_bin() -> bool:
	return Time.get_ticks_msec() < _bin_until


func _on_bumped(speed: float) -> void:
	var amount := bump_squash(speed)
	if amount > 0.0:
		_bump = amount
		_bump_t = 0.0
		_wake()


func _on_hovered(on: bool) -> void:
	_hovered = on
	_wake()
	var now := Time.get_ticks_msec()
	if on and not _held and may_rustle(now, _rustled_at):
		_rustled_at = now
		$Rustle.cue(global_position)
