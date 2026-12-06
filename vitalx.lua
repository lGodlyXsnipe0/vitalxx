-- Vital X
-- Custom UI, no external libraries. Press Left Alt (changeable in Settings) to hide/show the menu.

if _G.VitalX_Unload then pcall(_G.VitalX_Unload) end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local StatsService = game:GetService("Stats")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local KEY = "VitalX-CHANGE-ME"          -- your key
local TOGGLE_KEY = Enum.KeyCode.LeftAlt -- default menu key, changeable in Settings
local bindingKey = false -- true while a keybind box is waiting for a key (so that key doesn't toggle the menu)
local FOLDER = "VitalX"
local CONFIG_FILE = FOLDER .. "/config.json"
local PROFILE_DIR = FOLDER .. "/profiles"

local canFiles = (writefile and readfile and isfile and isfolder and makefolder) and true or false

local alive = true
local conns = {}
local function track(c) table.insert(conns, c) return c end

---------------------------------------------------------------- File helpers
local function ensureFolders()
	if not canFiles then return end
	if not isfolder(FOLDER) then makefolder(FOLDER) end
	if not isfolder(PROFILE_DIR) then makefolder(PROFILE_DIR) end
end

local function readJSON(path)
	if not (canFiles and isfile(path)) then return nil end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	return ok and data or nil
end

local function writeJSON(path, data)
	if not canFiles then return end
	ensureFolders()
	writefile(path, HttpService:JSONEncode(data))
end

---------------------------------------------------------------- UI library
local Theme = {
	Bg = Color3.fromRGB(13, 13, 18),
	Side = Color3.fromRGB(18, 18, 25),
	Item = Color3.fromRGB(24, 24, 33),
	ItemHover = Color3.fromRGB(32, 32, 44),
	Off = Color3.fromRGB(48, 48, 62),
	Accent = Color3.fromRGB(130, 90, 255),
	Text = Color3.fromRGB(238, 238, 246),
	SubText = Color3.fromRGB(140, 140, 160),
	Stroke = Color3.fromRGB(38, 38, 52),
}

-- Everything that uses the accent color registers a refresh function here,
-- so changing the theme color updates the whole menu instantly.
local accentHooks = {}
local function onAccent(fn) table.insert(accentHooks, fn) end
local function setAccent(color)
	Theme.Accent = color
	for _, fn in ipairs(accentHooks) do pcall(fn) end
end

local function new(class, props, children)
	local o = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else o[k] = v end
	end
	for _, c in ipairs(children or {}) do c.Parent = o end
	o.Parent = parent
	return o
end

local function corner(r) return new("UICorner", {CornerRadius = UDim.new(0, r or 6)}) end
local function tween(o, t, props) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad), props):Play() end

local guiParent = (gethui and gethui()) or PlayerGui
local ScreenGui = new("ScreenGui", {
	Name = "VitalX", ResetOnSpawn = false, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = guiParent,
})

-- Things to put back when the script is destroyed (lighting, camera, ...)
local unloadHooks = {}
local function onUnload(fn) table.insert(unloadHooks, fn) end

local function Unload()
	alive = false
	for _, fn in ipairs(unloadHooks) do pcall(fn) end
	local pad = workspace:FindFirstChild("VitalXWinPad")
	if pad then pad:Destroy() end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	ScreenGui:Destroy()
	_G.VitalX_Unload = nil
end
_G.VitalX_Unload = Unload

-- Notifications
local NotifyHolder = new("Frame", {
	BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16), Size = UDim2.new(0, 260, 1, -32), Parent = ScreenGui,
}, {
	new("UIListLayout", {VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}),
})

local notifyOrder = 0
local function Notify(text, duration)
	duration = duration or 4
	notifyOrder += 1
	-- holder keeps the list layout steady while the card slides in from the right
	local holder = new("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = notifyOrder, Parent = NotifyHolder,
	})
	local card = new("Frame", {
		BackgroundColor3 = Theme.Bg, Position = UDim2.new(1, 20, 0, 0), Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true, Parent = holder,
	}, {corner(8), new("UIStroke", {Color = Theme.Stroke})})
	new("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card,
	}, {
		new("UIPadding", {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 12)}),
		new("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}),
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Font = Enum.Font.GothamBold, TextSize = 13,
			TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Left, Text = "VITAL X", LayoutOrder = 1,
		}),
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
			Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
			Text = text, LayoutOrder = 2,
		}),
	})
	-- accent strip on the left and a bar that shrinks until the toast goes away
	new("Frame", {
		Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = card,
	})
	local timer = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = card,
	})
	tween(card, 0.25, {Position = UDim2.new(0, 0, 0, 0)})
	TweenService:Create(timer, TweenInfo.new(duration, Enum.EasingStyle.Linear), {Size = UDim2.new(0, 0, 0, 2)}):Play()
	task.delay(duration, function()
		if not card.Parent then return end
		tween(card, 0.25, {Position = UDim2.new(1, 20, 0, 0)})
		task.wait(0.25)
		holder:Destroy()
	end)
end

-- Key system
local function checkKey()
	local saved = canFiles and isfile(FOLDER .. "/key.txt") and readfile(FOLDER .. "/key.txt")
	if saved == KEY then return end

	local done = Instance.new("BindableEvent")
	local frame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 320, 0, 150),
		BackgroundColor3 = Theme.Bg, Parent = ScreenGui,
	}, {corner(10), new("UIStroke", {Color = Theme.Accent, Transparency = 0.4})})
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 12), Size = UDim2.new(1, 0, 0, 24),
		Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = Theme.Accent, Text = "Vital X | Key", Parent = frame,
	})
	local box = new("TextBox", {
		Position = UDim2.new(0, 20, 0, 50), Size = UDim2.new(1, -40, 0, 34), BackgroundColor3 = Theme.Item,
		PlaceholderText = "Enter key", PlaceholderColor3 = Theme.SubText, Text = "", ClearTextOnFocus = false,
		Font = Enum.Font.Gotham, TextSize = 14, TextColor3 = Theme.Text, Parent = frame,
	}, {corner(6)})
	local submit = new("TextButton", {
		Position = UDim2.new(0, 20, 0, 96), Size = UDim2.new(1, -40, 0, 34), BackgroundColor3 = Theme.Accent,
		Text = "Submit", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1, 1, 1), Parent = frame,
	}, {corner(6)})

	submit.MouseButton1Click:Connect(function()
		if box.Text == KEY then
			if canFiles then ensureFolders() writefile(FOLDER .. "/key.txt", KEY) end
			frame:Destroy()
			done:Fire()
		else
			box.Text = ""
			box.PlaceholderText = "Wrong key"
		end
	end)
	done.Event:Wait()
end

checkKey()
if not alive then return end

-- Window
local Main = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 640, 0, 420),
	BackgroundColor3 = Theme.Bg, ClipsDescendants = true, Parent = ScreenGui,
}, {corner(12)})
local MainScale = new("UIScale", {Parent = Main})
local MainStroke = new("UIStroke", {Color = Theme.Accent, Thickness = 1.5, Transparency = 0.2, Parent = Main})
-- the border fades from the accent color into the normal stroke color
local strokeGradient = new("UIGradient", {Rotation = 35, Parent = MainStroke})
local function paintStroke()
	strokeGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Accent),
		ColorSequenceKeypoint.new(0.45, Theme.Stroke),
		ColorSequenceKeypoint.new(1, Theme.Stroke),
	})
	MainStroke.Color = Color3.new(1, 1, 1)
end
paintStroke()
onAccent(paintStroke)

local TopBar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Active = true, Parent = Main,
})
new("Frame", { -- divider under the top bar
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0, Parent = TopBar,
})

-- logo badge
local Logo = new("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.new(0, 30, 0, 30),
	BackgroundColor3 = Theme.Accent, Parent = TopBar,
}, {
	corner(8),
	new("UIGradient", {Rotation = 45, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))}),
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBlack, TextSize = 17,
		TextColor3 = Color3.new(1, 1, 1), Text = "V",
	}),
})
onAccent(function() Logo.BackgroundColor3 = Theme.Accent end)

local TitleLabel = new("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.new(0, 54, 0, 8), Size = UDim2.new(0, 200, 0, 18),
	Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Vital X", Parent = TopBar,
})
local HintLabel = new("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.new(0, 54, 0, 26), Size = UDim2.new(0, 170, 0, 14),
	Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
	Text = TOGGLE_KEY.Name .. " to hide", Parent = TopBar,
})

-- search box: filters the buttons on every tab (wired up after the tab system below)
local SearchBox = new("TextBox", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 236, 0.5, 0), Size = UDim2.new(0, 160, 0, 26),
	BackgroundColor3 = Theme.Item, Text = "", PlaceholderText = "🔍  Search...", PlaceholderColor3 = Theme.SubText,
	TextColor3 = Theme.Text, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false, ClipsDescendants = true, Parent = TopBar,
}, {corner(13), new("UIStroke", {Color = Theme.Stroke}), new("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 10)})})

-- live FPS / ping pill (filled in by the Tools section further down)
local StatsPill = new("TextLabel", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -84, 0.5, 0), Size = UDim2.new(0, 140, 0, 26),
	BackgroundColor3 = Theme.Item, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.SubText,
	Text = "", Parent = TopBar,
}, {corner(13), new("UIStroke", {Color = Theme.Stroke})})

local function topButton(text, offset, hoverColor)
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, offset, 0.5, 0), Size = UDim2.new(0, 28, 0, 28),
		BackgroundColor3 = Theme.Item, Text = text, Font = Enum.Font.GothamBold, TextSize = 16,
		TextColor3 = Theme.SubText, AutoButtonColor = false, Parent = TopBar,
	}, {corner(8)})
	b.MouseEnter:Connect(function() tween(b, 0.12, {BackgroundColor3 = hoverColor, TextColor3 = Color3.new(1, 1, 1)}) end)
	b.MouseLeave:Connect(function() tween(b, 0.12, {BackgroundColor3 = Theme.Item, TextColor3 = Theme.SubText}) end)
	return b
end
topButton("×", -12, Color3.fromRGB(220, 60, 70)).MouseButton1Click:Connect(Unload)
topButton("–", -46, Theme.ItemHover).MouseButton1Click:Connect(function()
	Main.Visible = false
	Notify("Hidden. Press " .. TOGGLE_KEY.Name .. " to open.", 3)
end)

-- small pop-in when the menu is opened with the menu key
local function showMenu()
	Main.Visible = true
	MainScale.Scale = 0.94
	tween(MainScale, 0.18, {Scale = 1})
end

-- Floating "V" button to open/close the menu (for phones/tablets; on by default there).
-- Drag it to move it, tap it to toggle. Shown/hidden from Settings > Menu.
local MenuButton = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 60, 0.5, 0), Size = UDim2.new(0, 46, 0, 46),
	BackgroundColor3 = Theme.Accent, Text = "V", Font = Enum.Font.GothamBlack, TextSize = 22,
	TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, Visible = false, Parent = ScreenGui,
}, {corner(23), new("UIStroke", {Color = Color3.new(1, 1, 1), Transparency = 0.6, Thickness = 2})})
onAccent(function() MenuButton.BackgroundColor3 = Theme.Accent end)
do
	local pressing, moved, startInput, startPos
	MenuButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressing, moved, startInput, startPos = true, false, input.Position, MenuButton.Position
			input.Changed:Connect(function()
				if input.UserInputState ~= Enum.UserInputState.End or not pressing then return end
				pressing = false
				if not moved then -- a tap, not a drag
					if Main.Visible then Main.Visible = false else showMenu() end
				end
			end)
		end
	end)
	track(UserInputService.InputChanged:Connect(function(input)
		if not pressing then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local d = input.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				MenuButton.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end))
end

do -- dragging
	local dragging, dragStart, startPos
	TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, input.Position, Main.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	track(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
end

track(UserInputService.InputBegan:Connect(function(input, typing)
	if typing or input.KeyCode ~= TOGGLE_KEY then return end
	if bindingKey then return end
	if Main.Visible then Main.Visible = false else showMenu() end
end))

-- Left panel: tab list on top, your profile at the bottom
local SidePanel = new("Frame", {
	Position = UDim2.new(0, 10, 0, 60), Size = UDim2.new(0, 160, 1, -70), BackgroundColor3 = Theme.Side, Parent = Main,
}, {corner(10), new("UIStroke", {Color = Theme.Stroke})})

local Sidebar = new("ScrollingFrame", {
	Size = UDim2.new(1, 0, 1, -58), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = SidePanel,
}, {
	new("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}),
	new("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}),
})

do -- profile card
	local card = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, 44),
		BackgroundColor3 = Theme.Item, Parent = SidePanel,
	}, {corner(8)})
	local avatar = new("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.new(0, 32, 0, 32),
		BackgroundColor3 = Theme.Off, Image = "", Parent = card,
	}, {corner(16)})
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)
		if ok then avatar.Image = img end
	end)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 46, 0, 6), Size = UDim2.new(1, -52, 0, 16),
		Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = LocalPlayer.DisplayName, Parent = card,
	})
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 46, 0, 22), Size = UDim2.new(1, -52, 0, 14),
		Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = "@" .. LocalPlayer.Name, Parent = card,
	})
end

-- Right side: page title + the pages
local ContentArea = new("Frame", {
	Position = UDim2.new(0, 182, 0, 60), Size = UDim2.new(1, -192, 1, -70), BackgroundTransparency = 1, Parent = Main,
})
local PageTitle = new("TextLabel", {
	BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Font = Enum.Font.GothamBold, TextSize = 18,
	TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = ContentArea,
})
local Content = new("Frame", {
	Position = UDim2.new(0, 0, 0, 32), Size = UDim2.new(1, 0, 1, -32), BackgroundTransparency = 1, Parent = ContentArea,
})

-- Flags / config
local Flags = {}
local configLoaded, configDirty = false, false
local function markDirty() if configLoaded then configDirty = true end end
local function collectFlags()
	local d = {}
	for flag, api in pairs(Flags) do d[flag] = api.Get() end
	return d
end
local function applyFlags(d)
	for flag, v in pairs(d) do
		local api = Flags[flag]
		if api then pcall(api.Set, v) end
	end
end

-- Tabs + elements
local tabs = {}
local Tab = {}
Tab.__index = Tab

local currentTab
local function selectTab(tab)
	currentTab = tab
	PageTitle.Text = tab.Name
	for _, t in ipairs(tabs) do
		local on = t == tab
		t.Page.Visible = on
		tween(t.TabButton, 0.15, {
			BackgroundTransparency = on and 0 or 1,
			TextColor3 = on and Theme.Text or Theme.SubText,
		})
		tween(t.Indicator, 0.15, {Size = on and UDim2.new(0, 3, 0, 16) or UDim2.new(0, 3, 0, 0)})
	end
	if tab.Page.Visible then
		-- slide the page in a little
		tab.Page.Position = UDim2.new(0, 10, 0, 0)
		tween(tab.Page, 0.18, {Position = UDim2.new(0, 0, 0, 0)})
	end
end

local function CreateTab(name)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.Item, BackgroundTransparency = 1, Text = name,
		Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false, LayoutOrder = #tabs + 1, Parent = Sidebar,
	}, {corner(8), new("UIPadding", {PaddingLeft = UDim.new(0, 14)})})
	local indicator = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -14, 0.5, 0), Size = UDim2.new(0, 3, 0, 0),
		BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = btn,
	}, {corner(2)})
	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false, Parent = Content,
	}, {
		new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}),
		new("UIPadding", {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingTop = UDim.new(0, 1), PaddingLeft = UDim.new(0, 1)}),
	})
	local tab = setmetatable({TabButton = btn, Indicator = indicator, Page = page, Name = name, order = 0}, Tab)
	table.insert(tabs, tab)
	onAccent(function()
		page.ScrollBarImageColor3 = Theme.Accent
		indicator.BackgroundColor3 = Theme.Accent
	end)
	btn.MouseEnter:Connect(function() if currentTab ~= tab then tween(btn, 0.1, {TextColor3 = Theme.Text}) end end)
	btn.MouseLeave:Connect(function() if currentTab ~= tab then tween(btn, 0.1, {TextColor3 = Theme.SubText}) end end)
	btn.MouseButton1Click:Connect(function() selectTab(tab) end)
	if #tabs == 1 then selectTab(tab) end
	return tab
end

function Tab:_next() self.order += 1 return self.order end

do -- Search: hides rows whose text doesn't match, on every tab. Tabs with no matches go dim.
	local function rowMatches(row, q)
		for _, d in ipairs(row:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
				local t = (d.ContentText ~= "" and d.ContentText or d.Text):lower()
				if t:find(q, 1, true) then return true end
			end
		end
		return false
	end

	local function runSearch()
		local q = SearchBox.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
		local firstHit
		for _, t in ipairs(tabs) do
			local hits = 0
			for _, row in ipairs(t.Page:GetChildren()) do
				if row:IsA("GuiObject") then
					if q == "" then
						row.Visible = true
					elseif row.Name == "VXSection" then
						row.Visible = false -- section headers hide while searching
					else
						row.Visible = rowMatches(row, q)
						if row.Visible then hits += 1 end
					end
				end
			end
			t.TabButton.TextTransparency = (q ~= "" and hits == 0) and 0.6 or 0
			if q ~= "" and hits > 0 and not firstHit then firstHit = t end
		end
		-- jump to a tab that has results if the current one has none
		if firstHit and currentTab then
			local any = false
			for _, row in ipairs(currentTab.Page:GetChildren()) do
				if row:IsA("GuiObject") and row.Visible then any = true break end
			end
			if not any then selectTab(firstHit) end
		end
	end
	track(SearchBox:GetPropertyChangedSignal("Text"):Connect(runSearch))
end

function Tab:_item(height)
	return new("Frame", {
		Size = UDim2.new(1, 0, 0, height or 38), BackgroundColor3 = Theme.Item, LayoutOrder = self:_next(), Parent = self.Page,
	}, {corner(8), new("UIStroke", {Color = Theme.Stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})})
end

local function itemLabel(parent, text)
	return new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -28, 0, 38),
		Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		Text = text, Parent = parent,
	})
