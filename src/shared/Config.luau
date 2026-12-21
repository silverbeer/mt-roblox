-- Every number that changes how the game feels. Distances are in studs
-- (a Roblox avatar is about 5 tall); speeds are studs per second.
-- After changing anything here, run `luau tests/run.luau`.
return {
	Round = { Seconds = 60, NextBallDelay = 0.25 },

	Swipe = {
		-- Swipe speed in screen-sizes per second (screen-size = the shorter side).
		SlowSpeed = 0.4, -- at or below this: minimum power
		FastSpeed = 3.4, -- at or above this: maximum power
		MinLength = 0.08, -- shorter swipes are ignored
		MaxSeconds = 1.0, -- slower swipes are ignored
		-- Bend = how far the swipe bows out, as a fraction of its length.
		BendDeadzone = 0.04, -- wobble below this is a straight shot
		BendFull = 0.30, -- this much bend is maximum curl
	},

	Kick = {
		MinSpeed = 60,
		MaxSpeed = 150,
		LoftDegrees = 16, -- launch angle; power decides the height at the goal
		Gravity = 60, -- higher = heavier ball
		MaxCurl = 160, -- sideways pull at full bend; higher = bendier
		-- 1 = a curled ball always comes back to where the swipe pointed.
		-- Below 1 it swings past, so heavy curl must be aimed off.
		CurlReturn = 0.92,
		AimGain = 1, -- 1 = ball goes where the swipe points on screen
		RollDrag = 120, -- how fast a ball on the ground slows down
	},

	Ball = { Radius = 1 },
	Goal = { Distance = 70, Width = 28, Height = 10, Depth = 7, PostRadius = 0.4 },
	Wall = { Distance = 26, Width = 9, Height = 8.5, Defenders = 4 },
	-- Smaller FieldOfView = bigger goal. Aim follows the camera automatically.
	Camera = { Back = 14, Up = 7, PitchDegrees = 6, FieldOfView = 46 },

	-- X: right of goal centre. Y: height.
	Targets = {
		{ Name = "TOP CORNER", X = -11, Y = 7.5, Radius = 1.8, Points = 50, Top = true },
		{ Name = "TOP CORNER", X = 11, Y = 7.5, Radius = 1.8, Points = 50, Top = true },
		{ Name = "BOTTOM CORNER", X = -11, Y = 2.4, Radius = 1.8, Points = 25, Top = false },
		{ Name = "BOTTOM CORNER", X = 11, Y = 2.4, Radius = 1.8, Points = 25, Top = false },
		{ Name = "CENTRE", X = 0, Y = 5, Radius = 1.8, Points = 10, Top = false },
	},
	PlainGoalPoints = 5,

	-- AimAssist: 0 = none, 1 = snaps sideways onto a target. Never helps power.
	Modes = {
		open = { Label = "Open goal", Wall = false, AimAssist = 0.25 },
		wall = { Label = "The wall", Wall = true, AimAssist = 0 },
	},
	AimAssistRange = 3, -- only helps shots within this many studs of a target

	Effects = { SlowMotionRate = 0.35, SlowMotionSeconds = 0.18 },
	-- Placeholder sounds that ship with Roblox.
	Sounds = {
		Kick = "rbxasset://sounds/snap.mp3",
		Target = "rbxasset://sounds/electronicpingshort.wav",
		Goal = "rbxasset://sounds/bass.wav",
	},
}
