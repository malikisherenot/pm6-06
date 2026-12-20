-- PM 6:06 Mobile Hub v0.13.1
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local PathfindingService = game:GetService("PathfindingService")

local okCG, CoreGui = pcall(function() return game:GetService("CoreGui") end)
if not okCG then CoreGui = nil; warn("[PM606] CoreGui not accessible") end

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")
local busy = false

local R = {tabs = {}, pages = {}, CATS = {}, filterRow = {}, filterPaint = {}, buttons = {}, levelsList = nil}

local function say(text, color)
	if R.status then R.status.Text = text; R.status.TextColor3 = color or Color3.fromRGB(130, 138, 158) end
	if R.statusDot then R.statusDot.BackgroundColor3 = color or Color3.fromRGB(64, 214, 138) end
	print("[Hub] " .. text)
end

local function getExecutorName()
	if identifyexecutor then
		local ok, n = pcall(identifyexecutor)
		if ok and n then return tostring(n):lower() end
	end
	return ""
end
local EXEC_NAME = getExecutorName()
local IS_ARCEUS = EXEC_NAME:find("arceus") ~= nil
print("[PM606] Executor: " .. (EXEC_NAME ~= "" and EXEC_NAME or "unknown") .. (IS_ARCEUS and " (Arceus X)" or ""))

local CONFIG = { MaxDepth = 10, ManualExit = nil, Patterns = {
	{"^exit$",130},{"exitdoor",120},{"ladder",110},{"^exit",100},{"finish",85},{"escape",75},{"portal",55},{"goal",45},{"^end$",40}
}}
local CODES = {"26987", "18354"}

local ACCENT = Color3.fromRGB(64, 214, 138)
local ACCENT_DIM = Color3.fromRGB(45, 160, 100)
local BG_TOP = Color3.fromRGB(24, 27, 35)
local BG_BOTTOM = Color3.fromRGB(13, 14, 19)
local BG_SOFT = Color3.fromRGB(28, 32, 42)
local BG_ROW = Color3.fromRGB(38, 42, 54)
local BG_CHIP_OFF = Color3.fromRGB(48, 52, 64)
local TEXT_DIM = Color3.fromRGB(130, 138, 158)
local TEXT_MUTED = Color3.fromRGB(88, 96, 116)
local TEXT_BRIGHT = Color3.fromRGB(236, 244, 240)

local SETTINGS = {
	autoInteract = false, autoHaste = false, autoHeal = false,
	healThreshold = 50, fakeWallXray = false, thirdPerson = false,
}

local SMILER_NEAR_RANGE = 60
local AUTO_SWORD = { enabled = false, running = false, lastSwing = 0, minDelay = 0.12, pad = 5 }
local SWORD_REACH = { enabled = false, extraStuds = 20, saved = {}, running = false }
local HITBOX = { on = false, tagged = {}, running = false }
local PATHFINDER = { on = false, lines = {}, running = false, waypoints = {}, target = nil, lastCompute = 0, lastStart = nil }
local NOCLIP = { on = false, running = false, saved = {} }

local applyReachToAllSwords
local tween

local function testParent(p)
	if not p then return false end
	return pcall(function()
		local t = Instance.new("Folder"); t.Parent = p; t:Destroy()
	end)
end

local function getSafeParent()
	if CoreGui and testParent(CoreGui) then return CoreGui, "CoreGui" end
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui and hui ~= CoreGui and testParent(hui) then return hui, "gethui" end
	end
	return PlayerGui, "PlayerGui"
end

local function cleanOldGuis()
	local parents = {PlayerGui}
	if CoreGui then table.insert(parents, CoreGui) end
	if gethui then
		local ok, hui = pcall(gethui)
		if ok and hui then table.insert(parents, hui) end
	end
	for _, p in ipairs(parents) do
		pcall(function()
			for _, c in ipairs(p:GetChildren()) do
				if c.Name == "PM606_Hub" or c.Name == "PM606_Adorn" then c:Destroy() end
			end
		end)
	end
end

cleanOldGuis()
local uiParent, parentName = getSafeParent()
print("[PM606] Using parent: " .. parentName)

tween = function(obj, props, duration, style, dir)
	if not obj then return nil end
	local info = TweenInfo.new(duration or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out)
	local t = TweenService:Create(obj, info, props)
	t:Play()
	return t
end

local function animateButton(btn)
	if not btn then return end
	local scale = Instance.new("UIScale", btn)
	scale.Scale = 1
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			tween(scale, {Scale = 0.94}, 0.08)
		end
	end)
	local function release()
		tween(scale, {Scale = 1}, 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			release()
		end
	end)
	btn.MouseLeave:Connect(release)
end

local function getRoot()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
	local c = LP.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function click(det)
	if det and fireclickdetector then pcall(fireclickdetector, det, 0) end
end
local function snapTo(cf)
	local r = getRoot()
	if not r then return false end
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	r.CFrame = cf; task.wait(0.1); r.CFrame = cf
	return true
end
local function scoreName(name)
	local l = name:lower(); local b = 0
	for _, e in ipairs(CONFIG.Patterns) do
		if l:find(e[1]) and e[2] > b then b = e[2] end
	end
	return b
end

-- ============================================================
-- LEVEL TELEPORTER / BROWSER HELPERS (v0.13.1)
-- ============================================================

local function dumpTable(t, depth, maxItems)
	depth = depth or 1
	maxItems = maxItems or 25
	if type(t) ~= "table" then return tostring(t) end
	local out = {}
	local count = 0
	for k, v in pairs(t) do
		count += 1
		if count > maxItems then
			out[#out + 1] = "..."
			break
		end
		if type(v) == "table" and depth < 2 then
			out[#out + 1] = tostring(k) .. "={" .. dumpTable(v, depth + 1, 10) .. "}"
		else
			out[#out + 1] = tostring(k) .. "=" .. tostring(v)
		end
	end
	return table.concat(out, ", ")
end

local function detectCurrentSublevel()
	local mc = Workspace:FindFirstChild("MapContainer")
	if mc then
		if mc:IsA("Model") then
			local primary = mc.PrimaryPart or mc:FindFirstChildWhichIsA("BasePart", true)
			if primary then
				local name = primary.Name
				local parentName = primary.Parent and primary.Parent.Name or ""
				if parentName ~= "" then return parentName end
				if name ~= "" then return name end
			end
		end
		for _, c in ipairs(mc:GetChildren()) do
			if c:IsA("Model") or c:IsA("Folder") then return c.Name end
		end
		for _, attr in ipairs({"Sublevel","Level","SubLevel","Name","Current","Index"}) do
			local v = mc:GetAttribute(attr)
			if v ~= nil then return tostring(v) end
		end
	end

	local pGui = LP:FindFirstChild("PlayerGui")
	if pGui then
		local stats = pGui:FindFirstChild("StatsGui")
		if stats then
			for _, d in ipairs(stats:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text and d.Text:match("%d") then
					local n = d.Text:match("(%d+%s*[A-Za-z]?)")
					if n and (#n <= 6) then return n end
				end
			end
		end
	end

	for _, attr in ipairs({"Sublevel","Level","SubLevel","CurrentLevel","CurrentSublevel","CurLevel","CurSublevel"}) do
		local v = LP:GetAttribute(attr)
		if v ~= nil then return tostring(v) end
	end

	local rs = game:GetService("ReplicatedStorage")
	local svc = rs:FindFirstChild("Services")
	if svc then
		for _, obj in ipairs(svc:GetDescendants()) do
			if obj:IsA("ValueBase") then
				local n = obj.Name:lower()
				if (n:find("current") or n:find("active")) and (n:find("level") or n:find("sub") or n:find("map")) then
					return tostring(obj.Value)
				end
			end
		end
	end
	return "?"
end

local function getMapServiceEvents()
	local rs = game:GetService("ReplicatedStorage")
	local services = rs:FindFirstChild("Services")
	local mapSvc = services and services:FindFirstChild("MapService")
	local events = mapSvc and mapSvc:FindFirstChild("Events")
	return events
end

local function findLevelRemotes()
	local list = {}
	local seen = {}
	local function add(obj)
		if obj and not seen[obj] then
			seen[obj] = true
			table.insert(list, obj)
		end
	end

	local mse = getMapServiceEvents()
	if mse then
		for _, c in ipairs(mse:GetChildren()) do
			if c:IsA("RemoteEvent") or c:IsA("RemoteFunction") then add(c) end
		end
	end

	local rs = game:GetService("ReplicatedStorage")
	local admin = rs:FindFirstChild("AdminEvents")
	if admin then
		for _, c in ipairs(admin:GetChildren()) do
			if c:IsA("RemoteEvent") or c:IsA("RemoteFunction") then add(c) end
		end
	end

	local trig = rs:FindFirstChild("TriggerTeleportUI")
	if trig and (trig:IsA("RemoteEvent") or trig:IsA("RemoteFunction")) then add(trig) end

	local services = rs:FindFirstChild("Services")
	local serverSvc = services and services:FindFirstChild("ServerService")
	local se = serverSvc and serverSvc:FindFirstChild("Events")
	if se then
		for _, c in ipairs(se:GetChildren()) do
			if c:IsA("RemoteEvent") or c:IsA("RemoteFunction") then
				local n = c.Name:lower()
				if n:find("teleport") or n:find("map") or n:find("level") then add(c) end
			end
		end
	end

	return list
end

local function argsToString(args)
	local s = {}
	for i, v in ipairs(args) do s[i] = tostring(v) end
	return table.concat(s, ",")
end

local function callRemote(rem, method, args)
	if not rem or not rem.Parent then return false end
	if rem:IsA("RemoteEvent") then
		local ok, err = pcall(function()
			if method == "FireServer" then rem:FireServer(unpack(args))
			else rem:FireAllClients(unpack(args)) end
		end)
		print(string.format("[LEVEL] %s %s args=(%s) ok=%s err=%s",
			method, rem:GetFullName(), argsToString(args), tostring(ok), tostring(err)))
		return ok
	elseif rem:IsA("RemoteFunction") then
		local ok, res = pcall(function() return rem:InvokeServer(unpack(args)) end)
		print(string.format("[LEVEL] InvokeServer %s args=(%s) => %s ok=%s",
			rem:GetFullName(), argsToString(args), tostring(res), tostring(ok)))
		if ok and type(res) == "table" then
			print("[LEVEL]   returned table: " .. dumpTable(res))
		end
		return ok
	end
	return false
end

local function findPreloadedLevelMap(levelStr)
	local lower = tostring(levelStr):lower()
	local sources = {Workspace}
	local rs = game:FindFirstChild("ReplicatedStorage")
	if rs then table.insert(sources, rs) end
	local rf = game:FindFirstChild("ReplicatedFirst")
	if rf then table.insert(sources, rf) end

	for _, src in ipairs(sources) do
		local ok, desc = pcall(function() return src:GetDescendants() end)
		if ok and desc then
			for _, obj in ipairs(desc) do
				if obj:IsA("Model") then
					local n = obj.Name:lower()
					if n:find("sublevel") or n:find("level") or n:find("map") or n:find("scene") then
						if n == lower or n:find(lower .. "$") or n:find("_" .. lower)
						   or n:find(lower .. "_") or n:find(" " .. lower) or n:find(lower .. " ") then
							return obj
						end
					end
				end
			end
		end
	end
	return nil
end

local function tryTeleportToLevel(levelStr)
	levelStr = tostring(levelStr or ""):gsub("%s+", "")
	if levelStr == "" then say("empty level"); return end
	say("teleporting to " .. levelStr .. "...")
	print("[LEVEL] tryTeleportToLevel: " .. levelStr)

	local preloaded = findPreloadedLevelMap(levelStr)
	if preloaded then
		local target = preloaded.PrimaryPart or preloaded:FindFirstChildWhichIsA("BasePart", true)
		if target then
			local offset = Vector3.new(0, math.max(4, target.Size.Y / 2 + 3), 0)
			snapTo(target.CFrame + offset)
			say("teleported to preloaded " .. preloaded.Name, ACCENT)
			return
		end
	end

	local num = tonumber(levelStr)
	local mse = getMapServiceEvents()
	if mse then
		local selectCk = mse:FindFirstChild("SelectCheckpoint")
		if selectCk and selectCk:IsA("RemoteFunction") then
			local tries = {{levelStr}}
			if num then table.insert(tries, {num}) end
			table.insert(tries, {"Sublevel " .. levelStr})
			table.insert(tries, {levelStr, true})
			for _, args in ipairs(tries) do
				if callRemote(selectCk, "Invoke", args) then
					say("SelectCheckpoint sent (" .. argsToString(args) .. ")", ACCENT)
					break
				end
			end
		end

		local setGem = mse:FindFirstChild("SetResurrectionGem")
		if setGem and setGem:IsA("RemoteFunction") then
			local tries = {{levelStr}}
			if num then table.insert(tries, {num}) end
			table.insert(tries, {"Sublevel " .. levelStr})
			for _, args in ipairs(tries) do
				callRemote(setGem, "Invoke", args)
			end
		end

		for _, c in ipairs(mse:GetChildren()) do
			if c:IsA("RemoteEvent") then
				local n = c.Name:lower()
				if n:find("teleport") or n:find("load") or n:find("map") or n:find("enter") or n:find("change") then
					local tries = {{levelStr}}
					if num then table.insert(tries, {num}) end
					for _, args in ipairs(tries) do
						callRemote(c, "FireServer", args)
					end
				end
			end
		end
	end

	local services = game:GetService("ReplicatedStorage"):FindFirstChild("Services")
	local serverSvc = services and services:FindFirstChild("ServerService")
	local se = serverSvc and serverSvc:FindFirstChild("Events")
	if se then
		local req = se:FindFirstChild("RequestTeleport")
		local leg = se:FindFirstChild("LegacyTeleport")
		for _, rem in ipairs({req, leg}) do
			if rem and rem:IsA("RemoteEvent") then
				local tries = {{levelStr}}
				if num then table.insert(tries, {num}) end
				for _, args in ipairs(tries) do
					callRemote(rem, "FireServer", args)
				end
			end
		end
	end

	local trig = game:GetService("ReplicatedStorage"):FindFirstChild("TriggerTeleportUI")
	if trig and trig:IsA("RemoteEvent") then
		pcall(function() trig:FireServer() end)
		print("[LEVEL] Fired TriggerTeleportUI")
	end

	say("tried level " .. levelStr .. " — check console", ACCENT)
end

local LEVEL_HOOKED = {}
local function hookAllLevelRemotes()
	local remotes = findLevelRemotes()
	local hooked = 0
	for _, rem in ipairs(remotes) do
		if not LEVEL_HOOKED[rem] then
			LEVEL_HOOKED[rem] = true
			hooked += 1
			if rem:IsA("RemoteEvent") then
				local orig = rem.FireServer
				rem.FireServer = function(self, ...)
					print("[LEVEL-HOOK] FireServer", rem:GetFullName(), ...)
					return orig(self, ...)
				end
			elseif rem:IsA("RemoteFunction") then
				local orig = rem.InvokeServer
				rem.InvokeServer = function(self, ...)
					local r = orig(self, ...)
					print("[LEVEL-HOOK] InvokeServer", rem:GetFullName(), ..., "=>", tostring(r))
					return r
				end
			end
		end
	end
	print("[LEVEL] Hooked " .. hooked .. " new remotes (total " .. #remotes .. ")")
	return hooked
end

local function hookResurrectionGem()
	local found = false
	local containers = {LP:FindFirstChild("Backpack"), LP.Character}
	for _, cont in ipairs(containers) do
		if cont then
			for _, item in ipairs(cont:GetChildren()) do
				if item:IsA("Tool") then
					local n = item.Name:lower()
					if n:find("resurrection") or n:find("gem") or n:find("revive") then
						found = true
						print("[LEVEL] Found gem: " .. item:GetFullName())
						for _, d in ipairs(item:GetDescendants()) do
							if not LEVEL_HOOKED[d] then
								if d:IsA("RemoteEvent") then
									LEVEL_HOOKED[d] = true
									local orig = d.FireServer
									d.FireServer = function(self, ...)
										print("[GEM-HOOK] FireServer", d:GetFullName(), ...)
										return orig(self, ...)
									end
									print("[LEVEL]   Hooked RemoteEvent: " .. d:GetFullName())
								elseif d:IsA("RemoteFunction") then
									LEVEL_HOOKED[d] = true
									local orig = d.InvokeServer
									d.InvokeServer = function(self, ...)
										local r = orig(self, ...)
										print("[GEM-HOOK] InvokeServer", d:GetFullName(), ..., "=>", tostring(r))
										return r
									end
									print("[LEVEL]   Hooked RemoteFunction: " .. d:GetFullName())
								end
							end
						end
						if getconnections then
							pcall(function()
								for _, conn in ipairs(getconnections(item.Activated)) do
									local old = conn.Function
									conn.Function = function(...)
										print("[GEM-HOOK] Tool.Activated: " .. item:GetFullName())
										return old(...)
									end
								end
								print("[LEVEL]   Hooked Tool.Activated via getconnections")
							end)
						end
					end
				end
			end
		end
	end
	if not found then print("[LEVEL] No resurrection gem in inventory") end
	return found
end

local function scanLevelRemotes()
	print("[LEVEL] ================ SCAN (v0.13.1) ================")
	print("[LEVEL] Current sublevel: " .. detectCurrentSublevel())

	local mc = Workspace:FindFirstChild("MapContainer")
	if mc then
		print("[LEVEL] MapContainer children:")
		for _, c in ipairs(mc:GetChildren()) do
			print("[LEVEL]   " .. c.Name .. " [" .. c.ClassName .. "]")
		end
	else
		print("[LEVEL] No Workspace.MapContainer found")
	end

	local rs = game:GetService("ReplicatedStorage")
	local services = rs:FindFirstChild("Services")
	for _, svcName in ipairs({"MapService", "ServerService"}) do
		local svc = services and services:FindFirstChild(svcName)
		local events = svc and svc:FindFirstChild("Events")
		if events then
			print("[LEVEL] " .. svcName .. ".Events:")
			for _, c in ipairs(events:GetChildren()) do
				print("[LEVEL]   " .. c.Name .. " [" .. c.ClassName .. "]")
			end
		end
	end

	local admin = rs:FindFirstChild("AdminEvents")
	if admin then
		print("[LEVEL] AdminEvents:")
		for _, c in ipairs(admin:GetChildren()) do
			print("[LEVEL]   " .. c.Name .. " [" .. c.ClassName .. "]")
		end
	end

	local mse = getMapServiceEvents()
	if mse then
		local getCk = mse:FindFirstChild("GetCheckpoints")
		if getCk and getCk:IsA("RemoteFunction") then
			print("[LEVEL] Probing GetCheckpoints() ...")
			local ok, res = pcall(function() return getCk:InvokeServer() end)
			print("[LEVEL]   GetCheckpoints() ok=" .. tostring(ok) .. " res=" .. (ok and dumpTable(res) or tostring(res)))
			if ok and type(res) == "table" then
				R.levelsList = res
			end
		end
	end

	if admin then
		local getLv = admin:FindFirstChild("GetLevels")
		if getLv and getLv:IsA("RemoteFunction") then
			print("[LEVEL] Probing GetLevels() ...")
			local ok, res = pcall(function() return getLv:InvokeServer() end)
			print("[LEVEL]   GetLevels() ok=" .. tostring(ok) .. " res=" .. (ok and dumpTable(res) or tostring(res)))
			if ok and type(res) == "table" then
				R.levelsList = res
			end
		end
	end

	hookAllLevelRemotes()
	hookResurrectionGem()

	if R.renderLevelGrid then pcall(R.renderLevelGrid) end
	print("[LEVEL] ================ DONE ================")
end

-- ============================================================
-- Sword / Boss helpers
-- ============================================================

local function getSwordToolRaw()
	local char = LP.Character
	if not char then return nil end
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") and t.Name:lower():find("sword") then return t end
	end
	local bp = LP:FindFirstChild("Backpack")
	if bp then
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and t.Name:lower():find("sword") then return t end
		end
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		local ok, desc = pcall(function() return Workspace:GetDescendants() end)
		if ok and desc then
			for _, d in ipairs(desc) do
				if d:IsA("Tool") and d.Name:lower():find("sword") then
					local p = d:FindFirstChildWhichIsA("BasePart")
					if p and (p.Position - root.Position).Magnitude < 30 then return d end
				end
			end
		end
	end
	return nil
end

local SWORD_CACHE = {tool = nil, lastSearch = 0}
local function getSwordCached()
	if SWORD_CACHE.tool and SWORD_CACHE.tool.Parent then return SWORD_CACHE.tool end
	local now = os.clock()
	if now - SWORD_CACHE.lastSearch < 1.0 then return SWORD_CACHE.tool end
	SWORD_CACHE.lastSearch = now
	local t = getSwordToolRaw()
	SWORD_CACHE.tool = t
	return t
end

local function findSwordHitPart(sword)
	if not sword then return nil end
	for _, p in ipairs(sword:GetDescendants()) do
		if p:IsA("BasePart") then
			local n = p.Name:lower()
			if n:find("hitbox") or n:find("damage") or n:find("dmg") or n:find("touched") then return p end
		end
	end
	for _, p in ipairs(sword:GetDescendants()) do
		if p:IsA("BasePart") then
			local n = p.Name:lower()
			if n:find("blade") or n:find("edge") or n:find("tip") then return p end
		end
	end
	local best, bestSize = nil, 0
	for _, p in ipairs(sword:GetDescendants()) do
		if p:IsA("BasePart") then
			local n = p.Name:lower()
			if n ~= "handle" and not n:find("grip") and not n:find("hilt") then
				if p.Size.Magnitude > bestSize then best, bestSize = p, p.Size.Magnitude end
			end
		end
	end
	return best
end

local function getSwordBlade(sword) return findSwordHitPart(sword) end

local function bladeHalfLength(blade)
	if not blade then return 0 end
	local s = blade.Size
	return math.max(s.X, s.Y, s.Z) * 0.5
end

local function findBossRaw()
	local root = getRoot()
	local rootPos = root and root.Position
	local best, bestScore = nil, -math.huge
	local ok, desc = pcall(function() return Workspace:GetDescendants() end)
	if not ok or not desc then return nil end
	for _, m in ipairs(desc) do
		if m:IsA("Model") and m ~= LP.Character then
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local n = m.Name:lower()
				local score = 0
				if n:find("smiling") then score = score + 10 end
				if n:find("winner") then score = score + 10 end
				if n:find("lord") then score = score + 8 end
				if n:find("boss") then score = score + 6 end
				if score > 0 then
					local part = hum.RootPart or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
					if part then
						local dist = rootPos and (part.Position - rootPos).Magnitude or 0
						local total = score * 1000 - dist
						if total > bestScore then best, bestScore = m, total end
					end
				end
			end
		end
	end
	return best
end

local BOSS_CACHE = {model = nil, lastScan = 0}
local function getBossCached()
	local now = os.clock()
	if now - BOSS_CACHE.lastScan < 0.8 then return BOSS_CACHE.model end
	BOSS_CACHE.lastScan = now
	BOSS_CACHE.model = findBossRaw()
	return BOSS_CACHE.model
end

local function getBossBoundsRaw(boss)
	if not boss then return nil end
	local ok, cf, size = pcall(function() return boss:GetBoundingBox() end)
	if ok and cf and size then return cf.Position, size end
	return nil
end

local BOSS_BOUNDS_CACHE = {center = nil, size = nil, last = 0, model = nil}
local function getBossBoundsCached(boss)
	local now = os.clock()
	if BOSS_BOUNDS_CACHE.model == boss and now - BOSS_BOUNDS_CACHE.last < 0.1 then
		return BOSS_BOUNDS_CACHE.center, BOSS_BOUNDS_CACHE.size
	end
	local c, s = getBossBoundsRaw(boss)
	BOSS_BOUNDS_CACHE.model = boss
	BOSS_BOUNDS_CACHE.center = c
	BOSS_BOUNDS_CACHE.size = s
	BOSS_BOUNDS_CACHE.last = now
	return c, s
end

local function isInsideBounds(pos, center, size, pad)
	local half = size / 2 + Vector3.new(pad, pad, pad)
	return math.abs(pos.X - center.X) <= half.X
		and math.abs(pos.Y - center.Y) <= half.Y
		and math.abs(pos.Z - center.Z) <= half.Z
end

local function scanForExits()
	local r = getRoot(); local origin = r and r.Position or Vector3.zero
	local found = {}; local stack = {{Workspace, 0}}
	while #stack > 0 do
		local node = table.remove(stack); local inst, depth = node[1], node[2]
		for _, ch in ipairs(inst:GetChildren()) do
			if ch ~= LP.Character and not ch:IsA("Player") and not ch:IsA("Camera") then
				if ch:IsA("BasePart") then
					local s = scoreName(ch.Name)
					if s > 0 and ch.Size.Magnitude > 0.4 then
						local d = (ch.Position - origin).Magnitude
						table.insert(found, {part = ch, score = s - math.min(d / 400, 50)})
					end
				end
				if depth < CONFIG.MaxDepth and #ch:GetChildren() > 0 then
					table.insert(stack, {ch, depth + 1})
				end
			end
		end
	end
	table.sort(found, function(a, b) return a.score > b.score end)
	return found
end

local function teleportToExit()
	local root, hum = getRoot(), getHum()
	if not root or not hum or hum.Health <= 0 then return false, "no character" end
	local target, label
	if CONFIG.ManualExit then
		target = {CFrame = CFrame.new(CONFIG.ManualExit), Position = CONFIG.ManualExit, Size = Vector3.new(1,1,1)}
		label = "manual"
	else
		local res = scanForExits()
		if #res == 0 then return false, "no exit found" end
		target = res[1].part; label = target.Name
	end
	pcall(function() LP:RequestStreamAroundAsync(target.Position, 0.5) end)
	task.wait(0.18)
	local oy = math.max(3, target.Size.Y / 2 + 2.2)
	snapTo(target.CFrame * CFrame.new(0, oy, 0))
	pcall(function() hum:ChangeState(Enum.HumanoidStateType.Freefall) end)
	local pr = target:FindFirstChildOfClass("ProximityPrompt")
	if pr then
		task.spawn(function()
			pcall(function()
				pr:InputHoldBegin(); task.wait(pr.HoldDuration + 0.08); pr:InputHoldEnd()
			end)
		end)
	end
	return true, label
end

-- ============================================================
-- GUI
-- ============================================================

local gui = Instance.new("ScreenGui")
gui.Name = "PM606_Hub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.Enabled = true
gui.Parent = uiParent
print("[PM606] ScreenGui parented to: " .. parentName)

if not IS_ARCEUS then
	pcall(function()
		if syn and syn.protect_gui then syn.protect_gui(gui)
		elseif protect_gui then protect_gui(gui) end
	end)
else
	print("[PM606] Skipping protect_gui (Arceus X)")
end

local adornFolder = Instance.new("Folder")
adornFolder.Name = "PM606_Adorn"
adornFolder.Parent = uiParent

local PANEL_W = 340
local PANEL_H = 460
local PAGE_H = 700

local function drag(frame, handle, onTap, onRelease, clampFn)
	handle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local startInput = input.Position; local startPos = frame.Position
		local moved = false; local conn, moveConn
		conn = input.Changed:Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End then return end
			if conn then conn:Disconnect() end
			if moved then if onRelease then onRelease() end
			elseif onTap then onTap() end
		end)
		moveConn = UserInputService.InputChanged:Connect(function(mv)
			if mv.UserInputType ~= Enum.UserInputType.Touch and mv.UserInputType ~= Enum.UserInputType.MouseMovement then return end
			local d = mv.Position - startInput
			if d.Magnitude > 6 then moved = true end
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			if clampFn then clampFn() end
		end)
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End and moveConn then moveConn:Disconnect() end
		end)
	end)
end

local fab
local panel = Instance.new("CanvasGroup")
panel.Name = "MainPanel"
panel.AnchorPoint = Vector2.new(0, 0)
panel.Position = UDim2.fromOffset(20, 60)
panel.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
panel.BackgroundTransparency = 1
panel.BorderSizePixel = 0
panel.Visible = true
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 16)

local panelScale = Instance.new("UIScale", panel)
panelScale.Scale = 1

local panelBg = Instance.new("Frame")
panelBg.Name = "Bg"
panelBg.Size = UDim2.new(1, 0, 1, 0)
panelBg.BackgroundColor3 = BG_TOP
panelBg.BorderSizePixel = 0
panelBg.ZIndex = 0
panelBg.Parent = panel
Instance.new("UICorner", panelBg).CornerRadius = UDim.new(0, 16)

local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, BG_TOP), ColorSequenceKeypoint.new(1, BG_BOTTOM)})
grad.Rotation = 90; grad.Parent = panelBg

