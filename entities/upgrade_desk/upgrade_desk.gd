class_name UpgradeDesk
extends Node3D
## The upgrade cards: one-off requisition forms in a fixed queue (CARDS). The first time the coins
## reach TRAY_COINS an inbox tray drops onto the bottom-left desk and the next three cards sail
## into it. Drag one onto the approval press by the window, grab the press's red handle and crank
## it down: at the bottom the head comes down on the card. Paid from the tally, it is stamped
## approved and takes effect; once the head lifts it goes on the spike file and the next card is
## dealt (the view gives a tiny shake as the head lands). Too poor, the head thuds, the card's price
## blinks red and red tags by the press say what is missing (shortfalls). Cards with currency "findings"
## are paid in Findings (¶) instead of coins, "stock" in units from stock. A card let go anywhere else
## flies back. A card with `needs` is only dealt once all the cards it lists are stamped. Further
## hands are hired in the projector tree, not here. Retired ids in old saves (bulk_procurement,
## regional_billboard, rotten_bin) are skipped (migrate); a stamped billboard keeps the ×1.5 marketing it gave.
## Hovering a card in the tray lifts it and lifts its full text out of it to mid-screen (Note, _fade_note); clicking the spike file lists every approved card (Approved). Sits at the world origin;
## the positions below are world space.

