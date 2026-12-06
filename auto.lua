-- Vital X Mini: Obby + Wheel + Playtime farm, hops once the first reward is claimed
-- Standalone script. Does not touch or load your main VitalX.lua / Combat.lua.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	LocalPlayer = Players.PlayerAdded:Wait()
end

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
	HopSeconds = 15, -- only used as retry backoff if the hop itself fails
	WheelTimeoutFallback = 10, -- mine, overridden by WheelConfig.SpinTime + 4 if that loads
	LoopSeconds = 3, -- mine
	MaxAttempts = 3, -- mine, per-claim resend cap
	ResendGuard = 10, -- mine, seconds between resends of the same claim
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
local WheelCfg, RQC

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

-- Playtime rewards: confirmed from vitalx.lua's AutoPlaytime logic
task.spawn(function()
	local r = ReplicatedStorage:WaitForChild("RewardsQuestsRemote", 15)
	if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
		R.Quests = r
	else
		warn("[VX-Mini] RewardsQuestsRemote missing or unexpected class: " .. (r and r.ClassName or "nil"))
	end
end)

task.spawn(function()
	local inst = ReplicatedStorage:WaitForChild("RewardsQuestsConfig", 15)
	if inst then
		local ok, cfg = pcall(require, inst)
		if ok and type(cfg) == "table" and type(cfg.Playtime) == "table" then RQC = cfg end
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
local function playtimeClaimed(i)
	local v = (LocalPlayer:GetAttribute("PlaytimeClaimed") or 0) / 2 ^ (i - 1)
	return math.floor(v) % 2 == 1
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

------------------------------------------------------------ Auto Playtime Rewards (remote, confirmed "ClaimPlaytime", i)
local sentAt, attempts, gaveUp = {}, {}, {}
local function tryClaim(key, due, send)
	if not due then attempts[key], gaveUp[key] = nil, nil return false end
	if (attempts[key] or 0) >= CFG.MaxAttempts then
		if not gaveUp[key] then
			gaveUp[key] = true
			log(key .. ": still claimable after " .. CFG.MaxAttempts .. " sends, pausing it")
		end
		return false
	end
	if sentAt[key] and os.clock() - sentAt[key] < CFG.ResendGuard then return false end
	sentAt[key] = os.clock()
	attempts[key] = (attempts[key] or 0) + 1
	send()
	return true
end

local function claimPlaytimeRewards()
	if not (R.Quests and RQC) then return end
	local joined = LocalPlayer:GetAttribute("JoinTime")
	if type(joined) ~= "number" then return end
	local elapsed = workspace:GetServerTimeNow() - joined
	for i, v in ipairs(RQC.Playtime) do
		if not alive then return end
		if type(v) == "table" and type(v.minutes) == "number" then
			local due = not playtimeClaimed(i) and elapsed >= v.minutes * 60
			tryClaim("pt" .. i, due, function()
				R.Quests:FireServer("ClaimPlaytime", i)
				log(string.format("Playtime reward %d claim sent (cash: %s)", i, tostring(v.cash)))
			end)
		end
	end
end

------------------------------------------------------------ Server hop
local consecutiveFailures = 0
local nextHopAt = nil -- read by the GUI below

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

------------------------------------------------------------ small side GUI
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local guiParent = (gethui and gethui()) or PlayerGui

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "VitalXMiniHUD"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = guiParent

local Frame = Instance.new("Frame")
Frame.Name = "Card"
Frame.AnchorPoint = Vector2.new(1, 0.5)
Frame.Position = UDim2.new(1, -10, 0.5, 0)
Frame.Size = UDim2.new(0, 150, 0, 78)
Frame.BackgroundColor3 = Color3.fromRGB(13, 13, 18)
Frame.BackgroundTransparency = 0.1
Frame.Parent = ScreenGui

local cardCorner = Instance.new("UICorner", Frame)
cardCorner.CornerRadius = UDim.new(0, 8)
local cardStroke = Instance.new("UIStroke", Frame)
cardStroke.Color = Color3.fromRGB(130, 90, 255)
cardStroke.Thickness = 1
cardStroke.Transparency = 0.3

local cardPadding = Instance.new("UIPadding", Frame)
cardPadding.PaddingTop = UDim.new(0, 8)
cardPadding.PaddingLeft = UDim.new(0, 10)
cardPadding.PaddingRight = UDim.new(0, 10)

local cardList = Instance.new("UIListLayout", Frame)
cardList.Padding = UDim.new(0, 2)
cardList.SortOrder = Enum.SortOrder.LayoutOrder

local Title = Instance.new("TextLabel")
Title.BackgroundTransparency = 1
Title.Size = UDim2.new(1, 0, 0, 16)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextColor3 = Color3.fromRGB(130, 90, 255)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Text = "VITAL X"
Title.LayoutOrder = 1
Title.Parent = Frame

local HopLabel = Instance.new("TextLabel")
HopLabel.BackgroundTransparency = 1
HopLabel.Size = UDim2.new(1, 0, 0, 16)
HopLabel.Font = Enum.Font.Gotham
HopLabel.TextSize = 12
HopLabel.TextColor3 = Color3.fromRGB(238, 238, 246)
HopLabel.TextXAlignment = Enum.TextXAlignment.Left
HopLabel.Text = "Next hop: -"
HopLabel.LayoutOrder = 2
HopLabel.Parent = Frame

local RewardLabel = Instance.new("TextLabel")
RewardLabel.BackgroundTransparency = 1
RewardLabel.Size = UDim2.new(1, 0, 0, 16)
RewardLabel.Font = Enum.Font.Gotham
RewardLabel.TextSize = 12
RewardLabel.TextColor3 = Color3.fromRGB(238, 238, 246)
RewardLabel.TextXAlignment = Enum.TextXAlignment.Left
RewardLabel.Text = "Reward: -"
RewardLabel.LayoutOrder = 3
RewardLabel.Parent = Frame

local function fmtMMSS(sec)
	if sec == nil then return "-" end
	sec = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

local function nextRewardSeconds()
	if not (R.Quests and RQC) then return nil end
	local joined = LocalPlayer:GetAttribute("JoinTime")
	if type(joined) ~= "number" then return nil end
	local elapsed = workspace:GetServerTimeNow() - joined
	local best
	for i, v in ipairs(RQC.Playtime) do
		if type(v) == "table" and type(v.minutes) == "number" and not playtimeClaimed(i) then
			local left = v.minutes * 60 - elapsed
			if left <= 0 then return 0 end
			if not best or left < best then best = left end
		end
	end
	return best
end

task.spawn(function()
	while alive do
		HopLabel.Text = "Next hop: " .. (nextHopAt and fmtMMSS(nextHopAt - os.clock()) or "-")
		local r = nextRewardSeconds()
		RewardLabel.Text = "Reward: " .. (r == nil and "-" or (r <= 0 and "READY" or fmtMMSS(r)))
		task.wait(1)
	end
end)

if _G.VitalXMini_Unload then pcall(_G.VitalXMini_Unload) end
_G.VitalXMini_Unload = function()
	alive = false
	pcall(function() ScreenGui:Destroy() end)
end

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
			claimPlaytimeRewards()
		end)
		if not ok then warn("[VX-Mini] loop error: " .. tostring(err)) end
		task.wait(CFG.LoopSeconds)
	end
