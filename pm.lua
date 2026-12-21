local Players, Workspace, UserInputService, Lighting, RunService, VERSION, LP, PlayerGui
local alive, gui, adornFolder, track, onCleanup, loop, rgb, C
local CONFIG, CODES, SETTINGS, SMILER_NEAR_RANGE, CATS, CAT_ORDER, VISIBLE, RULES
local CONTAINER_NAMES, matches, nameFlags, NO_FLAGS, chainCache
do
Players = game:GetService("Players")
Workspace = game:GetService("Workspace")
UserInputService = game:GetService("UserInputService")
Lighting = game:GetService("Lighting")
RunService = game:GetService("RunService")

VERSION = "v0.14.0"
LP = Players.LocalPlayer
PlayerGui = LP:WaitForChild("PlayerGui")
local env = getgenv and getgenv() or _G

if env.PM606_Cleanup then pcall(env.PM606_Cleanup) end

alive = true
local connections, cleanups = {}, {}
gui, adornFolder

function track(conn)
	connections[#connections + 1] = conn
	return conn
end

function onCleanup(fn)
	cleanups[#cleanups + 1] = fn
end

env.PM606_Cleanup = function()
	alive = false
	for _, conn in ipairs(connections) do pcall(conn.Disconnect, conn) end
	for _, fn in ipairs(cleanups) do pcall(fn) end
	table.clear(connections)
	table.clear(cleanups)
	if gui then gui:Destroy() end
	if adornFolder then adornFolder:Destroy() end
	env.PM606_Cleanup = nil
end

function loop(interval, step)
	task.spawn(function()
		local lastError
		while alive do
			local ok, err = pcall(step)
			if not ok and tostring(err) ~= lastError then
				lastError = tostring(err)
				warn("[PM606] loop error: " .. lastError)
			end
			task.wait(interval)
		end
	end)
end

rgb = Color3.fromRGB
C = {
	accent = rgb(64, 214, 138), accentDim = rgb(45, 160, 100),
	bgTop = rgb(24, 27, 35), bgBottom = rgb(13, 14, 19),
	soft = rgb(28, 32, 42), row = rgb(38, 42, 54), chipOff = rgb(48, 52, 64),
	dim = rgb(130, 138, 158), muted = rgb(88, 96, 116), bright = rgb(236, 244, 240),
	knobOff = rgb(150, 158, 172), knobOn = rgb(230, 255, 240),
	error = rgb(232, 100, 100), warn = rgb(210, 195, 120), divider = rgb(42, 46, 58),
	white = Color3.new(1, 1, 1),
}

CONFIG = {
	ExitPatterns = {
		{"^exit$", 130}, {"exitdoor", 120}, {"ladder", 110}, {"^exit", 100}, {"finish", 85},
		{"escape", 75}, {"portal", 55}, {"goal", 45}, {"^end$", 40},
	},
	ManualExit = nil,
}
CODES = {"26987", "18354"}
SETTINGS = {
	autoInteract = false, autoHaste = false, autoHeal = false,
	healThreshold = 50, fakeWallXray = false, thirdPerson = false,
}

SMILER_NEAR_RANGE = 60

CATS = {
	exit = {color = rgb(60, 255, 205), title = "EXIT"},
	door = {color = rgb(80, 190, 255), title = "DOOR"},
	wall = {color = rgb(235, 110, 255), title = "FAKE"},
	button = {color = rgb(255, 210, 60), title = "BUTTON"},
	keypad = {color = rgb(190, 130, 255), title = "KEYPAD"},
	lever = {color = rgb(255, 140, 70), title = "LEVER"},
	code = {color = rgb(175, 205, 255), title = "CODE"},
	prompt = {color = rgb(255, 120, 190), title = "USE"},
	smiler = {color = rgb(255, 85, 120), title = "SMILER"},
}
CAT_ORDER = {"exit", "door", "wall", "button", "keypad", "lever", "code", "prompt", "smiler"}
VISIBLE = {}
for key in pairs(CATS) do VISIBLE[key] = true end

RULES = {
	smiler = {"smiler", "smiling", "smile", "winner", "lord", "boss", "hostile", "nightmare", "demon", "entity", "monster", "ghoul", "mimic", "enemy", "killer", "chaser", "stalker", "frowner", "runner"},
	exit = {"exit", "ladder", "finish", "escape", "portal", "goal", "^end$"},
	wall = {"inverted", "fake", "nocollide", "noclip", "hidden", "ghost", "wall", "frown", "mirror"},
	keypad = {"keypad", "pinpad", "numpad", "numberpad", "keypanel"},
	lever = {"lever", "switch", "valve", "crank", "pull"},
	button = {"button", "btn", "press", "push", "click", "activate", "trigger", "pad", "plate", "buzzer", "bell", "toggle"},
	door = {"door", "gate", "hatch", "shutter", "barrier", "vent"},
	prompt = {"prompt", "interact", "use", "vending"},
	xray = {"fake", "inverted", "ghost", "nocollide", "noclip", "hidden", "frown", "mirror", "secret", "passage"},
	wallWord = {"wall"},
}
CONTAINER_NAMES = {
	buttons = true, levers = true, doors = true, keypads = true, exits = true,
	prompts = true, switches = true, controls = true, triggers = true, interactables = true,
}

function matches(rules, name)
	for _, pattern in ipairs(rules) do
		if name:find(pattern) then return true end
	end
	return false
end

local nameCache = {}
function nameFlags(lowerName)
	local flags = nameCache[lowerName]
	if flags then return flags end
	flags = {}
	for key, rules in pairs(RULES) do flags[key] = matches(rules, lowerName) end
	nameCache[lowerName] = flags
	return flags
end

NO_FLAGS = {}
chainCache = setmetatable({}, {__mode = "k"})
end
local classify, isFakeWallPart, getSmilerAncestorModel, getExitAncestor, primaryPart, getExitPartFromModel, create, round
local text, button, uiParent, parentName, PANEL_W, PANEL_H, PAGE_H, TAP_THRESHOLD
local panel
do
local function chainFlags(inst)
	if not inst or inst == Workspace then return NO_FLAGS end
	local cached = chainCache[inst]
	if cached then return cached end
	local own, above = nameFlags(inst.Name:lower()), chainFlags(inst.Parent)
	local merged = {}
	for key in pairs(RULES) do merged[key] = own[key] or above[key] end
	chainCache[inst] = merged
	return merged
end

local function isContainerModel(obj)
	return (obj:IsA("Model") or obj:IsA("Folder")) and CONTAINER_NAMES[obj.Name:lower()] == true
end

function classify(part)
	if part:IsA("Model") and isContainerModel(part) then return nil end
	local own, above = nameFlags(part.Name:lower()), chainFlags(part.Parent)
	local lowered = part.Name:lower()
	local isPart = part:IsA("BasePart")
	local hasClick = part:FindFirstChildOfClass("ClickDetector") ~= nil
	local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
	local nonSolid = isPart and not part.CanCollide

	if own.smiler or above.smiler then return "smiler" end
	if own.keypad or above.keypad then return "keypad" end
	if own.lever then return "lever" end
	if own.button then return "button" end
	if own.exit then return "exit" end
	if own.door then return "door" end
	if lowered:find("code") or lowered:find("digit") then return "code" end
	if own.prompt then return "prompt" end
	if nonSolid and own.wall then return "wall" end

	if hasClick or hasPrompt then
		if above.lever then return "lever" end
		if above.button then return "button" end
		if above.door then
			if hasClick and isPart and part.Size.Magnitude < 8 then return "button" end
			return "door"
		end
		return hasPrompt and "prompt" or "button"
	end

	if nonSolid and above.wall then return "wall" end
	if above.lever then return "lever" end
	if above.button then return "button" end
	if above.door then return "door" end
	if above.exit then return "exit" end
	if above.prompt then return "prompt" end
	return nil
end

function isFakeWallPart(part)
	local own, above = nameFlags(part.Name:lower()), chainFlags(part.Parent)
	if own.xray or above.xray then return true end
	return not part.CanCollide and (own.wallWord or above.wallWord) == true
end

local function findAncestor(part, levels, test)
	local anc = part.Parent
	for _ = 1, levels do
		if not anc or anc == Workspace then return nil end
		if test(anc) then return anc end
		anc = anc.Parent
	end
	return nil
end

function getSmilerAncestorModel(part)
	return findAncestor(part, 6, function(a) return a:IsA("Model") and nameFlags(a.Name:lower()).smiler end)
end

function getExitAncestor(part)
	return findAncestor(part, 8, function(a)
		return (a:IsA("Model") or a:IsA("Folder")) and not isContainerModel(a) and nameFlags(a.Name:lower()).exit
	end)
end

function primaryPart(model)
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

function getExitPartFromModel(model)
	for _, name in ipairs({"Ladder", "Bottom", "Exit", "Tele", "Destination", "Part"}) do
		local candidate = model:FindFirstChild(name, true)
		if candidate and candidate:IsA("BasePart") then return candidate end
	end
	return primaryPart(model)
end

local function merge(base, extra)
	for key, value in pairs(extra) do base[key] = value end
	return base
end

function create(class, props, parent)
	local inst = Instance.new(class)
	for key, value in pairs(props) do inst[key] = value end
	inst.Parent = parent
	return inst
end

function round(inst, radius)
	return create("UICorner", {CornerRadius = radius and UDim.new(0, radius) or UDim.new(1, 0)}, inst)
end

function text(parent, props)
	return create("TextLabel", merge({
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.dim,
	}, props), parent)
end

function button(parent, props)
	return create("TextButton", merge({
		BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold,
		TextSize = 12, TextColor3 = C.bright, Text = "",
	}, props), parent)
end

local function getExecutorName()
	if not identifyexecutor then return "" end
	local ok, name = pcall(identifyexecutor)
	return ok and name and tostring(name):lower() or ""
end
local EXEC_NAME = getExecutorName()
local IS_ARCEUS = EXEC_NAME:find("arceus") ~= nil
print("[PM606] Executor: " .. (EXEC_NAME ~= "" and EXEC_NAME or "unknown") .. (IS_ARCEUS and " (Arceus X)" or ""))

local okCG, CoreGui = pcall(game.GetService, game, "CoreGui")
if not okCG then CoreGui = nil end

local function getHui()
	if not gethui then return nil end
	local ok, hui = pcall(gethui)
	return ok and hui or nil
end

local function canParentTo(parent)
	return pcall(function()
		local probe = Instance.new("Folder")
		probe.Parent = parent
		probe:Destroy()
	end)
end

local function candidateParents()
	local list = {}
	for _, parent in ipairs({CoreGui or false, getHui() or false, PlayerGui}) do
		if parent then list[#list + 1] = parent end
	end
	return list
end

local function resolveUiParent()
	for _, parent in ipairs(candidateParents()) do
		if parent == PlayerGui or canParentTo(parent) then return parent end
	end
	return PlayerGui
end

for _, parent in ipairs(candidateParents()) do
	pcall(function()
		for _, child in ipairs(parent:GetChildren()) do
			if child.Name == "PM606_Hub" or child.Name == "PM606_Adorn" then child:Destroy() end
		end
	end)
end

uiParent = resolveUiParent()
parentName = uiParent == CoreGui and "CoreGui" or uiParent == PlayerGui and "PlayerGui" or "gethui"
print("[PM606] Using parent: " .. parentName)

PANEL_W, PANEL_H, PAGE_H = 340, 460, 700
TAP_THRESHOLD = 6

gui = create("ScreenGui", {
	Name = "PM606_Hub", ResetOnSpawn = false, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
}, uiParent)
if not IS_ARCEUS then
	pcall(function()
		if syn and syn.protect_gui then syn.protect_gui(gui)
		elseif protect_gui then protect_gui(gui) end
	end)
end
adornFolder = create("Folder", {Name = "PM606_Adorn"}, uiParent)

panel = create("Frame", {
	Name = "MainPanel", Position = UDim2.fromOffset(20, 60), Size = UDim2.fromOffset(PANEL_W, PANEL_H),
	BackgroundColor3 = C.bgTop, BorderSizePixel = 0,
}, gui)
end
local fab, say, clampPanel, clampFabPos, lastViewport, placedPanel, resizeUI, drag
local header, closeButton, tabs, pages, selectTab, resetButton
do
round(panel, 16)
create("UIGradient", {Color = ColorSequence.new(C.bgTop, C.bgBottom), Rotation = 90}, panel)
create("UIStroke", {Color = C.accent, Thickness = 1.2, Transparency = 0.65}, panel)

fab = button(gui, {
	Name = "Fab", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -100),
	Size = UDim2.fromOffset(52, 52), BackgroundColor3 = C.accentDim, TextSize = 14,
	TextColor3 = C.knobOn, Text = "PM", ZIndex = 50, Visible = false,
})
round(fab)

local status, statusDot
function say(message, color)
	if status then
		status.Text = message
		status.TextColor3 = color or C.dim
		statusDot.BackgroundColor3 = color or C.accent
	end
	print("[Hub] " .. message)
end

local function getViewport()
	local cam = Workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(800, 400)
end

function clampPanel()
	local vp, size, pos = getViewport(), panel.Size, panel.Position
	local x = math.clamp(pos.X.Offset, 8, math.max(8, vp.X - size.X.Offset - 8))
	local y = math.clamp(pos.Y.Offset, 8, math.max(8, vp.Y - size.Y.Offset - 8))
	panel.Position = UDim2.fromOffset(x, y)
end

function clampFabPos()
	local vp, pos = getViewport(), fab.Position
	local size = fab.Size.X.Offset
	local x = math.clamp(pos.X.Scale * vp.X + pos.X.Offset, size + 8, math.max(size + 8, vp.X - 8))
	local y = math.clamp(pos.Y.Scale * vp.Y + pos.Y.Offset, size + 8, math.max(size + 8, vp.Y - 8))
	fab.Position = UDim2.fromOffset(x, y)
end

lastViewport, placedPanel = Vector2.zero, false
function resizeUI()
	local vp = getViewport()
	if vp == lastViewport then return end
	lastViewport = vp
	local w, h = math.max(280, math.min(PANEL_W, vp.X - 16)), math.max(300, math.min(PANEL_H, vp.Y - 16))
	panel.Size = UDim2.fromOffset(w, h)
	if not placedPanel then
		placedPanel = true
		panel.Position = UDim2.fromOffset(math.floor((vp.X - w) / 2), math.max(8, math.min(60, math.floor((vp.Y - h) / 2))))
	end
	clampPanel()
	clampFabPos()
end

function drag(frame, handle, onTap, onRelease, clampFn)
	track(handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
		local startPoint, startPos = input.Position, frame.Position
		local moved = false
		local moveConn, endConn

		local function finish()
			moveConn:Disconnect()
			endConn:Disconnect()
			if moved then
				if onRelease then onRelease() end
			elseif onTap then
				onTap()
			end
		end

		moveConn = UserInputService.InputChanged:Connect(function(move)
			local ownTouch = kind == Enum.UserInputType.Touch and move == input
			local mouseMove = kind == Enum.UserInputType.MouseButton1 and move.UserInputType == Enum.UserInputType.MouseMovement
			if not (ownTouch or mouseMove) then return end
			local delta = move.Position - startPoint
			if delta.Magnitude > TAP_THRESHOLD then moved = true end
			if not moved then return end
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			if clampFn then clampFn() end
		end)
		endConn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then finish() end
		end)
	end))
