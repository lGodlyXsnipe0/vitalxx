-- Vital X Mini: Obby + Wheel farm, auto teleport to a 3rd spot, 15s server hop
-- Standalone script. Does not touch or load your main VitalX.lua / Combat.lua.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local GAME_ID = 10779289518
if game.GameId ~= GAME_ID then
	warn("[VX-Mini] Wrong game (GameId " .. game.GameId .. "), stopping")
	return
end

local alive = true
local conns = {}
local function track(c) table.insert(conns, c) return c end

local function log(t) print("[VX-Mini] " .. tostring(t)) end

------------------------------------------------------------ auto-run after hop/rejoin + autoexec on launch
local SCRIPT_URL = "" -- <<< PUT THE RAW URL YOU LOAD THIS SCRIPT FROM HERE, e.g. "https://raw.githubusercontent.com/you/repo/main/mini.lua"

local function queueNextRun()
	if SCRIPT_URL == "" then
		log("SCRIPT_URL is blank - can't queue auto-run after this hop")
		return "nourl"
	end
	local src = string.format('loadstring(game:HttpGet(%q))()', SCRIPT_URL)
	if queue_on_teleport then
		local ok = pcall(queue_on_teleport, src)
		if ok then return "queued" end
	end
	if syn and syn.queue_on_teleport then
		local ok = pcall(syn.queue_on_teleport, src)
		if ok then return "queued" end
	end
	log("No queue_on_teleport in this executor - script will not resume after the hop")
	return "nosupport"
end

local canFiles = (writefile and readfile and isfile and isfolder and makefolder) and true or false
local AUTOEXEC_FILE = "autoexec/VitalX_Mini_AutoExec.lua"

local function installAutoExec()
	if not canFiles then
		log("No file access - can't install Auto Execute")
		return
	end
	if SCRIPT_URL == "" then
		log("SCRIPT_URL is blank - can't install Auto Execute")
		return
	end
	if not isfolder("autoexec") then
		local ok = pcall(makefolder, "autoexec")
		if not ok then
			log("Couldn't create the autoexec folder - check your executor's autoexec location")
			return
		end
	end
	local src = string.format('loadstring(game:HttpGet(%q))()', SCRIPT_URL)
	local ok = pcall(writefile, AUTOEXEC_FILE, src)
	log(ok and "Auto Execute installed - this will run every executor/game launch"
		or "Couldn't write the autoexec file")
end

------------------------------------------------------------ config
local CFG = {
	PressESpot = Vector3.new(-10.2, 113.4, -30.2), -- unverified: what this grants is unknown, we just fire the nearest prompt here
	PromptRange = 15, -- studs, mine
	TweenSpeed = 8, -- studs/sec, mine (slow, not an instant snap)
	HopSeconds = 15, -- requested; Roblox may throttle/refuse hops this frequent
	WheelTimeoutFallback = 10, -- mine, overridden by WheelConfig.SpinTime + 4 if that loads
	ObbyRewardDefault = 67, -- ObbyRewardTimer
	LoopSeconds = 3, -- mine
}

------------------------------------------------------------ character helpers
local function getHumanoid()
	local char = LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end
local function waitForCharacter(timeout)
	local t0 = os.clock()
	while alive and not (getRoot() and getHumanoid()) and os.clock() - t0 < timeout do task.wait(0.2) end
	return getRoot() ~= nil
end

local currentTween
local function tweenTo(pos)
	local root = getRoot()
	if not root then return end
	if currentTween then currentTween:Cancel() end
	local dist = (root.Position - pos).Magnitude
	root.Anchored = true
	currentTween = TweenService:Create(root, TweenInfo.new(math.max(dist / CFG.TweenSpeed, 0.1), Enum.EasingStyle.Linear), {CFrame = CFrame.new(pos)})
	currentTween.Completed:Connect(function() root.Anchored = false end)
	currentTween:Play()
	return currentTween
end

------------------------------------------------------------ remotes / config (confirmed names from the decompiled files)
local R = {}
local WheelCfg

task.spawn(function()
	local r = ReplicatedStorage:WaitForChild("WheelRemote", 15)
	if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
		R.Wheel = r
		track(R.Wheel.OnClientEvent:Connect(function(kind, idx, text)
			if kind == "Prize" then log("Wheel prize: " .. tostring(idx) .. " / " .. tostring(text)) end
		end))
	else
		warn("[VX-Mini] WheelRemote missing or unexpected class: " .. (r and r.ClassName or "nil"))
	end
end)

task.spawn(function()
	local inst = ReplicatedStorage:WaitForChild("WheelConfig", 15)
	if inst then
		local ok, cfg = pcall(require, inst)
		if ok and type(cfg) == "table" and type(cfg.Segments) == "table" then WheelCfg = cfg end
	end
end)

local function wheelTimeout()
	if WheelCfg and type(WheelCfg.SpinTime) == "number" then return WheelCfg.SpinTime + 4 end
	return CFG.WheelTimeoutFallback
end
local function wheelSpinsNow()
	return (LocalPlayer:GetAttribute("WheelSpins") or 0) + (LocalPlayer:GetAttribute("FreeSpin") and 1 or 0)