local pStroke = Instance.new("UIStroke", panelBg)
pStroke.Color = ACCENT; pStroke.Thickness = 1.2; pStroke.Transparency = 0.65

fab = Instance.new("TextButton")
fab.Name = "Fab"
fab.AnchorPoint = Vector2.new(1, 1)
fab.Position = UDim2.new(1, -18, 1, -100)
fab.Size = UDim2.fromOffset(52, 52)
fab.BackgroundColor3 = ACCENT_DIM
fab.BorderSizePixel = 0
fab.Font = Enum.Font.GothamBold
fab.Text = "PM"; fab.TextSize = 14
fab.TextColor3 = Color3.fromRGB(230, 255, 240)
fab.AutoButtonColor = false; fab.ZIndex = 50; fab.Parent = gui
Instance.new("UICorner", fab).CornerRadius = UDim.new(1, 0)

local fabScale = Instance.new("UIScale", fab)
fabScale.Scale = 1

local headerBar
local buildOk, buildErr = pcall(function()
	headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, 44)
	headerBar.BackgroundTransparency = 1
	headerBar.Parent = panel

	local dotOut = Instance.new("Frame")
	dotOut.Position = UDim2.fromOffset(16, 16); dotOut.Size = UDim2.fromOffset(12, 12)
	dotOut.BackgroundColor3 = ACCENT; dotOut.BackgroundTransparency = 0.7; dotOut.BorderSizePixel = 0
	dotOut.Parent = headerBar
	Instance.new("UICorner", dotOut).CornerRadius = UDim.new(1, 0)

	local dotIn = Instance.new("Frame")
	dotIn.Position = UDim2.fromOffset(19, 19); dotIn.Size = UDim2.fromOffset(6, 6)
	dotIn.BackgroundColor3 = ACCENT; dotIn.BorderSizePixel = 0; dotIn.Parent = headerBar
	Instance.new("UICorner", dotIn).CornerRadius = UDim.new(1, 0)

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(38, 9); title.Size = UDim2.new(1, -100, 0, 26)
	title.BackgroundTransparency = 1; title.Font = Enum.Font.GothamBold; title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left; title.TextColor3 = TEXT_BRIGHT
	title.Text = "PM 6:06"; title.Parent = headerBar

	local ver = Instance.new("TextLabel")
	ver.Position = UDim2.fromOffset(108, 14); ver.Size = UDim2.fromOffset(50, 16)
	ver.BackgroundTransparency = 1; ver.Font = Enum.Font.Gotham; ver.TextSize = 10
	ver.TextColor3 = TEXT_MUTED; ver.Text = "v0.13.1"; ver.Parent = headerBar

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0.5); close.Position = UDim2.new(1, -10, 0.5, 0)
	close.Size = UDim2.fromOffset(28, 28); close.BackgroundColor3 = BG_SOFT
	close.BorderSizePixel = 0; close.Font = Enum.Font.GothamBold; close.TextSize = 16
	close.TextColor3 = TEXT_DIM; close.Text = "×"; close.AutoButtonColor = false
	close.Parent = headerBar
	Instance.new("UICorner", close).CornerRadius = UDim.new(0, 8)
	R.close = close
	table.insert(R.buttons, close)

	local strip = Instance.new("Frame")
	strip.Position = UDim2.fromOffset(12, 48); strip.Size = UDim2.new(1, -24, 0, 30)
	strip.BackgroundColor3 = BG_SOFT; strip.BorderSizePixel = 0; strip.Parent = panel
	Instance.new("UICorner", strip).CornerRadius = UDim.new(0, 9)

	local tabNames = {"MAIN", "VIS", "AUTO", "LEVEL", "TOOLS"}
	local tabCount = #tabNames

	local tabPill = Instance.new("Frame")
	tabPill.Size = UDim2.new(1 / tabCount, -4, 1, -6)
	tabPill.Position = UDim2.new(0, 3, 0, 3)
	tabPill.BackgroundColor3 = ACCENT; tabPill.BorderSizePixel = 0; tabPill.ZIndex = 1
	tabPill.Parent = strip
	Instance.new("UICorner", tabPill).CornerRadius = UDim.new(0, 7)
	R.tabPill = tabPill

	local content = Instance.new("ScrollingFrame")
	content.Position = UDim2.fromOffset(0, 82)
	content.Size = UDim2.new(1, 0, 1, -124)
	content.BackgroundTransparency = 1; content.BorderSizePixel = 0
	content.ScrollBarThickness = 2; content.ScrollBarImageColor3 = ACCENT_DIM
	content.ScrollingDirection = Enum.ScrollingDirection.Y
	content.CanvasSize = UDim2.new(0, 0, 0, PAGE_H)
	content.Parent = panel; R.content = content

	local function selectTab(index, instant)
		R.activeTab = index
		for i, tab in ipairs(R.tabs) do
			local active = i == index
			local targetColor = active and Color3.fromRGB(10, 30, 22) or TEXT_DIM
			if instant then tab.TextColor3 = targetColor else tween(tab, {TextColor3 = targetColor}, 0.15) end
			local page = R.pages[i]
			if active then
				page.Visible = true
				if instant then
					page.Position = UDim2.fromOffset(0, 0); page.GroupTransparency = 0
				else
					page.Position = UDim2.fromOffset(0, 8); page.GroupTransparency = 1
					tween(page, {Position = UDim2.fromOffset(0, 0), GroupTransparency = 0}, 0.2)
				end
			else
				if page.Visible then
					if instant then page.Visible = false
					else
						tween(page, {GroupTransparency = 1, Position = UDim2.fromOffset(0, -6)}, 0.12)
						task.delay(0.12, function()
							if R.activeTab ~= i then page.Visible = false end
						end)
					end
				end
			end
		end
		local newPillPos = UDim2.new((index - 1) / tabCount, 3, 0, 3)
		if instant then R.tabPill.Position = newPillPos
		else tween(R.tabPill, {Position = newPillPos}, 0.18) end
		if R.content then R.content.CanvasPosition = Vector2.new(0, 0) end
	end
	R.selectTab = selectTab

	for i, name in ipairs(tabNames) do
		local tab = Instance.new("TextButton")
		tab.Position = UDim2.new((i - 1) / tabCount, 0, 0, 0)
		tab.Size = UDim2.new(1 / tabCount, 0, 1, 0)
		tab.BackgroundTransparency = 1; tab.Font = Enum.Font.GothamBold; tab.TextSize = 10
		tab.TextColor3 = TEXT_DIM; tab.Text = name; tab.ZIndex = 2; tab.Parent = strip
		R.tabs[i] = tab
		tab.Activated:Connect(function() selectTab(i) end)

		local page = Instance.new("CanvasGroup")
		page.Size = UDim2.new(1, 0, 0, PAGE_H)
		page.BackgroundTransparency = 1; page.GroupTransparency = 0; page.Visible = false
		page.Parent = content; R.pages[i] = page
	end

	local tpBtn = Instance.new("TextButton")
	tpBtn.Position = UDim2.fromOffset(14, 8); tpBtn.Size = UDim2.new(1, -28, 0, 50)
	tpBtn.BackgroundColor3 = ACCENT_DIM; tpBtn.BorderSizePixel = 0
	tpBtn.Font = Enum.Font.GothamBold; tpBtn.TextSize = 14; tpBtn.TextColor3 = TEXT_BRIGHT
	tpBtn.Text = "TELEPORT TO EXIT"; tpBtn.AutoButtonColor = false; tpBtn.Parent = R.pages[1]
	Instance.new("UICorner", tpBtn).CornerRadius = UDim.new(0, 11)
	R.tp = tpBtn
	table.insert(R.buttons, tpBtn)

	local hint1 = Instance.new("TextLabel")
	hint1.Position = UDim2.fromOffset(18, 68); hint1.Size = UDim2.new(1, -36, 0, 80)
	hint1.BackgroundTransparency = 1; hint1.Font = Enum.Font.Gotham; hint1.TextSize = 11
	hint1.TextWrapped = true; hint1.TextYAlignment = Enum.TextYAlignment.Top; hint1.TextColor3 = TEXT_MUTED
	hint1.Text = "Finds the best exit or ladder in the current level and teleports you to it."
	hint1.Parent = R.pages[1]

	local function switchRow(parent, label, y, accentColor)
		local row = Instance.new("TextButton")
		row.Position = UDim2.fromOffset(14, y); row.Size = UDim2.new(1, -28, 0, 30)
		row.BackgroundColor3 = BG_ROW; row.BorderSizePixel = 0; row.AutoButtonColor = false
		row.Text = ""; row.Parent = parent
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)

		local text = Instance.new("TextLabel")
		text.Position = UDim2.fromOffset(12, 0); text.Size = UDim2.new(1, -64, 1, 0)
		text.BackgroundTransparency = 1; text.Font = Enum.Font.GothamBold; text.TextSize = 11
		text.TextXAlignment = Enum.TextXAlignment.Left; text.TextColor3 = accentColor or TEXT_BRIGHT
		text.Text = label; text.Parent = row

		local track = Instance.new("Frame")
		track.AnchorPoint = Vector2.new(1, 0.5); track.Position = UDim2.new(1, -10, 0.5, 0)
		track.Size = UDim2.fromOffset(38, 20); track.BackgroundColor3 = BG_CHIP_OFF
		track.BorderSizePixel = 0; track.Parent = row
		Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

		local knob = Instance.new("Frame")
		knob.Position = UDim2.fromOffset(3, 3); knob.Size = UDim2.fromOffset(14, 14)
		knob.BackgroundColor3 = Color3.fromRGB(150, 158, 172); knob.BorderSizePixel = 0
		knob.Parent = track
		Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

		local onCol = accentColor or ACCENT_DIM
		local function paint(on, instant)
			local knobPos = on and UDim2.new(1, -17, 0, 3) or UDim2.fromOffset(3, 3)
			local knobCol = on and Color3.fromRGB(230, 255, 240) or Color3.fromRGB(150, 158, 172)
			local trackCol = on and onCol or BG_CHIP_OFF
			if instant then
				track.BackgroundColor3 = trackCol; knob.Position = knobPos; knob.BackgroundColor3 = knobCol
			else
				tween(track, {BackgroundColor3 = trackCol}, 0.16)
				tween(knob, {Position = knobPos, BackgroundColor3 = knobCol}, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			end
		end
		return row, paint, text
	end

	local function sliderRow(parent, label, y, minV, maxV, defaultV, onChange, suffix)
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(14, y); row.Size = UDim2.new(1, -28, 0, 44)
		row.BackgroundColor3 = BG_ROW; row.BorderSizePixel = 0; row.Parent = parent
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)

		local text = Instance.new("TextLabel")
		text.Position = UDim2.fromOffset(12, 4); text.Size = UDim2.new(1, -80, 0, 16)
		text.BackgroundTransparency = 1; text.Font = Enum.Font.GothamBold; text.TextSize = 11
		text.TextXAlignment = Enum.TextXAlignment.Left; text.TextColor3 = TEXT_BRIGHT
		text.Text = label; text.Parent = row

		local valLbl = Instance.new("TextLabel")
		valLbl.AnchorPoint = Vector2.new(1, 0); valLbl.Position = UDim2.new(1, -10, 0, 4)
		valLbl.Size = UDim2.fromOffset(70, 16); valLbl.BackgroundTransparency = 1
		valLbl.Font = Enum.Font.Gotham; valLbl.TextSize = 11
		valLbl.TextXAlignment = Enum.TextXAlignment.Right; valLbl.TextColor3 = ACCENT
		valLbl.Text = tostring(defaultV) .. (suffix or ""); valLbl.Parent = row

		local track = Instance.new("TextButton")
		track.Position = UDim2.fromOffset(12, 26); track.Size = UDim2.new(1, -24, 0, 10)
		track.BackgroundColor3 = BG_CHIP_OFF; track.BorderSizePixel = 0
		track.Text = ""; track.AutoButtonColor = false; track.Parent = row
		Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0, 0, 1, 0); fill.BackgroundColor3 = ACCENT_DIM
		fill.BorderSizePixel = 0; fill.Parent = track
		Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

		local knob = Instance.new("Frame")
		knob.AnchorPoint = Vector2.new(0.5, 0.5); knob.Size = UDim2.fromOffset(16, 16)
		knob.BackgroundColor3 = Color3.fromRGB(230, 255, 240); knob.BorderSizePixel = 0
		knob.ZIndex = 2; knob.Parent = track
		Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

		local knobScale = Instance.new("UIScale", knob)
		knobScale.Scale = 1

		local value = defaultV
		local function setVal(v, silent)
			value = math.clamp(v, minV, maxV)
			local a = (value - minV) / (maxV - minV)
			fill.Size = UDim2.new(a, 0, 1, 0)
			knob.Position = UDim2.new(a, 0, 0.5, 0)
			valLbl.Text = tostring(math.floor(value + 0.5)) .. (suffix or "")
			if not silent and onChange then pcall(onChange, value) end
		end
		setVal(defaultV, true)
		if onChange then pcall(onChange, defaultV) end

		local dragging = false
		local function upd(inp)
			local ap, as = track.AbsolutePosition, track.AbsoluteSize
			if as.X < 1 then return end
			local rel = math.clamp((inp.Position.X - ap.X) / as.X, 0, 1)
			setVal(minV + rel * (maxV - minV), false)
		end
		track.InputBegan:Connect(function(inp)
			if inp.UserInputType ~= Enum.UserInputType.Touch and inp.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
			dragging = true
			tween(knobScale, {Scale = 1.25}, 0.08)
			upd(inp)
		end)
		UserInputService.InputChanged:Connect(function(inp)
			if not dragging then return end
			if inp.UserInputType ~= Enum.UserInputType.Touch and inp.UserInputType ~= Enum.UserInputType.MouseMovement then return end
			upd(inp)
		end)
		UserInputService.InputEnded:Connect(function(inp)
			if dragging and (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1) then
				dragging = false
				tween(knobScale, {Scale = 1}, 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			end
		end)
		return row
	end

	-- VIS
	local espRow, paintEsp, espLabel = switchRow(R.pages[2], "ESP", 4)
	local fullbrightRow, paintFB, fbLabel = switchRow(R.pages[2], "Fullbright", 38)
	local tracerRow, paintTracer, tracerLabel = switchRow(R.pages[2], "Tracers", 72)
	local xrayRow, paintXray = switchRow(R.pages[2], "Fake Wall X-Ray", 106)
	local povRow, paintPov = switchRow(R.pages[2], "Third Person POV", 140)
	local hitboxRow, paintHitbox = switchRow(R.pages[2], "Hitbox Viewer", 174)
	local pathRow, paintPath = switchRow(R.pages[2], "Pathfinder", 208)
	R.espLabel = espLabel; R.fbLabel = fbLabel; R.tracerLabel = tracerLabel
	R.xrayRow = xrayRow; R.paintXray = paintXray; R.povRow = povRow; R.paintPov = paintPov
	R.hitboxRow = hitboxRow; R.paintHitbox = paintHitbox
	R.pathRow = pathRow; R.paintPathfinder = paintPath

	local filterLabel = Instance.new("TextLabel")
	filterLabel.Position = UDim2.fromOffset(18, 242); filterLabel.Size = UDim2.new(1, -36, 0, 12)
	filterLabel.BackgroundTransparency = 1; filterLabel.Font = Enum.Font.GothamBold
	filterLabel.TextSize = 9; filterLabel.TextXAlignment = Enum.TextXAlignment.Left
	filterLabel.TextColor3 = TEXT_MUTED; filterLabel.Text = "FILTERS"; filterLabel.Parent = R.pages[2]

	local CATS = {
		exit   = {Color3.fromRGB(60, 255, 205), "EXIT"},
		door   = {Color3.fromRGB(80, 190, 255), "DOOR"},
		wall   = {Color3.fromRGB(235, 110, 255), "FAKE"},
		button = {Color3.fromRGB(255, 210, 60), "BUTTON"},
		keypad = {Color3.fromRGB(190, 130, 255), "KEYPAD"},
		lever  = {Color3.fromRGB(255, 140, 70), "LEVER"},
		code   = {Color3.fromRGB(175, 205, 255), "CODE"},
		prompt = {Color3.fromRGB(255, 120, 190), "USE"},
		smiler = {Color3.fromRGB(255, 85, 120), "SMILER"},
	}
	R.CATS = CATS

	local CAT_ORDER = {"exit","door","wall","button","keypad","lever","code","prompt","smiler"}
	for i, key in ipairs(CAT_ORDER) do
		local row, paint = switchRow(R.pages[2], CATS[key][2], 258 + (i - 1) * 34, CATS[key][1])
		R.filterRow[key] = row; R.filterPaint[key] = paint; paint(true, true)
	end

	-- AUTO
	local noclipRow, paintNoclip = switchRow(R.pages[3], "Noclip", 4)
	local interactRow, paintInteract = switchRow(R.pages[3], "Auto Interact", 38)
	local hasteRow, paintHaste = switchRow(R.pages[3], "Auto Haste (Smiler near)", 72)
	local healRow, paintHeal = switchRow(R.pages[3], "Auto Heal", 106)
	sliderRow(R.pages[3], "Heal at HP", 142, 1, 100, 50, function(v) SETTINGS.healThreshold = v end, " hp")
	local swordRow, paintSword = switchRow(R.pages[3], "Smart Auto-Sword", 194)
	sliderRow(R.pages[3], "Auto Detect Pad", 228, 1, 12, 5, function(v) AUTO_SWORD.pad = v end, " st")
	sliderRow(R.pages[3], "Swing Delay", 276, 50, 500, 120, function(v) AUTO_SWORD.minDelay = v / 1000 end, " ms")
	local reachRow, paintReach = switchRow(R.pages[3], "Manual Sword Reach", 328)
	sliderRow(R.pages[3], "Extra Blade Length", 362, 0, 200, 20, function(v)
		SWORD_REACH.extraStuds = v
		if SWORD_REACH.enabled and applyReachToAllSwords then pcall(applyReachToAllSwords) end
	end, " st")
	R.noclipRow = noclipRow; R.paintNoclip = paintNoclip
	R.interactRow = interactRow; R.paintInteract = paintInteract
	R.hasteRow = hasteRow; R.paintHaste = paintHaste
	R.healRow = healRow; R.paintHeal = paintHeal
	R.swordRow = swordRow; R.paintSword = paintSword
	R.reachRow = reachRow; R.paintReach = paintReach

	local hintAuto = Instance.new("TextLabel")
	hintAuto.Position = UDim2.fromOffset(18, 416); hintAuto.Size = UDim2.new(1, -36, 0, 80)
	hintAuto.BackgroundTransparency = 1; hintAuto.Font = Enum.Font.Gotham; hintAuto.TextSize = 10
	hintAuto.TextWrapped = true; hintAuto.TextYAlignment = Enum.TextYAlignment.Top; hintAuto.TextColor3 = TEXT_MUTED
	hintAuto.Text = "No WalkSpeed mods. Noclip disables collision on your character parts. Auto Haste uses vending items only when a smiler is near."
	hintAuto.Parent = R.pages[3]

	-- LEVEL
	local levelPage = R.pages[4]

	local curLbl = Instance.new("TextLabel")
	curLbl.Position = UDim2.fromOffset(14, 6)
	curLbl.Size = UDim2.new(1, -28, 0, 18)
	curLbl.BackgroundTransparency = 1
	curLbl.Font = Enum.Font.GothamBold
	curLbl.TextSize = 11
	curLbl.TextXAlignment = Enum.TextXAlignment.Left
	curLbl.TextColor3 = TEXT_BRIGHT
	curLbl.Text = "Current sublevel: ?"
	curLbl.Parent = levelPage
	R.levelCurrentLabel = curLbl

	local modeBtn = Instance.new("TextButton")
	modeBtn.Position = UDim2.fromOffset(14, 26)
	modeBtn.Size = UDim2.new(1, -28, 0, 26)
	modeBtn.BackgroundColor3 = BG_ROW
	modeBtn.BorderSizePixel = 0
	modeBtn.Font = Enum.Font.GothamBold
	modeBtn.TextSize = 10
	modeBtn.TextColor3 = TEXT_BRIGHT
	modeBtn.Text = "MODE: MAIN  (tap to switch)"
	modeBtn.AutoButtonColor = false
	modeBtn.Parent = levelPage
	Instance.new("UICorner", modeBtn).CornerRadius = UDim.new(0, 7)
	R.levelModeBtn = modeBtn
	table.insert(R.buttons, modeBtn)

	local gridFrame = Instance.new("Frame")
	gridFrame.Position = UDim2.fromOffset(14, 58)
	gridFrame.Size = UDim2.new(1, -28, 0, 460)
	gridFrame.BackgroundTransparency = 1
	gridFrame.Parent = levelPage
	R.levelGrid = gridFrame

	local levelInput = Instance.new("TextBox")
	levelInput.Position = UDim2.fromOffset(14, 524)
	levelInput.Size = UDim2.new(1, -84, 0, 32)
	levelInput.BackgroundColor3 = BG_ROW
	levelInput.BorderSizePixel = 0
	levelInput.Font = Enum.Font.Code
	levelInput.TextSize = 13
	levelInput.TextColor3 = TEXT_BRIGHT
	levelInput.PlaceholderText = "level # or 12A"
	levelInput.Text = ""
	levelInput.ClearTextOnFocus = false
	levelInput.Parent = levelPage
	Instance.new("UICorner", levelInput).CornerRadius = UDim.new(0, 8)
	R.levelInput = levelInput

	local levelGo = Instance.new("TextButton")
	levelGo.Position = UDim2.new(1, -64, 0, 524)
	levelGo.Size = UDim2.fromOffset(50, 32)
	levelGo.BackgroundColor3 = ACCENT_DIM
	levelGo.BorderSizePixel = 0
	levelGo.Font = Enum.Font.GothamBold
	levelGo.TextSize = 11
	levelGo.TextColor3 = TEXT_BRIGHT
	levelGo.Text = "GO"
	levelGo.AutoButtonColor = false
	levelGo.Parent = levelPage
	Instance.new("UICorner", levelGo).CornerRadius = UDim.new(0, 8)
	R.levelGo = levelGo
	table.insert(R.buttons, levelGo)

	local levelScan = Instance.new("TextButton")
	levelScan.Position = UDim2.fromOffset(14, 562)
	levelScan.Size = UDim2.new(1, -28, 0, 32)
	levelScan.BackgroundColor3 = Color3.fromRGB(60, 80, 120)
	levelScan.BorderSizePixel = 0
	levelScan.Font = Enum.Font.GothamBold
	levelScan.TextSize = 11
	levelScan.TextColor3 = TEXT_BRIGHT
	levelScan.Text = "SCAN REMOTES / HOOK GEM"
	levelScan.AutoButtonColor = false
	levelScan.Parent = levelPage
	Instance.new("UICorner", levelScan).CornerRadius = UDim.new(0, 8)
	R.levelScan = levelScan
	table.insert(R.buttons, levelScan)

	local levelHint = Instance.new("TextLabel")
	levelHint.Position = UDim2.fromOffset(18, 600)
	levelHint.Size = UDim2.new(1, -36, 0, 60)
	levelHint.BackgroundTransparency = 1
	levelHint.Font = Enum.Font.Gotham
	levelHint.TextSize = 10
	levelHint.TextWrapped = true
	levelHint.TextYAlignment = Enum.TextYAlignment.Top
	levelHint.TextColor3 = TEXT_MUTED
	levelHint.Text = "Tap SCAN first — it probes MapService.GetCheckpoints / SelectCheckpoint / SetResurrectionGem and AdminEvents.GetLevels. Use the gem once after scanning to log exact args."
	levelHint.Parent = levelPage

	-- TOOLS
	local toolsPage = R.pages[5]

	local codeBox = Instance.new("TextBox")
	codeBox.Position = UDim2.fromOffset(14, 6); codeBox.Size = UDim2.new(1, -28, 0, 36)
	codeBox.BackgroundColor3 = BG_ROW; codeBox.BorderSizePixel = 0
	codeBox.Font = Enum.Font.Code; codeBox.TextSize = 16; codeBox.TextColor3 = TEXT_BRIGHT
	codeBox.PlaceholderText = "code"; codeBox.Text = CODES[1]; codeBox.ClearTextOnFocus = false
	codeBox.Parent = toolsPage
	Instance.new("UICorner", codeBox).CornerRadius = UDim.new(0, 9)
	R.codeBox = codeBox

	for i, code in ipairs(CODES) do
		local preset = Instance.new("TextButton")
		preset.Position = i == 1 and UDim2.new(0, 14, 0, 46) or UDim2.new(0.5, 5, 0, 46)
		preset.Size = UDim2.new(0.5, -19, 0, 22); preset.BackgroundColor3 = BG_ROW
		preset.BorderSizePixel = 0; preset.Font = Enum.Font.Code; preset.TextSize = 12
		preset.TextColor3 = Color3.fromRGB(180, 210, 240); preset.Text = code
		preset.AutoButtonColor = false; preset.Parent = toolsPage
		Instance.new("UICorner", preset).CornerRadius = UDim.new(0, 7)
		preset.Activated:Connect(function() codeBox.Text = code end)
		table.insert(R.buttons, preset)
	end

	local solveBtn = Instance.new("TextButton")
	solveBtn.Position = UDim2.fromOffset(14, 74); solveBtn.Size = UDim2.new(1, -28, 0, 38)
	solveBtn.BackgroundColor3 = Color3.fromRGB(90, 58, 165); solveBtn.BorderSizePixel = 0
	solveBtn.Font = Enum.Font.GothamBold; solveBtn.TextSize = 12; solveBtn.TextColor3 = TEXT_BRIGHT
	solveBtn.Text = "RUN SOLVER"; solveBtn.AutoButtonColor = false; solveBtn.Parent = toolsPage
	Instance.new("UICorner", solveBtn).CornerRadius = UDim.new(0, 9)
	R.solve = solveBtn
	table.insert(R.buttons, solveBtn)

	local farmBtn = Instance.new("TextButton")
	farmBtn.Position = UDim2.fromOffset(14, 118); farmBtn.Size = UDim2.new(1, -28, 0, 38)
	farmBtn.BackgroundColor3 = Color3.fromRGB(150, 110, 40); farmBtn.BorderSizePixel = 0
	farmBtn.Font = Enum.Font.GothamBold; farmBtn.TextSize = 12; farmBtn.TextColor3 = TEXT_BRIGHT
	farmBtn.Text = "AUTO FARM ICHOR"; farmBtn.AutoButtonColor = false; farmBtn.Parent = toolsPage
	Instance.new("UICorner", farmBtn).CornerRadius = UDim.new(0, 9)
	R.farm = farmBtn
	table.insert(R.buttons, farmBtn)

	local dumpBtn = Instance.new("TextButton")
	dumpBtn.Position = UDim2.fromOffset(14, 162); dumpBtn.Size = UDim2.new(1, -28, 0, 32)
	dumpBtn.BackgroundColor3 = Color3.fromRGB(45, 70, 110); dumpBtn.BorderSizePixel = 0
	dumpBtn.Font = Enum.Font.GothamBold; dumpBtn.TextSize = 11; dumpBtn.TextColor3 = TEXT_BRIGHT
	dumpBtn.Text = "DEBUG DUMP (ESP)"; dumpBtn.AutoButtonColor = false; dumpBtn.Parent = toolsPage
	Instance.new("UICorner", dumpBtn).CornerRadius = UDim.new(0, 8)
	R.dump = dumpBtn
	table.insert(R.buttons, dumpBtn)

	local inspectBtn = Instance.new("TextButton")
	inspectBtn.Position = UDim2.fromOffset(14, 198); inspectBtn.Size = UDim2.new(1, -28, 0, 34)
	inspectBtn.BackgroundColor3 = Color3.fromRGB(110, 60, 140); inspectBtn.BorderSizePixel = 0
	inspectBtn.Font = Enum.Font.GothamBold; inspectBtn.TextSize = 11; inspectBtn.TextColor3 = TEXT_BRIGHT
	inspectBtn.Text = "PUZZLE / LEVER SCANNER"; inspectBtn.AutoButtonColor = false; inspectBtn.Parent = toolsPage
	Instance.new("UICorner", inspectBtn).CornerRadius = UDim.new(0, 8)
	R.inspect = inspectBtn
	table.insert(R.buttons, inspectBtn)

	local hint2 = Instance.new("TextLabel")
	hint2.Position = UDim2.fromOffset(18, 240); hint2.Size = UDim2.new(1, -36, 0, 60)
	hint2.BackgroundTransparency = 1; hint2.Font = Enum.Font.Gotham; hint2.TextSize = 10
	hint2.TextWrapped = true; hint2.TextYAlignment = Enum.TextYAlignment.Top; hint2.TextColor3 = TEXT_MUTED
	hint2.Text = "DEBUG DUMP prints tagged ESP entries. PUZZLE SCANNER searches nearby levers, models, ReplicatedStorage, remotes, clues, and scripts for the answer."
	hint2.Parent = toolsPage

	local divider = Instance.new("Frame")
	divider.AnchorPoint = Vector2.new(0, 1); divider.Position = UDim2.new(0, 14, 1, -36)
	divider.Size = UDim2.new(1, -28, 0, 1); divider.BackgroundColor3 = Color3.fromRGB(42, 46, 58)
	divider.BorderSizePixel = 0; divider.Parent = panel

	R.statusDot = Instance.new("Frame")
	R.statusDot.AnchorPoint = Vector2.new(0, 0.5); R.statusDot.Position = UDim2.new(0, 16, 1, -18)
	R.statusDot.Size = UDim2.fromOffset(8, 8); R.statusDot.BackgroundColor3 = ACCENT
	R.statusDot.BorderSizePixel = 0; R.statusDot.Parent = panel
	Instance.new("UICorner", R.statusDot).CornerRadius = UDim.new(1, 0)

	R.status = Instance.new("TextLabel")
	R.status.AnchorPoint = Vector2.new(0, 0.5); R.status.Position = UDim2.new(0, 30, 1, -18)
	R.status.Size = UDim2.new(1, -74, 0, 18); R.status.BackgroundTransparency = 1
	R.status.Font = Enum.Font.Gotham; R.status.TextSize = 10
	R.status.TextXAlignment = Enum.TextXAlignment.Left; R.status.TextTruncate = Enum.TextTruncate.AtEnd
	R.status.TextColor3 = TEXT_DIM; R.status.Text = "ready"; R.status.Parent = panel

	local reset = Instance.new("TextButton")
	reset.AnchorPoint = Vector2.new(1, 0.5); reset.Position = UDim2.new(1, -10, 1, -18)
	reset.Size = UDim2.fromOffset(38, 24); reset.BackgroundColor3 = BG_SOFT
	reset.BorderSizePixel = 0; reset.Font = Enum.Font.GothamBold; reset.TextSize = 10
	reset.TextColor3 = TEXT_DIM; reset.Text = "RST"; reset.AutoButtonColor = false
	reset.Parent = panel
	Instance.new("UICorner", reset).CornerRadius = UDim.new(0, 7)
	R.reset = reset
	table.insert(R.buttons, reset)

	-- Level grid renderer (dynamic if R.levelsList was populated by SCAN)
	local levelMode = "main"
	local function renderGrid()
		for _, c in ipairs(gridFrame:GetChildren()) do
			if c:IsA("TextButton") then c:Destroy() end
		end

		if R.levelsList and type(R.levelsList) == "table" and next(R.levelsList) ~= nil then
			modeBtn.Text = "MODE: FROM SERVER LIST"
			local idx = 0
			for k, v in pairs(R.levelsList) do
				idx += 1
				if idx > 80 then break end
				local label = tostring(k)
				local value = v
				if type(v) == "table" then
					label = tostring(v.Name or v.Id or v.Level or v.Sublevel or k)
					value = v.Id or v.Level or v.Sublevel or v.Name or k
				end
				local row = math.floor((idx - 1) / 4)
				local col = (idx - 1) % 4
				local b = Instance.new("TextButton")
				b.Position = UDim2.new(col / 4, 0, 0, row * 46)
				b.Size = UDim2.new(1 / 4, -8, 0, 38)
				b.BackgroundColor3 = BG_ROW; b.BorderSizePixel = 0
				b.Font = Enum.Font.GothamBold; b.TextSize = 12; b.TextColor3 = TEXT_BRIGHT
				b.Text = tostring(label); b.AutoButtonColor = false; b.Parent = gridFrame
				Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
				local lvlVal = tostring(value)
				b.Activated:Connect(function() tryTeleportToLevel(lvlVal) end)
			end
			return
		end

		if levelMode == "main" then
			modeBtn.Text = "MODE: MAIN  (tap to switch)"
			for i = 1, 40 do
				local row = math.floor((i - 1) / 4)
				local col = (i - 1) % 4
				local b = Instance.new("TextButton")
				b.Position = UDim2.new(col / 4, 0, 0, row * 46)
				b.Size = UDim2.new(1 / 4, -8, 0, 38)
				b.BackgroundColor3 = BG_ROW; b.BorderSizePixel = 0
				b.Font = Enum.Font.GothamBold; b.TextSize = 13; b.TextColor3 = TEXT_BRIGHT
				b.Text = tostring(i); b.AutoButtonColor = false; b.Parent = gridFrame
				Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
				local lvlStr = tostring(i)
				b.Activated:Connect(function() tryTeleportToLevel(lvlStr) end)
			end
		else
			modeBtn.Text = "MODE: SUB-SUB  (tap to switch)"
			for i = 1, 20 do
				for j, suffix in ipairs({"A", "B"}) do
					local idx = (i - 1) * 2 + (j - 1)
					local row = math.floor(idx / 4)
					local col = idx % 4
					local b = Instance.new("TextButton")
					b.Position = UDim2.new(col / 4, 0, 0, row * 46)
					b.Size = UDim2.new(1 / 4, -8, 0, 38)
					b.BackgroundColor3 = BG_ROW; b.BorderSizePixel = 0
					b.Font = Enum.Font.GothamBold; b.TextSize = 13; b.TextColor3 = TEXT_BRIGHT
					b.Text = tostring(i) .. suffix; b.AutoButtonColor = false; b.Parent = gridFrame
					Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
					local lvlStr = tostring(i) .. suffix
					b.Activated:Connect(function() tryTeleportToLevel(lvlStr) end)
				end
			end
		end
	end
	R.renderLevelGrid = renderGrid

	modeBtn.Activated:Connect(function()
		R.levelsList = nil
		levelMode = (levelMode == "main") and "subsub" or "main"
		renderGrid()
	end)

	levelGo.Activated:Connect(function()
		local txt = levelInput.Text or ""
		if txt ~= "" then tryTeleportToLevel(txt) end
	end)

	levelScan.Activated:Connect(function()
		say("scanning level remotes...")
		task.spawn(function()
			pcall(scanLevelRemotes)
			say("scan printed to console", ACCENT)
		end)
	end)

	renderGrid()

	selectTab(1, true)
	R.paintEsp = paintEsp; R.espRow = espRow
	R.paintFB = paintFB; R.fullbrightRow = fullbrightRow
	R.paintTracer = paintTracer; R.tracerRow = tracerRow
end)

