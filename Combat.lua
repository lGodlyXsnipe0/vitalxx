-- Vital X: Combat module. Loaded by VitalX.lua, which passes its UI API in as VX.
-- Zombie detection and hitbox geometry are taken from this game's own ZombieHitbox.lua and
-- HitboxConfig.lua (confirmed from the decompiled client scripts), not guessed.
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

---------------------------------------------------------------- confirmed game data
local RoundInfo = ReplicatedStorage:WaitForChild("RoundInfo", 15)
local HitboxConfig
do
	local inst = ReplicatedStorage:WaitForChild("HitboxConfig", 15)
	if inst then
		local ok, cfg = pcall(require, inst)
		if ok and type(cfg) == "table" and type(cfg.bodyParts) == "function" then HitboxConfig = cfg end
	end
	if not HitboxConfig then
		Notify("HitboxConfig module not found - hitbox viewer and push reach are disabled", 6)
	end
end

---------------------------------------------------------------- Role check (ZombieHitbox.lua: amZombie / canTag)
local forceZombie = false

local function amZombieReal()
	if LocalPlayer:GetAttribute("Training") == true then
		local ch = LocalPlayer.Character
		return ch ~= nil and ch:GetAttribute("IsZombie") == true
	end
	if LocalPlayer:GetAttribute("Role") ~= "Zombie" then return false end
	local ph = RoundInfo and RoundInfo:FindFirstChild("Phase")
	return ph ~= nil and ph.Value == "Round"
end

local function amZombie()
	if forceZombie then return true end
	return amZombieReal()
end

local function canTag(plr)
	if LocalPlayer:GetAttribute("Training") ~= true then
		return plr:GetAttribute("Role") == "Survivor"
	end
	if plr:GetAttribute("Training") == true then
		local ch = plr.Character
		return not (ch and ch:GetAttribute("IsZombie") == true)
	end
	return false
end

local requireTaggable = true
local function targetOK(plr)
	if not validTarget(plr) then return false end
	if requireTaggable and not canTag(plr) then return false end
	return true
end

Combat:Section("Role Check")
Combat:Toggle({Name = "Force Treat As Zombie (testing)", Flag = "ZC_Force", Callback = function(v) forceZombie = v end})
Combat:Toggle({
	Name = "Only Target Taggable Players", Flag = "ZC_Taggable", Default = true,
	Callback = function(v) requireTaggable = v end,
})
Combat:Button("Print My Role Signals (F9)", function()
	print("[VitalX combat] Role:", tostring(LocalPlayer:GetAttribute("Role")))
	print("[VitalX combat] Training:", tostring(LocalPlayer:GetAttribute("Training")))
	local ch = LocalPlayer.Character
	print("[VitalX combat] IsZombie (character attribute):", tostring(ch and ch:GetAttribute("IsZombie")))
	local ph = RoundInfo and RoundInfo:FindFirstChild("Phase")
	print("[VitalX combat] RoundInfo.Phase:", tostring(ph and ph.Value))
	print("[VitalX combat] amZombie():", tostring(amZombie()))
	Notify("Role signals printed to F9", 3)
end)

---------------------------------------------------------------- Hitbox Viewer (HitboxConfig.bodyParts / pushBox)
local function syncOutline(store, part, color)
	local box = store[part]
	if not box or not box.Parent then
		box = Instance.new("SelectionBox")
		box.Name = "VXHitboxOutline"
		box.Adornee = part
		box.LineThickness = 0.035
		box.SurfaceTransparency = 1
		box.Parent = workspace
		store[part] = box
	end
	box.Color3 = color
end

local function clearStore(store)
	for _, box in pairs(store) do box:Destroy() end
	table.clear(store)
end

local function sweepStore(store, wanted)
	for part, box in pairs(store) do
		if not wanted[part] then box:Destroy() store[part] = nil end
	end
end

