--[[
	Enemy
	Builds a Husk from parts and runs its simple brain:
	idle -> chase -> telegraph -> strike -> recover.
	The red blade during the telegraph is the parry signal.
	Enemies have no Humanoid, so physics cannot fight the movement code.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Enemy = {}

local AGGRO_RANGE = 60
local ATTACK_RANGE = 9
local TELEGRAPH_TIME = 0.6
local RECOVER_TIME = 1.0
local STAGGER_RECOVER_POSTURE = 0.65
local POSTURE_REGEN = 9
local POSTURE_HOLD = 1.5
local SLOW_MULTIPLIER = 0.45

local STEEL = Color3.fromRGB(180, 180, 190)
local DANGER = Color3.fromRGB(255, 90, 80)
local END = Color3.fromRGB(90, 20, 30)

local function makeBar(enemy, scale)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Bar"
	billboard.Size = UDim2.new(0, 96, 0, 14)
	billboard.StudsOffset = Vector3.new(0, 3.2 * scale, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = enemy.core
	billboard.Parent = enemy.core

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
	back.BorderSizePixel = 0
	back.Parent = billboard

	local healthFill = Instance.new("Frame")
	healthFill.Name = "Health"
	healthFill.Size = UDim2.fromScale(1, 0.45)
	healthFill.BackgroundColor3 = Color3.fromRGB(196, 62, 62)
	healthFill.BorderSizePixel = 0
	healthFill.Parent = back

	local postureFill = Instance.new("Frame")
	postureFill.Name = "Posture"
	postureFill.Size = UDim2.fromScale(1, 0.45)
	postureFill.Position = UDim2.fromScale(0, 0.55)
	postureFill.BackgroundColor3 = Color3.fromRGB(226, 190, 92)
	postureFill.BorderSizePixel = 0
	postureFill.Parent = back

	enemy.healthFill = healthFill
	enemy.postureFill = postureFill
end

function Enemy.refreshBar(enemy)
	if not enemy.healthFill or not enemy.healthFill.Parent then
		return
	end
	local healthRatio = math.clamp(enemy.health / enemy.maxHealth, 0, 1)
	local postureRatio = math.clamp(enemy.posture / enemy.maxPosture, 0, 1)
	enemy.healthFill.Size = UDim2.fromScale(healthRatio, 0.45)
	enemy.postureFill.Size = UDim2.fromScale(postureRatio, 0.45)
	if enemy.phase == "stagger" then
		enemy.postureFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	else
		enemy.postureFill.BackgroundColor3 = Color3.fromRGB(226, 190, 92)
	end
end

function Enemy.spawn(position, depth, isBoss)
	local scale = 1
	if isBoss then
		scale = 1.7
	end

	local model = Instance.new("Model")
	model.Name = isBoss and "Warden" or "Husk"

	local core = Instance.new("Part")
	core.Name = "Core"
	core.Size = Vector3.new(2.4, 3.4, 2.4) * scale
	core.CFrame = CFrame.new(position)
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.Material = Enum.Material.Slate
	if isBoss then
		core.Color = Color3.fromRGB(120, 34, 44)
	else
		core.Color = Color3.fromRGB(70, 72, 84)
	end
	core.Parent = model

	local blade = Instance.new("Part")
	blade.Name = "Blade"
	blade.Size = Vector3.new(0.35, 4.4, 0.35) * scale
	blade.CFrame = CFrame.new(position) * CFrame.new(1.6 * scale, 0.4, 0)
	blade.Anchored = true
	blade.CanCollide = false
	blade.CanQuery = false
	blade.Material = Enum.Material.Metal
	blade.Color = STEEL
	blade.Parent = model

	model.PrimaryPart = core

	local maxHealth = (70 + depth * 45) * (isBoss and 2.2 or 1)
	local maxPosture = (55 + depth * 18) * (isBoss and 1.6 or 1)

	local enemy = {
		model = model,
		core = core,
		blade = blade,
		baseColor = core.Color,
		isBoss = isBoss and true or false,
		depth = depth,
		room = 0,
		health = maxHealth,
		maxHealth = maxHealth,
		posture = maxPosture,
		maxPosture = maxPosture,
		postureHoldUntil = 0,
		slowUntil = 0,
		phase = "idle",
		timer = 0,
		target = nil,
		removeAt = 0,
		speed = (isBoss and 8 or 10) + depth,
		damage = (isBoss and 22 or 12) + depth * 2,
		postureDamage = isBoss and 45 or 22,
		aggroRange = AGGRO_RANGE,
	}

	makeBar(enemy, scale)
	model.Parent = workspace
	Enemy.refreshBar(enemy)
	return enemy
end

function Enemy.isAlive(enemy)
	return enemy.phase ~= "dead"
end

function Enemy.damage(enemy, healthDamage, postureDamage, sword)
	if enemy.phase == "dead" then
		return "dead"
	end

	local multiplier = 1
	if enemy.phase == "stagger" then
		multiplier = Config.ExecuteMultiplier
	end

	enemy.health = enemy.health - healthDamage * multiplier
	enemy.posture = math.max(0, enemy.posture - postureDamage)
	enemy.postureHoldUntil = os.clock() + POSTURE_HOLD
	if sword and sword.slow then
		enemy.slowUntil = os.clock() + 1.6
	end

	local result = "hit"
	if enemy.health <= 0 then
		Enemy.kill(enemy)
		result = "killed"
	elseif enemy.posture <= 0 and enemy.phase ~= "stagger" then
		enemy.phase = "stagger"
		enemy.timer = Config.StaggerTime
		enemy.blade.Material = Enum.Material.SmoothPlastic
		enemy.blade.Color = STEEL
		enemy.core.Color = enemy.baseColor
		result = "staggered"
	end

	Enemy.refreshBar(enemy)
	return result
end

function Enemy.kill(enemy)
	if enemy.phase == "dead" then
		return
	end
	enemy.phase = "dead"
	enemy.health = 0
	enemy.removeAt = os.clock() + 1.2
	for _, part in ipairs(enemy.model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.Transparency = 0.6
			part.Color = END
		end
	end
	Enemy.refreshBar(enemy)
end

function Enemy.push(enemy, direction, distance)
	local position = enemy.core.Position
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	flat = flat.Unit
	local target = position + flat * distance
	enemy.model:PivotTo(CFrame.lookAt(target, target - flat))
end

function Enemy.update(enemy, dt, ctx)
	if enemy.phase == "dead" then
		return
	end

	local now = ctx.now

	if enemy.phase == "stagger" then
		enemy.timer = enemy.timer - dt
		if enemy.timer <= 0 then
			enemy.posture = enemy.maxPosture * STAGGER_RECOVER_POSTURE
			enemy.phase = "idle"
			enemy.target = nil
			Enemy.refreshBar(enemy)
		end
		return
	end

	if now > enemy.postureHoldUntil and enemy.posture < enemy.maxPosture then
		enemy.posture = math.min(enemy.maxPosture, enemy.posture + POSTURE_REGEN * dt)
		Enemy.refreshBar(enemy)
	end

	local target = ctx.findTarget(enemy)
	if not target then
		enemy.phase = "idle"
		enemy.target = nil
		return
	end
	enemy.target = target

	local character = target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local offset = Vector3.new(root.Position.X - enemy.core.Position.X, 0, root.Position.Z - enemy.core.Position.Z)
	local distance = offset.Magnitude

	if enemy.phase == "telegraph" then
		enemy.timer = enemy.timer - dt
		if enemy.timer <= 0 then
			ctx.onStrike(enemy, target)
			enemy.phase = "recover"
			enemy.timer = RECOVER_TIME
			enemy.blade.Material = Enum.Material.Metal
			enemy.blade.Color = STEEL
			enemy.core.Color = enemy.baseColor
		end
		return
	end

	if enemy.phase == "recover" then
		enemy.timer = enemy.timer - dt
		if enemy.timer <= 0 then
			enemy.phase = "idle"
		end
		return
	end

	if distance <= ATTACK_RANGE then
		enemy.phase = "telegraph"
		enemy.timer = TELEGRAPH_TIME
		enemy.blade.Material = Enum.Material.Neon
		enemy.blade.Color = DANGER
		enemy.core.Color = Color3.fromRGB(140, 40, 40)
		return
	end

	if distance > 0.5 then
		local speed = enemy.speed
		if now < enemy.slowUntil then
			speed = speed * SLOW_MULTIPLIER
		end
		local direction = offset.Unit
		local nextPosition = enemy.core.Position + direction * speed * dt
		enemy.model:PivotTo(CFrame.lookAt(nextPosition, nextPosition + direction))
		enemy.phase = "chase"
	end
end

return Enemy