if not buildOk then warn("[PM606] UI build failed: " .. tostring(buildErr)) end
for _, b in ipairs(R.buttons) do animateButton(b) end
print("[PM606] GUI created | parent=" .. parentName .. " | enabled=" .. tostring(gui.Enabled))

local function getViewport()
	local cam = Workspace.CurrentCamera
	return (cam and cam.ViewportSize) or Vector2.new(800, 400)
end

local function clampPanel()
	if not panel then return end
	local vp = getViewport(); local w = panel.Size.X.Offset; local h = panel.Size.Y.Offset
	local pos = panel.Position
	local x = math.clamp(pos.X.Offset, 8, math.max(8, vp.X - w - 8))
	local y = math.clamp(pos.Y.Offset, 8, math.max(8, vp.Y - h - 8))
	if x ~= pos.X.Offset or y ~= pos.Y.Offset then panel.Position = UDim2.fromOffset(x, y) end
end

local function clampFabPos()
	if not fab then return end
	local vp = getViewport()
	local size = fab.AbsoluteSize
	if (not size or size.X < 1) or (fabScale and fabScale.Scale < 0.5) then size = Vector2.new(52, 52) end
	local pos = fab.Position
	local absX = pos.X.Scale * vp.X + pos.X.Offset
	local absY = pos.Y.Scale * vp.Y + pos.Y.Offset
	local left = absX - size.X
	local top = absY - size.Y
	left = math.clamp(left, 8, math.max(8, vp.X - size.X - 8))
	top = math.clamp(top, 8, math.max(8, vp.Y - size.Y - 8))
	fab.Position = UDim2.fromOffset(left + size.X, top + size.Y)