end

header = create("Frame", {Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1}, panel)
round(create("Frame", {
	Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(12, 12),
	BackgroundColor3 = C.accent, BackgroundTransparency = 0.7, BorderSizePixel = 0,
}, header))
round(create("Frame", {
	Position = UDim2.fromOffset(19, 19), Size = UDim2.fromOffset(6, 6),
	BackgroundColor3 = C.accent, BorderSizePixel = 0,
}, header))
text(header, {
	Position = UDim2.fromOffset(38, 9), Size = UDim2.new(1, -100, 0, 26), Font = Enum.Font.GothamBold,
	TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.bright, Text = "PM 6:06",
})
text(header, {
	Position = UDim2.fromOffset(108, 14), Size = UDim2.fromOffset(50, 16),
	TextSize = 10, TextColor3 = C.muted, Text = VERSION,
})
closeButton = button(header, {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = C.soft, TextSize = 16, TextColor3 = C.dim, Text = "×",
})
round(closeButton, 8)

local TAB_NAMES = {"MAIN", "VIS", "AUTO", "LEVEL", "TOOLS"}
local strip = create("Frame", {
	Position = UDim2.fromOffset(12, 48), Size = UDim2.new(1, -24, 0, 30), BackgroundColor3 = C.soft, BorderSizePixel = 0,
}, panel)
round(strip, 9)
local tabPill = create("Frame", {
	Size = UDim2.new(1 / #TAB_NAMES, -4, 1, -6), Position = UDim2.new(0, 3, 0, 3),
	BackgroundColor3 = C.accent, BorderSizePixel = 0,
}, strip)
round(tabPill, 7)

local content = create("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 1, -124), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = C.accentDim,
	ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(0, 0, 0, PAGE_H),
}, panel)

tabs, pages = {}, {}
function selectTab(index)
	for i, tab in ipairs(tabs) do
		tab.TextColor3 = i == index and rgb(10, 30, 22) or C.dim
		pages[i].Visible = i == index
	end
	tabPill.Position = UDim2.new((index - 1) / #TAB_NAMES, 3, 0, 3)
	content.CanvasPosition = Vector2.zero
end

for i, name in ipairs(TAB_NAMES) do
	tabs[i] = button(strip, {
		Position = UDim2.new((i - 1) / #TAB_NAMES, 0, 0, 0), Size = UDim2.new(1 / #TAB_NAMES, 0, 1, 0),
		BackgroundTransparency = 1, TextSize = 10, TextColor3 = C.dim, Text = name, ZIndex = 2,
	})
	pages[i] = create("Frame", {Size = UDim2.new(1, 0, 0, PAGE_H), BackgroundTransparency = 1, Visible = false}, content)
	track(tabs[i].Activated:Connect(function() selectTab(i) end))
end

create("Frame", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -36), Size = UDim2.new(1, -28, 0, 1),
	BackgroundColor3 = C.divider, BorderSizePixel = 0,
}, panel)
statusDot = create("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 1, -18), Size = UDim2.fromOffset(8, 8),
	BackgroundColor3 = C.accent, BorderSizePixel = 0,
}, panel)
round(statusDot)
status = text(panel, {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 30, 1, -18), Size = UDim2.new(1, -74, 0, 18),
	TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "ready",
})
resetButton = button(panel, {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 1, -18), Size = UDim2.fromOffset(38, 24),
	BackgroundColor3 = C.soft, TextSize = 10, TextColor3 = C.dim, Text = "RST",
})
end
local panelOpen, lastToggle, setPanelOpen, togglePanel, busy, getRoot, getHum, click
local activatePrompt, streamAround, snapTo, Index, switches, filterSwitches, ESP, refreshCount
local untag, clearESP, espScan, refreshLabels
do
round(resetButton, 7)

panelOpen, lastToggle = true, 0
function setPanelOpen(open)
	panelOpen = open
	panel.Visible = open
	fab.Visible = not open
	if open then clampPanel() else clampFabPos() end
end

function togglePanel()
	local now = os.clock()
	if now - lastToggle < 0.2 then return end
	lastToggle = now
	setPanelOpen(not panelOpen)
end

busy = false
function getRoot()
	local char = LP.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

function getHum()
	local char = LP.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

function click(detector)
	if fireclickdetector then fireclickdetector(detector, 0) end
end

function activatePrompt(prompt)
	if fireproximityprompt then
		fireproximityprompt(prompt)
		return
	end
	prompt:InputHoldBegin()
	task.wait((prompt.HoldDuration or 0) + 0.08)
	prompt:InputHoldEnd()
end

function streamAround(position)
	pcall(function() Workspace:RequestStreamAroundAsync(position) end)
end

function snapTo(cf)
	local root = getRoot()
	if not root then return false end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = cf
	task.wait(0.1)
	root.CFrame = cf
	return true
end

Index = {
	entries = {}, smilers = {}, keypads = {}, fakeWalls = {}, doors = {},
	detectors = {}, prompts = {}, humanoids = {}, hitboxes = {}, started = false, ready = false,
}
local INDEX_SETS = {"entries", "smilers", "keypads", "fakeWalls", "doors", "detectors", "prompts", "humanoids", "hitboxes"}

local function register(target, cat)
	if target and not Index.entries[target] then Index.entries[target] = cat end
end

local function inspect(obj)
	if not obj.Parent then return end
	local char = LP.Character
	if char and obj:IsDescendantOf(char) then return end

	if obj:IsA("BasePart") then
		local lowered = obj.Name:lower()
		if lowered:find("door") then Index.doors[obj] = true end
		if lowered:find("hitbox") or lowered:find("hurtbox") then Index.hitboxes[obj] = true end
		if nameFlags(lowered).keypad then Index.keypads[obj] = true end
		if nameFlags(lowered).smiler then Index.smilers[obj] = true end
		if isFakeWallPart(obj) then Index.fakeWalls[obj] = true end
		if obj.Size.Magnitude > 0.2 then
			register(obj, classify(obj)
				or (obj:FindFirstChildOfClass("ProximityPrompt") and "prompt")
				or (obj:FindFirstChildOfClass("ClickDetector") and "button")
				or nil)
		end
	elseif obj:IsA("Humanoid") then
		Index.humanoids[obj] = true
	elseif obj:IsA("Model") then
		if nameFlags(obj.Name:lower()).smiler then
			local part = primaryPart(obj)
			if part then Index.smilers[part] = true end
		end
		local cat = classify(obj)
		if cat then register((cat == "exit" and getExitPartFromModel(obj)) or primaryPart(obj), cat) end
	elseif obj:IsA("ClickDetector") or obj:IsA("ProximityPrompt") then
		local isPrompt = obj:IsA("ProximityPrompt")
		local parent = obj.Parent
		local target = parent:IsA("BasePart") and parent or parent:IsA("Model") and primaryPart(parent) or nil
		if parent:IsA("BasePart") then
			Index[isPrompt and "prompts" or "detectors"][obj] = true
		end
		register(target, target and (classify(parent) or (isPrompt and "prompt" or "button")) or nil)
	elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
		if obj.Text:match("^%d$") then
			local anc, depth = obj.Parent, 0
			while anc and anc ~= Workspace and depth < 4 and not anc:IsA("BasePart") do
				anc, depth = anc.Parent, depth + 1
			end
			if anc and anc:IsA("BasePart") then register(anc, classify(anc) or "code") end
		end
	end
