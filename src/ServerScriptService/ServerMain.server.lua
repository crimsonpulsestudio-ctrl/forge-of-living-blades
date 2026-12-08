--[[
	ServerMain
	Start order: build the world, place the altars, connect players, run the loop.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Modules = script.Parent:WaitForChild("Modules")
local Combat = require(Modules.Combat)
local Dungeon = require(Modules.Dungeon)
local Altar = require(Modules.Altar)
local Net = require(Modules.Net)
local Run = require(Modules.Run)
local Progress = require(Modules.Progress)

Players.RespawnTime = 3

Combat.onRunReset = function()
	Dungeon.resetWorld(nil)
end

local world = Dungeon.build()
Altar.setup(world)

Net.Parry.OnServerEvent:Connect(function(player)
	Combat.parry(player)
end)

local function onPlayerAdded(player)
	Progress.load(player)

	player.CharacterAdded:Connect(function(character)
		Combat.setupPlayer(player, character)
	end)
	if player.Character then
		Combat.setupPlayer(player, player.Character)
	end

	Net.notify(player, "Click to cut. F to parry. Break posture, then execute.", Net.COLOR_INFO)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Progress.release(player)
	Run.release(player)
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		Progress.save(player, true)
	end
end)

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	Combat.step(dt)
	Dungeon.step()

	accumulator = accumulator + dt
	if accumulator >= Config.StateInterval then
		accumulator = 0
		for _, player in ipairs(Players:GetPlayers()) do
			Combat.pushState(player)
		end
	end
end)

print("[Forge] Dungeon ready. " .. tostring(#Combat.enemies) .. " enemies placed.")
