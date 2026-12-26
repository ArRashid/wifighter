class_name FighterLooks
extends RefCounted
## What the picture has to know about each fighter. A new one needs a row here, clips in
## tools/blender/moves and, if he uses things nobody else has, their shapes in FighterProps.

## moves: clip of each special move and the Super.
## finisher: his clip while he ends the match with style. loser: what the other does meanwhile, with the
##     tick it begins: `fall` for good, or a clip that repeats.
## close: ticks of the finisher in which the camera goes to his face.
## things: see FighterProps._build. long: things as long as a stick, by the clip they are used in; &"" is always.
## smiles: moves he makes with a smile. lunge: how much further than the arms of Modi Ji his basic blows
##     reach in the rules, in millimetres.
## colors: main, second colour of two of the same, and skin; for stand-ins and the Puppet.
const ROWS: Dictionary[StringName, Dictionary] = {
	Fighters.MODI: {
		moves = {
			Move.Id.SPECIAL: &"mic_drop", Move.Id.SPECIAL_FORWARD: &"jhappi",
			Move.Id.SPECIAL_DOWN: &"chest", Move.Id.SUPER: &"landing_down",
			Move.Id.SPECIAL_BACK: &"godi_media", Move.Id.SPECIAL_CROWD: &"bhakt",
		},
		finisher = &"talk", loser = &"sorry", loser_tick = 90,
		things = [&"mic", &"plane", &"snap", &"aura", &"hug", &"crowds"], long = {}, smiles = [Move.Id.SPECIAL_FORWARD],
		colors = [Color("e8752a"), Color("2f8f63"), Color("c98a5a")],
	},
	Fighters.GANDHI: {
		moves = {
			Move.Id.SPECIAL: &"salt", Move.Id.SPECIAL_FORWARD: &"lathi",
			Move.Id.SPECIAL_DOWN: &"charkha", Move.Id.SUPER: &"dandi",
		},
		finisher = &"pray", loser = &"sorry", loser_tick = 90,
		things = [&"wheel", &"trail"], long = {&"": &"stick"}, smiles = [],
		colors = [Color("e9e2d0"), Color("9db9d8"), Color("a56a42")],
	},
	Fighters.RAHUL: {
		moves = {
			Move.Id.SPECIAL: &"aloo", Move.Id.SPECIAL_FORWARD: &"dash",
			Move.Id.SPECIAL_DOWN: &"escape_up", Move.Id.SUPER: &"machine",
		},
		finisher = &"wink", loser = &"fall", loser_tick = 140, close = [48, 94],
		things = [&"potato", &"flames", &"machine", &"glint"], long = {}, smiles = [Move.Id.SUPER], lunge = 50.0,
		colors = [Color("f1f1ee"), Color("26386b"), Color("d9a57c")],
	},
	Fighters.KEJRIWAL: {
		moves = {
			Move.Id.SPECIAL: &"cough", Move.Id.SPECIAL_FORWARD: &"jhaadu",
			Move.Id.SPECIAL_DOWN: &"dharna", Move.Id.SUPER: &"bijli",
		},
		finisher = &"sab_mile", loser = &"sorry", loser_tick = 200,
		things = [&"breath", &"power_switch", &"trail"], long = {&"jhaadu": &"broom", &"dharna": &"placard"}, smiles = [Move.Id.SUPER], lunge = 70.0,
		colors = [Color("7f9dbd"), Color("2c55a0"), Color("bd8559")],
	},
	Fighters.MAMATA: {
		moves = {
			Move.Id.SPECIAL: &"penalty", Move.Id.SPECIAL_FORWARD: &"scooty",
			Move.Id.SPECIAL_DOWN: &"cholbe_na", Move.Id.SUPER: &"khela",
		},
		finisher = &"hamba", loser = &"fall", loser_tick = 170,
		things = [&"ball", &"scooty", &"air", &"whistle"], long = {}, smiles = [Move.Id.SPECIAL_FORWARD], lunge = 40.0,
		colors = [Color("f4f4f0"), Color("7fb59a"), Color("c08a5e")],
	},
}
## Clips that leave the floor or sit on it: first and last frame, and how he is put on the floor then.
const FLOORS: Dictionary[StringName, Array] = {
	&"pray": [0, INF, FighterModel.Floor.SEAT],
	&"dharna": [7, 24, FighterModel.Floor.SEAT],
	&"escape_up": [5, 33, FighterModel.Floor.AIR],
	&"scooty": [4, 38, FighterModel.Floor.AIR],
	&"scooty_hit": [0, 21, FighterModel.Floor.AIR],
}
## Clips that run while the rules move him, in millimetres a tick; see tools/blender/moves.
const RUNS: Dictionary[StringName, float] = {&"jhappi": 95.0, &"dash": 92.0}
## Shown from the first touch on, instead of running through the other.
const STOPPED: Dictionary[StringName, StringName] = {&"dash": &"dash_hit", &"scooty": &"scooty_hit"}
## Swings that sweep the floor: how far before him the dust flies up, in metres, from the first frame that hits.
const SWEEPS: Dictionary[StringName, float] = {&"lathi": 1.10, &"jhaadu": 0.95}
## Frame of `hamba` with the last shout; the other falls soon after, see loser_tick.
const SHOUT: float = 154.0
## Eyes, mouth and so on during a clip: [first frame, last frame, shape, how much]. The first row that
## names a shape at this moment counts; a cough opens the mouth and shuts the eyes.
const FACES: Dictionary[StringName, Array] = {
	&"win_modi": [[0, INF, &"smile", 1.0], [0, INF, &"mouth_open", 0.15]],
	&"win_gandhi": [[0, INF, &"smile", 1.0], [0, INF, &"mouth_open", 0.15]],
	&"pray": [[0, INF, &"smile", 0.35], [0, INF, &"blink", 0.95]],
	&"wink": [[60, 88, &"wink", 1.0], [100, 206, &"mouth_open", 0.35], [52, 92, &"smile", 0.35], [20, INF, &"smile", 1.0]],
	&"win_rahul": [[45, 66, &"wink", 1.0], [72, 144, &"mouth_open", 0.3], [38, 70, &"smile", 0.35], [0, INF, &"smile", 1.0]],
	&"intro_rahul": [[0, 60, &"smile", 0.6], [0, 60, &"mouth_open", 0.15]],
	&"cough": [[18, 24, &"mouth_open", 1.0], [18, 25, &"blink", 0.9], [18, 25, &"pain", 0.6], [30, 33, &"mouth_open", 0.7], [29, 34, &"blink", 0.8], [6, 16, &"mouth_open", 0.45]],
	&"bijli": [[18, 32, &"smile", 0.9], [33, 50, &"angry", 1.0], [33, 50, &"pain", 0.3], [56, 90, &"mouth_open", 0.8], [51, INF, &"smile", 1.0]],
	&"machine": [[58, 90, &"mouth_open", 0.6], [0, INF, &"smile", 1.0]],
	&"dharna": [[9, 13, &"mouth_open", 0.7], [17, 21, &"mouth_open", 0.7], [27, 38, &"mouth_open", 0.9], [0, INF, &"angry", 0.7]],
	&"sab_mile": [[174, 180, &"mouth_open", 1.0], [185, 191, &"mouth_open", 1.0], [196, 202, &"mouth_open", 1.0], [172, 204, &"blink", 0.85], [172, 204, &"pain", 0.4],
		[82, 160, &"angry", 0.4], [215, INF, &"smile", 0.5]],
	&"godi_media": [[15, 30, &"mouth_open", 0.8], [0, INF, &"smile", 0.7]],
	&"bhakt": [[14, 50, &"blink", 0.75], [54, 84, &"mouth_open", 0.7], [0, INF, &"smile", 1.0]],
	&"penalty": [[11, 22, &"mouth_open", 0.6], [8, 24, &"angry", 0.8], [25, INF, &"smile", 0.7]],
	&"scooty": [[8, 32, &"mouth_open", 0.55], [0, INF, &"smile", 1.0]],
	&"scooty_hit": [[0, 9, &"mouth_open", 0.9], [0, 9, &"blink", 0.7], [10, INF, &"smile", 0.8]],
	&"cholbe_na": [[2, 6, &"mouth_open", 0.7], [14, 28, &"mouth_open", 1.0], [0, 32, &"angry", 1.0]],
	&"khela": [[6, 24, &"mouth_open", 0.15], [62, 86, &"mouth_open", 0.9], [40, 70, &"angry", 0.8], [26, 39, &"smile", 0.8], [84, INF, &"smile", 1.0]],
	&"hamba": [[32, 40, &"mouth_open", 0.6], [50, 57, &"mouth_open", 0.9], [65, 72, &"mouth_open", 0.9], [80, 87, &"mouth_open", 0.9], [95, 102, &"mouth_open", 0.9], [112, 146, &"mouth_open", 0.5],
		[153, 172, &"mouth_open", 1.0], [50, 150, &"smile", 0.5], [172, INF, &"smile", 1.0]],
	&"win_mamata": [[116, 136, &"mouth_open", 0.7], [24, INF, &"smile", 0.9]],
	&"intro_mamata": [[62, 76, &"mouth_open", 0.5], [58, 80, &"angry", 0.5]],
	&"win_kejriwal": [[86, 92, &"mouth_open", 1.0], [97, 103, &"mouth_open", 1.0], [108, 114, &"mouth_open", 1.0], [84, 118, &"blink", 0.85], [84, 118, &"pain", 0.35],
		[0, 83, &"smile", 1.0], [120, INF, &"smile", 1.0]],
}


static func of(id: StringName) -> Dictionary:
	return ROWS.get(id, ROWS[Fighters.MODI])


## Frames the world stood still at the start of a Super, added to the ticks of the move.
static func super_tick(sim: FightSim, i: int) -> float:
	var tick: int = sim.fighters[i].tick
	return float(tick + FightSim.SUPER_STOP - (sim.freeze if tick <= 1 else 0))