end

local inspectFailures = 0
local function safeInspect(obj)
	local ok, err = pcall(inspect, obj)
	if ok then return end
	inspectFailures = inspectFailures + 1
	if inspectFailures <= 3 then warn("[PM606] index failed on " .. obj.Name .. ": " .. tostring(err)) end
end

local function forget(obj)
	for _, setName in ipairs(INDEX_SETS) do Index[setName][obj] = nil end
end

function Index.ensure()
	if Index.started then return end
	Index.started = true
	track(Workspace.DescendantAdded:Connect(function(obj) task.defer(safeInspect, obj) end))
	track(Workspace.DescendantRemoving:Connect(forget))
	task.spawn(function()
		for i, obj in ipairs(Workspace:GetDescendants()) do
			if not alive then return end
			safeInspect(obj)
			if i % 600 == 0 then task.wait() end
		end
		Index.ready = true
	end)
end

function Index.waitReady(timeout)
	Index.ensure()
	local deadline = os.clock() + timeout
	while not Index.ready and os.clock() < deadline do task.wait(0.1) end
	return Index.ready
end

switches, filterSwitches = {}, {}

ESP = {
	on = false, tagged = {}, rejected = setmetatable({}, {__mode = "k"}), groups = {},
	byCat = {}, count = 0, limit = 600, perScan = 300, maxDist = 2500,
}
local DEDUP_RADIUS = {exit = 6, keypad = 8, button = 3.5, lever = 3.5, door = 4, prompt = 3.5, code = 2, smiler = 5}
local EXIT_FRIENDLY = {exit = true, button = true, lever = true, keypad = true}
local HIGHLIGHT_BUDGET = 28

function refreshCount()
	local switch = switches.esp
	if switch then switch.label.Text = ESP.on and ("ESP   (" .. ESP.count .. ")") or "ESP" end
end

local function nearTagged(part, cat, radius)
	local set = ESP.byCat[cat]
	if not radius or not set then return false end
	local pos = part.Position
	for other in pairs(set) do
		if (other.Position - pos).Magnitude < radius then return true end
	end
	return false
end

local function isGenericPromptName(name)
	return name == "part" or name:find("interact") ~= nil or name:find("prompt") ~= nil or name:find("use") ~= nil
end

local function checkPlacement(part, cat)
	if cat == "prompt" and isGenericPromptName(part.Name:lower()) and nearTagged(part, "exit", 6) then return false end
	local exitGroup = getExitAncestor(part)
	if exitGroup and not EXIT_FRIENDLY[cat] then return false end

	local group
	if cat == "smiler" then
		group = getSmilerAncestorModel(part)
		if group then
			if ESP.groups[group] then return false end
		elseif nearTagged(part, "smiler", DEDUP_RADIUS.smiler) then
			return false
		end
	elseif cat == "exit" then
		group = exitGroup
		if group then
			if ESP.groups[group] then return false end
		elseif nearTagged(part, "exit", DEDUP_RADIUS.exit) then
			return false
		end
	elseif nearTagged(part, cat, DEDUP_RADIUS[cat]) then
		return false
	end
	return true, group
end

function untag(part)
	local entry = ESP.tagged[part]
	if not entry then return end
	ESP.tagged[part] = nil
	ESP.byCat[entry.cat][part] = nil
	if entry.group then ESP.groups[entry.group] = nil end
	ESP.count = ESP.count - 1
	entry.conn:Disconnect()
	entry.hl:Destroy()
	entry.bill:Destroy()
end

function clearESP()
	for part in pairs(ESP.tagged) do untag(part) end
	table.clear(ESP.rejected)
	table.clear(ESP.groups)
	ESP.count = 0
end

local function tagPart(part, cat)
	local allowed, group = checkPlacement(part, cat)
	if not allowed then return false end
	local color, title = CATS[cat].color, CATS[cat].title

	local hl = create("Highlight", {
		Adornee = part, FillColor = color, OutlineColor = color, FillTransparency = 0.8,
		OutlineTransparency = 0.1, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Enabled = false,
	}, adornFolder)
	local bill = create("BillboardGui", {
		Adornee = part, Size = UDim2.fromOffset(140, 32), AlwaysOnTop = true, MaxDistance = 900,
		StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + 1.8, 0),
	}, adornFolder)
	text(bill, {
		Size = UDim2.new(1, 0, 0, 16), Font = Enum.Font.GothamBold, TextSize = 12,
		TextColor3 = color, TextStrokeTransparency = 0.15, Text = title,
	})
	local distLabel = text(bill, {
		Position = UDim2.fromOffset(0, 15), Size = UDim2.new(1, 0, 0, 14),
		TextColor3 = color:Lerp(C.white, 0.4), TextStrokeTransparency = 0.25, Text = "0 studs",
	})

	ESP.tagged[part] = {
		cat = cat, hl = hl, bill = bill, dist = distLabel, group = group,
		conn = part.Destroying:Connect(function() untag(part) end),
	}
	ESP.byCat[cat] = ESP.byCat[cat] or {}
	ESP.byCat[cat][part] = true
	if group then ESP.groups[group] = true end
	ESP.count = ESP.count + 1
	return true
end

function espScan()
	local root, char = getRoot(), LP.Character
	local origin = root and root.Position
	local added = 0
	for part, cat in pairs(Index.entries) do
		if ESP.count >= ESP.limit or added >= ESP.perScan then break end
		if VISIBLE[cat] and part.Parent and not ESP.tagged[part] and not ESP.rejected[part]
			and (not origin or (part.Position - origin).Magnitude <= ESP.maxDist)
			and not (char and part:IsDescendantOf(char)) then
			if tagPart(part, cat) then added = added + 1 else ESP.rejected[part] = true end
		end
	end
	for part in pairs(ESP.tagged) do
		if not part.Parent or (origin and (part.Position - origin).Magnitude > ESP.maxDist * 1.2) then untag(part) end
	end
	refreshCount()
end