end

local function hover(frame, button)
	button.MouseEnter:Connect(function() tween(frame, 0.1, {BackgroundColor3 = Theme.ItemHover}) end)
	button.MouseLeave:Connect(function() tween(frame, 0.1, {BackgroundColor3 = Theme.Item}) end)
end

function Tab:Section(text)
	local holder = new("Frame", {
		Name = "VXSection", Size = UDim2.new(1, 0, 0, self.order == 0 and 20 or 30), BackgroundTransparency = 1,
		LayoutOrder = self:_next(), Parent = self.Page,
	})
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -6), Size = UDim2.new(0, 6, 0, 6),
		BackgroundColor3 = Theme.Accent, Parent = holder,
	}, {corner(3)})
	onAccent(function() dot.BackgroundColor3 = Theme.Accent end)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -2), Size = UDim2.new(1, -16, 0, 14),
		BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(text), Parent = holder,
	})
end

function Tab:Button(name, callback)
	local f = self:_item()
	itemLabel(f, name)
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0, 16, 0, 16),
		BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = Theme.SubText,
		Text = "›", Parent = f,
	})
	local b = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = f})
	hover(f, b)
	b.MouseButton1Click:Connect(function()
		f.BackgroundColor3 = Theme.Accent
		tween(f, 0.3, {BackgroundColor3 = Theme.Item})
		task.spawn(callback)
	end)
	return f -- the row, so it can be removed later (waypoints)
end

function Tab:Toggle(opts)
	local value = false
	local f = self:_item()
	itemLabel(f, opts.Name)
	local switch = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0, 40, 0, 20),
		BackgroundColor3 = Theme.Off, Parent = f,
	}, {corner(10)})
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.new(0, 16, 0, 16),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = switch,
	}, {corner(8)})

	local api = {}
	function api.Set(v)
		value = v and true or false
		tween(switch, 0.15, {BackgroundColor3 = value and Theme.Accent or Theme.Off})
		tween(knob, 0.15, {Position = value and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)})
		task.spawn(opts.Callback, value)
		if opts.Flag then markDirty() end
	end
	function api.Get() return value end
	onAccent(function() if value then switch.BackgroundColor3 = Theme.Accent end end)

	local b = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = f})
	hover(f, b)
	b.MouseButton1Click:Connect(function() api.Set(not value) end)
	if opts.Flag then Flags[opts.Flag] = api end
	if opts.Default then api.Set(true) end
	return api
end

function Tab:Slider(opts)
	local min, max, inc = opts.Min, opts.Max, opts.Increment or 1
	local value = opts.Default or min
	local f = self:_item(58)
	itemLabel(f, opts.Name)
	local valueLabel = new("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0),
		Size = UDim2.new(0, 120, 0, 38), Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Right, Parent = f,
	})
	local bar = new("Frame", {
		Position = UDim2.new(0, 14, 0, 40), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = Theme.Off, Parent = f,
	}, {corner(3)})
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent, Parent = bar}, {corner(3)})
	-- round handle at the end of the fill
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0, 12, 0, 12),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = fill,
	}, {corner(6)})
	onAccent(function() fill.BackgroundColor3 = Theme.Accent valueLabel.TextColor3 = Theme.Accent end)

	local function fmt(v)
		if inc >= 1 then return tostring(math.floor(v + 0.5)) end
		local s = string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
		return s
	end

	local api = {}
	function api.Set(v)
		v = math.clamp(tonumber(v) or min, min, max)
		v = math.clamp(math.floor((v - min) / inc + 0.5) * inc + min, min, max)
		value = v
		fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
		valueLabel.Text = fmt(v) .. (opts.Suffix and (" " .. opts.Suffix) or "")
		task.spawn(opts.Callback, v)
		if opts.Flag then markDirty() end
	end
	function api.Get() return value end

	local dragging = false
	local function update(x)
		local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		api.Set(min + rel * (max - min))
	end
	local hit = new("TextButton", {Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, Text = "", Parent = f})
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			update(input.Position.X)
		end
	end)
	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
	track(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			update(input.Position.X)
		end
	end))

	if opts.Flag then Flags[opts.Flag] = api end
	api.Set(value)
	return api
end

function Tab:Input(opts)
	local f = self:_item()
	itemLabel(f, opts.Name)
	local box = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 160, 0, 24),
		BackgroundColor3 = Theme.Bg, Text = opts.Default or "", PlaceholderText = opts.Placeholder or "",
		PlaceholderColor3 = Theme.SubText, TextColor3 = Theme.Text, Font = Enum.Font.Gotham, TextSize = 13,
		ClearTextOnFocus = false, ClipsDescendants = true, Parent = f,
	}, {corner(4)})

	local api = {}
	function api.Set(t)
		box.Text = tostring(t)
		task.spawn(opts.Callback, box.Text)
		if opts.Flag then markDirty() end
	end
	function api.Get() return box.Text end
	box.FocusLost:Connect(function() api.Set(box.Text) end)
	if opts.Flag then Flags[opts.Flag] = api end
	return api
end

-- Click the box, then press any key to bind it (Escape cancels)
function Tab:Keybind(opts)
	local f = self:_item()
	itemLabel(f, opts.Name)
	local key = opts.Default
	local box = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 120, 0, 24),
		BackgroundColor3 = Theme.Bg, Text = key.Name, Font = Enum.Font.GothamMedium, TextSize = 12,
		TextColor3 = Theme.Text, AutoButtonColor = false, Parent = f,
	}, {corner(4)})

	local listening = false
	local api = {}
	function api.Set(v)
		local kc = v
		if typeof(v) ~= "EnumItem" then
			local ok, found = pcall(function() return Enum.KeyCode[v] end)
			if not ok or not found then return end
			kc = found
		end
		key = kc
		box.Text = kc.Name
		task.spawn(opts.Callback, kc)
		if opts.Flag then markDirty() end
	end
	function api.Get() return key.Name end

	box.MouseButton1Click:Connect(function()
		listening = true
		bindingKey = true
		box.Text = "Press a key..."
	end)
	track(UserInputService.InputBegan:Connect(function(input)
		if not listening or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		listening = false
		task.defer(function() bindingKey = false end) -- after the menu-key handler has seen this press
		if input.KeyCode == Enum.KeyCode.Escape then
			box.Text = key.Name
		else
			api.Set(input.KeyCode)
		end
	end))

	if opts.Flag then Flags[opts.Flag] = api end
	return api
end

-- Row of buttons where one is selected (e.g. Slot 1 / Slot 2 / Slot 3)
function Tab:Choice(opts)
	local f = self:_item()
	itemLabel(f, opts.Name)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0, #opts.Options * 72, 0, 24), BackgroundTransparency = 1, Parent = f,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local value = opts.Default or opts.Options[1]
	local buttons = {}
	local api = {}

	local function paint()
		for opt, b in pairs(buttons) do
			local on = opt == value
			b.BackgroundColor3 = on and Theme.Accent or Theme.Bg
			b.TextColor3 = on and Color3.new(1, 1, 1) or Theme.SubText
		end
	end

	function api.Set(v)
		if not buttons[v] then return end
		value = v
		paint()
		task.spawn(opts.Callback, v)
		if opts.Flag then markDirty() end
	end
	function api.Get() return value end
	function api.SetText(opt, text)
		if buttons[opt] then buttons[opt].Text = text end
	end

	for i, opt in ipairs(opts.Options) do
		local b = new("TextButton", {
			Size = UDim2.new(0, 68, 1, 0), Text = opt, Font = Enum.Font.GothamMedium, TextSize = 12,
			AutoButtonColor = false, LayoutOrder = i, Parent = holder,
		}, {corner(4)})
		buttons[opt] = b
		b.MouseButton1Click:Connect(function() api.Set(opt) end)
	end
	paint()
	onAccent(paint)

	if opts.Flag then Flags[opts.Flag] = api end
	return api
end

---------------------------------------------------------------- Helpers
local function getHumanoid()
	local char = LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

---------------------------------------------------------------- Home / Main tabs
-- Home is created first, so it's the top tab and the one selected on open.
local Home = CreateTab("🏠  Home")
local MainTab = CreateTab("🎯  Main")

MainTab:Section("Movement")

local infJump = false
local walkSpeed, jumpPower = 16, 50

local function applyMovement()
	local hum = getHumanoid()
	if not hum then return end
	hum.WalkSpeed = walkSpeed
	hum.UseJumpPower = true
	hum.JumpPower = jumpPower
end

track(LocalPlayer.CharacterAdded:Connect(function(char)
	char:WaitForChild("Humanoid")
	applyMovement()
end))

track(UserInputService.JumpRequest:Connect(function()
	if infJump then
		local hum = getHumanoid()
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end))

MainTab:Toggle({Name = "Infinite Jump", Flag = "InfJump", Callback = function(v) infJump = v end})

do -- Noclip + Fly (inside do/end so their variables don't count toward Luau's 200-local limit)
-- Noclip: walk through walls. Turns off collision on your character every physics step
-- (Roblox turns it back on by itself, so it has to keep doing it).
local noclip = false
local noclipConn
local function setNoclip(v)
	noclip = v
	if noclipConn then noclipConn:Disconnect() noclipConn = nil end
	if v then
		noclipConn = track(RunService.Stepped:Connect(function()
			local char = LocalPlayer.Character
			if not char then return end
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
			end
		end))
	else
		-- give the body its collision back so you don't fall through the floor
		local char = LocalPlayer.Character
		local root = getRoot()
		if char then
			for _, name in ipairs({"HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso", "Head"}) do
				local p = char:FindFirstChild(name)
				if p and p:IsA("BasePart") then p.CanCollide = true end
			end
		end
		if root then root.AssemblyLinearVelocity = Vector3.zero end
	end
end
MainTab:Toggle({Name = "Noclip", Flag = "Noclip", Callback = setNoclip})
onUnload(function() if noclip then setNoclip(false) end end)

-- Fly: W/A/S/D moves where your camera looks, Space = up, Left Ctrl = down
local flying = false
local flySpeed = 50
local flyConn, flyVel, flyGyro

-- Phone/tablet: Up and Down buttons on the right while flying (joystick moves you like normal)
local touchUp, touchDown = false, false
local flyPad = new("Frame", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.new(0, 60, 0, 130),
	BackgroundTransparency = 1, Visible = false, Parent = ScreenGui,
}, {new("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder})})
local function padButton(text, order, set)
	local b = new("TextButton", {
		Size = UDim2.new(0, 60, 0, 60), BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0.2, Text = text,
		Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Theme.Text, AutoButtonColor = false,
		LayoutOrder = order, Parent = flyPad,
	}, {corner(30), new("UIStroke", {Color = Theme.Accent, Transparency = 0.3, Thickness = 2})})
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then set(true) end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then set(false) end
	end)
end
padButton("UP", 1, function(v) touchUp = v end)
padButton("DOWN", 2, function(v) touchDown = v end)

local function stopFly()
	flyPad.Visible = false
	touchUp, touchDown = false, false
	if flyConn then flyConn:Disconnect() flyConn = nil end
	if flyVel then flyVel:Destroy() flyVel = nil end
	if flyGyro then flyGyro:Destroy() flyGyro = nil end
	local root = getRoot()
	if root then root.AssemblyLinearVelocity = Vector3.zero end
end

local function startFly()
	stopFly()
	flyPad.Visible = UserInputService.TouchEnabled
	flyConn = track(RunService.RenderStepped:Connect(function()
		local root = getRoot()
		if not root then return end
		-- (re)make the movers if they're missing, e.g. after you respawn
		if not (flyVel and flyVel.Parent == root) then
			if flyVel then flyVel:Destroy() end
			if flyGyro then flyGyro:Destroy() end
			flyVel = new("BodyVelocity", {MaxForce = Vector3.one * 1e9, Velocity = Vector3.zero, P = 1e4, Parent = root})
			flyGyro = new("BodyGyro", {MaxTorque = Vector3.one * 1e9, P = 1e4, CFrame = root.CFrame, Parent = root})
		end
		local cam = workspace.CurrentCamera
		local dir = Vector3.zero
		if not UserInputService:GetFocusedTextBox() then
			local function key(k) return UserInputService:IsKeyDown(k) and 1 or 0 end
			dir = cam.CFrame.LookVector * (key(Enum.KeyCode.W) - key(Enum.KeyCode.S))
				+ cam.CFrame.RightVector * (key(Enum.KeyCode.D) - key(Enum.KeyCode.A))
				+ Vector3.yAxis * (key(Enum.KeyCode.Space) - key(Enum.KeyCode.LeftControl))
		end
		-- phone/tablet: thumbstick direction + the UP/DOWN buttons
		local hum = getHumanoid()
		if dir.Magnitude == 0 and hum and hum.MoveDirection.Magnitude > 0 then dir = hum.MoveDirection end
		dir += Vector3.yAxis * ((touchUp and 1 or 0) - (touchDown and 1 or 0))
		flyVel.Velocity = dir.Magnitude > 0 and dir.Unit * flySpeed or Vector3.zero
		flyGyro.CFrame = cam.CFrame
	end))
end

local flyToggle = MainTab:Toggle({Name = "Fly", Flag = "Fly", Callback = function(v)
	flying = v
	if v then startFly() else stopFly() end
end})
onUnload(stopFly)

MainTab:Slider({
	Name = "Fly Speed", Min = 10, Max = 300, Increment = 5, Default = 50, Flag = "FlySpeed",
	Callback = function(v) flySpeed = v end,
})

local flyKey = Enum.KeyCode.F
MainTab:Keybind({
	Name = "Fly Toggle Key", Default = Enum.KeyCode.F, Flag = "FlyKey",
	Callback = function(kc) flyKey = kc end,
})
track(UserInputService.InputBegan:Connect(function(input, typing)
	if typing or bindingKey or input.KeyCode ~= flyKey then return end
	flyToggle.Set(not flying)
end))
end -- Noclip + Fly

local autoJump = false
local autoJumpRun = 0
MainTab:Toggle({Name = "Auto Jump", Flag = "AutoJump", Callback = function(v)
	autoJump = v
	autoJumpRun += 1
	if not v then return end
	local run = autoJumpRun -- so toggling on/off fast never leaves two loops running
	task.spawn(function()
		while autoJump and alive and run == autoJumpRun do
			local hum = getHumanoid()
			local root = getRoot()
			if hum and root and not root.Anchored and hum.Health > 0 then
				local state = hum:GetState()
				if state ~= Enum.HumanoidStateType.Jumping and state ~= Enum.HumanoidStateType.Freefall
					and state ~= Enum.HumanoidStateType.Seated then
					hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
					hum:ChangeState(Enum.HumanoidStateType.Jumping)
				end
			end
			task.wait(0.1)
		end
	end)
end})

MainTab:Slider({
	Name = "WalkSpeed", Min = 16, Max = 350, Increment = 1, Default = 16, Flag = "WalkSpeed",
	Callback = function(v) walkSpeed = v applyMovement() end,
})

MainTab:Slider({
	Name = "JumpPower", Min = 50, Max = 350, Increment = 1, Default = 50, Flag = "JumpPower",
	Callback = function(v) jumpPower = v applyMovement() end,
})

---------------------------------------------------------------- Teleports
local TP = CreateTab("🏝  Teleports")

-- Listed in this order. Get positions with PositionViewer.lua.
local spots = {
	{"Spawn", Vector3.new(2.1, 113.5, 2.3)},
	{"Parkour Reward", Vector3.new(143.3, 137.3, 135.2)},
	{"Spin Wheel", Vector3.new(11.2, 113.8, 1.6)},
	{"Group Chest", Vector3.new(-9.7, 113.4, -29.6)},
	{"Kill Effects Crate", Vector3.new(6.2, 113.8, 12.8)},
	{"Skins Crate", Vector3.new(4.4, 113.5, -9.1)},
	{"Map", Vector3.new(-72.2, 120.3, 2.2)},
	{"Safe Spot", Vector3.new(-55.1, 274.4, 9.9)},
}

local tweenSpeed = 15 -- studs per second, fixed
local currentTween

local function tweenTo(pos)
	local root = getRoot()
	if not root then return end
	if currentTween then currentTween:Cancel() end
	local dist = (root.Position - pos).Magnitude
	root.Anchored = true
	currentTween = TweenService:Create(root, TweenInfo.new(dist / tweenSpeed, Enum.EasingStyle.Linear), {CFrame = CFrame.new(pos)})
	currentTween.Completed:Connect(function() root.Anchored = false end)
	currentTween:Play()
	return currentTween
end

---------------------------------------------------------------- Home: Game Mode & Round Info
-- Reads the game's "Game mode: Infected!" text off the screen and shows it here.
Home:Section("Game Mode")

local currentMode = "Unknown" -- also shown in Tools > Live Info
-- round tracking, shared with Tools > Live Info
local Round = {number = 0, started = nil, byMode = {}, history = {}}

do -- Game Mode + Round Info (do/end keeps these variables out of the 200-local limit)
local modeItem = Home:_item()
local modeLabel = new("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(1, -28, 1, 0),
	Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
	RichText = true, Parent = modeItem,
})
local function paintMode()
	modeLabel.Text = string.format('Current Mode:  <font color="#%s"><b>%s</b></font>', Theme.Accent:ToHex(), currentMode)
end
paintMode()
onAccent(paintMode)

-- a panel whose height grows with its text
local function infoPanel(tab)
	local item = tab:_item(0)
	item.AutomaticSize = Enum.AutomaticSize.Y
	return new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Code, TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, RichText = true, Text = "", Parent = item,
	}, {new("UIPadding", {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14)})})
end

