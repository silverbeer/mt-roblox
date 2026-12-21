--!strict
-- The ball's whole flight, computed the moment it is kicked. No Roblox APIs and
-- no randomness: the same swipe always gives the same shot, and a server can
-- later replay it to check a score.
-- Axes: x right, y up, z towards the goal. The ball starts at x = 0, z = 0.
local Flight = {}

export type Point = { x: number, y: number, z: number }
export type Shot = { aimX: number, speed: number, curl: number }
export type Result = {
	points: { Point },
	step: number,
	outcome: string, -- goal, wall, post, over, wide, short
	outcomeTime: number,
	score: number,
	target: number?, -- index into cfg.Targets
}

local STEP = 1 / 240
local MAX_SECONDS = 4
local AFTER_OUTCOME = 0.9

-- Studs sideways at the goal line per unit of swipe slope, so that the ball goes
-- where the swipe points on screen. Undoes the camera's perspective.
function Flight.aimScale(cfg: any): number
	local pitch = math.rad(cfg.Camera.PitchDegrees)
	local below = cfg.Camera.Up - cfg.Ball.Radius
	local function project(distance: number): (number, number)
		local depth = distance * math.cos(pitch) + below * math.sin(pitch)
		local up = distance * math.sin(pitch) - below * math.cos(pitch)
		return depth, up / depth
	end
	local _, ballUp = project(cfg.Camera.Back)
	local goalDepth, goalUp = project(cfg.Camera.Back + cfg.Goal.Distance)
	return goalDepth * (goalUp - ballUp)
end

-- reading comes from Swipe.read. aimX is where the shot points at the goal line.
function Flight.plan(cfg: any, reading: any, modeName: string): Shot
	local k = cfg.Kick
	local aimX = reading.slope * k.AimGain * Flight.aimScale(cfg)

	local nearest, gap = nil, cfg.AimAssistRange
	for _, target in cfg.Targets do
		local d = math.abs(target.X - aimX)
		if d < gap then
			nearest, gap = target, d
		end
	end
	if nearest then
		aimX += (nearest.X - aimX) * cfg.Modes[modeName].AimAssist
	end

	return {
		aimX = aimX,
		speed = k.MinSpeed + (k.MaxSpeed - k.MinSpeed) * reading.power,
		curl = reading.bend,
	}
end

function Flight.simulate(cfg: any, shot: Shot, modeName: string): Result
	local k, goal, wall, r = cfg.Kick, cfg.Goal, cfg.Wall, cfg.Ball.Radius
	local hasWall = cfg.Modes[modeName].Wall
	local loft = math.rad(k.LoftDegrees)
	local flat = shot.speed * math.cos(loft)

	-- Unit vectors along the aim line, and to its right.
	local reach = math.sqrt(shot.aimX ^ 2 + goal.Distance ^ 2)
	local fx, fz = shot.aimX / reach, goal.Distance / reach
	local rx, rz = fz, -fx

	-- Leave on the side the swipe bowed to, then get pulled back across.
	local pull = shot.curl * k.MaxCurl
	local side = k.CurlReturn * pull * (reach / flat) / 2
	local ax, az = -pull * rx, -pull * rz

	local x, y, z = 0, r, 0
	local vx, vy, vz = fx * flat + rx * side, shot.speed * math.sin(loft), fz * flat + rz * side
	local points: { Point } = { { x = x, y = y, z = z } }
	local outcome: string? = nil
	local outcomeTime, score = 0, 0
	local hit: number? = nil
	local grounded = false
	local t = 0

	while t < MAX_SECONDS and (outcome == nil or t < outcomeTime + AFTER_OUTCOME) do
		t += STEP
		local oldZ = z
		x += vx * STEP + ax * STEP * STEP / 2
		z += vz * STEP + az * STEP * STEP / 2
		vx += ax * STEP
		vz += az * STEP
		y += vy * STEP - k.Gravity * STEP * STEP / 2
		vy -= k.Gravity * STEP

		if y <= r then
			y = r
			vy = if vy < -8 then -vy * 0.35 else 0
			grounded = true
			ax, az = 0, 0 -- the grass kills the curl
		end
		if grounded then
			local speed = math.sqrt(vx * vx + vz * vz)
			local keep = if speed > 0 then math.max(0, speed - k.RollDrag * STEP) / speed else 0
			vx *= keep
			vz *= keep
			if keep == 0 and outcome == nil then
				outcome, outcomeTime = "short", t
			end
		end

		if outcome == nil and hasWall and oldZ < wall.Distance and z >= wall.Distance then
			if math.abs(x) < wall.Width / 2 + r and y < wall.Height + r then
				outcome, outcomeTime = "wall", t
				z = wall.Distance - r
				vx, vz = vx * 0.3, -vz * 0.3
				ax, az = 0, 0
			end
		end

		if outcome == nil and oldZ < goal.Distance and z >= goal.Distance then
			outcomeTime = t
			local half, touch = goal.Width / 2, r + goal.PostRadius
			local fromPost, fromBar = math.abs(x) - half, y - goal.Height
			local hitsPost = math.abs(fromPost) < touch and y < goal.Height + touch
			local hitsBar = math.abs(fromBar) < touch and math.abs(x) < half + touch
			if hitsPost or hitsBar then
				outcome = "post"
				z = goal.Distance - r
				vz *= -0.4
				ax, az = 0, 0
			elseif fromPost < 0 and fromBar < 0 then
				outcome = "goal"
				score = cfg.PlainGoalPoints
				for i, target in cfg.Targets do
					local d = math.sqrt((x - target.X) ^ 2 + (y - target.Y) ^ 2)
					if not grounded and d < target.Radius and target.Points > score then
						score, hit = target.Points, i
					end
				end
			else
				outcome = if fromBar >= 0 then "over" else "wide"
			end
		end

		-- The net.
		if outcome == "goal" then
			ax, az = 0, 0
			local half = goal.Width / 2 - r
			x = math.max(-half, math.min(half, x))
			if z > goal.Distance + goal.Depth - r then
				z = goal.Distance + goal.Depth - r
				vx, vz = vx * 0.1, 0
			end
		end

		table.insert(points, { x = x, y = y, z = z })
	end

	return {
		points = points,
		step = STEP,
		outcome = outcome or "short",
		outcomeTime = if outcome then outcomeTime else t,
		score = score,
		target = hit,
	}
end

-- Position at time t, smoothed between steps.
function Flight.at(result: Result, t: number): Point
	local points = result.points
	local exact = math.max(0, t / result.step) + 1
	local i = math.min(math.floor(exact), #points)
	local a, b = points[i], points[math.min(i + 1, #points)]
	local f = math.min(1, exact - i)
	return { x = a.x + (b.x - a.x) * f, y = a.y + (b.y - a.y) * f, z = a.z + (b.z - a.z) * f }
end

return Flight
