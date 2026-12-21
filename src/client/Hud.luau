-- Score, timer, shot feedback and the start menu.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Hud = {}

local function label(parent, name, position, size, textSize)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = position
	l.Size = size
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.5
	l.TextWrapped = true
	l.Text = ""
	l.Parent = parent
	return l
end

function Hud.new(cfg, onStart)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- use the space beside the Roblox buttons

	local clock = label(gui, "Clock", UDim2.new(0.5, 0, 0, 2), UDim2.fromOffset(120, 34), 30)
	local score = label(gui, "Score", UDim2.new(0.5, 0, 0, 34), UDim2.fromOffset(300, 22), 18)
	local call = label(gui, "Call", UDim2.new(0.5, 0, 0, 56), UDim2.new(0.95, 0, 0, 38), 30)
	local detail = label(gui, "Detail", UDim2.new(0.5, 0, 0, 94), UDim2.new(0.95, 0, 0, 20), 15)

	local menu = Instance.new("Frame")
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.Position = UDim2.fromScale(0.5, 0.6)
	menu.Size = UDim2.fromOffset(300, 220)
	menu.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	menu.BackgroundTransparency = 0.1
	menu.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = menu
	local heading = label(menu, "Heading", UDim2.new(0.5, 0, 0, 10), UDim2.new(1, -20, 0, 60), 18)
	heading.Text = "Swipe up to shoot.\nBend the swipe to curl it."

	for i, name in { "open", "wall" } do
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(0.5, 0)
		button.Position = UDim2.new(0.5, 0, 0, 80 + (i - 1) * 66)
		button.Size = UDim2.new(1, -40, 0, 54)
		button.BackgroundColor3 = if name == "wall"
			then Color3.fromRGB(214, 64, 69)
			else Color3.fromRGB(52, 140, 80)
		button.Font = Enum.Font.GothamBold
		button.TextSize = 22
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Text = cfg.Modes[name].Label
		button.Parent = menu
		local round = Instance.new("UICorner")
		round.Parent = button
		button.Activated:Connect(function()
			onStart(name)
		end)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local self = {}

	function self.setClock(seconds)
		clock.Text = tostring(math.ceil(seconds))
		clock.TextColor3 = if seconds <= 10
			then Color3.fromRGB(255, 110, 90)
			else Color3.new(1, 1, 1)
	end

	function self.setScore(points, best)
		score.Text = string.format("Score %d   Best %d", points, best)
	end

	function self.say(text, color, more)
		call.Text = text
		call.TextColor3 = color
		detail.Text = more or ""
		call.TextSize = 40
		TweenService:Create(call, TweenInfo.new(0.2, Enum.EasingStyle.Back), { TextSize = 30 })
			:Play()
	end

	function self.hideMenu()
		menu.Visible = false
	end

	function self.showMenu(text)
		heading.Text = text
		menu.Visible = true
	end

	return self
end

return Hud