end)

-- Hop only once the first unclaimed Playtime reward has been claimed
task.spawn(function()
	local t0 = os.clock()
	while alive and not (R.Quests and RQC) and os.clock() - t0 < 20 do task.wait(0.5) end
	if not (R.Quests and RQC) then
		log("RewardsQuestsRemote/RewardsQuestsConfig never loaded - can't tell when the first reward is claimable, not hopping")
		nextHopAt = nil
		return
	end

	local firstIndex
	for i, v in ipairs(RQC.Playtime) do
		if type(v) == "table" and type(v.minutes) == "number" and not playtimeClaimed(i) then
			firstIndex = i
			break
		end
	end
	if not firstIndex then
		log("No unclaimed Playtime reward found - not hopping")
		nextHopAt = nil
		return
	end

	log("Waiting for Playtime reward " .. firstIndex .. " to be claimed before hopping")
	while alive and not playtimeClaimed(firstIndex) do
		local joined = LocalPlayer:GetAttribute("JoinTime")
		if type(joined) == "number" then
			local left = (RQC.Playtime[firstIndex].minutes * 60) - (workspace:GetServerTimeNow() - joined)
			nextHopAt = os.clock() + math.max(left, 0)
		end
		task.wait(1)
	end
	if not alive then return end

	nextHopAt = nil
	log("Playtime reward " .. firstIndex .. " claimed - hopping now")
	task.wait(1)
	serverHop()

	while alive and consecutiveFailures > 0 do
		local waitTime = CFG.HopSeconds + math.min(consecutiveFailures * 5, 60)
		log("Hop failed, retrying in " .. waitTime .. "s")
		nextHopAt = os.clock() + waitTime
		task.wait(waitTime)
		if alive then serverHop() end
	end
end)

log("Running: Auto Obby, Auto Wheel, Auto Playtime Rewards. Will hop once the first reward is claimed.")
installAutoExec()
