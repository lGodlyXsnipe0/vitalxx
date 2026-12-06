-- Vital X Mini: Obby + Wheel farm, 15s server hop (with backoff on failure)
-- Standalone script. Does not touch or load your main VitalX.lua / Combat.lua.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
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
local SCRIPT_URL = "https://raw.githubusercontent.com/lGodlyXsnipe0/vitalxx/refs/heads/main/auto.lua"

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

------------------------------------------------------------ Server hop every CFG.HopSeconds, with backoff on failure
local consecutiveFailures = 0

local function serverHop()
	local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if not ok then
		consecutiveFailures += 1
		log("Server list request FAILED (" .. consecutiveFailures .. " in a row): " .. tostring(body))
		return
	end
	local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, body)
	if not decodeOk then
		consecutiveFailures += 1
		log("Server list didn't decode (" .. consecutiveFailures .. " in a row) - likely got an error page back, not JSON")
		return
	end
	local servers = {}
	for _, s in ipairs(data.data or {}) do
		if s.id ~= game.JobId and s.playing < s.maxPlayers then table.insert(servers, s.id) end
	end
	if #servers == 0 then
		log("No other servers to hop to right now")
		return
	end
	consecutiveFailures = 0
	log("Hopping servers...")
	local how = queueNextRun()
	log("queue_on_teleport result: " .. tostring(how))
	TeleportService:TeleportToPlaceInstance(game.PlaceId, servers[math.random(#servers)], LocalPlayer)
end

track(TeleportService.TeleportInitFailed:Connect(function(_, result, errMsg)
	consecutiveFailures += 1
	log("Teleport failed (" .. tostring(result) .. "): " .. tostring(errMsg) .. " - will try again next cycle")
end))

------------------------------------------------------------ start
log("Waiting for your character...")
if not waitForCharacter(20) then
	log("Character never loaded, stopping")
	return
end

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
		local waitTime = CFG.HopSeconds + math.min(consecutiveFailures * 5, 60) -- back off up to +60s after repeated failures
		if consecutiveFailures > 0 then
			log("Backing off - waiting " .. waitTime .. "s before next hop attempt (" .. consecutiveFailures .. " failures so far)")
		end
		task.wait(waitTime)
		if alive then serverHop() end
	end
end)

log("Running: Auto Obby, Auto Wheel, hopping every " .. CFG.HopSeconds .. "s (with backoff on failure)")
installAutoExec()