local function syncZone(store, key, root)
	local z = store[key]
	if z and z.root == root and z.part.Parent then return z end
	if z then z.part:Destroy() z.box:Destroy() end
	local cf, size = HitboxConfig.pushBox(root)
	local part = Instance.new("Part")
	part.Name = "VXPushZone"
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = cf
	part.Parent = workspace.CurrentCamera
	local box = Instance.new("SelectionBox")
	box.Adornee = part
	box.Color3 = HitboxConfig.COLOR_PUSH
	box.LineThickness = 0.04
	box.SurfaceColor3 = HitboxConfig.COLOR_PUSH
	box.SurfaceTransparency = 0.88
	box.Parent = workspace
	z = {root = root, part = part, box = box}
	store[key] = z
	return z
end

local function dropZone(store, key)
	local z = store[key]
	store[key] = nil
	if z then z.part:Destroy() z.box:Destroy() end
end

local function clearZones(store)
	for key in pairs(store) do dropZone(store, key) end
end

Combat:Section("Hitbox Viewer (shows the game's real hit boxes)")

local hbOn = false
local hbParts, hbZones = {}, {}
local hbPush = true

Combat:Toggle({Name = "Show Others' Hitboxes", Flag = "HB_On", Callback = function(v)
	hbOn = v
	if v and not HitboxConfig then Notify("HitboxConfig module not found in this game", 4) end
	if not v then clearStore(hbParts) clearZones(hbZones) end
end})
Combat:Toggle({
	Name = "Also Show Push Zones (Final role)", Flag = "HB_Push", Default = true,
	Callback = function(v) hbPush = v end,
})

task.spawn(function()
	while isAlive() do
		task.wait(0.25)
		if hbOn and HitboxConfig then
			local wanted, wantedZ = {}, {}
			for _, plr in ipairs(Players:GetPlayers()) do
				if validTarget(plr) then
					local char, _, root = aliveParts(plr)
					if char then
						for _, part in ipairs(HitboxConfig.bodyParts(char)) do
							wanted[part] = true
							syncOutline(hbParts, part, HitboxConfig.COLOR_BODY)
						end
						if hbPush and root and plr:GetAttribute("Role") == "Final" then
							wantedZ[plr] = true
							syncZone(hbZones, plr, root)
						end
					end
				end
			end
			sweepStore(hbParts, wanted)
			for key in pairs(hbZones) do
				if not wantedZ[key] then dropZone(hbZones, key) end
			end
		end
	end
end)
onUnload(function() clearStore(hbParts) clearZones(hbZones) end)

local hbSelfOn = false
local selfHbParts, selfZone = {}, {}
Combat:Toggle({Name = "Show My Own Hitbox", Flag = "HB_Self", Callback = function(v)
	hbSelfOn = v
	if not v then clearStore(selfHbParts) clearZones(selfZone) end
end})

task.spawn(function()
	while isAlive() do
		task.wait(0.25)
		if hbSelfOn and HitboxConfig then
			local char, root = LocalPlayer.Character, getRoot()
			local wanted, wantedZ = {}, {}
			if char and root then
				for _, part in ipairs(HitboxConfig.bodyParts(char)) do
					wanted[part] = true
					syncOutline(selfHbParts, part, HitboxConfig.COLOR_BODY)
				end
				if LocalPlayer:GetAttribute("Role") == "Final" then
					wantedZ.me = true
					syncZone(selfZone, "me", root)
				end
			end
			sweepStore(selfHbParts, wanted)
			if not wantedZ.me then dropZone(selfZone, "me") end
		end
	end
end)
onUnload(function() clearStore(selfHbParts) clearZones(selfZone) end)

---------------------------------------------------------------- Local Push Reach (extends only your own Push button)
Combat:Section("Local Push Reach (self only)")

local reachMult = 1
local origPush

local function applyReach()
	if not HitboxConfig then return false end
	if not origPush then
		origPush = {}
		for k, v in pairs(HitboxConfig.PUSH) do
			if type(v) == "number" then origPush[k] = v end
		end
	end
	return (pcall(function()
		for k, v in pairs(origPush) do
			if k ~= "LagSlack" then HitboxConfig.PUSH[k] = v * reachMult end
		end
	end))
