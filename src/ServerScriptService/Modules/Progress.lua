--[[
	Progress
	Saves the part of the run that survives death: ichor, mastery and blueprints.
	Uses DataStore. When DataStore is off (Studio without API access) the game still runs,
	but nothing is saved.
]]

local DataStoreService = game:GetService("DataStoreService")

local Progress = {}

local STORE_NAME = "ForgeSaves_v1"
local SAVE_INTERVAL = 6 -- seconds between automatic saves of one player

local store = nil
local storeOk, storeErr = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("[Forge] DataStore is not available: " .. tostring(storeErr))
	store = nil
end

local cache = {}
local lastSave = {}

local function blank()
	return {
		ichor = 0,
		mastery = 0,
		runs = 0,
		unlocked = { Basic = true },
	}
end

local function keyFor(player)
	return "player_" .. tostring(player.UserId)
end

function Progress.load(player)
	local profile = cache[player]
	if profile then
		return profile
	end

	profile = blank()

	if store then
		local success, saved = pcall(function()
			return store:GetAsync(keyFor(player))
		end)
		if success and type(saved) == "table" then
			profile.ichor = tonumber(saved.ichor) or 0
			profile.mastery = tonumber(saved.mastery) or 0
			profile.runs = tonumber(saved.runs) or 0
			profile.unlocked = { Basic = true }
			if type(saved.unlocked) == "table" then
				for id, known in pairs(saved.unlocked) do
					if known then
						profile.unlocked[id] = true
					end
				end
			end
		elseif not success then
			warn("[Forge] Cannot load data for " .. player.Name .. ": " .. tostring(saved))
		end
	end

	cache[player] = profile
	return profile
end

function Progress.save(player, force)
	local profile = cache[player]
	if not profile or not store then
		return
	end
	local now = os.clock()
	if not force and lastSave[player] and now - lastSave[player] < SAVE_INTERVAL then
		return
	end
	lastSave[player] = now

	local payload = {
		ichor = profile.ichor,
		mastery = profile.mastery,
		runs = profile.runs,
		unlocked = profile.unlocked,
	}
	local success, err = pcall(function()
		store:SetAsync(keyFor(player), payload)
	end)
	if not success then
		warn("[Forge] Cannot save data for " .. player.Name .. ": " .. tostring(err))
	end
end

function Progress.addIchor(player, amount)
	local profile = Progress.load(player)
	profile.ichor = profile.ichor + amount
	Progress.save(player, true)
	return profile.ichor
end

function Progress.release(player)
	Progress.save(player, true)
	cache[player] = nil
	lastSave[player] = nil
end

return Progress
