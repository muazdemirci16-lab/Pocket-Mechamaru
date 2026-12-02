-- Steuerung des Kämpfers: Touch-Knöpfe (Handy/Tablet) und Tasten (PC).
-- PC: Linksklick = Schlag, 1 = Energiestoß, 2 = Sturmschnitt, 3 = Himmelsschlag, G = Ultimate, F (halten) = Block

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("FighterConfig"))
local remotes = ReplicatedStorage:WaitForChild("BattleRemotes")
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent

local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local state = {
	readyAt = {} :: { [string]: number },
	totals = {} :: { [string]: number },
	ult = 0,
	ultMax = Config.UltMax,
}

stateRemote.OnClientEvent:Connect(function(data)
	local t = workspace:GetServerTimeNow()
	for action, readyAt in data.readyAt do
		local remaining = readyAt - t
		if remaining > 0 and readyAt ~= state.readyAt[action] then
			state.totals[action] = remaining
		end
	end
	state.readyAt = data.readyAt
	state.ult = data.ult
	state.ultMax = data.ultMax
end)

---------------------------------------------------------------------------
-- Zielhilfe: dreht den Kämpfer zum nächsten Gegner
---------------------------------------------------------------------------

local function getAimDirection(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end

	local candidates: { Model } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			table.insert(candidates, other.Character)
		end
	end
	local dummies = workspace:FindFirstChild("Dummies")
	if dummies then
		for _, model in dummies:GetChildren() do
			if model:IsA("Model") then
				table.insert(candidates, model)
			end
		end
	end

	local best: BasePart? = nil
	local bestDist = Config.AimAssistRange
	for _, model in candidates do
		local hum = model:FindFirstChildOfClass("Humanoid")
		local otherRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and hum.Health > 0 and otherRoot then
			local dist = (otherRoot.Position - root.Position).Magnitude
			if dist < bestDist then
				best = otherRoot
				bestDist = dist
			end
		end
	end

	if best then
		local d = (best.Position - root.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + d)
			return d.Unit
		end
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		return Vector3.new(0, 0, -1)
	end
	return look.Unit
end

local function doAction(action: string)
	local dir = getAimDirection()
	if dir then
		actionRemote:FireServer(action, dir)
	end
end

local blocking = false
local function setBlock(on: boolean)
	if blocking ~= on then
		blocking = on
		actionRemote:FireServer("Block", on)
	end
end

-- Schlag wiederholt sich, solange man hält
local m1Held = false
local m1Last = 0
RunService.Heartbeat:Connect(function()
	if m1Held and not blocking and os.clock() - m1Last > 0.12 then
		m1Last = os.clock()
		doAction("M1")
	end
end)

---------------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------------

local ACCENT = Config.AccentColor
local ULT = Config.UltColor

local gui = Instance.new("ScreenGui")
gui.Name = "KampfKnoepfe"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local container = Instance.new("Frame")
container.Name = "Knoepfe"
container.BackgroundTransparency = 1
container.Parent = gui

type ButtonInfo = {
	button: TextButton,
	overlay: Frame,
	timer: TextLabel,
	action: string,
	fill: Frame?,
}
local buttons: { ButtonInfo } = {}

local function makeButton(
	action: string,
	label: string,
	key: string,
	size: number,
	pos: UDim2,
	color: Color3
): ButtonInfo
	local button = Instance.new("TextButton")
	button.Name = action
	button.Size = UDim2.fromOffset(size, size)
	button.Position = pos
	button.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	button.BackgroundTransparency = 0.15
	button.AutoButtonColor = true
	button.Text = ""
	button.ClipsDescendants = true
	button.Parent = container

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button

	local fill: Frame? = nil
	if action == "Ultimate" then
		local f = Instance.new("Frame")
		f.Name = "Leiste"
		f.AnchorPoint = Vector2.new(0, 1)
		f.Position = UDim2.fromScale(0, 1)
		f.Size = UDim2.fromScale(1, 0)
		f.BackgroundColor3 = ULT
		f.BackgroundTransparency = 0.45
		f.BorderSizePixel = 0
		f.Parent = button
		fill = f
	end

	local overlay = Instance.new("Frame")
	overlay.Name = "Cooldown"
	overlay.AnchorPoint = Vector2.new(0, 1)
	overlay.Position = UDim2.fromScale(0, 1)
	overlay.Size = UDim2.fromScale(1, 0)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 0.35
	overlay.BorderSizePixel = 0
	overlay.ZIndex = 2
	overlay.Parent = button

	local text = Instance.new("TextLabel")
	text.Name = "Name"
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, -8, 0.5, 0)
	text.Position = UDim2.new(0, 4, 0.22, 0)
	text.Text = label
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.new(1, 1, 1)
	text.ZIndex = 3
	text.Parent = button

	if not isTouch then
		local keyLabel = Instance.new("TextLabel")
		keyLabel.Name = "Taste"
		keyLabel.BackgroundTransparency = 1
		keyLabel.Size = UDim2.new(1, 0, 0.22, 0)
		keyLabel.Position = UDim2.fromScale(0, 0.7)
		keyLabel.Text = key
		keyLabel.TextScaled = true
		keyLabel.Font = Enum.Font.Gotham
		keyLabel.TextColor3 = color
		keyLabel.ZIndex = 3
		keyLabel.Parent = button
	end

	local timer = Instance.new("TextLabel")
	timer.Name = "Zeit"
	timer.BackgroundTransparency = 1
	timer.Size = UDim2.fromScale(1, 1)
	timer.Text = ""
	timer.TextScaled = false
	timer.TextSize = math.floor(size * 0.32)
	timer.Font = Enum.Font.GothamBlack
	timer.TextColor3 = Color3.new(1, 1, 1)
	timer.ZIndex = 4
	timer.Parent = button

	local info = { button = button, overlay = overlay, timer = timer, action = action, fill = fill }
	table.insert(buttons, info)
	return info