function refreshLabels()
	if not ESP.on then return end
	local root = getRoot()
	local origin = root and root.Position
	local ranked = {}
	for part, entry in pairs(ESP.tagged) do
		ranked[#ranked + 1] = {entry = entry, d = origin and (part.Position - origin).Magnitude or math.huge}
	end
	table.sort(ranked, function(a, b) return a.d < b.d end)
	for i, item in ipairs(ranked) do
		local label = origin and (math.floor(item.d) .. " studs") or "-"
		item.entry.hl.Enabled = i <= HIGHLIGHT_BUDGET
		if item.entry.dist.Text ~= label then item.entry.dist.Text = label end
	end
end

end
local setESP, toggleCategory, TRACERS, HAS_DRAWING, clearTracers, setTracers, clearXray, xrayScan
local setFakeWallXray, POV, applyThirdPerson, restoreCamera, setThirdPerson, restoreLighting, setFullbright, SPRINT
local scanSprintInstances, scanSprint, sprintStep, setInfiniteSprint, dumpSprint
do
function setESP(on)
	ESP.on = on
	switches.esp.set(on)
	if on then
		Index.ensure()
		task.spawn(espScan)
	else
		clearESP()
	end
	refreshCount()
end

function toggleCategory(key, on)
	VISIBLE[key] = on
	filterSwitches[key].set(on)
	if not on then
		for part in pairs(ESP.byCat[key] or {}) do untag(part) end
		refreshCount()
	else
		table.clear(ESP.rejected)
		if ESP.on then task.spawn(espScan) end
	end
end

TRACERS = {on = false, lines = {}, conn = nil}
HAS_DRAWING = type(Drawing) == "table" and type(Drawing.new) == "function"

local function removeLine(part)
	local line = TRACERS.lines[part]
	if not line then return end
	TRACERS.lines[part] = nil
	line:Remove()
end

function clearTracers()
	for part in pairs(TRACERS.lines) do removeLine(part) end
end

local function updateTracers()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local origin, camPos = Vector2.new(vp.X / 2, vp.Y / 2), cam.CFrame.Position
	for part in pairs(TRACERS.lines) do
		if not ESP.tagged[part] then removeLine(part) end
	end
	for part, entry in pairs(ESP.tagged) do
		local line = TRACERS.lines[part]
		local screen, inFront = cam:WorldToViewportPoint(part.Position)
		local visible = inFront and (part.Position - camPos).Magnitude <= 900
			and screen.X == screen.X and screen.Y == screen.Y
			and screen.X >= -16 and screen.X <= vp.X + 16 and screen.Y >= -16 and screen.Y <= vp.Y + 16
		if visible then
			if not line then
				line = Drawing.new("Line")
				line.Thickness = 1
				line.Transparency = 0.75
				TRACERS.lines[part] = line
			end
			line.Color = CATS[entry.cat].color
			line.From = origin
			line.To = Vector2.new(math.clamp(screen.X, 0, vp.X), math.clamp(screen.Y, 0, vp.Y))
			line.Visible = true
		elseif line then
			line.Visible = false
		end
	end
end

function setTracers(on)
	if on and not HAS_DRAWING then
		say("Drawing library not available", C.error)
		on = false
	end
	TRACERS.on = on
	switches.tracers.set(on)
	switches.tracers.label.Text = on and "Tracers   (on)" or "Tracers"
	if TRACERS.conn then
		TRACERS.conn:Disconnect()
		TRACERS.conn = nil
	end
	if not on then
		clearTracers()
		return
	end
	TRACERS.conn = RunService.RenderStepped:Connect(function()
		local ok, err = pcall(updateTracers)
		if not ok then
			warn("[PM606] tracers stopped: " .. tostring(err))
			setTracers(false)
		end
	end)
end

local XRAY = {tagged = {}, count = 0, limit = 150}

local function releaseXray(part)
	local entry = XRAY.tagged[part]
	if not entry then return end
	XRAY.tagged[part] = nil
	XRAY.count = XRAY.count - 1
	entry.box:Destroy()
	if part.Parent then part.LocalTransparencyModifier = entry.modifier end
end

function clearXray()
	for part in pairs(XRAY.tagged) do releaseXray(part) end
end

function xrayScan()
	if not SETTINGS.fakeWallXray then return end
	local root = getRoot()
	local origin = root and root.Position
	for part in pairs(Index.fakeWalls) do
		if XRAY.count >= XRAY.limit then break end
		if part.Parent and not XRAY.tagged[part] and (not origin or (part.Position - origin).Magnitude < 450) then
			XRAY.tagged[part] = {
				modifier = part.LocalTransparencyModifier,
				box = create("SelectionBox", {
					Adornee = part, LineThickness = 0.06, Color3 = rgb(255, 120, 255),
					SurfaceColor3 = rgb(255, 80, 220), SurfaceTransparency = 0.8,
				}, adornFolder),
			}
			XRAY.count = XRAY.count + 1
			part.LocalTransparencyModifier = 0.35
		end
	end
	for part in pairs(XRAY.tagged) do
		if not part.Parent or (origin and (part.Position - origin).Magnitude > 520) then releaseXray(part) end
	end
end

function setFakeWallXray(on)
	SETTINGS.fakeWallXray = on
	switches.xray.set(on)
	if on then
		Index.ensure()
		task.spawn(xrayScan)
	else
		clearXray()
	end
	say(on and "fake wall xray on" or "fake wall xray off", on and rgb(255, 120, 255) or nil)
end

POV = {saved = nil}
function applyThirdPerson()
	if LP.CameraMode ~= Enum.CameraMode.Classic then LP.CameraMode = Enum.CameraMode.Classic end
	if LP.CameraMinZoomDistance < 4 then LP.CameraMinZoomDistance = 4 end
	if LP.CameraMaxZoomDistance < 14 then LP.CameraMaxZoomDistance = 14 end
end

function restoreCamera()
	if not POV.saved then return end
	LP.CameraMode = POV.saved.mode
	LP.CameraMinZoomDistance = POV.saved.min
	LP.CameraMaxZoomDistance = POV.saved.max
	POV.saved = nil
end

function setThirdPerson(on)
	SETTINGS.thirdPerson = on
	switches.pov.set(on)
	if on then
		POV.saved = POV.saved or {mode = LP.CameraMode, min = LP.CameraMinZoomDistance, max = LP.CameraMaxZoomDistance}
		applyThirdPerson()
	else
		restoreCamera()
	end
	say(on and "third person on" or "third person off", on and rgb(120, 220, 255) or nil)
end

local FB = {on = false, saved = nil}
function restoreLighting()
	if not FB.saved then return end
	for property, value in pairs(FB.saved) do Lighting[property] = value end
	FB.saved = nil
end

function setFullbright(on)
	FB.on = on
	switches.fullbright.set(on)
	if on then
		FB.saved = FB.saved or {
			Ambient = Lighting.Ambient, Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
			FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows,
		}
		Lighting.Ambient = rgb(180, 180, 180)
		Lighting.Brightness = 2.4
		Lighting.ClockTime = 14
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
	else
		restoreLighting()
	end
	say(on and "fullbright on" or "fullbright off", on and rgb(255, 230, 120) or nil)
end

local SPRINT_ROLES = {"stamina", "energy", "endurance", "sprintmeter", "sprintbar"}
local SPRINT_EXCLUDED = {"max", "regen", "drain", "cost", "cooldown", "speed", "delay", "rate"}
local SPRINT_KEYS = {"Stamina", "stamina", "SprintStamina", "sprintStamina", "Energy", "energy", "Endurance"}
local SPRINT_REMOTES = {"sprint", "stamina", "run", "dash"}
SPRINT = {on = false, targets = {}, seen = setmetatable({}, {__mode = "k"})}

local function isSprintMeter(name)
	local lowered = name:lower()
	return matches(SPRINT_ROLES, lowered) and not matches(SPRINT_EXCLUDED, lowered)
end

local function trackMeter(holder, key, read, write, cap)
	local known = SPRINT.seen[holder]
	if not known then
		known = {}
		SPRINT.seen[holder] = known
	end
	if known[key] then return end
	known[key] = true
	local value = read()
	if type(value) ~= "number" then return end
	SPRINT.targets[#SPRINT.targets + 1] = {
		holder = holder, key = key, read = read, write = write,
		peak = math.max(value, type(cap) == "number" and cap or 0),
	}
end

local function scanSprintHolder(inst)
	for name, value in pairs(inst:GetAttributes()) do
		if type(value) == "number" and isSprintMeter(name) then
			trackMeter(inst, "@" .. name,
				function() return inst:GetAttribute(name) end,
				function(v) inst:SetAttribute(name, v) end,
				inst:GetAttribute("Max" .. name))
		end
	end
	if (inst:IsA("NumberValue") or inst:IsA("IntValue")) and isSprintMeter(inst.Name) then
		local sibling = inst.Parent and inst.Parent:FindFirstChild("Max" .. inst.Name)
		trackMeter(inst, "Value",
			function() return inst.Value end,
			function(v) inst.Value = v end,
			sibling and sibling:IsA("ValueBase") and sibling.Value or nil)
	end
end

function scanSprintInstances()
	for _, root in ipairs({LP, LP.Character}) do
		scanSprintHolder(root)
		for i, obj in ipairs(root:GetDescendants()) do
			scanSprintHolder(obj)
			if i % 500 == 0 then task.wait() end
		end
	end
end

local function scanSprintMemory()
	if not getgc then return end
	local ok, objects = pcall(getgc, true)
	if not ok then return end
	for i, obj in ipairs(objects) do
		if type(obj) == "table" then
			for _, key in ipairs(SPRINT_KEYS) do
				if type(rawget(obj, key)) == "number" then
					local cap = rawget(obj, "Max" .. key) or rawget(obj, "MaxStamina") or rawget(obj, "maxStamina")
					trackMeter(obj, key,
						function() return rawget(obj, key) end,
						function(v) rawset(obj, key, v) end,
						cap)
				end
			end
		end
		if i % 3000 == 0 then task.wait() end
	end
end

function scanSprint()
	scanSprintInstances()
	scanSprintMemory()
end

function sprintStep()
	if not SPRINT.on then return end
	for i = #SPRINT.targets, 1, -1 do
		local target = SPRINT.targets[i]
		if typeof(target.holder) == "Instance" and not target.holder.Parent then
			table.remove(SPRINT.targets, i)
		else
			local ok, value = pcall(target.read)
			if ok and type(value) == "number" then
				if value > target.peak then
					target.peak = value
				elseif value < target.peak then
					pcall(target.write, target.peak)
				end
			end
		end
	end
end

function setInfiniteSprint(on)
	SPRINT.on = on
	switches.sprint.set(on)
	if not on then
		say("infinite sprint off")
		return
	end
	say("scanning sprint meters...", C.warn)
	task.spawn(function()
		scanSprint()
		if #SPRINT.targets == 0 then
			say("no sprint meter found - use SPRINT SCAN", C.error)
		else
			say("infinite sprint on (" .. #SPRINT.targets .. " meters)", rgb(255, 220, 120))
		end
	end)
end

function dumpSprint()
	scanSprint()
	print("[SPRINT] meters=" .. #SPRINT.targets)
	for _, target in ipairs(SPRINT.targets) do
		local holder = target.holder
		local label = typeof(holder) == "Instance" and holder:GetFullName() or tostring(holder)
		local _, value = pcall(target.read)
		print(string.format("[SPRINT] %s [%s] = %s (peak %s)", label, target.key, tostring(value), tostring(target.peak)))
	end
	for _, obj in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
		if (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) and matches(SPRINT_REMOTES, obj.Name:lower()) then
			print("[SPRINT] remote " .. obj:GetFullName())
		end
	end
	say("sprint scan printed to console")
end

end
local autoInteractStep, autoItemStep, teleportToExit, solveKeypad, NOCLIP, applyNoclip, restoreNoclip, setNoclip
local BOSS_WORDS, BOSS
do
local function nearestSmilerDistance()
	local root = getRoot()
	if not root then return nil end
	local origin, nearest = root.Position, nil
	for part in pairs(Index.smilers) do
		if part.Parent then
			local d = (part.Position - origin).Magnitude
			if not nearest or d < nearest then nearest = d end
		end
	end
	return nearest
end

local INTERACT_RADIUS, INTERACT_COOLDOWN, INTERACT_BATCH = 14, 1.5, 4
local SKIP_AUTO = {keypad = true, code = true, exit = true}
local cooldowns = setmetatable({}, {__mode = "k"})

local function offCooldown(key)
	local now = os.clock()
	if now - (cooldowns[key] or 0) < INTERACT_COOLDOWN then return false end
	cooldowns[key] = now
	return true
end

local function interactable(part, origin)
	if not part or not part.Parent or (part.Position - origin).Magnitude > INTERACT_RADIUS then return false end
	return not SKIP_AUTO[Index.entries[part] or classify(part)]
end

function autoInteractStep()
	if not SETTINGS.autoInteract or busy then return end
	local root = getRoot()
	if not root then return end
	local origin, fired = root.Position, 0
	for prompt in pairs(Index.prompts) do
		if fired >= INTERACT_BATCH then return end
		if prompt.Enabled and interactable(prompt.Parent, origin) and offCooldown(prompt) then
			fired = fired + 1
			task.spawn(activatePrompt, prompt)
		end
	end
	for detector in pairs(Index.detectors) do
		if fired >= INTERACT_BATCH then return end
		if interactable(detector.Parent, origin) and offCooldown(detector) then
			fired = fired + 1
			click(detector)
		end
	end
end

local ITEM_RULES = {
	haste = {"haste", "speed", "sprint", "energy", "boost", "cola", "soda", "drink", "coffee", "espresso"},
	heal = {"heal", "health", "med", "medkit", "bandage", "soda", "drink", "potion", "regen", "healthkit", "firstaid", "apple"},
}
local ITEM_COOLDOWN = 2.5
local lastItemUse = {haste = 0, heal = 0}

local function findTool(kind)
	for _, container in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
		if container then
			for _, obj in ipairs(container:GetChildren()) do
				if obj:IsA("Tool") and matches(ITEM_RULES[kind], obj.Name:lower()) then return obj end
			end
		end
	end
	return nil
end

local function findVending(kind)
	local root = getRoot()
	if not root then return nil end
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(root.Position, 24)) do
		local own = part.Name:lower()
		local parentName = part.Parent and part.Parent.Name:lower() or ""
		if own:find("vend") or own:find("soda") or own:find("drink") or parentName:find("vend") then
			local prompt = part:FindFirstChildOfClass("ProximityPrompt")
			local detector = part:FindFirstChildOfClass("ClickDetector")
			if prompt or detector then
				local haystack = own .. " " .. parentName
				if prompt then haystack = haystack .. " " .. prompt.ActionText:lower() .. " " .. prompt.ObjectText:lower() end
				if matches(ITEM_RULES[kind], haystack) then return part, prompt, detector end
			end
		end
	end
	return nil
end

local function useKind(kind)
	local now = os.clock()
	if now - lastItemUse[kind] <= ITEM_COOLDOWN then return end
	lastItemUse[kind] = now

	local tool, hum = findTool(kind), getHum()
	if tool and hum then
		hum:EquipTool(tool)
		task.wait(0.1)
		tool:Activate()
		print("[AUTO] used " .. kind .. " item: " .. tool.Name)
		return
	end
	local part, prompt, detector = findVending(kind)
	if prompt then
		task.spawn(activatePrompt, prompt)
	elseif detector then
		click(detector)
	else
		return
	end
	print("[AUTO] used nearby vending for " .. kind .. ": " .. part.Name)
end

function autoItemStep()
	local hum = getHum()
	if not hum then return end
	if SETTINGS.autoHaste then
		local distance = nearestSmilerDistance()
		if distance and distance <= SMILER_NEAR_RANGE then useKind("haste") end
	end
	if SETTINGS.autoHeal and hum.Health <= SETTINGS.healThreshold then useKind("heal") end
end

local scoreCache = {}
local function scoreName(name)
	local cached = scoreCache[name]
	if cached then return cached end
	local lowered, best = name:lower(), 0
	for _, entry in ipairs(CONFIG.ExitPatterns) do
		if entry[2] > best and lowered:find(entry[1]) then best = entry[2] end
	end
	scoreCache[name] = best
	return best
end

local function scanForExit()
	local root, char = getRoot(), LP.Character
	local origin = root and root.Position or Vector3.zero
	local best, bestScore
	for i, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and obj.Size.Magnitude > 0.4 then
			local score = scoreName(obj.Name)
			if score > 0 and not (char and obj:IsDescendantOf(char)) then
				score = score - math.min((obj.Position - origin).Magnitude / 400, 50)
				if not bestScore or score > bestScore then best, bestScore = obj, score end
			end
		end
		if i % 800 == 0 then task.wait() end
	end
	return best
end

local function resolveExit()
	if CONFIG.ManualExit then
		return {cframe = CFrame.new(CONFIG.ManualExit), position = CONFIG.ManualExit, height = 1, label = "manual"}
	end
	local part = scanForExit()
	if not part then return nil end
	return {cframe = part.CFrame, position = part.Position, height = part.Size.Y, label = part.Name, part = part}
end

function teleportToExit()
	local hum = getHum()
	if not getRoot() or not hum or hum.Health <= 0 then return false, "no character" end
	local target = resolveExit()
	if not target then return false, "no exit found" end
	streamAround(target.position)
	task.wait(0.18)
	snapTo(target.cframe * CFrame.new(0, math.max(3, target.height / 2 + 2.2), 0))
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	local prompt = target.part and target.part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then task.spawn(activatePrompt, prompt) end
	return true, target.label
end

local function nearestTo(set, origin, getPosition)
	local best, bestDist
	for obj in pairs(set) do
		local position = getPosition(obj)
		if position then
			local d = (position - origin).Magnitude
			if not bestDist or d < bestDist then best, bestDist = obj, d end
		end
	end
	return best
end

local function findKeypad()
	local root = getRoot()
	local origin = root and root.Position or Vector3.zero
	local pad = nearestTo(Index.keypads, origin, function(part) return part.Parent and part.Position end)
	if pad then return pad end
	local detector = nearestTo(Index.detectors, origin, function(d) return d.Parent and d.Parent.Position end)
	return detector and detector.Parent
end

local function keypadDetectors(pad)
	local list = {}
	for detector in pairs(Index.detectors) do
		local part = detector.Parent
		if part and (part.Position - pad.Position).Magnitude <= 16 then list[#list + 1] = detector end
	end
	return list
end

local DIGIT_LAYOUT = {"7", "8", "9", "4", "5", "6", "1", "2", "3"}
local function buildDigitMap(pad, detectors)
	local map, spare = {}, {}
	for _, detector in ipairs(detectors) do
		local digit = detector.Parent.Name:match("%d")
		if digit and not map[digit] then map[digit] = detector else spare[#spare + 1] = detector end
	end
	if next(map) then return map, spare[1] end

	local right, up = pad.CFrame.RightVector, pad.CFrame.UpVector
	table.sort(detectors, function(a, b)
		local la, lb = a.Parent.Position - pad.Position, b.Parent.Position - pad.Position
		local ua, ub = la:Dot(up), lb:Dot(up)
		if math.abs(ua - ub) > 0.55 then return ua > ub end
		return la:Dot(right) < lb:Dot(right)
	end)
	spare = {}
	for i, detector in ipairs(detectors) do
		if i <= #DIGIT_LAYOUT then map[DIGIT_LAYOUT[i]] = detector else spare[#spare + 1] = detector end
	end
	return map, spare[1]
end

local function doorStillClosed(pad)
	for door in pairs(Index.doors) do
		if door.Parent and (door.Position - pad.Position).Magnitude < 50 and door.Transparency < 0.85 and door.CanCollide then
			return true
		end
	end
	return false
end

local function enterCode(code)
	local digits = tostring(code):gsub("%D", "")
	if digits == "" then return false, "empty code" end
	if not fireclickdetector then return false, "no fireclickdetector" end
	if not Index.waitReady(8) then return false, "world index not ready" end
	local pad = findKeypad()
	if not pad then return false, "keypad not found" end
	local root = getRoot()
	if not root then return false, "no character" end

	local away = Vector3.new(root.Position.X - pad.Position.X, 0, root.Position.Z - pad.Position.Z)
	if away.Magnitude < 1 then away = pad.CFrame.LookVector end
	streamAround(pad.Position)
	snapTo(CFrame.new(pad.Position + away.Unit * 5.2 + Vector3.new(0, 1.1, 0), pad.Position))
	task.wait(0.32)

	local map, confirm = buildDigitMap(pad, keypadDetectors(pad))
	local missing = {}
	for i = 1, #digits do
		local digit = digits:sub(i, i)
		if not map[digit] then missing[#missing + 1] = digit end
	end
	if #missing > 0 then return false, "missing keys: " .. table.concat(missing, ",") end

	for i = 1, #digits do
		click(map[digits:sub(i, i)])
		task.wait(0.28)
	end
	if confirm then
		task.wait(0.12)
		click(confirm)
	end
	return true, digits
end

local function attemptCode(code)
	local entered, info = enterCode(code)
	if not entered then return "failed", info end
	task.wait(1.35)
	local pad = findKeypad()
	if pad and not doorStillClosed(pad) then return "opened", info end
	return "unchanged", info
end

function solveKeypad(code)
	local state, info = attemptCode(code)
	if state == "opened" then return true, "door open (" .. info .. ")" end
	if state == "failed" then return false, info end
	for _, alt in ipairs(CODES) do
		if alt ~= info then
			say("retrying " .. alt .. "...", C.warn)
			local altState, altInfo = attemptCode(alt)
			if altState == "opened" then return true, "door open (" .. altInfo .. ")" end
		end
	end
	return false, "code entered, door unchanged"
end

NOCLIP = {on = false, saved = setmetatable({}, {__mode = "k"})}

function applyNoclip()
	local char = LP.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if NOCLIP.saved[part] == nil then NOCLIP.saved[part] = part.CanCollide end
			if part.CanCollide then part.CanCollide = false end
		end
	end
end

function restoreNoclip()
	for part, original in pairs(NOCLIP.saved) do
		if part.Parent then part.CanCollide = original end
	end
	table.clear(NOCLIP.saved)
end

function setNoclip(on)
	NOCLIP.on = on
	switches.noclip.set(on)
	if on then applyNoclip() else restoreNoclip() end
	say(on and "noclip on" or "noclip off", on and rgb(120, 220, 255) or nil)
end

BOSS_WORDS = {smiling = 10, winner = 10, lord = 8, boss = 6}
BOSS = {model = nil, lastScan = 0, bounds = nil, boundsModel = nil, boundsAt = 0}

end
local AUTO_SWORD, autoSwordStep, setAutoSword, REACH, applyReach, restoreReach, setSwordReach, clearHitboxes
local hitboxScan, setHitboxViewer, PATH, clearPath, pathfinderStep
do
local function findBoss()
	local root = getRoot()
	local origin = root and root.Position
	local best, bestScore
	for humanoid in pairs(Index.humanoids) do
		local model = humanoid.Parent
		if model and humanoid.Health > 0 then
			local lowered, score = model.Name:lower(), 0
			for word, weight in pairs(BOSS_WORDS) do
				if lowered:find(word) then score = score + weight end
			end
			local part = humanoid.RootPart or model.PrimaryPart or primaryPart(model)
			if score > 0 and part then
				local total = score * 1000 - (origin and (part.Position - origin).Magnitude or 0)
				if not bestScore or total > bestScore then best, bestScore = model, total end
			end
		end
	end
	return best
end

local function getBoss()
	local now = os.clock()
	if now - BOSS.lastScan >= 0.8 then
		BOSS.lastScan = now
		BOSS.model = findBoss()
	end
	return BOSS.model
end

local function getBossBounds(model)
	local now = os.clock()
	if BOSS.boundsModel ~= model or now - BOSS.boundsAt >= 0.1 then
		local cf, size = model:GetBoundingBox()
		BOSS.bounds = {center = cf.Position, size = size}
		BOSS.boundsModel, BOSS.boundsAt = model, now
	end
	return BOSS.bounds.center, BOSS.bounds.size
end

local function isInsideBounds(position, center, size, pad)
	local half = size / 2 + Vector3.new(pad, pad, pad)
	local d = position - center
	return math.abs(d.X) <= half.X and math.abs(d.Y) <= half.Y and math.abs(d.Z) <= half.Z
end

local SWORD = {tool = nil, blade = nil, lastSearch = 0}
local HIT_PART_RULES = {{"hitbox", "damage", "dmg", "touched"}, {"blade", "edge", "tip"}}

local function findHitPart(tool)
	local parts = {}
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then parts[#parts + 1] = d end
	end
	for _, rules in ipairs(HIT_PART_RULES) do
		for _, part in ipairs(parts) do
			if matches(rules, part.Name:lower()) then return part end
		end
	end
	local best, bestSize = nil, 0
	for _, part in ipairs(parts) do
		local n = part.Name:lower()
		if n ~= "handle" and not n:find("grip") and not n:find("hilt") and part.Size.Magnitude > bestSize then
			best, bestSize = part, part.Size.Magnitude
		end
	end
	return best
end

local function isSword(obj)
	return obj:IsA("Tool") and obj.Name:lower():find("sword") ~= nil
end

local function findSword()
	if SWORD.tool and SWORD.tool.Parent then return SWORD.tool end
	local now = os.clock()
	if now - SWORD.lastSearch < 1 then return nil end
	SWORD.lastSearch = now
	SWORD.tool, SWORD.blade = nil, nil
	for _, container in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
		for _, obj in ipairs(container:GetChildren()) do
			if isSword(obj) then
				SWORD.tool = obj
				return obj
			end
		end
	end
	return nil
end

local function getBlade()
	if SWORD.tool and (not SWORD.blade or not SWORD.blade.Parent) then SWORD.blade = findHitPart(SWORD.tool) end
	return SWORD.blade
end

AUTO_SWORD = {on = false, lastSwing = 0, minDelay = 0.12, pad = 5}

function autoSwordStep()
	if not AUTO_SWORD.on then return end
	local char, hum, root = LP.Character, getHum(), getRoot()
	if not (char and hum and root) or hum.Health <= 0 then return end
	local boss, sword = getBoss(), findSword()
	if not (boss and sword) then return end
	if sword.Parent ~= char then
		hum:EquipTool(sword)
		task.wait(0.1)
		if sword.Parent ~= char then return end
	end
	local center, size = getBossBounds(boss)
	local blade, pad = getBlade(), AUTO_SWORD.pad
	local inRange = isInsideBounds(root.Position, center, size, pad)
	if not inRange and blade then
		local half = math.max(blade.Size.X, blade.Size.Y, blade.Size.Z) / 2
		inRange = isInsideBounds(blade.Position, center, size, pad + half)
	end
	local now = os.clock()
	if inRange and sword.Enabled and now - AUTO_SWORD.lastSwing >= AUTO_SWORD.minDelay then
		sword:Activate()
		AUTO_SWORD.lastSwing = now
	end
end

function setAutoSword(on)
	AUTO_SWORD.on = on
	switches.sword.set(on)
	if on then Index.ensure() end
	say(on and "smart auto-sword on" or "smart auto-sword off", on and rgb(255, 210, 60) or nil)
end

REACH = {on = false, extra = 20, saved = setmetatable({}, {__mode = "k"})}

local function growLongestAxis(size, studs)
	if size.X >= size.Y and size.X >= size.Z then return Vector3.new(size.X + studs, size.Y, size.Z) end
	if size.Y >= size.Z then return Vector3.new(size.X, size.Y + studs, size.Z) end
	return Vector3.new(size.X, size.Y, size.Z + studs)
end

function applyReach()
	for _, container in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
		for _, obj in ipairs(container:GetChildren()) do
			if isSword(obj) then
				local part = findHitPart(obj)
				if part then
					local original = REACH.saved[part]
					if not original then
						original = part.Size
						REACH.saved[part] = original
					end
					local target = growLongestAxis(original, REACH.extra)
					if part.Size ~= target then part.Size = target end
				end
			end
		end
	end
end

function restoreReach()
	for part, original in pairs(REACH.saved) do
		if part.Parent then part.Size = original end
	end
	table.clear(REACH.saved)
end

function setSwordReach(on)
	REACH.on = on
	switches.reach.set(on)
	if on then applyReach() else restoreReach() end
	say(on and ("sword reach on (+" .. REACH.extra .. " st)") or "sword reach off", on and rgb(255, 210, 60) or nil)
end

local HITBOX = {on = false, tagged = {}}
local HITBOX_COLORS = {
	boss = rgb(255, 60, 60), smiler = rgb(255, 100, 200), player = rgb(60, 255, 120),
	npc = rgb(255, 220, 60), custom = rgb(60, 220, 255), sword = rgb(255, 255, 255),
}
local BODY_PARTS = {humanoidrootpart = true, head = true, torso = true, ["upper torso"] = true, ["lower torso"] = true}

local function hitboxCategory(model)
	if model == LP.Character or Players:GetPlayerFromCharacter(model) then return "player" end
	local lowered = model.Name:lower()
	for word in pairs(BOSS_WORDS) do
		if lowered:find(word) then return "boss" end
	end
	return nameFlags(lowered).smiler and "smiler" or "npc"
end

local function removeHitbox(part)
	local entry = HITBOX.tagged[part]
	if not entry then return end
	HITBOX.tagged[part] = nil
	entry:Destroy()
end

function clearHitboxes()
	for part in pairs(HITBOX.tagged) do removeHitbox(part) end
end

local function markHitbox(part, category, seen, origin)
	if origin and (part.Position - origin).Magnitude > 500 then return end
	local size = part.Size + Vector3.new(0.15, 0.15, 0.15)
	local box = HITBOX.tagged[part]
	if box then
		box.Size = size
	else
		HITBOX.tagged[part] = create("BoxHandleAdornment", {
			Name = "PM606_Hitbox_" .. category, Adornee = part, AlwaysOnTop = true,
			Color3 = HITBOX_COLORS[category], Transparency = 0.75, Size = size, ZIndex = 10,
		}, adornFolder)
	end
	seen[part] = true
end

function hitboxScan()
	if not HITBOX.on then return end
	local root = getRoot()
	local origin = root and root.Position
	local seen = {}

	local function markModel(humanoid)
		local model = humanoid.Parent
		if not model or humanoid.Health <= 0 then return end
		local category = hitboxCategory(model)
		for _, part in ipairs(model:GetChildren()) do
			if part:IsA("BasePart") then
				local n = part.Name:lower()
				if BODY_PARTS[n] or n:find("arm") or n:find("leg") then markHitbox(part, category, seen, origin) end
			end
		end
	end

	for humanoid in pairs(Index.humanoids) do markModel(humanoid) end
	local own = getHum()
	if own then markModel(own) end
	for part in pairs(Index.hitboxes) do
		if part.Parent then markHitbox(part, "custom", seen, origin) end
	end
	findSword()
	local blade = getBlade()
	if blade then markHitbox(blade, "sword", seen, origin) end

	for part in pairs(HITBOX.tagged) do
		if not part.Parent or not seen[part] then removeHitbox(part) end
	end
end

function setHitboxViewer(on)
	HITBOX.on = on
	switches.hitbox.set(on)
	if on then
		Index.ensure()
		task.spawn(hitboxScan)
	else
		clearHitboxes()
	end
	say(on and "hitbox viewer on" or "hitbox viewer off", on and rgb(100, 220, 255) or nil)
end

PATH = {on = false, lines = {}, points = {}, lastCompute = 0, lastStart = nil}

local function nearestExitTarget()
	local root = getRoot()
	if not root then return nil end
	local origin = root.Position
	local best, bestDist
	for part, cat in pairs(Index.entries) do
		if cat == "exit" and part.Parent then
			local d = (part.Position - origin).Magnitude
			if not bestDist or d < bestDist then best, bestDist = part, d end
		end
	end
	return best
end

local function computePath(target)
	local root = getRoot()
	if not root then return nil end
	local path = game:GetService("PathfindingService"):CreatePath({
		AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 3,
	})
	local ok = pcall(path.ComputeAsync, path, root.Position, target.Position)
	if not ok or path.Status ~= Enum.PathStatus.Success then return nil end
	local points = {}
	for i, waypoint in ipairs(path:GetWaypoints()) do
		if i > 60 then break end
		points[#points + 1] = waypoint.Position
	end
	return #points >= 2 and points or nil
end

function clearPath()
	for _, line in pairs(PATH.lines) do line:Remove() end
	table.clear(PATH.lines)
	table.clear(PATH.points)
end

local function onScreen(cam, position)
	local screen, inFront = cam:WorldToViewportPoint(position)
	local valid = inFront and screen.X == screen.X and screen.Y == screen.Y and math.abs(screen.X) < 1e6 and math.abs(screen.Y) < 1e6
	return valid and Vector2.new(screen.X, screen.Y) or nil
end

local function drawPath()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local needed = math.max(0, #PATH.points - 1)
	for i = #PATH.lines, needed + 1, -1 do
		PATH.lines[i]:Remove()
		PATH.lines[i] = nil
	end
	for i = 1, needed do
		local line = PATH.lines[i]
		if not line then
			line = Drawing.new("Line")
			line.Thickness = 2
			line.Transparency = 0.45
			line.Color = rgb(120, 255, 200)
			PATH.lines[i] = line
		end
		local a, b = onScreen(cam, PATH.points[i]), onScreen(cam, PATH.points[i + 1])
		line.Visible = a ~= nil and b ~= nil
		if line.Visible then
			line.From = Vector2.new(math.clamp(a.X, 0, vp.X), math.clamp(a.Y, 0, vp.Y))
			line.To = Vector2.new(math.clamp(b.X, 0, vp.X), math.clamp(b.Y, 0, vp.Y))
		end
	end
end

function pathfinderStep()
	if not PATH.on then return end
	local root = getRoot()
	if not root then return end
	local now = os.clock()
	local moved = PATH.lastStart and (root.Position - PATH.lastStart).Magnitude > 8
	if now - PATH.lastCompute > 1.5 or moved then
		PATH.lastCompute, PATH.lastStart = now, root.Position
		local target = nearestExitTarget()
		PATH.points = target and (computePath(target) or {root.Position, target.Position}) or {}
	end
	drawPath()
end

end
local setPathfinder, renderLevelList, detectCurrentSublevel, SPY, tryTeleportToLevel, loadCheckpointList, scanLevelRemotesPassive, inspectPuzzle
local addSwitch, addSlider, addHint, runExclusive, addSetting
do
function setPathfinder(on)
	if on and not HAS_DRAWING then
		say("Drawing library not available", C.error)
		on = false
	end
	PATH.on = on
	switches.path.set(on)
	if on then Index.ensure() else clearPath() end
	say(on and "pathfinder on" or "pathfinder off", on and rgb(120, 255, 200) or nil)
end

renderLevelList

local function dumpTable(value, depth, limit)
	if type(value) ~= "table" then return tostring(value) end
	local out, count = {}, 0
	for k, v in pairs(value) do
		count = count + 1
		if count > limit then
			out[#out + 1] = "..."
			break
		end
		local shown = (type(v) == "table" and depth < 2) and ("{" .. dumpTable(v, depth + 1, 10) .. "}") or tostring(v)
		out[#out + 1] = tostring(k) .. "=" .. shown
	end
	return table.concat(out, ", ")
end

local function getMapEvents()
	local services = game:GetService("ReplicatedStorage"):FindFirstChild("Services")
	local mapService = services and services:FindFirstChild("MapService")
	return mapService and mapService:FindFirstChild("Events")
end

function detectCurrentSublevel()
	local mapContainer = Workspace:FindFirstChild("MapContainer")
	if mapContainer then
		for _, name in ipairs({"Sublevel", "SubLevel", "Level", "Current", "Index"}) do
			local value = mapContainer:GetAttribute(name)
			if value ~= nil then return tostring(value) end
		end
		local child = mapContainer:FindFirstChildWhichIsA("Model") or mapContainer:FindFirstChildWhichIsA("Folder")
		if child then return child.Name end
	end
	for _, name in ipairs({"Sublevel", "SubLevel", "Level", "CurrentLevel", "CurrentSublevel"}) do
		local value = LP:GetAttribute(name)
		if value ~= nil then return tostring(value) end
	end
	return "?"
end

SPY = {installed = false}

local function installLevelSpy()
	if SPY.installed then return end
	if not (hookmetamethod and getnamecallmethod) then
		print("[LEVEL] hookmetamethod unavailable - cannot spy")
		return
	end
	local watched = {}
	local services = game:GetService("ReplicatedStorage"):FindFirstChild("Services")
	for _, svcName in ipairs({"MapService", "ServerService"}) do
		local svc = services and services:FindFirstChild(svcName)
		local events = svc and svc:FindFirstChild("Events")
		if events then
			for _, child in ipairs(events:GetChildren()) do watched[child] = true end
		end
	end
	local wrap = newcclosure or function(fn) return fn end
	local original
	original = hookmetamethod(game, "__namecall", wrap(function(self, ...)
		local method = getnamecallmethod()
		if watched[self] and (method == "FireServer" or method == "InvokeServer") then
			print("[LEVEL-SPY]", method, self:GetFullName(), dumpTable(table.pack(...), 1, 10))
		end
		return original(self, ...)
	end))
	SPY.installed = true
	print("[LEVEL] spy installed - pick a checkpoint in the game's own UI and read [LEVEL-SPY]")
end

function tryTeleportToLevel(level)
	if level == nil or level == "" then
		say("empty level")
		return
	end
	local label = type(level) == "table" and (level.Name or level.Id) or level
	say("teleporting to " .. tostring(label) .. "...")
	local events = getMapEvents()
	local selectCheckpoint = events and events:FindFirstChild("SelectCheckpoint")
	if not (selectCheckpoint and selectCheckpoint:IsA("RemoteFunction")) then
		say("SelectCheckpoint remote not found", C.error)
		return
	end
	local ok, result = pcall(selectCheckpoint.InvokeServer, selectCheckpoint, level)
	print("[LEVEL] SelectCheckpoint ok=" .. tostring(ok) .. " => " .. tostring(result))
	if ok and result ~= false and result ~= nil then
		say("SelectCheckpoint accepted", C.accent)
	else
		say("rejected - compare with [LEVEL-SPY] args", C.error)
	end
end

function loadCheckpointList()
	local events = getMapEvents()
	local getter = events and events:FindFirstChild("GetCheckpoints")
	if not (getter and getter:IsA("RemoteFunction")) then
		say("GetCheckpoints not found", C.error)
		return
	end
	local ok, result = pcall(getter.InvokeServer, getter)
	print("[LEVEL] GetCheckpoints ok=" .. tostring(ok) .. " => " .. dumpTable(result, 1, 60))
	if ok and type(result) == "table" and next(result) ~= nil then
		renderLevelList(result)
		say("loaded checkpoint list", C.accent)
	else
		say("GetCheckpoints returned nothing", C.error)
	end
end

function scanLevelRemotesPassive()
	local rs = game:GetService("ReplicatedStorage")
	print("[LEVEL] ===== PASSIVE SCAN =====")
	print("[LEVEL] Current sublevel: " .. detectCurrentSublevel())
	local mapContainer = Workspace:FindFirstChild("MapContainer")
	if mapContainer then
		print("[LEVEL] MapContainer [" .. mapContainer.ClassName .. "]")
		for _, child in ipairs(mapContainer:GetChildren()) do
			print("[LEVEL]   " .. child.Name .. " [" .. child.ClassName .. "]")
			for name, value in pairs(child:GetAttributes()) do
				print("[LEVEL]     attr " .. name .. " = " .. tostring(value))
			end
		end
	end
	local services = rs:FindFirstChild("Services")
	for _, svcName in ipairs({"MapService", "ServerService"}) do
		local svc = services and services:FindFirstChild(svcName)
		local events = svc and svc:FindFirstChild("Events")
		if events then
			print("[LEVEL] " .. svcName .. ".Events:")
			for _, child in ipairs(events:GetChildren()) do
				print("[LEVEL]   " .. child.Name .. " [" .. child.ClassName .. "]")
			end
		end
	end
	local teleportUi = rs:FindFirstChild("TriggerTeleportUI")
	if teleportUi then print("[LEVEL] TriggerTeleportUI [" .. teleportUi.ClassName .. "]") end
	for _, guiObj in ipairs(PlayerGui:GetChildren()) do
		if matches({"teleport", "map", "level", "checkpoint"}, guiObj.Name:lower()) then
			print("[LEVEL] PlayerGui UI: " .. guiObj:GetFullName())
			for _, d in ipairs(guiObj:GetDescendants()) do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then print("[LEVEL]   text: " .. d.Text) end
			end
		end
	end
	installLevelSpy()
	print("[LEVEL] ===== DONE (AdminEvents skipped) =====")
end

local INSPECT_WORDS = {
	"lever", "switch", "puzzle", "combo", "sequence", "solve", "answer", "target", "correct", "solution",
	"valve", "crank", "dial", "keypad", "code", "button", "submit", "check", "password", "pin", "digit", "state", "pressed",
}

local function hasInspectWord(name)
	local lowered = tostring(name or ""):lower()
	for _, word in ipairs(INSPECT_WORDS) do
		if lowered:find(word, 1, true) then return true end
	end
	return false
end

local function printAttributes(obj, prefix)
	for name, value in pairs(obj:GetAttributes()) do
		print(string.format("[INSPECT] %s attr %s = %s", prefix, name, tostring(value)))
	end
end

local function printValues(container, prefix, limit)
	local shown = 0
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("ValueBase") then
			shown = shown + 1
			if shown > limit then
				print(string.format("[INSPECT] %s ... more values omitted", prefix))
				return
			end
			print(string.format("[INSPECT] %s value %s %s = %s", prefix, d.ClassName, d.Name, tostring(d.Value)))
		end
	end
end

local function printScriptHints(script)
	if not decompile then return end
	local ok, source = pcall(decompile, script)
	if not ok or type(source) ~= "string" then return end
	local matched = 0
	for line in source:gmatch("[^\r\n]+") do
		if hasInspectWord(line) or line:find("%d%d%d") then
			matched = matched + 1
			if matched > 40 then
				print("[INSPECT]   ... more matching lines omitted")
				return
			end
			print("[INSPECT]   SRC: " .. line)
		end
	end
end

function inspectPuzzle()
	local root = getRoot()
	if not root then
		print("[INSPECT] no character")
		return
	end
	local origin, seen = root.Position, {}
	print("[INSPECT] ===== PUZZLE SCAN at " .. tostring(origin) .. " =====")

	for _, part in ipairs(Workspace:GetPartBoundsInRadius(origin, 60)) do
		local interactive = part:FindFirstChildOfClass("ClickDetector") or part:FindFirstChildOfClass("ProximityPrompt")
		local parent = part.Parent
		if interactive or hasInspectWord(part.Name) or hasInspectWord(parent and parent.Name) then
			print(string.format("[INSPECT] PART %s pos=%s size=%s collide=%s transp=%.2f",
				part:GetFullName(), tostring(part.Position), tostring(part.Size), tostring(part.CanCollide), part.Transparency))
			printAttributes(part, "part")
			if parent and parent ~= Workspace and not seen[parent] then
				seen[parent] = true
				printAttributes(parent, "parent")
				printValues(parent, "parent", 20)
			end
		end
	end

	local clues = 0
	for i, obj in ipairs(Workspace:GetDescendants()) do
		if (obj:IsA("Model") or obj:IsA("Folder")) and hasInspectWord(obj.Name) and not seen[obj] then
			seen[obj] = true
			print(string.format("[INSPECT] MODEL %s [%s]", obj:GetFullName(), obj.ClassName))
			printAttributes(obj, "model")
			printValues(obj, "model", 25)
		elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
			local t = obj.Text
			if #t > 0 and #t <= 40 and (t:match("%d") or hasInspectWord(t)) and clues < 60 then
				clues = clues + 1
				print(string.format("[INSPECT] TEXT %q -> %s", t, obj:GetFullName()))
			end
		end
		if i % 800 == 0 then task.wait() end
	end

	for _, serviceName in ipairs({"ReplicatedStorage", "ReplicatedFirst"}) do
		for _, obj in ipairs(game:GetService(serviceName):GetDescendants()) do
			if hasInspectWord(obj.Name) or hasInspectWord(obj.Parent and obj.Parent.Name) then
				print(string.format("[INSPECT] %s %s [%s]", serviceName, obj:GetFullName(), obj.ClassName))
				printAttributes(obj, serviceName)
				if obj:IsA("ValueBase") then
					print("[INSPECT]   value = " .. tostring(obj.Value))
				elseif obj:IsA("ModuleScript") or obj:IsA("LocalScript") then
					printScriptHints(obj)
				end
			end
		end
	end

	for _, container in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
		for _, obj in ipairs(container:GetChildren()) do
			if hasInspectWord(obj.Name) then
				print(string.format("[INSPECT] ITEM %s [%s]", obj:GetFullName(), obj.ClassName))
				printAttributes(obj, "item")
			end
		end
	end
	print("[INSPECT] ===== DONE =====")
end

function addSwitch(parent, title, y, color, onChange)
	local row = button(parent, {
		Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 30), BackgroundColor3 = C.row,
	})
	round(row, 9)
	local switch = {on = false}
	switch.label = text(row, {
		Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -64, 1, 0), Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color or C.bright, Text = title,
	})
	local rail = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(38, 20), BackgroundColor3 = C.chipOff, BorderSizePixel = 0,
	}, row)
	round(rail)
	local knob = create("Frame", {
		Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = C.knobOff, BorderSizePixel = 0,
	}, rail)
	round(knob)

	function switch.set(on)
		switch.on = on
		rail.BackgroundColor3 = on and (color or C.accentDim) or C.chipOff
		knob.Position = on and UDim2.new(1, -17, 0, 3) or UDim2.fromOffset(3, 3)
		knob.BackgroundColor3 = on and C.knobOn or C.knobOff
	end
	track(row.Activated:Connect(function() onChange(not switch.on) end))
	return switch
end

function addSlider(parent, title, y, minValue, maxValue, default, onChange, suffix)
	suffix = suffix or ""
	local row = create("Frame", {
		Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 44), BackgroundColor3 = C.row, BorderSizePixel = 0,
	}, parent)
	round(row, 9)
	text(row, {
		Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -80, 0, 16), Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.bright, Text = title,
	})
	local valueLabel = text(row, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4), Size = UDim2.fromOffset(70, 16),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.accent,
	})
	local bar = button(row, {
		Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 0, 10), BackgroundColor3 = C.chipOff,
	})
	round(bar)
	local fill = create("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.accentDim, BorderSizePixel = 0}, bar)
	round(fill)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = C.knobOn, BorderSizePixel = 0, ZIndex = 2,
	}, bar)
	round(knob)

	local function setValue(value)
		value = math.clamp(value, minValue, maxValue)
		local alpha = (value - minValue) / (maxValue - minValue)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = math.floor(value + 0.5) .. suffix
		onChange(value)
	end
	setValue(default)

	local activeInput
	local function updateFrom(input)
		local width = bar.AbsoluteSize.X
		if width < 1 then return end
		setValue(minValue + math.clamp((input.Position.X - bar.AbsolutePosition.X) / width, 0, 1) * (maxValue - minValue))
	end
	track(bar.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
		activeInput = input
		updateFrom(input)
	end))
	track(UserInputService.InputChanged:Connect(function(input)
		if not activeInput then return end
		if input == activeInput or input.UserInputType == Enum.UserInputType.MouseMovement then updateFrom(input) end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if activeInput and (input == activeInput or input.UserInputType == activeInput.UserInputType) then activeInput = nil end
	end))
