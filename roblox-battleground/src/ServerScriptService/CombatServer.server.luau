-- Kampfsystem des Battlegrounds.
-- Der Server entscheidet über Treffer, Schaden, Cooldowns und Ultimate-Leiste.
-- Die Spieler schicken nur "ich will Attacke X in Richtung Y" (siehe FighterClient).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("FighterConfig"))
local Moves = Config.Moves

-- Verbindungen zwischen Spieler und Server
local remotes = Instance.new("Folder")
remotes.Name = "BattleRemotes"
local actionRemote = Instance.new("RemoteEvent")
actionRemote.Name = "Action"
actionRemote.Parent = remotes
local stateRemote = Instance.new("RemoteEvent")
stateRemote.Name = "State"
stateRemote.Parent = remotes
remotes.Parent = ReplicatedStorage

local effectsFolder = Instance.new("Folder")
effectsFolder.Name = "Effekte"
effectsFolder.Parent = workspace

local dummiesFolder = Instance.new("Folder")
dummiesFolder.Name = "Dummies"
dummiesFolder.Parent = workspace

local function now(): number
	return workspace:GetServerTimeNow()
end

---------------------------------------------------------------------------
-- Zustand pro Spieler
---------------------------------------------------------------------------

type PlayerState = {
	readyAt: { [string]: number },
	combo: number,
	lastM1: number,
	ult: number,
	busyUntil: number,
}

local states: { [Player]: PlayerState } = {}

local function newState(): PlayerState
	return { readyAt = {}, combo = 0, lastM1 = 0, ult = 0, busyUntil = 0 }
end

local function sendState(player: Player)
	local st = states[player]
	if st then
		stateRemote:FireClient(player, { readyAt = st.readyAt, ult = st.ult, ultMax = Config.UltMax })
	end
end

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

local function getHumanoid(model: Instance?): Humanoid?
	return model and model:FindFirstChildOfClass("Humanoid") or nil
end

local function getRoot(model: Instance?): BasePart?
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart? or nil
end

local function isAlive(model: Instance?): boolean
	local hum = getHumanoid(model)
	return hum ~= nil and hum.Health > 0 and getRoot(model) ~= nil
end

local function isStunned(char: Model): boolean
	return (char:GetAttribute("StunnedUntil") or 0) > now()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function effect(props: {
	CFrame: CFrame,
	Size: Vector3,
	Color: Color3,
	Shape: Enum.PartType?,
	Duration: number?,
	GrowTo: Vector3?,
	Transparency: number?,
}): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = props.Color
	p.Shape = props.Shape or Enum.PartType.Block
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Transparency = props.Transparency or 0.15
	p.Parent = effectsFolder
	local duration = props.Duration or 0.3
	local goal: { [string]: any } = { Transparency = 1 }
	if props.GrowTo then
		goal.Size = props.GrowTo
	end
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(p, duration + 0.05)
	return p
end

local function applyVelocity(root: BasePart, velocity: Vector3, duration: number)
	local attachment = Instance.new("Attachment")
	attachment.Name = "KnockbackAttachment"
	attachment.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Knockback"
	lv.Attachment0 = attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = 400000
	lv.VectorVelocity = velocity
	lv.Parent = root
	Debris:AddItem(lv, duration)
	Debris:AddItem(attachment, duration)
end

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude

