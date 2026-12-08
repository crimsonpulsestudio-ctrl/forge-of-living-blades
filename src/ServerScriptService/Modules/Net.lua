--[[
	Net
	Creates the remote events and sends messages to one player.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.COLOR_OK = Color3.fromRGB(140, 240, 180)
Net.COLOR_ERROR = Color3.fromRGB(255, 120, 110)
Net.COLOR_INFO = Color3.fromRGB(255, 235, 180)

local folder = ReplicatedStorage:FindFirstChild("Remotes")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
end

local function event(name)
	local existing = folder:FindFirstChild(name)
	if existing then
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

Net.Parry = event("Parry")
Net.State = event("State")
Net.Feedback = event("Feedback")

function Net.notify(player, text, color)
	if not player or not player.Parent then
		return
	end
	Net.Feedback:FireClient(player, text, color or Net.COLOR_INFO)
end

return Net