local function esc(s) -- make text safe inside RichText
	return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function fmtTime(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end
local function fmtValue(v)
	local t = typeof(v)
	if t == "number" then return (v % 1 == 0) and tostring(v) or string.format("%.2f", v) end
	if t == "Instance" then return v.Name end
	if t == "boolean" then return v and "yes" or "no" end
	if t == "nil" then return "-" end
	if t == "table" then return "{...}" end
	return tostring(v)
end

-- Round stats (you, this session)
Home:Section("Round Stats")
local statsLabel = infoPanel(Home)

-- Everything inside ReplicatedStorage.RoundInfo, live
Home:Section("Round Info (live)")
local liveLabel = infoPanel(Home)
liveLabel.Text = "Looking for ReplicatedStorage.RoundInfo..."

Home:Button("Reset Round Stats", function()
	Round.number, Round.started, Round.byMode, Round.history = 0, nil, {}, {}
	Notify("Round stats reset", 2)
end)

-- Collects every value in RoundInfo: Value objects (any depth) and attributes, as {name, value}
local roundInfo
local function readRoundInfo()
	local rows = {}
	if not roundInfo or not roundInfo.Parent then return rows end
	if roundInfo:IsA("ModuleScript") then
		local ok, data = pcall(require, roundInfo)
		if ok and type(data) == "table" then
			for k, v in pairs(data) do
				if type(v) ~= "function" then table.insert(rows, {tostring(k), v}) end
			end
		end
	end
	if roundInfo:IsA("ValueBase") then table.insert(rows, {roundInfo.Name, roundInfo.Value}) end
	for name, v in pairs(roundInfo:GetAttributes()) do table.insert(rows, {name, v}) end
	for _, d in ipairs(roundInfo:GetDescendants()) do
		-- name includes the folder path inside RoundInfo, e.g. "Players.Alive"
		local path = d:GetFullName():sub(#roundInfo:GetFullName() + 2)
		if d:IsA("ValueBase") then table.insert(rows, {path, d.Value}) end
		for name, v in pairs(d:GetAttributes()) do table.insert(rows, {path .. "@" .. name, v}) end
	end
	table.sort(rows, function(a, b) return a[1]:lower() < b[1]:lower() end)
	return rows
end

-- A RoundInfo value that names the mode (e.g. "Mode" / "GameMode" = "Infected") beats reading the screen
local function modeFromRoundInfo(rows)
	for _, r in ipairs(rows) do
		local name = r[1]:lower()
		if (name:find("mode") or name:find("gamemode")) and type(r[2]) == "string"
			and r[2]:find("%a%a%a") and not r[2]:find("%d") then
			return r[2]
		end
	end
end

task.spawn(function()
	roundInfo = game:GetService("ReplicatedStorage"):WaitForChild("RoundInfo", 30)
	if not roundInfo then liveLabel.Text = "ReplicatedStorage.RoundInfo wasn't found in this game." end
end)

-- refresh both panels twice a second
task.spawn(function()
	while alive do
		local hex = Theme.Accent:ToHex()
		local function key(k) return string.format('<font color="#%s">%s</font>', hex, k) end

		if roundInfo then
			local rows = readRoundInfo()
			local byName = {}
			for _, r in ipairs(rows) do byName[r[1]] = r[2] end

			-- the game's RoundInfo values, in a sensible order with friendly names
			local KNOWN = {
				{"Mode", "Mode"}, {"MapName", "Map"}, {"Phase", "Phase"}, {"Status", "Status"},
				{"TimeLeft", "Time Left", "time"}, {"Countdown", "Countdown"}, {"Remaining", "Players Left"},
				{"Event", "Event"}, {"Survived", "Survived"}, {"WinTeam", "Winning Team"},
			}
			local lines, shownNames = {}, {}
			for _, k in ipairs(KNOWN) do
				local v = byName[k[1]]
				shownNames[k[1]] = true
				if v ~= nil then
					local text
					if k[3] == "time" and type(v) == "number" then text = fmtTime(v)
					elseif v == "" then text = "-"
					else text = fmtValue(v) end
					table.insert(lines, key(string.format("%-13s", k[2])) .. esc(text))
				end
			end
			-- anything new the game adds later still shows up
			for _, r in ipairs(rows) do
				if not shownNames[r[1]] then
					table.insert(lines, key(string.format("%-13s", esc(r[1]))) .. esc(fmtValue(r[2])))
				end
			end
			liveLabel.Text = #lines > 0 and table.concat(lines, "\n") or "RoundInfo is empty right now."

			local m = byName.Mode
			if type(m) == "string" and m:find("%a%a%a") then Round.infoMode = m:gsub("[!%.%s]+$", "") end
			local map = byName.MapName
			Round.map = (type(map) == "string" and map ~= "") and map or nil
		end

		local lines = {
			key("Round") .. "        #" .. Round.number .. "  (" .. esc(currentMode) .. ")",
			key("Map") .. "          " .. esc(Round.map or "-"),
			key("Round time") .. "   " .. (Round.started and fmtTime(os.clock() - Round.started) or "-"),
			key("Players") .. "      " .. #Players:GetPlayers(),
		}
		local counts = {}
		for m, n in pairs(Round.byMode) do table.insert(counts, esc(m) .. " " .. n) end
		table.sort(counts)
		table.insert(lines, key("Played") .. "       " .. (#counts > 0 and table.concat(counts, "  •  ") or "-"))
		if #Round.history > 0 then
			table.insert(lines, key("Last rounds"))
			for i = #Round.history, math.max(1, #Round.history - 4), -1 do
				local h = Round.history[i]
				table.insert(lines, string.format("  #%d  %s%s  %s", h.number, esc(h.mode),
					h.map and (" on " .. esc(h.map)) or "", fmtTime(h.length)))
			end
		end
		statsLabel.Text = table.concat(lines, "\n")
		task.wait(0.5)
	end
end)

-- visible = it and every parent is Visible, inside an enabled ScreenGui (not the Vital X menu)
local function labelShown(obj)
	local cur = obj
	while cur and cur ~= PlayerGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("LayerCollector") and not (cur:IsA("ScreenGui") and cur.Enabled) then return false end
		cur = cur.Parent
	end
	return cur == PlayerGui and obj.TextTransparency < 1
end

-- returns the mode text, and whether that banner is on screen right now
local function readMode()
	local fallback
	for _, obj in ipairs(PlayerGui:GetDescendants()) do
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and not obj:IsDescendantOf(ScreenGui) then
			local text = (obj.ContentText ~= "" and obj.ContentText or obj.Text)
			local mode = text:match("[Gg]ame%s*[Mm]ode%s*:%s*(.+)")
			if mode then
				mode = mode:gsub("[!%.%s]+$", "")
				-- skip countdown text like "Game mode: 2" or "Game mode: 0:05" - a real mode is a word
				local isCountdown = mode:find("%d") or not mode:find("%a%a%a")
				if mode ~= "" and not isCountdown then
					if labelShown(obj) then return mode, true end -- prefer the one on screen right now
					fallback = fallback or mode
				end
			end
		end
	end
	return fallback, false
end

-- A new round = the "Game mode: X" banner pops up (or RoundInfo's mode changes)
local function newRound(mode)
	if Round.started then
		table.insert(Round.history, {number = Round.number, mode = currentMode, map = Round.lastMap, length = os.clock() - Round.started})
		if #Round.history > 20 then table.remove(Round.history, 1) end
	end
	Round.number += 1
	Round.started = os.clock()
	Round.byMode[mode] = (Round.byMode[mode] or 0) + 1
	Round.lastMap = Round.map -- remembered for the history line when this round ends
end

task.spawn(function()
	local bannerWasShown, lastRoundAt, lastInfoMode = false, 0, nil
	while alive do
		local screenMode, shown = readMode()
		local mode = Round.infoMode or screenMode -- RoundInfo wins if it has a mode value
		local startedRound = false
		if mode and shown and not bannerWasShown and os.clock() - lastRoundAt > 10 then
			startedRound = true -- banner just appeared
		elseif Round.infoMode and lastInfoMode ~= nil
			and (Round.infoMode .. "|" .. (Round.map or "")) ~= lastInfoMode then
			startedRound = true -- RoundInfo switched mode or map
		end
		bannerWasShown = shown
		if Round.infoMode then lastInfoMode = Round.infoMode .. "|" .. (Round.map or "") end
		if mode and startedRound and os.clock() - lastRoundAt > 10 then
			lastRoundAt = os.clock()
			newRound(mode)
		end
		if mode and mode ~= currentMode then
			currentMode = mode
			paintMode()
			Notify("Game mode: " .. mode, 4)
		end
		task.wait(1)
	end
end)
end -- Game Mode + Round Info

---------------------------------------------------------------- Main: Parkour Reward
MainTab:Section("Parkour Reward")

-- Turning this on (or loading a config slot that has it on) tweens you to Parkour Reward
MainTab:Toggle({Name = "Auto Tween To Parkour Reward", Flag = "AutoParkour", Callback = function(v)
	if not v then return end
	task.spawn(function()
		local t0 = os.clock()
		while alive and not getRoot() and os.clock() - t0 < 15 do task.wait(0.2) end
		for _, s in ipairs(spots) do
			if s[1] == "Parkour Reward" and getRoot() then
				Notify("Tweening to Parkour Reward...", 3)
				tweenTo(s[2])
			end
		end
	end)
end})

---------------------------------------------------------------- Main: Platform
MainTab:Section("Platform")

-- Platform: a 4x4 pad that only exists on your screen (client-sided)
local WIN_SPOT = Vector3.new(-72.8, 139.7, 1.5) -- your position when standing there
local winPad

local function removeWinPad()
	if winPad then winPad:Destroy() winPad = nil end
end

local winToggle
winToggle = MainTab:Toggle({Name = "Platform", Flag = "WinPad", Callback = function(v)
	removeWinPad()
	if not v then return end
	winPad = Instance.new("Part")
	winPad.Name = "VitalXWinPad"
	winPad.Size = Vector3.new(4, 1, 4)
	-- the spot is your character's center, about 3 studs above your feet, so the pad's top sits there
	winPad.Position = WIN_SPOT - Vector3.new(0, 3.5, 0)
	winPad.Anchored = true
	winPad.CanCollide = true
	winPad.Material = Enum.Material.Neon
	winPad.Color = Theme.Accent
	winPad.Transparency = 0.2
	winPad.Parent = workspace
end})

-- Tweens you on top of the platform (turns it on first if it's off)
local function teleportToWin()
	if not winPad then
		winToggle.Set(true)
		local t0 = os.clock()
		while not winPad and os.clock() - t0 < 1 do task.wait() end
	end
	if not winPad then return end
	-- tween onto the top of the platform (same speed as the other teleports)
	tweenTo(winPad.Position + Vector3.new(0, winPad.Size.Y / 2 + 3, 0))
end

local winKey = Enum.KeyCode.G
MainTab:Keybind({
	Name = "Platform Teleport Key", Default = Enum.KeyCode.G, Flag = "WinKey",
	Callback = function(kc) winKey = kc end,
})

track(UserInputService.InputBegan:Connect(function(input, typing)
	if typing or bindingKey or input.KeyCode ~= winKey then return end
	task.spawn(teleportToWin)
end))

TP:Section("Locations")
for _, spot in ipairs(spots) do
	TP:Button(spot[1], function() tweenTo(spot[2]) end)
end

---------------------------------------------------------------- Teleports: Click Teleport
do -- Hold the key and left-click anywhere in the world to tween there
TP:Section("Click Teleport")
local clickTp = false
local clickKey = Enum.KeyCode.Z
TP:Toggle({Name = "Click Teleport", Flag = "ClickTP", Callback = function(v)
	clickTp = v
	if v then Notify("Hold " .. clickKey.Name .. " and click where you want to go", 4) end
end})
TP:Keybind({
	Name = "Hold Key", Default = Enum.KeyCode.Z, Flag = "ClickTPKey",
	Callback = function(kc) clickKey = kc end,
})
local mouse = LocalPlayer:GetMouse()
track(UserInputService.InputBegan:Connect(function(input, overUI)
	if not clickTp or overUI then return end -- overUI = you clicked a menu/button, not the world
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	if not UserInputService:IsKeyDown(clickKey) then return end
	local hit = mouse.Hit
	if not hit then return end
	tweenTo(hit.Position + Vector3.new(0, 3, 0)) -- land standing on top of what you clicked
end))
end -- Click Teleport

---------------------------------------------------------------- Teleports: Maps
do -- (do/end keeps these variables out of the 200-local limit)
-- Good spots on each map, split by game mode. Add yours like this (get positions with Tools > Copy Position):
--   {"Map Name", "Spot Name", Vector3.new(x, y, z)},
local mapSpots = {
	["Infection"] = {
		-- {"Map Name", "Hiding Spot", Vector3.new(0, 0, 0)},
		{"School", "Spot 1", Vector3.new(-72.2, 120.3, 2.2)},
		{"Last Stop Gas", "Map Center", "center"},
	},
	["No Jump"] = {
		-- {"Map Name", "Safe Spot", Vector3.new(0, 0, 0)},
	},
	["Time Bomb"] = {
		-- {"Map Name", "Far Corner", Vector3.new(0, 0, 0)},
		-- "center" = found live: the middle of that map, but only while it's the map being played
		{"Brain Pit", "Map Center", "center"},
		{"Crimson Keep", "Map Center", "center"},
		{"Crimson Paths", "Map Center", "center"},
		{"Ice Rink", "Map Center", "center"},
		{"Keyboard Kingdom", "Map Center", "center"},
		{"Lava Fortress", "Map Center", "center"},
		{"Lava Pit", "Map Center", "center"},
		{"Parkour Park", "Map Center", "center"},
		{"Quarantine Zone", "Map Center", "center"},
		{"Sunny Spiral", "Map Center", "center"},
		{"Toxic Factory", "Map Center", "center"},
		{"Undead High", "Map Center", "center"},
	},
}

-- Finds the loaded map model in workspace by name and returns a spot standing on its floor near the middle
local function mapCenter(mapName)
	local model
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name:lower() == mapName:lower() then model = d break end
	end
	if not model then return nil end
	local cf, size = model:GetBoundingBox()
	-- drop a ray from the top of the map down through the middle, land on the first floor it hits
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {model}
	local hit = workspace:Raycast(cf.Position + Vector3.new(0, size.Y / 2 + 5, 0), Vector3.new(0, -(size.Y + 20), 0), params)
	return hit and (hit.Position + Vector3.new(0, 3, 0)) or (model:GetPivot().Position + Vector3.new(0, 3, 0))
end
local MAP_CATEGORIES = {"Infection", "No Jump", "Time Bomb"}

TP:Section("Maps")

TP:Button("Teleport To Map", function()
	for _, s in ipairs(spots) do
		if s[1] == "Map" then tweenTo(s[2]) return end
	end
end)

-- the list below the category picker gets rebuilt whenever the category changes
local mapList
-- Spots you save from the menu live in VitalX/mapspots.json: { ["Infection"] = { {map, spot, x, y, z}, ... } }
local CUSTOM_SPOTS_FILE = FOLDER .. "/mapspots.json"
local customSpots = readJSON(CUSTOM_SPOTS_FILE) or {}

local function rebuildMaps(category)
	if not mapList then return end
	for _, c in ipairs(mapList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	-- built-in spots + the ones you saved from the menu (marked ★), grouped by map name
	local list = {}
	for _, s in ipairs(mapSpots[category] or {}) do table.insert(list, s) end
	for _, s in ipairs(customSpots[category] or {}) do
		table.insert(list, {s[1], "★ " .. s[2], Vector3.new(s[3], s[4], s[5])})
	end
	local order = {}
	for i, s in ipairs(list) do order[s] = i end
	table.sort(list, function(a, b)
		if a[1] ~= b[1] then return a[1]:lower() < b[1]:lower() end
		return order[a] < order[b]
	end)
	if #list == 0 then
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 13,
			TextColor3 = Theme.SubText, Text = "No " .. category .. " spots yet - send me some positions!",
			Parent = mapList,
		})
		return
	end
	local lastMap
	for i, s in ipairs(list) do
		local mapName, spotName, pos = s[1], s[2], s[3]
		if mapName ~= lastMap then -- small map name header
			lastMap = mapName
			local isCurrent = Round.map and Round.map:lower() == mapName:lower()
			new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12,
				TextColor3 = isCurrent and Theme.Accent or Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left,
				Text = "  " .. mapName .. (isCurrent and "  •  current map" or ""),
				LayoutOrder = i * 2 - 1, Parent = mapList,
			})
		end
		local row = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.Bg, AutoButtonColor = false, Text = "",
			LayoutOrder = i * 2, Parent = mapList,
		}, {corner(6)})
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -40, 1, 0),
			Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
			Text = spotName, Parent = row,
		})
		new("TextLabel", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0, 16, 0, 16),
			BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = Theme.SubText,
			Text = "›", Parent = row,
		})
		row.MouseEnter:Connect(function() tween(row, 0.1, {BackgroundColor3 = Theme.ItemHover}) end)
		row.MouseLeave:Connect(function() tween(row, 0.1, {BackgroundColor3 = Theme.Bg}) end)
		row.MouseButton1Click:Connect(function()
			row.BackgroundColor3 = Theme.Accent
			tween(row, 0.3, {BackgroundColor3 = Theme.Bg})
			if pos == "center" then
				local target = mapCenter(mapName)
				if not target then Notify(mapName .. " isn't loaded - it only works while that map is being played", 4) return end
				tweenTo(target)
			else
				tweenTo(pos)
			end
		end)
	end
end

local mapCategory = TP:Choice({
	Name = "Mode", Options = MAP_CATEGORIES, Default = "Infection",
	Callback = function(v) rebuildMaps(v) end,
})