end

function addHint(parent, y, height, size, message)
	return text(parent, {
		Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, height), TextSize = size,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.muted, Text = message,
	})
end

function runExclusive(trigger, activeColor, idleColor, work)
	if busy then return end
	busy = true
	trigger.BackgroundColor3 = activeColor
	local ok, err = pcall(work)
	if not ok then say("error: " .. tostring(err), C.error) end
	trigger.BackgroundColor3 = idleColor
	busy = false
end

function addSetting(page, title, y, key, statusName, onColor, needsIndex)
	local switch
	switch = addSwitch(page, title, y, nil, function(on)
		SETTINGS[key] = on
		switch.set(on)
		if on and needsIndex then Index.ensure() end
		say(statusName .. (on and " on" or " off"), on and onColor or nil)
	end)
	return switch
end

end
local MAIN, VIS, AUTO, LEVEL, TOOLS = pages[1], pages[2], pages[3], pages[4], pages[5]

local teleportButton = button(MAIN, {
	Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 50), BackgroundColor3 = C.accentDim,
	TextSize = 14, Text = "TELEPORT TO EXIT",
})
round(teleportButton, 11)
addHint(MAIN, 68, 80, 11, "Finds the best exit or ladder in the current level and teleports you to it.")
track(teleportButton.Activated:Connect(function()
	runExclusive(teleportButton, rgb(20, 80, 54), C.accentDim, function()
		say("scanning...", C.warn)
		local ok, label = teleportToExit()
		say(ok and ("-> " .. tostring(label)) or tostring(label), ok and C.accent or C.error)
	end)
end))

