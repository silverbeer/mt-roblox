--!strict
-- Turns a finger or mouse path into aim, power and bend. No Roblox APIs.
local Swipe = {}

export type Sample = { x: number, y: number, t: number } -- pixels, y down, seconds
export type Reading = { slope: number, power: number, bend: number }

local function clamp01(v: number): number
	return math.max(0, math.min(1, v))
end

-- slope: sideways per unit upward on screen (positive = right)
-- power: 0..1.  bend: -1..1 (positive = the swipe bowed out to the right)
-- Returns nil and a hint when the path is not a usable swipe.
function Swipe.read(cfg: any, samples: { Sample }, screenSize: number): (Reading?, string?)
	local c = cfg.Swipe
	if #samples < 2 then
		return nil, "Swipe up to shoot"
	end

	-- A finger resting before the flick must not count as a slow swipe.
	local first = 1
	for i = 2, #samples do
		local dx, dy = samples[i].x - samples[1].x, samples[i].y - samples[1].y
		if math.sqrt(dx * dx + dy * dy) > screenSize * 0.01 then
			first = i - 1
			break
		end
	end

	local a, b = samples[first], samples[#samples]
	local right, up = b.x - a.x, a.y - b.y
	local chord = math.sqrt(right * right + up * up)
	if chord < c.MinLength * screenSize or up < chord * 0.3 then
		return nil, "Swipe up to shoot"
	end

	local length, area = 0, 0
	for i = first + 1, #samples do
		local p, q = samples[i - 1], samples[i]
		local px, py = p.x - a.x, a.y - p.y
		local qx, qy = q.x - a.x, a.y - q.y
		length += math.sqrt((qx - px) ^ 2 + (qy - py) ^ 2)
		area += (px * qy - qx * py) / 2
	end

	local seconds = b.t - a.t
	if seconds <= 0 then
		return nil, "Swipe up to shoot"
	elseif seconds > c.MaxSeconds then
		return nil, "Flick faster"
	end

	-- Area between path and chord is steadier than the single widest point.
	-- 1.5 converts it to the bow height of a smooth arc.
	local rawBend = 1.5 * area / (chord * chord)
	local size = clamp01((math.abs(rawBend) - c.BendDeadzone) / (c.BendFull - c.BendDeadzone))
	local speed = length / screenSize / seconds

	return {
		slope = right / up,
		power = clamp01((speed - c.SlowSpeed) / (c.FastSpeed - c.SlowSpeed)),
		bend = if rawBend < 0 then -size else size,
	},
		nil
end

return Swipe
