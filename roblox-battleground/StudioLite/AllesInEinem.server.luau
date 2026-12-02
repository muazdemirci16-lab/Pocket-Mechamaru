--[[
	KAMPF-ARENA – ALLES IN EINEM SCRIPT
	===================================
	Einfügen als: SCRIPT (Server-Script), NICHT als LocalScript.

	Was das Script macht:
	  1. Baut eine schwebende Kampf-Arena in der Luft
	  2. Stellt 3 Trainingspuppen auf (kommen nach dem K.O. wieder)
	  3. Gibt jedem Spieler "Fäuste"
	  4. Schlag-Animation: linke und rechte Faust abwechselnd,
	     der 4. Schlag ist ein starker Aufwärtshaken, der wegschleudert
	  5. Schadenszahlen fliegen über dem Getroffenen hoch

	Steuerung:
	  Handy: Fäuste unten auswählen, dann auf den Bildschirm tippen
	  PC:    Fäuste auswählen (Taste 1), dann klicken
]]

local Spieler = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

---------------------------------------------------------------------
-- EINSTELLUNGEN (hier kannst du alles ändern)
---------------------------------------------------------------------
local SCHADEN = { 5, 5, 6, 12 } -- Schaden der 4 Schläge in der Combo
local COMBO_ZEIT = 1.2 -- so lange (Sekunden) bleibt die Combo bestehen
local SCHLAG_PAUSE = 0.3 -- Pause zwischen zwei Schlägen
local FINISHER_PAUSE = 0.9 -- Pause nach dem 4. Schlag
local REICHWEITE = 5 -- wie weit die Faust reicht
local RUECKSTOSS = 55 -- wie stark der 4. Schlag wegschleudert
local PUPPEN_LEBEN = 200
local PUPPEN_ANZAHL = 3
local PUPPEN_RESPAWN = 3 -- Sekunden bis die Puppe wiederkommt
local FARBE = Color3.fromRGB(80, 200, 255)
local ARENA_MITTE = Vector3.new(0, 300, 0) -- Arena schwebt hoch in der Luft
local ARENA_GROESSE = 90
local TELEPORTIEREN = true -- Spieler beim Spawnen in die Arena bringen

---------------------------------------------------------------------
-- HILFSFUNKTIONEN
---------------------------------------------------------------------
local function neuesTeil(eigenschaften)
	local teil = Instance.new("Part")
	teil.Anchored = true
	teil.TopSurface = Enum.SurfaceType.Smooth
	teil.BottomSurface = Enum.SurfaceType.Smooth
	for name, wert in eigenschaften do
		teil[name] = wert
	end
	return teil
end

local function holeWurzel(modell)
	return modell and modell:FindFirstChild("HumanoidRootPart")
end

local function holeHumanoid(modell)
	return modell and modell:FindFirstChildOfClass("Humanoid")
end

local function lebtNoch(modell)
	local hum = holeHumanoid(modell)
	return hum and hum.Health > 0 and holeWurzel(modell) ~= nil
end

local function schleudern(wurzel, geschwindigkeit, dauer)
	local anker = Instance.new("Attachment")
	anker.Parent = wurzel
	local kraft = Instance.new("LinearVelocity")
	kraft.Attachment0 = anker
	kraft.RelativeTo = Enum.ActuatorRelativeTo.World
	kraft.MaxForce = 400000
	kraft.VectorVelocity = geschwindigkeit
	kraft.Parent = wurzel
	Debris:AddItem(kraft, dauer)
	Debris:AddItem(anker, dauer)
end