switches.esp = addSwitch(VIS, "ESP", 4, nil, function(on)
	setESP(on)
	say(on and "esp on" or "esp off", on and rgb(110, 220, 255) or nil)
end)
switches.fullbright = addSwitch(VIS, "Fullbright", 38, nil, setFullbright)
switches.tracers = addSwitch(VIS, "Tracers", 72, nil, function(on)
	setTracers(on)
	if TRACERS.on then say("tracers on", rgb(110, 220, 255)) end
end)
switches.xray = addSwitch(VIS, "Fake Wall X-Ray", 106, nil, setFakeWallXray)
switches.pov = addSwitch(VIS, "Third Person POV", 140, nil, setThirdPerson)
switches.hitbox = addSwitch(VIS, "Hitbox Viewer", 174, nil, setHitboxViewer)
switches.path = addSwitch(VIS, "Pathfinder", 208, nil, setPathfinder)
text(VIS, {
	Position = UDim2.fromOffset(18, 242), Size = UDim2.new(1, -36, 0, 12), Font = Enum.Font.GothamBold,
	TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.muted, Text = "FILTERS",
})
for i, key in ipairs(CAT_ORDER) do
	local switch = addSwitch(VIS, CATS[key].title, 258 + (i - 1) * 34, CATS[key].color, function(on) toggleCategory(key, on) end)
	switch.set(true)
	filterSwitches[key] = switch
