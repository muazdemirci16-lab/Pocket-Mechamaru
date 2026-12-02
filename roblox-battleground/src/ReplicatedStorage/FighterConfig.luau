-- Alle Werte des Kämpfers an einem Ort.
-- Hier kannst du Namen, Schaden, Cooldowns und Farben ändern, ohne das Kampfsystem anzufassen.

local Config = {}

Config.FighterName = "Klingenkrieger"

-- Farben des Kämpfers (Schwert-Leuchten, Energiestoß, Effekte)
Config.AccentColor = Color3.fromRGB(80, 200, 255)
Config.UltColor = Color3.fromRGB(255, 205, 70)

-- Bewegung
Config.WalkSpeed = 18
Config.BlockWalkSpeed = 8
Config.StunWalkSpeed = 4

-- Block: so viel Schaden wird von vorne abgefangen (0.8 = 80 %)
Config.BlockReduction = 0.8

-- Combo verfällt, wenn so lange (Sekunden) kein Schlag kommt
Config.ComboResetTime = 1.2

-- Ultimate-Leiste
Config.UltMax = 100
Config.UltGainDealt = 1.2 -- pro Schadenspunkt, den du austeilst
Config.UltGainTaken = 0.4 -- pro Schadenspunkt, den du einsteckst

-- Zielhilfe: dreht dich zum nächsten Gegner in dieser Reichweite (wichtig fürs Handy)
Config.AimAssistRange = 16

-- Trainingspuppen
Config.DummyHealth = 150
Config.DummyRespawnTime = 4

Config.Moves = {
	M1 = {
		Name = "Schlag",
		Cooldown = 0.38,
		FinisherCooldown = 1.1,
		Damage = { 5, 5, 6, 9 },
		Stun = 0.45,
		FinisherStun = 0.9,
		Range = 6,
		FinisherKnockback = 55,
	},
	Blast = {
		Name = "Energiestoß",
		Cooldown = 6,
		Damage = 14,
		Speed = 90,
		HitRadius = 2.5,
		ExplosionRadius = 7,
		MaxDistance = 120,
		Stun = 0.6,
		Knockback = 35,
	},
	Dash = {
		Name = "Sturmschnitt",
		Cooldown = 8,
		Damage = 12,
		Speed = 95,
		Duration = 0.28,
		Stun = 0.8,
		Knockback = 30,
	},
	Uppercut = {
		Name = "Himmelsschlag",
		Cooldown = 10,
		Damage = 10,
		Range = 6,
		Launch = 75,
		Stun = 1.0,
	},
	Ultimate = {
		Name = "Sternenklinge",
		Cooldown = 2,
		Damage = 35,
		Radius = 18,
		Knockback = 90,
		Stun = 1.5,
	},
}

return Config