end
local function inLobby()
	return LocalPlayer:GetAttribute("Role") == nil and LocalPlayer:GetAttribute("InRound") ~= true
end

------------------------------------------------------------ Auto Obby (touch, confirmed from ObbyRewardTimer)
local function claimObby()
	local now = workspace:GetServerTimeNow()
	local ready = LocalPlayer:GetAttribute("ObbyRewardReadyAt")
	if type(ready) == "number" and ready > now then return false end

	local model = workspace:FindFirstChild("ObbyRewardButton")
	local btn = model and model:FindFirstChild("Button")
	local hrp = getRoot()
	if not (btn and btn:IsA("BasePart") and hrp) then return false end
	if not firetouchinterest then log("Executor lacks firetouchinterest, can't claim Obby") return false end

	local before = ready
	firetouchinterest(hrp, btn, 0)
	task.wait(0.1)
	firetouchinterest(hrp, btn, 1)
	task.wait(1)
	local after = LocalPlayer:GetAttribute("ObbyRewardReadyAt")
	if type(after) == "number" and (type(before) ~= "number" or after > before) then
		log("Obby claimed, next in " .. math.ceil(after - workspace:GetServerTimeNow()) .. "s")
		return true
	end
	log("Obby touch sent but ObbyRewardReadyAt didn't change (server likely rejected it, or you're not near the button)")
	return false
end

------------------------------------------------------------ Auto Wheel (remote, confirmed "Spin" fires with no args)
local wheelBusy, lastSpins = false, nil
local function spinAttempt()
	if not R.Wheel or wheelBusy then return end
	local spins = wheelSpinsNow()
	lastSpins = spins
	if spins > 0 and inLobby() then
		wheelBusy = true
		R.Wheel:FireServer("Spin")
		log("Wheel spin sent (spins before: " .. spins .. ")")
		task.delay(wheelTimeout(), function() wheelBusy = false end)
	end
end

------------------------------------------------------------ Press E spot (unverified reward - fires the nearest prompt only)
local function nearestPrompt(pos, range)
	local best, bestDist
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Enabled then
			local holder = d.Parent
			local p
			if holder:IsA("BasePart") then p = holder.Position
			elseif holder:IsA("Attachment") then p = holder.WorldPosition
			elseif holder:IsA("Model") then local ok, pivot = pcall(holder.GetPivot, holder) p = ok and pivot.Position end
			if p then
				local dist = (p - pos).Magnitude
				if dist < range and (not bestDist or dist < bestDist) then best, bestDist = d, dist end
			end
		end
	end
	return best, bestDist
end

local pressEDone = false
local function doPressESpot()
	if pressEDone then return end
	if not fireproximityprompt then log("Executor lacks fireproximityprompt, can't press E") return end
	local tw = tweenTo(CFG.PressESpot)
	if tw then tw.Completed:Wait() end
	task.wait(0.5)
	local root = getRoot()
	if not root then return end
	local prompt, dist = nearestPrompt(root.Position, CFG.PromptRange)
	if not prompt then
		log("No ProximityPrompt within " .. CFG.PromptRange .. " studs of the spot - nothing to press (unverified location)")
		pressEDone = true
		return
	end
	fireproximityprompt(prompt)
	log(string.format("Pressed E on %s (%.1f studs away) - what this grants is unverified", prompt.Name, dist))
	pressEDone = true
end

------------------------------------------------------------ Server hop every CFG.HopSeconds (requested; may be throttled by Roblox at this rate)
local function serverHop()
	local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if not ok then log("Couldn't get the server list: " .. tostring(body)) return end
	local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, body)
	if not decodeOk then log("Server list didn't decode") return end
	local servers = {}
	for _, s in ipairs(data.data or {}) do
		if s.id ~= game.JobId and s.playing < s.maxPlayers then table.insert(servers, s.id) end
	end
	if #servers == 0 then log("No other servers to hop to right now") return end
	log("Hopping servers...")
	queueNextRun()
	TeleportService:TeleportToPlaceInstance(game.PlaceId, servers[math.random(#servers)], LocalPlayer)
end

track(TeleportService.TeleportInitFailed:Connect(function(_, result, errMsg)
	log("Teleport failed (" .. tostring(result) .. "): " .. tostring(errMsg) .. " - will try again next cycle")
end))

------------------------------------------------------------ start
log("Waiting for your character...")
if not waitForCharacter(20) then
	log("Character never loaded, stopping")
	return
end

task.spawn(doPressESpot)

task.spawn(function()
	while alive do
		local ok, err = pcall(function()
			claimObby()
			spinAttempt()
		end)
		if not ok then warn("[VX-Mini] loop error: " .. tostring(err)) end
		task.wait(CFG.LoopSeconds)
	end
end)

task.spawn(function()
	while alive do
		task.wait(CFG.HopSeconds)
		if alive then serverHop() end
	end
end)

log("Running: Auto Obby, Auto Wheel, pressing E at the spot once, hopping every " .. CFG.HopSeconds .. "s")
installAutoExec()