end

local didInitPos = false
local lastVp = Vector2.new()
local function resizeUI()
	local vp = getViewport()
	if vp == lastVp then return end
	lastVp = vp
	local w = math.max(280, math.min(PANEL_W, vp.X - 16))
	local h = math.max(300, math.min(PANEL_H, vp.Y - 16))
	panel.Size = UDim2.fromOffset(w, h)
	if not didInitPos then
		didInitPos = true
		panel.Position = UDim2.fromOffset(math.floor((vp.X - w) / 2), math.max(8, math.min(60, math.floor((vp.Y - h) / 2))))
	end
	clampPanel(); clampFabPos()
end

-- ESP (same as v0.12.0)
local CATS = R.CATS or {}
local VISIBLE = {}
for k in pairs(CATS) do VISIBLE[k] = true end

local SMILER_RULES = {"smiler","smiling","smile","frowner","winner","lord","entity","monster","ghoul","mimic","enemy","killer","chaser","stalker","runner","boss","hostile","nightmare","demon","mob"}
local EXIT_RULES = {"exit","ladder","finish","escape","portal","goal","^end$"}
local WALL_RULES = {"inverted","fake","nocollide","noclip","hidden","ghost","wall","frown","mirror"}
local KEYPAD_RULES = {"keypad","pinpad","numpad","numberpad","keypanel"}
local LEVER_RULES = {"lever","switch","valve","crank","pull"}
local BUTTON_RULES = {"button","btn","press","push","click","activate","trigger","pad","plate","buzzer","bell","toggle"}
local DOOR_RULES = {"door","gate","hatch","shutter","barrier","vent"}
local PROMPT_RULES = {"prompt","interact","use","vending"}
local CONTAINER_RULES = {"buttons","levers","doors","keypads","exits","prompts","switches","controls","triggers","interactables"}

local ESP = { on = false, tagged = {}, models = {}, exitGroups = {}, smilerGroups = {},
	exitParts = {}, keypadParts = {}, byCat = {}, count = 0, limit = 1000, perScan = 400,
	loggedCats = {}, skipCounts = {} }

local function matches(list, text)
	for _, p in ipairs(list) do if text:find(p) then return true end end
	return false
end
local function getAncestorNames(part, levels)
	local names = {}; local anc = part
	for _ = 1, levels or 6 do
		if not anc or not anc.Parent or anc == Workspace then break end
		anc = anc.Parent; table.insert(names, anc.Name)
	end
	return names
