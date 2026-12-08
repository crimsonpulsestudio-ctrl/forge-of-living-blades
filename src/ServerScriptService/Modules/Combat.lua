--[[
	Combat
	Server side of the fight: attacks, parry, posture, stagger, blood, reforging.
	The client only asks to parry. The server decides every hit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local SwordData = require(ReplicatedStorage:WaitForChild("SwordData"))

local Modules = script.Parent
local Run = require(Modules.Run)
local Progress = require(Modules.Progress)
local Enemy = require(Modules.Enemy)
local Net = require(Modules.Net)

local Combat = {}

Combat.enemies = {}
Combat.onRunReset = nil -- ServerMain sets this to reset the dungeon

local roomCounts = {}
local pendingReset = {}

local function masteryOf(player)
	return Progress.load(player).mastery
end

local function parryWindow(player)
	local sword = Run.sword(player)
	local bonus = 1 + masteryOf(player) * Config.MasteryParryBonus
	return Config.ParryWindow * sword.parry * bonus
end

local function findTarget(enemy)
	local origin = enemy.core.Position
	local best = nil
	local bestDistance = enemy.aggroRange
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if character then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart")
			if humanoid and root and humanoid.Health > 0 then
				local distance = (root.Position - origin).Magnitude
				if distance < bestDistance then
					best = player
					bestDistance = distance
				end
			end
		end
	end
	return best
end

local function rewardKill(player, enemy)
	local state = Run.get(player)
	local blood = Config.BloodPerKill
	if enemy.isBoss then
		blood = Config.BloodPerBoss
	end
	state.blood = state.blood + blood
	state.kills = state.kills + 1
	Net.notify(player, "+" .. blood .. " BLOOD", Net.COLOR_INFO)
	Combat.pushState(player)
end

local function staggerPlayer(player, enemy)
	local state = Run.get(player)
	state.posture = 0
	state.staggerUntil = os.clock() + Config.PlayerStaggerTime
	state.lastHitAt = os.clock()
	Net.notify(player, "GUARD BROKEN", Net.COLOR_ERROR)
end

-- One enemy strike. A parry wins if the guard is active AND you face the enemy.
local function resolveStrike(enemy, target)
	local character = target.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	local state = Run.get(target)
	local now = os.clock()

	local offset = enemy.core.Position - root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local facing = true
	if flat.Magnitude > 0.5 then
		facing = root.CFrame.LookVector:Dot(flat.Unit) > 0.15
	end

	local guardUp = now <= state.parryUntil and now > state.staggerUntil

	if guardUp and facing then
		local postureDamage = Config.ParryPostureBreak * (1 + masteryOf(target) * Config.MasteryPostureBonus)
		local result = Enemy.damage(enemy, 0, postureDamage, nil)
		state.posture = math.min(state.maxPosture, state.posture + Config.ParryPostureRestore)
		Enemy.push(enemy, flat, 7)
		if result == "staggered" then
			Net.notify(target, "PARRY - POSTURE BROKEN", Net.COLOR_OK)
		else
			enemy.phase = "recover"
			enemy.timer = 1.3
			Net.notify(target, "PARRY", Net.COLOR_OK)
		end
		return
	end

	local damage = enemy.damage
	if now < state.staggerUntil then
		damage = damage * 1.5
	end
	humanoid:TakeDamage(damage)
	state.posture = state.posture - enemy.postureDamage
	state.lastHitAt = now
	if state.posture <= 0 then
		staggerPlayer(target, enemy)
	else
		Net.notify(target, "-" .. math.floor(damage) .. " HEALTH", Net.COLOR_ERROR)
	end
end

local function performHit(player, sword, damageScale, postureBonus)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return 0
	end

	local look = root.CFrame.LookVector
	local arcLimit = math.cos(math.rad(sword.arc * 0.5))
	local hits = 0

	for _, enemy in ipairs(Combat.enemies) do
		if enemy.phase ~= "dead" and enemy.core and enemy.core.Parent then
			local offset = enemy.core.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local distance = flat.Magnitude
			if distance <= sword.reach + 3 then
				local facing = 1
				if distance > 0.5 then
					facing = look:Dot(flat.Unit)
				end
				if facing >= arcLimit then
					hits = hits + 1
					local result = Enemy.damage(enemy, sword.damage * damageScale, sword.posture * damageScale * postureBonus, sword)
					if result == "killed" then
						rewardKill(player, enemy)
					elseif result == "staggered" then
						Net.notify(player, "POSTURE BROKEN - EXECUTE", Net.COLOR_OK)
					end
				end
			end
		end
	end
	return hits
end

function Combat.attack(player)
	local state = Run.get(player)
	local now = os.clock()
	if now < state.nextAttackAt or now < state.staggerUntil then
		return
	end
	local sword = Run.sword(player)
	state.nextAttackAt = now + sword.swing
	local postureBonus = 1 + masteryOf(player) * Config.MasteryPostureBonus

	performHit(player, sword, 1, postureBonus)

	if sword.hits > 1 then
		task.delay(sword.hitDelay, function()
			if player.Parent and player.Character then
				performHit(player, sword, 0.9, postureBonus)
			end
		end)
	end
end

function Combat.parry(player)
	local state = Run.get(player)
	local now = os.clock()
	if now < state.parryReadyAt or now < state.staggerUntil then
		return
	end
	state.parryUntil = now + parryWindow(player)
	state.parryReadyAt = now + Config.ParryCooldown
end

function Combat.spawnEnemy(position, room, isBoss)
	local enemy = Enemy.spawn(position, room, isBoss)
	enemy.room = room
	table.insert(Combat.enemies, enemy)
	roomCounts[room] = (roomCounts[room] or 0) + 1
	return enemy
end

function Combat.clearEnemies()
	for _, enemy in ipairs(Combat.enemies) do
		if enemy.model then
			enemy.model:Destroy()
		end
	end
	Combat.enemies = {}
	roomCounts = {}
end

function Combat.roomCleared(room)
	local count = roomCounts[room] or 0
	if count == 0 then
		return false
	end
	for _, enemy in ipairs(Combat.enemies) do
		if enemy.room == room and enemy.phase ~= "dead" then
			return false
		end
	end
	return true
end

local function makeSwordTool(player, sword)
	local tool = Instance.new("Tool")
	tool.Name = sword.name
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("LivingBlade", true)
	tool.Grip = CFrame.new(0, -1.6, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 4.2, 0.45)
	handle.Color = sword.color
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Parent = tool

	tool.Activated:Connect(function()
		Combat.attack(player)
	end)
	return tool
end

local function clearSwords(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("LivingBlade") then
				item:Destroy()
			end
		end
	end
	local character = player.Character
	if character then
		for _, item in ipairs(character:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("LivingBlade") then
				item:Destroy()
			end
		end
	end
end

function Combat.refreshSword(player)
	local character = player.Character
	if not character then
		return
	end
	clearSwords(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local tool = makeSwordTool(player, Run.sword(player))
	tool.Parent = backpack
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:EquipTool(tool)
	end
end

function Combat.reforge(player, swordId)
	local state = Run.get(player)
	local profile = Progress.load(player)
	local sword = SwordData.all()[swordId]

	if not sword then
		return false, "That blade does not exist"
	end
	if not profile.unlocked[swordId] then
		return false, "Blueprint locked. Unlock it at the forge."
	end
	if state.swordId == swordId then
		return false, "You already hold that blade"
	end
	if state.blood < sword.bloodCost then
		return false, "Need " .. sword.bloodCost .. " blood, you have " .. state.blood
	end

	state.blood = state.blood - sword.bloodCost
	state.swordId = swordId
	Combat.refreshSword(player)
	Combat.pushState(player)
	return true, sword.name
end

function Combat.pushState(player)
	if not player.Parent then
		return
	end
	local state = Run.get(player)
	local profile = Progress.load(player)
	local sword = Run.sword(player)
	local now = os.clock()
	Net.State:FireClient(player, {
		blood = state.blood,
		kills = state.kills,
		posture = state.posture,
		maxPosture = state.maxPosture,
		parryReady = now >= state.parryReadyAt and now >= state.staggerUntil,
		staggered = now < state.staggerUntil,
		sword = sword.name,
		swordDesc = sword.desc,
		ichor = profile.ichor,
		mastery = profile.mastery,
	})
end

function Combat.setupPlayer(player, character)
	character = character or player.Character
	if not character then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)

	local profile = Progress.load(player)
	local maxPosture = Config.MaxPosture * (1 + profile.mastery * Config.MasteryGuardBonus)

	if pendingReset[player] then
		pendingReset[player] = nil
		Run.reset(player, maxPosture)
		if Combat.onRunReset then
			Combat.onRunReset(player)
		end
		Net.notify(player, "New run. The forge remembers your ichor.", Net.COLOR_INFO)
	else
		local state = Run.get(player)
		state.maxPosture = maxPosture
		state.posture = math.min(state.posture, maxPosture)
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			pendingReset[player] = true
		end)
	end

	Combat.refreshSword(player)
	Combat.pushState(player)
end

local function regenPosture(player, dt, now)
	local state = Run.active[player]
	if not state then
		return
	end
	if now < state.staggerUntil then
		return
	end
	if now - state.lastHitAt < Config.PostureRegenDelay then
		return
	end
	if state.posture < state.maxPosture then
		state.posture = math.min(state.maxPosture, state.posture + Config.PostureRegenPerSecond * dt)
	end
end

function Combat.step(dt)
	local now = os.clock()
	local ctx = {
		now = now,
		findTarget = findTarget,
		onStrike = resolveStrike,
	}

	for _, enemy in ipairs(Combat.enemies) do
		Enemy.update(enemy, dt, ctx)
	end

	for index = #Combat.enemies, 1, -1 do
		local enemy = Combat.enemies[index]
		if enemy.phase == "dead" and now > enemy.removeAt then
			if enemy.model then
				enemy.model:Destroy()
			end
			table.remove(Combat.enemies, index)
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		regenPosture(player, dt, now)
	end
end

return Combat
