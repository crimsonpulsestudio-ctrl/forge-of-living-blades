--[[
	Dungeon
	Builds three connected rooms, the doors, the forge and the blood altars.
	Room 2 and room 3 hold enemies. A closed door opens when its room is clear.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Modules = script.Parent
local Combat = require(Modules.Combat)
local Progress = require(Modules.Progress)
local Net = require(Modules.Net)

local Dungeon = {}
Dungeon.world = nil

local FLOOR_LENGTH = 180
local ROOM_DEPTH = 60

local SPAWNS = {
	[2] = {
		{ position = Vector3.new(10, 3, -74), boss = false },
		{ position = Vector3.new(-10, 3, -92), boss = false },
		{ position = Vector3.new(0, 3, -108), boss = false },
	},
	[3] = {
		{ position = Vector3.new(0, 4, -150), boss = true },
	},
}

local function makePart(name, size, position, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.Color = color
	part.Material = material or Enum.Material.Slate
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function setDoor(door, open)
	if not door then
		return
	end
	door.CanCollide = not open
	if open then
		door.Transparency = 0.85
		door.Color = Color3.fromRGB(60, 220, 140)
	else
		door.Transparency = 0
		door.Color = Color3.fromRGB(120, 30, 40)
	end
end

local function buildWorld()
	local folder = Instance.new("Folder")
	folder.Name = "Dungeon"
	folder.Parent = workspace

	local stone = Color3.fromRGB(38, 36, 44)
	makePart("Floor", Vector3.new(60, 2, FLOOR_LENGTH), Vector3.new(0, -1, -90), stone, Enum.Material.Slate, folder)
	makePart("WallLeft", Vector3.new(2, 16, FLOOR_LENGTH), Vector3.new(-31, 7, -90), stone, Enum.Material.Slate, folder)
	makePart("WallRight", Vector3.new(2, 16, FLOOR_LENGTH), Vector3.new(31, 7, -90), stone, Enum.Material.Slate, folder)
	makePart("WallBack", Vector3.new(60, 16, 2), Vector3.new(0, 7, 0), stone, Enum.Material.Slate, folder)
	makePart("WallFront", Vector3.new(60, 16, 2), Vector3.new(0, 7, -180), stone, Enum.Material.Slate, folder)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Entrance"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(0, 0.5, -14)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Color = Color3.fromRGB(92, 82, 58)
	spawn.Parent = folder

	local doors = {}
	doors[1] = makePart("Door1", Vector3.new(60, 16, 4), Vector3.new(0, 7, -ROOM_DEPTH), Color3.fromRGB(120, 30, 40), Enum.Material.Neon, folder)
	doors[2] = makePart("Door2", Vector3.new(60, 16, 4), Vector3.new(0, 7, -ROOM_DEPTH * 2), Color3.fromRGB(120, 30, 40), Enum.Material.Neon, folder)

	local forge = makePart("Forge", Vector3.new(6, 4, 6), Vector3.new(20, 2, -24), Color3.fromRGB(62, 60, 70), Enum.Material.Metal, folder)
	local forgeCore = makePart("ForgeCore", Vector3.new(2.5, 1.2, 2.5), Vector3.new(20, 4.6, -24), Color3.fromRGB(255, 130, 40), Enum.Material.Neon, folder)
	local glow = Instance.new("PointLight")
	glow.Brightness = 3
	glow.Range = 26
	glow.Color = Color3.fromRGB(255, 150, 70)
	glow.Parent = forgeCore

	local altars = {}
	altars[2] = makePart("BloodAltar2", Vector3.new(5, 3, 5), Vector3.new(-20, 1.5, -80), Color3.fromRGB(96, 22, 34), Enum.Material.Marble, folder)
	altars[3] = makePart("BloodAltar3", Vector3.new(5, 3, 5), Vector3.new(20, 1.5, -160), Color3.fromRGB(96, 22, 34), Enum.Material.Marble, folder)
	for _, altar in pairs(altars) do
		local altarGlow = Instance.new("PointLight")
		altarGlow.Brightness = 1.5
		altarGlow.Range = 18
		altarGlow.Color = Color3.fromRGB(255, 90, 100)
		altarGlow.Parent = altar
	end

	local rooms = {}
	for number = 1, Config.MaxRoom do
		rooms[number] = {
			number = number,
			cleared = number == 1,
		}
	end

	return {
		folder = folder,
		spawn = spawn,
		doors = doors,
		forge = forge,
		forgeCore = forgeCore,
		altars = altars,
		rooms = rooms,
	}
end

function Dungeon.spawnEnemies()
	for roomNumber, list in pairs(SPAWNS) do
		for _, entry in ipairs(list) do
			Combat.spawnEnemy(entry.position, roomNumber, entry.boss)
		end
	end
end

function Dungeon.build()
	local world = buildWorld()
	Dungeon.world = world
	Dungeon.spawnEnemies()
	setDoor(world.doors[1], true)
	setDoor(world.doors[2], false)
	return world
end

function Dungeon.resetWorld(player)
	if not Dungeon.world then
		return
	end
	Combat.clearEnemies()
	Dungeon.spawnEnemies()
	for number, room in pairs(Dungeon.world.rooms) do
		room.cleared = number == 1
	end
	setDoor(Dungeon.world.doors[1], true)
	setDoor(Dungeon.world.doors[2], false)
	if player then
		Net.notify(player, "Dungeon reset. Blood is lost, ichor stays.", Net.COLOR_INFO)
	end
end

local function completeRun()
	for _, player in ipairs(Players:GetPlayers()) do
		Progress.load(player).runs = Progress.load(player).runs + 1
		Progress.save(player, true)
		Net.notify(player, "THE WARDEN FALLS. Run complete.", Net.COLOR_OK)
	end
	task.delay(10, function()
		Dungeon.resetWorld(nil)
		for _, player in ipairs(Players:GetPlayers()) do
			Net.notify(player, "The dungeon breathes again.", Net.COLOR_INFO)
		end
	end)
end

function Dungeon.step()
	local world = Dungeon.world
	if not world then
		return
	end

	for number = 2, Config.MaxRoom do
		local room = world.rooms[number]
		if room and not room.cleared and Combat.roomCleared(number) then
			room.cleared = true
			setDoor(world.doors[number], true)

			local reward = Config.IchorPerRoom
			if number == Config.MaxRoom then
				reward = reward + Config.IchorPerBoss
			end
			for _, player in ipairs(Players:GetPlayers()) do
				Progress.addIchor(player, reward)
				Net.notify(player, "+" .. reward .. " ICHOR", Net.COLOR_INFO)
			end

			if number == Config.MaxRoom then
				completeRun()
			end
		end
	end
end

return Dungeon
