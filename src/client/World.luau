-- Builds the pitch, goal, wall and targets from Config.
local Lighting = game:GetService("Lighting")

local World = {}

-- Flight space (x right, y up, z towards goal) to Roblox space.
function World.toWorld(x, y, z)
	return Vector3.new(x, y, -z)
end

local function part(parent, name, size, position, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Position = position
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

function World.newBall(cfg, parent)
	local d = cfg.Ball.Radius * 2
	local ball = part(
		parent,
		"Ball",
		Vector3.new(d, d, d),
		World.toWorld(0, cfg.Ball.Radius, 0),
		Color3.new(1, 1, 1)
	)
	ball.Shape = Enum.PartType.Ball

	-- A dark band makes the spin visible.
	local band = part(
		ball,
		"Band",
		Vector3.new(0.3, d * 1.01, d * 1.01),
		ball.Position,
		Color3.fromRGB(30, 30, 40)
	)
	band.Shape = Enum.PartType.Cylinder
	return ball
end

function World.placeBall(ball, cframe)
	ball.CFrame = cframe
	ball.Band.CFrame = cframe
end

function World.addTrail(cfg, ball)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, cfg.Ball.Radius * 0.7, 0)
	bottom.Position = Vector3.new(0, -cfg.Ball.Radius * 0.7, 0)
	top.Parent, bottom.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.FaceCamera = true
	trail.Lifetime = 0.35
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.LightEmission = 0.6
	trail.Parent = ball
end

function World.dot(parent, position, color)
	local dot =
		part(parent, "Dot", Vector3.new(0.45, 0.45, 0.45), position, color, Enum.Material.Neon)
	dot.Shape = Enum.PartType.Ball
	dot.Transparency = 0.25
	dot.CastShadow = false
end

function World.build(cfg)
	local folder = Instance.new("Folder")
	folder.Name = "Pitch"
	Lighting.ClockTime = 15
	Lighting.Brightness = 2.5

	local goal, white = cfg.Goal, Color3.new(1, 1, 1)
	local far = goal.Distance

	-- Mown stripes.
	for i = 0, 11 do
		local shade = if i % 2 == 0
			then Color3.fromRGB(62, 140, 66)
			else Color3.fromRGB(54, 126, 58)
		part(
			folder,
			"Grass",
			Vector3.new(240, 1, 14),
			World.toWorld(0, -0.5, -35 + i * 14),
			shade,
			Enum.Material.Grass
		)
	end
	part(folder, "GoalLine", Vector3.new(120, 0.05, 0.5), World.toWorld(0, 0.03, far), white)
	part(folder, "Spot", Vector3.new(1.6, 0.05, 1.6), World.toWorld(0, 0.03, 0), white)
	part(
		folder,
		"Backdrop",
		Vector3.new(240, 26, 1),
		World.toWorld(0, 13, far + 45),
		Color3.fromRGB(38, 48, 74)
	)

	local r = goal.PostRadius
	for _, side in { -1, 1 } do
		part(
			folder,
			"Post",
			Vector3.new(r * 2, goal.Height + r, r * 2),
			World.toWorld(side * goal.Width / 2, (goal.Height + r) / 2, far),
			white
		)
	end
	part(
		folder,
		"Bar",
		Vector3.new(goal.Width + r * 2, r * 2, r * 2),
		World.toWorld(0, goal.Height, far),
		white
	)

	local netParts = {}
	local function net(size, position)
		local p = part(folder, "Net", size, position, white, Enum.Material.ForceField)
		p.Transparency = 0.75
		p.CastShadow = false
		table.insert(netParts, p)
	end
	net(
		Vector3.new(goal.Width, goal.Height, 0.1),
		World.toWorld(0, goal.Height / 2, far + goal.Depth)
	)
	net(
		Vector3.new(goal.Width, 0.1, goal.Depth),
		World.toWorld(0, goal.Height, far + goal.Depth / 2)
	)
	for _, side in { -1, 1 } do
		net(
			Vector3.new(0.1, goal.Height, goal.Depth),
			World.toWorld(side * goal.Width / 2, goal.Height / 2, far + goal.Depth / 2)
		)
	end

	local targets = {}
	for i, target in cfg.Targets do
		local color = if target.Points >= 50
			then Color3.fromRGB(255, 196, 46)
			elseif target.Points >= 25 then Color3.fromRGB(70, 190, 255)
			else Color3.fromRGB(235, 235, 235)
		local d = target.Radius * 2
		local disc = part(
			folder,
			"Target",
			Vector3.new(0.2, d, d),
			World.toWorld(target.X, target.Y, far),
			color,
			Enum.Material.Neon
		)
		disc.Shape = Enum.PartType.Cylinder
		disc.CFrame = CFrame.new(disc.Position) * CFrame.Angles(0, math.rad(90), 0)
		disc.Transparency = 0.45
		targets[i] = disc
	end

	local wall = Instance.new("Folder")
	wall.Name = "Wall"
	local w = cfg.Wall
	local slot = w.Width / w.Defenders
	for i = 1, w.Defenders do
		local x = -w.Width / 2 + slot * (i - 0.5)
		local body = w.Height - 1.8
		part(
			wall,
			"Body",
			Vector3.new(slot * 0.88, body, 1),
			World.toWorld(x, body / 2, w.Distance),
			Color3.fromRGB(214, 64, 69)
		)
		local head = part(
			wall,
			"Head",
			Vector3.new(1.7, 1.7, 1.7),
			World.toWorld(x, w.Height - 0.9, w.Distance),
			Color3.fromRGB(240, 200, 160)
		)
		head.Shape = Enum.PartType.Ball
	end

	folder.Parent = workspace
	return { folder = folder, wall = wall, targets = targets, net = netParts }
end

return World
