-- Vital X: Combat module. Loaded by VitalX.lua, which passes its UI API in as VX.
local VX = ...

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local CreateTab, Notify, track, onUnload = VX.CreateTab, VX.Notify, VX.track, VX.onUnload
local new, Theme, getRoot, getHumanoid = VX.new, VX.Theme, VX.getRoot, VX.getHumanoid
local isAlive = VX.isAlive

local Combat = CreateTab("⚔  Combat")

local ignoreTeam = false

local function validTarget(plr)
	if plr == LocalPlayer then return false end
	if ignoreTeam and plr.Team ~= nil and plr.Team == LocalPlayer.Team then return false end
	return true
end

local function aliveParts(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then return char, hum, root end
end

local function resize(store, part, size, transp, forceFree)
	if not store[part] then
		store[part] = {part.Size, part.Transparency, part.CanCollide, part.Massless, forceFree and part.Anchored or nil}
	end
	part.Size = Vector3.new(size, size, size)
	part.Transparency = transp
	part.CanCollide = false
	part.Massless = true
	if forceFree then part.Anchored = false end
end

local function restoreOne(store, part)
	local o = store[part]
	if not o then return end
	store[part] = nil
	if part.Parent then
		part.Size, part.Transparency, part.CanCollide, part.Massless = o[1], o[2], o[3], o[4]
		if o[5] ~= nil then part.Anchored = o[5] end
	end
end

local function restoreAll(store)
	for part in pairs(store) do restoreOne(store, part) end
end

local function sweepDead(store)
	for part in pairs(store) do
		if not part.Parent then store[part] = nil end
	end
end

Combat:Section("Hitbox")

local othersSaved = {}
local hbSize, hbTransp = 8, 0.7
local hbConn
local function stopHitbox()
	if hbConn then hbConn:Disconnect() hbConn = nil end
	restoreAll(othersSaved)
end
Combat:Toggle({Name = "Hitbox Expander (others)", Flag = "HitboxOn", Callback = function(v)
	stopHitbox()
	if not v then return end
	hbConn = track(RunService.Heartbeat:Connect(function()
		sweepDead(othersSaved)
		for _, plr in ipairs(Players:GetPlayers()) do
			local _, _, root = aliveParts(plr)
			if root then
				if validTarget(plr) then
					resize(othersSaved, root, hbSize, hbTransp, true)
				else
					restoreOne(othersSaved, root)
				end
			end
		end
	end))
end})
Combat:Slider({
	Name = "Hitbox Size", Min = 2, Max = 50, Increment = 1, Default = 8, Suffix = "studs", Flag = "HitboxSize",
	Callback = function(v) hbSize = v end,
})
Combat:Slider({
	Name = "Hitbox Transparency", Min = 0, Max = 1, Increment = 0.05, Default = 0.7, Flag = "HitboxTransp",
	Callback = function(v) hbTransp = v end,
})
onUnload(stopHitbox)

local selfSaved = {}
local reachSize = 10
local reachConn
local function stopReach()
	if reachConn then reachConn:Disconnect() reachConn = nil end
	restoreAll(selfSaved)
end
Combat:Toggle({Name = "Self Reach (own hitbox)", Flag = "ReachOn", Callback = function(v)
	stopReach()
	if not v then return end
	reachConn = track(RunService.Heartbeat:Connect(function()
		sweepDead(selfSaved)
		local root = getRoot()
		if root then resize(selfSaved, root, reachSize, 1) end
	end))
end})
Combat:Slider({
	Name = "Reach Size", Min = 4, Max = 30, Increment = 1, Default = 10, Suffix = "studs", Flag = "ReachSize",
	Callback = function(v) reachSize = v end,
})
onUnload(stopReach)

Combat:Section("Tag Aura")

local auraRange = 15
local auraConn
local lastTouch = {}
local function stopAura()
	if auraConn then auraConn:Disconnect() auraConn = nil end
end
Combat:Toggle({Name = "Tag Aura (auto touch)", Flag = "AuraOn", Callback = function(v)
	stopAura()
	if not v then return end
	if not firetouchinterest then
		Notify("Your executor has no firetouchinterest", 4)
		return
	end
	auraConn = track(RunService.Heartbeat:Connect(function()
		local root = getRoot()
		local hum = getHumanoid()
		if not (root and hum and hum.Health > 0) then return end
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			if validTarget(plr) then
				local _, _, theirRoot = aliveParts(plr)
				if theirRoot and (theirRoot.Position - root.Position).Magnitude <= auraRange
					and now - (lastTouch[plr] or 0) > 0.25 then
					lastTouch[plr] = now
					pcall(firetouchinterest, root, theirRoot, 0)
					pcall(firetouchinterest, root, theirRoot, 1)
				end
			end
		end
	end))
end})
Combat:Slider({
	Name = "Aura Range", Min = 5, Max = 60, Increment = 1, Default = 15, Suffix = "studs", Flag = "AuraRange",
	Callback = function(v) auraRange = v end,
})
onUnload(stopAura)

Combat:Section("Push Aura")

local PushRules
local function findPushRules()
	if PushRules and PushRules.PUSH then return PushRules end
	if not getloadedmodules then return nil end
	for