end

local function restoreReach()
	if not (origPush and HitboxConfig) then return end
	pcall(function()
		for k, v in pairs(origPush) do HitboxConfig.PUSH[k] = v end
	end)
end

Combat:Slider({
	Name = "Push Reach Multiplier", Min = 1, Max = 3, Increment = 0.1, Default = 1, Suffix = "x", Flag = "PA_ReachMult",
	Callback = function(v)
		reachMult = v
		if v == 1 then
			restoreReach()
		elseif not applyReach() then
			Notify("HitboxConfig not found - multiplier not applied", 4)
		end
	end,
})
onUnload(restoreReach)

---------------------------------------------------------------- Target Radar (info only)
Combat:Section("Target Radar (info only, does not tag or push anyone)")

local highlightNearest = false
local nearestHL
local nearestInfo = Combat:Input({Name = "Nearest Taggable Target", Default = "-", Callback = function() end})
Combat:Toggle({Name = "Highlight Nearest Target", Flag = "RadarHL", Callback = function(v)
	highlightNearest = v
	if not v and nearestHL then nearestHL:Destroy() nearestHL = nil end
end})

task.spawn(function()
	while isAlive() do
		task.wait(0.3)
		local root = getRoot()
		local best, bestDist, bestChar
		if root and amZombie() then
			for _, plr in ipairs(Players:GetPlayers()) do
				if targetOK(plr) then
					local char, _, theirRoot = aliveParts(plr)
					if theirRoot then
						local d = (theirRoot.Position - root.Position).Magnitude
						if not bestDist or d < bestDist then best, bestDist, bestChar = plr, d, char end
					end
				end
			end
		end
		if best then
			nearestInfo.Set(string.format("%s - %.1f studs", best.DisplayName, bestDist))
			if highlightNearest then
				if not nearestHL or not nearestHL.Parent or nearestHL.Adornee ~= bestChar then
					if nearestHL then nearestHL:Destroy() end
					nearestHL = new("Highlight", {
						Name = "VXNearest", Adornee = bestChar, FillColor = Color3.fromRGB(255, 230, 60),
						FillTransparency = 0.3, OutlineColor = Color3.new(0, 0, 0),
						DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = bestChar,
					})
				end
			elseif nearestHL then
				nearestHL:Destroy() nearestHL = nil
			end
		else
			nearestInfo.Set(amZombie() and "No valid target nearby" or "You're not the zombie right now")
			if nearestHL then nearestHL:Destroy() nearestHL = nil end
		end
	end
end)
onUnload(function() if nearestHL then nearestHL:Destroy() end end)

---------------------------------------------------------------- Visuals
Combat:Section("Visuals")

local function roleColor(plr)
	local role = plr:GetAttribute("Role")
	if role == "Zombie" then return Color3.fromRGB(255, 70, 70) end
	if role == "Final" then return Color3.fromRGB(255, 205, 40) end
	if role == "Survivor" then return Color3.fromRGB(80, 235, 110) end
	return Color3.fromRGB(190, 190, 205)
end

local espOn = false
local espData = {}
local function clearESP()
	for _, d in pairs(espData) do
		if d.hl then d.hl:Destroy() end
		if d.label then d.label:Destroy() end
	end
	table.clear(espData)
end
Combat:Toggle({Name = "Player ESP (role colored)", Flag = "ESPOn", Callback = function(v)
	espOn = v
	if not v then clearESP() end
end})