end

switches.noclip = addSwitch(AUTO, "Noclip", 4, nil, setNoclip)
addSetting(AUTO, "Auto Interact", 38, "autoInteract", "auto-interact", rgb(200, 255, 180), true)
addSetting(AUTO, "Auto Haste (Smiler near)", 72, "autoHaste", "auto-haste", rgb(255, 220, 120), true)
addSetting(AUTO, "Auto Heal", 106, "autoHeal", "auto-heal", rgb(120, 255, 160), false)
addSlider(AUTO, "Heal at HP", 142, 1, 100, SETTINGS.healThreshold, function(v) SETTINGS.healThreshold = v end, " hp")
switches.sword = addSwitch(AUTO, "Smart Auto-Sword", 194, nil, setAutoSword)
addSlider(AUTO, "Auto Detect Pad", 228, 1, 12, AUTO_SWORD.pad, function(v) AUTO_SWORD.pad = v end, " st")
addSlider(AUTO, "Swing Delay", 276, 50, 500, 120, function(v) AUTO_SWORD.minDelay = v / 1000 end, " ms")
switches.reach = addSwitch(AUTO, "Manual Sword Reach", 328, nil, setSwordReach)
addSlider(AUTO, "Extra Blade Length", 362, 0, 200, REACH.extra, function(v)
	REACH.extra = v
	if REACH.on then applyReach() end
end, " st")
switches.sprint = addSwitch(AUTO, "Infinite Sprint", 416, nil, setInfiniteSprint)
addHint(AUTO, 454, 60, 10, "No WalkSpeed changes. Noclip only edits your own character. Auto Haste and Heal use Tools or nearby vending prompts.")

