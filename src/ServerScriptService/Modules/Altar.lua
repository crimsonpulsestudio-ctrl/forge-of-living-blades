--[[
	Altar
	Two kinds of upgrade:
	  Forge (room 1)      - spend ichor. Permanent. Survives death.
	  Blood altar (rooms) - spend blood. Only for this run.
	One small part per option, because a part shows only one prompt at a time.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local SwordData = require(ReplicatedStorage:WaitForChild("SwordData"))

local Modules = script.Parent
local Run = require(Modules.Run)
local Progress = require(Modules.Progress)
local Combat = require(Modules.Combat)
local Net = require(Modules.Net)

local Altar = {}

-- One controller part per option, placed in a row beside the base part.
local function addOption(base, index, label, offset)
	local part = Instance.new("Part")
	part.Name = "Option" .. index
	part.Size = Vector3.new(3, 2, 3)
	part.Position = base.Position + offset
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Metal
	part.Color = Color3.fromRGB(70, 68, 78)
	part.Parent = base.Parent

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = label
	prompt.ObjectText = ""
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	return prompt
end

local function refreshPostureCap(player)
	local profile = Progress.load(player)
	local state = Run.get(player)
	local maxPosture = Config.MaxPosture * (1 + profile.mastery * Config.MasteryGuardBonus)
	state.maxPosture = maxPosture
	if state.posture > maxPosture then
		state.posture = maxPosture
	end
end

local function buyMastery(player)
	local profile = Progress.load(player)
	if profile.mastery >= Config.MasteryMax then
		Net.notify(player, "Mastery is already at the top", Net.COLOR_ERROR)
		return
	end
	local cost = Config.MasteryCost(profile.mastery)
	if profile.ichor < cost then
		Net.notify(player, "Need " .. cost .. " ichor, you have " .. profile.ichor, Net.COLOR_ERROR)
		return
	end
	profile.ichor = profile.ichor - cost
	profile.mastery = profile.mastery + 1
	Progress.save(player, true)
	refreshPostureCap(player)
	Combat.pushState(player)
	Net.notify(player, "Mastery " .. profile.mastery .. ". Parry window and posture improved.", Net.COLOR_OK)
end

local function buyBlueprint(player, swordId)
	local sword = SwordData.get(swordId)
	local profile = Progress.load(player)
	if profile.unlocked[swordId] then
		Net.notify(player, "You already know this blueprint", Net.COLOR_ERROR)
		return
	end
	if profile.ichor < sword.ichorCost then
		Net.notify(player, "Need " .. sword.ichorCost .. " ichor, you have " .. profile.ichor, Net.COLOR_ERROR)
		return
	end
	profile.ichor = profile.ichor - sword.ichorCost
	profile.unlocked[swordId] = true
	Progress.save(player, true)
	Combat.pushState(player)
	Net.notify(player, "Blueprint learned: " .. sword.name, Net.COLOR_OK)
end

local function reforge(player, swordId)
	local success, message = Combat.reforge(player, swordId)
	if success then
		Net.notify(player, "Reforged: " .. message, Net.COLOR_OK)
	else
		Net.notify(player, message, Net.COLOR_ERROR)
	end
end

function Altar.setup(world)
	if not world or not world.forge then
		return
	end

	-- Forge: permanent upgrades, paid with ichor.
	local forgeOptions = {
		{ id = "mastery", label = "Temper: Mastery +1", cost = 0 },
	}
	for _, swordId in ipairs(SwordData.order) do
		local sword = SwordData.get(swordId)
		if sword.ichorCost > 0 then
			table.insert(forgeOptions, { id = swordId, label = "Blueprint: " .. sword.name, cost = sword.ichorCost })
		end
	end

	for index, option in ipairs(forgeOptions) do
		local offset = Vector3.new(-0.5 + (index - 1) * 4, 0, 8)
		local prompt = addOption(world.forge, index, option.label, offset)
		prompt.Triggered:Connect(function(player)
			if option.id == "mastery" then
				buyMastery(player)
			else
				buyBlueprint(player, option.id)
			end
		end)
	end

	-- Blood altars: a new blade for this run only, paid with blood.
	for roomNumber, altar in pairs(world.altars) do
		local index = 0
		for _, swordId in ipairs(SwordData.order) do
			local sword = SwordData.get(swordId)
			if sword.bloodCost > 0 then
				index = index + 1
				local offset = Vector3.new(-4 + (index - 1) * 4, 0, 5)
				local label = "Reforge " .. sword.name .. " (" .. sword.bloodCost .. " blood)"
				local prompt = addOption(altar, roomNumber * 10 + index, label, offset)
				prompt.Triggered:Connect(function(player)
					reforge(player, swordId)
				end)
			end
		end
	end
end

return Altar