local mapItem = TP:_item(0)
mapItem.AutomaticSize = Enum.AutomaticSize.Y
mapList = new("Frame", {
	BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = mapItem,
}, {
	new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}),
	new("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}),
})
rebuildMaps("Infection")

-- Save your own spots: type a map + spot name, stand there, press Save. Goes in the mode picked above.
local newMapName, newSpotName = "", ""
TP:Input({Name = "Map Name", Placeholder = "blank = current map", Callback = function(t) newMapName = t end})
TP:Input({Name = "Spot Name", Placeholder = "e.g. Rooftop", Callback = function(t) newSpotName = t end})
TP:Button("Save Spot Here (to picked mode)", function()
	local root = getRoot()
	if not root then Notify("Your character isn't loaded", 3) return end
	local mapName = newMapName:gsub("^%s+", ""):gsub("%s+$", "")
	local spotName = newSpotName:gsub("^%s+", ""):gsub("%s+$", "")
	if mapName == "" then mapName = Round.map or "" end -- blank = the map you're on (from RoundInfo)
	if mapName == "" then Notify("Type a Map Name first", 3) return end
	local cat = mapCategory.Get()
	customSpots[cat] = customSpots[cat] or {}
	if spotName == "" then spotName = "Spot " .. (#customSpots[cat] + 1) end
	local p = root.Position
	table.insert(customSpots[cat], {mapName, spotName,
		math.floor(p.X * 10 + 0.5) / 10, math.floor(p.Y * 10 + 0.5) / 10, math.floor(p.Z * 10 + 0.5) / 10})
	writeJSON(CUSTOM_SPOTS_FILE, customSpots)
	rebuildMaps(cat)
	Notify("Saved " .. mapName .. " > " .. spotName .. " to " .. cat .. (canFiles and "" or " (this session only)"), 4)
end)
TP:Button("Delete Last Saved Spot (picked mode)", function()
	local cat = mapCategory.Get()
	local list = customSpots[cat]
	if not list or #list == 0 then Notify("No saved " .. cat .. " spots", 3) return end
	local removed = table.remove(list)
	writeJSON(CUSTOM_SPOTS_FILE, customSpots)
	rebuildMaps(cat)
	Notify("Deleted " .. removed[1] .. " > " .. removed[2], 3)
end)

-- Follow the game: when the mode changes, jump to that category (Hot Potato = Time Bomb)
local function categoryFor(mode)
	mode = mode:lower()
	if mode:find("infect") then return "Infection" end
	if mode:find("jump") then return "No Jump" end
	if mode:find("potato") or mode:find("bomb") then return "Time Bomb" end
end
task.spawn(function()
	local lastMode, lastMap
	while alive do
		if currentMode ~= lastMode then
			lastMode = currentMode
			local cat = categoryFor(currentMode)
			if cat and mapCategory.Get() ~= cat then mapCategory.Set(cat) end
		end
		if Round.map ~= lastMap then -- re-mark the current map in the list
			lastMap = Round.map
			rebuildMaps(mapCategory.Get())
		end
		task.wait(1)
	end
end)

end -- Maps

---------------------------------------------------------------- Teleports: Players
do -- Players list, Tag All and Spectate (do/end keeps these variables out of the 200-local limit)
TP:Section("Players")

local selectedPlayer -- Player instance picked in the list
local playerButtons = {}

-- Scrollable list of everyone in the server (updates when people join/leave)
local listItem = TP:_item(150)
local playerList = new("ScrollingFrame", {
	Position = UDim2.new(0, 6, 0, 6), Size = UDim2.new(1, -12, 1, -12), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = listItem,
}, {
	new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.Name}),
})

local function paintPlayers()
	for plr, b in pairs(playerButtons) do
		local on = plr == selectedPlayer
		b.BackgroundColor3 = on and Theme.Accent or Theme.Bg
		b.TextColor3 = on and Color3.new(1, 1, 1) or Theme.SubText
	end
end
onAccent(paintPlayers)

local function addPlayer(plr)
	if plr == LocalPlayer or playerButtons[plr] then return end
	local b = new("TextButton", {
		Name = plr.Name:lower(), Size = UDim2.new(1, -6, 0, 26), AutoButtonColor = false,
		Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "   " .. plr.DisplayName .. "  (@" .. plr.Name .. ")", Parent = playerList,
	}, {corner(4)})
	b.MouseButton1Click:Connect(function()
		selectedPlayer = plr
		paintPlayers()
	end)
	playerButtons[plr] = b
	paintPlayers()
end

local function removePlayer(plr)
	if playerButtons[plr] then playerButtons[plr]:Destroy() playerButtons[plr] = nil end
	if selectedPlayer == plr then selectedPlayer = nil end
end

for _, plr in ipairs(Players:GetPlayers()) do addPlayer(plr) end
track(Players.PlayerAdded:Connect(addPlayer))
track(Players.PlayerRemoving:Connect(removePlayer))

-- Instant teleport (no tween), lands just behind them
TP:Button("Teleport To Selected Player", function()
	if not selectedPlayer or not selectedPlayer.Parent then
		Notify("Pick a player from the list first", 3) return
	end
	local root = getRoot()
	local theirRoot = selectedPlayer.Character and selectedPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not root then Notify("Your character isn't loaded", 3) return end
	if not theirRoot then Notify(selectedPlayer.DisplayName .. " has no character right now", 3) return end
	if currentTween then currentTween:Cancel() end
	root.Anchored = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = theirRoot.CFrame * CFrame.new(0, 0, 3)
	Notify("Teleported to " .. selectedPlayer.DisplayName, 3)
end)

---------------------------------------------------------------- Main: Player Tour
-- Instantly teleports you directly onto every other player in the server, one after another
MainTab:Section("Player Tour")

local tourDelay = 2
local touring = false
local tourRun = 0
local tourToggle
tourToggle = MainTab:Toggle({Name = "Tag All", Callback = function(v)
	touring = v
	tourRun += 1
	if not v then return end
	local run = tourRun -- so flicking it on/off never leaves two tours running
	task.spawn(function()
		local list = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer then table.insert(list, plr) end
		end
		if #list == 0 then
			Notify("Nobody else is in the server", 3)
			tourToggle.Set(false)
			return
		end
		Notify("Visiting " .. #list .. " player(s), " .. tourDelay .. "s each", 3)
		local visited = 0
		for i, plr in ipairs(list) do
			if not (touring and alive and run == tourRun) then return end
			local root = getRoot()
			local theirRoot = plr.Parent and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if root and theirRoot then
				if currentTween then currentTween:Cancel() end
				root.Anchored = false
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = theirRoot.CFrame -- directly on them
				visited += 1
				Notify(string.format("%d/%d  %s", i, #list, plr.DisplayName), math.min(tourDelay, 3))
				task.wait(tourDelay)
			end -- skips anyone who left or is respawning
		end
		if run == tourRun and touring then
			Notify("Done - visited " .. visited .. " player(s)", 3)
			tourToggle.Set(false)
		end
	end)
end})

MainTab:Slider({
	Name = "Time At Each Player", Min = 0.5, Max = 10, Increment = 0.5, Default = 2, Suffix = "s", Flag = "TourDelay",
	Callback = function(v) tourDelay = v end,
})

-- Spectate: your camera follows the selected player (you don't move)
local spectating = false
local function stopSpectate()
	local hum = getHumanoid()
	if hum then workspace.CurrentCamera.CameraSubject = hum end
end
local spectateToggle
spectateToggle = TP:Toggle({Name = "Spectate Selected Player", Callback = function(v)
	spectating = v
	if not v then stopSpectate() return end
	if not selectedPlayer then
		Notify("Pick a player from the list first", 3)
		task.defer(spectateToggle.Set, false)
		return
	end
	local watching = selectedPlayer
	Notify("Spectating " .. watching.DisplayName .. " (turn off to stop)", 3)
	task.spawn(function()
		while spectating and alive do
			-- follow whoever is selected now, and their new character after respawns
			if selectedPlayer ~= watching and selectedPlayer then watching = selectedPlayer end
			if not watching.Parent then
				Notify(watching.DisplayName .. " left the game", 3)
				spectateToggle.Set(false)
				break
			end
			local theirHum = watching.Character and watching.Character:FindFirstChildOfClass("Humanoid")
			if theirHum and workspace.CurrentCamera.CameraSubject ~= theirHum then
				workspace.CurrentCamera.CameraSubject = theirHum
			end
			task.wait(0.25)
		end
	end)
end})
onUnload(stopSpectate)
end -- Players, Tag All, Spectate

---------------------------------------------------------------- Button helper (used by Auto Claim Quests)
local function pressButton(button)
	if getconnections then
		for _, sig in ipairs({button.MouseButton1Click, button.MouseButton1Down, button.Activated}) do
			for _, conn in ipairs(getconnections(sig)) do conn:Fire() end
		end
		return true
	elseif firesignal then
		firesignal(button.MouseButton1Click)
		firesignal(button.Activated)
		return true
	end
	return false
end

---------------------------------------------------------------- Rewards
local Rewards = CreateTab("⭐  Rewards")

local autoQuests, autoTimeRewards = false, false
local claimInterval = 5

-- RewardsQuestsUI.QuestsPanel.List.QuestN.Claim
-- RewardsQuestsUI.RewardsPanel.Grid.RewardN.Card
local function claimAll(kind)
	local ui = PlayerGui:FindFirstChild("RewardsQuestsUI")
	if not ui then return 0 end
	local container, btnName
	if kind == "quests" then
		local panel = ui:FindFirstChild("QuestsPanel")
		container, btnName = panel and panel:FindFirstChild("List"), "Claim"
	else
		local panel = ui:FindFirstChild("RewardsPanel")
		container, btnName = panel and panel:FindFirstChild("Grid"), "Card"
	end
	if not container then return 0 end
	local count = 0
	for _, item in ipairs(container:GetChildren()) do
		local b = item:FindFirstChild(btnName)
		if b and b:IsA("GuiButton") and pressButton(b) then count += 1 end
	end
	return count
end

Rewards:Button("Claim All Quests Now", function()
	Notify("Pressed " .. claimAll("quests") .. " quest claim buttons", 3)
end)
Rewards:Toggle({Name = "Auto Claim Quests", Flag = "AutoQuests", Callback = function(v) autoQuests = v end})
Rewards:Slider({
	Name = "Auto Claim Interval", Min = 0.5, Max = 60, Increment = 0.5, Default = 5, Suffix = "sec", Flag = "ClaimInterval",
	Callback = function(v) claimInterval = v end,
})

-- Spin wheel: teleports to the wheel, then clicks the spin spot until you're out of spins
Rewards:Section("Spin Wheel")

local SPIN_CLICK = Vector2.new(964, 922) -- SkinCrateUI.Flash (screen position, from MousePosition.lua)
local VIM do
	local ok, svc = pcall(function() return game:GetService("VirtualInputManager") end)
	VIM = ok and svc or nil
end

local autoSpin, spinning = false, false
local claimingRewards = false
local spinDelay = 6.5 -- seconds between spins, fixed
local maxSpins = 100
local spinToggle

-- True if obj is actually showing (it and every parent visible, inside an enabled ScreenGui)
local function isOnScreen(obj)
	local cur = obj
	while cur and cur ~= PlayerGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("LayerCollector") and not (cur:IsA("ScreenGui") and cur.Enabled) then return false end
		cur = cur.Parent
	end
	return cur == PlayerGui
end

-- True if obj is showing AND actually draws something (not an invisible overlay/effect frame)
local function isSeeable(obj)
	if not (obj:IsA("GuiObject") and isOnScreen(obj)) then return false end
	if obj.BackgroundTransparency < 1 then return true end
	if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.TextTransparency < 1 then return true end
	if (obj:IsA("ImageLabel") or obj:IsA("ImageButton")) and obj.Image ~= "" and obj.ImageTransparency < 1 then return true end
	return false
end

-- The spin menu counts as open only when SkinCrateUI has a real, visible panel on screen
local function spinUIOpen()
	local ui = PlayerGui:FindFirstChild("SkinCrateUI")
	if not (ui and ui:IsA("ScreenGui") and ui.Enabled) then return false end
	for _, d in ipairs(ui:GetDescendants()) do
		if d:IsA("GuiObject") and d.AbsoluteSize.X > 150 and d.AbsoluteSize.Y > 100 and isSeeable(d) then
			return true
		end
	end
	return false
end

-- All visible text labels/buttons on screen (ScreenGuis only) whose text contains `needle`
local function findVisibleText(needle)
	needle = needle:lower()
	local found = {}
	for _, gui in ipairs(PlayerGui:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled and gui ~= ScreenGui then
			for _, d in ipairs(gui:GetDescendants()) do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.TextTransparency < 1
					and d.Text:lower():find(needle, 1, true) and isOnScreen(d) then
					table.insert(found, d)
				end
			end
		end
	end
	return found
end

-- Center of a UI element in the same screen coordinates MousePosition.lua shows
local function screenCenter(obj)
	local gui = obj:FindFirstAncestorWhichIsA("ScreenGui")
	local inset = (gui and gui.IgnoreGuiInset) and Vector2.zero or GuiService:GetGuiInset()
	return obj.AbsolutePosition + obj.AbsoluteSize / 2 + inset
end

local function outOfSpins()
	return #findVisibleText("no spins") > 0
end

local function clickAt(p)
	VIM:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 0)
	task.wait(0.05)
	VIM:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 0)
end

local function runAutoSpin()
	if spinning then return end
	spinning = true

	local function finish(msg)
		if msg then Notify(msg, 5) end
		spinning = false
		if autoSpin then spinToggle.Set(false) end
	end

	if not VIM then return finish("Your executor doesn't allow VirtualInputManager") end

	local wheel
	for _, s in ipairs(spots) do
		if s[1] == "Spin Wheel" then wheel = s[2] end
	end
	if not wheel then return finish("No 'Spin Wheel' teleport in the list") end

	-- 0. Right after executing your character may not be loaded yet, so wait for it
	local t0 = os.clock()
	while autoSpin and not (getRoot() and getHumanoid()) and os.clock() - t0 < 15 do task.wait(0.2) end
	if not autoSpin then return finish() end
	if not getRoot() then return finish("Your character didn't load") end

	-- 1. Get to the wheel and make sure we actually arrived
	local tw = tweenTo(wheel)
	if tw then tw.Completed:Wait() end

	local function arrived()
		local root = getRoot()
		return root and not root.Anchored and (root.Position - wheel).Magnitude < 6
	end
	t0 = os.clock()
	while autoSpin and not arrived() and os.clock() - t0 < 3 do task.wait(0.1) end
	if not autoSpin then return finish() end
	if not arrived() then return finish("Didn't reach the spin wheel") end

	-- 2. Wait 1 second at the wheel, then start spinning
	task.wait(1)
	if not autoSpin then return finish() end

	local menuWasOpen = Main.Visible
	Main.Visible = false -- so the menu can't block the click

	local count = 0
	local reason
	while autoSpin and alive do
		if outOfSpins() then reason = "Out of spins" break end
		if count >= maxSpins then reason = "Reached max spins" break end
		while claimingRewards do task.wait(0.2) end -- don't click over the rewards claimer
		if not autoSpin then break end
		clickAt(SPIN_CLICK)
		count += 1
		-- wait out the spin, but watch for the "No spins!" message the whole time
		local waitStart = os.clock()
		while os.clock() - waitStart < spinDelay do
			if outOfSpins() then break end
			task.wait(0.2)
		end
	end

	Main.Visible = menuWasOpen
	finish((reason or "Stopped") .. " - spun " .. count .. " times")
end

spinToggle = Rewards:Toggle({
	Name = "Auto Spin Wheel",
	Callback = function(v)
		autoSpin = v
		if v then task.spawn(runAutoSpin) end
	end,
})

-- When a config slot with this turned on is loaded, Auto Spin starts by itself
local spinOnExecute = false
Rewards:Toggle({
	Name = "Use All Spins On Config Load", Flag = "SpinOnExecute",
	Callback = function(v) spinOnExecute = v end,
})

local maxSpinsInput
maxSpinsInput = Rewards:Input({
	Name = "Max Spins", Placeholder = "e.g. 100", Default = "100", Flag = "MaxSpins_v2",
	Callback = function(t)
		local n = tonumber(t)
		if n and n >= 1 then
			maxSpins = math.floor(n)
		elseif maxSpinsInput then
			maxSpinsInput.Set(tostring(maxSpins)) -- not a number: put the last good value back
		end
	end,
})

-- Crate: while you stand at the crate, press E, then click Skip, then Collect (same spot), repeat
Rewards:Section("Crate")

local CRATE_CLICK = Vector2.new(958, 855) -- Skip and Collect are both here
local CRATE_RANGE = 12 -- how close (studs) to the Crate spot you need to be
local autoCrate = false
local crateToggle

local function findSpot(name)
	for _, s in ipairs(spots) do
		if s[1] == name then return s[2] end
	end
end

local function nearestPrompt(pos, range)
	local best, bestDist
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Enabled then
			local holder = d.Parent
			local p
			if holder:IsA("BasePart") then p = holder.Position
			elseif holder:IsA("Attachment") then p = holder.WorldPosition
			elseif holder:IsA("Model") then p = holder:GetPivot().Position end
			if p then
				local dist = (p - pos).Magnitude
				if dist < range and (not bestDist or dist < bestDist) then best, bestDist = d, dist end
			end
		end
	end
	return best
end

local function pressPrompt(prompt)
	if fireproximityprompt then
		fireproximityprompt(prompt)
	else
		VIM:SendKeyEvent(true, prompt.KeyboardKeyCode, false, game)
		task.wait(prompt.HoldDuration + 0.1)
		VIM:SendKeyEvent(false, prompt.KeyboardKeyCode, false, game)
	end
end

local function waitForText(needle, timeout)
	local t0 = os.clock()
	while autoCrate and os.clock() - t0 < timeout do
		if #findVisibleText(needle) > 0 then return true end
		task.wait(0.15)
	end
	return false
end

local function waitTextGone(needle, timeout)
	local t0 = os.clock()
	while os.clock() - t0 < timeout and #findVisibleText(needle) > 0 do task.wait(0.15) end
end

local function clickHidden(p)
	local menuWasOpen = Main.Visible
	Main.Visible = false -- so the menu can't block the click
	clickAt(p)
	task.wait(0.1)
	Main.Visible = menuWasOpen
end

local function runAutoCrate()
	local function finish(msg)
		if msg then Notify(msg, 5) end
		if autoCrate then crateToggle.Set(false) end
	end

	if not VIM then return finish("Your executor doesn't allow VirtualInputManager") end
	-- works at either crate
	local crateSpots = {}
	for _, name in ipairs({"Kill Effects Crate", "Skins Crate"}) do
		local p = findSpot(name)
		if p then table.insert(crateSpots, p) end
	end
	if #crateSpots == 0 then return finish("No crate teleports in the list") end
	local function atCrate(root)
		for _, p in ipairs(crateSpots) do
			if (root.Position - p).Magnitude < CRATE_RANGE then return true end
		end
		return false
	end

	local opened, warned = 0, false
	while autoCrate and alive do
		local root = getRoot()
		if not (root and atCrate(root)) then
			if not warned then
				Notify("Stand at a crate (use a crate teleport) and it will start", 4)
				warned = true
			end
			task.wait(1)
		else
			warned = false
			while claimingRewards do task.wait(0.2) end

			local prompt = nearestPrompt(root.Position, 15)
			if not prompt then return finish("No E prompt found near you") end
			pressPrompt(prompt)

			-- wait for Skip (or straight to Collect)
			local t0, sawSomething = os.clock(), false
			while autoCrate and os.clock() - t0 < 6 do
				if #findVisibleText("skip") > 0 then
					clickHidden(CRATE_CLICK)
					sawSomething = true
					waitForText("collect", 8)
				end
				if #findVisibleText("collect") > 0 then
					task.wait(0.3)
					clickHidden(CRATE_CLICK)
					sawSomething = true
					waitTextGone("collect", 3)
					break
				end
				task.wait(0.15)
			end

			if not autoCrate then break end
			if not sawSomething then
				return finish("Crate didn't open (out of keys or money?) - opened " .. opened)
			end
			opened += 1
			task.wait(0.5)
		end
	end
	finish()
end

crateToggle = Rewards:Toggle({
	Name = "Auto Open Crate",
	Callback = function(v)
		autoCrate = v
		if v then task.spawn(runAutoCrate) end
	end,
})

-- Time rewards: when the gift button says CLAIM!, open it and click each ready reward
Rewards:Section("Time Rewards")

local GIFT_CLICK = Vector2.new(89, 582)
local REWARD_CLICKS = {
	Vector2.new(663, 421), Vector2.new(864, 420), Vector2.new(1062, 421), Vector2.new(1267, 421),
	Vector2.new(661, 661), Vector2.new(868, 656), Vector2.new(1064, 656), Vector2.new(1264, 662),
}
local CLOSE_CLICK = Vector2.new(1340, 215) -- the panel's X button, clicked after claiming

local function rewardsPanel()
	local ui = PlayerGui:FindFirstChild("RewardsQuestsUI")
	return ui and ui:FindFirstChild("RewardsPanel")
end

local function rewardsPanelOpen()
	local panel = rewardsPanel()
	return panel ~= nil and isOnScreen(panel)
end

-- The gift button is ready when a visible "CLAIM" text is sitting on it
local function giftReady()
	for _, label in ipairs(findVisibleText("claim")) do
		if (screenCenter(label) - GIFT_CLICK).Magnitude < 120 then return true end
	end
	return false
end

-- Which of the 8 cards say "CLAIM!". If the cards have no text at all, treat all as ready.
local function readyCards()
	local panel = rewardsPanel()
	local grid = panel and panel:FindFirstChild("Grid")
	local ready, anyText = {}, false
	for i = 1, #REWARD_CLICKS do
		local card = grid and grid:FindFirstChild("Reward" .. i)
		ready[i] = false
		for _, d in ipairs(card and card:GetDescendants() or {}) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				anyText = true
				if d.Text:lower():find("claim!", 1, true) then ready[i] = true end
			end
		end
	end
	if not anyText then
		for i = 1, #REWARD_CLICKS do ready[i] = true end
	end
	return ready
end

local function claimTimeRewards()
	if claimingRewards or not VIM then return 0 end
	claimingRewards = true
	local menuWasOpen = Main.Visible
	Main.Visible = false

	if not rewardsPanelOpen() then
		clickAt(GIFT_CLICK)
		local t0 = os.clock()
		while not rewardsPanelOpen() and os.clock() - t0 < 3 do task.wait(0.1) end
	end

	local claimed = 0
	if rewardsPanelOpen() then
		task.wait(0.4)
		for i, ready in ipairs(readyCards()) do
			if ready then
				clickAt(REWARD_CLICKS[i])
				claimed += 1
				task.wait(0.4)
			end
		end
		if CLOSE_CLICK then clickAt(CLOSE_CLICK) end
	end

	Main.Visible = menuWasOpen
	claimingRewards = false
	return claimed
end

Rewards:Button("Claim Time Rewards Now", function()
	if not VIM then Notify("Your executor doesn't allow VirtualInputManager", 4) return end
	Notify("Clicked " .. claimTimeRewards() .. " ready rewards", 3)
end)

Rewards:Toggle({
	Name = "Auto Claim Time Rewards", Flag = "AutoTimeRewards_v2",
	Callback = function(v) autoTimeRewards = v end,
})

task.spawn(function()
	while alive do
		task.wait(claimInterval)
		if autoQuests then claimAll("quests") end
		if autoTimeRewards and VIM and not claimingRewards and giftReady() then
			claimTimeRewards() -- the spin loop pauses its next click while this runs
		end
	end
end)

---------------------------------------------------------------- Settings
---------------------------------------------------------------- Tools
do -- (do/end keeps these variables out of the 200-local limit)
local Tools = CreateTab("🧪  Tools")

Tools:Section("Live Info")

local infoItem = Tools:_item(96)
local infoLabel = new("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 8), Size = UDim2.new(1, -28, 1, -16),
	Font = Enum.Font.Code, TextSize = 13, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, RichText = true, Text = "", Parent = infoItem,
})

local function getPing()
	local ok, p = pcall(function() return LocalPlayer:GetNetworkPing() * 1000 end)
	if ok and p and p > 0 then return math.floor(p + 0.5) end
	ok, p = pcall(function() return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue() end)
	return ok and math.floor(p + 0.5) or 0
end

local frames, fps = 0, 0
track(RunService.RenderStepped:Connect(function() frames += 1 end))
task.spawn(function()
	while alive do
		task.wait(0.5)
		fps = frames * 2
		frames = 0
		local ping = getPing()
		StatsPill.Text = fps .. " FPS   •   " .. ping .. " ms"

		local root = getRoot()
		local pos = root and string.format("%.1f, %.1f, %.1f", root.Position.X, root.Position.Y, root.Position.Z) or "no character"
		local hum = getHumanoid()
		local up = math.floor(workspace.DistributedGameTime)
		local hex = Theme.Accent:ToHex()
		infoLabel.Text = string.format(
			'<font color="#%s">Mode</font>     %s  (round #' .. Round.number .. ')\n<font color="#%s">FPS</font>      %d    <font color="#%s">Ping</font> %d ms\n<font color="#%s">Players</font>  %d / %d\n<font color="#%s">Position</font> %s\n<font color="#%s">Speed</font>    %s   <font color="#%s">In server</font> %dm %02ds',
			hex, currentMode, hex, fps, hex, ping, hex, #Players:GetPlayers(), Players.MaxPlayers, hex, pos,
			hex, hum and string.format("%.0f", hum.WalkSpeed) or "-", hex, math.floor(up / 60), up % 60
		)
	end
end)

local function copy(text, what)
	if setclipboard then
		setclipboard(text)
		Notify("Copied " .. what, 2)
	else
		print(text)
		Notify("Your executor can't copy - printed it to the F9 console", 3)
	end
end

Tools:Button("Copy Position (teleport line)", function()
	local root = getRoot()
	if not root then Notify("Your character isn't loaded", 3) return end
	local p = root.Position
	copy(string.format('["Spot"] = Vector3.new(%.1f, %.1f, %.1f),', p.X, p.Y, p.Z), "your position")
end)

Tools:Section("Server")
Tools:Button("Copy Place ID", function() copy(tostring(game.PlaceId), "the Place ID") end)
Tools:Button("Copy Server (Job) ID", function() copy(game.JobId, "the Job ID") end)
Tools:Input({
	Name = "Join Server By Job ID", Placeholder = "paste Job ID + Enter",
	Callback = function(id)
		id = id:gsub("%s", "")
		if id == "" then return end
		if id == game.JobId then Notify("You're already in that server", 3) return end
		Notify("Joining server...", 3)
		local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer) end)
		if not ok then Notify("Couldn't join: " .. tostring(err), 5) end
	end,
})