local function collectCharacters(parts: { BasePart }): { Model }
	local seen: { [Model]: boolean } = {}
	local list: { Model } = {}
	for _, p in parts do
		local model = p:FindFirstAncestorOfClass("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorOfClass("Model")
		end
		if model and not seen[model] and isAlive(model) then
			seen[model] = true
			table.insert(list, model)
		end
	end
	return list
end

local function targetsInBox(attacker: Model, cf: CFrame, size: Vector3): { Model }
	overlapParams.FilterDescendantsInstances = { attacker, effectsFolder }
	return collectCharacters(workspace:GetPartBoundsInBox(cf, size, overlapParams))
end

local function targetsInRadius(attacker: Model, pos: Vector3, radius: number): { Model }
	overlapParams.FilterDescendantsInstances = { attacker, effectsFolder }
	return collectCharacters(workspace:GetPartBoundsInRadius(pos, radius, overlapParams))
end

---------------------------------------------------------------------------
-- Schwert: wird an die rechte Hand geschweißt und per Tween geschwungen
---------------------------------------------------------------------------

local swordGrips: { [Model]: { motor: Motor6D, base: (number) -> CFrame } } = {}

local function giveSword(char: Model)
	local hand = char:WaitForChild("RightHand", 5) or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") or not char.Parent then
		return
	end

	local sword = Instance.new("Model")
	sword.Name = "Klinge"

	local function swordPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = offset
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = sword
		return p
	end

	local handle =
		swordPart("Griff", Vector3.new(0.3, 1.1, 0.3), CFrame.new(), Color3.fromRGB(40, 30, 30), Enum.Material.Fabric)
	local parts = {
		swordPart(
			"Parierstange",
			Vector3.new(1.2, 0.2, 0.35),
			CFrame.new(0, 0.65, 0),
			Color3.fromRGB(200, 170, 90),
			Enum.Material.Metal
		),
		swordPart(
			"Klingenblatt",
			Vector3.new(0.45, 4, 0.12),
			CFrame.new(0, 2.75, 0),
			Color3.fromRGB(210, 215, 225),
			Enum.Material.Metal
		),
		swordPart(
			"Schneide",
			Vector3.new(0.12, 3.9, 0.14),
			CFrame.new(0.26, 2.75, 0),
			Config.AccentColor,
			Enum.Material.Neon
		),
	}
	for _, p in parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
	end

	-- Griff in der Hand, Klinge zeigt nach vorne
	local handOffset = CFrame.new(0, -hand.Size.Y / 2, 0)
	local function base(swingAngle: number): CFrame
		return handOffset * CFrame.Angles(0, math.rad(swingAngle), 0) * CFrame.Angles(math.rad(-90), 0, 0)
	end

	local motor = Instance.new("Motor6D")
	motor.Name = "SchwertGriff"
	motor.Part0 = hand
	motor.Part1 = handle
	motor.C0 = base(0)
	motor.Parent = handle

	sword.Parent = char
	swordGrips[char] = { motor = motor, base = base }
end

local function swing(char: Model, direction: number)
	local grip = swordGrips[char]
	if not grip or not grip.motor.Parent then
		return
	end
	local motor = grip.motor
	motor.C0 = grip.base(75 * direction)
	local tween = TweenService:Create(
		motor,
		TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = grip.base(-75 * direction) }
	)
	tween:Play()
	tween.Completed:Once(function()
		if motor.Parent then
			TweenService:Create(motor, TweenInfo.new(0.2), { C0 = grip.base(0) }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Schaden
---------------------------------------------------------------------------

type HitInfo = {
	Damage: number,
	Stun: number,
	Knockback: Vector3?,
	GuardBreak: boolean?,
}

local function flashHighlight(char: Model, color: Color3)
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = 0.4
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = char
	Debris:AddItem(h, 0.15)
end

local function addUlt(player: Player?, amount: number)
	if not player then
		return
	end
	local st = states[player]
	if st then
		st.ult = math.min(Config.UltMax, st.ult + amount)
		sendState(player)
	end
end

local function dealDamage(attacker: Player?, attackerChar: Model, target: Model, info: HitInfo): boolean
	local hum = getHumanoid(target)
	local root = getRoot(target)
	local attackerRoot = getRoot(attackerChar)
	if not hum or not root or hum.Health <= 0 then
		return false
	end

	local damage = info.Damage
	local blocked = false
	if target:GetAttribute("Blocking") and not info.GuardBreak and attackerRoot then
		local toAttacker = flat(attackerRoot.Position - root.Position)
		if toAttacker.Magnitude > 0.01 and flat(root.CFrame.LookVector):Dot(toAttacker.Unit) > 0 then
			blocked = true
		end
	end

	if blocked then
		damage *= 1 - Config.BlockReduction
		effect({
			CFrame = root.CFrame * CFrame.new(0, 0, -2),
			Size = Vector3.new(4, 5, 0.3),
			Color = Color3.fromRGB(120, 180, 255),
			Duration = 0.2,
		})
	else
		target:SetAttribute("StunnedUntil", now() + info.Stun)
		if info.GuardBreak then
			target:SetAttribute("Blocking", false)
		end
		if info.Knockback then
			applyVelocity(root, info.Knockback, 0.2)
		end
		flashHighlight(target, Color3.fromRGB(255, 60, 60))
		effect({
			CFrame = root.CFrame,
			Size = Vector3.new(1.5, 1.5, 1.5),
			GrowTo = Vector3.new(4, 4, 4),
			Color = Color3.fromRGB(255, 255, 255),
			Shape = Enum.PartType.Ball,
			Duration = 0.18,
		})
	end

	if attacker then
		target:SetAttribute("LastAttacker", attacker.UserId)
	end
	hum:TakeDamage(damage)

	addUlt(attacker, damage * Config.UltGainDealt)
	addUlt(Players:GetPlayerFromCharacter(target), damage * Config.UltGainTaken)
	return true
end

local function creditKill(victim: Model)
	local userId = victim:GetAttribute("LastAttacker")
	local killer = userId and Players:GetPlayerByUserId(userId)
	if killer then
		local stats = killer:FindFirstChild("leaderstats")
		local kills = stats and stats:FindFirstChild("Kills")
		if kills and kills:IsA("IntValue") then
			kills.Value += 1
		end
	end
end

---------------------------------------------------------------------------
-- Attacken
---------------------------------------------------------------------------

local handlers: { [string]: (Player, Model, PlayerState, Vector3) -> () } = {}

-- Schlag: 4er-Combo, der letzte Treffer schleudert weg
handlers.M1 = function(player, char, st, dir)
	local move = Moves.M1
	local t = now()
	if t - st.lastM1 > Config.ComboResetTime or st.combo >= #move.Damage then
		st.combo = 0
	end
	st.combo += 1
	st.lastM1 = t
	local hit = st.combo
	local final = hit == #move.Damage
	if final then
		st.readyAt.M1 = t + move.FinisherCooldown
	end
	st.busyUntil = t + 0.2

	swing(char, if hit % 2 == 0 then -1 else 1)
	local root = getRoot(char) :: BasePart
	local front = CFrame.lookAt(root.Position, root.Position + dir)
	effect({
		CFrame = front * CFrame.new(0, 0, -3.5) * CFrame.Angles(0, 0, math.rad(if hit % 2 == 0 then 20 else -20)),
		Size = Vector3.new(6, 0.15, 1.2),
		Color = Config.AccentColor,
		Duration = 0.15,
		Transparency = 0.3,
	})

	task.delay(0.08, function()
		local r = getRoot(char)
		if not isAlive(char) or not r then
			return
		end
		local cf = CFrame.lookAt(r.Position, r.Position + dir) * CFrame.new(0, 0, -move.Range / 2 - 1)
		for _, target in targetsInBox(char, cf, Vector3.new(6, 6, move.Range)) do
			dealDamage(player, char, target, {
				Damage = move.Damage[hit],
				Stun = if final then move.FinisherStun else move.Stun,
				Knockback = if final then dir * move.FinisherKnockback + Vector3.new(0, 18, 0) else dir * 6,
			})
		end
	end)
end

-- Energiestoß: leuchtende Kugel, die bei Treffer explodiert
handlers.Blast = function(player, char, st, dir)
	local move = Moves.Blast
	st.busyUntil = now() + 0.3
	swing(char, 1)

	local root = getRoot(char) :: BasePart
	local pos = root.Position + dir * 3
	local ball = Instance.new("Part")
	ball.Name = "Energiestoss"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(3, 3, 3)
	ball.Material = Enum.Material.Neon
	ball.Color = Config.AccentColor
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CFrame = CFrame.new(pos)
	ball.Parent = effectsFolder
	local light = Instance.new("PointLight")
	light.Color = Config.AccentColor
	light.Range = 12
	light.Brightness = 3
	light.Parent = ball

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, effectsFolder }

	local traveled = 0
	local conn: RBXScriptConnection
	local function explode(at: Vector3)
		conn:Disconnect()
		ball:Destroy()
		effect({
			CFrame = CFrame.new(at),
			Size = Vector3.new(3, 3, 3),
			GrowTo = Vector3.new(move.ExplosionRadius * 2, move.ExplosionRadius * 2, move.ExplosionRadius * 2),
			Color = Config.AccentColor,
			Shape = Enum.PartType.Ball,
			Duration = 0.35,
		})
		for _, target in targetsInRadius(char, at, move.ExplosionRadius) do
			local tRoot = getRoot(target) :: BasePart
			local away = flat(tRoot.Position - at)
			away = if away.Magnitude > 0.1 then away.Unit else dir
			dealDamage(player, char, target, {
				Damage = move.Damage,
				Stun = move.Stun,
				Knockback = away * move.Knockback + Vector3.new(0, 20, 0),
			})
		end
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		local step = move.Speed * dt
		local result = workspace:Raycast(pos, dir * step, rayParams)
		if result then
			explode(result.Position)
			return
		end
		if #targetsInRadius(char, pos, move.HitRadius) > 0 then
			explode(pos)
			return
		end
		pos += dir * step
		traveled += step
		ball.CFrame = CFrame.new(pos)
		if traveled >= move.MaxDistance then
			explode(pos)
		end
	end)