end
local function isContainerModel(obj)
	if not (obj:IsA("Model") or obj:IsA("Folder")) then return false end
	local own = obj.Name:lower()
	for _, c in ipairs(CONTAINER_RULES) do if own == c then return true end end
	return false
end

local function getHostileHumanoidModel(obj)
	local anc = obj
	for _ = 1, 10 do
		if not anc or anc == Workspace then break end
		if anc:IsA("Model") and anc ~= LP.Character then
			local hum = anc:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local n = anc.Name:lower()
				if matches(SMILER_RULES, n) then return anc end
				if not n:find("npc") and not n:find("dummy") and not n:find("friendly") then return anc end
			end
		end
		anc = anc.Parent
	end
	return nil
end

local function getSmilerAncestorModel(part) return getHostileHumanoidModel(part) end

local function getExitAncestor(part)
	local anc = part.Parent
	for _ = 1, 8 do
		if not anc or anc == Workspace then break end
		if (anc:IsA("Model") or anc:IsA("Folder")) and not isContainerModel(anc) and matches(EXIT_RULES, anc.Name:lower()) then return anc end
		anc = anc.Parent
	end
	return nil
end

local function classify(part)
	if not part then return nil end
	local own = part.Name:lower()
	local isModel = part:IsA("Model"); local isPart = part:IsA("BasePart")
	if isModel and isContainerModel(part) then return nil end
	if getHostileHumanoidModel(part) then return "smiler" end
	local chain = {}; local anc = part
	for _ = 1, 10 do
		if not anc.Parent or anc == Workspace then break end
		anc = anc.Parent; table.insert(chain, anc.Name:lower())
	end
	local hasClick = part:FindFirstChildOfClass("ClickDetector") ~= nil
	local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
	local canCollideFalse = isPart and part.CanCollide == false

	if matches(SMILER_RULES, own) then return "smiler" end
	for _, n in ipairs(chain) do if matches(SMILER_RULES, n) then return "smiler" end end
	if matches(KEYPAD_RULES, own) then return "keypad" end
	for _, n in ipairs(chain) do if matches(KEYPAD_RULES, n) then return "keypad" end end
	if matches(LEVER_RULES, own) then return "lever" end
	if matches(BUTTON_RULES, own) then return "button" end
	if matches(EXIT_RULES, own) then return "exit" end
	if matches(DOOR_RULES, own) then return "door" end
	if own:find("code") or own:find("digit") then return "code" end
	if matches(PROMPT_RULES, own) then return "prompt" end
	if canCollideFalse and matches(WALL_RULES, own) then return "wall" end

	if hasClick or hasPrompt then
		for _, n in ipairs(chain) do if matches(LEVER_RULES, n) then return "lever" end end
		for _, n in ipairs(chain) do if matches(BUTTON_RULES, n) then return "button" end end
		for _, n in ipairs(chain) do
			if matches(DOOR_RULES, n) then
				if hasClick and isPart and part.Size.Magnitude < 8 then return "button" end
				return "door"
			end
		end
		if hasPrompt then return "prompt" end
		return "button"
	end

	if canCollideFalse then
		for _, n in ipairs(chain) do if matches(WALL_RULES, n) then return "wall" end end
	end
	for _, n in ipairs(chain) do if matches(LEVER_RULES, n) then return "lever" end end
	for _, n in ipairs(chain) do if matches(BUTTON_RULES, n) then return "button" end end
	for _, n in ipairs(chain) do if matches(DOOR_RULES, n) then return "door" end end
	for _, n in ipairs(chain) do if matches(EXIT_RULES, n) then return "exit" end end
	for _, n in ipairs(chain) do if matches(PROMPT_RULES, n) then return "prompt" end end

	if hasPrompt then return "prompt" end
	if hasClick then return "button" end
	return nil
end

local function getExitPartFromModel(model)
	for _, name in ipairs({"Ladder","Bottom","Exit","Tele","Destination","Part"}) do
		local p = model:FindFirstChild(name, true)
		if p and p:IsA("BasePart") then return p end
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function untag(part)
	local data = ESP.tagged[part]
	if not data then return end
	local cat = data.cat
	if cat and ESP.byCat[cat] then ESP.byCat[cat][part] = nil end
	pcall(function()
		if data.box then data.box:Destroy() end
		if data.bill then data.bill:Destroy() end
		if data.hl then data.hl:Destroy() end
	end)
	ESP.tagged[part] = nil
end

local function clearESP()
	for p in pairs(ESP.tagged) do untag(p) end
	ESP.tagged = {}; ESP.models = {}; ESP.exitGroups = {}; ESP.smilerGroups = {}
	ESP.exitParts = {}; ESP.keypadParts = {}; ESP.byCat = {}; ESP.count = 0
	ESP.loggedCats = {}; ESP.skipCounts = {}
end

local DEDUP_RADIUS = { exit = 6, keypad = 8, button = 3.5, lever = 3.5, door = 4, prompt = 3.5, code = 2, smiler = 5 }

local function tooCloseToExisting(part, cat, override)
	local radius = override or DEDUP_RADIUS[cat]
	if not radius then return false end
	local set = ESP.byCat[cat]; if not set then return false end
	for other in pairs(set) do
		if other.Parent and (other.Position - part.Position).Magnitude < radius then return true end
	end
	return false
end

local function tagPart(part, cat)
	if ESP.tagged[part] or not part.Parent or not VISIBLE[cat] then return end
	local info = CATS[cat]; if not info then return end
	if cat == "wall" and getHostileHumanoidModel(part) then return end

	if cat == "prompt" then
		local n = part.Name:lower()
		if n:find("interact") or n:find("prompt") or n:find("use") or n == "part" then
			for _, ep in ipairs(ESP.exitParts) do
				if ep.Parent and (part.Position - ep.Position).Magnitude < 6 then return end
			end
		end
	end

	local exitAnc = getExitAncestor(part)
	if exitAnc and cat ~= "exit" and cat ~= "button" and cat ~= "lever" and cat ~= "keypad" then return end

	if cat == "smiler" then
		local sm = getSmilerAncestorModel(part)
		if sm then
			if ESP.smilerGroups[sm] then return end
			ESP.smilerGroups[sm] = true
		elseif tooCloseToExisting(part, "smiler") then return end
	elseif cat == "exit" then
		if exitAnc then
			if ESP.exitGroups[exitAnc] then return end
			ESP.exitGroups[exitAnc] = true
		elseif tooCloseToExisting(part, "exit", 6) then return end
		table.insert(ESP.exitParts, part)
	elseif cat == "keypad" then
		if tooCloseToExisting(part, "keypad") then return end
		table.insert(ESP.keypadParts, part)
	else
		if tooCloseToExisting(part, cat) then return end
	end

	if not ESP.loggedCats[cat] then
		ESP.loggedCats[cat] = true
		print(string.format("[ESP] First tag: %s (%s) path=%s", cat, part.Name, part:GetFullName()))
	end

	local hl
	local ok = pcall(function()
		hl = Instance.new("Highlight")
		hl.Adornee = part; hl.FillColor = info[1]; hl.OutlineColor = info[1]
		hl.FillTransparency = 0.8; hl.OutlineTransparency = 0.1
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = adornFolder
	end)
	local box
	if not ok or not hl then
		pcall(function()
			box = Instance.new("SelectionBox")
			box.Adornee = part; box.LineThickness = 0.13
			box.Color3 = info[1]; box.SurfaceColor3 = info[1]; box.SurfaceTransparency = 0.85
			box.Parent = adornFolder
		end)
	end

	local bill = Instance.new("BillboardGui")
	bill.Adornee = part; bill.Size = UDim2.fromOffset(140, 32)
	bill.StudsOffsetWorldSpace = Vector3.new(0, (part.Size.Y / 2) + 1.8, 0)
	bill.AlwaysOnTop = true; bill.MaxDistance = 900; bill.Parent = adornFolder

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, 0, 0, 16); nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 12
	nameLbl.TextColor3 = info[1]; nameLbl.TextStrokeTransparency = 0.15
	nameLbl.Text = info[2]; nameLbl.Parent = bill

	local distLbl = Instance.new("TextLabel")
	distLbl.Position = UDim2.fromOffset(0, 15); distLbl.Size = UDim2.new(1, 0, 0, 14)
	distLbl.BackgroundTransparency = 1; distLbl.Font = Enum.Font.Gotham; distLbl.TextSize = 11
	distLbl.TextColor3 = info[1]:Lerp(Color3.new(1,1,1), 0.4)
	distLbl.TextStrokeTransparency = 0.25; distLbl.Text = "0 studs"; distLbl.Parent = bill

	ESP.tagged[part] = {box = box, bill = bill, hl = hl, name = nameLbl, dist = distLbl, cat = cat}
	if not ESP.byCat[cat] then ESP.byCat[cat] = {} end
	ESP.byCat[cat][part] = true
	ESP.count = ESP.count + 1
	part.Destroying:Connect(function() untag(part) end)
end

local function updateCountLabel()
	local c = 0
	for _ in pairs(ESP.tagged) do c = c + 1 end
	ESP.count = c
	if R.espLabel then R.espLabel.Text = "ESP   (" .. c .. ")" end
end

local scanCounter = 0
local MAX_ESP_DIST = 2500
local SCAN_CAP = 150000

local function espScanInternal()
	local ok, descendants = pcall(function() return Workspace:GetDescendants() end)
	if not ok or not descendants then return end
	local root = getRoot(); local rootPos = root and root.Position or nil
	local char = LP.Character
	local charSet
	if char then
		charSet = {}
		local okC, cd = pcall(function() return char:GetDescendants() end)
		if okC and cd then for _, d in ipairs(cd) do charSet[d] = true end end
	end
	local newTags = 0; local seen = 0
	for _, obj in ipairs(descendants) do
		seen = seen + 1
		if seen > SCAN_CAP or newTags >= ESP.perScan or ESP.count >= ESP.limit then break end
		if not (charSet and charSet[obj]) and not (char and obj.Parent == char) then
			if obj:IsA("BasePart") then
				if obj.Size.Magnitude > 0.2 and not ESP.tagged[obj] then
					if not rootPos or (obj.Position - rootPos).Magnitude <= MAX_ESP_DIST then
						local cat = classify(obj)
						if not cat then
							if obj:FindFirstChildOfClass("ProximityPrompt") then cat = "prompt"
							elseif obj:FindFirstChildOfClass("ClickDetector") then cat = "button" end
						end
						if cat then
							local before = ESP.count; pcall(tagPart, obj, cat)
							if ESP.count > before then newTags = newTags + 1 end
						end
					end
				end
			elseif obj:IsA("Model") and not ESP.models[obj] then
				local cat = classify(obj)
				if cat then
					local target = cat == "exit" and getExitPartFromModel(obj)
						or obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
					if target and not ESP.tagged[target] then
						if not rootPos or (target.Position - rootPos).Magnitude <= MAX_ESP_DIST then
							ESP.models[obj] = true
							local before = ESP.count; pcall(tagPart, target, cat)
							if ESP.count > before then newTags = newTags + 1 end
						end
					end
				end
			elseif obj:IsA("ClickDetector") or obj:IsA("ProximityPrompt") then
				local isPrompt = obj:IsA("ProximityPrompt")
				local parent = obj.Parent
				if parent then
					if parent:IsA("BasePart") and not ESP.tagged[parent] then
						if not rootPos or (parent.Position - rootPos).Magnitude <= MAX_ESP_DIST then
							local cat = classify(parent) or (isPrompt and "prompt" or "button")
							local before = ESP.count; pcall(tagPart, parent, cat)
							if ESP.count > before then newTags = newTags + 1 end
						end
					elseif parent:IsA("Model") then
						local target = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
						if target and not ESP.tagged[target] then
							local cat = classify(parent) or (isPrompt and "prompt" or "button")
							local before = ESP.count; pcall(tagPart, target, cat)
							if ESP.count > before then newTags = newTags + 1 end
						end
					end
				end
			elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
				local txt = obj.Text
				if txt and txt:match("^%d$") then
					local anc = obj.Parent; local depth = 0
					while anc and anc ~= Workspace and depth < 4 and not anc:IsA("BasePart") do
						anc = anc.Parent; depth = depth + 1
					end
					if anc and anc:IsA("BasePart") and not ESP.tagged[anc] then
						if not rootPos or (anc.Position - rootPos).Magnitude <= MAX_ESP_DIST then
							local cat = classify(anc) or "code"
							local before = ESP.count; pcall(tagPart, anc, cat)
							if ESP.count > before then newTags = newTags + 1 end
						end
					end
				end
			end
		end
	end
	scanCounter = scanCounter + 1
	local dead = {}
	for p in pairs(ESP.tagged) do
		if not p.Parent or (rootPos and (p.Position - rootPos).Magnitude > MAX_ESP_DIST * 1.2) then
			table.insert(dead, p)
		end
	end
	for _, p in ipairs(dead) do untag(p) end
	updateCountLabel()
end

local function espScan()
	local ok, err = pcall(espScanInternal)
	if not ok then warn("[ESP] scan error: " .. tostring(err)) end
end

local function espLoop()
	while ESP.on do pcall(espScan); task.wait(1.2) end
end

task.spawn(function()
	while true do
		task.wait(0.2)
		if ESP.on then
			local root = getRoot(); local shown = 0
			for part, data in pairs(ESP.tagged) do
				if data.dist and part.Parent then
					if root then data.dist.Text = math.floor((part.Position - root.Position).Magnitude) .. " studs"
					else data.dist.Text = "-" end
					shown = shown + 1
					if shown > 240 then break end
				end
			end
		end
	end
end)

Workspace.ChildAdded:Connect(function()
	if ESP.on then
		task.defer(function() task.wait(0.4); pcall(espScan) end)
	end
end)

local function setESP(on)
	ESP.on = on
	if R.paintEsp then R.paintEsp(on) end
	if R.espLabel then R.espLabel.Text = on and "ESP   (...)" or "ESP" end
	if on then scanCounter = 0; task.spawn(espLoop) else clearESP() end
end

local function toggleCategory(key)
	local on = not VISIBLE[key]; VISIBLE[key] = on
	if R.filterPaint and R.filterPaint[key] then R.filterPaint[key](on) end
	if not on then
		local set = ESP.byCat and ESP.byCat[key]
		if set then
			local list = {}
			for p in pairs(set) do table.insert(list, p) end
			for _, p in ipairs(list) do untag(p) end
		end
		updateCountLabel()
	elseif ESP.on then
		task.spawn(espScan)
	end
end

for key, row in pairs(R.filterRow or {}) do
	row.Activated:Connect(function() toggleCategory(key) end)
end

-- Tracers & rest of features (same as v0.12.0)
local TRACERS = {on = false, lines = {}, running = false}
local HAS_DRAWING = false
do
	local ok, d = pcall(function() return Drawing end)
	if ok and d and d.new then HAS_DRAWING = true end
end

local function clearTracers()
	for _, line in pairs(TRACERS.lines) do pcall(function() line:Remove() end) end
	TRACERS.lines = {}
end

local function updateTracers()
	if not HAS_DRAWING or not TRACERS.on then return end
	local cam = Workspace.CurrentCamera; if not cam then return end
	local vp = cam.ViewportSize; local ox, oy = vp.X / 2, vp.Y / 2
	local camPos = cam.CFrame.Position
	for p, line in pairs(TRACERS.lines) do
		if not ESP.tagged[p] or not p.Parent then
			pcall(function() line:Remove() end); TRACERS.lines[p] = nil
		end
	end
	for part, data in pairs(ESP.tagged) do
		local dist = (part.Position - camPos).Magnitude
		local line = TRACERS.lines[part]
		if dist > 900 then
			if line then line.Visible = false end
		else
			local sp, inFront = cam:WorldToViewportPoint(part.Position)
			local sx, sy = sp.X, sp.Y
			local valid = inFront and sx == sx and sy == sy and math.abs(sx) < 1e6 and math.abs(sy) < 1e6
				and sx >= -16 and sx <= vp.X + 16 and sy >= -16 and sy <= vp.Y + 16
			if valid then
				if not line then
					local ok, nl = pcall(function() return Drawing.new("Line") end)
					if ok and nl then line = nl; line.Thickness = 1; line.Transparency = 0.75; TRACERS.lines[part] = line end
				end
				if line then
					local info = CATS[data.cat]; if info then line.Color = info[1] end
					line.From = Vector2.new(ox, oy)
					line.To = Vector2.new(math.clamp(sx, 0, vp.X), math.clamp(sy, 0, vp.Y))
					line.Visible = true
				end
			elseif line then
				line.Visible = false
			end
		end
	end
end

local function setTracers(on)
	TRACERS.on = on
	if R.paintTracer then R.paintTracer(on) end
	if R.tracerLabel then R.tracerLabel.Text = on and "Tracers   (on)" or "Tracers" end
	if on then
		if not HAS_DRAWING then
			say("Drawing library not available", Color3.fromRGB(232, 100, 100))
			TRACERS.on = false
			if R.paintTracer then R.paintTracer(false) end
			if R.tracerLabel then R.tracerLabel.Text = "Tracers" end
			return
		end
		if not TRACERS.running then
			TRACERS.running = true
			task.spawn(function()
				while TRACERS.on do pcall(updateTracers); task.wait(0.05) end
				TRACERS.running = false
			end)
		end
	else
		clearTracers()
	end