Tools:Section("Visuals")

-- Fullbright: bright daytime lighting, no fog/shadows (client only, restored when turned off)
local savedLighting
Tools:Toggle({Name = "Fullbright", Flag = "Fullbright", Callback = function(v)
	if v then
		savedLighting = savedLighting or {
			Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
			GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		}
		Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd = 2, 14, 1e6
		Lighting.GlobalShadows = false
		Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178), Color3.fromRGB(178, 178, 178)
	elseif savedLighting then
		for k, val in pairs(savedLighting) do Lighting[k] = val end
		savedLighting = nil
	end
end})
onUnload(function()
	if savedLighting then for k, val in pairs(savedLighting) do Lighting[k] = val end end
end)

local defaultFov = workspace.CurrentCamera.FieldOfView
Tools:Slider({
	Name = "Field of View", Min = 30, Max = 120, Increment = 1, Default = math.floor(defaultFov + 0.5), Flag = "FOV",
	Callback = function(v) workspace.CurrentCamera.FieldOfView = v end,
})
onUnload(function() workspace.CurrentCamera.FieldOfView = defaultFov end)

Tools:Section("Character")
Tools:Button("Reset Character", function()
	local hum = getHumanoid()
	if hum then hum.Health = 0 else Notify("Your character isn't loaded", 3) end
end)
Tools:Button("Stop Tween / Unfreeze", function()
	if currentTween then currentTween:Cancel() end
	local root = getRoot()
	if root then root.Anchored = false end
	Notify("Stopped", 2)
end)

-- Waypoints: save spots while you play (this session only), click one to tween there
Tools:Section("Waypoints")
local waypointRows = {}
Tools:Button("Save Current Position", function()
	local root = getRoot()
	if not root then Notify("Your character isn't loaded", 3) return end
	local pos = root.Position
	local n = #waypointRows + 1
	local label = string.format("Waypoint %d  (%.0f, %.0f, %.0f)", n, pos.X, pos.Y, pos.Z)
	table.insert(waypointRows, Tools:Button(label, function() tweenTo(pos) end))
	Notify("Saved Waypoint " .. n, 2)
end)
Tools:Button("Clear Waypoints", function()
	for _, row in ipairs(waypointRows) do row:Destroy() end
	waypointRows = {}
	Notify("Waypoints cleared", 2)
end)
end -- Tools

---------------------------------------------------------------- Combat (loaded from GitHub)
do
	local COMBAT_URL = "https://raw.githubusercontent.com/lGodlyXsnipe0/vitalxx/main/Combat.lua"
	local COMBAT_FILE = FOLDER .. "/Combat.lua" -- local fallback: workspace/VitalX/Combat.lua

	local VX = {
		CreateTab = CreateTab, Notify = Notify, track = track, onUnload = onUnload, new = new,
		Theme = Theme, getRoot = getRoot, getHumanoid = getHumanoid,
		isAlive = function() return alive end,
	}

	local src, why
	local okGet, body = pcall(function() return game:HttpGet(COMBAT_URL) end)
	if not okGet then
		why = "HttpGet failed: " .. tostring(body)
	elseif type(body) ~= "string" or #body < 500 or body:match("^%s*4%d%d") then
		why = "bad download: " .. tostring(body):sub(1, 80)
	else
		src = body
	end

	if not src and canFiles and isfile(COMBAT_FILE) then
		src = readfile(COMBAT_FILE)
		why = nil
		warn("[VitalX] using local Combat.lua fallback")
	end

	if not src then
		warn("[VitalX] Combat not loaded - " .. tostring(why))
		Notify("Combat not loaded: " .. tostring(why):sub(1, 60), 8)
	else
		local fn, compileErr = loadstring(src, "=VitalX_Combat")
		if not fn then
			warn("[VitalX] Combat.lua syntax error: " .. tostring(compileErr))
			Notify("Combat.lua syntax error - see F9", 8)
		else
			local ok, err = pcall(fn, VX)
			if not ok then
				warn("[VitalX] Combat tab failed: " .. tostring(err))
				Notify("Combat tab failed - see F9", 8)
			end
		end
	end
end