end

-- Sturmschnitt: schneller Sprint nach vorne, trifft alles auf dem Weg
handlers.Dash = function(player, char, st, dir)
	local move = Moves.Dash
	st.busyUntil = now() + move.Duration + 0.1
	local root = getRoot(char) :: BasePart
	local startPos = root.Position
	applyVelocity(root, dir * move.Speed, move.Duration)
	swing(char, 1)

	local hitSet: { [Model]: boolean } = {}
	local started = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local r = getRoot(char)
		if os.clock() - started > move.Duration or not isAlive(char) or not r then
			conn:Disconnect()
			if r then
				local endPos = r.Position
				local length = (endPos - startPos).Magnitude
				if length > 1 then
					effect({
						CFrame = CFrame.lookAt((startPos + endPos) / 2, endPos),
						Size = Vector3.new(0.6, 0.6, length),
						GrowTo = Vector3.new(0.1, 0.1, length),
						Color = Config.AccentColor,
						Duration = 0.4,
					})
				end
			end
			return
		end
		local cf = CFrame.lookAt(r.Position, r.Position + dir) * CFrame.new(0, 0, -2)
		for _, target in targetsInBox(char, cf, Vector3.new(7, 6, 7)) do
			if not hitSet[target] then
				hitSet[target] = true
				dealDamage(player, char, target, {
					Damage = move.Damage,
					Stun = move.Stun,
					Knockback = dir * move.Knockback + Vector3.new(0, 15, 0),
				})
			end
		end
	end)