end

local M = Config.Moves
local layout = {
	{ "M1", M.M1.Name, "Klick", ACCENT },
	{ "Blast", M.Blast.Name, "1", ACCENT },
	{ "Dash", M.Dash.Name, "2", ACCENT },
	{ "Uppercut", M.Uppercut.Name, "3", ACCENT },
	{ "Ultimate", M.Ultimate.Name, "G", ULT },
	{ "Block", "Block", "F", Color3.fromRGB(120, 180, 255) },
}

if isTouch then
	-- Links neben dem Sprung-Knopf, gut mit dem rechten Daumen erreichbar
	container.AnchorPoint = Vector2.new(1, 1)
	container.Size = UDim2.fromOffset(240, 170)
	container.Position = UDim2.new(1, -185, 1, -20)
	local spots = {
		M1 = { 96, UDim2.fromOffset(144, 74) },
		Block = { 64, UDim2.fromOffset(66, 106) },
		Blast = { 56, UDim2.fromOffset(0, 0) },
		Dash = { 56, UDim2.fromOffset(62, 0) },
		Uppercut = { 56, UDim2.fromOffset(124, 0) },
		Ultimate = { 56, UDim2.fromOffset(186, 0) },
	}
	for _, entry in layout do
		local spot = spots[entry[1]]
		makeButton(entry[1], entry[2], entry[3], spot[1], spot[2], entry[4])
	end
else
	-- Leiste unten in der Mitte
	local size, gap = 70, 10
	container.AnchorPoint = Vector2.new(0.5, 1)
	container.Size = UDim2.fromOffset(#layout * (size + gap) - gap, size)
	container.Position = UDim2.new(0.5, 0, 1, -16)
	for i, entry in layout do
		makeButton(entry[1], entry[2], entry[3], size, UDim2.fromOffset((i - 1) * (size + gap), 0), entry[4])
	end
end

-- Knopf-Eingaben (Halten für Schlag und Block)
for _, info in buttons do
	local action = info.action
	local activeInput: InputObject? = nil
	info.button.InputBegan:Connect(function(input)
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		activeInput = input
		if action == "M1" then
			m1Held = true
		elseif action == "Block" then
			setBlock(true)
		else
			doAction(action)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			activeInput
			and (
				input == activeInput
				or input.UserInputType == Enum.UserInputType.MouseButton1
					and activeInput.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			activeInput = nil
			if action == "M1" then
				m1Held = false
			elseif action == "Block" then
				setBlock(false)
			end
		end
	end)
end

-- Tastatur und Maus
local keyActions = {
	[Enum.KeyCode.One] = "Blast",
	[Enum.KeyCode.Two] = "Dash",
	[Enum.KeyCode.Three] = "Uppercut",
	[Enum.KeyCode.G] = "Ultimate",
}

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		m1Held = true
	elseif input.KeyCode == Enum.KeyCode.F then
		setBlock(true)
	elseif keyActions[input.KeyCode] then
		doAction(keyActions[input.KeyCode])
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		m1Held = false
	elseif input.KeyCode == Enum.KeyCode.F then
		setBlock(false)
	end
end)

player.CharacterAdded:Connect(function()
	blocking = false
	m1Held = false
end)

---------------------------------------------------------------------------
-- Cooldowns und Ultimate-Leiste anzeigen
---------------------------------------------------------------------------

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	for _, info in buttons do
		local remaining = (state.readyAt[info.action] or 0) - t
		local total = state.totals[info.action] or 1
		if remaining > 0 then
			info.overlay.Size = UDim2.fromScale(1, math.clamp(remaining / total, 0, 1))
			info.timer.Text = if remaining >= 1 then tostring(math.ceil(remaining)) else ""
		else
			info.overlay.Size = UDim2.fromScale(1, 0)
			info.timer.Text = ""
		end

		if info.fill then
			local ratio = math.clamp(state.ult / math.max(state.ultMax, 1), 0, 1)
			info.fill.Size = UDim2.fromScale(1, ratio)
			info.fill.BackgroundTransparency = if ratio >= 1
				then 0.1 + 0.25 * math.abs(math.sin(os.clock() * 4))
				else 0.45
		end

		if info.action == "Block" then
			info.button.BackgroundColor3 = if blocking then Color3.fromRGB(50, 80, 130) else Color3.fromRGB(20, 22, 30)
		end
	end
end)
