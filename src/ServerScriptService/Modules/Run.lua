--[[
	Run
	The state of one try. It dies with the player: blood, blade, posture.
	Nothing here is saved to DataStore.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local SwordData = require(ReplicatedStorage:WaitForChild("SwordData"))

local Run = {}
Run.active = {}

local function blank(maxPosture)
	local posture = maxPosture or Config.MaxPosture
	return {
		blood = 0,
		kills = 0,
		swordId = "Basic",
		posture = posture,
		maxPosture = posture,
		parryUntil = 0,
		parryReadyAt = 0,
		staggerUntil = 0,
		nextAttackAt = 0,
		lastHitAt = 0,
	}
end

function Run.get(player)
	local state = Run.active[player]
	if not state then
		state = blank()
		Run.active[player] = state
	end
	return state
end

function Run.reset(player, maxPosture)
	local state = blank(maxPosture)
	Run.active[player] = state
	return state
end

function Run.sword(player)
	return SwordData.get(Run.get(player).swordId)
end

function Run.release(player)
	Run.active[player] = nil
end

return Run
