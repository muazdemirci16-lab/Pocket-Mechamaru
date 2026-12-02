-- Baut die Arena per Code, damit das Spiel ohne Roblox Studio entstehen kann.
-- Läuft einmal beim Serverstart.

local Lighting = game:GetService("Lighting")

local ACCENT = Color3.fromRGB(80, 200, 255)

local arena = Instance.new("Folder")
arena.Name = "Arena"

local function part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		if key ~= "ClassName" and key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	p.Parent = props.Parent or arena
	return p
end

-- Boden
part({
	Name = "Boden",
	Size = Vector3.new(400, 4, 400),
	CFrame = CFrame.new(0, -2, 0),
	Material = Enum.Material.Grass,
	Color = Color3.fromRGB(58, 92, 62),
})

-- Runde Kampffläche mit leuchtendem Rand
local FLAT = CFrame.Angles(0, 0, math.rad(90))
part({
	Name = "Rand",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.9, 166, 166),
	CFrame = CFrame.new(0, 0.45, 0) * FLAT,
	Material = Enum.Material.Neon,
	Color = ACCENT,
})
part({
	Name = "Kampfflaeche",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(1, 160, 160),
	CFrame = CFrame.new(0, 0.5, 0) * FLAT,
	Material = Enum.Material.Slate,
	Color = Color3.fromRGB(70, 72, 82),
})

-- Säulen als Deckung
for i = 0, 5 do
	local angle = math.rad(i * 60 + 30)
	local pos = Vector3.new(math.cos(angle) * 55, 0, math.sin(angle) * 55)
	part({
		Name = "Saeule",
		Size = Vector3.new(7, 28, 7),
		CFrame = CFrame.new(pos + Vector3.new(0, 15, 0)),
		Material = Enum.Material.Basalt,
		Color = Color3.fromRGB(45, 45, 52),
	})
	part({
		Name = "SaeulenLicht",
		Size = Vector3.new(7.4, 1, 7.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 29.5, 0)),
		Material = Enum.Material.Neon,
		Color = ACCENT,
	})
end

-- Ein paar Felsen
local rocks = {
	{ Vector3.new(25, 0, -10), Vector3.new(8, 5, 6), 20 },
	{ Vector3.new(-30, 0, 18), Vector3.new(6, 4, 9), -35 },
	{ Vector3.new(5, 0, 35), Vector3.new(10, 3, 5), 70 },
	{ Vector3.new(-12, 0, -38), Vector3.new(5, 6, 5), 10 },
}
for _, rock in rocks do
	local pos, size, rot = rock[1], rock[2], rock[3]
	part({
		Name = "Fels",
		Size = size,
		CFrame = CFrame.new(pos + Vector3.new(0, 1 + size.Y / 2, 0)) * CFrame.Angles(0, math.rad(rot), 0),
		Material = Enum.Material.Rock,
		Color = Color3.fromRGB(95, 92, 88),
	})
end

-- Startpunkte in der Arena
for i = 0, 3 do
	local angle = math.rad(i * 90)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Start"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 3 -- Sekunden Schutzschild nach dem Spawnen
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(math.cos(angle) * 40, 1.2, math.sin(angle) * 40)
	spawn.Material = Enum.Material.Neon
	spawn.Color = ACCENT
	spawn.Transparency = 0.5
	spawn.CanCollide = false
	spawn.TopSurface = Enum.SurfaceType.Smooth
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = arena
end

-- Trainingsbereich mit Puppen
part({
	Name = "Trainingsplatz",
	Size = Vector3.new(50, 1, 24),
	CFrame = CFrame.new(0, 0.5, 112),
	Material = Enum.Material.WoodPlanks,
	Color = Color3.fromRGB(120, 90, 60),
})

local sign = part({
	Name = "Schild",
	Size = Vector3.new(22, 6, 1),
	CFrame = CFrame.new(0, 9, 125),
	Material = Enum.Material.SmoothPlastic,
	Color = Color3.fromRGB(30, 30, 36),
})
local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Front
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = 40
gui.Parent = sign
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Text = "TRAININGSPUPPEN"
label.TextScaled = true
label.Font = Enum.Font.GothamBlack
label.TextColor3 = ACCENT
label.Parent = gui

local dummySpawns = Instance.new("Folder")
dummySpawns.Name = "DummySpawns"
dummySpawns.Parent = arena
for i, x in { -14, 0, 14 } do
	part({
		Name = "PuppenPlatz" .. i,
		Size = Vector3.new(4, 0.2, 4),
		CFrame = CFrame.new(x, 1.1, 112),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 90, 90),
		CanCollide = false,
		Parent = dummySpawns,
	})
end

-- Unsichtbare Wände am Rand der Welt
for _, wall in
	{
		{ Vector3.new(0, 50, 200), Vector3.new(400, 100, 2) },
		{ Vector3.new(0, 50, -200), Vector3.new(400, 100, 2) },
		{ Vector3.new(200, 50, 0), Vector3.new(2, 100, 400) },
		{ Vector3.new(-200, 50, 0), Vector3.new(2, 100, 400) },
	}
do
	part({
		Name = "Wand",
		Size = wall[2],
		CFrame = CFrame.new(wall[1]),
		Transparency = 1,
		CanQuery = false,
	})
end

arena.Parent = workspace

-- Licht und Stimmung
Lighting.ClockTime = 17.2
Lighting.Brightness = 2.5
Lighting.OutdoorAmbient = Color3.fromRGB(120, 120, 140)

local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.32
atmosphere.Haze = 1.5
atmosphere.Color = Color3.fromRGB(200, 170, 150)
atmosphere.Decay = Color3.fromRGB(110, 90, 120)
atmosphere.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.6
bloom.Size = 30
bloom.Threshold = 1.6
bloom.Parent = Lighting

local color = Instance.new("ColorCorrectionEffect")
color.Saturation = 0.15
color.Contrast = 0.08
color.Parent = Lighting
