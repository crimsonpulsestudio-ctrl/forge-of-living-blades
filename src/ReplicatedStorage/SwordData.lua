--[[
	SwordData
	Every blade is a full fighting style, not only a damage number.

	reach    - studs the cut reaches
	arc      - degrees of the cut, wide arc hits several enemies
	damage   - health damage
	posture  - posture damage on the enemy
	parry    - parry window multiplier (0.6 = short, 1.0 = long)
	swing    - seconds between two attacks
	hits     - number of cuts per press
	slow     - true = the cut slows the enemy
	bloodCost - blood you pay at a blood altar, per run
	ichorCost - ichor you pay at the forge, permanent
]]

local SwordData = {}

local Swords = {
	Basic = {
		name = "First Breath",
		desc = "Balanced. The longest parry window.",
		reach = 9,
		arc = 80,
		damage = 18,
		posture = 22,
		parry = 1.0,
		swing = 0.55,
		bloodCost = 0,
		ichorCost = 0,
		color = Color3.fromRGB(206, 208, 216),
	},
	Ember = {
		name = "Ember Edge",
		desc = "Heavy cuts. Short parry window. Good attack, weak guard.",
		reach = 9,
		arc = 65,
		damage = 27,
		posture = 36,
		parry = 0.6,
		swing = 0.72,
		bloodCost = 16,
		ichorCost = 10,
		color = Color3.fromRGB(240, 110, 50),
	},
	Frost = {
		name = "Frost Vigil",
		desc = "Wide sweep that slows. Low damage, strong control.",
		reach = 11,
		arc = 160,
		damage = 12,
		posture = 14,
		parry = 0.9,
		swing = 0.62,
		slow = true,
		bloodCost = 16,
		ichorCost = 10,
		color = Color3.fromRGB(120, 200, 245),
	},
	Echo = {
		name = "Echo Thorn",
		desc = "Two fast cuts per press. Best for hit and run.",
		reach = 8,
		arc = 70,
		damage = 11,
		posture = 12,
		parry = 0.8,
		swing = 0.34,
		hits = 2,
		hitDelay = 0.13,
		bloodCost = 22,
		ichorCost = 14,
		color = Color3.fromRGB(170, 130, 240),
	},
}

SwordData.order = { "Basic", "Ember", "Frost", "Echo" }

for id, sword in pairs(Swords) do
	sword.id = id
	sword.hits = sword.hits or 1
	sword.hitDelay = sword.hitDelay or 0
	sword.slow = sword.slow or false
end

function SwordData.get(id)
	return Swords[id] or Swords.Basic
end

function SwordData.all()
	return Swords
end

return SwordData