task.spawn(function()
	while isAlive() do
		task.wait(0.4)
		if espOn then
			local root = getRoot()
			for plr, d in pairs(espData) do
				if not plr.Parent or not validTarget(plr) then
					if d.hl then d.hl:Destroy() end
					if d.label then d.label:Destroy() end
					espData[plr] = nil
				end
			end
			for _, plr in ipairs(Players:GetPlayers()) do
				if validTarget(plr) then
					local char = plr.Character
					local head = char and char:FindFirstChild("Head")
					if char and head then
						local d = espData[plr]
						if not d or d.hl.Adornee ~= char then
							if d then
								if d.hl then d.hl:Destroy() end
								if d.label then d.label:Destroy() end
							end
							local hl = new("Highlight", {
								Name = "VXESP", Adornee = char, FillTransparency = 0.6,
								OutlineColor = Color3.new(1, 1, 1), DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = char,
							})
							local label = new("BillboardGui", {
								Name = "VXESPLabel", Adornee = head, AlwaysOnTop = true,
								Size = UDim2.fromOffset(180, 30), StudsOffset = Vector3.new(0, 2, 0), Parent = char,
							}, {
								new("TextLabel", {
									BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold,
									TextSize = 13, TextStrokeTransparency = 0.4, TextColor3 = Color3.new(1, 1, 1),
								}),
							})
							d = {hl = hl, label = label}
							espData[plr] = d
						end
						local col = roleColor(plr)
						d.hl.FillColor = col
						d.hl.OutlineColor = col
						local hum = char:FindFirstChildOfClass("Humanoid")
						local tl = d.label:FindFirstChildOfClass("TextLabel")
						if tl then
							tl.TextColor3 = col
							local dist = root and (head.Position - root.Position).Magnitude
							tl.Text = string.format("%s [%s]%s%s", plr.Name, tostring(plr:GetAttribute("Role") or "Lobby"),
								hum and ("  " .. math.ceil(hum.Health) .. "hp") or "",
								dist and ("  " .. math.floor(dist) .. "st") or "")
						end
					end
				end
			end
		end
	end
end)
onUnload(clearESP)

---------------------------------------------------------------- Filters
Combat:Section("Filters")
Combat:Toggle({Name = "Ignore Teammates", Flag = "IgnoreTeam", Callback = function(v) ignoreTeam = v end})
-- Bite or Boom doesn't use Roblox Teams (it tracks Survivor/Zombie/Final through the Role attribute instead),
-- so this filter has nothing to do here unless that changes; it's left in in case it ever does.

---------------------------------------------------------------- Remote Logger
Combat:Section("Remote Logger")
local logState = rawget(_G, "VitalX_LogState")
if not logState then
	logState = {on = false}
	_G.VitalX_LogState = logState
	if hookmetamethod and getnamecallmethod and newcclosure then
		local old
		old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			if logState.on and logState.sink then
				local m = getnamecallmethod()
				if (m == "FireServer" or m == "InvokeServer") and not (checkcaller and checkcaller()) then
					pcall(logState.sink, self, m, ...)
				end
			end
			return old(self, ...)
		end))
	else
		logState.unsupported = true
	end
end

local logFilter = ""
local function describe(v)
	local t = typeof(v)
	if t == "Instance" then return v:GetFullName() end
	if t == "table" then return "{table}" end
	return t .. ":" .. tostring(v)
end
logState.sink = function(remote, method, ...)
	if logFilter ~= "" and not remote.Name:lower():find(logFilter, 1, true) then return end
	local parts = {}
	for i = 1, math.min(select("#", ...), 6) do parts[i] = describe((select(i, ...))) end
	print(string.format("[VitalX log] %s  %s(%s)", remote:GetFullName(), method, table.concat(parts, ", ")))
end

Combat:Toggle({Name = "Log Remote Calls (F9)", Callback = function(v)
	if logState.unsupported then
		Notify("Your executor lacks hookmetamethod/getnamecallmethod/newcclosure", 4)
		return
	end
	logState.on = v
end})
Combat:Input({
	Name = "Logger Name Filter", Placeholder = "e.g. zombietag (blank = all)",
	Callback = function(t) logFilter = t:lower():gsub("%s", "") end,
})
onUnload(function() logState.on = false end)