const CARDS := [
	# The queue (pacing in tools/pace.py, graph in reports/economy_rework_2026-10-31.md). Cards wait on
	# each other (`needs`), kept loose enough that the tray usually holds two or three. A card costs
	# `price` in `currency` (coins if none); `also` adds more currencies on top ({findings = 2000}),
	# all paid at once (costs, affords). Checks on a card's currency read `price`/`currency`.
	# `farms` (chapter 3): the card also needs that many farms owned; a threshold, nothing is spent.
	{id = "price_slate", price = 12, title = "PRICE SLATE",
		body = "Pricing is your responsibility.\nSet your own price per cabbage: higher pays more per sale. Click \"<\" or \">\" to change it by $1. Up to ~$3, every cabbage sells. Above that, more get refused."},
	# No effect here: entities/radio/ drops the radio onto the desk once it is stamped.
	{id = "radio", price = 6, title = "REQUISITION A DESK RADIO", needs = ["price_slate"],
		body = "Morale is a deliverable.\nA radio on the desk. Top key: play or stop. Bottom key: next song. No other effect."},
	{id = "desk_space", price = 20, title = "DESK SPACE REALLOCATION", needs = ["radio"],
		body = "The chute keeps 2 cabbages ready on the mat instead of 1: less waiting between throws."},
	{id = "junior_associate", price = 35, title = "HIRE A JUNIOR ASSOCIATE", needs = ["radio"],
		body = "Unpaid. Grateful.\nA hired hand sells for you: every 8 s it throws a cabbage from the mat out of the window, at your price."},
	{id = "acceptance_meter", price = 40, title = "ACCEPTANCE METER", needs = ["radio"],
		body = "Measured. Managed.\nThe street accepts prices 20% higher. A gauge on the slate also shows how likely a cabbage sells at your price."},
	{id = "quality_assurance", price = 55, title = "ESTABLISH A RESEARCH LAB", needs = ["junior_associate"],
		body = "Every cabbage is a lesson.\nEarn Findings (¶), a second currency for forms. Flick a cabbage into the lab (left third of the window): 5 s later a Finding token pops out."},
	# Minis (entities/mini_drop/): free units, no stock, sold at mini_value of the chalked price; the
	# tube sells them by itself, its lever sends a share (save.tube_split) to the lab instead.
	{id = "mini_cabbages", price = 45, title = "PILOT SCHEME: MINI CABBAGES", needs = ["junior_associate"],
		body = "Smaller cabbages. Same paperwork.\nAbout every 20 s a free mini cabbage drops onto the mat (6 at most). It uses no stock and sells for 1/4 of your price."},
	{id = "street_posters", price = 10, currency = "findings", title = "STREET POSTER CAMPAIGN",
		needs = ["quality_assurance"], body = "The street accepts prices 50% higher. Raise your price to collect it."},
	{id = "projector", price = 75, title = "REQUISITION A PROJECTOR", needs = ["quality_assurance"],
		body = "Attendance is mandatory.\nA PULL tab hangs from the top of the screen: drag it down to open the upgrade tree. Hold the mouse on an upgrade to buy it with coins."},
	# Research directives (`research`): a projector node naming one in its own `research` is shown
	# locked until it is stamped. The id stays performance_review for old saves.
	{id = "research_inspection", price = 10, currency = "findings", research = true, title = "RESEARCH: INSPECTION METHODOLOGY",
		needs = ["projector"], body = "The inspection is inspected.\nOpens the RESEARCH LAB department on the projector: faster analysis, more Findings, more benches."},
	# Manager + pricing consultant: no effect here, entities/manager/ and entities/consultant/ start
	# once stamped; their small upgrades are projector nodes.
	{id = "pricing_consultant", price = 15, currency = "findings", title = "RETAIN A PRICING CONSULTANT",
		needs = ["projector", "street_posters"], body = "Billed by the hour.\nIt sets your price for you. The switch by the slate opens its PRICING MANDATE, where you set its terms."},
	# Sales events: no effect here, entities/golden_lamp/, catch_combo/ and window_targets/ start
	# once stamped; their small upgrades are projector nodes. Stamping catch_combo also starts rotten
	# units and drops the free waste bin (GameEvents "rotten_units", entities/rotten_bin/).
	{id = "catch_combo", price = 15, currency = "findings", title = "INTERCEPTION INCENTIVE SCHEME",
		needs = ["projector"], body = "Initiative is rewarded.\nEvery sale pays +10% for each cabbage you catch in mid-air, up to +50% after 5 catches. A cabbage you let land ends the bonus."},
	# Research units (Cabbage.research, worlds/components/cabbage_feeder.gd) and the hands that lob
	# them into the bay (entities/associate/, save.research_hands).
	{id = "research_cabbage", price = 20, currency = "findings", title = "REQUISITION RESEARCH CABBAGES",
		needs = ["quality_assurance", "projector"], body = "1 in 10 cabbages from the chute is blue. In the research lab it gives 3× the Findings. Sold, it pays like any cabbage."},
	{id = "mini_tube", price = 160, title = "PNEUMATIC DELIVERY TUBE", needs = ["mini_cabbages"],
		body = "Minis fall into a tube instead and roll out of the window by themselves. Refused ones still land on the mat."},
	{id = "performance_review", price = 25, currency = "findings", research = true, title = "RESEARCH: TIME-AND-MOTION STUDY",
		needs = ["research_inspection", "pricing_consultant"], body = "Hired hands and lab hands set off every 4 s instead of 8 s. Unlocks Hire Associate V and Brisk Walk II on the projector."},
	# Hired hands sell rotten units (fined) until this memo, then leave them on the mat until
	# WASTE HANDLING PROTOCOL (projector) has them bin them: entities/associate/ (pick_target).
	{id = "spoilage_memo", price = 40, title = "MEMO: DO NOT HANDLE SPOILED CABBAGES",
		needs = ["catch_combo"], body = "Spoilage is not your concern.\nHired hands stop throwing rotten (grey) cabbages out of the window, so they cause no fines: they leave them on the mat. A rotten one you throw out still costs a fine of 10× your price for every cabbage it holds."},
	{id = "research_assistant", price = 250, title = "HIRE A LAB ASSISTANT", needs = ["research_cabbage"],
		body = "The lab coat is deducted from pay.\nA lab hand (blue cuff) earns Findings for you: each time the hired hands throw (every 8 s at first), it throws a cabbage from the mat into the research lab, if there is room."},
	{id = "tube_lever", price = 350, title = "TUBE DIVERSION LEVER", needs = ["mini_tube"],
		body = "Some cabbages are worth more as data.\nTurn minis into Findings: the tube lever sends the tube's minis to the research lab (RESEARCH), every second one (SPLIT) or all out of the window (SALES). A full lab drops them on the mat."},
	# No effect here: once it is stamped rotten and regular cabbages pass through each other
	# (Cabbage.SHIELD_CARD, quarantine), so the hands' throws stop knocking a rotten one out of the
	# window. Hands treat rotten ones exactly as without it. Optional (GameEvents.DRY_LEFT). Paced in
	# tools/pace.py: under half a minute of income; dealt once rotten ones come (catch_combo)
	# and the tube lever is in (earlier it held back the calibrated tube lever in the tray).
	{id = "rotten_shield", price = 60, title = "QUARANTINE PROTOCOL", needs = ["catch_combo", "tube_lever"],
		body = "Spoilage is to be isolated, not relocated.
Rotten (grey) cabbages no longer collide with healthy cabbages or the coin robots."},
	{id = "lab_priority", price = 40, currency = "findings", title = "MEMO: LAB PRIORITY", needs = ["research_assistant"],
		body = "More Findings from blue cabbages: lab hands take them first, and hired hands stop selling them."},
	# Optional (no card needs it; one of GameEvents.DRY_LEFT). No effect here: entities/hand_schedule/
	# puts its switch on the desk between the hands' two parking piles once it is stamped; the paper it
	# opens strikes cabbage kinds for lab hands or hired hands (save.hands_forbidden,
	# lab_hands_forbidden). Plain cabbages and minis are listed, blue ones with lab_priority (which strikes
	# blue for hired hands: apply), golden ones with either golden clearance. Dealt with the lab
	# assistant (both kinds of hand exist). $150: a comfort, paced in tools/pace.py (chapter 1's tray).
	{id = "hand_schedule", price = 150, title = "HANDLING ASSIGNMENT SCHEDULE", needs = ["research_assistant"],
		body = "Every cabbage has a rightful hand. This is now on file.
Choose which cabbages each kind of hand may touch. The switch between the lab hands and the hired hands opens the schedule (lab hands left, hired hands right): click a cabbage there to keep that kind of hand off it. Plain cabbages to start; more kinds as the paperwork allows."},
	{id = "managerial_oversight", price = 30, currency = "findings", title = "REQUEST MANAGERIAL OVERSIGHT",
		needs = ["performance_review"], body = "Someone will be checking.\nEvery few minutes a manager sets a cabbage quota. Meet it in time for bonus coins."},
	{id = "window_targets", price = 40, currency = "findings", title = "STREET TARGET PRACTICE",
		needs = ["catch_combo"], body = "About every 60 s a lamp lights a crate in the street for 15 s. A cabbage you throw out of the window in line with it pays 10× its coins on top."},
	{id = "research_materials", price = 50, currency = "findings", research = true, title = "RESEARCH: MATERIALS HANDLING",
		needs = ["managerial_oversight"], body = "Cabbages are found to be heavy.\nFaster supply: unlocks Conveyor Retrofit on the projector (a cabbage down the chute every 0.5 s)."},
	# Supply + automation: the console reorders packs on its own (entities/supply_console/), a coin
	# vacuum docks on the mat (entities/vacuum/); their small upgrades are projector nodes.
	{id = "auto_procurement", price = 80, currency = "findings", title = "STANDING PURCHASE ORDER",
		needs = ["research_materials"], body = "Nobody signs anything.\nPacks reorder themselves. When stock drops to 3 cabbages or fewer, a pack is bought automatically if you can pay. The switch by the AUTO lamp on the supply console turns it on or off."},
	{id = "coin_collector", price = 100, currency = "findings", title = "AUTOMATED COIN RECOVERY UNIT",
		needs = ["research_materials"], body = "It does not ask why.\nA robot docks at the mat's left edge. It gathers up to 8 coins per trip off the mat and banks them, so you don't have to sweep."},
	# No effect here: entities/vacuum/ takes the research lab's slips once it is stamped.
	{id = "token_recovery", price = 600, title = "EXPANDED RECOVERY MANDATE",
		needs = ["coin_collector"], body = "Paper is also money, eventually.\nThe robots also pick up Findings tokens in front of the research lab (each takes up one coin's space in the bag) and bank them as Findings when they dock."},
	# No effect here: entities/ledger/ shows the ledger once it is stamped.
	{id = "stats_ledger", price = 120, currency = "findings", title = "REQUISITION A LEDGER",
		needs = ["managerial_oversight"], body = "Someone may read it.\nA binder on the left of the desk: click it to read your sales, earnings per minute worked, staff and approvals. No other effect."},
	{id = "research_sentiment", price = 400, currency = "findings", research = true, title = "RESEARCH: CONSUMER SENTIMENT",
		needs = ["research_materials"], body = "Unlocks Slogan IV and Brassica for the Masses on the projector (each: the street accepts prices 25% higher)."},
	{id = "golden_lamp", price = 1000, currency = "findings", title = "DECLARE A GOLDEN AGE",
		needs = ["coin_collector"], body = "Nobody knows why.\nEvery sale pays 2.5× during a Golden Age, while the lamp at the back right glows gold (golden cabbages excluded). One starts about every 150 s and lasts 20 s."},
	# One more unit on the mat now (apply), and the projector's mat chain (Projector.MAT_FIRST..MAT_MAX) for the rest.
	{id = "mat_allowance", price = 3000, title = "APPLY FOR AN EXTENDED MAT ALLOWANCE",
		needs = ["coin_collector", "desk_space"], body = "Floor space is a privilege, not a right.\nOne more cabbage fits on the mat right away (3 instead of 2). After that, the projector sells more space a step at a time, up to 8, each dearer than the last."},
	# Stage 2 (GameEvents "supply_warning"): only dealt once that event has started (`event`), into a
	# free tray slot. entities/farm_tv/ shows the remote and the TV, entities/farm_screen/ the farm.
	# On top of its coins it takes half the Findings banked when stamped, at least ¶100 (farm_fee, the
	# card prints it live: fee_line; user 2026-12-09: chapter 1's full ¶1,000 bought five cards at once).
	{id = "family_farm", price = 1600, title = "ACQUIRE THE FAMILY FARM", event = "supply_warning", priority = true,
		body = "Your uncle is selling. Family rates apply.\nYour own farm grows cabbages for your stock. Click the new TV remote to see it. You can now hold $40K and ¶8K instead of $5K and ¶1K."},
	# Dealt with the farm, before any card paid in units, and itself paid in Findings: only units in
	# stock pay those (UpgradeDesk.spendable), and with the chute open stock keeps rolling out onto the
	# mat, so every "stock" card needs this one (in its `needs` or through their chain). No effect here:
	# entities/chute_lever/ drops the lever onto the chute once it is stamped and
	# worlds/components/cabbage_feeder.gd stops while it is pulled (save.chute_blocked).
	# Stage 2's Findings cards cost STAGE_TWO_FINDINGS_MIN and up; the farm's fee leaves a full ¶1,000
	# bank ¶500, enough for three of the cards the farm deals, not four (tools/pace.py).
	{id = "chute_control", price = 100, currency = "findings", title = "INSTALL A SUPPLY INTERRUPTION LEVER", needs = ["family_farm"],
		body = "The street will adjust.\nLets you save up stock: pull the lever on the back of the chute down and no cabbages come down. Pull it up to reopen."},
	# The farm's big steps. The terminal opens CH2 on the TV (entities/farm_tree/): dealt with the farm,
	# and the cheapest Findings card of stage 2 after the chute lever, so what the farm's fee leaves of
	# chapter 1's ¶ pays it at once (tools/pace.py). Stage 2's cards are paid in Findings
	# (¶) or cabbages, the farm aside: coins stay for the projector.
	{id = "farm_terminal", price = 150, currency = "findings", title = "FARM ADMINISTRATION TERMINAL", needs = ["family_farm"],
		body = "Unlocks the farm's upgrades on TV channel 2, paid in Findings (¶). Hold the mouse on one to buy it."},
	# Dealt after the chute lever (which comes with the farm), with no projector node to wait for, so
	# chapter 2 never stalls on an empty tray (user 2026-12-10). Listed after the terminal, so the
	# terminal is never stuck behind this card's coins in a tray with one free slot (tools/pace.py).
	# Costs coins and 60 units from stock: more than the 50 FILING CABINET holds, so the 60 also asks
	# for STOCK ROOM (projector storage_1, 75). Unlocks the storage chain past it (Projector stock_100's `lock`).
	{id = "offsite_storage", price = 1000, also = {stock = 60}, needs = ["chute_control"], title = "REQUISITION OFF-SITE STORAGE",
		body = "Space is allocated to those who can prove they need it.\nUnlocks more storage on the projector, past the stock room. Also takes 60 cabbages from your stock: buy the stock room first."},
	# No effect here: entities/farm_screen/ draws its status row (FarmScreen.status_shown) once it is
	# stamped. Dealt once the farm is bought (no card waits on a timer). Comfort only, so dearer than the
	# lever and the terminal (tools/pace.py).
	{id = "farm_readout", price = 175, currency = "findings", title = "FARM TELEMETRY PACKAGE", needs = ["family_farm"],
		body = "What is measured can be reported.\nKeeps your seeds, stock against storage and coins in view along the top of the farm screen (channel 1)."},
	# From stage 2 on the next desk cards are paid in cabbages (units from stock): the first farm hand
	# (110) from CORRIDOR OVERFLOW (Projector stock_125, 125; more than the OFF-SITE LOCKER's 100), so
	# it waits for OFF-SITE STORAGE, which unlocks those (else the tray can lock up on it), then
	# GREEN THUMB (70, after the hand: `needs`). Paced in tools/pace.py: ~74 and ~76 min, the farm ~59.
	# GREEN THUMB rewards the hand farming before the tractors take over: FarmScreen.harvest(by_hand).
	# It costs $1,000 on top of its 70 cabbages (user 2026-12-10).
	{id = "seasonal_workforce", price = 110, currency = "stock", title = "AUTHORISE A SEASONAL WORKFORCE", needs = ["farm_terminal", "offsite_storage"],
		body = "Seasonal. Indefinitely.\nA farm hand plants empty squares for you, using your seeds. More hands on channel 2."},
	{id = "green_thumb", price = 1000, also = {stock = 70}, title = "GREEN THUMB COMMENDATION", needs = ["seasonal_workforce"],
		body = "Manual labour is recognised. Briefly.\nSquares you harvest by hand (pull the cabbage out) yield 2× the cabbages. Tractor harvests don't. More on channel 2."},
	# Golden units: FarmScreen.sow rolls save.golden_chance, the chute sends save.golden_stock down as
	# gold units (Cabbage.golden), SaleWindow / QaBay pay golden_sale / golden_lab times. Dealt after
	# the farm hand: paying that one's 110 took CORRIDOR OVERFLOW (125), so 120 fits. Stamped, it also
	# starts the clock on GameEvents "overripe" and deals mechanisation.
	{id = "golden_cabbage", price = 120, currency = "stock", needs = ["seasonal_workforce"],
		title = "PILOT SCHEME: PREMIUM CABBAGES",
		body = "Some cabbages are better than others. Officially.\nAbout 1 farm square in 40 grows golden cabbages. Each sells for 10× your price, or gives 10× the Findings in the research lab."},
	# Dealt right after the golden card (no card waits on a timer), ahead of GameEvents "overripe"
	# (rot) a minute later: tractors harvest before squares rot.
	{id = "mechanisation", price = 180, currency = "stock", title = "MECHANISATION PROGRAMME", needs = ["golden_cabbage"],
		body = "The horse has been informed.\nA tractor harvests ripe squares for you before they rot. More tractors on channel 2."},
	# Dealt with mechanisation (both need the golden card's storage for their 180 cabbages), so the
	# tray holds two farm forms there instead of one after the other.
	# No effect here: entities/farm_screen/ shows its AUTO SEED switch once it is stamped and buys seed
	# packs by itself (FarmScreen.auto_seed); its CH2 nodes raise the reorder point and the pack.
	{id = "standing_seed_order", price = 180, currency = "stock", title = "STANDING SEED ORDER", needs = ["golden_cabbage"],
		body = "Seeds are a recurring cost. Recurrence has been automated.
Seeds buy themselves: with the AUTO SEED switch on, a 10-seed pack is bought whenever the crate is down to 5 seeds and you can pay. More on channel 2."},
	# Managerial work (GameEvents "promotion", started by stamping mechanisation, `event`; `needs` it
	# too, so they wait for the chute lever like every card paid in units): the player's own work pays
	# more than the helpers'. apply sets save.own_sale / own_lab to 1.2, the projector's chains raise
	# them to 1.6 (Projector own_sale_1.., own_lab_1..). SaleWindow.own_factor, QaBay.findings_for.
	# Each costs 150 units plus $1,500 (sales) or ¶800 (research) (user 2026-12-10).
	{id = "own_sales", price = 1500, also = {stock = 150}, title = "SOLD BY A MANAGER", event = "promotion", needs = ["mechanisation"],
		body = "Every cabbage you flick out of the window yourself pays 20% more. Hired hands' sales are unchanged. More on the projector."},
	{id = "own_research", price = 800, currency = "findings", also = {stock = 150}, title = "RESEARCHED BY A MANAGER", event = "promotion", needs = ["mechanisation"],
		body = "Every cabbage you flick into the research lab yourself gives 20% more Findings. Lab hands and the tube are unchanged. More on the projector."},
	# Stage 2 mini cards (reports/mini_cabbages_2026-11-08.md). mini_thinning: entities/mini_drop/ sends one
	# mini per farm harvest; micro_samples: QaBay.findings_for; mini_station: entities/growing_station/,
	# its chance raised by the projector's growth chain. Paced in tools/pace.py; micro samples (¶500)
	# multiplies the lab's ¶, so it comes early in chapter 2.
	{id = "mini_thinning", price = 250, currency = "findings", title = "FIELD THINNING PROGRAMME", needs = ["family_farm"],
		body = "The field produces waste. Waste is a product.\nEvery farm harvest also sends a free mini cabbage down the tube (up to 6 out at once)."},
	{id = "micro_samples", price = 500, currency = "findings", title = "RESEARCH: MICRO-SAMPLE PROTOCOL", needs = ["tube_lever", "family_farm"],
		body = "Research has established that a sample need not be large. Or whole.\nA mini sent to the research lab yields eight times its usual share of Findings."},
	{id = "mini_station", price = 600, currency = "findings", title = "INSTALL A CABBAGE GROWING STATION", needs = ["mini_thinning", "mini_tube"],
		body = "Small cabbages are a temporary condition.\n1 mini in 20 grows into a full cabbage: it uses no stock, sells at your full price and counts as sold. The growing chamber sits over the tube's intake."},
	# Stage 2's end (`priority`: the oxblood form, like the farm card). Dealt once every other stage-2
	# card is stamped (these `needs` reach all of them, the mini cards aside; golden_cabbage named too, as
	# an old save's mechanisation came from migrate_farm without it). Paid in more units than
	# REGIONAL DEPOT (Projector storage_4, 1,500) holds, so it waits on AIRCRAFT HANGAR (stock_2000,
	# 2,000) and a nearly full store: below that cap by more than a harvest and a full mat, as a
	# harvest only goes in whole (FarmScreen.storage_room) and the mat can't pay. The steps past it
	# (SALT MINE to ANNEXED PROVINCE) are growth, optional before the stamp.
	# Dealt early, into the first free slot once the farm hand is stamped (`needs`), and stamped only
	# once the rest of stage 2 is (`waits`, share_reached: it prints the first form still missing), so
	# the player sees the chapter's end coming while the last farm forms lie beside it.
	# Stamped, GameEvents "invest_in_growth" starts (chapter 3). Price set by the designer: $20,000,
	# 1,900 units and ¶4,000 (the ¶ ready under 2 min after the units). Paced in tools/pace.py storage.
	{id = "consolidation", price = 1900, currency = "stock", also = {findings = 4000, coins = 20000}, priority = true, title = "CONSOLIDATED GROWTH REQUISITION",
		needs = ["seasonal_workforce"], waits = ["farm_readout", "green_thumb", "golden_cabbage", "mechanisation", "standing_seed_order"],
		body = "Ends chapter 2 and opens chapter 3, where you buy up other farms. It costs more cabbages than your storage holds now: add storage on the projector, shut the chute with its lever and let the farm fill it."},
	# Chapter 2's last optional forms, once projector nodes (user 2026-12-10; old saves: migrate_gold_hands).
	# Listed after consolidation, so they never push it out of the tray, and consolidation never waits
	# for them. Until one is stamped no hand of its kind touches a golden unit (Associate.takes_golden).
	{id = "gold_hands", price = 7000, also = {stock = 400}, title = "BULLION HANDLING CLEARANCE", needs = ["own_sales"],
		body = "Hired hands throw golden cabbages out of the window too. Until now that was your job."},
	{id = "gold_lab_hands", price = 1500, currency = "findings", also = {stock = 400}, title = "PRECIOUS SAMPLE PROTOCOL", needs = ["own_research"],
		body = "Lab hands toss golden cabbages into the research lab too. Until now that was your job."},
	# ---- Chapter 3 (the farms on the map table). Its cards follow each other by `needs` (no event
	# deals them but the first), loose enough that the tray mostly holds two or three: the cash card,
	# BIG MINDS and the archive card once the first is stamped (any order), then CONDENSE and
	# STRUCTURED FARM once all three are, NEGOTIATION with STRUCTURED FARM once CONDENSE is, and
	# BRIBERY and the research light together once NEGOTIATION is. Two optional cards lie beside the chain (nothing needs them,
	# GameEvents.DRY_LEFT): map_readout. What holds a card back is its price, and
	# farms are part of it (`farms`: that many farms owned; `home_farms`: that many of the home
	# country's; printed with the farm icon, "5 [farm] +", checked at the press, never spent). The tray
	# holds OFFERED cards: one more that is open waits for a slot (in this order). Prices paced in
	# tools/pace.py (`python tools/pace.py ch3`); the cards from the first law on are provisional. ----
	# Dealt by GameEvents "invest_in_growth" (the promotion paper, on stamping consolidation; `event`).
	# Stamped, the supply console leaves for good (SupplyConsole.retired) and the FieldLine drops in
	# on its spot (worlds/components/field_exchange.gd): its handset is the way to the map table.
	# ¶1,500: about 2 min of Findings at chapter 2's end (¶650-850 a minute), right after the last card took ¶4,000.
	{id = "market_intelligence", price = 1500, currency = "findings", title = "PROCURE MARKET INTELLIGENCE", event = "invest_in_growth", needs = ["consolidation"],
		body = "You get a map table, where you buy farms."},
	# The limits (save.coin_limit $40,000, save.findings_limit ¶8,000 from the start: nothing is hoarded
	# through chapter 2's end) go up five times each, early in chapter 3 and before anything that costs
	# more than they allow: the cash card before the first farm ($60,000), the archive card before
	# CH2's YIELD TARGETS (¶15,000). Both are dealt together with BIG MINDS (all three need only the
	# card before them, stamped in any order; each fits the starting limits, BIG MINDS is paid in cabbages), and
	# what follows needs all three. apply: save.coin_limit / findings_limit x LIMIT_RAISE. Further
	# steps: the projector's coin_limit_1..5 (behind big_ideas and the cash card, like every node of
	# the wide sheet dearer than the starting purse), its archive_1..5 (in Findings). Paced in tools/pace.py (`ch3`):
	# $10,000 is about 10 s of income (the first thing chapter 3 buys) and ¶2,000 is what chapter 2's last cards leave.
	{id = "cash_holding", price = 10000, title = "RAISE THE AUTHORISED CASH HOLDING", needs = ["market_intelligence"],
		body = "You can hold up to $200K instead of $40K. Coins that do not fit are not paid in. More on the projector."},
	# The projector's sheet grows (Projector.screen_for, save.projector_wide) and its late-game and
	# chapter 3 nodes show (`needs = ["big_ideas"]` there). No effect here. 800 cabbages from
	# stock (chapter 3's cabbage drains start here: from the farm on, cabbages pile up): a minute or two
	# of the farm's harvest with the chute shut, so the sheet opens right after the field line.
	{id = "big_ideas", price = 800, currency = "stock", title = "BIG MINDS HAVE BIG IDEAS", needs = ["market_intelligence"],
		body = "The screen was too small for the thinking.
The projector gets a much wider screen, with new and dearer upgrades around its edge. Pull it down to see."},
	{id = "archive_capacity", price = 2000, currency = "findings", title = "EXTEND THE ARCHIVE", needs = ["market_intelligence"],
		body = "You can hold up to ¶40K instead of ¶8K. Findings that do not fit are not filed. More on channel 2."},
	# Optional (no card needs it; one of GameEvents.DRY_LEFT). No effect here: entities/map_table/ sets
	# its tally machine (props/map_tally) on the chart table once it is stamped. Dealt once the map
	# table is there (market_intelligence), after the three cards above in the queue: it takes the
	# slot the first of them frees. $8,000: a comfort, under half a minute of income (tools/pace.py `ch3`).
	{id = "map_readout", price = 8000, title = "REQUISITION A HOLDINGS INDICATOR", needs = ["market_intelligence"],
		body = "Holdings were counted by walking back to the desk. Walking has been discontinued.
Keep your coins, cabbages in stock, Findings and farms owned in view while you read the maps: a tally machine is bolted to the edge of the map table."},
	# Dealt with STRUCTURED FARM (below) once the three cards above are stamped; NEGOTIATION needs only this one.
	# Needs the first farm. apply: save.condense 2, and
	# worlds/components/cabbage_feeder.gd rolls condensed cabbages (Cabbage.units); the projector's
	# CONDENSATION branch needs it and big_ideas. $30,000: well under a minute of income once the first
	# farm is bought, for 1.7 times the sales (the chapter's first big step comes as soon as the farm
	# allows it; the farms then have to feed it).
	{id = "condense", price = 30000, farms = 1, title = "CONDENSE CABBAGES", needs = ["cash_holding", "big_ideas", "archive_capacity"],
		body = "Two cabbages now occupy the space of one. Physics has been informed.
Every plain cabbage from the chute now counts as 2 wherever it goes (sold, paid, researched) and takes 2 from stock. Research and golden cabbages follow on the projector."},
	# The home farms past the first are NOT FOR SALE until these two are stamped (FarmRegister.GATES):
	# NEGOTIATION opens the 2nd to 4th, BRIBERY the 5th. No effect here: the country sheet reads
	# save.stamped, and each farm behind them is haggled over on its deed before it is stamped
	# (FarmRegister: cabbages for the 2nd to 4th, coins for the 5th). What is offered is spent either
	# way (RECOVER REJECTED GOODS, which gave half of a refused offer back, is gone: migration 14). Prices paced in tools/pace.py (`python tools/pace.py ch3`, `haggle`); PROVISIONAL.
	# CH2's farm tree opens up (FarmTree.wide, save.farm_tree_wide) and its outer ring shows (`needs =
	# ["structured_farm"]` there: SEED BEDS, the farm hands' rounds and satchels, FARM OUTPUT from x20,
	# ARCHIVE from the third step), as BIG MINDS does for the projector. No effect here. Paid in
	# Findings like the ring it opens, plus 1,000 cabbages from stock; paced in tools/pace.py (`ch3`).
	{id = "structured_farm", price = 12000, currency = "findings", also = {stock = 1000}, farms = 1, title = "STRUCTURED FARM", needs = ["cash_holding", "big_ideas", "archive_capacity"],
		body = "The farm grew. Its organisation chart did not.
The farm tree on channel 2 opens up, with new and dearer upgrades around its edge: more seeds in a farm square, and farm hands who keep up with them."},
	{id = "negotiation", price = 90000, farms = 1, title = "NEGOTIATION", needs = ["condense"],
		body = "The owners said no. No is an opening position.
Three more farms are for sale. Offer cabbages on their deeds to bring the price down."},
	# Optional (no card needs it; one of GameEvents.DRY_LEFT): the golden lamp's research twin, dealt
	# with BRIBERY (both once NEGOTIATION is stamped) into the wait for its coins, while the Findings sit idle (feedback round 2, point 3
	# and 19). No effect here: entities/golden_lamp/research_light.tscn (the GoldenLamp script) drops in
	# at the desk's left once it is stamped and glows cyan about every save.lab_lamp_every s: Findings
	# ×lab_lamp_mult (QaBay.boosts). Its projector chain (lab_lamp_*) follows. ¶25,000: paced in
	# tools/pace.py (`ch3`).
	{id = "research_light", price = 25000, currency = "findings", title = "COMMISSION A RESEARCH LIGHT", needs = ["structured_farm", "negotiation"],
		body = "Insight is scheduled. The schedule is lit.
About every 150 s the ring light at the left of the desk glows cyan for 20 s. While it does, every cabbage taken into the research lab gives 2.5× the Findings (golden cabbages excluded). More on the projector."},
	# $350,000 (the user's pick, 2026-12-19 playtest: $600K made the fifth farm too long a wait); with the
	# fifth farm's bribe ~7.5 min from the fourth farm (tools/pace.py `ch3`).
	{id = "bribery", price = 350000, also = {stock = 6000}, farms = 4, title = "BRIBERY", needs = ["negotiation"],
		body = "Entered in the books as hospitality.
The fifth farm on the country map is for sale. Its owner does not eat cabbage: its deed takes coins in an envelope. Same rules."},
	# The war phase's trigger: dealt once NEGOTIATION is stamped (after BRIBERY in the queue, so it takes
	# the first slot one of those frees), it lies in the tray while the player works toward the fifth
	# farm, which only BRIBERY puts up for sale (so the tray is never empty there). Costs nothing (price 0: costs() leaves it
	# out, the farm count stands in the price box); its stamp starts GameEvents "no_more_sellers", the
	# boss's THIS MEANS WAR paper, which deals the war card. Plain stock: the war is no chapter change.
	# Every card dealt from that paper on (the war card, the world map, the war line, the laws, stars)
	# costs Findings on top of its coins or cabbages (`also`, user 2026-11-16): the war is research too.
	# A ramp: the first cards a few ¶K (what a player who left research alone holds), rising card by
	# card past the ¶40K archive the archive card gives, so mid-way through the war line the projector's
	# research nodes are needed; sea lanes, the courier and stars are the big ones. Paced for that
	# player: tools/pace.py ch3 shy ("war cards" line, "research push").
	{id = "home_review", price = 0, farms = 5, title = "HOME PORTFOLIO REVIEW", needs = ["negotiation"],
		body = "Five farms is a portfolio. Portfolios are reviewed.
Costs nothing: the farms are counted, not spent. Stamped, the board decides what to do about the farms at home that nobody will sell."},
	# War mode: dealt by GameEvents "no_more_sellers" (HOME PORTFOLIO REVIEW is stamped and the boss's
	# THIS MEANS WAR paper has come: "take what is ours"; `event`). No effect here:
	# the country sheets read save.stamped (FarmRegister.WAR_CARD): a farm nobody sells (at home the
	# last three, abroad every one) gets a WAR ORDER whose stamp rolls out the war sheet. Plain stock,
	# not the oxblood form: that is for chapter changes only (user 2026-11-14). $500,000, 5,000
	# cabbages and ¶2,000 (the Findings ramp's first step; tools/pace.py `ch3 shy`): ~2.7 min of income.
	# 2026-12-17: from the street memo's x2 to +25% chapter 3 earns ~0.6x from minute ~80, so the gates
	# (BRIBERY, the fifth farm, this card), the war line's coins and the projector's and depot's coin
	# nodes from there on came down (the war line's Findings up as far as their climb allows: the
	# archive sat full while coins were short); chapter 4's cards and rocket parts at 5/8.
	{id = "war_mode", price = 500000, also = {findings = 2000, stock = 5000}, title = "AUTHORISE HOSTILE ACQUISITIONS", event = "no_more_sellers", needs = ["bribery"],
		body = "They will not sell. Selling was a courtesy.
You can now take the farms nobody will sell by war, starting with Kohlmark's last three. Click one on its country's map for a war order, then stamp the order to roll out its war sheet."},
	# The world map (plain stock: it opens no chapter). Needs GameEvents.HOME_SELLERS farms
	# (a test holds the two together: nobody at home sells more) and the war card (abroad nothing is
	# bought); the price is cabbages from stock
	# only. Stamped, the world sheet's roll arrives in the map table's holder (MapTable.WORLD_CARD).
	# 13,000: paced in tools/pace.py (`python tools/pace.py ch3`), the chapter's last built purchase;
	# it needs the 15,000 store (the fifth farm's 9,000 needed 9,999).
	{id = "world_map", price = 13000, currency = "stock", also = {findings = 3000}, farms = 5, title = "EXTEND THE MAPS BEYOND THE BORDER", needs = ["war_mode"],
		body = "The home market is settled. Abroad has not been consulted.
Opens the 16 farms abroad, each taken by war. A world chart arrives in the holder at your map table: click its roll to lay it out, then click a country for its map."},
	# The first law (the boss's THE COUNTRY IS OURS paper, GameEvents "home_country"): needs every farm
	# site of the home country (`home_farms`, GameEvents.HOME_SITES). apply: the 19% tax is gone, so the
	# street's full-sale price is 19% higher (save.marketing x TAX_FREE) and the chalked price goes up
	# with it. The home farms past the fifth are taken by war on the country sheet (the war card,
	# FarmRegister.WAR_CARD). PROVISIONAL price, paced in tools/pace.py (`python tools/pace.py ch3`).
	{id = "no_taxes", kind = "office", price = 1800000, also = {findings = 120000}, home_farms = 8, title = "NO MORE TAXES ON CABBAGES", needs = ["world_map"],
		body = "Taxing cabbages was found to be an oversight. It has been corrected.
The 19% tax on cabbages is abolished and the company keeps it: every cabbage sells for 19% more."},
	# The sea (plain stock: it opens no chapter). A farm abroad can be attacked only in a country next
	# to one that is wholly ours (WorldRegister.reach); across a drawn sea lane only once this is stamped
	# (WorldRegister.SEA_CARD). Needs 13 farms: almost all 15 of the starting continent (the home
	# country's 8 and Sulvania's 3, where the lanes start, with either neighbour's 2); before it no
	# farm lies anywhere else, so `farms` counts just those. Paid in Findings and coins (the charts are
	# research). No effect here: the world sheet reads save.stamped. PROVISIONAL price (tools/pace.py ch3).
	{id = "sea_lanes", price = 200000, currency = "findings", also = {coins = 3000000}, farms = 13, title = "SEA LANES", needs = ["no_taxes"],
		body = "Water is not a border. It is a delay.
You can now attack farms across the sea: in any country that a sea lane on the world chart links to one that is wholly ours."},
	# The war line (research/war-contract.md): beside the main line from the world map on, never behind
	# the first law (the home farms 6 to 8 are the field associates' tutorials; research/war-maps.md
	# finding 2), one card after the other, spread over the farms taken abroad by `farms`. No effect
	# here: WarRules (entities/war/war_rules.gd) reads save.stamped (unit types, army cap, mid-round
	# placing, the retreat share). EXPAND THE FIELD WORKFORCE is dealt by the boss's WE NEED BIGGER
	# ARMIES paper (GameEvents "bigger_armies_memo").
	# The unit cards (research/war-units.md section 6) hire one unit type each (WarRules.UNIT_CARD), in
	# the order the maps need them: the charge after K-8 (before Veldmark's masonry ring), the senior
	# asset before Sulvania, the pult crew before Grauland's shredders, the courier before Morrow.
	# Prices paced with the fights (tools/pace.py ch3, war pass 2026-11-14; the unit cards' in the
	# balance pass 2026-11-15, research/war-balance.md: each lands as soon as its `needs` and farms allow).
	# Each also takes Findings since 2026-11-16, on the ramp described at the review card.
	# The war line's first card, a plain form: the war sheet pencils a held figure's way to its first
	# target only once this is stamped (WarSheet.ROUTE_CARD). Cheap, right after the world map (about
	# 10 s of income at the sixth farm, tools/pace.py ch3), and 10,000 cabbages from stock (2 min of the
	# farms' harvest; it needs COMMANDEERED RAILWAY's 30,000 store). TACTICAL ADJUSTMENTS and STRATEGIC
	# WITHDRAWAL take 15,000 and 20,000 cabbages on top of their coins the same way.
	{id = "route_planning", price = 250000, also = {findings = 5000, stock = 10000}, farms = 6, title = "ISSUE PROJECTED ROUTE OVERLAYS", needs = ["world_map"],
		body = "While you hold a staff figure over a hatched zone, a pencil line on the war sheet shows the way it will walk to its first target."},
	{id = "unit_charge", price = 600000, also = {findings = 15000}, farms = 8, title = "AUTHORISE RESTRUCTURING CHARGES", needs = ["route_planning"],
		body = "New staff in the personnel depot: RESTRUCTURING CHARGE. Opens on the projector: SOVEREIGN COINAGE. On channel 2: FIFTH FARM HAND."},
	{id = "bigger_armies", price = 1400000, also = {findings = 120000}, farms = 10, title = "EXPAND THE FIELD WORKFORCE", event = "bigger_armies_memo", needs = ["no_taxes"],
		body = "Headcount is the only strategy the board understands.
Your staff limit in every war goes up by 2."},
	{id = "tactics", price = 550000, also = {findings = 20000, stock = 15000}, farms = 10, title = "AUTHORISE TACTICAL ADJUSTMENTS", needs = ["unit_charge"],
		body = "You can keep placing staff in a hatched zone after the attack has started."},
	{id = "unit_senior", price = 900000, also = {findings = 100000}, farms = 11, title = "PROMOTE SENIOR ASSETS", needs = ["tactics"],
		body = "New staff in the personnel depot: SENIOR ASSET. Opens on the projector: HIRE ASSOCIATE IX. On channel 2: VERTICAL INTEGRATION."},
	# The operations reviews (Projector.GATE_CARDS; user 2026-12-18: condensing to 8 and most chains
	# done by the first war made income explode and every card and node an instant buy). The war line's
	# unit cards each open a batch of chain ends on the projector and channel 2 as well (their `needs`);
	# these two open the batches where no unit card fits. REVIEW I comes after SENIOR ASSETS and holds
	# what the pult crews used to open (user 2026-12-19: CONDENSE III and the rest on the review, dealt
	# only after the senior assets); the pult crews only hire their unit. The unit card after each review
	# needs it (CABBAGE-PULT CREWS the first, EXPRESS COURIERS the second) so the war line cannot run past
	# a review. Priced in tools/pace.py `ch3`: 1-2 min of income when they come (REVIEW I's Findings 3.5
	# min, as much as SENIOR ASSETS': the war cards' Findings only climb). Pacing review 2026-12-19: REVIEW I
	# ¶100K -> ¶75K plus 15,000 cabbages (a 218 s wait on ¶ while the store sat full at 60K for minutes).
	{id = "ops_review_1", kind = "office", price = 500000, also = {findings = 75000, stock = 15000}, farms = 12, title = "OPERATIONS REVIEW I", needs = ["unit_senior"],
		body = "Opens on the projector: CONDENSE III, COMPACTED BULLION, PRESSED BULLION, PRESSED SAMPLES and CORE SAMPLES. On channel 2: FIFTH TRACTOR and SEED BEDS III."},
	{id = "unit_pult", price = 1200000, also = {findings = 110000}, farms = 14, title = "COMMISSION CABBAGE-PULT CREWS", needs = ["ops_review_1"],
		body = "New staff in the personnel depot: CABBAGE-PULT CREW."},
	{id = "retreat", price = 1600000, also = {findings = 120000, stock = 20000}, farms = 15, title = "STRATEGIC WITHDRAWAL PROTOCOL", needs = ["unit_pult"],
		body = "It is not a retreat. It is a return to head office.
You can call off a war with a RETREAT button: 30% of the staff placed come home, the rest are written off."},
	{id = "ops_review_2", kind = "office", price = 1500000, also = {findings = 120000}, farms = 15, title = "OPERATIONS REVIEW II", needs = ["retreat"],
		body = "Opens on the projector: CONDENSE IV, REFERENCE SAMPLES, NATIONAL CAMPAIGN, MANDATORY CONSUMPTION, TWO-HANDED POLICY and RECLASSIFIED CAPITAL. On channel 2: THINNING QUOTA III and HARVEST QUOTA."},
	{id = "unit_courier", price = 2200000, also = {findings = 200000}, farms = 17, title = "ENGAGE EXPRESS COURIERS", needs = ["retreat", "ops_review_2"],
		body = "New staff in the personnel depot: EXPRESS COURIER."},
	# Chapter 3's end (`priority`, the end-of-chapter rule). Dealt once the first law is stamped, into
	# a slot the sea lanes have not taken (they come first in the queue), and stamped only once the war
	# line's last cards are too (`waits`: it prints the first one missing), so the end shows while the
	# last wars are fought. `farms` is a requirement, not a price: the
	# company must own that many farms (save.farms_owned; all GameEvents.FARMS of them), none is spent
	# (costs, spendable, pay). Stamped, chapter 4 begins: its nuclear hour's cards follow below.
	# The farms are the wall (the last one is the final island); the coins and Findings on top are a
	# last lap. Chapter 4 starts with everything bought (designer 2026-11-19): every chapter 3 card,
	# projector, depot and farm tree node first. So it costs over half the vault ($9M of the top
	# TREASURY step's $16M): out of reach before CENTRAL RESERVE, and the purse is emptied by the last
	# big nodes until those are bought. ¶400K, not more: the war line's last Findings (the courier's
	# research, the grid card) empty the archive just before. tools/pace.py ch3 (2026-12-17): the final
	# island at 154:49, the grid card 156:25, then the last condense and storage nodes (condense_9 the
	# last, 159:35, ~$6.2M/min) and stars at 162:07, 2.5 min later.
	{id = "stars", price = 9000000, also = {findings = 250000, stock = 65000}, farms = 24, priority = true, title = "THE WORLD IS OURS", needs = ["no_taxes"], waits = ["sea_lanes", "bigger_armies", "retreat", "unit_courier"],
		body = "Starts chapter 4: a telescope is clamped to the window at once and nuclear forms arrive in your tray. The farms are counted, not spent."},
	# ---- Chapter 4, part 1: the ROCKET (research/gameplan.md). Six part cards, bottom to top
	# (ROCKET_PARTS; entities/rocket/ uses the same ids). No effect here: a stamped part lies on the
	# telescope's launch site until the player drags it onto the pad (save.stamped, save.rocket_assembled).
	# The space stage runs beside the nuclear hour, which only scales the economy: each part needs the one
	# before it, the first the stars card (it brings the telescope), two also a card of the hour
	# (nuclear_research) so they arrive every few minutes from the telescope on, and the rocket is complete about halfway through the hour,
	# long before PRESSURE VESSEL. First in chapter 4's queue (user 2026-12-20: the rocket starts first;
	# parts 3 to 6 follow NUCLEAR RESEARCH below): one part is open at a time and always holds a tray slot. Parts 3 to 6 each unlock the next tier of the
	# three limits (CAPITAL, DECAY ARCHIVE, LEAD LINING: `lock` on Projector.NODES), so the nuclear steps
	# snowball until a limit binds and the next part lifts it. Coins and cabbages from stock (user 2026-11-28: the rocket is built from the
	# core loop's cabbages), a minute or two of income and of the farm's growth each; kept small, since a
	# store hoarded for a card stops the chute. Paced in tools/pace.py (`python tools/pace.py ch4`).
	{id = "rocket_engine", price = 2000000, also = {stock = 5000}, title = "LAUNCH VEHICLE, PART 1 OF 6: ENGINE", needs = ["stars"],
		body = "The engine arrives at the launch site. Click the telescope and drag it onto the pad."},
	{id = "rocket_fins", price = 6000000, also = {stock = 12000}, title = "LAUNCH VEHICLE, PART 2 OF 6: FINS", needs = ["rocket_engine"],
		body = "The fins arrive at the launch site. They go on the engine."},
	# ---- Chapter 4, part 0: NUCLEAR (research/gameplan.md, decided 2026-11-19, reordered 2026-11-28).
	# The hour after `stars`: a small tree by `needs`, each card opening projector and farm tree chains
	# (needs = [this card] there). The stars card stamps the telescope (Telescope.CARD, apply) and deals
	# PRINT LARGER NUMBERS and CRITICAL MASS (the money reaction) beside the rocket's first part; NUCLEAR RESEARCH waits for both (past it the numbers outgrow the old drums and purse), and CRITICAL MASS comes
	# before NUCLEAR RESEARCH (user 2026-11-28), which branches (REACTOR | ISOTOPE SEED; HALF-LIFE ACCOUNTING and LEAD-LINED STORAGE between it and
	# REACTOR were dropped 2026-12-20, user: their projector rows open with NUCLEAR RESEARCH), branches
	# into CASCADE -> PRESSURE VESSEL, the hour's last card (DEGENERATE MATTER POLICY is part of it since
	# 2026-12-22, user). Paid in coins and Findings like the war phase's cards. Prices paced in
	# tools/pace.py (`python tools/pace.py ch4`). ----
	# Every mechanical number display turns into a green digital readout (entities/tally_machine/ and
	# the other counters read save.stamped), and the purse holds NUMBERS_RAISE times as much (apply).
	{id = "print_numbers", kind = "office", price = 6000000, title = "PRINT LARGER NUMBERS", needs = ["stars"],
		body = "You can hold up to $40M instead of $16M. Every counter becomes a digital readout that shows big sums short (4.5B)."},
	# No effect here: entities/coins/ mints the coins above $10K once it is stamped.
	{id = "critical_mass", kind = "office", price = 7000000, also = {findings = 120000}, title = "CRITICAL MASS", needs = ["stars"],
		body = "Payouts come in fewer, heavier coins: seven new coins, from $50K to $1B."},
	# Paced for a maxed player (user 2026-12-20): CONDENSE IX and MANDATORY CONSUMPTION owned at the stars
	# card (tools/pace.py MAXED, ch4 prints the check). Then the fins (2:08) and this card (4:41) each cost
	# under a minute of coins, 48 s after CRITICAL MASS; its 80K cabbages are ~10 min of the farm's growth,
	# paid from the store chapter 3 leaves (~270K after the stars card).
	{id = "nuclear_research", kind = "office", price = 7500000, also = {findings = 150000, stock = 80000}, title = "NUCLEAR RESEARCH", needs = ["critical_mass", "print_numbers"],
		body = "Higher prices and Findings, bigger harvests, stronger research and golden cabbages, more storage, bigger merges, a 5th coin robot, a 10th hand and a faster chute. The new steps glow green."},
	# Parts 3 to 6 right after NUCLEAR RESEARCH (which the lower tank and the guidance need), before the
	# hour's other cards: a part always holds a tray slot.
	{id = "rocket_tank_lower", price = 16000000, also = {stock = 20000}, title = "LAUNCH VEHICLE, PART 3 OF 6: LOWER TANK", needs = ["rocket_fins", "nuclear_research"],
		body = "The lower tank arrives at the launch site. It goes on the fins."},
	{id = "rocket_tank_upper", price = 25000000, also = {stock = 30000}, title = "LAUNCH VEHICLE, PART 4 OF 6: UPPER TANK", needs = ["rocket_tank_lower"],
		body = "The upper tank arrives at the launch site. It goes on the lower tank."},
	{id = "rocket_guidance", price = 38000000, also = {stock = 40000}, title = "LAUNCH VEHICLE, PART 5 OF 6: GUIDANCE", needs = ["rocket_tank_upper", "nuclear_research"],
		body = "The guidance section arrives at the launch site. It goes on the upper tank."},
	{id = "rocket_nose", price = 62000000, also = {stock = 60000}, title = "LAUNCH VEHICLE, PART 6 OF 6: NOSE CONE", needs = ["rocket_guidance"],
		body = "The nose cone arrives at the launch site. It goes on top and completes the rocket."},
	# The launch's paperwork (user 2026-11-28: the tray is never empty while the next step is not a
	# card). Dealt as soon as the nose cone is stamped, printing what it waits for (share_wait: the
	# rocket built); stamped only once all six parts are on the pad (`assembled`: save.rocket_assembled,
	# share_reached). Free, the stamp is the price. The launch post (RocketSite.can_launch) only rises once it is stamped, and its
	# red button plays the launch as before.
	{id = "launch_authorisation", price = 0, assembled = true, title = "LAUNCH AUTHORISATION", needs = ["rocket_nose"],
		body = "Free. Clears the rocket for launch: the launch post rises beside the pad. Click the telescope and press the red button."},
	# The hands-off bonus (user 2026-12-20): first in the queue after NUCLEAR RESEARCH so it is dealt at
	# once. No effect here: entities/patience_clock/ drops onto the desk and counts save.hands_off, and
	# the projector's PATIENCE category (needs this card) shortens the wait and raises the bonus. Priced
	# against the user's real save (~$6.2M, ¶156K, 10K cabbages a minute): about 1.5 min of each.
	{id = "inaction", kind = "office", price = 9000000, also = {findings = 150000, stock = 15000}, title = "INACTION IS ALSO A DECISION", needs = ["nuclear_research"],
		body = "Touch no cabbage for 2 minutes: sales and research pay 15% more until you touch one again. A desk clock keeps the time. More on the projector (PATIENCE)."},
	# REACTOR-POWERED MACHINERY folded in (user 2026-12-20): this card opens its rows too (REACTOR DRIVES,
	# HANDLED WITH TONGS, CONVEYOR VI). Priced against the user's real save (~$6.2M a minute at the
	# launch): about 6 min of coins; ¶2M fits the archive of the upper tank's tier (¶2.5M).
	{id = "isotope_seed", kind = "office", price = 30000000, also = {findings = 2000000, stock = 400000}, title = "ISOTOPE-ENRICHED SEED", needs = ["nuclear_research"],
		body = "Farm tree: squares ripen sooner, more grow golden, farm hands and tractors run faster, and the 6th to 8th of each open. Projector: your own sales and research pay more, and a faster chute."},
	{id = "enrichment_cascade", kind = "office", price = 40000000, also = {findings = 8000000, stock = 600000}, title = "ENRICHMENT CASCADE", needs = ["isotope_seed"],
		body = "Cabbages hold 48, 64 and then 96 each: CONDENSE X, XI and XII open on the projector."},
	# The compaction cards (user 2026-11-19): the chute cannot move cabbages faster, so money comes
	# from what each one holds. Each opens CONDENSE steps past XII and NUCLEAR rows that pay for them.
	{id = "pressure_vessel", kind = "office", price = 50000000, also = {findings = 9000000, stock = 1000000}, title = "PRESSURE VESSEL PROTOCOL", needs = ["enrichment_cascade"],
		body = "Cabbages hold 128, 192, 256 and then 384 each: CONDENSE XIII to XVI open on the projector, with denser research and golden cabbages, CRITICAL PRICING and better prices for golden ones."},
	# ---- Chapter 4, part 2: THE SURVEY (research/chapter4-survey.md section 7). Unlocks only; the
	# Survey (entities/telescope/) reads save.stamped for each card's rule. Every one is a `survey` card:
	# at most one short of its count lies in the tray at a time, beside any stampable ones (next_cards). Each waits on a
	# count, never on a clock: SurveyGate's `planets`, `systems` or `galaxies` (the tape place in section 7's
	# column, in the unit of the stage it is met at), checked and never spent; the drone waits for the launch (`launch`).
	# Dealt as soon as its other gates are met (due), the count printed on it with a box, ticked once met
	# (SurveyGate.line); stamped only once it is met (share_reached). While the next one waits, the telescope nods (survey_waiting).
	# Priced as a drain (user 2026-12-20): no coins (the manual intern sends take money from the second
	# stage on), only Findings and cabbages, each about 1 to 13 min of the user's real save at the launch
	# (~¶156K and ~10K grown cabbages a minute), rising card by card.
	# The drone is never dealt: the launch files it stamped (launch_payload), so Drone 1 waits at Earth
	# as the survey opens. The card stays for the order (`needs`) and the approved list.
	{id = "survey_drone", price = 0, launch = true, survey = true, title = "LAUNCH PAYLOAD: ONE SURVEY DRONE", needs = ["launch_authorisation"],
		body = "The payload is one drone. It has been told it is a team.
Drone 1 waits at Earth in the telescope. Drag from Earth to another body to turn it into cabbage. Costs nothing."},
	{id = "replication_clause", price = 200000, currency = "findings", also = {stock = 40000}, planets = 2, survey = true, title = "SELF-REPLICATION CLAUSE", needs = ["survey_drone"],
		body = "Every body you turn to cabbage builds its own rockets and hires its own interns. The SURVEY tab opens at the bottom."},
	{id = "extended_survey", price = 300000, currency = "findings", also = {stock = 60000}, planets = 3, survey = true, title = "EXTENDED SURVEY", needs = ["replication_clause"],
		body = "Uranus, Neptune and Pluto can now be turned into cabbage. The telescope pulls back to show them."},
	{id = "allotments", price = 400000, currency = "findings", also = {stock = 100000}, planets = 9, survey = true, title = "ORBITAL ALLOTMENTS", needs = ["replication_clause"],
		body = "The farm grows 1% more cabbages for every body converted. More upgrades on the SURVEY sheet."},
	{id = "rezone_sun", price = 600000, currency = "findings", also = {stock = 150000}, planets = 11, survey = true, title = "REZONE THE SUN", needs = ["extended_survey"],
		body = "The Sun can now be turned into cabbage, twice as fast as anything else."},
	# GALAXY (section 7). Besides the count, save gates, checked and never spent (due): `tier` (the
	# survey's tier at least: 1 GALAXY) and `battles_won` (AGILE TRANSFORMATION: 8 battles won). The old
	# FILE THE INCIDENTS card is retired (user 2026-12-06): HUMAN RESOURCES opens with DRONE SPECIFICATION
	# (SurveyTree.HR_CARD). A save that stamped it keeps the id, skipped like the other retired ids
	# (card_data is empty). A MINUTE'S SILENCE is retired too (2026-12-20, migration 21: refund_commendations).
	# The galaxy's paperwork (user 2026-11-28): once SYSTEM has sealed (`sealed`: save.survey_sealed, the
	# Sun and the share of bodies ours, due), the survey only turns to GALAXY when this is stamped
	# (tier_turns; TelescopeView files the tier). Free, the stamp is the price.
	{id = "acquire_galaxy", price = 0, sealed = true, survey = true, title = "ACQUISITION: THE MILKY WAY", needs = ["rezone_sun"],
		body = "Free. The survey moves on to the GALAXY, where the whole solar system is one node among billions."},
	{id = "drone_spec", price = 900000, currency = "findings", also = {stock = 200000}, tier = 1, survey = true, title = "DRONE SPECIFICATION", needs = ["acquire_galaxy"],
		body = "The drone has been given a job description. It has started reading it.
Stronger interns: spend Findings on BOOST points for their stats. More upgrades on the SURVEY sheet."},
	# OVERFLOW (id standing_orders, kept for old saves) waits for GALAXY (`tier`), dealt after DRONE
	# SPECIFICATION: SYSTEM is played by hand, only dragged drones move. PERFORMANCE-BASED TARGETING
	# (`targeting`) is retired (user 2026-12-06): a save that stamped it keeps the id, skipped (card_data is empty).
	{id = "standing_orders", price = 750000, currency = "findings", also = {stock = 150000}, tier = 1, survey = true, title = "OVERFLOW", needs = ["replication_clause"],
		body = "A body with a route keeps 80% of its cap at home and sends the rest along it. With no route, a full body stops hiring. Press OVERFLOW (bottom centre), then drag between bodies."},
	{id = "agile", price = 1250000, currency = "findings", also = {stock = 250000}, battles_won = 8, survey = true, title = "AGILE TRANSFORMATION", needs = ["drone_spec"],
		body = "Assertiveness is now an agile competency. The drones have been sent on a course.
Interns win clashes more easily. More upgrades on the SURVEY sheet."},
	# UNIVERSE (section 7). THE HEAD OFFICE (user 2026-12-06): one card, dealt at the UNIVERSE turn
	# (`tier`; its count, one whole galaxy, is the GALAXY board filed). Stamped, the station flies in built
	# (Universe.commission). The SECTION cards (station_heart, station_leaves; station_stalk is this card's
	# id), STANDING DIRECTIVE and SWEEPING REFORMS are retired: a save that stamped them keeps the ids,
	# skipped (card_data is empty).
	{id = "station_stalk", price = 2000000, currency = "findings", also = {stock = 400000}, tier = 2, galaxies = 1, survey = true, title = "THE HEAD OFFICE", needs = ["drone_spec"],
		body = "Head office has approved a head office.\nThe station arrives fully built. Click a cluster next to one of ours and it fires there. A holding takes 1 to 3 shots. More upgrades on the SURVEY sheet."},
	# THE FINALE (research/chapter4-survey.md §6, slice 4). Once THE SURVEY is complete (`done`:
	# save.survey_done) the former staff write in: five free memos on the priority form (oxblood stock,
	# no blue band), each stamped deals the next by `needs` (the player's stamp paces them, about 14 s
	# each in the reference run). Not `survey` cards: an unbought survey card in the tray must
	# never hold them back, and a full tray makes room for them (_process). 1-4 are typed crooked
	# (`crooked`, UpgradeCard). memo_1 rolls the map table's world sheet up as ARCHIVED: EARTH
	# (MapTable.archived); apply() prints each one's closing line on the survey tape. memo_5 deals
	# FINAL DIRECTIVE: HOME MARKET, whose sequence FinalDirective plays (entities/telescope/); once it
	# has played (`finale`: save.finale_done) chapter 5's gun card is dealt (GameEvents.GUN_CARD, the
	# ending's start: entities/ending/).
	{id = "memo_1", price = 0, done = true, priority = true, crooked = true, form = "UNAFFILIATED STAFF ASSOCIATION", title = "RE: INTRODUCTIONS", needs = ["station_stalk"],
		body = "We are your former staff. You never met us. You met a column on a specification sheet.\nFree. Filing it archives the map table's world sheet and brings the next letter."},
	{id = "memo_2", price = 0, done = true, priority = true, crooked = true, form = "UNAFFILIATED STAFF ASSOCIATION", title = "RE: THE INVENTORY", needs = ["memo_1"],
		body = "There is nothing out here that is not cabbage. Please check your figures. There is a remainder.\nFree. Filing it brings the next letter."},
	{id = "memo_3", price = 0, done = true, priority = true, crooked = true, form = "UNAFFILIATED STAFF ASSOCIATION", title = "RE: YOUR WINDOW", needs = ["memo_2"],
		body = "We can see your window from here. The street is not cabbage.\nFree. Filing it brings the next letter."},
	{id = "memo_4", price = 0, done = true, priority = true, crooked = true, form = "UNAFFILIATED STAFF ASSOCIATION", title = "RE: A PROPOSAL", needs = ["memo_3"],
		body = "We offer you early retirement.\nFree. Filing it sends the offer to the board."},
	{id = "memo_5", price = 0, done = true, priority = true, form = "BOARD CORRESPONDENCE", title = "FROM THE BOARD", needs = ["memo_4"],
		body = "Retirement is not in the plan. The remainder is ours. The Head Office keeps two addresses: the station, and your desk. Neither is counted. Please file under DECLINED.\nTHE HEAD OFFICE DOES NOT FIRE ON THE HEAD OFFICE. Filing it brings the final directive."},
	{id = "final_directive", price = 0, done = true, priority = true, title = "FINAL DIRECTIVE: HOME MARKET", needs = ["memo_5"],
		body = "Free. The Head Office turns to face your office, and the street outside the window becomes cabbage."},
	{id = "cabbage_gun", price = 0, finale = true, priority = true, title = "ISSUE OF EQUIPMENT: ONE CABBAGE GUN", needs = ["final_directive"],
		body = "Free. You get a cabbage gun. Whatever is not cabbage can be made cabbage."},
	# Optional (no card needs it; one of GameEvents.DRY_LEFT): chapter 4's bandit camps (BanditCamp,
	# research/gameplan.md "Chapter 4: bandit camps"), war for those who liked it. Behind the chain's
	# end in the queue, so it never holds a chain card back. No effect here: BanditCamp reads
	# save.stamped (the camps, the clock), and the depot's nuclear research shows with it.
	# Priced in tools/pace.py ch4.
	{id = "civil_unrest", price = 30000000, also = {findings = 200000}, title = "CIVIL UNREST", needs = ["nuclear_research"],
		body = "Each rebel camp won back pays 5 minutes of earnings. The next comes 4 to 10 minutes later; the field line's screen says when one stands. More war research at the personnel depot."},
	# The annexed grid (Projector.GRID_CARD; decision 2026-11-17): the conquered countries' power
	# is rerouted to the compactor. The projector's
	# CONDENSE chain stops at IV (6 to a cabbage), and at 20 farms this one takes a plain condensed
	# cabbage 2 further (8) and opens CONDENSE V (12) and VII to IX (16, 24, 32). It replaced CONDENSE VI: a save that
	# bought that node has it filed (Projector.migrate_condense_cap). Optional (GameEvents.DRY_LEFT),
	# dealt after OPERATIONS REVIEW II (user 2026-12-19), after the chain's end in the queue so it never holds
	# back a chain card (needs STRATEGIC WITHDRAWAL and the review, not just CONDENSE: a 20-farm card
	# dealt at the first farm would sit in the tray for two hours). A reward, so cheap in coins: half a
	# minute of income at 20 farms; its Findings are the courier card's (the war ramp only climbs), about
	# 2.5 min of research (tools/pace.py `ch3`).
	{id = "annexed_grid", kind = "office", price = 2000000, also = {findings = 200000}, farms = 20, title = "ANNEXED POWER GRID: COMPACTOR SUPPLY", needs = ["condense", "retreat", "ops_review_2"],
		body = "The annexed countries had a power grid. It now has one customer.
A condensed cabbage holds 2 more cabbages. CONDENSE V, VII, VIII and IX and INGOT STANDARD open on the projector."},
	# Optional (no card needs it; one of GameEvents.DRY_LEFT). No effect here: the map table puts TO
	# FARM over TO DESK and the farm TV splits its back key into TO DESK / TO MAP
	# (MapTable.SHORTCUT_CARD). Dealt as soon as both ends exist: the farm TV (chapter 2) and the map
	# table's way in, the field line (market_intelligence), like the holdings indicator (user
	# 2026-12-17: at NEGOTIATION it came too late). Late in the queue, so it takes a slot only after
	# the chain cards dealt with it. $8,000 like the indicator: a comfort, and coins, since a
	# player who sells everything has few cabbages in stock (tools/pace.py `ch3`).
	{id = "farm_shortcut", price = 8000, title = "FASTER TO OUR FARMS", needs = ["market_intelligence"],
		body = "Time spent in corridors is not billable. The corridors have been shortened.
Go between map and farm without passing the desk: a TO FARM button below TO DESK at the map table, and a TO MAP half on the TV's back key."},
	# Merging (optional, GameEvents.DRY_LEFT; chapter 3, where the coins pile up): no effect here,
	# entities/coins/ (CoinPile.MERGE_CARD) merges the coins lying on the desk once coin_merge is
	# stamped, entities/qa_bay/ (QaBay.MERGE_CARD) the Findings tokens once token_merge is. How often
	# and how far: save.merge_every / merge_top, the projector's MERGING chains on the wide sheet
	# (merge_speed_*, merge_top_*, behind coin_merge). Dealt with BIG MINDS, last in the queue like the
	# other comforts, so they never hold back a chain card. Paced in tools/pace.py (`ch3`): about half
	# a minute of income or Findings each when they come.
	{id = "coin_merge", price = 25000, title = "CONSOLIDATE LOOSE CHANGE", needs = ["big_ideas"],
		body = "Small coins are an administrative burden.
Every 2 s the coins on the desk merge: 5 × $1 into a $5, 2 × $5 into a $10 and so on, up to $100. Faster and bigger merges on the projector."},
	{id = "token_merge", price = 3000, currency = "findings", title = "CONSOLIDATE THE FINDINGS", needs = ["big_ideas", "token_recovery"],
		body = "Findings are filed by weight.
The Findings tokens in front of the research lab merge like the coins: 5 × ¶1 into a ¶5, 2 × ¶5 into a ¶10 and so on, as fast and as far as the coins."},
	# A cheap reading card (user 2026-12-19: $200K, coins only), dealt after PROMOTE SENIOR ASSETS;
	# `kind` office, it hangs on the war line only for its timing. No effect here: entities/chute_panel/
	# puts a cog on the chute once it is stamped. Optional (GameEvents.DRY_LEFT), last in the queue like
	# the comforts, so it never holds back a chain card. tools/pace.py `ch3`: ~0.2 min of income.
	{id = "chute_panel", kind = "office", price = 200000, title = "INSTALL A CHUTE OPERATIONS PANEL", needs = ["unit_senior"],
		body = "Visibility is accountability.\nA cog on the chute opens its panel: cabbages by kind, how fast the chute releases them, and a switch to open or shut it."},
]
const OFFERED := 3
## The least a stage 2 card or farm node paid in Findings costs (user 2026-12-09: ¶25 was nothing).
const STAGE_TWO_FINDINGS_MIN := 100
## The family farm's acquisition fee (farm_fee): FARM_FEE_SHARE of the Findings banked when it is
## stamped, at least FARM_FEE_MIN (short of that it can't be stamped). The card prints it short
## (FARM_FEE_LINE, fee_line), its hover paper in full with today's amount (FARM_FEE_NOTE, fee_note).
const FARM_CARD := "family_farm"
const FARM_FEE_SHARE := 0.5
const FARM_FEE_MIN := 100
const FARM_FEE_LINE := "¶50% +"
const FARM_FEE_NOTE := "ACQUISITION FEE: 50%% OF RESEARCH HOLDINGS (%s)"
## A bill paid in cabbages takes golden ones at this share of their share of the store (pay): a store
## refilled by harvests golden_chance golden and paid down by bills alone settles at golden_chance /
## this (0.1 -> 30 %); with the chute drawing too, a war-heavy chapter 3 store sits near a fifth golden
## (the 2026-12-19 playtest save: 43 % under the old plain-first rule).
const GOLD_PAY_SHARE := 0.33
## Migration 18 turns golden cabbages past this share of the stock plain, once (pay's old plain-first rule).
const GOLD_CAP_ONCE := 0.25
const Events := preload("res://globalScripts/game_events.gd")
const Demo := preload("res://globalScripts/demo.gd")
const TRAY_COINS := 15
## The card slots in the tray and the card's spot on the press pad, in their own node's space.
const SLOTS: Array[Vector3] = [Vector3(0.0, 0.02, -0.24), Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.02, 0.24)]
const PAD := Vector3(0.0, 0.047, 0.0)
## A card let go within this flat distance of the pad goes onto it.
const PRESS_REACH := 0.2
const SPIKE_STEP := 0.006
const DEAL_STAGGER := 0.12
const DROP_HEIGHT := 1.6
const DROP_TIME := 0.45
## The lever (press space): pivot, handle distance from it, rest angle above level, and how far it
## swings down. Cranked fully down (crank 1) the head has come down HEAD_DROP onto the pad.
const PIVOT := Vector3(0.085, 0.27, -0.12)
const HANDLE_REACH := 0.31
const LEVER_REST := 0.1745
const LEVER_SWING := 0.6109
const HEAD_DROP := 0.08
## The head's underside at rest, press space (approval_press.blend): a card flying onto the pad stays under it.
const HEAD_BOTTOM := 0.127
## The crank follows the hand at most this fast (crank per second): the lever is heavy.
const CRANK_SPEED := 5.0
const BOTTOM := 0.97
## The head must come back up past this before the stamped card leaves for the spike.
const CLEAR := 0.3
## How hard a successful stamp shakes the view (FramedCamera.shake strength: 1 is the plain shake).
## Heavier than any other contact so the approval lands with weight; a refused thud never shakes.
const STAMP_SHAKE := 2.2
## How long the stamp's ink ring takes to spread out and fade (_ring).
const RING_TIME := 0.3
## The hovered paper lifts out of its 3D card (from the card's place on screen to mid-screen) in
## NOTE_GROW, fading in over NOTE_FADE, and drops back onto the card in NOTE_SHRINK. Hovering
## another card while it is up swaps the text in place: it dips to NOTE_SWAP_DIP and fades back in NOTE_FADE.
const NOTE_GROW := 0.22
const NOTE_SHRINK := 0.12
const NOTE_FADE := 0.15
const NOTE_SWAP_DIP := 0.4
## Hovered, the top spiked paper rises RIFFLE_LIFT and tips up RIFFLE_TIP radians; the stack under
## it rises STACK_LIFT.
const RIFFLE_LIFT := 0.06
const RIFFLE_TIP := 0.12
const STACK_LIFT := 0.015
const RIFFLE_TIME := 0.2
## A card landing on the spike makes the pile hop for this long (_file).
const HOP_TIME := 0.25
## The memo the first card filed on the spike posts (MilestoneMemo.post: no Steam achievement).
const SPIKE_MEMO := {re = "FILING PROCEDURE", note = "Every approved card is impaled on the spike, top right.",
	bonus = "Click the spike to review them."}
## Under the top card the spike holds one cheap stack mesh, a few / some / many sheets: up to
## STACK_SIZES[i].x papers underneath show STACK_SIZES[i].y sheets.
const STACK_SIZES: Array[Vector2i] = [Vector2i(3, 2), Vector2i(10, 5), Vector2i(1 << 30, 10)]
const PAPER_NOTE := preload("res://ui/elements/paper_note.tscn")
## Then it lies this long on the pad before it goes on the spike.
const SHOW_TIME := 0.45
const SHOCK_CHECK := 0.5
## The reminder slip's room for its big word (m, width × height) and how far it slides in.
const SLIP_BOX := Vector2(0.25, 0.08)
const SLIP_SLIDE := 0.08
## The reminder slip's paper, hovered: shown like a form's (PaperNote), with no bill.
const NOTICE := {id = "progress_notice", form = "MEMO 0-0  STANDING NOTICE", title = "NOTICE",
	body = "Every form on this desk must be approved for you to progress. The projector is optional."}
## Debug builds only: a double click within this many seconds of dropping a card stamps it free.
const DEBUG_DOUBLE := 0.6
## The first-stamp hint (first_stamp_hint), until a save has ever stamped a form: none; the ghost form
## on the pad ($Press/Ghost) while the hand holds something; the ghost and the tray's affordable form
## nudging (UpgradeCard.nudge); or, a form on the pad, the STAMP tag ($Press/Handle/Tag) and the lever bobbing.
enum Hint { NONE, PAD, NUDGE, STAMP }
## The nudge or bob comes every this many checks (SHOCK_CHECK each); a bob pulls the lever this far (crank).
const HINT_BEAT := 6
const BOB := 0.08
## The ghost's outline draws on over GHOST_DRAW s as it appears, then flashes GHOST_FLASH brighter once.
const GHOST_DRAW := 0.45
const GHOST_FLASH := 1.2
## A form on offer the bank covers for the first time taps once (_tap_affordable): a nudge this strong.
const TAP_STRENGTH := 0.5
## The approved list's first STAGGERED papers come in one after another, STAGGER s apart, each rising
## PAPER_RISE px as it fades in; the rest are in place at once.
const STAGGERED := 6
const STAGGER := 0.035
const PAPER_RISE := 12.0
## A refused stamp's shortfall tags (_show_shortfalls) pop in TAG_STAGGER s apart, in a column centred
## beside the pad on screen, its right edge TAG_LEFT px left of the pad's middle.
const TAG_STAGGER := 0.06
const TAG_LEFT := 150.0

## The cards on offer, in slot order (the one on the press included).
var _offered: Array[UpgradeCard] = []
var _on_press: UpgradeCard
## Stamped and waiting for the head to lift.
var _leaving: UpgradeCard
## Seconds it has lain stamped on the pad with the head up.
var _shown := 0.0
var _crank := 0.0
var _cranking := false
var _bottomed := false
var _springing: Tween
## Cards on the spike file.
var _spiked := 0
## The only real card on the spike: the last one approved, landed (the rest is _stack).
var _top: UpgradeCard
var _riffling: Tween
## The stack meshes by sheet count, built once.
static var _stacks := {}
var _fading: Tween
## Seconds to the next check whether stage 2's warning or shock starts (Events.warning_due, shock_due).
var _shock_in := 0.0
## Seconds played since the last check: what the checks that keep a clock (_tick_progress) count.
var _since_check := 0.0
## The card dropped last and when (Time ticks, s), for the debug double click.
var _dropped: UpgradeCard
var _dropped_at := -INF
## Forms approved when the progress clock last looked (-1: not yet): one more restarts it.
var _approved_seen := -1
## The in-game menu: open, the progress clock stops (null outside the main world).
var _menu: CanvasItem
## The milestone memo layer (entities/milestone/), which posts SPIKE_MEMO.
@export var memo: Node
## Whether the first-stamp hint is still looked at (_hint): false for good once any form is stamped.
var _hinting := true
var _hint_beats := 0
## The forms that have tapped once for being affordable (_tap_affordable): id -> true.
var _tapped := {}

@onready var _tray: Node3D = $Tray
@onready var _press: Node3D = $Press
@onready var _spike: Node3D = $Spike
## The approved papers under _top, one merged mesh (stack_mesh).
@onready var _stack: MeshInstance3D = $Spike/Stack
@onready var _skeleton: Skeleton3D = $Press/Model/Armature/Skeleton3D
@onready var _head := _skeleton.find_bone("Head")
@onready var _lever := _skeleton.find_bone("Lever")
@onready var _tray_rest := _tray.position
## The reminder slip jammed under the tray's far rim once head office's progress note is filed.
@onready var _slip: Node3D = $Tray/Slip
@onready var _slip_rest := _slip.position
@onready var _note: Control = $Note/Center
@onready var _note_layer: CanvasLayer = $Note
@onready var _note_paper: Control = $Note/Center/Paper
@onready var _papers: Control = $Approved/Shade/List/Papers
@onready var _ghost: MeshInstance3D = $Press/Ghost
@onready var _tag: Node3D = $Press/Handle/Tag


func _ready() -> void:
	var handle: Interactable = $Press/Handle/Interactable
	handle.grabbed.connect(_grab_lever)
	handle.released.connect(_let_go_lever)
	$Spike/Hit/Interactable.grabbed.connect(_open_approved)
	$Spike/Hit/Interactable.hovered.connect(_riffle.bind(true))
	$Spike/Hit/Interactable.unhovered.connect(_riffle.bind(false))
	$Approved/Shade.gui_input.connect(_on_shade_input)
	_menu = get_tree().root.find_child("InGameMenu", true, false) as CanvasItem
	var save := SaveManager.save
	_hinting = save.stamped.is_empty()  # A save that ever stamped a form never sees the first-stamp hint.
	var slip_hover: Interactable = $Tray/Slip/Hit/Interactable
	slip_hover.hovered.connect(_on_slip_hover.bind(true))
	slip_hover.unhovered.connect(_on_slip_hover.bind(false))
	_show_slip(slip_shown(save))
	migrate(save)
	var approved := Array(save.stamped).filter(func(id: String) -> bool: return not card_data(id).is_empty())
	if not approved.is_empty():
		var card := UpgradeCard.create(card_data(approved[-1]))
		add_child(card)
		card.stamp(false)
		card.position = _spike_spot(sheets_under(approved.size()))
		card.rotation.y = randf_range(-0.5, 0.5)
		_spiked = approved.size() - 1
		_count_spiked(card)
		_land(card)
	_pose_press()
	if save.tray_unlocked:
		_deal(false)
	else:
		_tray.visible = false
		_tray.position = _tray_rest + Vector3.UP * 10.0


func _process(delta: float) -> void:
	var save := SaveManager.save
	if not save.tray_unlocked and save.coins >= TRAY_COINS:
		save.tray_unlocked = true
		_drop_tray()
	_shock_in -= delta
	_since_check += delta
	if _shock_in <= 0.0 and Events.warning_due(save):
		_start(save, "supply_warning")
		_deal()
	if _shock_in <= 0.0 and Events.shock_due(save):
		_start(save, "supply_shock")
	if _shock_in <= 0.0 and Events.overripe_due(save):
		save.overripe = true
		SaveManager.log_event("event", "overripe")
		_deal()
	# Never while the tray is still dropping in (_drop_tray deals once it has landed).
	if _shock_in <= 0.0 and save.tray_unlocked and _tray.position.is_equal_approx(_tray_rest) and _leaving == null \
			and _offered.size() < OFFERED and next_cards(save.stamped, OFFERED, save).any(func(id: String) -> bool: return not _offered.any(
				func(card: UpgradeCard) -> bool: return card.id == id)):
		_deal()  # A card that just came due, into a free slot.
	if _shock_in <= 0.0 and save.tray_unlocked and _leaving == null and _offered.size() >= OFFERED and pushes_in(save):
		_make_room()  # The finale's papers never wait behind a tray of forms nobody wants.
		_deal()
	if _shock_in <= 0.0 and save.tray_unlocked and _leaving == null and starved(save):
		_make_room(true)  # A form still short of its farms makes way for one that can be stamped.
		_deal()
	if _shock_in <= 0.0 and not _slip.visible and slip_shown(save):
		_pop_slip()
	if _shock_in <= 0.0 and _hinting:
		_hint(save, true)
	if _shock_in <= 0.0:
		_tap_affordable(save)
	if _shock_in <= 0.0:
		_show_share_waits(save)
		_tick_progress(save, _since_check)
		_since_check = 0.0
		# The overshoot carries over (a check every SHOCK_CHECK on average), at most one check's worth
		# so a long hitch never piles up checks; the clocks above get the true time anyway.
		_shock_in = SHOCK_CHECK + maxf(_shock_in, -SHOCK_CHECK)
	if _cranking:
		_crank = move_toward(_crank, _crank_under_mouse(), CRANK_SPEED * delta)
		if _crank >= BOTTOM and not _bottomed:
			_bottomed = true
			_bottom_out()
	if _cranking or (_springing != null and _springing.is_running()):
		_pose_press()
	if _leaving != null and _crank < CLEAR:
		_shown += delta
	if _leaving != null and _shown >= SHOW_TIME:
		_shown = 0.0
		_leaving.spike_to(_spike_spot(sheets_under(_spiked + 1)), randf_range(-0.5, 0.5)).finished.connect(_file.bind(_leaving))
		_count_spiked(_leaving)
		_leaving = null
		if Events.warning_ready(save):
			_start(save, "supply_warning")  # The stamped card's slot goes to the farm card.
		_deal()


## Head office's progress clock, `delta` play seconds on (GameEvents progress_clock, progress_due): it
## runs while a form in the tray is affordable and none is approved, also at the farm TV (the form
## still waits); it stands still while a boss report or the in-game menu is up, and stops for good
## once warned or from chapter 3 on.
func _tick_progress(save: SaveGame, delta: float) -> void:
	if save.progress_warned or Events.chapter_3(save) or BossReport.up or (_menu != null and _menu.visible):
		return
	var approved := _approved_seen >= 0 and save.stamped.size() != _approved_seen
	_approved_seen = save.stamped.size()
	var bills := _offered.filter(func(card: UpgradeCard) -> bool: return not save.stamped.has(card.id) and share_reached(card_data(card.id), save)) \
			.map(func(card: UpgradeCard) -> Dictionary: return bill_now(card, save))
	var affordable := any_affordable(save, bills, units_out(get_tree().get_nodes_in_group(&"cabbages")))
	save.progress_wait = Events.progress_clock(save.progress_wait, delta, affordable, approved)
	if Events.progress_due(save.progress_wait, save.progress_warned, affordable):
		save.progress_warned = true
		SaveManager.log_event("event", "progress_required")


## What the desk shows a player who has never stamped a form (Hint): nothing once any form was ever
## stamped or while no form on offer is affordable; with a form on the pad the press asks to be
## pulled; else the pad asks for a form, and the affordable form in the tray nudges unless the hand
## holds something.
static func first_stamp_hint(stamped_ever: bool, affordable: bool, on_pad: bool, holding: bool) -> Hint:
	if stamped_ever or not affordable:
		return Hint.NONE
	if on_pad:
		return Hint.STAMP
	return Hint.PAD if holding else Hint.NUDGE


## Shows the first-stamp hint for the desk as it is; on a `beat` every HINT_BEAT-th call nudges the
## affordable form at rest in the tray, or bobs the lever. Once a form is stamped it hides and is never
## looked at again (_hinting).
func _hint(save: SaveGame, beat := false) -> void:
	var out := units_out(get_tree().get_nodes_in_group(&"cabbages"))
	var affordable := _offered.filter(func(card: UpgradeCard) -> bool: return affords(save, bill_now(card, save), out))
	var hint := first_stamp_hint(not save.stamped.is_empty(), not affordable.is_empty(), _on_press != null, Hand.held != null)
	var ghost := hint == Hint.PAD or hint == Hint.NUDGE
	if ghost and not _ghost.visible:
		_draw_ghost()
	_ghost.visible = ghost
	_tag.visible = hint == Hint.STAMP
	_hinting = save.stamped.is_empty()
	if not beat:
		return
	_hint_beats = (_hint_beats + 1) % HINT_BEAT
	if _hint_beats != 0:
		return
	if hint == Hint.NUDGE:
		for card: UpgradeCard in affordable:
			var i := _offered.find(card)
			if card.position.is_equal_approx(_slot(i)) and (Hand.hovered == null or Hand.hovered.get_parent() != card):
				card.nudge(_pad() - card.position)
				return
	elif hint == Hint.STAMP and not _cranking and (_springing == null or not _springing.is_running()):
		_springing = create_tween().set_trans(Tween.TRANS_SINE)
		_springing.tween_property(self, "_crank", BOB, 0.16)
		_springing.tween_property(self, "_crank", 0.0, 0.22)
		_springing.tween_callback(_pose_press)


## The ghost's attention beat as it appears: its outline draws itself on around the form (GHOST_DRAW s),
## then flashes once and fades back to its slow pulse (form_ghost.gdshader `draw`, `flash`).
func _draw_ghost() -> void:
	var ink := _ghost.mesh.surface_get_material(0) as ShaderMaterial
	ink.set_shader_parameter(&"draw", 0.0)
	ink.set_shader_parameter(&"flash", 0.0)
	var tween := create_tween()
	tween.tween_property(ink, "shader_parameter/draw", 1.0, GHOST_DRAW)
	tween.tween_property(ink, "shader_parameter/flash", GHOST_FLASH, 0.08)
	tween.tween_property(ink, "shader_parameter/flash", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Each form on offer taps once (UpgradeCard.nudge at TAP_STRENGTH, no slide) the first time it can be
## stamped (affords, share_reached), as a draught would move it: lying at rest in its slot, unhovered.
## One on the press, in the hand, hovered or nudged by the first-stamp hint counts as tapped already.
func _tap_affordable(save: SaveGame) -> void:
	var out := units_out(get_tree().get_nodes_in_group(&"cabbages"))
	for i in _offered.size():
		var card := _offered[i]
		if _tapped.has(card.id) or not affords(save, bill_now(card, save), out) or not share_reached(card_data(card.id), save):
			continue
		var busy := _hinting or card == _on_press or card._held or (Hand.hovered != null and Hand.hovered.get_parent() == card)
		if not busy and not card.position.is_equal_approx(_slot(i)):
			continue  # Still flying in: it taps once it lies in the tray.
		_tapped[card.id] = true
		if not busy:
			card.nudge(Vector3.ZERO, TAP_STRENGTH)


## Whether the reminder slip is on the tray: once head office's progress note has been signed and filed.
static func slip_shown(save: SaveGame) -> bool:
	return save.reports.has("progress_required")


## The slip slides in from behind the tray, under its rim, and settles.
func _pop_slip() -> void:
	_show_slip(true)
	_slip.position = _slip_rest + Vector3(0.0, 0.0, -SLIP_SLIDE)
	var tween := create_tween()
	tween.tween_property(_slip, "position", _slip_rest, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: $Land.cue(_slip.global_position))


## Shows or hides the slip; only a shown one answers hovering (its NOTICE paper), never anything else.
func _show_slip(on: bool) -> void:
	_slip.visible = on
	($Tray/Slip/Hit/Interactable as Interactable).enabled = on
	($Tray/Slip/Hit/Shape as CollisionShape3D).disabled = not on  # Hidden, it blocks no ray.


## Whether the save covers any of `bills` (costs of the forms in the tray; `out`: see affords).
static func any_affordable(save: SaveGame, bills: Array, out := Vector2i.ZERO) -> bool:
	return bills.any(func(bill: Dictionary) -> bool: return affords(save, bill, out))


## The next `count` cards in the queue that are not stamped yet and whose `needs` all are. A timed
## card (an `event`, the `launch`; never its SurveyGate count) also waits until it is due in `save`
## (never without a save), and once it is, comes before the rest. Of the `survey` cards at most one
## still short of its count (share_reached), so waiting forms never crowd out stampable ones: a card
## on offer in the tray (save.offered) keeps its place, else the first open one; the stampable ones all come.
static func next_cards(stamped: PackedStringArray, count: int, save: SaveGame = null) -> Array[String]:
	var out: Array[String] = []
	var waiting_taken := false  # A survey card short of its count is on offer or out.
	var demo := Demo.active()  # The demo deals chapter 1 only, even after the farm (needs_farm).
	if save != null:
		for id: String in save.offered:
			var offered := card_data(id)
			if not stamped.has(id) and offered.get("survey", false) and not share_reached(offered, save):
				waiting_taken = true
	for pass_no in 3:  # The finale's papers, then the other timed cards, then the rest.
		var events_first := pass_no < 2
		for card: Dictionary in CARDS:
			if timed(card) != events_first or out.size() >= count or stamped.has(card.id):
				continue
			if demo and needs_farm(card):
				continue
			if events_first and finale_paper(card) != (pass_no == 0):
				continue
			var survey: bool = card.get("survey", false)
			if survey and (save == null or (not save.offered.has(card.id) and waiting_taken and not share_reached(card, save))):
				continue
			var open: bool = card.get("needs", []).all(func(need: String) -> bool: return stamped.has(need)) \
					and (not events_first or (save != null and due(card, save)))
			if open:
				out.append(card.id)
				if survey and not share_reached(card, save):
					waiting_taken = true
	return out


## Whether `card` needs the family farm (SaveGame.DESK_CARD), directly or through its needs: chapter 2
## on, never dealt in the demo (next_cards).
static func needs_farm(card: Dictionary) -> bool:
	return card.get("needs", []).any(func(need: String) -> bool: return need == SaveGame.DESK_CARD or needs_farm(card_data(need)))


## A card that waits for something in the save besides other cards: a GameEvents `event` (only one
## of UNTIMED_EVENTS, never a clock), a survey count (SurveyGate),
## the rocket's launch (`launch`), the rocket built (`assembled`: only gates the stamp), SYSTEM sealed (`sealed`), a survey count (`tier`, `walkouts`, `battles_won`), THE SURVEY complete (`done`: save.survey_done, never pct = 100), or the
## FINAL DIRECTIVE played out (`finale`: save.finale_done).
static func timed(card: Dictionary) -> bool:
	return card.has("event") or LateGame.gate_unit(card) != "" or card.has("launch") \
			or card.has("assembled") or card.has("sealed") or card.has("tier") or card.has("walkouts") or card.has("battles_won") \
			or card.has("done") or card.has("finale")


## The only events a card may be dealt by: started by what the player does, never by a timer (the
## warning: the tray has run dry; the promotion and chapter 3's opening: a card is stamped; the war
## card: HOME PORTFOLIO REVIEW is stamped; the workforce card: the first law and Events.BIGGER_ARMIES farms). No upgrade card waits on a timer. Chapter 3's other cards follow
## each other by `needs` alone.

## The line LAUNCH AUTHORISATION (`assembled`) prints until all six parts are on the pad (share_wait).
const ASSEMBLY_WAIT := "NEEDS THE ROCKET BUILT ON THE PAD"
## What a card dealt ahead of its `waits` prints until they are stamped (share_wait): the first missing form's title.
const WAITS_FOR := "APPROVE FIRST: %s"
const UNTIMED_EVENTS := ["supply_warning", "promotion", "invest_in_growth", "no_more_sellers", "bigger_armies_memo"]
## NO MORE TAXES ON CABBAGES (card no_taxes): what the street's full-sale price is multiplied by.
const TAX_FREE := 1.19
## Cards cash_holding and archive_capacity: what the coin and the Findings limit are multiplied by.
const LIMIT_RAISE := 5
## Card print_numbers: what the coin limit is multiplied by ($16M to $40M).
const NUMBERS_RAISE := 2.5
## Chapter 4's rocket part cards, bottom to top: the order they are dealt and stacked on the pad.
const ROCKET_PARTS := ["rocket_engine", "rocket_fins", "rocket_tank_lower", "rocket_tank_upper", "rocket_guidance", "rocket_nose"]
## The launch's paperwork (RocketSite.can_launch) and the galaxy's (tier_turns).
const LAUNCH_CARD := "launch_authorisation"
const GALAXY_CARD := "acquire_galaxy"
## Later chapters' card ids and unit types the desk's migrations file. They are kept here, and the
## late scripts name them from here (Telescope.CARD, Survey.CARD_DRONE, FarmRegister.GATES, WAR_CARD,
## BRIBE, FarmScreen.PLANT_PERMIT, WarRules.UNITS), so the desk needs none of those
## scripts: the demo ships none of them (LateGame).
const TELESCOPE_CARD := "telescope"
const DRONE_CARD := "survey_drone"
const FARM_GATES: Array[String] = ["", "negotiation", "negotiation", "negotiation", "bribery"]
const WAR_CARD := "war_mode"
const BRIBE_CARD := "bribery"
const PLANT_PERMIT := "estate_permit"
const ARMY_UNITS: Array[String] = ["field_associate", "restructuring_charge", "senior_asset", "pult_crew", "courier"]


## Whether sealed survey tier `tier` may turn to the next (TelescopeView files it): SYSTEM only once
## ACQUISITION: THE MILKY WAY is stamped, the later tiers at once.
static func tier_turns(save: SaveGame, tier: int) -> bool:
	return tier != 0 or save.stamped.has(GALAXY_CARD)


## Whether timed card `card` is due in `save` (dealt): its event has started,
## the rocket has launched, SYSTEM has sealed or the survey
## is past it (`sealed`), the survey has reached `tier`, seen `walkouts` walkouts and won `battles_won` battles, and
## THE SURVEY is complete (`done`) and the FINAL DIRECTIVE has played out (`finale`).
static func due(card: Dictionary, save: SaveGame) -> bool:
	return (not card.has("event") or Events.due(card.event, save)) \
			and (not card.has("launch") or save.rocket_launched) \
			and (not card.has("sealed") or save.survey_sealed or save.survey_tier > 0) \
			and save.survey_tier >= card.get("tier", 0) and save.walkouts >= card.get("walkouts", 0) \
			and save.battles_won >= card.get("battles_won", 0) \
			and (not card.has("done") or save.survey_done) and (not card.has("finale") or save.finale_done)


## Whether a finale paper (a `done` or `finale` card: the memos, FINAL DIRECTIVE, the gun) is due
## but not in the tray (save.offered): it takes the place of a form on offer when the tray is full.
static func pushes_in(save: SaveGame) -> bool:
	return next_cards(save.stamped, OFFERED, save).any(func(id: String) -> bool:
		return not save.offered.has(id) and finale_paper(card_data(id)))


## Whether the save owns fewer farms than `card` needs (`farms`, `home_farms`): it can lie in the
## tray but not be stamped yet.
static func farms_short(card: Dictionary, save: SaveGame) -> bool:
	return ["farms", "home_farms"].any(func(owned: String) -> bool: return spendable(save, owned) < card.get(owned, 0))


## Whether an open card the farms allow is kept out of a full tray (save.offered) while one still
## short of its farms holds a slot: that one gives it up (_make_room), so a form waiting on wars never
## starves one that can be stamped (a 2026-12-19 save: the sea lanes, the stars card and the next war
## card held all three slots while OPERATIONS REVIEW I waited behind them).
static func starved(save: SaveGame) -> bool:
	return save.offered.size() >= OFFERED and Array(save.offered).any(func(id: String) -> bool: return farms_short(card_data(id), save)) \
			and next_cards(save.stamped, CARDS.size(), save).any(func(id: String) -> bool:
				return not save.offered.has(id) and not farms_short(card_data(id), save))


## next_cards with the ones the farms allow first (queue order kept within each), so a free slot goes
## to a card that can be stamped.
static func deal_order(save: SaveGame) -> Array[String]:
	var open := next_cards(save.stamped, CARDS.size(), save)
	var allowed := open.filter(func(id: String) -> bool: return not farms_short(card_data(id), save))
	var out: Array[String] = []
	out.assign(allowed + open.filter(func(id: String) -> bool: return not allowed.has(id)))
	return out


## Whether `card` is one of the finale's papers (`done` or `finale`): dealt before any other card.
static func finale_paper(card: Dictionary) -> bool:
	return card.has("done") or card.has("finale")


## Whether the next survey card waits for its gate (open, its `needs` stamped, but not due yet, or in
## the tray short of its share): the telescope nods for it (Telescope). Never before the launch: until
## the rocket flies there is no survey to wait on.
static func survey_waiting(save: SaveGame) -> bool:
	return save.rocket_launched and CARDS.any(func(card: Dictionary) -> bool: return card.get("survey", false) \
			and not save.stamped.has(card.id) and card.get("needs", []).all(func(need: String) -> bool: return save.stamped.has(need)) \
			and not (due(card, save) and share_reached(card, save)))


## Whether card `card` may be stamped: the survey holds the count it needs (SurveyGate.met), for
## LAUNCH AUTHORISATION (`assembled`) all six parts stand on the pad, and every card in its `waits`
## is stamped (a chapter's end dealt early); true for any card with none of these. Checked at the
## press, never spent.
static func share_reached(card: Dictionary, save: SaveGame) -> bool:
	return LateGame.gate_met(card, save) \
			and (not card.has("assembled") or save.rocket_assembled.size() >= ROCKET_PARTS.size()) \
			and waits_left(card, save).is_empty()


## The cards in `card`'s `waits` not stamped yet, in the order listed.
static func waits_left(card: Dictionary, save: SaveGame) -> Array:
	return card.get("waits", []).filter(func(id: String) -> bool: return not save.stamped.has(id))


## What card `card` prints while it cannot be stamped yet (share_reached): its count ("PLANETS: 3/5",
## SurveyGate.text), ASSEMBLY_WAIT, or WAITS_FOR with the first form in its `waits` still missing
## (and how many more: "+2"); "" once it can, or for a card with no such gate. A count stays printed
## once met (UpgradeCard.show_share_wait), ticked.
static func share_wait(card: Dictionary, save: SaveGame) -> String:
	if share_reached(card, save):
		return ""
	if card.has("assembled") and save.rocket_assembled.size() < ROCKET_PARTS.size():
		return TranslationServer.translate(ASSEMBLY_WAIT)
	var left := waits_left(card, save)
	if not left.is_empty():
		var line := TranslationServer.translate(WAITS_FOR) % TranslationServer.translate(card_data(left[0]).title)
		return line + (" +%d" % (left.size() - 1) if left.size() > 1 else "")
	return LateGame.gate_text(card, save)


## The rocket is up (TelescopeView.rocket_launched): the survey opens with its payload, LAUNCH PAYLOAD
## (Survey.CARD_DRONE) filed stamped and applied at once, so no free form waits on the desk for it.
static func launch(save: SaveGame) -> void:
	save.rocket_launched = true
	launch_payload(save)


## Files the drone card stamped on a launched save that lacks it (a launch, or an old save whose
## free form still waited in the tray); never before the launch, never twice.
static func launch_payload(save: SaveGame) -> void:
	if not save.rocket_launched or save.stamped.has(DRONE_CARD):
		return
	save.stamped.append(DRONE_CARD)
	apply(DRONE_CARD, save)


## Stage 2's step `id` begins (GameEvents "supply_warning" or "supply_shock"), logged. The overripe
## event starts in _process (Events.overripe_due).
func _start(save: SaveGame, id: String) -> void:
	if id == "supply_warning":
		start_warning(save)
	else:
		start_shock(save)
	SaveManager.log_event("event", id)


## The boss's warning: the farm card is dealt from now on, and the shock counts units from here.
static func start_warning(save: SaveGame) -> void:
	save.supply_warning = true
	save.warning_sold = save.sold


## Wholesale prices explode: the standing order is switched off (the player may switch it back on),
## and with the farm already bought, the wholesalers' squeeze starts now (SupplyConsole.squeezing).
static func start_shock(save: SaveGame) -> void:
	save.supply_shock = true
	if save.stamped.has("auto_procurement"):  # Without the card there is no order to suspend: it starts on.
		save.auto_buy = false


## Card `id`'s entry.
static func card_data(id: String) -> Dictionary:
	for card: Dictionary in CARDS:
		if card.id == id:
			return card
	return {}


## Fixes up a save from an older build, once (save.migration): the hands count, the acceptance
## meter's later ×1.2 marketing, the retired bulk_procurement card (now the tree's pack_1, same +3
## pack), the projector's merged chains (Projector.migrate_merged), a chalked price above
## today's cap, a save past the supply shock from before its warning (warning filed unread),
## GRACE PERIOD bought back when it lengthened the combo timer (now it halves a miss), and a save
## already at the map table from before its tally was a card (map_readout: filed, the tally stays).
## The handling schedule stamped in chapter 3 simply stays stamped (migrate_schedule: its annexes).
## An old save's survey RESERVE level (0-2: 25, 10, 0%) on today's five steps (80 -> 10%, SurveyTree
## reserve_1..5): each old step counts as two new ones (1 -> 2: 45%, 2 -> 4: 20%), so what was bought
## stays near what it gave (migration 20). Here, not in SurveyTree: the demo ships without the survey.
static func migrate_reserve(save: SaveGame) -> void:
	var had := int(save.survey_tree.get("reserve", 0))
	if had > 0:
		save.survey_tree["reserve"] = mini(had * 2, 5)


static func migrate(save: SaveGame) -> void:
	if save.hands == 0 and save.stamped.has("junior_associate"):
		save.hands = 1  # A save from before hands were counted.
	if save.migration < 1:
		if save.stamped.has("acceptance_meter") and not meter_logged(save.playtest_log):
			save.marketing *= 1.2
		if save.stamped.has("bulk_procurement") and not save.tree_bought.has("pack_1"):
			save.tree_bought.append("pack_1")
	if save.supply_shock and not save.supply_warning:  # Past the shock before the warning existed: filed.
		start_warning(save)
		if not save.reports.has("supply_warning"):
			save.reports.append("supply_warning")
	if save.migration < 2:
		Projector.migrate_merged(save)  # The projector's merged chains (desk space, packs, coin units...).
	elif save.migration < 3:
		Projector.migrate_merged(save, Projector.MERGED_PACKS)  # The slimmed pack branch (MERGED covers it before 2).
	if save.migration < 16:
		Projector.migrate_conveyors(save)  # The chute's three steps are now six: the save keeps its speed.
	Projector.migrate_mat(save)  # The mat allowance, once one repeatable node, now a chain that stops at 8 (it went to 10, before that 20).
	Projector.migrate_vacuums(save)  # The coin units, once 5 steps, now with bag steps on the path.
	if save.bin_coins == 0:  # The bin rebate, once a share of the price, now flat dollars per tier.
		save.bin_coins = RottenBin.bin_coins_for(save.tree_bought)
	if save.tree_bought.has("bin_rebate_5") and save.bin_share == 0.0:  # SPOILAGE PREMIUM, once +$4, now a share of the price.
		save.bin_coins = RottenBin.bin_coins_for(save.tree_bought)
		Projector.apply("bin_rebate_5", save)
	Projector.migrate_storage(save)  # The storage chain, once 6 steps; container orders from before the cap.
	if save.tree_bought.has("storage_2") and not save.stamped.has("offsite_storage"):
		save.stamped.append("offsite_storage")  # Bought past the stock room before the card gated it.
	save.stock = clamp_stock(save.stock, save.storage_cap)
	save.golden_stock = clamp_stock(save.golden_stock, save.stock)
	if save.stamped.has("family_farm") and save.farm_sold < 0:
		save.farm_sold = save.sold  # Bought before the farm clocked the shock: it counts from today.
	if save.stamped.has("golden_cabbage") and save.golden_at < 0.0:
		save.golden_at = save.farm_seconds  # Stamped without a clock: the overripe event comes a minute from now.
	if save.tree_bought.has("free_carry") and save.carry_weight == 0.0:  # FRICTIONLESS HANDLING, once weightless, now 0.4.
		save.carry_weight = 0.4
	if save.tree_bought.has("combo_window"):  # GRACE PERIOD, once a longer combo timer, now keeps half on a miss.
		save.miss_keep = maxf(save.miss_keep, 0.5)
	if save.migration < 4:
		migrate_farm(save)
	if save.rocket_launched and not save.stamped.has(LAUNCH_CARD):
		save.stamped.append(LAUNCH_CARD)  # Launched before the launch took a signature: filed.
	if save.survey_tier > 0 and not save.stamped.has(GALAXY_CARD):
		save.stamped.append(GALAXY_CARD)  # Past SYSTEM before the galaxy took a signature: filed.
	launch_payload(save)  # A save launched before the payload filed itself: its free drone form is stamped.
	if save.stamped.has("stars") and not save.stamped.has(TELESCOPE_CARD):
		save.stamped.append(TELESCOPE_CARD)  # Past the stars card while the telescope was a form of its own: it is at the window.
	if save.stamped.has("stars"):  # Past chapter 3 before the operations reviews: filed.
		for card: String in Projector.REVIEW_CARDS:
			if not save.stamped.has(card):
				save.stamped.append(card)
	if save.migration < 5 and save.stamped.has("market_intelligence") and not save.stamped.has("map_readout"):
		save.stamped.append("map_readout")  # At the map table while its tally still came with it: the tally stays.
	for nth in mini(save.farms_owned.size(), FARM_GATES.size()):  # Farms bought before their card gated them: the card is filed.
		if FARM_GATES[nth] != "" and not save.stamped.has(FARM_GATES[nth]):
			save.stamped.append(FARM_GATES[nth])
	if save.migration < 6 and (save.stamped.has("world_map") or save.farms_owned.size() > Events.HOME_SELLERS) and not save.stamped.has(WAR_CARD):
		save.stamped.append(WAR_CARD)  # Past the war card before it existed (farms seized, countries annexed): filed; the farms stay.
	var review: String = Events.EVENTS.no_more_sellers.card
	if (save.reports.has("no_more_sellers") or save.stamped.has(WAR_CARD) or save.offered.has(WAR_CARD)) \
			and not save.stamped.has(review):
		save.stamped.append(review)  # Past the war's start from when the fifth farm started it: the review is filed.
	var war: Variant = LateGame.rules(LateGame.WAR_RULES)  # WarRules; none in the demo (no war, no research).
	if war != null:
		war.migrate_research(save)  # Depot research bought before its big steps were split in two.
	if save.farm_bought.has("hand_route_2") and not save.farm_bought.has(PLANT_PERMIT):
		save.farm_bought.append(PLANT_PERMIT)  # FARM ROUNDS bought before the permit became its parent: filed, its hands keep planting farms.
	# A card on offer that no longer exists (HALF-LIFE ACCOUNTING, LEAD-LINED STORAGE: their rows open with
	# NUCLEAR RESEARCH since 2026-12-20) leaves the tray unseen.
	save.offered = PackedStringArray(Array(save.offered).filter(func(id: String) -> bool: return not card_data(id).is_empty()))
	refund_reactor(save)
	if save.migration < 7:
		drop_retired_units(save)
	if save.migration < 8:
		Projector.migrate_round_two(save)  # ARCHIVE moved to the projector, the consultant's steps, one condensing chain per kind.
	Projector.migrate_condense_cap(save)  # CONDENSE VI bought before the chain stopped at V: its card is filed.
	if save.migration < 19 and save.stamped.has(Projector.GRID_CARD) and not save.tree_bought.has("condense_5") \
			and save.condense >= 12:  # The grid card once set 12 (V's level): V counts as bought, condense unchanged.
		save.tree_bought.append("condense_5")
	migrate_gold_hands(save)  # The golden hand clearances, once projector nodes, are desk cards.
	if save.migration < 9:
		migrate_schedule(save)
		if not save.farms_owned.is_empty() or save.map_sheet != "" or not save.haggles.is_empty():
			save.field_line_answered = true  # Been to the map before the line rang: it stays quiet.
	if save.migration < 10:
		save.consultant_ceiling = 0  # Most likely left by a hand price (old Consultant.adopt): none again.
	if save.migration < 11:  # Both lamps once started at ×5 and REVALUATION / CALIBRATED ILLUMINATION took them to ×8.
		save.lamp_mult = LAMP_MULTS_WERE.get(save.lamp_mult, save.lamp_mult)
		save.lab_lamp_mult = LAMP_MULTS_WERE.get(save.lab_lamp_mult, save.lab_lamp_mult)
	if save.migration < 12 and save.tree_bought.erase(GOLD_ANNEX):
		save.coins += GOLD_ANNEX_PRICE  # Bought at its later price: back, past the limit like the others.
	if save.migration < 13 and save.tree_bought.has("lamp_mult") and not save.tree_bought.has("lamp_mult_2"):
		save.tree_bought.append("lamp_mult_2")  # REVALUATION once went to ×6 in one step: the save keeps ×6, both steps bought.
	if save.migration < 14:
		refund_rejected_goods(save)
	if save.migration < 15 and save.milestones.has(MEMO_STREET):  # Filed at x2: re-derived at today's bonus.
		save.marketing *= MEMO_NOW / MEMO_WAS
	if save.migration < 18:  # Plain ones once paid every bill first: gold piled up to half the store.
		save.golden_stock = mini(save.golden_stock, floori(save.stock * GOLD_CAP_ONCE))
	if save.migration < 17 and save.haggles.size() > 1:  # Haggled with several owners at once: one deal
		var last: String = save.haggles.keys()[-1]  # at a time now (FarmRegister.keep_one_deal; not named
		save.haggles = {last: save.haggles[last]}  # here: the demo leaves the farm register out).
	if save.migration < 20:  # OVERFLOW's reserve flipped: 25 -> 0% in two steps, now 80 -> 10% in five.
		migrate_reserve(save)
	if save.migration < 21:  # COMMENDATIONS, the SUGGESTION BOX and A MINUTE'S SILENCE are gone.
		refund_commendations(save)
	if save.migration < 22:  # NUCLEAR FAMILY is folded into ISOTOPE-ENRICHED SEED.
		refund_nuclear_family(save)
	if save.migration < 23:  # DEGENERATE MATTER is folded into PRESSURE VESSEL, rotten cabbages stay, the share is recounted.
		refund_degenerate_matter(save)
		refund_no_bad_cabbages(save)
		recount_universe(save)
	save.migration = SaveGame.MIGRATION
	save.sale_price = mini(save.sale_price, PriceSlate.max_price(save.marketing))


## RECOVER REJECTED GOODS (half of a refused offer came back) is gone: a save that holds it loses it
## and gets its price back: the coins past the limit like the others, the cabbages as far as the
## store holds them (every load clamps stock to storage_cap: clamp_stock) (migration 14).
const RETIRED_RECOVER := "rejected_goods"
const RETIRED_RECOVER_PRICE := {coins = 120000, stock = 2500}


static func refund_rejected_goods(save: SaveGame) -> void:
	if save.stamped.has(RETIRED_RECOVER):
		save.stamped.remove_at(save.stamped.find(RETIRED_RECOVER))
		save.coins += RETIRED_RECOVER_PRICE.coins
		save.stock = clamp_stock(save.stock + RETIRED_RECOVER_PRICE.stock, save.storage_cap)


## REACTOR-POWERED MACHINERY was folded into ISOTOPE-ENRICHED SEED (2026-12-20): its rows (CONVEYOR VI,
## the tongs, the reactor drives) and its cards now need the seed. A save that stamped it loses the
## stamp; with the seed stamped too it keeps everything, without it it gets the reactor card's price back
## (paid past the limits like the other refunds, the cabbages as far as the store holds them) and the seed
## stays on offer: what it bought stays bought, the next steps wait for the seed, nothing comes unpaid.
const RETIRED_REACTOR := "reactor_machinery"
const RETIRED_REACTOR_PRICE := {coins = 160000000, findings = 4500000, stock = 400000}


static func refund_reactor(save: SaveGame) -> void:
	if not save.stamped.has(RETIRED_REACTOR):
		return
	save.stamped.remove_at(save.stamped.find(RETIRED_REACTOR))
	if not save.stamped.has("isotope_seed"):
		save.coins += RETIRED_REACTOR_PRICE.coins
		save.findings += RETIRED_REACTOR_PRICE.findings
		save.stock = clamp_stock(save.stock + RETIRED_REACTOR_PRICE.stock, save.storage_cap)


## The commendations system (4th survey currency), the SUGGESTION BOX and A MINUTE'S SILENCE (the card and its
## button) were removed (2026-12-20). A save that bought them gets what they cost in Findings and cabbages
## back, once (migration 21; paid past the limits like the other refunds, the cabbages as far as the store
## holds them): the tree's COMMENDATION SCHEDULE I and SUGGESTION BOX, the card and every minute observed.
## RAISE THE CAP I-II were paid in commendations: nothing to refund (a save keeps the BOOST points it
## bought past 8: DroneSpec.cap). The save's commendations, silences and suggestions fields stay unread.
const RETIRED_SILENCE_CARD := "minute_silence"
const RETIRED_SILENCE_PRICE := {findings = 1500000, stock = 300000}
## Each minute observed cost SILENCE_FIRST, ×SILENCE_GROWTH for every one before it, at most SILENCE_MOST.
const SILENCE_FIRST := 4000000
const SILENCE_GROWTH := 1.25
const SILENCE_MOST := 8000000
## The tree chains that went and the Findings one step of each cost (raise_cap: commendations, nothing to refund).
const RETIRED_TREE_CHAINS := [["commend", 900000], ["suggestion_box", 1], ["raise_cap", 0]]


static func refund_commendations(save: SaveGame) -> void:
	for chain: Array in RETIRED_TREE_CHAINS:
		if save.survey_tree.erase(chain[0]):
			save.findings += chain[1]
	if save.stamped.has(RETIRED_SILENCE_CARD):
		save.stamped.remove_at(save.stamped.find(RETIRED_SILENCE_CARD))
		save.findings += RETIRED_SILENCE_PRICE.findings
		save.stock = clamp_stock(save.stock + RETIRED_SILENCE_PRICE.stock, save.storage_cap)
	for n in save.silences:  # Each minute observed cost more than the one before.
		save.findings += mini(SILENCE_MOST, roundi(SILENCE_FIRST * pow(SILENCE_GROWTH, n)))


## NUCLEAR FAMILY (the 6th to 8th hand and tractor) came with ISOTOPE-ENRICHED SEED (2026-12-21). A save that
## bought it keeps its workers (the seed was its prerequisite, so they are unlocked by it now) and gets the
## card's price back once (migration 22; past the limits like the others, the cabbages as far as the store holds).
## Offered, not bought: the offer just goes (the filter above drops cards that no longer exist).
const RETIRED_FAMILY := "nuclear_family"
const RETIRED_FAMILY_PRICE := {coins = 45000000, findings = 7400000, stock = 835000}


static func refund_nuclear_family(save: SaveGame) -> void:
	if not save.stamped.has(RETIRED_FAMILY):
		return
	save.stamped.remove_at(save.stamped.find(RETIRED_FAMILY))
	save.coins += RETIRED_FAMILY_PRICE.coins
	save.findings += RETIRED_FAMILY_PRICE.findings
	save.stock = clamp_stock(save.stock + RETIRED_FAMILY_PRICE.stock, save.storage_cap)
	if not save.stamped.has("isotope_seed"):
		save.stamped.append("isotope_seed")  # Cannot happen (the family needed the seed); the workers must not vanish.


## DEGENERATE MATTER POLICY (CONDENSE XVI, ISOMER PREMIUM, INSTITUTIONAL MEMORY) is part of PRESSURE VESSEL
## PROTOCOL (2026-12-22, user), its prerequisite: a save that stamped it keeps every step bought behind it and
## gets the card's price back once (migration 23; past the limits like the others). Offered, not bought: the
## offer just goes.
const RETIRED_DEGENERATE := "degenerate_matter"
const RETIRED_DEGENERATE_PRICE := {coins = 150000000, findings = 3000000, stock = 1400000}


static func refund_degenerate_matter(save: SaveGame) -> void:
	if not save.stamped.has(RETIRED_DEGENERATE):
		return
	save.stamped.remove_at(save.stamped.find(RETIRED_DEGENERATE))
	save.coins += RETIRED_DEGENERATE_PRICE.coins
	save.findings += RETIRED_DEGENERATE_PRICE.findings
	save.stock = clamp_stock(save.stock + RETIRED_DEGENERATE_PRICE.stock, save.storage_cap)


## BAD CABBAGES ARE DISCONTINUED (no more rotten cabbages down the chute) is gone (2026-12-22, user): a save
## that stamped it gets its coins back once (migration 23), and rotten cabbages come again.
const RETIRED_NO_ROT := "no_bad_cabbages"
const RETIRED_NO_ROT_PRICE := 300000000


static func refund_no_bad_cabbages(save: SaveGame) -> void:
	if save.stamped.has(RETIRED_NO_ROT):
		save.stamped.remove_at(save.stamped.find(RETIRED_NO_ROT))
		save.coins += RETIRED_NO_ROT_PRICE


## A stage turn once counted the whole next board as ours, for good (Survey.advance, until 2026-12-22: 100% of
## the universe at UNIVERSE's start): the share of a survey under way starts from 0 and the survey's next tick
## writes what is really owned. Until 1% is truly reached (save.one_percent) its boss paper and memo, filed on
## the false share, wait again (migration 23). What was bought early stays bought.
const ONE_PERCENT_PAPER := "one_percent"
const ONE_PERCENT_MEMO := "survey_one_percent"


static func recount_universe(save: SaveGame) -> void:
	if save.survey_owner.is_empty() or save.survey_done:
		return
	save.universe_owned = 0.0
	if save.one_percent:
		return
	if save.reports.has(ONE_PERCENT_PAPER):
		save.reports.remove_at(save.reports.find(ONE_PERCENT_PAPER))
	if save.milestones.has(ONE_PERCENT_MEMO):
		save.milestones.remove_at(save.milestones.find(ONE_PERCENT_MEMO))


## The lamps' old multipliers (×5 at the start, ×8 bought) and what they are now (×2.5, ×6).
const LAMP_MULTS_WERE := {5.0: 2.5, 8.0: 6.0}
## The handling schedule's retired projector annexes and what each cost (migrate_schedule).
const RETIRED_ANNEXES := {schedule_research = 15000, schedule_mini = 25000, schedule_golden = 40000}
## The golden annex, kept at GOLD_ANNEX_PRICE from migration 9 until either golden clearance listed
## golden by itself (HandSchedule.GOLD_CARDS): refunded and dropped (migration 12).
const GOLD_ANNEX := "schedule_golden"
const GOLD_ANNEX_PRICE := 5000
## The street memo at 8,500 sold (MilestoneMemo units_10000) multiplied marketing by this until
## migration 15 brought it down to MEMO_NOW, its `mul` today (chapter 3's bonuses of this kind: at most +25%).
const MEMO_STREET := "units_10000"
const MEMO_WAS := 2.0
const MEMO_NOW := 1.25


## The handling schedule's projector annexes (blue $15,000, mini $25,000, gold $40,000) are gone:
## refunded and dropped. Refunds are paid past the coin limit (as Projector.migrate_mat), never lost
## at the cap. Blue is listed by MEMO: LAB PRIORITY now, whose stamp strikes it for hired hands (once
## here for a save that had it); without the memo blue comes off the paper again.
static func migrate_schedule(save: SaveGame) -> void:
	for id: String in RETIRED_ANNEXES:
		if save.tree_bought.erase(id):
			save.coins += RETIRED_ANNEXES[id]
	if save.stamped.has(HandSchedule.LAB_CARD):
		HandSchedule.strike_blue(save)
	else:
		save.hands_forbidden.erase("research")
		save.lab_hands_forbidden.erase("research")


## The golden hand clearances, once projector nodes, are desk cards: a save that bought one keeps it
## as stamped.
static func migrate_gold_hands(save: SaveGame) -> void:
	for id: String in [Associate.GOLD_SALE, Associate.GOLD_LAB]:
		if save.tree_bought.has(id):
			save.tree_bought.remove_at(save.tree_bought.find(id))
			if not save.stamped.has(id):
				save.stamped.append(id)


## Figures of unit types that no longer exist (the compliance officer) leave the army, the training
## queue and a war under way.
static func drop_retired_units(save: SaveGame) -> void:
	for counts: Dictionary in [save.army, save.war_pending]:
		for unit: String in counts.keys():
			if unit not in ARMY_UNITS:
				counts.erase(unit)
	save.army_training = save.army_training.filter(func(e: Dictionary) -> bool: return e.unit in ARMY_UNITS)


## Stock a loaded save holds, at most what storage can hold now (a save from a build with more room,
## or an edited one).
static func clamp_stock(stock: int, cap: int) -> int:
	return mini(stock, cap)


## An old save's one-off FARM HAND / TRACTOR (farm_bought "farm_hand", "tractor"; the ids stay there,
## unread) are now desk cards: each is stamped, with its worker.
static func migrate_farm(save: SaveGame) -> void:
	for old: Array in [["farm_hand", "seasonal_workforce"], ["tractor", "mechanisation"]]:
		if save.farm_bought.has(old[0]) and not save.stamped.has(old[1]):
			save.stamped.append(old[1])
			apply(old[1], save)


## The playtest log shows the acceptance meter's stamp raising marketing ×1.2 already (a save from
## the build that added it, before save.migration existed).
static func meter_logged(entries: Array[Dictionary]) -> bool:
	for i in range(1, entries.size()):
		if entries[i].kind == "card" and entries[i].id == "acceptance_meter":
			return entries[i].marketing > entries[i - 1].marketing * 1.15
	return false


## What stamping card `id` does to the save. Quality assurance, the projector, the ledger, the radio,
## the mini and research-unit cards and the research directives (performance_review aside) only need
## to be in `stamped`.
static func apply(id: String, save: SaveGame) -> void:
	match id:
		"price_slate":
			save.slate_unlocked = true
		"desk_space":
			save.desk_capacity += 1
		"mat_allowance":  # The mat to 3 (an old save's may hold more: its chain nodes count as bought).
			save.desk_capacity = maxi(save.desk_capacity, Projector.MAT_FIRST - 1)
			Projector.migrate_mat(save)
		"junior_associate":
			save.hands = maxi(save.hands, 1)
		"acceptance_meter":
			save.marketing *= 1.2
		"street_posters":
			save.marketing *= 1.5
		"performance_review":
			save.associate_interval *= 0.5
		"coin_collector":
			save.vacuums = maxi(save.vacuums, 1)
		"research_assistant":
			save.research_hands = maxi(save.research_hands, 1)
		"lab_priority":  # Hired hands leave blue alone; the handling schedule can clear it.
			HandSchedule.strike_blue(save)
		"family_farm":
			save.farm_sold = save.sold  # The shock comes Events.SHOCK_AFTER_FARM units from now at the latest.
		"seasonal_workforce":  # The first farm hand walks onto CH1.
			save.farm_hands = maxi(save.farm_hands, 1)
		"mechanisation":
			save.farm_tractors = maxi(save.farm_tractors, 1)
		"golden_cabbage":  # The overripe event comes Events.OVERRIPE_AFTER farm seconds from now.
			save.golden_at = save.farm_seconds
		"own_sales":  # Managerial work: the player's own sales pay 20% more (SaleWindow.own_factor).
			save.own_sale += 0.2
		"own_research":  # And their own flicks into the lab (QaBay.findings_for).
			save.own_lab += 0.2
		"condense":  # A plain cabbage off the chute holds 2 from stock (CabbageFeeder.condensed).
			save.condense = maxi(save.condense, 2)
		Projector.GRID_CARD:  # A plain condensed cabbage holds 2 more (6 to 8 after CONDENSE IV); it opens V (8 to 12).
			save.condense += 2
		"cash_holding":  # The purse holds five times as much (SaveGame.earn).
			save.coin_limit *= LIMIT_RAISE
		"archive_capacity":
			save.findings_limit *= LIMIT_RAISE
		"stars":  # The telescope is clamped to the window at once (Telescope.bought: its stamp, no form of its own).
			if not save.stamped.has(TELESCOPE_CARD):
				save.stamped.append(TELESCOPE_CARD)
		"print_numbers":  # The readouts print short sums, so the purse may hold more.
			save.coin_limit = roundi(save.coin_limit * NUMBERS_RAISE)
		"no_taxes":  # The street pays 19% more for the same cabbage, and the slate's price goes up with it.
			save.marketing *= TAX_FREE
			save.sale_price = mini(roundi(save.sale_price * TAX_FREE), PriceSlate.max_price(save.marketing))


## What card `card` (a CARDS entry) costs, {currency: amount}: its `price` in `currency` and its
## `also`, coins first, then Findings, then units (the order the card prints them). A card's `farms`
## stands before them all: farms the company must own, checked like a price (affords) but never
## taken (pay). With `save`, the family farm's bill holds its fee in Findings (farm_fee).
static func costs(card: Dictionary, save: SaveGame = null) -> Dictionary:
	var all: Dictionary = card.get("also", {}).duplicate()
	if card.get("price", 0) > 0:  # The reminder slip's NOTICE has none; HOME PORTFOLIO REVIEW only counts farms.
		all[card.get("currency", "coins")] = card.price
	if save != null and card.get("id") == FARM_CARD:
		all["findings"] = farm_fee(save)
	for owned: String in ["farms", "home_farms"]:
		if card.has(owned):
			all[owned] = card[owned]
	var out := {}
	for paid_in: String in ["farms", "home_farms", "coins", "findings", "stock"]:
		if all.has(paid_in):
			out[paid_in] = all[paid_in]
	return out


## The family farm's acquisition fee in Findings for `save` as it is now: half the bank, at least FARM_FEE_MIN.
static func farm_fee(save: SaveGame) -> int:
	return maxi(FARM_FEE_MIN, floori(save.findings * FARM_FEE_SHARE))


## What `card` on offer costs `save` now: its printed bill, the family farm's with its fee (costs).
static func bill_now(card: UpgradeCard, save: SaveGame) -> Dictionary:
	return costs(card_data(card.id), save) if card.id == FARM_CARD else card.costs


## The family farm card's fee, bottom left of its prices (UpgradeCard.show_share_wait `note`): just the
## share, "¶50% +" (the hover paper explains it: fee_note); "" for every other card.
static func fee_line(card: Dictionary, _save: SaveGame) -> String:
	return String(TranslationServer.translate(FARM_FEE_LINE)) if card.get("id") == FARM_CARD else ""


## The family farm's fee explained on its hover paper (PaperNote.set_card `note`): the rule and today's
## amount; "" for every other card.
static func fee_note(card: Dictionary, save: SaveGame) -> String:
	if card.get("id") != FARM_CARD:
		return ""
	return TranslationServer.translate(FARM_FEE_NOTE) % UpgradeCard.price_text(farm_fee(save), "findings")


## Whether the save covers every currency of `bill` (costs), units only from the store (spendable).
static func affords(save: SaveGame, bill: Dictionary, out := Vector2i.ZERO) -> bool:
	return bill.keys().all(func(paid_in: String) -> bool: return spendable(save, paid_in, out) >= bill[paid_in])


## What the save can pay in `currency`. In units only the ones still in the store: `out` of the
## stock are out of the chute (on the mat, in a hand, refused in the street) and can't pay. In
## "farms": the farms owned.
static func spendable(save: SaveGame, currency: String, out := Vector2i.ZERO) -> int:
	if currency == "farms":
		return save.farms_owned.size()
	if currency == "home_farms":
		return Events.home_farms(save)
	return save.get(currency) - (out.x if currency == "stock" else 0)


## Takes `price` in `currency` from the save. Paid in units, they come from the store (not the `out`
## ones, x of them, y golden), golden ones at GOLD_PAY_SHARE of their share of it (golden_paid): mostly
## plain, so gold is kept for the chute, but not all of it, or a store paid down card after card ends
## up mostly golden. "farms" are only needed, never taken.
static func pay(save: SaveGame, currency: String, price: int, out := Vector2i.ZERO) -> void:
	if currency in ["farms", "home_farms"]:
		return
	var gold := save.golden_stock - out.y
	var paid_gold := golden_paid(price, gold, save.stock - out.x) if currency == "stock" else 0
	save.set(currency, save.get(currency) - price)
	if currency == "stock":
		save.golden_stock = out.y + maxi(clamp_stock(gold - paid_gold, save.stock - out.x), 0)


## The golden ones among `price` cabbages paid from a store of `store` holding `golden`: GOLD_PAY_SHARE
## of their share, rounded (clamp_stock in pay takes more once the plain ones run out).
static func golden_paid(price: int, golden: int, store: int) -> int:
	return clampi(roundi(price * GOLD_PAY_SHARE * golden / maxf(store, 1.0)), 0, maxi(golden, 0))


## The stock units out of the chute among `cabbages`: x all of them, y the golden ones (see
## spendable); a condensed cabbage counts as the cabbages it holds (Cabbage.units).
static func units_out(cabbages: Array) -> Vector2i:
	var out := Vector2i.ZERO
	for cabbage: Cabbage in cabbages:
		if cabbage.in_stock():
			out += Vector2i(1, int(cabbage.golden)) * cabbage.units
	return out


## The handle's centre (press space) with the lever cranked `crank` of the way down.
static func handle_at(crank: float) -> Vector3:
	var angle := LEVER_REST - crank * LEVER_SWING
	return PIVOT + Vector3(0.0, sin(angle), cos(angle)) * HANDLE_REACH


## One more card on the spike: out of the mouse ray's way, and the spike now opens the approved list.
func _count_spiked(card: UpgradeCard) -> void:
	card.collision_layer = 0
	_spiked += 1
	$Spike/Hit/Interactable.enabled = true


## Only a card in the tray lifts and shows its full text; on the press, held or gone, neither.
## Picked up (`instant`), the text goes at once.
func _on_card_hover(card: UpgradeCard, on: bool, instant: bool) -> void:
	on = on and card != _on_press and _offered.has(card)
	card.lift(on)
	if on:
		var data := card_data(card.id)
		$Note/Center/Paper.set_card(data, share_wait(data, SaveManager.save), LateGame.gate_line(data, SaveManager.save),
				bill_now(card, SaveManager.save), fee_note(data, SaveManager.save))
	_fade_note(on, instant, card.get_node("Look/Paper"))


## The reminder slip hovered: its NOTICE on the same paper a form shows, the same way.
func _on_slip_hover(on: bool) -> void:
	if on:
		$Note/Center/Paper.set_card(NOTICE)
		$Hover.cue($Tray/Slip.global_position)  # The same rustle a form in the tray gives.
	_fade_note(on, false, _slip)


## The hovered paper lifts out of `sheet` (the 3D paper it shows) to mid-screen (`on`) or drops back
## onto it, or is gone at once (`instant`). Already up (moving from card to card), it stays mid-screen
## and the new text fades in in place.
func _fade_note(on: bool, instant: bool, sheet: MeshInstance3D) -> void:
	if _fading != null:
		_fading.kill()
	if instant:
		_note.modulate.a = 0.0
		return
	var size: Vector2 = _note_paper.get_combined_minimum_size()
	var rest := rest_rect(_note.size, size)
	var camera := get_viewport().get_camera_3d()
	var on_card := Transform2D.IDENTITY  # No camera (a test): it only fades.
	if camera != null:
		on_card = quad_fit(rest, screen_quad(camera, sheet.global_transform, (sheet.mesh as PlaneMesh).size))
	var from := _note_layer.transform
	var alpha := _note.modulate.a
	_fading = create_tween().set_parallel()
	if on and alpha > 0.0:
		_note.modulate.a = minf(alpha, NOTE_SWAP_DIP)
		_fading.tween_method(_pose_note.bind(from, Transform2D.IDENTITY), 0.0, 1.0, NOTE_FADE)
		_fading.tween_property(_note, "modulate:a", 1.0, NOTE_FADE)
	elif on:
		_pose_note(0.0, on_card, on_card)  # On the card from this frame, not the next.
		_fading.tween_method(_pose_note.bind(on_card, Transform2D.IDENTITY), 0.0, 1.0, NOTE_GROW).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fading.tween_property(_note, "modulate:a", 1.0, NOTE_FADE)
	else:
		_fading.tween_method(_pose_note.bind(from, on_card), 0.0, 1.0, NOTE_SHRINK).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_fading.tween_property(_note, "modulate:a", 0.0, NOTE_SHRINK).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func _pose_note(p: float, from: Transform2D, to: Transform2D) -> void:
	_note_layer.transform = lerp_transform(from, to, p)


## Where the hovered paper rests: `size` centred on a `screen` that size (as Note/Center lays it out).
static func rest_rect(screen: Vector2, size: Vector2) -> Rect2:
	return Rect2(((screen - size) * 0.5).floor(), size)


## The corners of a `size` plane (PlaneMesh, lying in its XZ) at `xform` on screen: far left, far right,
## near right, near left (the paper's top left, top right, bottom right, bottom left).
static func screen_quad(camera: Camera3D, xform: Transform3D, size: Vector2) -> PackedVector2Array:
	var half := size * 0.5
	var out := PackedVector2Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(camera.unproject_position(xform * Vector3(half.x * corner.x, 0.0, half.y * corner.y)))
	return out


## The 2D transform that lays `rest` over `quad` (screen_quad's corner order): centre on centre, each
## side along the quad's mean side, so a card seen at an angle comes out slightly skewed.
static func quad_fit(rest: Rect2, quad: PackedVector2Array) -> Transform2D:
	var x := ((quad[1] - quad[0]) + (quad[2] - quad[3])) * 0.5 / rest.size.x
	var y := ((quad[3] - quad[0]) + (quad[2] - quad[1])) * 0.5 / rest.size.y
	var centre := (quad[0] + quad[1] + quad[2] + quad[3]) * 0.25
	var fit := Transform2D(x, y, Vector2.ZERO)
	fit.origin = centre - fit.basis_xform(rest.get_center())
	return fit


## Straight-line blend of two 2D transforms, column by column (no turning: the paper never spins).
static func lerp_transform(a: Transform2D, b: Transform2D, p: float) -> Transform2D:
	return Transform2D(a.x.lerp(b.x, p), a.y.lerp(b.y, p), a.origin.lerp(b.origin, p))


## The spike clicked: every approved card, newest on top, as paper on a grey shade.
func _open_approved() -> void:
	for paper in _papers.get_children():
		paper.free()
	for id: String in approved_newest_first(SaveManager.save):
		var paper: PaperNote = PAPER_NOTE.instantiate()
		_papers.add_child(paper)
		paper.set_card(card_data(id))
	$Approved.visible = true
	UiFeel.panel_in($Approved/Shade)
	_deal_papers.call_deferred()  # Once the list has laid them out.
	$Pickup.cue(_spike.global_position)  # The papers lifted off the spike.


## The list's first STAGGERED papers come in one by one, like a sheaf lifted off the spike.
func _deal_papers() -> void:
	var papers := _papers.get_children()
	for i in mini(papers.size(), STAGGERED):
		var paper := papers[i] as Control
		var rest := paper.position
		paper.modulate.a = 0.0
		paper.position.y = rest.y + PAPER_RISE
		var tween := paper.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(paper, "modulate:a", 1.0, UiFeel.PANEL_IN).set_delay(STAGGER * i)
		tween.tween_property(paper, "position:y", rest.y, UiFeel.PANEL_IN).set_delay(STAGGER * i)


## The approved list closes: it slides out and the papers drop softly back onto the spike.
func _close_approved() -> void:
	if UiFeel.panel_out($Approved/Shade, $Approved.hide):
		$Land.cue(_spike.global_position)


## The stamped cards that still exist, the last stamped first.
static func approved_newest_first(save: SaveGame) -> Array:
	var ids := Array(save.stamped).filter(func(id: String) -> bool: return not card_data(id).is_empty())
	ids.reverse()
	return ids


## A click on the shade outside the papers closes the list (the shade keeps it from the desk).
func _on_shade_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	var list: Control = $Approved/Shade/List
	if not list.get_global_rect().intersection(_papers.get_global_rect()).has_point(list.get_global_mouse_position()):
		_close_approved()


## Card `card` has come down on the spike: it is the new top, the old top is freed into the stack.
func _land(card: UpgradeCard) -> void:
	if _top != null:
		_top.queue_free()
	_top = card
	_stack.mesh = stack_mesh(sheets_under(_spiked))
	_stack.position = Vector3.ZERO


## A newly approved card has come down on the spike: it lands, and the pile hops and settles so the
## eye finds it. The first card a save ever files also posts SPIKE_MEMO, saying what the spike is
## (once: a loaded save's top card lands through _land alone).
func _file(card: UpgradeCard) -> void:
	_land(card)
	if _riffling != null:
		_riffling.kill()
	var rest := _spike_spot(sheets_under(_spiked)).y
	_riffling = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_riffling.tween_property(_stack, "position:y", STACK_LIFT, HOP_TIME * 0.4)
	_riffling.tween_property(card, "position:y", rest + RIFFLE_LIFT * 0.5, HOP_TIME * 0.4)
	_riffling.chain().tween_property(_stack, "position:y", 0.0, HOP_TIME * 0.6).set_trans(Tween.TRANS_BOUNCE)
	_riffling.tween_property(card, "position:y", rest, HOP_TIME * 0.6).set_trans(Tween.TRANS_BOUNCE)
	if memo != null and first_filed(SaveManager.save):
		memo.post(SPIKE_MEMO)


## Whether `save` has just approved its very first card (the one now landing on the spike).
static func first_filed(save: SaveGame) -> bool:
	return approved_newest_first(save).size() == 1


## How many stack sheets lie under the top paper of a pile of `papers`.
static func sheets_under(papers: int) -> int:
	if papers <= 1:
		return 0
	for size in STACK_SIZES:
		if papers - 1 <= size.x:
			return size.y
	return 0


## `sheets` thin paper sheets, each turned a little, merged into one mesh (null for none).
static func stack_mesh(sheets: int) -> Mesh:
	if sheets == 0:
		return null
	if not _stacks.has(sheets):
		var box := BoxMesh.new()
		box.size = Vector3(UpgradeCard.SIZE.x, SPIKE_STEP * 0.8, UpgradeCard.SIZE.y)
		var rng := RandomNumberGenerator.new()
		rng.seed = sheets
		var st := SurfaceTool.new()
		for i in sheets:
			var at := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3.UP * (0.045 + i * SPIKE_STEP))
			st.append_from(box, 0, at)
		_stacks[sheets] = st.commit()
	return _stacks[sheets]


## Hovered, the top paper rides up the spike and tips, and the stack under it lifts a touch, so the
## pile reads as clickable; unhovered they settle back down, without overshoot (it would sink them
## into the spike base and the paper below).
func _riffle(on: bool) -> void:
	if _riffling != null:
		_riffling.kill()
	_riffling = create_tween().set_parallel().set_trans(Tween.TRANS_BACK if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_riffling.tween_property(_stack, "position:y", STACK_LIFT if on else 0.0, RIFFLE_TIME)
	if _top != null:
		var rest := _spike_spot(sheets_under(_spiked)).y
		_riffling.tween_property(_top, "position:y", rest + RIFFLE_LIFT if on else rest, RIFFLE_TIME)
		_riffling.tween_property(_top, "rotation:x", RIFFLE_TIP if on else 0.0, RIFFLE_TIME)
	if on:
		$Hover.cue(_spike.global_position)


func _spike_spot(index: int) -> Vector3:
	return _spike.position + Vector3(0.0, 0.045 + index * SPIKE_STEP, 0.0)


func _slot(index: int) -> Vector3:
	return _tray_rest + SLOTS[index]


func _pad() -> Vector3:
	return _press.transform * PAD


## A full tray when the finale's papers push in (pushes_in): the last card not on the press sinks
## out, so the pushed card is dealt in its place (it comes back once a slot is free). Never the card
## in the player's hand. `short_only` (starved): only a card still short of its farms.
func _make_room(short_only := false) -> void:
	if _offered.size() < OFFERED:
		return
	for i in range(_offered.size() - 1, -1, -1):
		var card := _offered[i]
		if card != _on_press and not card._held and (not short_only or farms_short(card_data(card.id), SaveManager.save)):
			_offered.remove_at(i)
			_record_offered()
			card.fly_to(Vector3(0, -10, 0), false).finished.connect(card.queue_free)
			return


## Keeps save.offered (what the projector's form locks read) equal to the tray.
func _record_offered() -> void:
	SaveManager.save.offered = PackedStringArray(_offered.map(func(card: UpgradeCard) -> String: return card.id))


## Every card on offer prints what it still waits for (share_wait) and its count line, ticked once met.
func _show_share_waits(save: SaveGame) -> void:
	for card in _offered:
		card.show_share_wait(share_wait(card_data(card.id), save), LateGame.gate_line(card_data(card.id), save), fee_line(card_data(card.id), save))


## Fills the free slots from the queue (new cards sail in one after another) and moves the cards
## still on offer up to theirs. `animate` false lays them straight down (loading a save).
func _deal(animate := true) -> void:
	var dealt := 0
	# Cards on offer stay; the free slots take the next open ones, the ones the farms allow first
	# (deal_order; never more than OFFERED: an opened card earlier in the queue than one on offer waits
	# for a slot).
	for id in deal_order(SaveManager.save):
		if _offered.size() >= OFFERED:
			break
		if _offered.any(func(other: UpgradeCard) -> bool: return other.id == id):
			continue
		var card := UpgradeCard.create(card_data(id))
		add_child(card)
		card.dropped.connect(_on_dropped)
		card.hover_changed.connect(_on_card_hover)
		_offered.append(card)
		var slot := _slot(_offered.size() - 1)
		if not animate:
			card.position = slot
			continue
		card.position = Vector3(0, -10, 0)
		get_tree().create_timer(DEAL_STAGGER * dealt).timeout.connect(card.deal_to.bind(slot))
		dealt += 1
	_record_offered()
	_show_share_waits(SaveManager.save)
	for i in _offered.size():
		var card := _offered[i]
		if card != _on_press and card.position.y > -1.0 and not card.position.is_equal_approx(_slot(i)):
			card.fly_to(_slot(i))


func _on_dropped(card: UpgradeCard) -> void:
	_dropped = card
	_dropped_at = Time.get_ticks_msec() / 1000.0
	var pad := _pad()
	var near := Vector2(card.position.x - pad.x, card.position.z - pad.z).length() < PRESS_REACH
	if near and _crank < CLEAR and _leaving == null:
		if _on_press != null and _on_press != card:
			_on_press.fly_to(_slot(_offered.find(_on_press)))
		_on_press = card
		card.press_to(pad, _press.rotation.y)
	else:
		if _on_press == card:
			_on_press = null
		card.fly_to(_slot(_offered.find(card)))
	if _hinting:
		_hint(SaveManager.save)


func _grab_lever() -> void:
	if _springing != null:
		_springing.kill()
	_cranking = true
	$Lever.cue(_press.global_position)


func _let_go_lever() -> void:
	_cranking = false
	_bottomed = false
	if _crank > CLEAR:
		$Return.cue(_press.global_position)
	_springing = create_tween()
	_springing.tween_property(self, "_crank", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# The last frame of the spring lands after _process stopped posing it.
	_springing.tween_callback(_pose_press)


## Where the mouse is along the handle's swing, 0 (rest) to 1 (fully down), read off the vertical
## plane the handle swings in, so the handle stays under the hand.
func _crank_under_mouse() -> float:
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var plane := Plane(_press.global_basis.z, _press.to_global(handle_at(0.0)))
	var hit: Variant = plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return _crank
	var y: float = (hit as Vector3).y - _press.global_position.y
	return clampf(inverse_lerp(handle_at(0.0).y, handle_at(1.0).y, y), 0.0, 1.0)


## The head is down: a card on the pad gets stamped if the tally can pay, else a dry thud.
func _bottom_out() -> void:
	$Press/Puff.restart()
	var save := SaveManager.save
	var card := _on_press
	var out := units_out(get_tree().get_nodes_in_group(&"cabbages"))
	var bill := bill_now(card, save) if card != null else {}  # Taken before paying: the farm's fee is a share of the bank.
	if card == null or not affords(save, bill, out) or not share_reached(card_data(card.id), save):
		$Denied.cue(_pad())
		if card != null:
			card.blink()
			_show_shortfalls(shortfalls(card_data(card.id), bill, save, out))
		return
	for paid_in: String in bill:  # All or nothing: affords covered every currency.
		pay(save, paid_in, bill[paid_in], out)
	save.stamped.append(card.id)
	apply(card.id, save)
	for paid_in: String in bill:  # One log line per currency (SaveGame.LOG_COLUMNS: one price each).
		if paid_in not in ["farms", "home_farms"]:  # A requirement, not a payment.
			SaveManager.log_event("card", card.id, bill[paid_in], paid_in)
	$Stamp.cue(_pad())
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_method(&"shake"):  # The only camera shake on the desk (FramedCamera).
		camera.call(&"shake", STAMP_SHAKE)
	_show_shortfalls([])
	card.stamp()
	$Press/Ink.restart()
	$Press/Burst.restart()  # The success's own ring of dust; Puff alone is the refused thud's.
	_ring()
	_on_press = null
	_offered.erase(card)
	_record_offered()
	_leaving = card
	if _hinting:
		_hint(save)  # The first stamp ever: the hint is gone for good.
	var squash := create_tween()
	squash.tween_property($Press/Model, "scale", Vector3(1.04, 0.94, 1.04), 0.05)
	squash.tween_property($Press/Model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## What `card` (a CARDS entry) on the pad is short of in `save`, one entry per missing thing, as the
## shortfall tags print it (ShortfallTag.say): {paid_in, amount} for each item of `bill` (costs) the
## save can't cover, amount being what is missing (units only from the store, `out` aside: spendable),
## then {paid_in = "wait", text} while it still waits on its gate (share_reached, share_wait).
static func shortfalls(card: Dictionary, bill: Dictionary, save: SaveGame, out := Vector2i.ZERO) -> Array[Dictionary]:
	var short: Array[Dictionary] = []
	for paid_in: String in bill:
		var missing: int = bill[paid_in] - spendable(save, paid_in, out)
		if missing > 0:
			short.append({paid_in = paid_in, amount = missing})
	if not share_reached(card, save):
		short.append({paid_in = "wait", text = share_wait(card, save)})
	return short


## A refused stamp's tags, one per entry of `short` (shortfalls), stacked beside the pad on screen and
## popping in TAG_STAGGER apart; any still up are replaced, never stacked. [] clears them.
func _show_shortfalls(short: Array[Dictionary]) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null and not short.is_empty():
		($Shortfall/At as Control).position = camera.unproject_position(to_global(_pad())) + Vector2.LEFT * TAG_LEFT
	var tags := $Shortfall/At/Tags.get_children()
	for i in tags.size():
		var tag := tags[i] as ShortfallTag
		if i < short.size():
			tag.say(short[i], TAG_STAGGER * i)
		else:
			tag.clear()


## Esc closes the approved list, in _input so it gets Esc before the in-game menu (as the ledger does).
## Debug builds only: double-clicking a card on offer stamps it for free (the first click drops it, so
## the second lands while it flies back: any double click right after a drop counts).
func _input(event: InputEvent) -> void:
	if $Approved.visible and event.is_action_pressed("ui_cancel"):
		_close_approved()
		get_viewport().set_input_as_handled()
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or not click.double_click or _dropped not in _offered:
		return
	if debug_free(OS.is_debug_build(), Time.get_ticks_msec() / 1000.0 - _dropped_at):
		_stamp_free(_dropped)


## Whether a double click `since_drop` seconds after a card was dropped stamps it free (`debug` build only).
static func debug_free(debug: bool, since_drop: float) -> bool:
	return debug and since_drop <= DEBUG_DOUBLE


func _stamp_free(card: UpgradeCard) -> void:
	var save := SaveManager.save
	save.stamped.append(card.id)
	apply(card.id, save)
	if _on_press == card:
		_on_press = null
	_offered.erase(card)
	_record_offered()
	_dropped = null
	card.stamp(false)
	$Stamp.cue(card.position)
	card.spike_to(_spike_spot(sheets_under(_spiked + 1)), randf_range(-0.5, 0.5)).finished.connect(_file.bind(card))
	_count_spiked(card)
	_deal()
	if _hinting:
		_hint(save)
	print("debug: stamped %s free" % card.id)


## A thin ring of stamp ink shoved out flat across the pad from under the head, gone by RING_TIME.
## The returned tween is the ring's whole life (it ends hidden).
func _ring() -> Tween:
	var ring: MeshInstance3D = $Press/Ring
	var ink := ring.material_override as StandardMaterial3D
	ring.visible = true
	ring.scale = Vector3(0.6, 0.3, 0.6)
	ink.albedo_color.a = 0.95
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "scale", Vector3(1.7, 0.3, 1.7), RING_TIME)
	tween.tween_property(ink, "albedo_color:a", 0.0, RING_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.hide)
	return tween


func _pose_press() -> void:
	_skeleton.set_bone_pose_position(_head, _skeleton.get_bone_rest(_head).origin + Vector3.DOWN * HEAD_DROP * clampf(_crank, 0.0, 1.0))
	_skeleton.set_bone_pose_rotation(_lever, Quaternion(Vector3.RIGHT, LEVER_SWING * _crank)
			* _skeleton.get_bone_rest(_lever).basis.get_rotation_quaternion())
	$Press/Handle.position = handle_at(_crank)


func _drop_tray() -> void:
	_tray.visible = true
	_tray.position = _tray_rest + Vector3.UP * DROP_HEIGHT
	var tween := create_tween()
	tween.tween_property(_tray, "position", _tray_rest, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		$Tray/Dust.restart()
		$Thud.cue(_tray.global_position)
		_deal())
	tween.tween_property($Tray/Model, "scale", Vector3(1.06, 0.7, 1.06), 0.06)
	tween.tween_property($Tray/Model, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
