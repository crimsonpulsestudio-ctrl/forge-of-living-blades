--[[
	Config
	Tuning values for Forge of Living Blades.
	Change numbers here. All modules read this table.
]]

local Config = {}

-- Posture (guard) of the player
Config.MaxPosture = 100
Config.PostureRegenDelay = 1.2 -- seconds after a hit before posture grows again
Config.PostureRegenPerSecond = 18

-- Parry
Config.ParryWindow = 0.22 -- base seconds your guard is active at one press
Config.ParryCooldown = 0.5
Config.ParryPostureRestore = 35 -- posture you win back on a good parry
Config.ParryPostureBreak = 55 -- posture you take from the enemy on a good parry

-- Stagger
Config.StaggerTime = 2.0 -- seconds an enemy stays broken
Config.PlayerStaggerTime = 1.5
Config.ExecuteMultiplier = 3 -- damage multiplier on a broken enemy

-- Rewards
Config.BloodPerKill = 6
Config.BloodPerBoss = 20
Config.IchorPerRoom = 4
Config.IchorPerBoss = 10

-- Run
Config.MaxRoom = 3
Config.StateInterval = 0.2 -- how often the server sends state to the client

-- Permanent upgrades (ichor)
Config.MasteryMax = 5
Config.MasteryParryBonus = 0.02 -- extra parry window per level, as a fraction
Config.MasteryPostureBonus = 0.06 -- extra posture damage per level
Config.MasteryGuardBonus = 0.06 -- extra player max posture per level

function Config.MasteryCost(level)
	return 6 + level * 4
end

return Config