end

-- Smiler scan, auto-interact, X-ray, POV, vending, noclip, hitbox, sword reach, auto-sword, pathfinder, fullbright, keypad solver, puzzle inspector
local SMILER_TRACK = {parts = {}}
local function scanSmilers()
	local found = {}; local ok, desc = pcall(function() return Workspace:GetDescendants() end)
	if not ok or not desc then return end
	local root = getRoot(); local rootPos = root and root.Position or nil
	local seen = 0; local seenParts = {}
	for _, obj in ipairs(desc) do
		seen = seen + 1
		if seen > 150000 then break end
		if obj ~= LP.Character and not obj:IsA("Player") and not obj:IsA("Camera") then
			if obj:IsA("Model") or obj:IsA("BasePart") then
				if getHostileHumanoidModel(obj) or matches(SMILER_RULES, obj.Name:lower()) then
					local part = obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)) or obj
					if part and not seenParts[part] then
						seenParts[part] = true
						if not rootPos or (part.Position - rootPos).Magnitude < 400 then
							table.insert(found, part)
							if #found >= 80 then break end
						end
					end
				end
			end
		end
	end
	SMILER_TRACK.parts = found
end

local function getNearestSmilerDistance()
	local root = getRoot(); if not root then return nil end
	local rp = root.Position; local minD = nil
	for _, p in ipairs(SMILER_TRACK.parts) do
		if p and p.Parent then
			local d = (p.Position - rp).Magnitude
			if not minD or d < minD then minD = d end
		end
	end
	return minD
end

task.spawn(function()
	while true do
		if SETTINGS.autoHaste then pcall(scanSmilers); task.wait(1.0)
		else task.wait(0.4) end
	end
end)

local AUTO_INTERACT = {cooldowns = {}}
local function autoInteractLoop()
	local root = getRoot(); if not root then return end
	local ok, parts = pcall(function() return Workspace:GetPartBoundsInRadius(root.Position, 14) end)
	if not ok or not parts then return end
	local triggered = 0
	for _, part in ipairs(parts) do
		if part and part.Parent and triggered < 4 then
			local cat = classify(part)
			if cat ~= "keypad" and cat ~= "code" and cat ~= "exit" then
				local pr = part:FindFirstChildOfClass("ProximityPrompt")
				if pr and pr.Enabled then
					local now = tick()
					if now - (AUTO_INTERACT.cooldowns[pr] or 0) > 1.5 then
						AUTO_INTERACT.cooldowns[pr] = now; triggered = triggered + 1
						task.spawn(function()
							pcall(function()
								pr:InputHoldBegin(); task.wait((pr.HoldDuration or 0) + 0.05); pr:InputHoldEnd()
							end)
						end)
					end
				end
				local cd = part:FindFirstChildOfClass("ClickDetector")
				if cd then
					local now = tick()
					if now - (AUTO_INTERACT.cooldowns[cd] or 0) > 1.5 then
						AUTO_INTERACT.cooldowns[cd] = now; triggered = triggered + 1
						pcall(click, cd)
					end
				end
			end
		end
	end
end

task.spawn(function()
	while true do
		task.wait(0.35)
		if SETTINGS.autoInteract and not busy then pcall(autoInteractLoop) end
	end
end)

local XRAY = {on = false, tagged = {}, running = false}
local XRAY_RULES = {"fake","inverted","ghost","nocollide","noclip","hidden","frown","mirror","secret","passage"}
local function isFakeWallPart(part)
	if getHostileHumanoidModel(part) then return false end
	local own = part.Name:lower()
	if matches(XRAY_RULES, own) then return true end
	if part.CanCollide == false and own:find("wall") then return true end
	local anc = part.Parent
	for _ = 1, 4 do
		if not anc or anc == Workspace then break end
		if matches(XRAY_RULES, anc.Name:lower()) then return true end
		if anc.Name:lower():find("wall") then return true end
		anc = anc.Parent
	end
	return false
end
local function clearXray()
	for part, data in pairs(XRAY.tagged) do
		pcall(function()
			if data.hl then data.hl:Destroy() end
			if part.Parent and data.oldLTM ~= nil then part.LocalTransparencyModifier = data.oldLTM end
		end)
	end
	XRAY.tagged = {}
end
local function xrayScan()
	if not XRAY.on then return end
	local root = getRoot(); local rp = root and root.Position
	local ok, desc = pcall(function() return Workspace:GetDescendants() end)
	if not ok or not desc then return end
	local seen = 0
	for _, obj in ipairs(desc) do
		seen = seen + 1
		if seen > 150000 then break end
		if obj:IsA("BasePart") and not XRAY.tagged[obj] and (not rp or (obj.Position - rp).Magnitude < 450) then
			if isFakeWallPart(obj) then
				local hl = Instance.new("Highlight")
				hl.Name = "XRayHL"; hl.Adornee = obj
				hl.FillColor = Color3.fromRGB(255, 80, 220)
				hl.OutlineColor = Color3.fromRGB(255, 120, 255)
				hl.FillTransparency = 0.75; hl.OutlineTransparency = 0
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent = adornFolder
				local oldLTM = obj.LocalTransparencyModifier
				pcall(function() obj.LocalTransparencyModifier = 0.35 end)
				XRAY.tagged[obj] = {hl = hl, oldLTM = oldLTM}
			end
		end
	end
	for part, data in pairs(XRAY.tagged) do
		if not part.Parent or (rp and (part.Position - rp).Magnitude > 520) then
			pcall(function()
				if data.hl then data.hl:Destroy() end
				if part.Parent and data.oldLTM ~= nil then part.LocalTransparencyModifier = data.oldLTM end
			end)
			XRAY.tagged[part] = nil
		end
	end
end
local function setFakeWallXray(on)
	XRAY.on = on; SETTINGS.fakeWallXray = on
	if R.paintXray then R.paintXray(on) end
	if on then
		if not XRAY.running then
			XRAY.running = true
			task.spawn(function()
				while XRAY.on do pcall(xrayScan); task.wait(1.3) end
				clearXray(); XRAY.running = false
			end)
		end
		task.spawn(xrayScan)
		say("fake wall xray on", Color3.fromRGB(255, 120, 255))
	else
		clearXray(); say("fake wall xray off")
	end
end

local TPOV = {old = nil}
local function applyThirdPerson()
	pcall(function()
		if LP.CameraMode ~= Enum.CameraMode.Classic then LP.CameraMode = Enum.CameraMode.Classic end
		if LP.CameraMinZoomDistance < 4 then LP.CameraMinZoomDistance = 4 end
		if LP.CameraMaxZoomDistance < 14 then LP.CameraMaxZoomDistance = 14 end
	end)
end
local function setThirdPerson(on)
	SETTINGS.thirdPerson = on
	if on then
		if not TPOV.old then
			TPOV.old = {mode = LP.CameraMode, min = LP.CameraMinZoomDistance, max = LP.CameraMaxZoomDistance}
		end
		applyThirdPerson()
		if R.paintPov then R.paintPov(true) end
		say("third person on", Color3.fromRGB(120, 220, 255))
	else
		if TPOV.old then
			pcall(function()
				LP.CameraMode = TPOV.old.mode
				LP.CameraMinZoomDistance = TPOV.old.min
				LP.CameraMaxZoomDistance = TPOV.old.max
			end)
			TPOV.old = nil
		end
		if R.paintPov then R.paintPov(false) end
		say("third person off")
	end
end
task.spawn(function()
	while true do
		task.wait(0.4)
		if SETTINGS.thirdPerson then pcall(applyThirdPerson) end
	end
end)

local HASTE_ITEM_RULES = {"haste","speed","sprint","energy","boost","cola","soda","drink","coffee","espresso"}
local HEAL_ITEM_RULES = {"heal","health","med","medkit","bandage","soda","drink","potion","regen","healthkit","firstaid","apple"}
local ITEM_AUTO = {last = {haste = 0, heal = 0}, cooldown = 2.5}
local function findItemByKind(kind)
	local rules = kind == "haste" and HASTE_ITEM_RULES or HEAL_ITEM_RULES
	local containers = {LP:FindFirstChild("Backpack"), LP.Character}
	for _, cont in ipairs(containers) do
		if cont then
			for _, obj in ipairs(cont:GetChildren()) do
				if matches(rules, obj.Name:lower()) then return obj end
			end
		end
	end
	return nil
end
local function useInventoryItem(obj)
	if not obj or not obj.Parent or not obj:IsA("Tool") then return false end
	local hum = getHum(); if not hum then return false end
	local ok = pcall(function()
		if obj.Parent ~= LP.Character then obj.Parent = LP.Character end
	end)
	if not ok then return false end
	task.wait(0.1)
	pcall(function() if obj.Activate then obj:Activate() end end)
	return true
end
local function findVendingByKind(kind)
	local root = getRoot(); if not root then return nil end
	local ok, parts = pcall(function() return Workspace:GetPartBoundsInRadius(root.Position, 24) end)
	if not ok or not parts then return nil end
	local rules = kind == "haste" and HASTE_ITEM_RULES or HEAL_ITEM_RULES
	for _, part in ipairs(parts) do
		if part and part.Parent then
			local own = part.Name:lower()
			local pn = part.Parent and part.Parent.Name:lower() or ""
			if own:find("vend") or own:find("soda") or own:find("drink") or pn:find("vend") then
				local prompt = part:FindFirstChildOfClass("ProximityPrompt")
				local cd = part:FindFirstChildOfClass("ClickDetector")
				if prompt or cd then
					local ptext = own .. " " .. pn
					if prompt then pcall(function() ptext = ptext .. " " .. (prompt.ActionText or "") .. " " .. (prompt.ObjectText or "") end) end
					if matches(rules, ptext) or matches(rules, own) then return part, prompt, cd end
				end
			end
		end
	end
	return nil
end
local function tryUseKind(kind)
	local now = tick()
	if now - (ITEM_AUTO.last[kind] or 0) <= ITEM_AUTO.cooldown then return false end
	ITEM_AUTO.last[kind] = now
	local item = findItemByKind(kind)
	if item and useInventoryItem(item) then
		print("[AUTO] used " .. kind .. " item: " .. item.Name); return true
	end
	local part, prompt, cd = findVendingByKind(kind)
	if part then
		if prompt then
			task.spawn(function() pcall(function() prompt:InputHoldBegin(); task.wait((prompt.HoldDuration or 0) + 0.05); prompt:InputHoldEnd() end) end)
			print("[AUTO] used nearby vending for " .. kind .. ": " .. part.Name); return true
		elseif cd then
			pcall(click, cd)
			print("[AUTO] clicked nearby vending for " .. kind .. ": " .. part.Name); return true
		end
	end
	return false
end
task.spawn(function()
	while true do
		task.wait(0.25)
		local hum = getHum()
		if hum then
			if SETTINGS.autoHaste then
				local d = getNearestSmilerDistance()
				if d and d <= SMILER_NEAR_RANGE then tryUseKind("haste") end
			end
			if SETTINGS.autoHeal and hum.Health <= SETTINGS.healThreshold then tryUseKind("heal") end
		end
	end
end)

local function applyNoclip()
	local char = LP.Character; if not char then return end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			if NOCLIP.saved[d] == nil then NOCLIP.saved[d] = d.CanCollide end
			if d.CanCollide then pcall(function() d.CanCollide = false end) end
		end
	end
end
local function restoreNoclip()
	for part, orig in pairs(NOCLIP.saved) do
		if part and part.Parent then pcall(function() part.CanCollide = orig end) end
	end
	NOCLIP.saved = {}
end
local function setNoclip(on)
	NOCLIP.on = on
	if R.paintNoclip then R.paintNoclip(on) end
	if on then
		if not NOCLIP.running then
			NOCLIP.running = true
			task.spawn(function()
				while NOCLIP.on do pcall(applyNoclip); task.wait(0.15) end
				restoreNoclip(); NOCLIP.running = false
			end)
		end
		pcall(applyNoclip); say("noclip on", Color3.fromRGB(120, 220, 255))
	else
		restoreNoclip(); say("noclip off")
	end
end

local HITBOX_LEGEND = {
	boss = {Color3.fromRGB(255, 60, 60), "BOSS"},
	smiler = {Color3.fromRGB(255, 100, 200), "SMILER"},
	player = {Color3.fromRGB(60, 255, 120), "PLAYER"},
	npc = {Color3.fromRGB(255, 220, 60), "NPC"},
	custom = {Color3.fromRGB(60, 220, 255), "HITBOX"},
	sword = {Color3.fromRGB(255, 255, 255), "SWORD"},
}
local function hitboxCategoryForModel(model)
	if model == LP.Character then return "player" end
	local n = model.Name:lower()
	if n:find("smiler") or n:find("smiling") or n:find("frowner") or n:find("entity") or n:find("winner") then return "smiler" end
	if n:find("smiling") or n:find("winner") or n:find("lord") or n:find("boss") then return "boss" end
	if model:FindFirstChildOfClass("Humanoid") then return "npc" end
	return nil
end
local function removeHitbox(part)
	local data = HITBOX.tagged[part]; if not data then return end
	pcall(function() if data.box then data.box:Destroy() end end)
	HITBOX.tagged[part] = nil
end
local function clearHitboxes()
	for part in pairs(HITBOX.tagged) do removeHitbox(part) end
	HITBOX.tagged = {}
end
local function addHitboxBox(part, category)
	if HITBOX.tagged[part] then return end
	local info = HITBOX_LEGEND[category]; if not info then return end
	local box
	local ok = pcall(function()
		box = Instance.new("BoxHandleAdornment")
		box.Name = "PM606_Hitbox_" .. category; box.Adornee = part; box.AlwaysOnTop = true
		box.Color3 = info[1]; box.Transparency = 0.75
		box.Size = part.Size + Vector3.new(0.15, 0.15, 0.15)
		box.SizeRelativeToAdornee = false; box.ZIndex = 10; box.Parent = adornFolder
	end)
	if not ok or not box then
		pcall(function()
			box = Instance.new("SelectionBox")
			box.Name = "PM606_Hitbox_" .. category; box.Adornee = part
			box.LineThickness = 0.08; box.Color3 = info[1]; box.SurfaceColor3 = info[1]
			box.SurfaceTransparency = 0.8; box.Parent = adornFolder
		end)
	end
	if box then HITBOX.tagged[part] = {box = box, cat = category} end
end
local function hitboxScan()
	if not HITBOX.on then return end
	local seen = {}
	local ok, desc = pcall(function() return Workspace:GetDescendants() end)
	if not ok or not desc then return end
	local root = getRoot(); local rootPos = root and root.Position or nil
	for _, obj in ipairs(desc) do
		if obj:IsA("Model") then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local cat = hitboxCategoryForModel(obj)
				if cat then
					for _, p in ipairs(obj:GetDescendants()) do
						if p:IsA("BasePart") then
							local n = p.Name:lower()
							local isBody = n == "humanoidrootpart" or n == "head" or n == "torso"
								or n == "upper torso" or n == "lower torso" or n:find("arm") or n:find("leg")
							if isBody then
								if not rootPos or (p.Position - rootPos).Magnitude <= 500 then addHitboxBox(p, cat); seen[p] = true end
							elseif (p.Transparency > 0.9 or p.CanCollide == false) and p.Size.Magnitude > 1 then
								local pn = p.Name:lower()
								if pn:find("hitbox") or pn:find("hurtbox") or pn:find("hit") or pn:find("box") then
									if not rootPos or (p.Position - rootPos).Magnitude <= 500 then addHitboxBox(p, "custom"); seen[p] = true end
								end
							end
						end
					end
				end
			end
		end
	end
	for _, obj in ipairs(desc) do
		if obj:IsA("BasePart") then
			local n = obj.Name:lower()
			if n:find("hitbox") or n:find("hurtbox") then
				if not rootPos or (obj.Position - rootPos).Magnitude <= 500 then addHitboxBox(obj, "custom"); seen[obj] = true end
			end
		end
	end
	local sword = getSwordCached()
	if sword then
		local blade = getSwordBlade(sword)
		if blade then addHitboxBox(blade, "sword"); seen[blade] = true end
	end
	local dead = {}
	for part in pairs(HITBOX.tagged) do
		if not part.Parent or not seen[part] or (rootPos and (part.Position - rootPos).Magnitude > 600) then table.insert(dead, part) end
	end
	for _, part in ipairs(dead) do removeHitbox(part) end
end
local function setHitboxViewer(on)
	HITBOX.on = on
	if R.paintHitbox then R.paintHitbox(on) end
	if on then
		if not HITBOX.running then
			HITBOX.running = true
			task.spawn(function()
				while HITBOX.on do pcall(hitboxScan); task.wait(0.8) end
				clearHitboxes(); HITBOX.running = false
			end)
		end
		task.spawn(hitboxScan); say("hitbox viewer on", Color3.fromRGB(100, 220, 255))
	else
		clearHitboxes(); say("hitbox viewer off")
	end