local levelLabel = text(LEVEL, {
	Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 18), Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.bright, Text = "Current sublevel: ?",
})
local loadListButton = button(LEVEL, {
	Position = UDim2.fromOffset(14, 28), Size = UDim2.new(0.5, -19, 0, 28), BackgroundColor3 = C.row, TextSize = 10, Text = "LOAD LIST",
})
round(loadListButton, 8)
local scanLevelButton = button(LEVEL, {
	Position = UDim2.new(0.5, 5, 0, 28), Size = UDim2.new(0.5, -19, 0, 28), BackgroundColor3 = rgb(60, 80, 120), TextSize = 10, Text = "SAFE SCAN",
})
round(scanLevelButton, 8)
local levelList = create("ScrollingFrame", {
	Position = UDim2.fromOffset(14, 62), Size = UDim2.new(1, -28, 0, 250), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = C.accentDim,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, LEVEL)
create("UIGridLayout", {
	CellSize = UDim2.new(1 / 3, -6, 0, 36), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder,
}, levelList)

local function checkpointEntry(key, value)
	if type(value) == "table" then
		local id = value.Id or value.Level or value.Sublevel or value.Name or key
		return tostring(value.Name or id), id
	end
	if type(value) == "string" then return value, value end
	return tostring(key), key
end

renderLevelList = function(list)
	for _, child in ipairs(levelList:GetChildren()) do
		if child:IsA("TextButton") then child:Destroy() end
	end
	local order = 0
	for key, value in pairs(list) do
		order = order + 1
		if order > 90 then break end
		local label, id = checkpointEntry(key, value)
		local entry = button(levelList, {BackgroundColor3 = C.row, TextSize = 11, Text = label, LayoutOrder = order, TextTruncate = Enum.TextTruncate.AtEnd})
		round(entry, 8)
		track(entry.Activated:Connect(function() tryTeleportToLevel(id) end))
	end
end

local levelInput = create("TextBox", {
	Position = UDim2.fromOffset(14, 320), Size = UDim2.new(1, -84, 0, 32), BackgroundColor3 = C.row, BorderSizePixel = 0,
	Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.bright, PlaceholderText = "level name or #", Text = "", ClearTextOnFocus = false,
}, LEVEL)
round(levelInput, 8)
local levelGo = button(LEVEL, {
	Position = UDim2.new(1, -64, 0, 320), Size = UDim2.fromOffset(50, 32), BackgroundColor3 = C.accentDim, TextSize = 11, Text = "GO",
})
round(levelGo, 8)
addHint(LEVEL, 360, 70, 10, "LOAD LIST calls GetCheckpoints. SAFE SCAN is passive and installs a spy: pick a checkpoint in the game's own menu and read [LEVEL-SPY] in the console. AdminEvents are never touched.")

track(loadListButton.Activated:Connect(function() task.spawn(loadCheckpointList) end))
track(scanLevelButton.Activated:Connect(function()
	say("passive scanning...")
	task.spawn(function()
		scanLevelRemotesPassive()
		loadCheckpointList()
	end)
end))
track(levelGo.Activated:Connect(function()
	local typed = levelInput.Text
	if typed ~= "" then task.spawn(tryTeleportToLevel, tonumber(typed) or typed) end
end))

local codeBox = create("TextBox", {
	Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 36), BackgroundColor3 = C.row, BorderSizePixel = 0,
	Font = Enum.Font.Code, TextSize = 16, TextColor3 = C.bright, PlaceholderText = "code", Text = CODES[1], ClearTextOnFocus = false,
}, TOOLS)
round(codeBox, 9)
for i, code in ipairs(CODES) do
	local preset = button(TOOLS, {
		Position = i == 1 and UDim2.new(0, 14, 0, 46) or UDim2.new(0.5, 5, 0, 46), Size = UDim2.new(0.5, -19, 0, 22),
		BackgroundColor3 = C.row, Font = Enum.Font.Code, TextColor3 = rgb(180, 210, 240), Text = code,
	})
	round(preset, 7)
	track(preset.Activated:Connect(function() codeBox.Text = code end))
end

local SOLVE_IDLE, SOLVE_ACTIVE = rgb(90, 58, 165), rgb(60, 40, 110)
local solveButton = button(TOOLS, {
	Position = UDim2.fromOffset(14, 74), Size = UDim2.new(1, -28, 0, 38), BackgroundColor3 = SOLVE_IDLE, Text = "RUN SOLVER",
})
round(solveButton, 9)
track(solveButton.Activated:Connect(function()
	runExclusive(solveButton, SOLVE_ACTIVE, SOLVE_IDLE, function()
		say("walking to keypad...", rgb(200, 175, 255))
		local ok, label = solveKeypad(codeBox.Text)
		say(label, ok and C.accent or C.error)
	end)
end))

local function toolButton(y, title, color, action)
	local trigger = button(TOOLS, {
		Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 34), BackgroundColor3 = color, TextSize = 11, Text = title,
	})
	round(trigger, 8)
	track(trigger.Activated:Connect(function() task.spawn(action) end))
end

toolButton(118, "DEBUG DUMP (ESP)", rgb(45, 70, 110), function()
	print("[DUMP] ESP on=" .. tostring(ESP.on) .. " tagged=" .. ESP.count)
	for part, entry in pairs(ESP.tagged) do
		print(string.format("[DUMP] [%s] %s path=%s", entry.cat, part.Name, part:GetFullName()))
	end
	say("debug dump printed to console")
end)
toolButton(158, "SPRINT SCAN", rgb(45, 70, 110), dumpSprint)
toolButton(198, "PUZZLE / LEVER SCANNER", rgb(110, 60, 140), function()
	say("running puzzle scanner...", rgb(180, 130, 255))
	inspectPuzzle()
	say("puzzle scan printed to console", C.accent)
end)
addHint(TOOLS, 240, 70, 10, "DEBUG DUMP prints tagged ESP entries. SPRINT SCAN lists stamina meters and sprint remotes. PUZZLE SCANNER searches nearby levers, values, clues, remotes and scripts.")

track(closeButton.Activated:Connect(function() setPanelOpen(false) end))
track(resetButton.Activated:Connect(function()
	lastViewport, placedPanel = Vector2.zero, false
	fab.Position = UDim2.new(1, -18, 1, -100)
	resizeUI()
	setPanelOpen(true)
	selectTab(1)
	say("ui reset")
end))
drag(panel, header, nil, nil, clampPanel)
drag(fab, fab, togglePanel, clampFabPos, clampFabPos)

track(UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.H then togglePanel() end
end))

track(LP.CharacterAdded:Connect(function()
	if ESP.on then clearESP() end
	if SPRINT.on then task.delay(1.5, scanSprint) end
	say("respawned - ready")
end))

onCleanup(function()
	clearESP()
	clearXray()
	clearTracers()
	restoreCamera()
	restoreLighting()
	restoreNoclip()
	restoreReach()
	clearHitboxes()
	clearPath()
end)

loop(1.2, function() if ESP.on then espScan() end end)
loop(0.25, refreshLabels)
loop(1.3, xrayScan)
loop(0.4, function() if SETTINGS.thirdPerson then applyThirdPerson() end end)
loop(0.35, autoInteractStep)
loop(0.25, autoItemStep)
loop(0, sprintStep)
loop(0.15, function() if NOCLIP.on then applyNoclip() end end)
loop(0.5, function() if REACH.on then applyReach() end end)
loop(0.8, hitboxScan)
loop(0.05, autoSwordStep)
loop(0.1, pathfinderStep)
loop(2, function()
	local current = "Current sublevel: " .. detectCurrentSublevel()
	if levelLabel.Text ~= current then levelLabel.Text = current end
end)
loop(5, function() if SPRINT.on then scanSprintInstances() end end)
loop(1, function()
	if gui.Parent ~= uiParent then gui.Parent = uiParent end
	if adornFolder.Parent ~= uiParent then adornFolder.Parent = uiParent end
	gui.Enabled = true
	fab.Visible = not panelOpen
	resizeUI()
end)

selectTab(1)
resizeUI()
setPanelOpen(true)
print("[PM 6:06 Hub] " .. VERSION .. " loaded | Parent: " .. parentName)
say("loaded (" .. parentName .. ")", C.accent)
