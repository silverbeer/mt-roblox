-- Run with: luau tests/run.luau
local Config = require("../src/shared/Config")
local Flight = require("../src/shared/Flight")
local Swipe = require("../src/shared/Swipe")

local function test(name, fn)
	fn()
	print("ok   " .. name)
end

-- An upward swipe. bow is the sideways bulge as a fraction of the length.
local function swipe(right, up, seconds, bow, count)
	local samples = {}
	for i = 0, count do
		local f = i / count
		local bulge = 4 * bow * f * (1 - f)
		table.insert(samples, {
			x = 500 + right * f + up * bulge,
			y = 900 - up * f + right * bulge,
			t = seconds * f,
		})
	end
	return samples
end

test("straight swipe has no curl; bowing right or left sets its sign", function()
	assert(Swipe.read(Config, swipe(0, 400, 0.2, 0, 12), 1000).bend == 0)
	assert(Swipe.read(Config, swipe(0, 400, 0.2, 0.2, 12), 1000).bend > 0.4)
	assert(Swipe.read(Config, swipe(0, 400, 0.2, -0.2, 12), 1000).bend < -0.4)
end)

test("faster swipe has more power; resting first does not reduce it", function()
	local slow = Swipe.read(Config, swipe(0, 400, 0.4, 0, 12), 1000)
	local fast = Swipe.read(Config, swipe(0, 400, 0.2, 0, 12), 1000)
	assert(fast.power > slow.power)
	local rested = swipe(0, 400, 0.2, 0, 12)
	for _, s in rested do
		s.t += 2
	end
	table.insert(rested, 1, { x = 500, y = 900, t = 0 })
	assert(math.abs(Swipe.read(Config, rested, 1000).power - fast.power) < 1e-6)
end)

test("30 and 120 samples a second read nearly the same", function()
	local few = Swipe.read(Config, swipe(60, 400, 0.2, 0.15, 6), 1000)
	local many = Swipe.read(Config, swipe(60, 400, 0.2, 0.15, 24), 1000)
	assert(math.abs(few.power - many.power) < 0.03)
	assert(math.abs(few.bend - many.bend) < 0.05)
end)

test("taps, downward and very slow swipes are rejected", function()
	assert(Swipe.read(Config, swipe(0, 5, 0.1, 0, 3), 1000) == nil)
	assert(Swipe.read(Config, swipe(0, -400, 0.2, 0, 12), 1000) == nil)
	assert(Swipe.read(Config, swipe(0, 400, 1.5, 0, 12), 1000) == nil)
end)

test("a swipe pointed at a post on screen aims at that post", function()
	-- Project points through the game camera, then swipe from ball to post.
	local pitch = math.rad(Config.Camera.PitchDegrees)
	local below = Config.Camera.Up - Config.Ball.Radius
	local function screen(x, distance)
		local depth = distance * math.cos(pitch) + below * math.sin(pitch)
		return x / depth, (distance * math.sin(pitch) - below * math.cos(pitch)) / depth
	end
	local bx, by = screen(0, Config.Camera.Back)
	local px, py = screen(Config.Goal.Width / 2, Config.Camera.Back + Config.Goal.Distance)
	local reading = { slope = (px - bx) / (py - by), power = 0.5, bend = 0 }
	local shot = Flight.plan(Config, reading, "wall")
	assert(math.abs(shot.aimX - Config.Goal.Width / 2) < 1e-6, shot.aimX)
end)

test("too soft drops short, too hard goes over", function()
	local soft =
		Flight.simulate(Config, { aimX = 0, speed = Config.Kick.MinSpeed, curl = 0 }, "open")
	local hard =
		Flight.simulate(Config, { aimX = 0, speed = Config.Kick.MaxSpeed, curl = 0 }, "open")
	assert(soft.outcome == "short", soft.outcome)
	assert(hard.outcome == "over", hard.outcome)
end)

-- Try every aim, power and curl in small steps, counting which targets fall.
local function sweep(mode, curls)
	local hits, goals, shots = {}, 0, 0
	for aim = -20, 20, 0.5 do
		for speed = Config.Kick.MinSpeed, Config.Kick.MaxSpeed, 2 do
			for _, curl in curls do
				local result =
					Flight.simulate(Config, { aimX = aim, speed = speed, curl = curl }, mode)
				shots += 1
				if result.outcome == "goal" then
					goals += 1
				end
				if result.target then
					hits[result.target] = (hits[result.target] or 0) + 1
				end
			end
		end
	end
	return hits, goals, shots
end

test("open goal: every target can be hit without curl", function()
	local hits = sweep("open", { 0 })
	for i in Config.Targets do
		assert(hits[i], "target " .. i .. " unreachable")
	end
end)

test("the wall: no straight shot scores", function()
	local _, goals = sweep("wall", { 0 })
	assert(goals == 0, goals .. " straight shots beat the wall")
end)

test("the wall: every target can be hit with curl", function()
	local hits, goals, shots = sweep("wall", { -1, -0.8, -0.6, -0.4, -0.2, 0.2, 0.4, 0.6, 0.8, 1 })
	for i, target in Config.Targets do
		assert(hits[i], "target " .. i .. " unreachable")
		print(
			string.format(
				"     %-14s x=%3d  %4d of %d shots",
				target.Name,
				target.X,
				hits[i],
				shots
			)
		)
	end
	print(string.format("     any goal              %4d of %d shots", goals, shots))
end)

test("left and right are mirror images, and repeats are identical", function()
	local a = Flight.simulate(Config, { aimX = 8, speed = 112, curl = 0.6 }, "wall")
	local b = Flight.simulate(Config, { aimX = -8, speed = 112, curl = -0.6 }, "wall")
	local c = Flight.simulate(Config, { aimX = 8, speed = 112, curl = 0.6 }, "wall")
	assert(a.outcome == b.outcome and #a.points == #b.points)
	for i, p in a.points do
		assert(math.abs(p.x + b.points[i].x) < 1e-6)
		assert(p.x == c.points[i].x and p.y == c.points[i].y and p.z == c.points[i].z)
	end
end)

print("all passed")
