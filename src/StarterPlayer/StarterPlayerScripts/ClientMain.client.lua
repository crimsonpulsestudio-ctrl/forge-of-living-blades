--[[
	ClientMain
	Builds the HUD from code (no Studio work needed), binds F to parry,
	and shows what the server sends.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local parryRemote = remotes:WaitForChild("Parry")
local stateRemote = remotes:WaitForChild("State")
local feedbackRemote = remotes:WaitForChild("Feedback")

local COLORS = {
	text = Color3.fromRGB(238, 233, 220),
	dim = Color3.fromRGB(156, 150, 140),
	posture = Color3.fromRGB(226, 190, 92),
	broken = Color3.fromRGB(255, 90, 80),
	panel = Color3.fromRGB(20, 19, 24),
	ready = Color3.fromRGB(46, 122, 84),
	cooling = Color3.fromRGB(54, 52, 60),
}

local gui = Instance.new("ScreenGui")
gui.Name = "ForgeHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function makeLabel(props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = COLORS.text
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextSize = 16
	label.Text = ""
	for key, value in pairs(props) do
		label[key] = value
	end
	label.Parent = gui
	return label
end

-- Posture bar
local barBack = Instance.new("Frame")
barBack.Name = "PostureBar"
barBack.AnchorPoint = Vector2.new(0.5, 1)
barBack.Position = UDim2.new(0.5, 0, 1, -52)
barBack.Size = UDim2.new(0, 380, 0, 14)
barBack.BackgroundColor3 = COLORS.panel
barBack.BorderSizePixel = 0
barBack.Parent = gui

local barFill = Instance.new("Frame")
barFill.Name = "Fill"
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = COLORS.posture
barFill.BorderSizePixel = 0
barFill.Parent = barBack

makeLabel({
	Name = "PostureCaption",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -70),
	Size = UDim2.new(0, 380, 0, 16),
	Text = "GUARD",
	TextSize = 12,
	TextColor3 = COLORS.dim,
	TextXAlignment = Enum.TextXAlignment.Center,
})

-- Blade name
local swordLabel = makeLabel({
	Name = "SwordName",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 26, 1, -78),
	Size = UDim2.new(0, 460, 0, 26),
	TextSize = 21,
})

local descLabel = makeLabel({
	Name = "SwordDesc",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 26, 1, -56),
	Size = UDim2.new(0, 460, 0, 20),
	TextSize = 13,
	TextColor3 = COLORS.dim,
})

-- Blood and ichor
local statsLabel = makeLabel({
	Name = "Stats",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -26, 0, 24),
	Size = UDim2.new(0, 340, 0, 52),
	TextSize = 17,
	RichText = true,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Top,
})

-- Parry button. Works with a click and with a tap on a phone.
local parryButton = Instance.new("TextButton")
parryButton.Name = "ParryButton"
parryButton.AnchorPoint = Vector2.new(1, 1)
parryButton.Position = UDim2.new(1, -26, 1, -52)
parryButton.Size = UDim2.new(0, 128, 0, 44)
parryButton.BackgroundColor3 = COLORS.cooling
parryButton.BorderSizePixel = 0
parryButton.Font = Enum.Font.GothamBold
parryButton.TextSize = 15
parryButton.TextColor3 = COLORS.dim
parryButton.Text = "PARRY [F]"
parryButton.AutoButtonColor = false
parryButton.Parent = gui

-- Feedback line
local feedback = makeLabel({
	Name = "Feedback",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.34, 0),
	Size = UDim2.new(0, 640, 0, 30),
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Center,
})

local feedbackTween = nil

local function showFeedback(text, color)
	feedback.Text = text
	feedback.TextColor3 = color or COLORS.text
	feedback.TextTransparency = 0
	feedback.Position = UDim2.new(0.5, 0, 0.34, 0)
	if feedbackTween then
		feedbackTween:Cancel()
	end
	feedbackTween = TweenService:Create(
		feedback,
		TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.8),
		{ TextTransparency = 1, Position = UDim2.new(0.5, 0, 0.30, 0) }
	)
	feedbackTween:Play()
end

local function fireParry()
	parryRemote:FireServer()
end

ContextActionService:BindAction("ForgeParry", function(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		fireParry()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.F)

parryButton.Activated:Connect(fireParry)

stateRemote.OnClientEvent:Connect(function(state)
	local ratio = 1
	if state.maxPosture and state.maxPosture > 0 then
		ratio = state.posture / state.maxPosture
	end
	ratio = math.clamp(ratio, 0, 1)
	barFill.Size = UDim2.fromScale(ratio, 1)
	if state.staggered then
		barFill.BackgroundColor3 = COLORS.broken
	else
		barFill.BackgroundColor3 = COLORS.posture
	end

	swordLabel.Text = state.sword or "Blade"
	descLabel.Text = state.swordDesc or ""
	statsLabel.Text = string.format(
		"<font color='#c83c46'>BLOOD %d</font>   <font color='#78dcff'>ICHOR %d</font>",
		state.blood or 0,
		state.ichor or 0
	)

	if state.parryReady then
		parryButton.BackgroundColor3 = COLORS.ready
		parryButton.TextColor3 = Color3.fromRGB(190, 255, 215)
	else
		parryButton.BackgroundColor3 = COLORS.cooling
		parryButton.TextColor3 = COLORS.dim
	end
end)

feedbackRemote.OnClientEvent:Connect(function(text, color)
	showFeedback(text, color)
end)

showFeedback("Click to cut. F to parry.", COLORS.dim)