---------------------------------------------------------------- Bite or Boom (remote features, live panel, ESP)
-- Remote names, arguments and attributes come from the decompiled client scripts of this game.
-- Own function + xpcall: no extra top-level locals, and an error here cannot stop the rest of the menu.
xpcall(function()
	local GAME_ID = 10779289518
	if game.GameId ~= GAME_ID then return end

	local RS = game:GetService("ReplicatedStorage")
	local CollectionService = game:GetService("CollectionService")
	local LP = LocalPlayer

	local CFG = {
		Remotes = {
			Daily = "DailyRewardRemote", Quests = "RewardsQuestsRemote", Products = "RoundProductRemote",
			Settings = "SettingsRemote", Revive = "ReviveRemote", Wheel = "WheelRemote", AFK = "AFKRemote",
			Skins = "SkinsRemote", KillFx = "KillFxRemote", SkinCrate = "SkinCrateEvent",
			GroupChest = "GroupChestEvent", PlaytimeReward = "PlaytimeReward", FriendInvite = "FriendInviteRemote",
			FX = "ZombieFX", Training = "TrainingEvent", Shutdown = "SoftShutdown", Chat = "ChatAnnounce",
			AdminMsg = "AdminGlobal", Troll = "TrollFX", Fling = "FlingAllFX", LimitedNotice = "LimitedSkinNotice",
		},
		Optional = {Shutdown = true, AdminMsg = true, LimitedNotice = true, Troll = true, Fling = true, Chat = true},
		ProductKeys = {"Speed", "Shield", "BigZombie"}, -- ShopConfig.RoundProducts / ConsoleSupport
		ObbyButton = {"ObbyRewardButton", "Button"},     -- Workspace.ObbyRewardButton.Button (touch)
		ObbyRewardDefault = 67,                          -- ObbyRewardTimer
		FuseWarn = 5,                                    -- ZombieClient.blowFX
		BaconDefaultSeconds = 600,                       -- BaconDisplayClient
		MusicDefault = 50,                               -- RewardsQuestsClient
		LoopSeconds = 3,        -- mine
		ResendGuard = 10,       -- mine
		MaxAttempts = 3,        -- mine
		MaxHighlights = 20,     -- mine
		WheelTimeoutFallback = 10, -- mine
		PromptWait = 4,         -- mine
		GroupSkinWait = 2,      -- mine
		BoardRows = 10,         -- mine
		ColorZombie = Color3.fromRGB(255, 70, 70),
		ColorSurvivor = Color3.fromRGB(80, 235, 110),
		ColorFinal = Color3.fromRGB(255, 205, 40),
		ColorLobby = Color3.fromRGB(190, 190, 205),
	}

	local R = {}
	local RQC, WheelCfg, SkinsCfg, KillFxCfg, DailyCfg, GameModesCfg, LimitedMod, LimitedInst
	local toggles = {AutoDaily = false, AutoPlaytime = false, AutoQuests = false, AutoObby = false,
		AutoWheel = false, AutoRevive = false, Alerts = false}
	local sentAt, attempts, gaveUp = {}, {}, {}
	local lastSpins, wheelBusy = nil, false
	local revivePending, lastReviveSend = false, 0
	local lastFeed, lastLine = "", ""
	local crateResult, groupResult = nil, nil
	local voteCursor = 0
	local lastVolume = {Set_Music = CFG.MusicDefault, Set_SFX = CFG.MusicDefault}
	local cashStart
	local fuseAlerted = false
	local esp, espOn, espFilter = {}, false, 1
	local FILTERS = {"All", "Zombies", "Survivors"}
	local hudLabel

	local function say(t, toast)
		t = tostring(t)
		lastLine = t
		print("[VX] " .. t)
		if toast then Notify(t, 4) end
	end
	local function alert(t) if toggles.Alerts then say(t, true) end end

	local function resetClaims()
		table.clear(attempts)
		table.clear(gaveUp)
		lastSpins = nil
	end

	local function roundValue(name)
		local ri = RS:FindFirstChild("RoundInfo")
		local v = ri and ri:FindFirstChild(name)
		return v and v.Value or nil
	end
	local function inRound() return roundValue("Phase") == "Round" and LP:GetAttribute("Role") ~= nil end
	local function inLobby() return LP:GetAttribute("Role") == nil and LP:GetAttribute("InRound") ~= true end
	local function wheelSpinsNow() return (LP:GetAttribute("WheelSpins") or 0) + (LP:GetAttribute("FreeSpin") and 1 or 0) end
	local function wheelTimeout()
		if WheelCfg and type(WheelCfg.SpinTime) == "number" then return WheelCfg.SpinTime + 4 end
		return CFG.WheelTimeoutFallback
	end
	local function playtimeClaimed(i)
		local v = (LP:GetAttribute("PlaytimeClaimed") or 0) / 2 ^ (i - 1)
		return math.floor(v) % 2 == 1
	end
	local function fmtT(s)
		s = math.max(0, math.floor(s))
		local h, m, sec = s // 3600, s % 3600 // 60, s % 60
		if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
		return string.format("%d:%02d", m, sec)
	end
	local function nextPlaytime() -- nil unknown, 0 claimable, else seconds; second value = cash of that reward
		if not RQC then return nil end
		local joined = LP:GetAttribute("JoinTime")
		if type(joined) ~= "number" then return nil end
		local elapsed = workspace:GetServerTimeNow() - joined
		local best, bestCash
		for i, v in ipairs(RQC.Playtime) do
			if type(v) == "table" and type(v.minutes) == "number" and not playtimeClaimed(i) then
				local left = v.minutes * 60 - elapsed
				if left <= 0 then return 0, v.cash end
				if not best or left < best then best, bestCash = left, v.cash end
			end
		end
		return best, bestCash
	end
	local function csvList(attr, default)
		local s = LP:GetAttribute(attr)
		if type(s) ~= "string" then s = default end
		local t = {}
		for id in s:gmatch("[^,]+") do t[#t + 1] = id end
		return t
	end
	local function modeName(id)
		local m = id ~= nil and GameModesCfg and GameModesCfg.ById[id]
		return tostring(m and m.name or id)
	end
	local function itemName(cfg, id)
		local e = cfg and cfg.ById and cfg.ById[id]
		return tostring(e and e.name or id)
	end
	local function cashValue()
		local ls = LP:FindFirstChild("leaderstats")
		local c = ls and ls:FindFirstChild("Cash")
		return c and type(c.Value) == "number" and c.Value or nil
	end
	local function winsValue()
		local ls = LP:FindFirstChild("leaderstats")
		local w = ls and ls:FindFirstChild("Wins")
		if w and type(w.Value) == "number" then return w.Value end
		return LP:GetAttribute("Stat_Wins") or 0
	end
	local function freeRoot()
		if currentTween then currentTween:Cancel() end
		local root = getRoot()
		if root then root.Anchored = false end
		return root
	end

	------------------------------------------------------------ remotes / configs
	local hookRemote
	local function loadRemote(key, name)
		local r = RS:WaitForChild(name, 15)
		if not alive then return end
		if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
			R[key] = r
			hookRemote(key, r)
		elseif not CFG.Optional[key] then
			warn("[VX] remote " .. name .. " missing or unexpected class: " .. (r and r.ClassName or "nil"))
		end
	end
	local function loadModule(name, check)
		local inst = RS:WaitForChild(name, 15)
		if not inst then warn("[VX] " .. name .. " not found") return nil end
		local ok, cfg = pcall(require, inst)
		if ok and type(cfg) == "table" and check(cfg) then return cfg, inst end
		warn("[VX] " .. name .. " unavailable or unexpected shape")
		return nil
	end
	local function loadConfigs()
		RQC = loadModule("RewardsQuestsConfig", function(c) return type(c.Playtime) == "table" and type(c.Quests) == "table" end)
		WheelCfg = loadModule("WheelConfig", function(c) return type(c.Segments) == "table" end)
		LimitedMod, LimitedInst = loadModule("LimitedConfig", function(c) return type(c.Bundles) == "table" end)
		SkinsCfg = loadModule("SkinsConfig", function(c) return type(c.Skins) == "table" and type(c.Rarities) == "table" and type(c.ById) == "table" end)
		KillFxCfg = loadModule("KillFxConfig", function(c) return type(c.Effects) == "table" and type(c.ById) == "table" end)
		DailyCfg = loadModule("DailyRewardsConfig", function(c) return type(c.Days) == "table" end)
		GameModesCfg = loadModule("GameModes", function(c) return type(c.ById) == "table" end)
	end

	------------------------------------------------------------ ESP
	local function clearEsp(plr)
		local o = esp[plr]
		if o then
			pcall(function() o.hl:Destroy() end)
			pcall(function() o.bb:Destroy() end)
			esp[plr] = nil
		end
	end
	local function makeEsp(plr, ch, head)
		local hl = Instance.new("Highlight")
		hl.Name = "VXHighlight"
		hl.Adornee = ch
		hl.FillTransparency = 0.65
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = guiParent

		local bb = Instance.new("BillboardGui")
		bb.Name = "VXLabel"
		bb.Adornee = head
		bb.AlwaysOnTop = true
		bb.Size = UDim2.fromOffset(230, 38)
		bb.StudsOffset = Vector3.new(0, 2.6, 0)
		bb.Parent = guiParent

		local tl = Instance.new("TextLabel")
		tl.Size = UDim2.fromScale(1, 1)
		tl.BackgroundTransparency = 1
		tl.Font = Enum.Font.GothamBold
		tl.TextSize = 13
		tl.TextStrokeTransparency = 0.4
		tl.Parent = bb
		esp[plr] = {hl = hl, bb = bb, tl = tl, char = ch}
	end
	local function updateEsp()
		local root = getRoot()
		local entries = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LP then
				local ch = plr.Character
				local head = ch and ch:FindFirstChild("Head")
				if not head then
					clearEsp(plr)
				else
					local role = plr:GetAttribute("Role")
					local zombie = role == "Zombie" or ch:GetAttribute("IsZombie") == true
					local final = role == "Final"
					local training = LP:GetAttribute("Training") == true and plr:GetAttribute("Training") == true
					local survivor = (role == "Survivor") or (training and not zombie)
					local pass = espFilter == 1 or (espFilter == 2 and zombie) or (espFilter == 3 and survivor and not zombie)
					if not pass then
						clearEsp(plr)
					else
						local hrp = ch:FindFirstChild("HumanoidRootPart")
						local dist = (root and hrp) and (hrp.Position - root.Position).Magnitude or nil
						entries[#entries + 1] = {plr = plr, ch = ch, head = head, role = role, zombie = zombie,
							survivor = survivor, final = final, training = training, dist = dist}
					end
				end
			end
		end
		table.sort(entries, function(a, b) return (a.dist or math.huge) < (b.dist or math.huge) end)
		for i, e in ipairs(entries) do
			local o = esp[e.plr]
			if o and o.char ~= e.ch then clearEsp(e.plr) o = nil end
			if not o then makeEsp(e.plr, e.ch, e.head) o = esp[e.plr] end
			local col = e.zombie and CFG.ColorZombie or (e.final and CFG.ColorFinal)
				or (e.survivor and CFG.ColorSurvivor) or CFG.ColorLobby
			o.hl.Enabled = i <= CFG.MaxHighlights
			o.hl.FillColor, o.hl.OutlineColor, o.tl.TextColor3 = col, col, col
			local hum = e.ch:FindFirstChildOfClass("Humanoid")
			local fuse = e.ch:GetAttribute("FuseLeft")
			local fuseTxt = ""
			if type(fuse) == "number" then
				fuseTxt = "  fuse " .. math.floor(fuse) .. ((e.zombie and fuse <= CFG.FuseWarn) and " !" or "")
			end
			local bites = e.plr:GetAttribute("RoundBites") -- InfectedVSClient
			local bitesTxt = (e.zombie and type(bites) == "number") and ("  bites " .. bites) or ""
			local tag = e.role or (e.training and (e.zombie and "Zombie (training)" or "Training")) or "Lobby"
			o.tl.Text = string.format("%s [%s]%s%s%s%s", e.plr.Name, tostring(tag),
				hum and ("  " .. math.ceil(hum.Health) .. "hp") or "", fuseTxt, bitesTxt,
				e.dist and ("  " .. math.floor(e.dist) .. "st") or "")
		end
	end
	track(Players.PlayerRemoving:Connect(clearEsp))
	onUnload(function() for plr in pairs(esp) do clearEsp(plr) end end)

	------------------------------------------------------------ vote pads
	local function voteCount(model)
		local w = model:FindFirstChild("Window")
		local cg = w and w:FindFirstChild("CardGui")
		local card = cg and cg:FindFirstChild("Card")
		local c = card and card:FindFirstChild("Count")
		return (c and c:IsA("TextLabel")) and c.Text or nil
	end
	local function voteOptions()
		local mv = workspace:FindFirstChild("MapVote")
		local list = {}
		if mv then
			for _, m in ipairs(mv:GetChildren()) do
				if m:IsA("Model") then
					local pad = m:FindFirstChild("Pad")
					if pad and pad:IsA("BasePart") then
						list[#list + 1] = {model = m, pad = pad, index = m:GetAttribute("Index"),
							map = m:GetAttribute("MapId"), mode = m:GetAttribute("ModeId"), count = voteCount(m)}
					end
				end
			end
		end
		table.sort(list, function(a, b) return (tonumber(a.index) or 0) < (tonumber(b.index) or 0) end)
		return list, mv
	end

	------------------------------------------------------------ live panel text
	local function stockText()
		local parts = {}
		for _, k in ipairs(CFG.ProductKeys) do parts[#parts + 1] = k .. " " .. tostring(LP:GetAttribute("RP_" .. k) or 0) end
		return table.concat(parts, ", ")
	end
	local function limitedText()
		if not (LimitedMod and LimitedInst) then return "-" end
		local parts = {}
		for _, b in ipairs(LimitedMod.Bundles) do
			if type(b) == "table" and type(b.key) == "string" and (not b.endsAt or os.time() < b.endsAt) then
				local left = LimitedInst:GetAttribute("Left_" .. b.key) or b.stock
				local total = LimitedInst:GetAttribute("Stock_" .. b.key) or b.stock
				parts[#parts + 1] = b.key .. " " .. tostring(left) .. "/" .. tostring(total)
			end
		end
		return #parts > 0 and table.concat(parts, ", ") or "-"
	end
	local function dailyText()
		local day = LP:GetAttribute("Daily_Day") or 1
		local d = DailyCfg and DailyCfg.Days[day]
		local reward = "?"
		if type(d) == "table" then
			if d.kind == "Cash" then reward = "$" .. tostring(d.amount) else reward = tostring(d.text or d.id or d.kind) end
		end
		if LP:GetAttribute("Daily_Ready") == true then
			return string.format("Daily day %s READY (%s)", tostring(day), reward)
		end
		local nextAt = LP:GetAttribute("Daily_NextAt")
		return string.format("Daily day %s: %s in %s", tostring(day), reward,
			type(nextAt) == "number" and fmtT(nextAt - workspace:GetServerTimeNow()) or "?")
	end
	local function questText()
		if not RQC then return "-" end
		local parts = {}
		for _, q in ipairs(RQC.Quests) do
			if type(q) == "table" and q.id ~= nil and type(q.goal) == "number" then
				local p = math.clamp(LP:GetAttribute("Q_" .. q.id) or 0, 0, q.goal)
				local mark = LP:GetAttribute("QC_" .. q.id) and " done" or (p >= q.goal and " CLAIM" or "")
				parts[#parts + 1] = string.format("%s %d/%d%s", tostring(q.id), p, q.goal, mark)
			end
		end
		return #parts > 0 and table.concat(parts, ", ") or "-"
	end
	local function sessionPlaytime()
		local start = LP:GetAttribute("Stat_SessionStart")
		return (LP:GetAttribute("Stat_Playtime") or 0) + (type(start) == "number" and workspace:GetServerTimeNow() - start or 0)
	end
	local function playtimeText(s)
		s = math.floor(s)
		local h, m = s // 3600, s % 3600 // 60
		return h > 0 and (h .. "h " .. m .. "m") or (m .. "m")
	end
	local function roleCounts()
		local s, z, f = 0, 0, 0
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p:GetAttribute("Role")
			if r == "Survivor" then s += 1 elseif r == "Zombie" then z += 1 elseif r == "Final" then f += 1 end
		end
		return s, z, f
	end
	local function extraText()
		local parts = {}
		if LP:GetAttribute("ZombieWaiting") == true then
			local at = LP:GetAttribute("ZombieReleaseAt")
			parts[#parts + 1] = "Zombie release " .. (type(at) == "number" and fmtT(at - workspace:GetServerTimeNow()) or "?")
		end
		if roundValue("Phase") == "Results" then
			local win, surv = roundValue("WinTeam"), roundValue("Survived")
			if win and win ~= "" then
				parts[#parts + 1] = "Result " .. tostring(win) .. ((type(surv) == "string" and surv ~= "") and (" | survived " .. surv) or "")
			end
		end
		local bacon = SkinsCfg and SkinsCfg.ById.BaconZombie
		if bacon and not table.find(csvList("OwnedSkins", ""), "BaconZombie") then
			local total = bacon.timed or CFG.BaconDefaultSeconds
			local play = math.clamp(LP:GetAttribute("BaconPlay") or 0, 0, total)
			parts[#parts + 1] = "Bacon skin " .. fmtT(total - play) .. " left"
		end
		if inLobby() then
			local opts, mv = voteOptions()
			if #opts > 0 and not (mv and mv:GetAttribute("Hidden")) then
				local v = {}
				for _, o in ipairs(opts) do
					v[#v + 1] = tostring(o.index) .. ":" .. tostring(o.map) .. (o.mode and ("(" .. modeName(o.mode) .. ")") or "")
						.. (o.count and (" x" .. o.count) or "")
				end
				parts[#parts + 1] = "Vote[" .. tostring(LP:GetAttribute("MapVote")) .. "] " .. table.concat(v, " ")
			end
		end
		if lastFeed ~= "" then parts[#parts + 1] = "Feed: " .. lastFeed end
		return #parts > 0 and table.concat(parts, " | ") or "-"
	end
	local function updateHud()
		if not hudLabel then return end
		local cash = cashValue()
		if cash and not cashStart then cashStart = cash end
		local gain = (cash and cashStart) and (cash - cashStart) or nil
		local cashTxt = LP:GetAttribute("InfiniteCash") and "inf" or (cash and tostring(cash) or "?")

		local pt, ptCash = nextPlaytime()
		local ptTxt = pt == nil and "?" or (pt == 0 and "CLAIM" or fmtT(pt))
		if pt ~= nil and type(ptCash) == "number" then ptTxt = ptTxt .. " ($" .. ptCash .. ")" end
		local qr = LP:GetAttribute("QuestResetAt")
		local qrTxt = type(qr) == "number" and fmtT(qr - workspace:GetServerTimeNow()) or "?"
		local ob = LP:GetAttribute("ObbyRewardReadyAt")
		local obTxt = type(ob) ~= "number" and "?" or (ob <= workspace:GetServerTimeNow() and "READY" or fmtT(ob - workspace:GetServerTimeNow()))
		local s, z, f = roleCounts()

		local mode = roundValue("Mode")
		local mi = mode ~= nil and GameModesCfg and GameModesCfg.ById[mode]
		local modeTxt = tostring(mode)
		if mi then modeTxt = tostring(mi.name or mode) .. " " .. tostring(mi.roundTime or "?") .. "s" end
		local myBites = LP:GetAttribute("RoundBites")

		hudLabel.Text = table.concat({
			string.format("Phase %s | Map %s | Mode %s | Time %s | Role %s%s", tostring(roundValue("Phase")),
				tostring(roundValue("MapName")), modeTxt, tostring(roundValue("TimeLeft")), tostring(LP:GetAttribute("Role")),
				LP:GetAttribute("Training") == true and " (Training)" or ""),
			string.format("%s | %s | CD %s", tostring(roundValue("Status") or ""), tostring(roundValue("Event") or ""),
				tostring(roundValue("Countdown") or "")),
			string.format("S%d Z%d F%d | Win %s | Cash %s%s | Streak %s", s, z, f, tostring(roundValue("WinTeam") or "-"),
				cashTxt, gain and string.format(" (%+d)", gain) or "", tostring(LP:GetAttribute("Stat_WinStreak") or 0)),
			string.format("Spins %d | Revive %s | VIP %s | Boost %s%% | Jumpscares %s", wheelSpinsNow(),
				tostring(LP:GetAttribute("ReviveCredits") or 0), LP:GetAttribute("Pass_VIP") == true and "yes" or "no",
				tostring(LP:GetAttribute("FriendBoost") or 0), tostring(LP:GetAttribute("JumpscareCharges") or 0)),
			string.format("Wins %s | Deaths %s | Bites %s%s | Played %s", tostring(winsValue()),
				tostring(LP:GetAttribute("Stat_Deaths") or 0), tostring(LP:GetAttribute("Stat_Bites") or 0),
				type(myBites) == "number" and (" (round " .. myBites .. ")") or "", playtimeText(sessionPlaytime())),
			string.format("Playtime %s | Quests reset %s | Obby %s", ptTxt, qrTxt, obTxt),
			"Quests: " .. questText(),
			dailyText(),
			"Stock: " .. stockText(),
			"Limited: " .. limitedText(),
			extraText(),
			"Last: " .. (lastLine ~= "" and lastLine or "-"),
		}, "\n")

		local ch = LP.Character
		local fuse = ch and ch:GetAttribute("FuseLeft")
		if ch and ch:GetAttribute("IsZombie") == true and type(fuse) == "number" and fuse <= CFG.FuseWarn then
			if not fuseAlerted then
				fuseAlerted = true
				alert("Your fuse: " .. math.floor(fuse) .. "s left")
			end
		else
			fuseAlerted = false
		end
	end

	track(LP:GetAttributeChangedSignal("Role"):Connect(function()
		alert("Role: " .. tostring(LP:GetAttribute("Role") or "none"))
	end))

	------------------------------------------------------------ remote hooks
	hookRemote = function(key, remote)
		if key == "Revive" then
			track(remote.OnClientEvent:Connect(function(kind, secs)
				if kind == "Offer" then
					local credits = LP:GetAttribute("ReviveCredits") or 0
					if toggles.AutoRevive and credits > 0 then
						if os.clock() - lastReviveSend < 0.8 then return end
						lastReviveSend = os.clock()
						remote:FireServer("UseCredit") -- never "Buying"
						revivePending = true
						say("Revive offered, UseCredit sent (" .. credits .. " credits)")
						task.delay(tonumber(secs) or 8, function()
							if alive and revivePending then
								revivePending = false
								say("UseCredit sent but no 'Revived' event before the offer ended")
							end
						end)
					else
						say("Revive offered (credits: " .. credits .. ", auto " .. (toggles.AutoRevive and "on" or "off") .. ")")
					end
				elseif kind == "Revived" then
					revivePending = false
					say("Revived (server confirmed)")
				end
			end))
		elseif key == "Wheel" then
			track(remote.OnClientEvent:Connect(function(kind, idx, text)
				if kind == "Prize" then
					wheelBusy = false
					local seg = WheelCfg and type(idx) == "number" and WheelCfg.Segments[idx]
					say("Wheel prize: " .. tostring(seg and seg.title or idx) .. " / " .. tostring(text) .. " (spins left " .. wheelSpinsNow() .. ")")
				end
			end))
		elseif key == "Daily" then
			track(remote.OnClientEvent:Connect(function(kind, day)
				if kind == "Claimed" then
					say("Daily day " .. tostring(day) .. " claimed (server confirmed)")
				elseif kind == "Skipped" then
					say(day == "All" and "Daily: all rewards claimed (skip)" or "Daily: a day was skipped")
				end
			end))
		elseif key == "Products" then
			track(remote.OnClientEvent:Connect(function(kind, text)
				if kind == "Msg" then say("Server: " .. tostring(text)) end
			end))
		elseif key == "Skins" or key == "KillFx" then
			track(remote.OnClientEvent:Connect(function(kind, id, dup, cash)
				if kind == "Won" then
					say(string.format("Won %s: %s%s", key == "Skins" and "skin" or "kill effect",
						itemName(key == "Skins" and SkinsCfg or KillFxCfg, id),
						dup and (" (duplicate, +$" .. tostring(cash or 0) .. ")") or " (NEW)"))
				end
			end))
		elseif key == "SkinCrate" then
			track(remote.OnClientEvent:Connect(function(kind)
				if kind == "Opened" or kind == "NotEnough" then crateResult = kind end
			end))
		elseif key == "GroupChest" then
			track(remote.OnClientEvent:Connect(function(kind, a)
				if kind == "claimed" then
					groupResult = tonumber(a) or 0
				elseif kind == "prompt" then
					say("Group chest asked you to join group " .. tostring(a) .. " (the game shows its own prompt)")
				end
			end))
		elseif key == "PlaytimeReward" then
			track(remote.OnClientEvent:Connect(function(kind, id)
				if kind == "Unlocked" then say("Playtime unlock: " .. itemName(SkinsCfg, id)) end
			end))
		elseif key == "FriendInvite" then
			track(remote.OnClientEvent:Connect(function(kind, amount, who)
				if kind == "Reward" then say("Friend invite reward +$" .. tostring(amount) .. " (" .. tostring(who or "friend") .. ")") end
			end))
		elseif key == "Training" then
			track(remote.OnClientEvent:Connect(function(kind, a, b)
				if kind == "Start" then
					alert("Training started")
				elseif kind == "Zombie" then
					alert("Training: @" .. (typeof(a) == "Instance" and a.Name or "someone") .. " is the zombie" .. (b == "tagged" and " (tagged)" or ""))
				elseif kind == "Blew" then
					alert("Training: @" .. (typeof(a) == "Instance" and a.Name or "someone") .. "'s bomb ran out")
				elseif kind == "End" then
					alert(a == "round" and "Training stopped, the round is starting" or "Training ended")
				end
			end))
		elseif key == "Shutdown" then
			track(remote.OnClientEvent:Connect(function(kind)
				if kind == "Shutdown" then say("Server restart (soft shutdown) announced, you will be sent back automatically", true) end
			end))
		elseif key == "Chat" then
			track(remote.OnClientEvent:Connect(function(text)
				if type(text) == "string" then say("Announcement: " .. text) end
			end))
		elseif key == "AdminMsg" then
			track(remote.OnClientEvent:Connect(function(t)
				if type(t) == "table" then
					say("Admin message" .. ((t.name and t.name ~= "") and (" from " .. tostring(t.name)) or "") .. ": " .. tostring(t.text or ""))
				end
			end))
		elseif key == "LimitedNotice" then
			track(remote.OnClientEvent:Connect(function(text)
				if type(text) == "string" then say("Limited stand: " .. text) end
			end))
		elseif key == "Troll" then -- listen only
			track(remote.OnClientEvent:Connect(function(kind, a, b, c, d)
				if kind == "NukeWarn" and typeof(c) == "Vector3" then
					alert((b and "You" or tostring(a)) .. " launched a NUKE, impact in about " .. tostring(tonumber(d) or 4.5) .. "s")
				elseif kind == "Jumpscare" then
					alert(tostring(a) .. " jumpscared you")
				end
			end))
		elseif key == "Fling" then -- listen only
			track(remote.OnClientEvent:Connect(function(name, isMe)
				alert((isMe and "You" or tostring(name)) .. " used FLING ALL")
			end))
		elseif key == "FX" then
			track(remote.OnClientEvent:Connect(function(kind, a, b, c, d, e, f, g)
				if kind == "Cash" and a == "bite" then
					say("Bite cash +" .. tostring(b))
				elseif kind == "Feed" and type(a) == "string" then
					lastFeed = a
				elseif kind == "Turned" and typeof(a) == "Instance" then
					local p = Players:GetPlayerFromCharacter(a)
					alert((p and p.Name or a.Name) .. " turned into a zombie")
				elseif kind == "Final" and a == "start" then
					alert("Final duel started")
				elseif kind == "Final" and a == "place" then
					say(string.format("Final: place %s, cash +%s%s%s%s", tostring(b), tostring(c or 0),
						(type(e) == "string" and e ~= "") and (" - " .. e) or "",
						f ~= nil and (" [" .. tostring(f) .. "]") or "", g and " (won)" or ""))
				end
			end))
		end
	end

	------------------------------------------------------------ manual actions
	local function useProduct(key)
		if not R.Products then say("RoundProductRemote not resolved", true) return end
		if not inRound() then say("Not in a round (Phase must be Round and you need a Role)", true) return end
		local before = LP:GetAttribute("RP_" .. key) or 0
		if before <= 0 then say("No " .. key .. " in stock", true) return end
		R.Products:FireServer("Use", key)
		task.wait(0.6)
		local after = LP:GetAttribute("RP_" .. key) or 0
		if after < before then
			say(string.format("Used %s (stock %d -> %d)", key, before, after), true)
		else
			say("Use " .. key .. " sent, stock unchanged (" .. tostring(after) .. "), server may have rejected it", true)
		end
	end
	local function toggleSetting(name, newValueFn)
		if not R.Settings then say("SettingsRemote not resolved", true) return end
		local v = newValueFn(LP:GetAttribute(name))
		R.Settings:FireServer(name, v)
		task.wait(0.6)
		say(string.format("%s requested %s, attribute now %s", name, tostring(v), tostring(LP:GetAttribute(name))), true)
	end
	local function toggleVolume(name)
		local cur = LP:GetAttribute(name) or CFG.MusicDefault
		if type(cur) == "number" and cur > 0 then lastVolume[name] = cur end
		toggleSetting(name, function(c)
			c = c or CFG.MusicDefault
			return (type(c) == "number" and c > 0) and 0 or lastVolume[name]
		end)
	end
	local function toggleAfk()
		if not R.AFK then say("AFKRemote not resolved", true) return end
		if not inLobby() then say("AFK is only available in the lobby", true) return end
		local want = LP:GetAttribute("AFK") ~= true
		R.AFK:FireServer(want)
		task.wait(0.6)
		say(string.format("AFK requested %s, attribute now %s", tostring(want), tostring(LP:GetAttribute("AFK"))), true)
	end
	local function quitTraining()
		if not R.Training then say("TrainingEvent not resolved", true) return end
		if LP:GetAttribute("Training") ~= true then say("Not in training", true) return end
		R.Training:FireServer("Quit")
		task.wait(1)
		say("Quit sent, Training attribute now " .. tostring(LP:GetAttribute("Training")), true)
	end
	local function cycleEquip(remoteKey, ownedAttr, equippedAttr, label)
		local remote = R[remoteKey]
		if not remote then say(label .. " remote not resolved", true) return end
		local owned = csvList(ownedAttr, "Default")
		if #owned < 2 then say("Only " .. #owned .. " owned " .. label .. ", nothing to cycle", true) return end
		local cur = LP:GetAttribute(equippedAttr) or "Default"
		local nextId = owned[(table.find(owned, cur) or 0) % #owned + 1]
		remote:FireServer("Equip", nextId)
		task.wait(0.8)
		local now = LP:GetAttribute(equippedAttr) or "Default"
		say(now == nextId and (label .. " equipped: " .. nextId) or (label .. " equip " .. nextId .. " sent, equipped is still " .. tostring(now)), true)
	end
	local function claimGroupSkins()
		if not R.Skins then say("SkinsRemote not resolved", true) return end
		if not SkinsCfg then say("SkinsConfig not loaded yet", true) return end
		local todo = {}
		for _, s in ipairs(SkinsCfg.Skins) do
			if s.group and not table.find(csvList("OwnedSkins", "Default"), s.id) then todo[#todo + 1] = s end
		end
		if #todo == 0 then say("No unowned group skins", true) return end
		for _, s in ipairs(todo) do
			if not alive then return end
			R.Skins:FireServer("GroupSkin", s.id)
			local t0 = os.clock()
			while alive and os.clock() - t0 < CFG.GroupSkinWait and not table.find(csvList("OwnedSkins", "Default"), s.id) do task.wait(0.2) end
			if table.find(csvList("OwnedSkins", "Default"), s.id) then
				say("Group skin owned: " .. tostring(s.name or s.id), true)
			else
				say(string.format("GroupSkin %s sent, not owned yet. If the game opened a join prompt for group %s, join and press again",
					tostring(s.id), tostring(SkinsCfg.GroupId)), true)
			end
		end
	end
	local function findCrates()
		local list = {}
		for _, m in ipairs(workspace:GetChildren()) do
			if m.Name == "SkinCrate" and m:IsA("Model") then
				local node = m:FindFirstChild("Mesh_0_Node")
				local crate = node and node:FindFirstChild("Crate")
				local prompt = crate and crate:FindFirstChild("OpenPrompt")
				if crate and crate:IsA("BasePart") and prompt and prompt:IsA("ProximityPrompt") then
					list[#list + 1] = {model = m, part = crate, prompt = prompt, price = m:GetAttribute("Price"),
						kind = m:GetAttribute("CrateType") == "KillFx" and "KillFx" or "Skin"}
				end
			end
		end
		return list
	end
	local function printOdds()
		if not SkinsCfg then say("SkinsConfig not loaded yet", true) return end
		local sets = {
			{"Skin crate", SkinsCfg.Skins, "OwnedSkins", "Skin"},
			{"KillFx crate", KillFxCfg and KillFxCfg.Effects, "OwnedKillFx", "KillFx"},
		}
		local crates = findCrates()
		local summary = {}
		for _, s in ipairs(sets) do
			local label, list, attr, kind = s[1], s[2], s[3], s[4]
			if type(list) == "table" then
				local ownedSet = {}
				for _, id in ipairs(csvList(attr, "")) do ownedSet[id] = true end
				local byR, total, poolN, ownedN = {}, 0, 0, 0
				for _, v in pairs(list) do
					local r = SkinsCfg.Rarities[v.rarity]
					if not (v.default or v.timed or not r or r.notInCrates) then
						local g = byR[v.rarity] or {n = 0, owned = 0}
						byR[v.rarity] = g
						g.n += 1
						poolN += 1
						if ownedSet[v.id] then g.owned += 1 ownedN += 1 end
					end
				end
				for rar in pairs(byR) do total += SkinsCfg.Rarities[rar].weight end
				local names = {}
				for rar in pairs(byR) do names[#names + 1] = rar end
				table.sort(names, function(a, b) return SkinsCfg.Rarities[a].order < SkinsCfg.Rarities[b].order end)
				print(string.format("[VX] %s: %d items, you own %d", label, poolN, ownedN))
				local pNew = 0
				for _, rar in ipairs(names) do
					local g = byR[rar]
					local rarChance = total > 0 and SkinsCfg.Rarities[rar].weight / total * 100 or 0
					print(string.format("[VX]   %-10s %2d items  %6.2f%% rarity  %6.2f%% each  owned %d/%d",
						rar, g.n, rarChance, g.n > 0 and rarChance / g.n or 0, g.owned, g.n))
					if g.n > 0 then pNew += (g.n - g.owned) * (rarChance / g.n) / 100 end
				end
				print(string.format("[VX]   chance that one crate gives an item you do not own: %.2f%%", pNew * 100))
				local price
				for _, c in ipairs(crates) do
					if c.kind == kind and type(c.price) == "number" then price = c.price break end
				end
				if pNew > 0 and price then
					print(string.format("[VX]   crate price %d -> about %.0f cash per new item (ignores duplicate refunds)", price, price / pNew))
				end
				summary[#summary + 1] = string.format("%s missing %d/%d (P(new) %.1f%%)", label, poolN - ownedN, poolN, pNew * 100)
			else
				summary[#summary + 1] = label .. " config unavailable"
			end
		end
		say("Odds printed to F9. " .. table.concat(summary, ", "), true)
	end
	local function printWheel()
		if not (WheelCfg and type(WheelCfg.Segments) == "table") then say("WheelConfig not loaded yet", true) return end
		print("[VX] Wheel: " .. #WheelCfg.Segments .. " segments, MinPlayers " .. tostring(WheelCfg.MinPlayers) .. ", SpinTime " .. tostring(WheelCfg.SpinTime))
		local totalChance, cashEv = 0, 0
		for i, s in ipairs(WheelCfg.Segments) do
			local ch = tonumber(s.chance) or 0
			totalChance += ch
			if s.kind == "Cash" and type(s.amount) == "number" then cashEv += s.amount * ch / 100 end
			print(string.format("[VX]   %2d  %-24s %s%%  %s", i, tostring(s.title), tostring(s.chance), tostring(s.kind or "")))
		end
		print(string.format("[VX] chances sum to %s%%; expected cash per spin from Cash segments only: %.1f", tostring(totalChance), cashEv))
		say("Wheel segments printed to F9", true)
	end
	local function printLeaderboards()
		local lbs = workspace:FindFirstChild("Leaderboards")
		if not lbs then say("workspace.Leaderboards not found", true) return end
		local boards, mine = 0, {}
		for _, m in ipairs(lbs:GetChildren()) do
			if m:IsA("Model") then
				local raw = m:GetAttribute("Rows")
				local ok, rows = pcall(HttpService.JSONDecode, HttpService, type(raw) == "string" and raw or "[]")
				if ok and type(rows) == "table" then
					boards += 1
					local prefix = tostring(m:GetAttribute("Prefix") or "")
					print(string.format("[VX] Leaderboard %s: %d rows, footer %s", tostring(m:GetAttribute("Title")), #rows, tostring(m:GetAttribute("Footer"))))
					for i, r in ipairs(rows) do
						if type(r) == "table" then
							local me = r.userId == LP.UserId
							if i <= CFG.BoardRows or me then
								print(string.format("[VX]   #%-2d %-20s %s%s%s", i, tostring(r.name), prefix, tostring(r.value), me and "   <- you" or ""))
							end
							if me then mine[#mine + 1] = tostring(m:GetAttribute("Title")) .. " #" .. i end
						end
					end
				end
			end
		end
		if boards == 0 then say("No leaderboard with readable Rows yet", true) return end
		say(string.format("%d leaderboards printed to F9. You: %s", boards, #mine > 0 and table.concat(mine, ", ") or "not in the listed rows"), true)
	end
	local function openCrate()
		if not fireproximityprompt then say("Executor lacks fireproximityprompt", true) return end
		local hrp = getRoot()
		if not hrp then say("Character not found", true) return end
		local crates = findCrates()
		if #crates == 0 then say("No SkinCrate with an OpenPrompt in workspace", true) return end
		table.sort(crates, function(a, b) return (a.part.Position - hrp.Position).Magnitude < (b.part.Position - hrp.Position).Magnitude end)
		local c = crates[1]
		local dist = (c.part.Position - hrp.Position).Magnitude
		local cash = cashValue()
		if type(c.price) == "number" and cash and cash < c.price and LP:GetAttribute("InfiniteCash") ~= true then
			say(string.format("Not enough cash for the %s crate (need %d, have %d)", c.kind, c.price, cash), true)
			return
		end
		crateResult = nil
		fireproximityprompt(c.prompt)
		local t0 = os.clock()
		while alive and not crateResult and os.clock() - t0 < CFG.PromptWait do task.wait(0.1) end
		if crateResult == "Opened" then
			say(string.format("%s crate opened (%dst away), see the Won line", c.kind, math.floor(dist)), true)
		elseif crateResult == "NotEnough" then
			say("Server says not enough cash for the " .. c.kind .. " crate", true)
		else
			say(string.format("Prompt fired on the %s crate (%dst away) but no result, the server may need you closer", c.kind, math.floor(dist)), true)
		end
	end
	local function claimGroupChest()
		if not fireproximityprompt then say("Executor lacks fireproximityprompt", true) return end
		local hrp = getRoot()
		if not hrp then say("Character not found", true) return end
		if LP:GetAttribute("GroupChestClaimed") == true then say("GroupChestClaimed is already true", true) return end
		local best, bestD
		for _, m in ipairs(CollectionService:GetTagged("GroupChest")) do
			local p = m:FindFirstChild("ClaimPrompt")
			if p and p:IsA("ProximityPrompt") and p.Enabled then
				local ok, pivot = pcall(function() return m:GetPivot() end)
				if ok then
					local d = (pivot.Position - hrp.Position).Magnitude
					if not bestD or d < bestD then best, bestD = p, d end
				end
			end
		end
		if not best then say("No enabled GroupChest ClaimPrompt (already claimed?)", true) return end
		groupResult = nil
		fireproximityprompt(best)
		local t0 = os.clock()
		while alive and not groupResult and LP:GetAttribute("GroupChestClaimed") ~= true and os.clock() - t0 < CFG.PromptWait do task.wait(0.1) end
		if groupResult or LP:GetAttribute("GroupChestClaimed") == true then
			say("Group chest claimed" .. ((groupResult or 0) > 0 and (" +$" .. groupResult) or ""), true)
		else
			say(string.format("Group chest prompt fired (%dst away), no claim (not in the group, or too far)", math.floor(bestD)), true)
		end
	end
	local function voteNext()
		if not inLobby() then say("Voting is lobby-only", true) return end
		local hrp = freeRoot()
		if not hrp then say("Character not found", true) return end
		local opts = voteOptions()
		if #opts == 0 then say("No vote pads found in workspace.MapVote", true) return end
		voteCursor = voteCursor % #opts + 1
		local o = opts[voteCursor]
		hrp.CFrame = o.pad.CFrame * CFrame.new(0, o.pad.Size.Y / 2 + 3, 0)
		task.wait(1.2)
		local mine = LP:GetAttribute("MapVote")
		local desc = tostring(o.map) .. (o.mode and ("/" .. modeName(o.mode)) or "")
		if mine ~= nil and mine == o.index then
			say(string.format("Voted option %s (%s), MapVote attribute confirms", tostring(o.index), desc), true)
		else
			say(string.format("Stood on option %s (%s) but MapVote is %s, not counted (yet)", tostring(o.index), desc, tostring(mine)), true)
		end
	end
	local function claimObby()
		local now = workspace:GetServerTimeNow()
		local before = LP:GetAttribute("ObbyRewardReadyAt")
		if type(before) == "number" and before > now then
			say(string.format("Obby reward ready in %ds", math.ceil(before - now)), true)
			return false
		end
		local model = workspace:FindFirstChild(CFG.ObbyButton[1])
		local btn = model and model:FindFirstChild(CFG.ObbyButton[2])
		local hrp = getRoot()
		if not (btn and btn:IsA("BasePart") and hrp) then say("Obby button or character not found", true) return false end
		if not firetouchinterest then say("Executor lacks firetouchinterest", true) return false end
		local reward = model:GetAttribute("Reward") or CFG.ObbyRewardDefault
		firetouchinterest(hrp, btn, 0)
		task.wait(0.1)
		firetouchinterest(hrp, btn, 1)
		task.wait(1)
		local after = LP:GetAttribute("ObbyRewardReadyAt")
		if type(after) == "number" and type(before) == "number" then
			if after > before then
				say(string.format("Obby claimed (reward %s), next in %ds", tostring(reward), math.ceil(after - workspace:GetServerTimeNow())), true)
				return true
			end
			say("Obby touch sent but ObbyRewardReadyAt did not change (server likely rejected it)", true)
			return false
		end
		say("Obby touch sent, ObbyRewardReadyAt missing so I cannot verify it", true)
		return false
	end

	------------------------------------------------------------ auto claims
	local function tryClaim(key, due, send)
		if not due then attempts[key], gaveUp[key] = nil, nil return false end
		if (attempts[key] or 0) >= CFG.MaxAttempts then
			if not gaveUp[key] then
				gaveUp[key] = true
				say(key .. ": still claimable after " .. CFG.MaxAttempts .. " sends, pausing it (toggle to retry)")
			end
			return false
		end
		if sentAt[key] and os.clock() - sentAt[key] < CFG.ResendGuard then return false end
		sentAt[key] = os.clock()
		attempts[key] = (attempts[key] or 0) + 1
		send()
		return true
	end
	local function claimPass()
		if toggles.AutoDaily and R.Daily then
			tryClaim("daily", LP:GetAttribute("Daily_Ready") == true, function()
				R.Daily:FireServer("Claim")
				say("Daily claim sent (day " .. tostring(LP:GetAttribute("Daily_Day")) .. ")")
			end)
		end
		if toggles.AutoPlaytime and R.Quests and RQC then
			local joined = LP:GetAttribute("JoinTime")
			if type(joined) == "number" then
				local elapsed = workspace:GetServerTimeNow() - joined
				for i, v in ipairs(RQC.Playtime) do
					if not alive then return end
					if type(v) == "table" and type(v.minutes) == "number" then
						local due = not playtimeClaimed(i) and elapsed >= v.minutes * 60
						if tryClaim("pt" .. i, due, function()
							R.Quests:FireServer("ClaimPlaytime", i)
							say("Playtime reward " .. i .. " claim sent")
						end) then task.wait(0.4) end
					end
				end
			end
		end
		if toggles.AutoQuests and R.Quests and RQC then
			for _, q in ipairs(RQC.Quests) do
				if not alive then return end
				if type(q) == "table" and q.id ~= nil and type(q.goal) == "number" then
					local due = (LP:GetAttribute("Q_" .. q.id) or 0) >= q.goal and not LP:GetAttribute("QC_" .. q.id)
					if tryClaim("q" .. q.id, due, function()
						R.Quests:FireServer("ClaimQuest", q.id)
						say("Quest " .. q.id .. " claim sent")
					end) then task.wait(0.4) end
				end
			end
		end
		if toggles.AutoObby then
			local ready = LP:GetAttribute("ObbyRewardReadyAt")
			if type(ready) == "number" then tryClaim("obby", ready <= workspace:GetServerTimeNow(), claimObby) end
		end
		if toggles.AutoWheel and R.Wheel and not wheelBusy then
			local spins = wheelSpinsNow()
			if lastSpins and spins < lastSpins then attempts.wheel, gaveUp.wheel = nil, nil end
			lastSpins = spins
			tryClaim("wheel", spins > 0 and inLobby(), function()
				wheelBusy = true
				R.Wheel:FireServer("Spin")
				say("Wheel spin sent (spins before: " .. spins .. ")")
				task.delay(wheelTimeout(), function() wheelBusy = false end)
			end)
		end
	end

	------------------------------------------------------------ the tab
	local BB = CreateTab("🧟  Bite or Boom")

	BB:Section("Live")
	local hudItem = BB:_item(0)
	hudItem.AutomaticSize = Enum.AutomaticSize.Y
	hudLabel = new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Code, TextSize = 12, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Text = "Loading...", Parent = hudItem,
	}, {new("UIPadding", {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14)})})

	local function safe(fn)
		return function()
			local ok, e = pcall(fn)
			if not ok then say("Error: " .. tostring(e), true) end
		end
	end
	local function autoToggle(label, key)
		BB:Toggle({Name = label, Flag = "BB_" .. key, Callback = function(v) toggles[key] = v resetClaims() end})
	end

	BB:Section("Auto (uses the game's remotes)")
	autoToggle("Auto Daily Reward (remote)", "AutoDaily")
	autoToggle("Auto Playtime Rewards (remote)", "AutoPlaytime")
	autoToggle("Auto Quest Rewards (remote)", "AutoQuests")
	autoToggle("Auto Wheel Spin (remote, lobby)", "AutoWheel")
	autoToggle("Auto Revive (uses a saved credit)", "AutoRevive")
	autoToggle("Auto Obby Reward (unverified)", "AutoObby")
	autoToggle("Alerts (role / events / own fuse)", "Alerts")

	BB:Section("ESP")
	BB:Toggle({Name = "ESP (role / hp / fuse / bites / dist)", Flag = "BB_ESP", Callback = function(v)
		espOn = v
		if not v then for plr in pairs(esp) do clearEsp(plr) end end
	end})
	BB:Choice({Name = "ESP Filter", Options = FILTERS, Default = "All", Flag = "BB_ESPFilter",
		Callback = function(v) espFilter = table.find(FILTERS, v) or 1 end})

	BB:Section("Actions")
	BB:Button("Toggle AFK flag (lobby only)", safe(toggleAfk))
	BB:Button("Quit training", safe(quitTraining))
	BB:Button("Equip next owned skin", safe(function() cycleEquip("Skins", "OwnedSkins", "EquippedSkin", "skin") end))
	BB:Button("Equip next owned kill effect", safe(function() cycleEquip("KillFx", "OwnedKillFx", "EquippedKillFx", "kill effect") end))
	BB:Button("Claim group skin(s) (unverified)", safe(claimGroupSkins))
	BB:Button("Open nearest skin crate (spends cash)", safe(openCrate))
	BB:Button("Claim group chest (unverified)", safe(claimGroupChest))
	BB:Button("Vote next map option (lobby, unverified)", safe(voteNext))
	BB:Button("Claim Obby reward now (unverified)", safe(claimObby))

	BB:Section("Info (prints to F9)")
	BB:Button("Print crate odds + what you miss", safe(printOdds))
	BB:Button("Print wheel segments + chances", safe(printWheel))
	BB:Button("Print leaderboards", safe(printLeaderboards))

	BB:Section("Game settings")
	BB:Button("Toggle hitbox display", safe(function() toggleSetting("Set_Hitbox", function(cur) return cur ~= true end) end))
	BB:Button("Toggle night mode", safe(function() toggleSetting("Set_Night", function(cur) return cur ~= true end) end))
	BB:Button("Toggle screen shake", safe(function() toggleSetting("Set_Shake", function(cur) return cur == false end) end))
	BB:Button("Mute / restore music", safe(function() toggleVolume("Set_Music") end))
	BB:Button("Mute / restore SFX", safe(function() toggleVolume("Set_SFX") end))

	BB:Section("Round products (in a round only)")
	for _, key in ipairs(CFG.ProductKeys) do
		BB:Button("Use " .. key, safe(function() useProduct(key) end))
	end

	------------------------------------------------------------ start
	for key, name in pairs(CFG.Remotes) do task.spawn(loadRemote, key, name) end
	task.spawn(loadConfigs)
	task.spawn(function()
		while alive do
			local ok, err = pcall(claimPass)
			if not ok then warn("[VX] claim loop: " .. tostring(err)) end
			task.wait(CFG.LoopSeconds)
		end
	end)
	task.spawn(function()
		while alive do
			pcall(updateHud)
			task.wait(0.5)
		end
	end)
	task.spawn(function()
		while alive do
			if espOn then pcall(updateEsp) end
			task.wait(0.2)
		end
	end)
	task.spawn(function()
		local ri = RS:WaitForChild("RoundInfo", 15)
		local ph = ri and ri:WaitForChild("Phase", 15)
		if ph and alive then track(ph.Changed:Connect(function(v) alert("Phase: " .. tostring(v)) end)) end
	end)
end, function(e)
	warn("[VitalX] Bite or Boom tab failed: " .. tostring(e))
end)

local Settings = CreateTab("⚙  Settings")

local autoRejoin = false

local function rejoin()
	TeleportService:Teleport(game.PlaceId, LocalPlayer)
end

local function serverHop()
	local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if not ok then
		Notify("Couldn't get the server list", 4)
		return
	end
	local servers = {}
	for _, s in ipairs(HttpService:JSONDecode(body).data or {}) do
		if s.id ~= game.JobId and s.playing < s.maxPlayers then table.insert(servers, s.id) end
	end
	if #servers == 0 then
		Notify("No other servers to hop to", 4)
		return false
	end
	TeleportService:TeleportToPlaceInstance(game.PlaceId, servers[math.random(#servers)], LocalPlayer)
end

track(GuiService.ErrorMessageChanged:Connect(function(msg)
	if autoRejoin and msg ~= "" then
		task.wait(2)
		rejoin()
	end
end))

Settings:Section("Server")
Settings:Toggle({Name = "Auto Rejoin If Kicked", Flag = "AutoRejoin", Callback = function(v) autoRejoin = v end})
Settings:Button("Rejoin", rejoin)
Settings:Button("Server Hop", serverHop)

-- Auto Server Hop: moves you to a different server every X seconds
local autoHop = false
local HOP_MIN_SECONDS = 15 -- lower than this and Roblox starts refusing the teleports / server list
local hopSeconds = 1800
local hopStart = os.clock()

Settings:Toggle({Name = "Auto Server Hop", Flag = "AutoHop", Callback = function(v)
	autoHop = v
	hopStart = os.clock()
end})

local hopInput
hopInput = Settings:Input({
	Name = "Hop Every (seconds)", Placeholder = "e.g. 300", Default = "1800", Flag = "HopSeconds",
	Callback = function(t)
		local n = tonumber(t)
		if n and n >= HOP_MIN_SECONDS then
			hopSeconds = n
			hopStart = os.clock() -- restart the timer with the new time
		elseif hopInput then
			if n then Notify("Minimum is " .. HOP_MIN_SECONDS .. " seconds", 3) end
			hopInput.Set(tostring(hopSeconds)) -- put the last good value back
		end
	end,
})

task.spawn(function()
	local warned = false
	while alive do
		task.wait(1)
		if autoHop then
			local left = hopSeconds - (os.clock() - hopStart)
			if left <= 10 and not warned then
				Notify("Hopping to a new server in 10 seconds", 5)
				warned = true
			end
			if left <= 0 then
				warned = false
				hopStart = os.clock()
				serverHop()
			end
		else
			warned = false
		end
	end
end)

Settings:Section("Configs")

local SLOTS = {"Slot 1", "Slot 2", "Slot 3"}
local currentSlot = "Slot 1"
local slotChoice

local function slotPath(slot)
	return PROFILE_DIR .. "/" .. slot:gsub(" ", "") .. ".json" -- VitalX/profiles/Slot1.json
end

-- Saved slots get a ✓ on their button
local function refreshSlots()
	for _, s in ipairs(SLOTS) do
		local saved = canFiles and isfile(slotPath(s))
		slotChoice.SetText(s, saved and (s .. " ✓") or s)
	end
end

slotChoice = Settings:Choice({
	Name = "Config Slot", Options = SLOTS, Default = "Slot 1", Flag = "ConfigSlot",
	Callback = function(v) currentSlot = v end,
})
refreshSlots()

Settings:Button("Save to Selected Slot", function()
	if not canFiles then Notify("Your executor can't save files", 3) return end
	writeJSON(slotPath(currentSlot), collectFlags())
	refreshSlots()
	Notify("Saved your settings to " .. currentSlot, 3)
end)

local function loadSlot(slot)
	local data = readJSON(slotPath(slot))
	if not data then Notify(slot .. " is empty", 3) return end
	data.ConfigSlot = nil -- keep the slot you picked selected
	applyFlags(data)
	Notify("Loaded " .. slot, 3)
	task.wait(0.3) -- let the loaded settings finish applying
	if spinOnExecute and not autoSpin then
		Notify("Using all your spins...", 3)
		spinToggle.Set(true)
	end
end

Settings:Button("Load Selected Slot", function() loadSlot(currentSlot) end)

-- Auto Load: remembered in its own file (not inside a slot), loaded every execute
local AUTOLOAD_FILE = FOLDER .. "/autoload.json"
local savedAuto = readJSON(AUTOLOAD_FILE)
local autoLoadSlot = (savedAuto and table.find(SLOTS, savedAuto.slot)) and savedAuto.slot or "Off"

Settings:Choice({
	Name = "Auto Load Slot", Options = {"Off", "Slot 1", "Slot 2", "Slot 3"}, Default = autoLoadSlot,
	Callback = function(v)
		autoLoadSlot = v
		if canFiles then writeJSON(AUTOLOAD_FILE, {slot = v}) end
		Notify(v == "Off" and "Auto load is off" or (v .. " will load every time you execute"), 3)
	end,
})

Settings:Button("Clear Selected Slot", function()
	if canFiles and delfile and isfile(slotPath(currentSlot)) then
		delfile(slotPath(currentSlot))
		refreshSlots()
		Notify("Cleared " .. currentSlot, 3)
	else
		Notify(currentSlot .. " is already empty", 3)
	end
end)

Settings:Section("Menu")

Settings:Keybind({
	Name = "Menu Toggle Key", Default = Enum.KeyCode.LeftAlt, Flag = "MenuKey",
	Callback = function(kc)
		TOGGLE_KEY = kc
		HintLabel.Text = kc.Name .. " to hide"
	end,
})

-- on by default on phones/tablets
Settings:Toggle({
	Name = "Show Menu Button (mobile)", Flag = "MenuButton", Default = UserInputService.TouchEnabled,
	Callback = function(v) MenuButton.Visible = v end,
})

Settings:Section("Theme")

-- Default 255 = the original purple
Settings:Slider({
	Name = "Theme Color", Min = 0, Max = 360, Increment = 1, Default = 255, Flag = "ThemeHue",
	Callback = function(hue) setAccent(Color3.fromHSV(hue / 360, 0.65, 1)) end,
})

Settings:Section("Anti AFK")

-- Anti AFK: Roblox kicks you after 20 minutes idle. When it fires the "Idled" warning,
-- this sends a fake input so the timer resets.
local antiAfk = false
local VirtualUser do
	local ok, svc = pcall(function() return game:GetService("VirtualUser") end)
	VirtualUser = ok and svc or nil
end

track(LocalPlayer.Idled:Connect(function()
	if not antiAfk then return end
	if VirtualUser then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	else
		local hum = getHumanoid()
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end -- fallback: jump
	end
end))

Settings:Toggle({Name = "Anti AFK", Flag = "AntiAFK", Callback = function(v) antiAfk = v end})

Settings:Section("Other")
Settings:Button("Destroy UI", Unload)

---------------------------------------------------------------- Start
-- Every execute starts on default settings, unless an Auto Load Slot is picked in Settings.
configLoaded = true

Notify("Loaded! Press " .. TOGGLE_KEY.Name .. " to hide/show.", 5)

if autoLoadSlot ~= "Off" then
	task.spawn(loadSlot, autoLoadSlot)
end
