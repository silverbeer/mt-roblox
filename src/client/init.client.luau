-- Runs the round: reads swipes, plays back shots, keeps score.
-- Scores live on this device only. Before any score is saved or shared, the
-- server must replay the swipe through Flight.simulate and score it itself.
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Flight = require(Shared:WaitForChild("Flight"))
local Swipe = require(Shared:WaitForChild("Swipe"))
local Hud = require(script:WaitForChild("Hud"))
local World = require(script:WaitForChild("World"))

local GOLD = Color3.fromRGB(255, 206, 70)
local GREEN = Color3.fromRGB(120, 230, 130)
local RED = Color3.fromRGB(255, 130, 110)
local WHITE = Color3.new(1, 1, 1)
local DOT_EVERY = 0.03 -- seconds of flight between trail dots

local MISSES = {
	wall = { "INTO THE WALL", "Bend it more" },
	post = { "OFF THE WOODWORK", "So close" },
	over = { "OVER THE BAR", "Less power" },
	wide = { "WIDE", "Check your aim and curl" },
	short = { "TOO SOFT", "More power" },
}

local world = World.build(Config)
local dots = Instance.new("Folder")
dots.Name = "ShotPath"
dots.Parent = workspace

local mode, playing = "open", false
local timeLeft, score = 0, 0
local best = { open = 0, wall = 0 }
local shots = {}
local restingBall = nil
local nextBallIn = 0
local samples, swipeInput = nil, nil
local hud

local function sound(id, speed)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

local function flash(instance, goalProperties)
	TweenService:Create(
		instance,
		TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
		goalProperties
	):Play()
end

local function start(name)
	if playing then
		return
	end
	mode, playing = name, true
	timeLeft, score, nextBallIn = Config.Round.Seconds, 0, 0
	world.wall.Parent = if Config.Modes[name].Wall then world.folder else nil
	dots:ClearAllChildren()
	hud.hideMenu()
	hud.setScore(0, best[name])
	hud.say(Config.Modes[name].Label, WHITE, "")
end

local function finish()
	playing = false
	samples, swipeInput = nil, nil
	local isBest = score > best[mode]
	best[mode] = math.max(best[mode], score)
	hud.setScore(score, best[mode])
	hud.showMenu(string.format("%s\nYou scored %d", if isBest then "NEW BEST!" else "Time!", score))
end

local function announce(shot)
	local result = shot.result
	local detail =
		string.format("Power %d%%   Curl %d%%", shot.power * 100, math.abs(shot.bend) * 100)
	if result.outcome ~= "goal" then
		local miss = MISSES[result.outcome]
		hud.say(miss[1], RED, miss[2] .. "   |   " .. detail)
		return
	end

	score += result.score
	hud.setScore(score, best[mode])
	for _, net in world.net do
		flash(net, { Transparency = 0.3 })
	end
	if result.target then
		local target = Config.Targets[result.target]
		local disc = world.targets[result.target]
		flash(disc, { Transparency = 0, Size = disc:GetAttribute("FullSize") * 1.4 })
		sound(Config.Sounds.Target, if target.Top then 1.3 else 1)
		hud.say(target.Name .. "  +" .. result.score, if target.Top then GOLD else GREEN, detail)
	else
		sound(Config.Sounds.Goal)
		hud.say("GOAL  +" .. result.score, GREEN, detail)
	end
end

local function shoot(reading)
	local result = Flight.simulate(Config, Flight.plan(Config, reading, mode), mode)
	local ball = restingBall
	restingBall = nil
	World.addTrail(Config, ball)
	dots:ClearAllChildren()
	sound(Config.Sounds.Kick, 0.8 + reading.power * 0.4)
	table.insert(shots, {
		ball = ball,
		result = result,
		power = reading.power,
		bend = reading.bend,
		time = 0,
		nextDot = 0,
		spin = CFrame.new(),
		done = false,
	})
end

local function updateShot(shot, dt)
	local result = shot.result
	local target = result.target and Config.Targets[result.target]
	local untilHit = result.outcomeTime - shot.time
	if target and target.Top and untilHit > 0 and untilHit < Config.Effects.SlowMotionSeconds then
		dt *= Config.Effects.SlowMotionRate
	end
	shot.time += dt

	local p = Flight.at(result, shot.time)
	-- Rolls forward, and spins sideways when curled.
	shot.spin = CFrame.Angles(-12 * dt, -shot.bend * 25 * dt, 0) * shot.spin
	World.placeBall(shot.ball, CFrame.new(World.toWorld(p.x, p.y, p.z)) * shot.spin)

	while shot.nextDot <= math.min(shot.time, result.outcomeTime) do
		local d = Flight.at(result, shot.nextDot)
		-- Only the newest shot leaves dots.
		if shot == shots[#shots] then
			World.dot(dots, World.toWorld(d.x, d.y, d.z), if result.score > 0 then GREEN else RED)
		end
		shot.nextDot += DOT_EVERY
	end

	if not shot.done and shot.time >= result.outcomeTime then
		shot.done = true
		nextBallIn = Config.Round.NextBallDelay
		announce(shot)
	end
end

for _, disc in world.targets do
	disc:SetAttribute("FullSize", disc.Size)
end
hud = Hud.new(Config, start)
hud.setClock(Config.Round.Seconds)
hud.setScore(0, 0)
world.wall.Parent = world.folder
GuiService.TouchControlsEnabled = false

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function addSample(input)
	table.insert(samples, { x = input.Position.X, y = input.Position.Y, t = os.clock() })
end

UserInputService.InputBegan:Connect(function(input, handledByGui)
	-- A new press replaces an unfinished one: releases can go missing, for example
	-- when a phone notification takes focus.
	if handledByGui or not isPress(input) then
		return
	end
	if playing and timeLeft > 0 and restingBall then
		samples, swipeInput = {}, input
		addSample(input)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not samples then
		return
	end
	local mouse = swipeInput.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement
	if mouse or input == swipeInput then
		addSample(input)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not samples or input ~= swipeInput then
		return
	end
	local path = samples
	samples, swipeInput = nil, nil
	if not playing or timeLeft <= 0 or not restingBall then
		return
	end
	local view = workspace.CurrentCamera.ViewportSize
	local reading, hint = Swipe.read(Config, path, math.min(view.X, view.Y))
	if reading then
		shoot(reading)
	else
		hud.say(hint, WHITE, "")
	end
end)

local cameraFrame = CFrame.new(World.toWorld(0, Config.Camera.Up, -Config.Camera.Back))
	* CFrame.Angles(-math.rad(Config.Camera.PitchDegrees), 0, 0)

RunService.RenderStepped:Connect(function(dt)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = cameraFrame
	camera.FieldOfView = Config.Camera.FieldOfView

	local undecided = false
	for i = #shots, 1, -1 do
		local shot = shots[i]
		updateShot(shot, dt)
		undecided = undecided or not shot.done
		if shot.time >= #shot.result.points * shot.result.step then
			shot.ball:Destroy()
			table.remove(shots, i)
		end
	end

	if not undecided and not restingBall then
		nextBallIn -= dt
		if nextBallIn <= 0 then
			restingBall = World.newBall(Config, world.folder)
		end
	end

	if playing then
		timeLeft = math.max(0, timeLeft - dt)
		hud.setClock(timeLeft)
		-- A ball kicked before the whistle still counts.
		if timeLeft == 0 and not undecided then
			finish()
		end
	end
end)