local function effektKugel(position, farbe, startGroesse, endGroesse, dauer)
	local kugel = neuesTeil({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * startGroesse,
		CFrame = CFrame.new(position),
		Material = Enum.Material.Neon,
		Color = farbe,
		Transparency = 0.2,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	kugel.Parent = workspace
	TweenService:Create(kugel, TweenInfo.new(dauer), { Size = Vector3.one * endGroesse, Transparency = 1 }):Play()
	Debris:AddItem(kugel, dauer + 0.1)
end

local function schadensZahl(modell, zahl, istFinisher)
	local kopf = modell:FindFirstChild("Head") or holeWurzel(modell)
	if not kopf then
		return
	end
	local schild = Instance.new("BillboardGui")
	schild.Size = UDim2.fromOffset(80, 40)
	schild.StudsOffset = Vector3.new(math.random(-10, 10) / 10, 2, 0)
	schild.AlwaysOnTop = true
	schild.Parent = kopf
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "-" .. zahl
	text.TextScaled = true
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = if istFinisher then Color3.fromRGB(255, 200, 60) else Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.Parent = schild
	TweenService:Create(schild, TweenInfo.new(0.7), { StudsOffset = schild.StudsOffset + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(0.7), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(schild, 0.75)
end

---------------------------------------------------------------------
-- 1. ARENA BAUEN
---------------------------------------------------------------------
local alteArena = workspace:FindFirstChild("KampfArena")
if alteArena then
	alteArena:Destroy() -- falls das Script zweimal läuft
end

local arena = Instance.new("Model")
arena.Name = "KampfArena"

neuesTeil({
	Name = "Boden",
	Size = Vector3.new(ARENA_GROESSE, 2, ARENA_GROESSE),
	CFrame = CFrame.new(ARENA_MITTE),
	Material = Enum.Material.Slate,
	Color = Color3.fromRGB(60, 62, 72),
	Parent = arena,
})

neuesTeil({
	Name = "LeuchtRand",
	Size = Vector3.new(ARENA_GROESSE + 2, 1.6, ARENA_GROESSE + 2),
	CFrame = CFrame.new(ARENA_MITTE - Vector3.new(0, 0.4, 0)),
	Material = Enum.Material.Neon,
	Color = FARBE,
	Parent = arena,
})

-- Glaswände, damit niemand runterfällt
local halb = ARENA_GROESSE / 2
for _, wand in
	{
		{ Vector3.new(0, 0, halb), Vector3.new(ARENA_GROESSE, 12, 1) },
		{ Vector3.new(0, 0, -halb), Vector3.new(ARENA_GROESSE, 12, 1) },
		{ Vector3.new(halb, 0, 0), Vector3.new(1, 12, ARENA_GROESSE) },
		{ Vector3.new(-halb, 0, 0), Vector3.new(1, 12, ARENA_GROESSE) },
	}
do
	neuesTeil({
		Name = "Glaswand",
		Size = wand[2],
		CFrame = CFrame.new(ARENA_MITTE + wand[1] + Vector3.new(0, 7, 0)),
		Material = Enum.Material.Glass,
		Color = FARBE,
		Transparency = 0.85,
		Parent = arena,
	})
end

-- Säulen in den Ecken
for _, ecke in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
	local pos = ARENA_MITTE + ecke * (halb - 4)
	neuesTeil({
		Name = "Saeule",
		Size = Vector3.new(4, 16, 4),
		CFrame = CFrame.new(pos + Vector3.new(0, 9, 0)),
		Material = Enum.Material.Basalt,
		Color = Color3.fromRGB(40, 40, 48),
		Parent = arena,
	})
	local licht = neuesTeil({
		Name = "SaeulenLicht",
		Size = Vector3.new(4.4, 1, 4.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 17.5, 0)),
		Material = Enum.Material.Neon,
		Color = FARBE,
		Parent = arena,
	})
	local lampe = Instance.new("PointLight")
	lampe.Color = FARBE
	lampe.Range = 30
	lampe.Brightness = 2
	lampe.Parent = licht
end

arena.Parent = workspace

local START_PUNKT = CFrame.new(ARENA_MITTE + Vector3.new(0, 5, -halb + 12))

---------------------------------------------------------------------
-- 2. TRAININGSPUPPEN
---------------------------------------------------------------------
local function baueGelenk(name, teil0, teil1, c0, c1)
	local gelenk = Instance.new("Motor6D")
	gelenk.Name = name
	gelenk.Part0 = teil0
	gelenk.Part1 = teil1
	gelenk.C0 = c0
	gelenk.C1 = c1
	gelenk.Parent = teil0
end

local function bauePuppe(position)
	local puppe = Instance.new("Model")
	puppe.Name = "Trainingspuppe"

	local function koerperTeil(name, groesse, farbe)
		local teil = Instance.new("Part")
		teil.Name = name
		teil.Size = groesse
		teil.Color = farbe
		teil.TopSurface = Enum.SurfaceType.Smooth
		teil.BottomSurface = Enum.SurfaceType.Smooth
		teil.CFrame = CFrame.new(position)
		teil.Parent = puppe
		return teil
	end

	local haut = Color3.fromRGB(205, 185, 160)
	local wurzel = koerperTeil("HumanoidRootPart", Vector3.new(2, 2, 1), haut)
	wurzel.Transparency = 1
	wurzel.CanCollide = false
	local torso = koerperTeil("Torso", Vector3.new(2, 2, 1), Color3.fromRGB(170, 50, 50))
	local kopf = koerperTeil("Head", Vector3.new(2, 1, 1), haut)
	local kopfForm = Instance.new("SpecialMesh")
	kopfForm.MeshType = Enum.MeshType.Head
	kopfForm.Scale = Vector3.new(1.25, 1.25, 1.25)
	kopfForm.Parent = kopf
	local gesicht = Instance.new("Decal")
	gesicht.Name = "face"
	gesicht.Texture = "rbxasset://textures/face.png"
	gesicht.Parent = kopf
	local rechterArm = koerperTeil("Right Arm", Vector3.new(1, 2, 1), haut)
	local linkerArm = koerperTeil("Left Arm", Vector3.new(1, 2, 1), haut)
	local rechtesBein = koerperTeil("Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(50, 50, 60))
	local linkesBein = koerperTeil("Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(50, 50, 60))

	baueGelenk("RootJoint", wurzel, torso, CFrame.new(), CFrame.new())
	baueGelenk("Neck", torso, kopf, CFrame.new(0, 1, 0), CFrame.new(0, -0.5, 0))
	baueGelenk("Right Shoulder", torso, rechterArm, CFrame.new(1, 0.5, 0), CFrame.new(-0.5, 0.5, 0))
	baueGelenk("Left Shoulder", torso, linkerArm, CFrame.new(-1, 0.5, 0), CFrame.new(0.5, 0.5, 0))
	baueGelenk("Right Hip", torso, rechtesBein, CFrame.new(0.5, -1, 0), CFrame.new(0, 1, 0))
	baueGelenk("Left Hip", torso, linkesBein, CFrame.new(-0.5, -1, 0), CFrame.new(0, 1, 0))

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.MaxHealth = PUPPEN_LEBEN
	hum.Health = PUPPEN_LEBEN
	hum.DisplayName = "Trainingspuppe"
	hum.Parent = puppe

	puppe.PrimaryPart = wurzel
	puppe:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.rad(180), 0))
	puppe.Parent = arena
	pcall(function()
		wurzel:SetNetworkOwner(nil)
	end)
	return puppe
end

local function puppeAufstellen(position)
	local puppe = bauePuppe(position)
	local hum = holeHumanoid(puppe)
	local schonWeg = false
	local function neuStarten()
		if schonWeg then
			return
		end
		schonWeg = true
		task.delay(PUPPEN_RESPAWN, function()
			puppe:Destroy()
			puppeAufstellen(position)
		end)
	end
	hum.Died:Connect(neuStarten)
	-- falls die Puppe aus der Arena fliegt
	task.spawn(function()
		while not schonWeg and puppe.Parent do
			task.wait(2)
			local wurzel = holeWurzel(puppe)
			if not wurzel or wurzel.Position.Y < ARENA_MITTE.Y - 50 then
				neuStarten()
			end
		end
	end)
end

for i = 1, PUPPEN_ANZAHL do
	local x = (i - (PUPPEN_ANZAHL + 1) / 2) * 12
	puppeAufstellen(ARENA_MITTE + Vector3.new(x, 4, 10))
end

---------------------------------------------------------------------
-- 3. SCHLAG-ANIMATION (bewegt die Schultern per Code)
---------------------------------------------------------------------
local function holeSchultern(charakter)
	local hum = holeHumanoid(charakter)
	if hum and hum.RigType == Enum.HumanoidRigType.R15 then
		local rechts = charakter:FindFirstChild("RightUpperArm")
		local links = charakter:FindFirstChild("LeftUpperArm")
		return rechts and rechts:FindFirstChild("RightShoulder"), links and links:FindFirstChild("LeftShoulder"), "R15"
	else
		local torso = charakter:FindFirstChild("Torso")
		return torso and torso:FindFirstChild("Right Shoulder"), torso and torso:FindFirstChild("Left Shoulder"), "R6"
	end
end

local grundStellung = {} -- merkt sich die normale Armhaltung

local function schlagAnimation(charakter, rechteSeite, istFinisher)
	local rechts, links, typ = holeSchultern(charakter)
	local schulter = if rechteSeite then rechts else links
	if not schulter then
		return
	end
	if not grundStellung[schulter] then
		grundStellung[schulter] = schulter.C0
	end
	local normal = grundStellung[schulter]

	-- Arm nach vorne strecken (Finisher: höher, wie ein Aufwärtshaken)
	local winkel = math.rad(if istFinisher then 150 else 95)
	local drehung
	if typ == "R15" then
		drehung = CFrame.Angles(winkel, 0, 0)
	else
		drehung = CFrame.Angles(0, 0, if rechteSeite then winkel else -winkel)
	end

	local raus = TweenService:Create(
		schulter,
		TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ C0 = normal * drehung }
	)
	local zurueck = TweenService:Create(
		schulter,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ C0 = normal }
	)
	raus:Play()
	raus.Completed:Once(function()
		task.wait(0.05)
		if schulter.Parent then
			zurueck:Play()
		end
	end)
end

---------------------------------------------------------------------
-- 4. SCHLAGEN (Treffer, Schaden, Rückstoß)
---------------------------------------------------------------------
local trefferFilter = OverlapParams.new()
trefferFilter.FilterType = Enum.RaycastFilterType.Exclude

local function findeGegner(charakter, bereich, groesse)
	trefferFilter.FilterDescendantsInstances = { charakter }
	local gefunden, liste = {}, {}
	for _, teil in workspace:GetPartBoundsInBox(bereich, groesse, trefferFilter) do
		local modell = teil:FindFirstAncestorOfClass("Model")
		while modell and not modell:FindFirstChildOfClass("Humanoid") do
			modell = modell:FindFirstAncestorOfClass("Model")
		end
		if modell and not gefunden[modell] and lebtNoch(modell) then
			gefunden[modell] = true
			table.insert(liste, modell)
		end
	end
	return liste
end

local kampfDaten = {} -- pro Spieler: Combo-Zähler und Wartezeit

local function schlagen(spieler)
	local charakter = spieler.Character
	if not lebtNoch(charakter) then
		return
	end
	local daten = kampfDaten[spieler]
	local jetzt = os.clock()
	if jetzt < daten.bereitAb then
		return
	end

	if jetzt - daten.letzterSchlag > COMBO_ZEIT or daten.combo >= #SCHADEN then
		daten.combo = 0
	end
	daten.combo += 1
	daten.letzterSchlag = jetzt
	local nummer = daten.combo
	local istFinisher = nummer == #SCHADEN
	daten.bereitAb = jetzt + (if istFinisher then FINISHER_PAUSE else SCHLAG_PAUSE)

	-- Animation: rechts, links, rechts, und der Finisher mit rechts
	schlagAnimation(charakter, nummer % 2 == 1, istFinisher)

	local wurzel = holeWurzel(charakter)
	local richtung = wurzel.CFrame.LookVector * Vector3.new(1, 0, 1)
	richtung = if richtung.Magnitude > 0.1 then richtung.Unit else Vector3.new(0, 0, -1)

	task.delay(0.06, function()
		if not lebtNoch(charakter) then
			return
		end
		local bereich = wurzel.CFrame * CFrame.new(0, 0, -(REICHWEITE / 2 + 1))
		for _, gegner in findeGegner(charakter, bereich, Vector3.new(5, 6, REICHWEITE)) do
			local hum = holeHumanoid(gegner)
			local gegnerWurzel = holeWurzel(gegner)
			local schaden = SCHADEN[nummer]
			hum:TakeDamage(schaden)
			schadensZahl(gegner, schaden, istFinisher)

			-- kurz rot aufleuchten
			local leuchten = Instance.new("Highlight")
			leuchten.FillColor = Color3.fromRGB(255, 60, 60)
			leuchten.FillTransparency = 0.4
			leuchten.OutlineTransparency = 1
			leuchten.Parent = gegner
			Debris:AddItem(leuchten, 0.15)

			if istFinisher then
				schleudern(gegnerWurzel, richtung * RUECKSTOSS + Vector3.new(0, 30, 0), 0.2)
				effektKugel(gegnerWurzel.Position, Color3.fromRGB(255, 200, 60), 2, 9, 0.35)
			else
				schleudern(gegnerWurzel, richtung * 8, 0.1)
				effektKugel(gegnerWurzel.Position, Color3.new(1, 1, 1), 1, 4, 0.15)
			end
		end
	end)
end

---------------------------------------------------------------------
-- 5. SPIELER BEKOMMEN FÄUSTE
---------------------------------------------------------------------
local function gibFaeuste(spieler, charakter)
	local rucksack = spieler:WaitForChild("Backpack", 5)
	if not rucksack then
		return
	end
	local faeuste = Instance.new("Tool")
	faeuste.Name = "Fäuste"
	faeuste.RequiresHandle = false
	faeuste.CanBeDropped = false
	faeuste.ToolTip = "Tippen oder klicken zum Schlagen"
	faeuste.Activated:Connect(function()
		schlagen(spieler)
	end)
	faeuste.Parent = rucksack

	-- Fäuste gleich in die Hand nehmen
	local hum = charakter:WaitForChild("Humanoid", 5)
	if hum then
		task.wait(0.3)
		hum:EquipTool(faeuste)
	end
end

local function charakterGespawnt(spieler, charakter)
	if TELEPORTIEREN then
		task.wait(0.2)
		charakter:PivotTo(START_PUNKT)
	end
	gibFaeuste(spieler, charakter)
end

local function spielerKommt(spieler)
	kampfDaten[spieler] = { combo = 0, letzterSchlag = 0, bereitAb = 0 }
	spieler.CharacterAdded:Connect(function(charakter)
		charakterGespawnt(spieler, charakter)
	end)
	if spieler.Character then
		task.spawn(charakterGespawnt, spieler, spieler.Character)
	end
end

Spieler.PlayerAdded:Connect(spielerKommt)
for _, spieler in Spieler:GetPlayers() do
	task.spawn(spielerKommt, spieler)
end
Spieler.PlayerRemoving:Connect(function(spieler)
	kampfDaten[spieler] = nil
end)

print("Kampf-Arena ist bereit! Nimm die Fäuste und hau die Puppen um.")
