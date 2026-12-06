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

---------------------------------------------------------------- Zombie detection
-- The game's real zombie marker is unknown, so this guesses from team names, attributes and value objects.
-- Returns true (zombie), false (survivor) or nil (can't tell). Use "Print My Zombie Signals" to confirm.
local zcMode = "Auto"
local skipZombies = true

local function nameHit(s)
	s = tostring(s):lower()
	return s:find("zomb", 1, true) or s:find("infect", 1, true)
end

local function survHit(s)
	s = tostring(s):lower()
	return s:find("surviv", 1, true) or s:find("human", 1, true) or s:find("alive", 1, true) or s:find("runner", 1, true)
end

local roleKeys = {"role", "team", "type", "state", "status", "class"}
local function keyIs(k, list)
	k = tostring(k):lower()
	for _, w in ipairs(list) do
		if k:find(w, 1, true) then return true end
	end
	return false
end

local function readFlag(inst)
	for k, v in pairs(inst:GetAttributes()) do
		if type(v) == "boolean" and nameHit(k) then return v end
		if type(v) == "string" and keyIs(k, roleKeys) then
			if nameHit(v) then return true end
			if survHit(v) then return false end
		end
	end
	for _, c in ipairs(inst:GetChildren()) do
		if c:IsA("BoolValue") and nameHit(c.Name) then return c.Value end
		if c:IsA("StringValue") and keyIs(c.Name, roleKeys) then
			if nameHit(c.Value) then return true end
			if survHit(c.Value) then return false end
		end
	end
	return nil
end

local zCache = setmetatable({}, {__mode = "k"})
local function isZombie(plr)
	local e = zCache[plr]
	local now = os.clock()
	if e and now - e.t < 0.25 then return e.v end
	local result
	local team = plr.Team
	if team then
		if nameHit(team.Name) then
			result = true
		elseif survHit(team.Name) then
			result = false
		end
	end
	if result == nil then result = readFlag(plr) end
	if result == nil and plr.Character then result = readFlag(plr.Character) end
	zCache[plr] = {t = now, v = result}
	return result
end

local lastZWarn = 0
local function amZombie()
	if zcMode == "Always" then return true end
	local z = isZombie(LocalPlayer)
	if z == nil then
		if os.clock() - lastZWarn > 15 then
			lastZWarn = os.clock()
			Notify("Can't tell if you're a zombie - set Zombie Check to Always, or press Print My Zombie Signals", 6)
		end
		return false
	end
	return z
end

local function targetOK(plr)
	if not validTarget(plr) then return false end
	if skipZombies and isZombie(plr) == true then return false end
	return true
end

local function dumpSignals()
	local function p(...) print("[VitalX zombie]", ...) end
	p("Team:", LocalPlayer.Team and LocalPlayer.Team.Name or "none")
	for k, v in pairs(LocalPlayer:GetAttributes()) do p("player attr", k, tostring(v)) end
	local char = LocalPlayer.Character
	if char then
		for k, v in pairs(char:GetAttributes()) do p("char attr", k, tostring(v)) end
	end
	local n = 0
	for _, c in ipairs(LocalPlayer:GetChildren()) do
		n += 1
		if n > 40 then break end
		p("player child", c.Name, c.ClassName, c:IsA("ValueBase") and tostring(c.Value) or "")
		if c.Name == "leaderstats" then
			for _, s in ipairs(c:GetChildren()) do
				p("  leaderstat", s.Name, s:IsA("ValueBase") and tostring(s.Value) or "")
			end
		end
	end
	if char then
		n = 0
		for _, c in ipairs(char:GetChildren()) do
			n += 1
			if n > 40 then break end
			p("char child", c.Name, c.ClassName, c:IsA("ValueBase") and tostring(c.Value) or "")
		end
	end
	p("detected as zombie:", tostring(isZombie(LocalPlayer)))
	Notify("Zombie signals printed to F9", 3)
end

-- Hitbox boxes: separate invisible anchored parts that follow a root part.
-- The real character is never resized, welded to, or anchored.
local function syncBox(store, key, root, size, transp)
	local box = store[key]
	if not box or not box.Parent then
		box = Instance.new("Part")
		box.Name = "VXHitbox"
		box.Anchored = true
		box.CanCollide = false
		box.CanQuery = false
		box.CanTouch = true
		box.Massless = true
		box.CastShadow = false
		box.Material = Enum.Material.SmoothPlastic
		box.Color = Theme.Accent
		box.Parent = workspace
		store[key] = box
	end
	box.Size = Vector3.new(size, size, size)
	box.Transparency = transp
	box.CFrame = root.CFrame
end

local function dropBox(store, key)
	local box = store[key]
	store[key] = nil
	if box then box:Destroy() end
end

local function dropAll(store)
	for key in pairs(store) do dropBox(store, key) end
end

local function sweepBoxes(store)
	for key in pairs(store) do
		if typeof(key) == "Instance" and not key.Parent then dropBox(store, key) end
	end
end

Combat:Section("Zombie Check")

Combat:Choice({
	Name = "Zombie Check", Options = {"Auto", "Always"}, Default = "Auto", Flag = "ZC_Mode",
	Callback = function(v) zcMode = v end,
})
Combat:Toggle({
	Name = "Skip Targets Who Are Already Zombies", Flag = "ZC_SkipZ", Default = true,
	Callback = function(v) skipZombies = v end,
})
Combat:Button("Print My Zombie Signals (F9)", dumpSignals)

Combat:Section("Hitbox")

local othersBoxes = {}
local hbSize, hbTransp = 8, 0.7
local hbConn
local function stopHitbox()
	if hbConn then hbConn:Disconnect() hbConn = nil end
	dropAll(othersBoxes)
end
Combat:Toggle({Name = "Hitbox Expander (others)", Flag = "HitboxOn", Callback = function(v)
	stopHitbox()
	if not v then return end
	hbConn = track(RunService.Heartbeat:Connect(function()
		sweepBoxes(othersBoxes)
		for _, plr in ipairs(Players:GetPlayers()) do
			local _, _, root = aliveParts(plr)
			if root and validTarget(plr) then
				syncBox(othersBoxes, plr, root, hbSize, hbTransp)
			else
				dropBox(othersBoxes, plr)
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

local selfBox = {}
local reachSize = 10
local reachConn
local function stopReach()
	if reachConn then reachConn:Disconnect() reachConn = nil end
	dropAll(selfBox)
end
Combat:Toggle({Name = "Self Reach (own hitbox)", Flag = "ReachOn", Callback = function(v)
	stopReach()
	if not v then return end
	reachConn = track(RunService.Heartbeat:Connect(function()
		local root = getRoot()
		if root then
			syncBox(selfBox, "self", root, reachSize, 1)
		else
			dropBox(selfBox, "self")
		end
	end))
end})
Combat:Slider({
	Name = "Reach Size", Min = 4, Max = 30, Increment = 1, Default = 10, Suffix = "studs", Flag = "ReachSize",
	Callback = function(v) reachSize = v end,
})
onUnload(stopReach)

Combat:Section("Tag Aura (touch-based)")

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
		if not amZombie() then return end
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			if targetOK(plr) then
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

-- Shared helpers for the two remote-based auras below (Tag Remote and Push Aura).
local function resolveRemoteByName(cache, name)
	if name == "" then return nil end
	if cache.part and cache.part.Parent and cache.part.Name == name then return cache.part end
	cache.part = nil
	if os.clock() - (cache.last or 0) < 3 then return nil end
	cache.last = os.clock()
	local direct = ReplicatedStorage:FindFirstChild(name)
	if direct and (direct:IsA("RemoteEvent") or direct:IsA("RemoteFunction")) then
		cache.part = direct
		return cache.part
	end
	for _, d in ipairs(game:GetDescendants()) do
		if d.Name == name and (d:IsA("RemoteEvent") or d:IsA("RemoteFunction")) then
			cache.part = d
			break
		end
	end
	return cache.part
end

local function buildArgsGeneric(argSpec, plr, char, theirRoot, myRoot)
	local args = {}
	for token in argSpec:gmatch("[^,]+") do
		token = token:lower():gsub("%s", "")
		if token == "char" then table.insert(args, char)
		elseif token == "player" then table.insert(args, plr)
		elseif token == "root" then table.insert(args, theirRoot)
		elseif token == "name" then table.insert(args, plr.Name)
		elseif token == "id" then table.insert(args, plr.UserId)
		elseif token == "dir" then
			local flat = (theirRoot.Position - myRoot.Position) * Vector3.new(1, 0, 1)
			table.insert(args, flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1))
		end
	end
	return args
end

Combat:Section("Tag Remote Aura")

-- ZombieTag:FireServer(Player) was seen in the logger when tagging by hand; range/cooldown/snap timing are uncalibrated
local trRemoteName, trArgSpec = "ZombieTag", "player"
local trCache = {}
local trOn = false
local trRange, trCooldown, trFace = 10, 0.5, true
local trSnap, trSnapRange = false, 30
local trBusy = false
local trLastHit = setmetatable({}, {__mode = "k"})
local trConn
local trLastWarn = 0

local function trWarn(text)
	if os.clock() - trLastWarn > 10 then
		trLastWarn = os.clock()
		Notify(text, 4)
	end
end

local function fireTagRemote(plr, char, theirRoot, myRoot)
	if trArgSpec:gsub("%s", "") == "" then return false end
	local remote = resolveRemoteByName(trCache, trRemoteName)
	if not remote then return false end
	local args = buildArgsGeneric(trArgSpec, plr, char, theirRoot, myRoot)
	if remote:IsA("RemoteEvent") then
		pcall(function() remote:FireServer(table.unpack(args)) end)
	else
		task.spawn(function() pcall(function() remote:InvokeServer(table.unpack(args)) end) end)
	end
	return true
end

-- Short teleport directly onto the target, fire, then go back to where you were
local function snapTag(plr, char, theirRoot, myRoot)
	trBusy = true
	local origin = myRoot.CFrame
	pcall(function()
		myRoot.CFrame = theirRoot.CFrame -- directly on them
		myRoot.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.1)
		if not (isAlive() and trOn and theirRoot.Parent and myRoot.Parent) then return end
		myRoot.CFrame = theirRoot.CFrame -- re-snap in case they moved during the wait
		if fireTagRemote(plr, char, theirRoot, myRoot) then trLastHit[plr] = os.clock() end
		task.wait(0.1)
	end)
	if myRoot.Parent then
		myRoot.CFrame = origin
		myRoot.AssemblyLinearVelocity = Vector3.zero
	end
	trBusy = false
end

local function stopTagAura()
	if trConn then trConn:Disconnect() trConn = nil end
end

local function startTagAura()
	stopTagAura()
	trConn = track(RunService.Heartbeat:Connect(function()
		if trBusy then return end
		local myRoot, myHum = getRoot(), getHumanoid()
		if not (myRoot and myHum and myHum.Health > 0) or myRoot.Anchored then return end
		if not amZombie() then return end
		if not resolveRemoteByName(trCache, trRemoteName) then
			trWarn("Tag Remote Aura: Remote Name is empty or not found")
			return
		end
		if trArgSpec:gsub("%s", "") == "" then
			trWarn("Tag Remote Aura: set Remote Args first (use the logger)")
			return
		end
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			if targetOK(plr) and now - (trLastHit[plr] or 0) >= trCooldown then
				local char, _, theirRoot = aliveParts(plr)
				if theirRoot then
					local delta = theirRoot.Position - myRoot.Position
					local dist = delta.Magnitude
					if dist <= math.max(trRange, trSnap and trSnapRange or 0) then
						if dist <= trRange then
							if trFace then
								local flat = delta * Vector3.new(1, 0, 1)
								if flat.Magnitude > 0.1 then
									myRoot.CFrame = CFrame.lookAt(myRoot.Position, myRoot.Position + flat)
								end
							end
							if fireTagRemote(plr, char, theirRoot, myRoot) then trLastHit[plr] = now end
						elseif trSnap then
							task.spawn(snapTag, plr, char, theirRoot, myRoot)
							break
						end
					end
				end
			end
		end
	end))
end

Combat:Toggle({Name = "Tag Remote Aura", Flag = "TR_On", Callback = function(v)
	trOn = v
	if v then startTagAura() else stopTagAura() end
end})
Combat:Slider({
	Name = "Tag Range", Min = 4, Max = 30, Increment = 0.5, Default = 10, Suffix = "studs", Flag = "TR_Range",
	Callback = function(v) trRange = v end,
})
Combat:Slider({
	Name = "Tag Cooldown", Min = 0.2, Max = 5, Increment = 0.1, Default = 0.5, Suffix = "s", Flag = "TR_Cooldown",
	Callback = function(v) trCooldown = v end,
})
Combat:Toggle({Name = "Face Target Before Tag", Flag = "TR_Face", Default = true, Callback = function(v) trFace = v end})
Combat:Toggle({Name = "Snap To Target (teleport onto them)", Flag = "TR_Snap", Callback = function(v) trSnap = v end})
Combat:Slider({
	Name = "Tag Snap Range", Min = 10, Max = 80, Increment = 1, Default = 30, Suffix = "studs", Flag = "TR_SnapRange",
	Callback = function(v) trSnapRange = v end,
})
Combat:Input({
	Name = "Tag Remote Name", Placeholder = "from the logger", Default = "ZombieTag", Flag = "TR_Remote",
	Callback = function(t)
		trRemoteName = t:gsub("^%s+", ""):gsub("%s+$", "")
		trCache = {}
	end,
})
Combat:Input({
	Name = "Tag Remote Args", Placeholder = "e.g. player", Default = "player", Flag = "TR_Args",
	Callback = function(t) trArgSpec = t end,
})
onUnload(function() trOn = false stopTagAura() end)

Combat:Section("Push Aura")

local PushRules
local function findPushRules()
	if PushRules and PushRules.PUSH then return PushRules end
	if not getloadedmodules then return nil end
	for _, m in ipairs(getloadedmodules()) do
		if typeof(m) == "Instance" and m:IsA("ModuleScript") then
			local ok, t = pcall(require, m)
			if ok and type(t) == "table" and type(t.PUSH) == "table" and type(t.canPush) == "function" then
				PushRules = t
				return t
			end
		end
	end
	return nil
end

-- Remote name is unverified (guessed from the name); args are unknown until the logger shows them
local remoteName, argSpec = "FinalShove", ""
local remoteCache = {}

local function buildPushArgs(plr, char, theirRoot, myRoot)
	local args = {}
	for token in argSpec:gmatch("[^,]+") do
		token = token:lower():gsub("%s", "")
		if token == "char" then table.insert(args, char)
		elseif token == "player" then table.insert(args, plr)
		elseif token == "root" then table.insert(args, theirRoot)
		elseif token == "name" then table.insert(args, plr.Name)
		elseif token == "id" then table.insert(args, plr.UserId)
		elseif token == "dir" then
			local rules = findPushRules()
			local ok, d = false, nil
			if rules and type(rules.pushDir) == "function" then ok, d = pcall(rules.pushDir, myRoot, theirRoot) end
			if not (ok and typeof(d) == "Vector3") then
				local flat = (theirRoot.Position - myRoot.Position) * Vector3.new(1, 0, 1)
				d = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
			end
			table.insert(args, d)
		end
	end
	return args
end

local function firePush(plr, char, theirRoot, myRoot)
	if argSpec:gsub("%s", "") == "" then return false end
	local remote = resolveRemoteByName(remoteCache, remoteName)
	if not remote then return false end
	local args = buildPushArgs(plr, char, theirRoot, myRoot)
	if remote:IsA("RemoteEvent") then
		pcall(function() remote:FireServer(table.unpack(args)) end)
	else
		task.spawn(function() pcall(function() remote:InvokeServer(table.unpack(args)) end) end)
	end
	return true
end

local paOn = false
local paRange, paSlack, paCooldown = 10, 2, 1
local paFace, paSnap, paSnapRange = true, false, 25
local lastPush = setmetatable({}, {__mode = "k"})
local busy = false
local paConn
local lastWarn = 0

local function warnThrottled(text)
	if os.clock() - lastWarn > 10 then
		lastWarn = os.clock()
		Notify(text, 4)
	end
end

local function snapPush(plr, char, theirRoot, myRoot)
	busy = true
	local origin = myRoot.CFrame
	pcall(function()
		local away = (myRoot.Position - theirRoot.Position) * Vector3.new(1, 0, 1)
		away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
		local spot = theirRoot.Position + away * 2.5
		myRoot.CFrame = CFrame.lookAt(spot, Vector3.new(theirRoot.Position.X, spot.Y, theirRoot.Position.Z))
		myRoot.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.1)
		if not (isAlive() and paOn and theirRoot.Parent and myRoot.Parent) then return end
		local ok = true
		local rules = findPushRules()
		if rules then
			local s, can = pcall(rules.canPush, myRoot, char, paSlack)
			ok = s and can == true
		end
		if ok and firePush(plr, char, theirRoot, myRoot) then lastPush[plr] = os.clock() end
		task.wait(0.1)
	end)
	if myRoot.Parent then
		myRoot.CFrame = origin
		myRoot.AssemblyLinearVelocity = Vector3.zero
	end
	busy = false
end

local function stopPushAura()
	if paConn then paConn:Disconnect() paConn = nil end
end

local function startPushAura()
	stopPushAura()
	local acc = 0
	paConn = track(RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 or busy then return end
		acc = 0
		local myRoot, myHum = getRoot(), getHumanoid()
		if not (myRoot and myHum and myHum.Health > 0) or myRoot.Anchored then return end
		if not resolveRemoteByName(remoteCache, remoteName) then
			warnThrottled("Push Aura: Push Remote Name is empty or not found")
			return
		end
		if argSpec:gsub("%s", "") == "" then
			warnThrottled("Push Aura: set Push Remote Args first (use the logger)")
			return
		end
		local rules = findPushRules()
		if not rules then warnThrottled("Push module not found - using distance only") end
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			if validTarget(plr) and now - (lastPush[plr] or 0) >= paCooldown then
				local char, _, theirRoot = aliveParts(plr)
				if theirRoot then
					local delta = theirRoot.Position - myRoot.Position
					local dist = delta.Magnitude
					local flat = delta * Vector3.new(1, 0, 1)
					if dist <= math.max(paRange, paSnap and paSnapRange or 0) then
						if paFace and dist <= paRange and flat.Magnitude > 0.1 then
							myRoot.CFrame = CFrame.lookAt(myRoot.Position, myRoot.Position + flat)
						end
						local accepted = dist <= paRange
						if accepted and rules then
							local s, can = pcall(rules.canPush, myRoot, char, paSlack)
							accepted = s and can == true
						end
						if accepted then
							if firePush(plr, char, theirRoot, myRoot) then lastPush[plr] = now end
						elseif paSnap and amZombie() then
							task.spawn(snapPush, plr, char, theirRoot, myRoot)
							break
						end
					end
				end
			end
		end
	end))
end

Combat:Toggle({Name = "Push Aura", Flag = "PA_On", Callback = function(v)
	paOn = v
	if v then startPushAura() else stopPushAura() end
end})
Combat:Slider({
	Name = "Aura Range (root distance)", Min = 4, Max = 25, Increment = 0.5, Default = 10, Suffix = "studs", Flag = "PA_Range",
	Callback = function(v) paRange = v end,
})
Combat:Slider({
	Name = "Slack Passed To canPush", Min = 0, Max = 4, Increment = 0.25, Default = 2, Suffix = "studs", Flag = "PA_Slack",
	Callback = function(v) paSlack = v end,
})
Combat:Slider({
	Name = "Cooldown Per Target", Min = 0.2, Max = 5, Increment = 0.1, Default = 1, Suffix = "s", Flag = "PA_Cooldown",
	Callback = function(v) paCooldown = v end,
})
Combat:Toggle({Name = "Face Target Before Push", Flag = "PA_Face", Default = true, Callback = function(v) paFace = v end})
Combat:Toggle({Name = "Snap To Target (extends reach)", Flag = "PA_Snap", Callback = function(v) paSnap = v end})
Combat:Slider({
	Name = "Snap Range", Min = 10, Max = 50, Increment = 1, Default = 25, Suffix = "studs", Flag = "PA_SnapRange",
	Callback = function(v) paSnapRange = v end,
})
Combat:Input({
	Name = "Push Remote Name", Placeholder = "from the logger", Default = "FinalShove", Flag = "PA_Remote",
	Callback = function(t)
		remoteName = t:gsub("^%s+", ""):gsub("%s+$", "")
		remoteCache = {}
	end,
})
Combat:Input({
	Name = "Push Remote Args", Placeholder = "e.g. char,dir", Flag = "PA_Args",
	Callback = function(t) argSpec = t end,
})
onUnload(function() paOn = false stopPushAura() end)

Combat:Section("Local Reach")
local reachMult = 1
local origPush
local function applyReach()
	local rules = findPushRules()
	if not rules then return false end
	if not origPush then
		origPush = {}
		for k, v in pairs(rules.PUSH) do
			if type(v) == "number" then origPush[k] = v end
		end
	end
	return (pcall(function()
		for k, v in pairs(origPush) do
			if k ~= "LagSlack" then rules.PUSH[k] = v * reachMult end
		end
	end))
end
local function restoreReach()
	if not (origPush and PushRules) then return end
	pcall(function()
		for k, v in pairs(origPush) do PushRules.PUSH[k] = v end
	end)
end
Combat:Slider({
	Name = "Local Reach Multiplier", Min = 1, Max = 3, Increment = 0.1, Default = 1, Suffix = "x", Flag = "PA_ReachMult",
	Callback = function(v)
		reachMult = v
		if v == 1 then
			restoreReach()
		elseif not applyReach() then
			Notify("Push module not found or locked - multiplier not applied", 4)
		end
	end,
})
onUnload(restoreReach)

Combat:Section("Visuals")

local espOn = false
local highlights = {}
local function clearESP()
	for plr, h in pairs(highlights) do h:Destroy() highlights[plr] = nil end
end
Combat:Toggle({Name = "Player ESP", Flag = "ESPOn", Callback = function(v)
	espOn = v
	if not v then clearESP() end
end})
task.spawn(function()
	while isAlive() do
		task.wait(0.5)
		if espOn then
			for plr, h in pairs(highlights) do
				if not plr.Parent or not validTarget(plr) then h:Destroy() highlights[plr] = nil end
			end
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = validTarget(plr) and plr.Character
				if char then
					local h = highlights[plr]
					if not h or not h.Parent or h.Adornee ~= char then
						if h then h:Destroy() end
						h = new("Highlight", {
							Name = "VXESP", Adornee = char, FillColor = Theme.Accent, FillTransparency = 0.6,
							OutlineColor = Color3.new(1, 1, 1), DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
							Parent = char,
						})
						highlights[plr] = h
					else
						h.FillColor = Theme.Accent
					end
				end
			end
		end
	end
end)
onUnload(clearESP)

Combat:Section("Filters")
Combat:Toggle({Name = "Ignore Teammates", Flag = "IgnoreTeam", Callback = function(v) ignoreTeam = v end})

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