end

local function findLongestAxis(size)
	local len, axis = size.X, 1
	if size.Y > len then len, axis = size.Y, 2 end
	if size.Z > len then len, axis = size.Z, 3 end
	return axis, len
end
local function addStudsAlongLongestAxis(size, studs)
	local axis = findLongestAxis(size)
	if axis == 1 then return Vector3.new(size.X + studs, size.Y, size.Z)
	elseif axis == 2 then return Vector3.new(size.X, size.Y + studs, size.Z)
	else return Vector3.new(size.X, size.Y, size.Z + studs) end
end
local function applyReachToSword(sword)
	if not sword then return end
	local hitPart = findSwordHitPart(sword); if not hitPart then return end
	if not SWORD_REACH.saved[hitPart] then SWORD_REACH.saved[hitPart] = {originalSize = hitPart.Size} end
	local orig = SWORD_REACH.saved[hitPart].originalSize
	local newSize = addStudsAlongLongestAxis(orig, SWORD_REACH.extraStuds)
	if hitPart.Size ~= newSize then pcall(function() hitPart.Size = newSize end) end
end
applyReachToAllSwords = function()
	local char = LP.Character; local bp = LP:FindFirstChild("Backpack")
	for _, cont in ipairs({char, bp}) do
		if cont then
			for _, obj in ipairs(cont:GetChildren()) do
				if obj:IsA("Tool") and obj.Name:lower():find("sword") then applyReachToSword(obj) end
			end
		end
	end
end
local function restoreReachAll()
	for part, data in pairs(SWORD_REACH.saved) do
		if part and part.Parent then pcall(function() part.Size = data.originalSize end) end
	end
	SWORD_REACH.saved = {}
end
local function cleanupReachSaved()
	for part in pairs(SWORD_REACH.saved) do
		if not part or not part.Parent then SWORD_REACH.saved[part] = nil end
	end
end
local function swordReachLoop()
	while SWORD_REACH.enabled do pcall(applyReachToAllSwords); pcall(cleanupReachSaved); task.wait(0.25) end
end
local function setSwordReach(on)
	SWORD_REACH.enabled = on
	if R.paintReach then R.paintReach(on) end
	if on then
		if not SWORD_REACH.running then
			SWORD_REACH.running = true
			task.spawn(function() pcall(swordReachLoop); SWORD_REACH.running = false end)
		end
		pcall(applyReachToAllSwords)
		say("manual sword reach on (+" .. SWORD_REACH.extraStuds .. " st)", Color3.fromRGB(255, 210, 60))
	else
		restoreReachAll(); say("manual sword reach off")
	end
end

local function autoSwordStep()
	local char = LP.Character; if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root then return end
	local boss = getBossCached(); if not boss then return end
	local sword = getSwordCached(); if not sword then return end
	if sword.Parent ~= char then
		pcall(function()
			if hum:FindFirstChildOfClass("Tool") then hum:UnequipTools() end
			hum:EquipTool(sword)
		end)
		task.wait(0.1)
	end
	if sword.Parent ~= char then return end
	local blade = getSwordBlade(sword)
	local bossCenter, bossSize = getBossBoundsCached(boss)
	if not bossCenter or not bossSize then return end
	local pad = AUTO_SWORD.pad; local bladeHalf = bladeHalfLength(blade)
	local inRange = isInsideBounds(root.Position, bossCenter, bossSize, pad)
	if not inRange and blade then inRange = isInsideBounds(blade.Position, bossCenter, bossSize, pad + bladeHalf) end
	if inRange then
		local now = os.clock()
		if now - AUTO_SWORD.lastSwing >= AUTO_SWORD.minDelay and sword.Enabled then
			pcall(function() sword:Activate() end)
			AUTO_SWORD.lastSwing = now
		end
	end
end
local function autoSwordLoop()
	while AUTO_SWORD.enabled do pcall(autoSwordStep); task.wait(0.05) end
end
local function setAutoSword(on)
	AUTO_SWORD.enabled = on
	if R.paintSword then R.paintSword(on) end
	if on then
		if not AUTO_SWORD.running then
			AUTO_SWORD.running = true
			task.spawn(function() pcall(autoSwordLoop); AUTO_SWORD.running = false end)
		end
		say("smart auto-sword on", Color3.fromRGB(255, 210, 60))
	else
		say("smart auto-sword off")
	end
end

local function getPathTarget()
	local root = getRoot(); if not root then return nil end
	local rp = root.Position
	local best, bestD = nil, math.huge
	for part, data in pairs(ESP.tagged) do
		if data.cat == "exit" and part.Parent then
			local d = (part.Position - rp).Magnitude
			if d < bestD then best, bestD = part, d end
		end
	end
	if best then return best end
	local res = scanForExits()
	if #res > 0 then return res[1].part end
	return nil
end
local function clearPathLines()
	for _, line in pairs(PATHFINDER.lines) do pcall(function() line:Remove() end) end
	PATHFINDER.lines = {}