end

-- Himmelsschlag: wirft den Gegner in die Luft und bricht den Block
handlers.Uppercut = function(player, char, st, dir)
	local move = Moves.Uppercut
	st.busyUntil = now() + 0.35
	swing(char, -1)
	local root = getRoot(char) :: BasePart
	effect({
		CFrame = CFrame.new(root.Position + dir * 3 + Vector3.new(0, 4, 0)),
		Size = Vector3.new(1.5, 10, 1.5),
		GrowTo = Vector3.new(0.2, 16, 0.2),
		Color = Config.AccentColor,
		Duration = 0.35,
	})
	applyVelocity(root, Vector3.new(0, 30, 0), 0.15)

	task.delay(0.1, function()
		local r = getRoot(char)
		if not isAlive(char) or not r then
			return
		end
		local cf = CFrame.lookAt(r.Position, r.Position + dir) * CFrame.new(0, 0, -move.Range / 2 - 1)
		for _, target in targetsInBox(char, cf, Vector3.new(6, 7, move.Range)) do
			dealDamage(player, char, target, {
				Damage = move.Damage,
				Stun = move.Stun,
				Knockback = Vector3.new(0, move.Launch, 0) + dir * 8,
				GuardBreak = true,
			})
		end
	end)
end

-- Sternenklinge (Ultimate): Sprung in die Luft und gewaltiger Aufprall
handlers.Ultimate = function(player, char, st, dir)
	local move = Moves.Ultimate
	st.ult = 0
	st.busyUntil = now() + 1.2
	local root = getRoot(char) :: BasePart

	effect({
		CFrame = root.CFrame,
		Size = Vector3.new(4, 4, 4),
		GrowTo = Vector3.new(12, 12, 12),
		Color = Config.UltColor,
		Shape = Enum.PartType.Ball,
		Duration = 0.5,
		Transparency = 0.4,
	})
	applyVelocity(root, Vector3.new(0, 60, 0), 0.3)
	swing(char, 1)

	task.delay(0.45, function()
		local r = getRoot(char)
		if r and isAlive(char) then
			applyVelocity(r, Vector3.new(0, -120, 0), 0.2)
			swing(char, -1)
		end
	end)

	task.delay(0.7, function()
		local r = getRoot(char)
		if not isAlive(char) or not r then
			return
		end
		local center = r.Position
		local d = move.Radius * 2
		effect({
			CFrame = CFrame.new(center),
			Size = Vector3.new(4, 4, 4),
			GrowTo = Vector3.new(d, d, d),
			Color = Config.UltColor,
			Shape = Enum.PartType.Ball,
			Duration = 0.6,
			Transparency = 0.2,
		})
		effect({
			CFrame = CFrame.new(center - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Size = Vector3.new(0.4, 6, 6),
			GrowTo = Vector3.new(0.4, d * 1.6, d * 1.6),
			Color = Color3.fromRGB(255, 255, 255),
			Shape = Enum.PartType.Cylinder,
			Duration = 0.7,
		})
		for _, target in targetsInRadius(char, center, move.Radius) do
			local tRoot = getRoot(target) :: BasePart
			local away = flat(tRoot.Position - center)
			away = if away.Magnitude > 0.1 then away.Unit else dir
			dealDamage(player, char, target, {
				Damage = move.Damage,
				Stun = move.Stun,
				Knockback = away * move.Knockback + Vector3.new(0, 40, 0),
				GuardBreak = true,
			})
		end
	end)
end

---------------------------------------------------------------------------
-- Eingaben der Spieler
---------------------------------------------------------------------------

actionRemote.OnServerEvent:Connect(function(player, action, direction)
	local char = player.Character
	local st = states[player]
	if not char or not st or not isAlive(char) or typeof(action) ~= "string" then
		return
	end

	if action == "Block" then
		local on = direction == true
		if on and isStunned(char) then
			return
		end
		char:SetAttribute("Blocking", on)
		return
	end

	local move = Moves[action]
	local handler = handlers[action]
	if not move or not handler then
		return
	end

	local root = getRoot(char) :: BasePart
	local dir = if typeof(direction) == "Vector3" then flat(direction) else Vector3.zero
	if dir.Magnitude < 0.1 or dir.Magnitude > 1e6 or dir.Magnitude ~= dir.Magnitude then
		dir = flat(root.CFrame.LookVector)
	end
	dir = dir.Unit

	local t = now()
	if isStunned(char) or char:GetAttribute("Blocking") or t < st.busyUntil then
		return
	end
	if t < (st.readyAt[action] or 0) then
		return
	end
	if action == "Ultimate" and st.ult < Config.UltMax then
		return
	end

	st.readyAt[action] = t + move.Cooldown
	handler(player, char, st, dir)
	sendState(player)
end)

---------------------------------------------------------------------------
-- Spieler und Charaktere
---------------------------------------------------------------------------

local function setupCharacter(player: Player, char: Model)
	local st = states[player]
	if not st then
		return
	end
	st.combo = 0
	st.busyUntil = 0
	st.readyAt = {}
	st.ult = 0
	char:SetAttribute("Blocking", false)
	char:SetAttribute("StunnedUntil", 0)

	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	hum.WalkSpeed = Config.WalkSpeed
	hum.Died:Connect(function()
		creditKill(char)
		swordGrips[char] = nil
	end)

	-- Schild beim Blocken
	local shield: BasePart? = nil
	char:GetAttributeChangedSignal("Blocking"):Connect(function()
		if char:GetAttribute("Blocking") then
			local root = getRoot(char)
			if root and not shield then
				local s = Instance.new("Part")
				s.Name = "BlockSchild"
				s.Shape = Enum.PartType.Cylinder
				s.Size = Vector3.new(0.3, 5.5, 5.5)
				s.Material = Enum.Material.ForceField
				s.Color = Color3.fromRGB(120, 180, 255)
				s.CanCollide = false
				s.CanQuery = false
				s.CanTouch = false
				s.Massless = true
				s.CFrame = root.CFrame * CFrame.new(0, 0, -1.8) * CFrame.Angles(0, math.rad(90), 0)
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = s
				weld.Parent = s
				s.Parent = char
				shield = s
			end
		elseif shield then
			shield:Destroy()
			shield = nil
		end
	end)

	task.spawn(giveSword, char)
	sendState(player)
end

local function onPlayerAdded(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Parent = stats
	stats.Parent = player

	states[player] = newState()
	player.CharacterAdded:Connect(function(char)
		setupCharacter(player, char)
	end)
	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

-- Laufgeschwindigkeit passend zu Block und Betäubung
task.spawn(function()
	while true do
		task.wait(0.1)
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local hum = getHumanoid(char)
			if char and hum and hum.Health > 0 then
				local speed = Config.WalkSpeed
				if isStunned(char) then
					speed = Config.StunWalkSpeed
				elseif char:GetAttribute("Blocking") then
					speed = Config.BlockWalkSpeed
				end
				if hum.WalkSpeed ~= speed then
					hum.WalkSpeed = speed
				end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Trainingspuppen
---------------------------------------------------------------------------

local function buildSimpleDummy(): Model
	-- Ersatz, falls Roblox keinen echten Avatar erzeugen kann
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = model
	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 3, 1)
	torso.Color = Color3.fromRGB(160, 150, 140)
	torso.CFrame = root.CFrame * CFrame.new(0, -0.5, 0)
	torso.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.5, 1.5, 1.5)
	head.Color = Color3.fromRGB(200, 190, 175)
	head.CFrame = root.CFrame * CFrame.new(0, 1.75, 0)
	head.Parent = model
	for _, p in { torso, head } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	local hum = Instance.new("Humanoid")
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

local function createDummy(): Model
	local ok, model = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		local skin = Color3.fromRGB(190, 175, 160)
		desc.HeadColor = skin
		desc.TorsoColor = Color3.fromRGB(150, 60, 60)
		desc.LeftArmColor = skin
		desc.RightArmColor = skin
		desc.LeftLegColor = Color3.fromRGB(60, 60, 70)
		desc.RightLegColor = Color3.fromRGB(60, 60, 70)
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and model then
		return model
	end
	warn("Trainingspuppe: einfacher Ersatz wird benutzt", model)
	return buildSimpleDummy()
end

local function spawnDummy(spot: BasePart)
	local model = createDummy()
	model.Name = "Trainingspuppe"
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.MaxHealth = Config.DummyHealth
	hum.Health = Config.DummyHealth
	hum.DisplayName = "Trainingspuppe"
	model:PivotTo(spot.CFrame * CFrame.new(0, 4, 0) * CFrame.Angles(0, math.rad(180), 0))
	model.Parent = dummiesFolder

	local root = getRoot(model)
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end

	local respawned = false
	local function respawn()
		if respawned then
			return
		end
		respawned = true
		task.delay(Config.DummyRespawnTime, function()
			model:Destroy()
			spawnDummy(spot)
		end)
	end

	hum.Died:Connect(function()
		creditKill(model)
		respawn()
	end)

	-- Falls die Puppe aus der Welt geschleudert wird
	task.spawn(function()
		while not respawned and model.Parent do
			task.wait(2)
			local r = getRoot(model)
			if not r or r.Position.Y < -40 then
				respawn()
			end
		end
	end)
end

local spawns = workspace:WaitForChild("Arena"):WaitForChild("DummySpawns")
for _, spot in spawns:GetChildren() do
	if spot:IsA("BasePart") then
		task.spawn(spawnDummy, spot)
	end
end