end
local function computePath(target)
	local root = getRoot(); local hum = getHum()
	if not root or not hum or not target then return false end
	local ok, path = pcall(function()
		local p = PathfindingService:CreatePath({
			AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 3,
		})
		p:ComputeAsync(root.Position, target.Position)
		return p
	end)
	if not ok or not path then return false end
	local sOk, status = pcall(function() return path.Status end)
	if not sOk or status ~= Enum.PathStatus.Success then return false end
	local wOk, waypoints = pcall(function() return path:GetWaypoints() end)
	if not wOk or not waypoints or #waypoints < 2 then return false end
	if #waypoints > 60 then
		local trimmed = {}
		for i = 1, 60 do trimmed[i] = waypoints[i] end
		trimmed[#trimmed + 1] = waypoints[#waypoints]
		waypoints = trimmed
	end
	PATHFINDER.waypoints = waypoints
	return true
end
local function updatePathLines()
	if not HAS_DRAWING or not PATHFINDER.on then return end
	local cam = Workspace.CurrentCamera; if not cam then return end
	local vp = cam.ViewportSize
	local wps = PATHFINDER.waypoints
	local needed = math.max(0, #wps - 1)
	for i = #PATHFINDER.lines, needed + 1, -1 do
		pcall(function() PATHFINDER.lines[i]:Remove() end)
		PATHFINDER.lines[i] = nil
	end
	for i = 1, needed do
		local line = PATHFINDER.lines[i]
		if not line then
			local ok, nl = pcall(function() return Drawing.new("Line") end)
			if ok and nl then
				line = nl; line.Thickness = 2; line.Transparency = 0.45
				line.Color = Color3.fromRGB(120, 255, 200); PATHFINDER.lines[i] = line
			end
		end
		if line then
			local a = wps[i].Position; local b = wps[i + 1].Position
			local sa, inA = cam:WorldToViewportPoint(a)
			local sb, inB = cam:WorldToViewportPoint(b)
			local validA = inA and sa.X == sa.X and sa.Y == sa.Y and math.abs(sa.X) < 1e6 and math.abs(sa.Y) < 1e6
			local validB = inB and sb.X == sb.X and sb.Y == sb.Y and math.abs(sb.X) < 1e6 and math.abs(sb.Y) < 1e6
			if validA and validB then
				line.From = Vector2.new(math.clamp(sa.X, 0, vp.X), math.clamp(sa.Y, 0, vp.Y))
				line.To = Vector2.new(math.clamp(sb.X, 0, vp.X), math.clamp(sb.Y, 0, vp.Y))
				line.Visible = true
			else
				line.Visible = false
			end
		end
	end
end
local function setPathfinder(on)
	PATHFINDER.on = on
	if R.paintPathfinder then R.paintPathfinder(on) end
	if on then
		if not HAS_DRAWING then
			say("Drawing library not available", Color3.fromRGB(232, 100, 100))
			PATHFINDER.on = false
			if R.paintPathfinder then R.paintPathfinder(false) end
			return
		end
		if not PATHFINDER.running then
			PATHFINDER.running = true
			task.spawn(function()
				while PATHFINDER.on do
					local root = getRoot(); local target = getPathTarget(); local now = os.clock()
					if root and target then
						local need = (now - (PATHFINDER.lastCompute or 0) > 1.5)
							or (PATHFINDER.target ~= target)
							or (PATHFINDER.lastStart and (root.Position - PATHFINDER.lastStart).Magnitude > 8)
						if need then
							PATHFINDER.target = target; PATHFINDER.lastCompute = now; PATHFINDER.lastStart = root.Position
							local ok = computePath(target)
							if not ok then PATHFINDER.waypoints = {{Position = root.Position},{Position = target.Position}} end
						end
					else
						PATHFINDER.waypoints = {}
					end
					pcall(updatePathLines); task.wait(0.1)
				end
				clearPathLines(); PATHFINDER.waypoints = {}; PATHFINDER.running = false
			end)
		end
		say("pathfinder on", Color3.fromRGB(120, 255, 200))
	else
		clearPathLines(); PATHFINDER.waypoints = {}; say("pathfinder off")
	end
end

local FB = {on = false, old = {}}
local function setFullbright(on)
	FB.on = on
	if R.paintFB then R.paintFB(on) end
	if on then
		FB.old.Ambient = Lighting.Ambient; FB.old.Brightness = Lighting.Brightness
		FB.old.ClockTime = Lighting.ClockTime; FB.old.FogEnd = Lighting.FogEnd
		FB.old.GlobalShadows = Lighting.GlobalShadows
		Lighting.Ambient = Color3.fromRGB(180, 180, 180); Lighting.Brightness = 2.4
		Lighting.ClockTime = 14; Lighting.FogEnd = 100000; Lighting.GlobalShadows = false
	elseif FB.old.Ambient then
		Lighting.Ambient = FB.old.Ambient; Lighting.Brightness = FB.old.Brightness
		Lighting.ClockTime = FB.old.ClockTime; Lighting.FogEnd = FB.old.FogEnd
		Lighting.GlobalShadows = FB.old.GlobalShadows
	end
end

local function findKeypadPart()
	local root = getRoot(); local best, bestDist = nil, math.huge
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and matches(KEYPAD_RULES, obj.Name:lower()) then
			local d = root and (obj.Position - root.Position).Magnitude or 0
			if d < bestDist then best, bestDist = obj, d end
		end
	end
	return best
end
local function fallbackKeypad()
	local root = getRoot(); if not root then return nil end
	local best, bestDist = nil, nil
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ClickDetector") and d.Parent and d.Parent:IsA("BasePart") then
			local dist = (d.Parent.Position - root.Position).Magnitude
			if not bestDist or dist < bestDist then best, bestDist = d.Parent, dist end
		end
	end
	return best
end
local function keypadDetectors(pad)
	local list = {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ClickDetector") and d.Parent and d.Parent:IsA("BasePart") then
			if (d.Parent.Position - pad.Position).Magnitude <= 16 then table.insert(list, d) end
		end
	end
	return list
end
local function buildDigitMap(pad, detectors)
	local map, spare = {}, {}
	for _, d in ipairs(detectors) do
		local digit = d.Parent.Name:match("%d")
		if digit and not map[digit] then map[digit] = d else table.insert(spare, d) end
	end
	if next(map) then return map, spare[1] end
	local right, up = pad.CFrame.RightVector, pad.CFrame.UpVector
	table.sort(detectors, function(a, b)
		local la, lb = a.Parent.Position - pad.Position, b.Parent.Position - pad.Position
		local ua, ub = la:Dot(up), lb:Dot(up)
		if math.abs(ua - ub) > 0.55 then return ua > ub end
		return la:Dot(right) < lb:Dot(right)
	end)
	local layout = {"7","8","9","4","5","6","1","2","3"}
	for i, d in ipairs(detectors) do
		if i <= 9 then map[layout[i]] = d else table.insert(spare, d) end
	end
	return map, spare[1]
end
local function doorStillClosed(pad)
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and obj.Name:lower():find("door") then
			if (obj.Position - pad.Position).Magnitude < 50 and obj.Transparency < 0.85 and obj.CanCollide then return true end
		end
	end
	return false
end
local function enterCode(code)
	code = tostring(code):gsub("%D", "")
	if code == "" then return false, "empty code" end
	if not fireclickdetector then return false, "no fireclickdetector" end
	local pad = findKeypadPart() or fallbackKeypad()
	if not pad then return false, "keypad not found" end
	local root = getRoot(); if not root then return false, "no character" end
	local dir = root.Position - pad.Position; dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 1 then dir = pad.CFrame.LookVector end
	dir = dir.Unit
	pcall(function() LP:RequestStreamAroundAsync(pad.Position, 0.5) end)
	snapTo(CFrame.new(pad.Position + dir * 5.2 + Vector3.new(0, 1.1, 0), pad.Position))
	task.wait(0.32)
	local map, confirm = buildDigitMap(pad, keypadDetectors(pad))
	local missing = {}
	for i = 1, #code do
		local ch = code:sub(i, i)
		if not map[ch] then table.insert(missing, ch) end
	end
	if #missing > 0 then return false, "missing keys: " .. table.concat(missing, ",") end
	for i = 1, #code do click(map[code:sub(i, i)]); task.wait(0.28) end
	if confirm then task.wait(0.12); click(confirm) end
	return true, code
end
local function solveKeypad(code)
	local ok, label = enterCode(code)
	if not ok then return false, label end
	task.wait(1.35)
	local pad = findKeypadPart() or fallbackKeypad()
	if pad and not doorStillClosed(pad) then return true, "door open (" .. label .. ")" end
	for _, alt in ipairs(CODES) do
		if alt ~= label then
			say("retrying " .. alt .. "...", Color3.fromRGB(210, 190, 120))
			local ok2, label2 = enterCode(alt)
			if ok2 then
				task.wait(1.35)
				local pad2 = findKeypadPart() or fallbackKeypad()
				if pad2 and not doorStillClosed(pad2) then return true, "door open (" .. label2 .. ")" end
			end
		end
	end
	return false, "code entered, door unchanged"
end

local INSPECT_KEYWORDS = {
	"lever","switch","puzzle","combo","sequence","solve","answer","target",
	"correct","solution","valve","crank","dial","keypad","code","button",
	"submit","check","password","pin","digit","state","pressed"
}
local function hasInspectKeyword(name)
	if not name then return false end
	local n = tostring(name):lower()
	for _, k in ipairs(INSPECT_KEYWORDS) do if n:find(k, 1, true) then return true end end
	return false
end
local function dumpAttrs(obj, prefix)
	if not obj then return end
	local ok, attrs = pcall(function() return obj:GetAttributes() end)
	if not ok or not attrs then return end
	for k, v in pairs(attrs) do print(string.format("[INSPECT] %s attr %s = %s", prefix, tostring(k), tostring(v))) end
end
local function dumpValues(container, prefix, maxCount)
	if not container then return end
	maxCount = maxCount or 30; local count = 0
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("ValueBase") then
			count += 1
			if count <= maxCount then print(string.format("[INSPECT] %s value %s %s = %s", prefix, d.ClassName, d.Name, tostring(d.Value))) end
		end
	end
	if count > maxCount then print(string.format("[INSPECT] %s ... (%d more values omitted)", prefix, count - maxCount)) end
end
local function dumpSounds(container, prefix)
	if not container then return end
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("Sound") then print(string.format("[INSPECT] %s sound %s SoundId=%s Playing=%s", prefix, d.Name, tostring(d.SoundId), tostring(d.Playing))) end
	end
end
local function dumpVisuals(container, prefix, limit)
	if not container then return end
	limit = limit or 25; local shown = 0
	for _, d in ipairs(container:GetDescendants()) do
		if shown >= limit then break end
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			local t = d.Text
			if t and #t > 0 then shown += 1; print(string.format("[INSPECT] %s text [%s] %s -> %s", prefix, d.ClassName, t, d:GetFullName())) end
		elseif d:IsA("Decal") or d:IsA("Texture") then
			shown += 1; print(string.format("[INSPECT] %s decal [%s] %s -> %s", prefix, d.ClassName, tostring(d.Texture), d:GetFullName()))
		end
	end
end
local function tryReadScript(obj)
	if not obj then return end
	local okDec, dec = pcall(function() return decompile and decompile(obj) end)
	if okDec and dec and type(dec) == "string" then
		print("[INSPECT]   decompiled length=" .. #dec)
		local lines = {}
		for line in dec:gmatch("[^\r\n]+") do table.insert(lines, line) end
		local matched = 0
		for _, line in ipairs(lines) do
			if hasInspectKeyword(line) or line:find("%d%d%d") or line:find("solution") or line:find("answer") then
				matched += 1
				if matched <= 40 then print("[INSPECT]   SRC: " .. line) end
			end
		end
		if matched > 40 then print("[INSPECT]   ... (" .. (matched - 40) .. " more matching lines)") end
		return
	end
	local okByte, bytecode = pcall(function() return getscriptbytecode and getscriptbytecode(obj) end)
	if okByte and bytecode then print("[INSPECT]   bytecode length=" .. #tostring(bytecode)) end
end
local function inspectPuzzle()
	local t0 = tick()
	print("[INSPECT] ================ PUZZLE / LEVER SCAN ================")
	local root = getRoot(); if not root then print("[INSPECT] no character root"); return end
	local rp = root.Position
	print(string.format("[INSPECT] player pos = %s", tostring(rp)))
	local seenObjs = {}
	local function markSeen(o)
		if seenObjs[o] then return false end
		seenObjs[o] = true; return true
	end
	local okB, nearby = pcall(function() return Workspace:GetPartBoundsInRadius(rp, 60) end)
	if okB and nearby then
		print(string.format("[INSPECT] nearby parts (60 st): %d", #nearby))
		for _, part in ipairs(nearby) do
			if part:IsA("BasePart") then
				local ownKw = hasInspectKeyword(part.Name)
				local hasClick = part:FindFirstChildOfClass("ClickDetector") ~= nil
				local hasPrompt = part:FindFirstChildOfClass("ProximityPrompt") ~= nil
				local parentModel = part.Parent
				local parentKw = parentModel and hasInspectKeyword(parentModel.Name)
				if (ownKw or hasClick or hasPrompt or parentKw) and markSeen(part) then
					print(string.format("[INSPECT] PART %s [%s] pos=%s rot=%s size=%s collide=%s transp=%.2f",
						part:GetFullName(), part.ClassName, tostring(part.Position), tostring(part.Orientation),
						tostring(part.Size), tostring(part.CanCollide), part.Transparency))
					dumpAttrs(part, "part")
					if part.Parent and part.Parent ~= Workspace then dumpAttrs(part.Parent, "parent(" .. part.Parent.Name .. ")") end
					local cd = part:FindFirstChildOfClass("ClickDetector")
					if cd then print(string.format("[INSPECT]   ClickDetector MaxDist=%s", tostring(cd.MaxActivationDistance))) end
					local pr = part:FindFirstChildOfClass("ProximityPrompt")
					if pr then print(string.format("[INSPECT]   ProximityPrompt Action=%s Object=%s Hold=%s", tostring(pr.ActionText), tostring(pr.ObjectText), tostring(pr.HoldDuration))) end
					local container = part
					if part.Parent and (part.Parent:IsA("Model") or part.Parent:IsA("Folder")) then
						local cnt = 0
						for _, d in ipairs(part.Parent:GetDescendants()) do cnt += 1; if cnt > 400 then break end end
						if cnt <= 400 then container = part.Parent end
					end
					dumpValues(container, "lever-model", 20)
					dumpSounds(container, "lever-model")
					dumpVisuals(container, "lever-model", 15)
				end
			end
		end
	end
	local okD, desc = pcall(function() return Workspace:GetDescendants() end)
	if okD and desc then
		local scanned = 0
		for _, obj in ipairs(desc) do
			scanned += 1; if scanned > 150000 then break end
			if (obj:IsA("Model") or obj:IsA("Folder")) and hasInspectKeyword(obj.Name) then
				if markSeen(obj) then
					print(string.format("[INSPECT] MODEL %s [%s]", obj:GetFullName(), obj.ClassName))
					dumpAttrs(obj, "model"); dumpValues(obj, "model", 25)
				end
			end
		end
	end
	for _, svcName in ipairs({"ReplicatedStorage", "ReplicatedFirst"}) do
		local svc = game:FindFirstChild(svcName)
		if svc then
			local okRS, rsDesc = pcall(function() return svc:GetDescendants() end)
			if okRS and rsDesc then
				for _, obj in ipairs(rsDesc) do
					local pName = obj.Parent and obj.Parent.Name or ""
					if hasInspectKeyword(obj.Name) or hasInspectKeyword(pName) then
						if markSeen(obj) then
							print(string.format("[INSPECT] %s %s [%s]", svcName, obj:GetFullName(), obj.ClassName))
							dumpAttrs(obj, svcName)
							if obj:IsA("ValueBase") then print(string.format("[INSPECT]   value = %s", tostring(obj.Value)))
							elseif obj:IsA("ModuleScript") or obj:IsA("LocalScript") then
								print("[INSPECT]   (script — attempting static read)"); tryReadScript(obj)
							end
						end
					end
				end
			end
		end
	end
	print("[INSPECT] --- Remotes mentioning puzzle keywords ---")
	local okG, gDesc = pcall(function() return game:GetDescendants() end)
	if okG and gDesc then
		local scanned = 0
		for _, obj in ipairs(gDesc) do
			scanned += 1; if scanned > 200000 then break end
			if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") or obj:IsA("BindableEvent") or obj:IsA("BindableFunction") then
				local pName = obj.Parent and obj.Parent.Name or ""
				if hasInspectKeyword(obj.Name) or hasInspectKeyword(pName) then
					print(string.format("[INSPECT] REMOTE %s [%s]", obj:GetFullName(), obj.ClassName))
				end
			end
		end
	end
	print("[INSPECT] --- Clues (texts/decals/sounds) ---")
	if okD and desc then
		local clueCount = 0; local scanned = 0
		for _, obj in ipairs(desc) do
			scanned += 1; if scanned > 150000 then break end
			if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
				local t = obj.Text
				if t and #t > 0 and (#t <= 40) and (t:match("%d") or hasInspectKeyword(t)) then
					clueCount += 1
					if clueCount <= 60 then print(string.format("[INSPECT] TEXT %q -> %s", t, obj:GetFullName())) end
				end
			elseif obj:IsA("Decal") or obj:IsA("Texture") then
				local tid = obj.Texture or ""
				if hasInspectKeyword(obj.Name) or tid:match("%d%d%d") then
					clueCount += 1
					if clueCount <= 60 then print(string.format("[INSPECT] DECAL %s %s -> %s", obj.Name, tid, obj:GetFullName())) end
				end
			elseif obj:IsA("Sound") then
				local sid = obj.SoundId or ""
				if hasInspectKeyword(obj.Name) or hasInspectKeyword(obj.Parent and obj.Parent.Name or "") then
					clueCount += 1
					if clueCount <= 40 then print(string.format("[INSPECT] SOUND %s %s playing=%s -> %s", obj.Name, sid, tostring(obj.Playing), obj:GetFullName())) end
				end
			end
		end
		if clueCount > 60 then print(string.format("[INSPECT] ... %d clues total (%d omitted)", clueCount, clueCount - 60)) end
	end
	print("[INSPECT] --- Nearby scripts static read ---")
	if okD and desc then
		local scriptCount = 0
		for _, obj in ipairs(desc) do
			if obj:IsA("LocalScript") or obj:IsA("ModuleScript") then
				local parentModel = obj:FindFirstAncestorOfClass("Model")
				local near = false
				if parentModel then
					local mpart = parentModel.PrimaryPart or parentModel:FindFirstChildWhichIsA("BasePart", true)
					if mpart and (mpart.Position - rp).Magnitude <= 120 then near = true end
				end
				if near or hasInspectKeyword(obj.Name) or hasInspectKeyword(parentModel and parentModel.Name or "") then
					scriptCount += 1
					if scriptCount <= 15 then
						print(string.format("[INSPECT] SCRIPT %s [%s]", obj:GetFullName(), obj.ClassName))
						dumpAttrs(obj, "script"); tryReadScript(obj)
					end
				end
			end
		end
		if scriptCount == 0 then print("[INSPECT] (no nearby puzzle scripts found)") end
	end
	print("[INSPECT] --- Player inventory puzzle items ---")
	local containers = {LP:FindFirstChild("Backpack"), LP.Character}
	for _, cont in ipairs(containers) do
		if cont then
			for _, obj in ipairs(cont:GetChildren()) do
				if hasInspectKeyword(obj.Name) then
					print(string.format("[INSPECT] ITEM %s [%s]", obj:GetFullName(), obj.ClassName))
					dumpAttrs(obj, "item")
				end
			end
		end
	end
	local ms = math.floor((tick() - t0) * 1000)
	print(string.format("[INSPECT] ================ DONE (%d ms) ================", ms))
end

-- ============================================================
-- Wiring
-- ============================================================

local panelOpen = true
local panelAnimating = false
local fabAnimating = false
local lastToggle = 0

local function setPanelOpen(open, instant)
	panelOpen = open
	if instant then
		panelAnimating = false; fabAnimating = false
		panel.Visible = open
		panel.GroupTransparency = open and 0 or 1
		panelScale.Scale = 1
		fab.Visible = not open; fab.BackgroundTransparency = 0; fab.TextTransparency = 0
		fab.Text = open and "X" or "PM"; fabScale.Scale = 1
		if open then clampPanel() else clampFabPos() end
		return
	end
	if open then
		panelAnimating = true; panel.Visible = true; panel.GroupTransparency = 1; panelScale.Scale = 0.92
		tween(panel, {GroupTransparency = 0}, 0.18)
		tween(panelScale, {Scale = 1}, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		clampPanel()
		fabAnimating = true; fab.Text = "X"
		tween(fabScale, {Scale = 0.1}, 0.14)
		tween(fab, {BackgroundTransparency = 1, TextTransparency = 1}, 0.14)
		task.delay(0.15, function() fabAnimating = false; if panelOpen then fab.Visible = false end end)
		task.delay(0.22, function() panelAnimating = false end)
	else
		panelAnimating = true
		tween(panel, {GroupTransparency = 1}, 0.16)
		tween(panelScale, {Scale = 0.9}, 0.16)
		task.delay(0.17, function() panelAnimating = false; if not panelOpen then panel.Visible = false end end)
		fabAnimating = true; fab.Visible = true; fab.Text = "PM"
		fab.BackgroundTransparency = 1; fab.TextTransparency = 1; fabScale.Scale = 0.1
		clampFabPos()
		tween(fabScale, {Scale = 1}, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tween(fab, {BackgroundTransparency = 0, TextTransparency = 0}, 0.18)
		task.delay(0.22, function() fabAnimating = false; if panelOpen then fab.Visible = false end end)
	end
end

local function togglePanel()
	local now = os.clock()
	if now - lastToggle < 0.2 then return end
	lastToggle = now; setPanelOpen(not panelOpen)
end

if R.close then R.close.Activated:Connect(function() setPanelOpen(false) end) end
if headerBar then drag(panel, headerBar, nil, nil, clampPanel) end
drag(fab, fab, togglePanel, clampFabPos, clampFabPos)

fab.InputBegan:Connect(function(inp)
	if panelOpen then return end
	if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
		tween(fabScale, {Scale = 0.9}, 0.08)
	end
end)
local function fabRelease()
	if panelOpen then return end
	tween(fabScale, {Scale = 1}, 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end
fab.InputEnded:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then fabRelease() end
end)
fab.MouseLeave:Connect(fabRelease)

if R.tp then
	R.tp.Activated:Connect(function()
		if busy then return end
		busy = true; R.tp.BackgroundColor3 = Color3.fromRGB(20, 80, 54)
		say("scanning...", Color3.fromRGB(210, 195, 120))
		local ok, label = teleportToExit()
		if ok then say("-> " .. tostring(label), ACCENT)
		else say(tostring(label), Color3.fromRGB(232, 100, 100)) end
		task.wait(0.3); R.tp.BackgroundColor3 = ACCENT_DIM; busy = false
	end)
end

if R.espRow then
	R.espRow.Activated:Connect(function()
		setESP(not ESP.on)
		say(ESP.on and "esp on" or "esp off", ESP.on and Color3.fromRGB(110, 220, 255) or nil)
	end)
end
if R.fullbrightRow then
	R.fullbrightRow.Activated:Connect(function()
		setFullbright(not FB.on)
		say(FB.on and "fullbright on" or "fullbright off", FB.on and Color3.fromRGB(255, 230, 120) or nil)
	end)
end
if R.tracerRow then
	R.tracerRow.Activated:Connect(function()
		setTracers(not TRACERS.on)
		say(TRACERS.on and "tracers on" or "tracers off", TRACERS.on and Color3.fromRGB(110, 220, 255) or nil)
	end)
end
if R.xrayRow then R.xrayRow.Activated:Connect(function() setFakeWallXray(not SETTINGS.fakeWallXray) end) end
if R.povRow then R.povRow.Activated:Connect(function() setThirdPerson(not SETTINGS.thirdPerson) end) end
if R.hitboxRow then R.hitboxRow.Activated:Connect(function() setHitboxViewer(not HITBOX.on) end) end
if R.pathRow then R.pathRow.Activated:Connect(function() setPathfinder(not PATHFINDER.on) end) end
if R.noclipRow then R.noclipRow.Activated:Connect(function() setNoclip(not NOCLIP.on) end) end

if R.interactRow then
	R.interactRow.Activated:Connect(function()
		SETTINGS.autoInteract = not SETTINGS.autoInteract
		if R.paintInteract then R.paintInteract(SETTINGS.autoInteract) end
		say(SETTINGS.autoInteract and "auto-interact on" or "auto-interact off", SETTINGS.autoInteract and Color3.fromRGB(200, 255, 180) or nil)
	end)
end
if R.hasteRow then
	R.hasteRow.Activated:Connect(function()
		SETTINGS.autoHaste = not SETTINGS.autoHaste
		if R.paintHaste then R.paintHaste(SETTINGS.autoHaste) end
		say(SETTINGS.autoHaste and "auto-haste on" or "auto-haste off", SETTINGS.autoHaste and Color3.fromRGB(255, 220, 120) or nil)
		if SETTINGS.autoHaste then task.spawn(scanSmilers) end
	end)
end
if R.healRow then
	R.healRow.Activated:Connect(function()
		SETTINGS.autoHeal = not SETTINGS.autoHeal
		if R.paintHeal then R.paintHeal(SETTINGS.autoHeal) end
		say(SETTINGS.autoHeal and "auto-heal on" or "auto-heal off", SETTINGS.autoHeal and Color3.fromRGB(120, 255, 160) or nil)
	end)
end
if R.swordRow then R.swordRow.Activated:Connect(function() setAutoSword(not AUTO_SWORD.enabled) end) end
if R.reachRow then R.reachRow.Activated:Connect(function() setSwordReach(not SWORD_REACH.enabled) end) end

if R.solve then
	R.solve.Activated:Connect(function()
		if busy then return end
		busy = true; R.solve.BackgroundColor3 = Color3.fromRGB(60, 40, 110)
		say("walking to keypad...", Color3.fromRGB(200, 175, 255))
		local ok, label = solveKeypad(R.codeBox.Text)
		say(label, ok and ACCENT or Color3.fromRGB(232, 100, 100))
		R.solve.BackgroundColor3 = Color3.fromRGB(90, 58, 165); busy = false
	end)
end
if R.dump then
	R.dump.Activated:Connect(function()
		print("[DUMP] ESP on=" .. tostring(ESP.on) .. " tagged=" .. tostring(ESP.count))
		for p, d in pairs(ESP.tagged) do
			if p.Parent then print(string.format("[DUMP] [%s] %s path=%s", d.cat, p.Name, p:GetFullName())) end
		end
		say("debug dump printed to console")
	end)
end
if R.inspect then
	R.inspect.Activated:Connect(function()
		say("running puzzle scanner...", Color3.fromRGB(180, 130, 255))
		task.spawn(function()
			pcall(inspectPuzzle)
			say("puzzle scan printed to console", ACCENT)
		end)
	end)
end
if R.reset then
	R.reset.Activated:Connect(function()
		lastVp = Vector2.new(); didInitPos = false; resizeUI()
		setPanelOpen(true, false)
		fab.Position = UDim2.new(1, -18, 1, -100); clampFabPos()
		if R.selectTab then R.selectTab(1, true) end
		say("ui reset")
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.H then togglePanel() end
end)

LP.CharacterAdded:Connect(function()
	task.wait(1.2)
	if not busy then say("respawned - ready") end
	if NOCLIP.on then task.defer(function() pcall(applyNoclip) end) end
	if ESP.on then task.defer(function() clearESP(); task.wait(0.5); pcall(espScan) end) end
end)

task.spawn(function()
	local lastSub = nil
	while true do
		task.wait(1)
		if R.levelCurrentLabel then
			local cur = detectCurrentSublevel()
			if cur ~= lastSub then
				lastSub = cur
				R.levelCurrentLabel.Text = "Current sublevel: " .. cur
				print("[LEVEL] Sublevel changed to: " .. cur)
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(1.0)
		if gui and not gui.Parent then pcall(function() gui.Parent = uiParent or PlayerGui end) end
		if gui and gui.Enabled ~= true then pcall(function() gui.Enabled = true end) end
		if adornFolder and not adornFolder.Parent then pcall(function() adornFolder.Parent = uiParent end) end
		if panel and panelOpen and not panelAnimating and not panel.Visible then
			panel.Visible = true; panel.GroupTransparency = 0
		end
		if fab and not panelOpen and not fabAnimating and not fab.Visible then
			fab.Visible = true; fab.BackgroundTransparency = 0; fab.TextTransparency = 0; fabScale.Scale = 1
		end
		resizeUI()
	end
end)

resizeUI()
setPanelOpen(true, true)

print("[PM 6:06 Hub] v0.13.1 loaded | Parent: " .. parentName)
say("loaded (" .. parentName .. ")", ACCENT)
