--[[
	Linkhive :: Break and Steal an Egg
	Place: 114326934417838

	UI stack is the Linkhive/StealAnEgg one: Airflow-UI shell with the Linkhive
	amber theme, plus ui/Linkhive_UI.luau and ui/Linkhive_Overlays.luau.

	Game layer:
	  break   PickaxeController.Swing(egg)       raw EggHitRequest is rejected
	  grab    StealPrompt on an AnimalPickup     prompt lives on a PromptAnchor
	  bank    stand in own plot while carrying   AnimalBankedRemote confirms
	  place   PlaceAnimalRemote(tool, point, n)
	  train   walk onto the plot treadmill, TreadmillSessionRemote() leaves
]]

if not MV_OBFUSCATED then
	MV_OBFUSCATED = false
	MV_LINE = 0
	MV_CRASH = function() error("MV_CRASH called") end
	MV_OMIT = function(fn) return fn end
	MV_VM = function(fn) return fn end
	MV_CFF = function(fn) return fn end
	MV_INLINE = function(fn) return fn end
	MV_ENC_STR = function(s) return s end
	MV_ENC_FUNC = function(fn) return fn end
	MV_INDEX_TO_NUM = function(t) return t end
	MV_COMPRESS = function(s) return s end
	MV_PRECHECK = function(fn, ...) return end
	MV_REWRITE = function(expr, ...) return expr end

	LPH_OBFUSCATED = MV_OBFUSCATED
	LPH_LINE = MV_LINE
	LPH_CRASH = MV_CRASH
	LPH_NO_VIRTUALIZE = function(fn) return fn end
	LPH_ENCFUNC = function(fn) return fn end
	LPH_PRECHECK = function(fn, ...) return end
	LPH_REWRITE = function(expr, ...) return expr end
	LPH_ENCSTR = function(s) return s end
	LPH_ENCNUM = function(n) return n end
	LPH_JIT = function(fn) return fn end
	LPH_NO_UPVALUES = function(fn) return fn end
end

-- Two copies fight over the character, so an earlier injection is shut down first.
if typeof(getgenv) == "function" then
	local previous = getgenv().__LH_BSE_INSTANCE
	if previous and type(previous.stop) == "function" then pcall(previous.stop) end
end

local HUB_NAME = "Linkhive"
local HUB_VERSION = "1.0.0" -- agents, do not change
local GAME_NAME = "Break and Steal an Egg"
local CONFIG_DIR = "Linkhive/BreakAndStealAnEgg/"
local CONFIG_FILE = CONFIG_DIR .. "Config.json"

local AIRFLOW_URL = "https://raw.githubusercontent.com/PookiePepelsss/Airflow-UI/refs/heads/main/Source.luau"
local AIRFLOW_CACHE = "Linkhive_Airflow_BSE.luau"
local AIRFLOW_ICON = "rbxassetid://95796400321273"
local AFKAR_AVATAR = "rbxassetid://77873955243924"

local LH_UI_BASE = "https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/"
local LH_UI_CACHE_PREFIX = "Linkhive_BSE_"

local PLACE_ID = 114326934417838

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local TeleportService = game:GetService("TeleportService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

local function now() return os.clock() end

local function guiParent()
	if typeof(gethui) == "function" then
		local ok, r = pcall(gethui)
		if ok and typeof(r) == "Instance" then return r end
	end
	return CoreGui
end

--!mv:omit
local function resolveLoadstring()
	local fn = loadstring
	if typeof(fn) ~= "function" and type(getgenv) == "function" then fn = getgenv().loadstring end
	if typeof(fn) ~= "function" and type(getfenv) == "function" then
		local env = getfenv(0)
		if env then fn = env.loadstring end
	end
	return fn
end

--!mv:omit
local function readCache(name)
	local out
	pcall(function()
		if type(isfile) == "function" and isfile(name) then
			local text = readfile(name)
			if type(text) == "string" and #text > 0 then out = text end
		end
	end)
	return out
end

-- Network first, cache fallback.
--!mv:omit
local function fetchSource(url, cacheName, minLength)
	local cached = readCache(cacheName)
	local remote
	pcall(function() remote = game:HttpGet(url) end)
	if type(remote) == "string" and #remote >= (minLength or 64) then
		if remote ~= cached and type(writefile) == "function" then pcall(writefile, cacheName, remote) end
		return remote
	end
	return cached
end

local function formatNumber(n)
	n = tonumber(n) or 0
	local units = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
	local idx = 1
	while math.abs(n) >= 1000 and idx <= #units do
		n /= 1000
		idx += 1
	end
	if idx == 1 then return tostring(math.floor(n)) end
	return string.format("%.2f%s", n, units[idx - 1])
end

local function formatClock(secs)
	secs = math.floor(secs or 0)
	local h = math.floor(secs / 3600)
	local m = math.floor((secs % 3600) / 60)
	if h > 0 then return string.format("%d:%02d:%02d", h, m, secs % 60) end
	return string.format("%02d:%02d", m, secs % 60)
end

local function greetingForHour(hour)
	if hour < 5 then return "Still awake" end
	if hour < 12 then return "Good morning" end
	if hour < 18 then return "Good afternoon" end
	return "Good evening"
end

-- "5K", "2.5m", "1e6" and plain numbers.
local function parseAmount(text)
	local raw = tostring(text or ""):gsub(",", "")
	local number, suffix = raw:match("^%s*([%d%.eE%+%-]+)%s*(%a?)")
	local value = tonumber(number)
	if not value then return nil end
	local scale = ({ K = 1e3, M = 1e6, B = 1e9, T = 1e12 })[suffix:upper()]
	return value * (scale or 1)
end

local currentFps = 60
local fpsConn = RunService.RenderStepped:Connect(function(dt)
	currentFps = math.floor(1 / math.max(dt, 0.001))
end)

local store = {}
pcall(function()
	if type(isfile) == "function" and isfile(CONFIG_FILE) then
		local decoded = HttpService:JSONDecode(readfile(CONFIG_FILE))
		if type(decoded) == "table" then store = decoded end
	end
end)

--!mv:omit
local function saveNow()
	pcall(function()
		if type(writefile) ~= "function" then return end
		if type(makefolder) == "function" then pcall(makefolder, "Linkhive") pcall(makefolder, CONFIG_DIR) end
		writefile(CONFIG_FILE, HttpService:JSONEncode(store))
	end)
end

local saving = false
--!mv:omit
local function saveSoon()
	if saving then return end
	saving = true
	task.delay(0.5, function()
		saving = false
		saveNow()
	end)
end

local Airflow
do
	local ls = resolveLoadstring()
	local src = fetchSource(AIRFLOW_URL, AIRFLOW_CACHE, 2000)
	if type(src) == "string" and typeof(ls) == "function" then
		-- Same defensive patches the StealAnEgg hub applies to the minified build.
		src = src:gsub('c%(I,%s*{Name%s*=%s*"Body"', 'c("Frame",{Name="Body",ClipsDescendants=true')
		src = src:gsub("l%.GroupTransparency%s*=%s*1", "pcall(function() l.GroupTransparency=1 end)")
		src = src:gsub("for%s+a,b%s+in%s+pairs%(f%)%s*do%s*e%[a%]%s*=%s*b%s+end", "for a,b in pairs(f) do pcall(function() e[a]=b end) end")
		src = src:gsub("for%s+b,c%s+in%s+pairs%(b%)%s*do%s*if%s+b~=\"Parent\"%s*then%s*a%[b%]%s*=%s*c%s+end%s+end", 'for b,c in pairs(b) do if b~="Parent" then pcall(function() a[b]=c end) end end')
		src = src:gsub("local%s+h%s*=%s*aa:Create%(e,%s*d,%s*f%)%s*h:Play%(%)%s*return%s+h", "local ok,h=pcall(aa.Create,aa,e,d,f) if ok and h then pcall(h.Play,h) return h end return nil")
		src = src:gsub('local Q=c%("ImageLabel",{Position=UDim2.fromOffset%(22,27%),Size=UDim2.fromOffset%(30,28%),BackgroundTransparency=1,Image="",ImageColor3=a.Accent', 'local Q=c("ImageLabel",{Position=UDim2.fromOffset(22,27),Size=UDim2.fromOffset(30,28),BackgroundTransparency=1,Image="",ImageColor3=Color3.fromRGB(255,255,255)')
		src = src:gsub('local n=c%("ImageLabel",{AnchorPoint=Vector2.new%(%.5,%.5%),Position=UDim2.fromScale%(%.5,%.5%),Size=UDim2.fromScale%(%.5,%.5%),Rotation=-14,BackgroundTransparency=1,ImageColor3=a.Accent', 'local n=c("ImageLabel",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(.5,.5),Rotation=-14,BackgroundTransparency=1,ImageColor3=Color3.fromRGB(255,255,255)')
		local ok, res = pcall(function() return ls(src)() end)
		if ok and type(res) == "table" then Airflow = res end
	end
	if not Airflow then warn("[Linkhive] Airflow-UI could not be loaded. The window will not appear.") end
end

if Airflow then
	pcall(function()
		Airflow:AddTheme("Linkhive", {
			Base = "Default",
			Accent = Color3.fromHex("#5C4200"),
			AccentDark = Color3.fromHex("#FFE9A8"),
			Background = Color3.fromHex("#FFC700"),
			Surface = Color3.fromHex("#FFF6DC"),
			Surface2 = Color3.fromHex("#FFF0C4"),
			Surface3 = Color3.fromHex("#F2B900"),
			Stroke = Color3.fromHex("#C79400"),
			StrokeHover = Color3.fromHex("#5C4200"),
			Text = Color3.fromHex("#2B1F00"),
			Muted = Color3.fromHex("#7A5F00"),
			Glow = Color3.fromHex("#FFC700"),
			Success = Color3.fromRGB(30, 122, 60),
			Warning = Color3.fromHex("#8A5A00"),
			Error = Color3.fromRGB(179, 38, 30),
		})
		Airflow:SetTheme("Linkhive")
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "LinkhiveGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.IgnoreGuiInset = true
pcall(function() gui.Parent = guiParent() end)
if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local UIKit, Overlays
do
	local ls = resolveLoadstring()
	--!mv:omit
	local function loadModule(fileName)
		if typeof(ls) ~= "function" then return nil end
		local src = fetchSource(LH_UI_BASE .. fileName, LH_UI_CACHE_PREFIX .. fileName, 64)
		if type(src) ~= "string" then return nil end
		local ok, chunk = pcall(ls, src)
		if not ok or typeof(chunk) ~= "function" then return nil end
		local ok2, fn = pcall(chunk)
		if ok2 and (typeof(fn) == "function" or type(fn) == "table") then return fn end
		return nil
	end

	local uiFactory = loadModule("Linkhive_UI.luau")
	if uiFactory then
		local ok, api = pcall(uiFactory, { gui = gui, services = { TweenService = TweenService, UserInputService = UserInputService, Players = Players } })
		if ok and type(api) == "table" then UIKit = api end
	end
	local overlayFactory = loadModule("Linkhive_Overlays.luau")
	if overlayFactory and UIKit then
		local ok, api = pcall(overlayFactory, { ui = UIKit, gui = gui, airflow = Airflow, services = { TweenService = TweenService } })
		if ok and type(api) == "table" then Overlays = api end
	end
end

local C = (UIKit and UIKit.C) or {
	BG = Color3.fromHex("#FFC700"),
	TEXT = Color3.fromHex("#2B1F00"),
	DIM = Color3.fromHex("#9A7B00"),
}

--!mv:omit
local function notify(title, text, duration)
	if Overlays and Overlays.Notify then
		pcall(Overlays.Notify, title, text, duration)
		return
	end
	pcall(function()
		Airflow:Notify({ Title = tostring(title or ""), Content = tostring(text or ""), Type = "Info", Duration = duration or 4 })
	end)
end

-- Labels come back as plain TextLabels, paragraphs as Airflow elements.
--!mv:omit
local function setText(element, text)
	if not element then return end
	text = tostring(text or "")
	if type(element.Set) == "function" then
		pcall(element.Set, element, text)
		return
	end
	pcall(function() element.Text = text end)
end

local G = {}
do
	local shared = ReplicatedStorage:WaitForChild("Shared", 30)
	--!mv:omit
	local function sharedModule(name)
		local m = shared and shared:FindFirstChild(name)
		if not m then return nil end
		local ok, t = pcall(require, m)
		return ok and type(t) == "table" and t or nil
	end
	G.zones = sharedModule("ZonesConfig")
	G.eggs = sharedModule("EggConfig")
	G.pickaxe = sharedModule("PickaxeConfig")
	G.potion = sharedModule("PotionConfig")
	G.plotUpgrade = sharedModule("PlotUpgradeConfig")
	G.treadmillUpgrade = sharedModule("TreadmillUpgradeConfig")
	G.treadmillUnlock = sharedModule("TreadmillUnlockConfig")
	G.trails = sharedModule("TrailsConfig")
	G.satchel = sharedModule("SatchelConfig")
	G.speed = sharedModule("SpeedConfig")
	G.safeZones = sharedModule("SafeZoneQuery")
	G.rewards = sharedModule("EggRewards")
end

function G.remote(name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if r and (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then return r end
	return nil
end

--!mv:omit
function G.fire(name, ...)
	local r = G.remote(name)
	if not r or not r:IsA("RemoteEvent") then return false end
	local args = table.pack(...)
	return pcall(function() r:FireServer(table.unpack(args, 1, args.n)) end)
end

-- The client's own controllers; a hit only counts when it goes through these.
-- The game can leave its client folder parented to nil, so the loaded copy is
-- searched first and the StarterPlayerScripts template is the last resort.
local controllerCache = {}
--!mv:omit
local function findController(name)
	if typeof(getloadedmodules) == "function" then
		local ok, list = pcall(getloadedmodules)
		for _, module in ipairs(ok and list or {}) do
			if module.Name == name and not module:IsDescendantOf(game:GetService("StarterPlayer")) then return module end
		end
	end
	local scripts = LocalPlayer:FindFirstChildOfClass("PlayerScripts")
	local client = scripts and scripts:FindFirstChild("Client")
	local found = client and client:FindFirstChild(name, true)
	if found then return found end
	local starter = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
	client = starter and starter:FindFirstChild("Client")
	return client and client:FindFirstChild(name, true) or nil
end

--!mv:omit
function G.controller(name)
	if controllerCache[name] then return controllerCache[name] end
	local module = findController(name)
	if not module then return nil end
	local ok, mod = pcall(require, module)
	if ok and type(mod) == "table" then
		controllerCache[name] = mod
		return mod
	end
	return nil
end

local function attr(name) return LocalPlayer:GetAttribute(name) end

local function character()
	local c = LocalPlayer.Character
	if not c or not c.Parent then return nil end
	return c
end

local function humanoid()
	local c = character()
	return c and c:FindFirstChildOfClass("Humanoid") or nil
end

local function rootPart()
	local c = character()
	return c and c:FindFirstChild("HumanoidRootPart") or nil
end

local function alive()
	local h = humanoid()
	return h ~= nil and h.Health > 0 and rootPart() ~= nil
end

local function carrying() return attr("Carrying") ~= nil end

local function ownPlot()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return nil end
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:GetAttribute("OwnerUserId") == LocalPlayer.UserId then return plot end
	end
	return nil
end

local function ownTreadmill()
	local plot = ownPlot()
	if not plot then return nil end
	for _, child in ipairs(plot:GetChildren()) do
		if child:IsA("Model") and child.Name:find("Treadmill") and child.Name ~= "TreadmillBoard" and child:FindFirstChild("Hitbox") then
			return child
		end
	end
	return nil
end

local ZONES = (G.zones and G.zones.Zones) or {}
local RARITY_ORDER = {}
local RARITIES = {}
for i, zone in ipairs(ZONES) do
	if zone.Rarity and not RARITY_ORDER[zone.Rarity] then
		RARITY_ORDER[zone.Rarity] = i
		table.insert(RARITIES, zone.Rarity)
	end
end
if #RARITIES == 0 then
	RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Cosmic", "Secret", "Celestial" }
	for i, r in ipairs(RARITIES) do RARITY_ORDER[r] = i end
end

-- Event rarities the zone list does not know rank above everything, so they are never sold.
local function rarityRank(name)
	if name == nil then return 0 end
	return RARITY_ORDER[tostring(name)] or 99
end

local ZONE_LABELS = {}
for i, zone in ipairs(ZONES) do ZONE_LABELS[i] = ("%d. %s"):format(i, tostring(zone.Rarity or zone.Id)) end

local EGG_TYPES = {}
do
	local defs = G.eggs and G.eggs.Eggs or {}
	for name, def in pairs(defs) do
		if name ~= "Basic Egg" then table.insert(EGG_TYPES, { name = name, health = tonumber(def.Health) or 0 }) end
	end
	table.sort(EGG_TYPES, function(a, b) return a.health < b.health end)
	for i, egg in ipairs(EGG_TYPES) do EGG_TYPES[i] = egg.name end
end

-- A multi dropdown with nothing ticked means "no restriction".
local function selection(key)
	local picked = store[key]
	if type(picked) ~= "table" or #picked == 0 then return nil end
	local set = {}
	for _, value in ipairs(picked) do set[value] = true end
	return set
end

local function passes(set, value)
	return set == nil or set[value] == true
end

-- The guard runs at ZonesConfig.GuardChaseFactor x your speed, measured against
-- the zone's RequiredPower raised by the animal's rank and size. Above 1 (4x when
-- far under) nothing gets away, and a teleport home is just pulled back.
local function outrunnable(zone, animal, sizeMult)
	if store["Toggle>Farm>Drops>Only zones I can outrun"] == false then return true end
	local index = tonumber(zone) or tonumber(tostring(zone or ""):match("%d+"))
	local info = index and ZONES[index]
	if not info or not tonumber(info.RequiredPower) then return true end
	local power = tonumber(attr("SpeedPower")) or 0
	local required = info.RequiredPower
	if animal and G.zones and type(G.zones.SizeRequirementMult) == "function" then
		local ok, mult = pcall(G.zones.SizeRequirementMult, animal, sizeMult)
		if ok and tonumber(mult) then required *= mult end
	end
	if G.zones and type(G.zones.GuardChaseFactor) == "function" then
		local ok, factor = pcall(G.zones.GuardChaseFactor, power, required)
		-- Live: zone 2 at 0.57-0.64 banked every carry; zone 3 at 0.83 lost 2 of 3, but at a 2x carry glide.
		if ok and tonumber(factor) then return factor < 0.75 end
	end
	return power >= required * 1.2
end

local Stats = {
	eggs = 0,
	grabs = 0,
	banked = 0,
	placed = 0,
	sold = 0,
	refused = 0,
	caught = 0,
	startedAt = now(),
	startCash = tonumber(attr("Cash")) or 0,
	lastError = nil,
}

local status = "idle"
local function setStatus(text) status = text end

--!mv:omit
local function logError(where, err)
	Stats.lastError = where .. ": " .. tostring(err)
end

local sendWebhook

-- Measured live: a carried animal is dropped when it moves much faster than your
-- walk speed (1.6x banked every time, 2.6x and 4x lost it, a teleport lost it),
-- so carries glide. Empty-handed moves are free: a fresh character can be put
-- anywhere the moment it spawns, and the server keeps it there.
local naturalSpeed = 18
local lastTeleportAt = 0

local function walkSpeed()
	local base = naturalSpeed
	if G.speed and type(G.speed.SpeedPowerToWalkSpeed) == "function" then
		local ok, speed = pcall(G.speed.SpeedPowerToWalkSpeed, tonumber(attr("SpeedPower")))
		if ok and tonumber(speed) then
			base = speed
			if G.potion and type(G.potion.WalkSpeedMultiplierFor) == "function" then
				local okMult, potion = pcall(G.potion.WalkSpeedMultiplierFor, LocalPlayer)
				if okMult and tonumber(potion) then base *= potion end
			end
		end
	end
	return math.max(base, 16)
end

local function carrySpeed()
	return walkSpeed() * math.clamp(tonumber(store["Slider>Player>Movement>Carry speed"]) or 1.6, 1, 2)
end

-- Live: single 120-stud glides at 4-8x walk passed, but a farm gliding at 250 st/s
-- got snapped back on every trip within a minute. Sustained movement is capped near 2x.
local function travelSpeed()
	return walkSpeed() * 1.6
end

-- Live: the new character exists 1.35 s after the reset, then it is pinned.
-- Fast only respawns for long trips: respawning for every zone 2 egg made the
-- server ignore egg hits, and the farm reset 11 times in 90 s without a grab.
local RESPAWN_TRIP = 1.6
local FAST_RESPAWN_AFTER = 4

local function respawnTrip(distance)
	local mode = store["Dropdown>Player>Movement>Travel mode"] or "Glide"
	if mode == "Fast" then return distance / travelSpeed() > FAST_RESPAWN_AFTER end
	return mode == "Respawn teleport"
end

local function tripTime(distance)
	return respawnTrip(distance) and RESPAWN_TRIP or distance / travelSpeed()
end

-- The hold before a grab only exists so a teleport home is accepted.
local function teleportEscape()
	return store["Dropdown>Farm>Drops>Escape mode"] == "Teleport"
end

--!mv:omit
local function glideTo(dest, speedFn)
	local c = character()
	local rp = c and c:FindFirstChild("HumanoidRootPart")
	if not rp then return false end
	speedFn = speedFn or carrySpeed
	local startPosition = rp.Position
	local deadline = now() + (dest - rp.Position).Magnitude / speedFn() * 2.5 + 5
	while c.Parent and now() < deadline do
		local delta = dest - rp.Position
		if delta.Magnitude <= 1.5 then
			if not carrying() and (dest - startPosition).Magnitude > 20 then lastTeleportAt = now() end
			return true
		end
		local dt = RunService.Heartbeat:Wait()
		local speed = speedFn()
		local step = math.min(delta.Magnitude, speed * dt)
		local ok = pcall(function()
			c:PivotTo(CFrame.new(rp.Position + delta.Unit * step) * rp.CFrame.Rotation)
			rp.AssemblyLinearVelocity = delta.Unit * speed
		end)
		if not ok then return false end
	end
	return false
end

-- Lumin waits 6 s after a teleport before grabbing ("lowering the hold below
-- 6 s can get you kicked or banned"); the jump home is only accepted after
-- the character has stayed put that long. Our grabs 0.3-3 s after arriving all
-- lost the carry.

--!mv:omit
local function teleportTo(dest)
	local c = character()
	local rp = c and c:FindFirstChild("HumanoidRootPart")
	if not rp then return false end
	if (dest - rp.Position).Magnitude > 20 then lastTeleportAt = now() end
	return pcall(function()
		c:PivotTo(CFrame.new(dest) * rp.CFrame.Rotation)
		rp.AssemblyLinearVelocity = Vector3.zero
	end)
end

-- Reset, then hold the new character on the target for its first frames so the
-- server's spawn placement never wins. Costs about two seconds at any distance.
--!mv:omit
local function respawnTo(dest)
	local h = humanoid()
	if not h or carrying() then return false end
	local spawned
	local conn = LocalPlayer.CharacterAdded:Connect(function(char) spawned = char end)
	h.Health = 0
	local t0 = now()
	while not spawned and now() - t0 < 8 do task.wait(0.05) end
	conn:Disconnect()
	if not spawned then return false end
	local rp = spawned:WaitForChild("HumanoidRootPart", 5)
	if not rp then return false end
	local held = now()
	while now() - held < 0.25 and spawned.Parent do
		pcall(function()
			spawned:PivotTo(CFrame.new(dest))
			rp.AssemblyLinearVelocity = Vector3.zero
		end)
		RunService.Heartbeat:Wait()
	end
	lastTeleportAt = now()
	spawned:WaitForChild("Humanoid", 3)
	return true
end

local DIRECT_JUMP = 60

--!mv:omit
local function moveTo(dest)
	local rp = rootPart()
	if not rp then return false end
	if carrying() then return glideTo(dest) end
	local distance = (dest - rp.Position).Magnitude
	local mode = store["Dropdown>Player>Movement>Travel mode"] or "Glide"
	if mode == "Fast" or mode == "Glide" then
		if distance <= 8 then return teleportTo(dest) end
		if respawnTrip(distance) then return respawnTo(dest) end
		return glideTo(dest, travelSpeed)
	end
	if distance <= DIRECT_JUMP then return teleportTo(dest) end
	if mode == "Teleport" then return teleportTo(dest) end
	if distance < walkSpeed() * 2.5 then return glideTo(dest, travelSpeed) end
	return respawnTo(dest)
end

--!mv:omit
local function faceTo(position, target)
	local c = character()
	if not c then return end
	pcall(function()
		c:PivotTo(CFrame.lookAt(position, Vector3.new(target.X, position.Y, target.Z)))
	end)
end

local function groundBelow(position, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore or {}
	local hit = workspace:Raycast(position + Vector3.new(0, 40, 0), Vector3.new(0, -160, 0), params)
	return hit and hit.Position or nil
end

local function inTreadmill()
	local rp = rootPart()
	return rp ~= nil and rp.Anchored
end

--!mv:omit
local function leaveTreadmill()
	if not inTreadmill() then return true end
	G.fire("TreadmillSessionRemote")
	local t0 = now()
	while inTreadmill() and now() - t0 < 2 do task.wait(0.05) end
	return not inTreadmill()
end

local function waitTreadmill(seconds)
	local t0 = now()
	while not inTreadmill() and now() - t0 < seconds do task.wait(0.1) end
	return inTreadmill()
end

-- A teleport onto the belt does not start a session; the server wants to see you
-- walk on. The board or the fence can sit right beside the belt (Base_3's board
-- is 10.5 studs in front), so each side is tried from a spot with a clear line in.
--!mv:omit
local function enterTreadmill()
	if inTreadmill() then return true end
	local treadmill = ownTreadmill()
	local plot = ownPlot()
	if not treadmill or not plot then return false end
	if plot:GetAttribute("TreadmillUnlocked") == false then return false end
	local hitbox = treadmill.Hitbox
	local h = humanoid()
	if not h then return false end
	local ignore = { character(), treadmill }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local center = hitbox.Position
	local reach = math.max(hitbox.Size.X, hitbox.Size.Z) / 2 + 6
	local cf = hitbox.CFrame
	for _, dir in ipairs({ cf.LookVector, -cf.LookVector, -cf.RightVector, cf.RightVector }) do
		local flat = Vector3.new(dir.X, 0, dir.Z).Unit
		local floor = groundBelow(center + flat * reach, ignore)
		if floor and not workspace:Raycast(center + Vector3.new(0, 1, 0), flat * (reach + 2), params) then
			setStatus("walking onto the treadmill")
			moveTo(floor + Vector3.new(0, 3, 0))
			task.wait(0.25)
			h:MoveTo(center)
			if not waitTreadmill(3) then
				local rp = rootPart()
				if rp then glideTo(Vector3.new(center.X, rp.Position.Y, center.Z), walkSpeed) end
				waitTreadmill(2)
			end
			if inTreadmill() then
				setStatus("training on the treadmill")
				return true
			end
		end
	end
	return false
end

--!mv:omit
local function equipPickaxe()
	local c, h = character(), humanoid()
	if not c or not h then return false end
	if c:FindFirstChild("Pickaxe") then return true end
	local tool = LocalPlayer.Backpack:FindFirstChild("Pickaxe")
	if not tool then return false end
	h:EquipTool(tool)
	task.wait(0.15)
	return c:FindFirstChild("Pickaxe") ~= nil
end

local function pickaxeDamage()
	local tier = tonumber(attr("PickaxeTier")) or 1
	local damage = 1
	if G.pickaxe and type(G.pickaxe.GetDamage) == "function" then
		local ok, d = pcall(G.pickaxe.GetDamage, tier)
		if ok and tonumber(d) then damage = d end
	end
	if G.potion and type(G.potion.MultiplierFor) == "function" then
		local ok, mult = pcall(G.potion.MultiplierFor, LocalPlayer, "Damage")
		if ok and tonumber(mult) then damage *= mult end
	end
	return math.max(damage, 1)
end

--!mv:omit
local function bankPoint()
	local plot = ownPlot()
	local hitbox = plot and plot:FindFirstChild("Hitbox")
	if not hitbox then return nil end
	local floor = groundBelow(hitbox.Position, { character(), plot:FindFirstChild("PlacedAnimals") })
	return (floor or hitbox.Position - Vector3.new(0, hitbox.Size.Y / 2, 0)) + Vector3.new(0, 3, 0)
end

-- Any SafeZone part banks as well as your own plot (SafeZoneQuery.IsBankable),
-- and the spawn SafeZone reaches out to x = -80, so the walk home stops at its edge.
local function closestInside(part, from, margin)
	local rel = part.CFrame:PointToObjectSpace(from)
	local half = part.Size / 2
	local x = math.clamp(rel.X, -half.X + margin, half.X - margin)
	local z = math.clamp(rel.Z, -half.Z + margin, half.Z - margin)
	return part.CFrame:PointToWorldSpace(Vector3.new(x, 0, z))
end

--!mv:omit
local function homeFrom(position)
	local parts = {}
	local plot = ownPlot()
	if plot and plot:FindFirstChild("Hitbox") then table.insert(parts, plot.Hitbox) end
	if G.safeZones and type(G.safeZones.GetSafeParts) == "function" then
		local ok, list = pcall(G.safeZones.GetSafeParts)
		for _, part in ipairs(ok and list or {}) do
			if part:IsA("BasePart") then table.insert(parts, part) end
		end
	end
	local best, bestDistance
	for _, part in ipairs(parts) do
		local point = closestInside(part, position, 8)
		local distance = (Vector3.new(point.X, 0, point.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude
		if not bestDistance or distance < bestDistance then best, bestDistance = point, distance end
	end
	return best, bestDistance or 0
end

--!mv:omit
local function nearestBank()
	local rp = rootPart()
	if not rp then return bankPoint() end
	local best = homeFrom(rp.Position)
	if not best then return bankPoint() end
	local floor = groundBelow(Vector3.new(best.X, rp.Position.Y, best.Z), { character() })
	return (floor or Vector3.new(best.X, rp.Position.Y, best.Z)) + Vector3.new(0, 3, 0)
end

-- The guard speeds up with distance (live: bursts of 400+ st/s when far) while the
-- server moves a carrier at ~60 st/s, so a long escape is caught however much power
-- you have. Live: zone 2 banked every carry up to 190 studs out; zone 3 at 240-310
-- lost every one, at 1.6x and 2x carry.
local function maxHomeDistance()
	return tonumber(store["Slider>Farm>Drops>Max home distance"]) or 200
end

local eggBlacklist = {}

local function eggLive(egg)
	return egg.Parent ~= nil and not egg:GetAttribute("Broken") and not egg:GetAttribute("Hatching") and not egg:GetAttribute("Despawning")
end

--!mv:omit
local function pickEgg()
	local zones = selection("Dropdown>Farm>Eggs>Zones")
	local types = selection("Dropdown>Farm>Eggs>Egg types")
	local maxHits = tonumber(store["Slider>Farm>Eggs>Max hits per egg"]) or 40
	local minKg = parseAmount(store["Input>Farm>Eggs>Min egg weight"]) or 0
	local mode = store["Dropdown>Farm>Eggs>Priority"] or "Best zone"
	local damage = pickaxeDamage()
	local rp = rootPart()
	local here = rp and rp.Position or Vector3.zero
	local t = now()
	local maxHome = maxHomeDistance()

	local best, bestScore = nil, -math.huge
	for _, egg in ipairs(CollectionService:GetTagged("BreakableEgg")) do
		if egg:IsA("BasePart") and eggLive(egg) and (eggBlacklist[egg] or 0) < t then
			local zone = tonumber(egg:GetAttribute("ZoneIndex")) or 0
			local hits = math.ceil((tonumber(egg:GetAttribute("Health")) or 0) / damage)
			local kg = tonumber(egg:GetAttribute("WeightKg")) or 0
			local near = maxHome <= 0 or select(2, homeFrom(egg.Position)) <= maxHome
			if near and hits <= maxHits and kg >= minKg and outrunnable(zone) and passes(zones, ZONE_LABELS[zone]) and passes(types, egg:GetAttribute("EggType")) then
				local score
				if mode == "Fewest hits" then
					score = -hits
				elseif mode == "Heaviest" then
					score = kg
				elseif mode == "Nearest" then
					score = -(egg.Position - here).Magnitude
				else
					score = zone * 1e6 - hits * 1e3 + kg - select(2, homeFrom(egg.Position)) * 10
				end
				if score > bestScore then best, bestScore = egg, score end
			end
		end
	end
	return best
end

-- The server sometimes stops answering hits for a session. Breaking then pauses
-- so the farm keeps stealing drops instead of swinging at nothing all night.
local hitReplies = setmetatable({}, { __mode = "k" })
local silentEggs = 0
local eggPauseUntil = 0

-- Swings through the game's own controller, at the game's own auto-swing tick.
--!mv:omit
local function breakEgg(egg)
	local pickaxe = G.controller("PickaxeController")
	if not pickaxe or type(pickaxe.Swing) ~= "function" then return false, "PickaxeController unavailable" end
	setStatus(("breaking %s"):format(tostring(egg:GetAttribute("EggType"))))
	local started = now()

	local stand = egg.Position + Vector3.new(3, 0.5, 0)
	moveTo(stand)
	faceTo(stand, egg.Position)
	if not equipPickaxe() then return false, "no pickaxe" end

	local hits = math.ceil((tonumber(egg:GetAttribute("Health")) or 0) / pickaxeDamage())
	local deadline = now() + hits * 0.8 + 5
	local lastHealth = egg:GetAttribute("Health")
	local lastProgress = now()
	while eggLive(egg) and now() < deadline do
		if carrying() or not alive() then return false, "interrupted" end
		local rp = rootPart()
		if rp and (rp.Position - egg.Position).Magnitude > 6 then
			moveTo(stand)
			faceTo(stand, egg.Position)
		end
		equipPickaxe()
		pcall(pickaxe.Swing, egg)
		local health = egg:GetAttribute("Health")
		if health ~= lastHealth then
			lastHealth, lastProgress = health, now()
		elseif now() - lastProgress > 3.5 then
			eggBlacklist[egg] = now() + 60
			Stats.refused += 1
			if not hitReplies[egg] and now() - started > 3.5 then
				silentEggs += 1
				if silentEggs >= 3 then
					silentEggs = 0
					eggPauseUntil = now() + 300
					notify("Farm", "The server is ignoring hits, stealing drops only for 5 minutes", 5)
				end
			end
			return false, "hits refused"
		end
		task.wait(0.1)
	end
	if egg:GetAttribute("Broken") or egg:GetAttribute("Hatching") or not egg.Parent then
		silentEggs = 0
		Stats.eggs += 1
		return true
	end
	eggBlacklist[egg] = now() + 30
	return false, "timed out"
end

local pickupInfo = {}

local function pickupLive(model)
	if not model.Parent or model:GetAttribute("Despawning") then return false end
	local despawnAt = model:GetAttribute("DespawnAtServerTime")
	return typeof(despawnAt) ~= "number" or despawnAt - workspace:GetServerTimeNow() > 1.5
end

-- Same price the game's backpack sell screen uses (BackpackSellConfig.PetValue).
local incomeCache = setmetatable({}, { __mode = "k" })
local dropTried = setmetatable({}, { __mode = "k" })
local function pickupIncome(model)
	local cached = incomeCache[model]
	if cached then return cached end
	local income = 0
	if G.rewards and type(G.rewards.PlacedCashPerSecond) == "function" then
		local ok, value = pcall(G.rewards.PlacedCashPerSecond, model:GetAttribute("AnimalName") or model.Name, model:GetAttribute("SizeMult"),
			model:GetAttribute("Mutation"), model:GetAttribute("WeightKg"), model:GetAttribute("Variant"))
		if ok and tonumber(value) then income = value end
	end
	incomeCache[model] = income
	return income
end

local function pickupPasses(model)
	local minRank = rarityRank(store["Dropdown>Farm>Drops>Min rarity"] or RARITIES[1])
	local minKg = parseAmount(store["Input>Farm>Drops>Min weight"]) or 0
	local minIncome = parseAmount(store["Input>Farm>Drops>Min income/s"]) or 0
	local names = selection("Dropdown>Farm>Drops>Rarities")
	local rarity = model:GetAttribute("Rarity")
	return rarityRank(rarity) >= minRank and passes(names, rarity) and (tonumber(model:GetAttribute("WeightKg")) or 0) >= minKg
		and (minIncome <= 0 or pickupIncome(model) >= minIncome)
		and (store["Toggle>Farm>Drops>Snipe in any zone"] or outrunnable(model:GetAttribute("ZoneId"), model:GetAttribute("AnimalName") or model.Name, model:GetAttribute("SizeMult")))
end

--!mv:omit
local function bestPickup(near, radius, ignoreFilters)
	local mode = store["Dropdown>Farm>Drops>Drop priority"] or "Highest income"
	-- Travel plus the hold must fit before the drop despawns (~20 s after hatching).
	local hold = teleportEscape() and (tonumber(store["Slider>Farm>Drops>Hold after teleport"]) or 6) or 0
	local maxHome = maxHomeDistance()
	local serverNow = workspace:GetServerTimeNow()
	local best, bestScore = nil, -math.huge
	for _, model in ipairs(CollectionService:GetTagged("AnimalPickup")) do
		if model:IsA("Model") and not dropTried[model] and pickupLive(model) and (ignoreFilters or pickupPasses(model)) then
			local ok, pivot = pcall(model.GetPivot, model)
			if ok then
				local distance = near and (pivot.Position - near).Magnitude or 0
				local despawnAt = model:GetAttribute("DespawnAtServerTime")
				local inTime = typeof(despawnAt) ~= "number" or despawnAt - serverNow > tripTime(distance) + hold + 2
				local home = select(2, homeFrom(pivot.Position))
				if inTime and (not radius or distance <= radius) and (maxHome <= 0 or home <= maxHome) then
					local score
					if mode == "Rarest" then
						score = rarityRank(model:GetAttribute("Rarity")) * 1e7 + (tonumber(model:GetAttribute("WeightKg")) or 0) - home * 20
					elseif mode == "Closest to home" then
						score = -home
					else
						score = pickupIncome(model) - home * 1e-6
					end
					if score > bestScore then best, bestScore = model, score end
				end
			end
		end
	end
	return best
end

-- SurfacePrompt moves each StealPrompt onto a PromptAnchor that hugs its model.
--!mv:omit
local function promptFor(model)
	local ok, pivot = pcall(model.GetPivot, model)
	if not ok then return nil end
	local reach = 8
	pcall(function() reach = math.max(model:GetExtentsSize().Magnitude / 2 + 4, 8) end)
	local best, bestDistance
	for _, anchor in ipairs(workspace:GetChildren()) do
		if anchor.Name == "PromptAnchor" and anchor:IsA("BasePart") then
			local prompt = anchor:FindFirstChild("StealPrompt")
			if prompt then
				local d = (anchor.Position - pivot.Position).Magnitude
				if d <= reach and (not bestDistance or d < bestDistance) then best, bestDistance = prompt, d end
			end
		end
	end
	return best
end

--!mv:omit
local function grabPickup(model)
	local ok, pivot = pcall(model.GetPivot, model)
	if not ok then return false end
	local name = tostring(model:GetAttribute("AnimalName") or model.Name)
	setStatus("grabbing " .. name)
	local info = {
		rarity = model:GetAttribute("Rarity"),
		kg = model:GetAttribute("WeightKg"),
	}
	local before = tonumber(attr("CarryCount")) or 0
	moveTo(pivot.Position + Vector3.new(0, 2.5, 0))
	task.wait(0.2)
	local hold = teleportEscape() and math.clamp(tonumber(store["Slider>Farm>Drops>Hold after teleport"]) or 6, 0, 15) or 0
	while now() - lastTeleportAt < hold do
		if not pickupLive(model) then return false end
		setStatus(("waiting %.1fs before grabbing %s"):format(hold - (now() - lastTeleportAt), name))
		task.wait(0.1)
	end
	for _ = 1, 5 do
		if not pickupLive(model) then break end
		local prompt = promptFor(model)
		if prompt and typeof(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		elseif prompt then
			pcall(function()
				prompt:InputHoldBegin()
				task.wait(prompt.HoldDuration + 0.05)
				prompt:InputHoldEnd()
			end)
		end
		local t0 = now()
		while now() - t0 < 0.5 do
			if (tonumber(attr("CarryCount")) or 0) > before then
				Stats.grabs += 1
				pickupInfo[name] = info
				return true
			end
			task.wait(0.03)
		end
	end
	return false
end


-- Teleport escapes aim outside the red line (the SafeZone part's edge, x = -80
-- on the zone side) and walk the carry across it. While carrying, the server moves
-- its copy toward you at ~60 st/s whatever the client does, so a jump never banks
-- sooner than a glide; live, 124-stud jumps banked and 183/280 were pulled back
-- and lost, hence the cap.
local MAX_CARRY_JUMP = 120

local function lineApproach(from)
	local inside = nearestBank()
	if not inside then return nil end
	local out = Vector3.new(from.X - inside.X, 0, from.Z - inside.Z)
	if out.Magnitude < 1 then return nil end
	local walkIn = math.clamp(tonumber(store["Slider>Farm>Drops>Walk in from"]) or 20, 10, 30)
	local land = inside + out.Unit * math.min(walkIn + 8, out.Magnitude)
	local jump = Vector3.new(land.X - from.X, 0, land.Z - from.Z)
	if jump.Magnitude > MAX_CARRY_JUMP then land = from + jump.Unit * MAX_CARRY_JUMP end
	local floor = groundBelow(land, { character() })
	return floor and floor + Vector3.new(0, 3, 0) or land
end

local bankedSignal = 0

--!mv:omit
local function bankCarry()
	local point = nearestBank()
	if not point then return false end
	setStatus("carrying " .. tostring(attr("Carrying")) .. " home")
	local before = bankedSignal
	local t0 = now()
	while carrying() and attr("CarryCount") == nil and attr("BeingChased") == nil and now() - t0 < 1.5 do
		RunService.Heartbeat:Wait()
	end
	if not carrying() then return false end
	-- The jump needs the hold before the grab (grabPickup enforces it). The glide
	-- after it reads the live position, so a pulled-back jump just walks home from there.
	if teleportEscape() then
		local rp = rootPart()
		local land = rp and lineApproach(rp.Position)
		if land then teleportTo(land) end
	end
	glideTo(nearestBank() or point)
	t0 = now()
	while carrying() and now() - t0 < 6 do task.wait(0.1) end
	if carrying() and bankedSignal == before and attr("BeingChased") == nil then
		glideTo(point)
		t0 = now()
		while carrying() and now() - t0 < 3 do task.wait(0.1) end
	end
	return bankedSignal > before
end

local placeSeq = 7000

local function animalTools()
	local list = {}
	for _, holder in ipairs({ LocalPlayer:FindFirstChild("Backpack"), character() }) do
		if holder then
			for _, tool in ipairs(holder:GetChildren()) do
				if tool:IsA("Tool") and CollectionService:HasTag(tool, "AnimalTool") then table.insert(list, tool) end
			end
		end
	end
	return list
end

local function plotSlots()
	local plot = ownPlot()
	if not plot then return 0 end
	local placed = tonumber(plot:GetAttribute("AnimalsPlaced")) or 0
	local max = tonumber(plot:GetAttribute("MaxAnimals")) or 0
	return math.max(max - placed, 0), placed, max
end

--!mv:omit
local function placeAll()
	local plot = ownPlot()
	local hitbox = plot and plot:FindFirstChild("Hitbox")
	if not hitbox then return 0 end
	local tools = animalTools()
	if #tools == 0 or plotSlots() <= 0 then return 0 end

	leaveTreadmill()
	setStatus("placing animals")
	moveTo(bankPoint() or hitbox.Position)
	task.wait(0.3)
	local h = humanoid()
	local placed = 0
	local spread = Vector3.new(hitbox.Size.X * 0.35, 0, hitbox.Size.Z * 0.35)
	for _, tool in ipairs(tools) do
		if plotSlots() <= 0 or not h then break end
		if tool.Parent ~= character() then
			h:EquipTool(tool)
			task.wait(0.15)
		end
		local offset = Vector3.new((math.random() * 2 - 1) * spread.X, 0, (math.random() * 2 - 1) * spread.Z)
		local spot = groundBelow(hitbox.Position + offset, { character(), plot:FindFirstChild("PlacedAnimals") })
		if spot then
			placeSeq += 1
			local before = tonumber(plot:GetAttribute("AnimalsPlaced")) or 0
			G.fire("PlaceAnimalRemote", tool, spot, placeSeq)
			local t0 = now()
			while now() - t0 < 1 and (tonumber(plot:GetAttribute("AnimalsPlaced")) or 0) <= before do task.wait(0.05) end
			if (tonumber(plot:GetAttribute("AnimalsPlaced")) or 0) > before then
				placed += 1
				Stats.placed += 1
			end
		end
	end
	return placed
end

local function keepTool(tool)
	local keepRank = rarityRank(store["Dropdown>Plot>Sell>Keep rarity from"] or "Mythic")
	local keepKg = parseAmount(store["Input>Plot>Sell>Keep heavier than"])
	local keepNames = selection("Dropdown>Plot>Sell>Never sell rarities")
	local rarity = tool:GetAttribute("Rarity")
	if rarityRank(rarity) >= keepRank then return true end
	if keepNames and keepNames[rarity] then return true end
	if keepKg and (tonumber(tool:GetAttribute("WeightKg")) or 0) >= keepKg then return true end
	return false
end

--!mv:omit
local function sellAnimals(force)
	if not force and store["Toggle>Plot>Sell>Only when plot is full"] ~= false and plotSlots() > 0 then return 0 end
	local remote = G.remote("BackpackSellRemote")
	if not remote or not remote:IsA("RemoteFunction") then return 0 end
	local list = {}
	for _, tool in ipairs(animalTools()) do
		if not keepTool(tool) then table.insert(list, tool) end
	end
	if #list == 0 then return 0 end
	local sold = 0
	for first = 1, #list, 200 do
		local batch = {}
		for i = first, math.min(first + 199, #list) do table.insert(batch, list[i]) end
		local ok = pcall(remote.InvokeServer, remote, batch)
		if ok then sold += #batch end
		task.wait(0.3)
	end
	Stats.sold += sold
	if sold > 0 then notify("Sell", ("Sold %d animal(s)"):format(sold), 3) end
	return sold
end

local farmOn = false
local lastWork = 0

--!mv:omit
local function bankAndStore()
	local banked = bankCarry()
	lastWork = now()
	if store["Toggle>Plot>Placement>Auto place animals"] ~= false then placeAll() end
	if store["Toggle>Plot>Sell>Auto sell animals"] then sellAnimals() end
	return banked
end

-- A guard takes the carry about 2.3 s after the grab, so another drop is only
-- worth a detour that is grabbed well inside that window.
local CHAIN_WINDOW = 1.6

--!mv:omit
local function chainPickup(grabbedAt)
	if store["Toggle>Farm>Drops>Fill satchel before banking"] == false then return nil end
	if (tonumber(attr("CarryCount")) or 0) >= (tonumber(attr("SatchelCapacity")) or 1) then return nil end
	local rp = rootPart()
	if not rp then return nil end
	local more = bestPickup(rp.Position, tonumber(store["Slider>Farm>Drops>Chain radius"]) or 60)
	if not more then return nil end
	local ok, pivot = pcall(more.GetPivot, more)
	if not ok then return nil end
	local travel = (pivot.Position - rp.Position).Magnitude / carrySpeed()
	if now() - grabbedAt + travel + 0.5 > CHAIN_WINDOW then return nil end
	return more
end

-- Escape in the same breath as the grab: the next cycle would cost up to a
-- frame budget plus the 0.2 s worker tick, and a guard is already on the carry.
--!mv:omit
-- One try per drop: retrying a lost carry only stacks anti-cheat violations
-- (live, the snipe loop went back for the same T-Rex four times).
local dropCooldownUntil = 0

local function grabAndMaybeBank(model)
	dropTried[model] = true
	if not grabPickup(model) then return false end
	local grabbedAt = now()
	lastWork = grabbedAt
	while true do
		local more = chainPickup(grabbedAt)
		if not more then break end
		dropTried[more] = true
		if not grabPickup(more) then break end
	end
	if not bankAndStore() then dropCooldownUntil = now() + 8 end
	return true
end

--!mv:omit
local function farmCycle()
	if not alive() then return end
	if attr("Jailed") or attr("CarryingJail") then
		setStatus("jailed, waiting")
		return
	end

	if carrying() then
		bankAndStore()
		return
	end

	if store["Toggle>Farm>Drops>Steal dropped animals"] ~= false and now() >= dropCooldownUntil then
		local rp = rootPart()
		local radius = store["Toggle>Farm>Drops>Only drops near me"] and (tonumber(store["Slider>Farm>Drops>Chain radius"]) or 60) or nil
		local drop = bestPickup(rp and rp.Position, radius)
		if drop then
			leaveTreadmill()
			grabAndMaybeBank(drop)
			return
		end
	end

	if store["Toggle>Farm>Eggs>Break eggs"] == false or now() < eggPauseUntil then
		setStatus(now() < eggPauseUntil and "hits ignored, waiting for drops" or "waiting for drops")
		if store["Toggle>Farm>Eggs>Train when idle"] then enterTreadmill() end
		return
	end

	local egg = pickEgg()
	if not egg then
		setStatus("no egg fits the filters")
		if store["Toggle>Farm>Eggs>Train when idle"] then enterTreadmill() end
		return
	end

	leaveTreadmill()
	local known = {}
	for _, model in ipairs(CollectionService:GetTagged("AnimalPickup")) do known[model] = true end
	local eggPosition = egg.Position
	local broken, reason = breakEgg(egg)
	if not broken then
		if reason then logError("break", reason) end
		return
	end
	lastWork = now()

	-- Live: the animal appears ~5.6 s after the last hit.
	setStatus("waiting for the hatch")
	local t0 = now()
	while now() - t0 < 7 do
		for _, model in ipairs(CollectionService:GetTagged("AnimalPickup")) do
			if not known[model] and pickupLive(model) then
				local ok, pivot = pcall(model.GetPivot, model)
				if ok and (pivot.Position - eggPosition).Magnitude < 40 then
					if store["Toggle>Farm>Drops>Skip filtered hatches"] and not pickupPasses(model) then return end
					grabAndMaybeBank(model)
					return
				end
			end
		end
		task.wait(0.05)
	end
end

local workers = {}

-- Each run owns a token, so a quick off/on never leaves two loops alive.
--!mv:omit
local function worker(name, interval, fn)
	if workers[name] then return end
	local token = {}
	workers[name] = token
	task.spawn(function()
		while workers[name] == token do
			local ok, err = pcall(fn)
			if not ok then logError(name, err) end
			local t0 = now()
			while workers[name] == token and now() - t0 < interval do task.wait(0.1) end
		end
	end)
end

local function stopWorker(name) workers[name] = nil end

-- Character moves are serialised so the farm, placing and the treadmill never fight.
local moving = false
--!mv:omit
local function exclusive(fn)
	return function()
		if moving then return end
		moving = true
		local ok, err = pcall(fn)
		moving = false
		if not ok then error(err, 0) end
	end
end

--!mv:omit
local function buyNextPickaxe()
	local cfg = G.pickaxe
	if not cfg or type(cfg.GetPrice) ~= "function" then return end
	local tier = (tonumber(attr("PickaxeTier")) or 1) + 1
	if cfg.Tiers and not cfg.Tiers[tier] then return end
	local ok, price = pcall(cfg.GetPrice, tier)
	if not ok or not tonumber(price) or (tonumber(attr("Cash")) or 0) < price then return end
	G.fire("PickaxeShopRequest", "Buy", tier)
	task.wait(0.6)
	G.fire("PickaxeShopRequest", "Equip", tier)
	notify("Pickaxe", "Bought tier " .. tier, 3)
end

--!mv:omit
local function buyNextTrail()
	local cfg = G.trails
	if not cfg or type(cfg.Trails) ~= "table" then return end
	local owned = {}
	for id in tostring(attr(cfg.OwnedAttribute or "OwnedTrails") or ""):gmatch("%d+") do owned[tonumber(id)] = true end
	local cash = tonumber(attr("Cash")) or 0
	local bestOwned = 0
	for _, trail in ipairs(cfg.Trails) do
		local id = tonumber(trail.Id)
		if id and owned[id] then bestOwned = math.max(bestOwned, id) end
	end
	for _, trail in ipairs(cfg.Trails) do
		local id, price = tonumber(trail.Id), tonumber(trail.Price)
		if id and price and not owned[id] and price <= cash then
			G.fire("TrailShopRequest", "Buy", id)
			task.wait(0.6)
			bestOwned = math.max(bestOwned, id)
			notify("Trail", "Bought trail " .. id, 3)
			break
		end
	end
	if bestOwned > 0 and tonumber(attr(cfg.EquippedAttribute or "EquippedTrail")) ~= bestOwned then
		G.fire("TrailShopRequest", "Equip", bestOwned)
	end
end

--!mv:omit
local function upgradePlot()
	local plot = ownPlot()
	local cfg = G.plotUpgrade
	if not plot or not cfg then return end
	local ok, cost = pcall(cfg.UpgradeCost, plot:GetAttribute("PlotLevel") or 1)
	if ok and tonumber(cost) and (tonumber(attr("Cash")) or 0) >= cost then G.fire("UpgradePlotRequest") end
end

--!mv:omit
local function upgradeTreadmill()
	local plot = ownPlot()
	if not plot then return end
	local cash = tonumber(attr("Cash")) or 0
	if plot:GetAttribute("TreadmillUnlocked") == false then
		local cost = G.treadmillUnlock and G.treadmillUnlock.Cost or 100
		if cash >= cost then G.fire(G.treadmillUnlock and G.treadmillUnlock.UnlockRemote or "UnlockTreadmillRequest") end
		return
	end
	local cfg = G.treadmillUpgrade
	if not cfg then return end
	local level = tonumber(plot:GetAttribute("TreadmillLevel")) or 1
	if cfg.MaxLevel and level >= cfg.MaxLevel then return end
	local ok, cost = pcall(cfg.UpgradeCost, level)
	if ok and tonumber(cost) and cash >= cost then G.fire("UpgradeTreadmillRequest") end
end

--!mv:omit
local function claimRewards()
	G.fire("IndexRemote", "ClaimAll", nil)
	task.wait(0.2)
	G.fire("OfflineRewardRemote", "Claim")
	task.wait(0.2)
	G.fire("GroupRewardRemote", "Claim")
end

--!mv:omit
local function hatchMergeEggs()
	local remote = G.remote("MergeMachineRemote")
	if not remote then return end
	for _, egg in ipairs(CollectionService:GetTagged("MergeEggPlaced")) do
		if egg:GetAttribute("OwnerUserId") == LocalPlayer.UserId and egg:GetAttribute("Ready") == true then
			pcall(remote.FireServer, remote, "HatchEgg", egg:GetAttribute("EggId"))
			task.wait(0.4)
		end
	end
end

local playerConns = {}

--!mv:omit
local function ensurePlayerLoop()
	if playerConns.heartbeat then return end
	playerConns.heartbeat = RunService.Heartbeat:Connect(function()
		local h = humanoid()
		if not h or inTreadmill() then return end
		if not store["Toggle>Player>Movement>Custom walk speed"] and h.WalkSpeed > 0 then naturalSpeed = h.WalkSpeed end
		if store["Toggle>Player>Movement>Custom walk speed"] then
			local speed = tonumber(store["Slider>Player>Movement>Walk speed"]) or 60
			if math.abs(h.WalkSpeed - speed) > 0.5 then h.WalkSpeed = speed end
		end
		if store["Toggle>Player>Movement>Custom jump power"] then
			h.UseJumpPower = true
			h.JumpPower = tonumber(store["Slider>Player>Movement>Jump power"]) or 60
		end
	end)
	playerConns.stepped = RunService.Stepped:Connect(function()
		if not store["Toggle>Player>Movement>Noclip"] then return end
		local c = character()
		if not c then return end
		for _, part in ipairs(c:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
		end
	end)
	playerConns.jump = UserInputService.JumpRequest:Connect(function()
		if not store["Toggle>Player>Movement>Infinite jump"] or inTreadmill() then return end
		local h = humanoid()
		if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
	end)
	playerConns.idle = LocalPlayer.Idled:Connect(function()
		if store["Toggle>Player>Utility>Anti AFK"] == false then return end
		pcall(function()
			local vu = game:GetService("VirtualUser")
			vu:CaptureController()
			vu:ClickButton2(Vector2.new())
		end)
	end)
end

-- The game's own AntiAfkController sends you to another server after 18 idle minutes.
local blockAfkRejoin = store["Toggle>Player>Utility>Block AFK server move"] ~= false
local rejoinHooked = false
--!mv:omit
local function hookAfkRejoin()
	if rejoinHooked or typeof(hookmetamethod) ~= "function" or typeof(getnamecallmethod) ~= "function" then return end
	local remote = G.remote("AntiAfkRejoinRemote")
	if not remote then return end
	rejoinHooked = true
	local original
	local hook = function(self, ...)
		if blockAfkRejoin and self == remote and getnamecallmethod() == "FireServer" then return nil end
		return original(self, ...)
	end
	if typeof(newcclosure) == "function" then hook = newcclosure(hook) end
	original = hookmetamethod(game, "__namecall", hook)
end

local espFolder
--!mv:omit
local function refreshEsp()
	if not store["Toggle>Player>Visuals>Drop ESP"] then
		if espFolder then espFolder:ClearAllChildren() end
		return
	end
	if not espFolder or not espFolder.Parent then
		espFolder = Instance.new("Folder")
		espFolder.Name = "LinkhiveEsp"
		espFolder.Parent = gui
	end
	local seen = {}
	for _, model in ipairs(CollectionService:GetTagged("AnimalPickup")) do
		if model:IsA("Model") and model.Parent then
			local key = model:GetDebugId()
			seen[key] = true
			if not espFolder:FindFirstChild(key) then
				local tag = Instance.new("BillboardGui")
				tag.Name = key
				tag.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
				tag.AlwaysOnTop = true
				tag.Size = UDim2.fromOffset(160, 34)
				tag.StudsOffset = Vector3.new(0, 4, 0)
				local text = Instance.new("TextLabel")
				text.BackgroundTransparency = 1
				text.Size = UDim2.fromScale(1, 1)
				text.Font = Enum.Font.GothamBold
				text.TextSize = 13
				text.TextStrokeTransparency = 0.4
				text.TextColor3 = rarityRank(model:GetAttribute("Rarity")) >= rarityRank("Mythic") and Color3.fromRGB(255, 120, 220) or Color3.fromRGB(255, 220, 90)
				text.Text = ("%s  $%s/s\n%s  %skg"):format(tostring(model:GetAttribute("AnimalName") or model.Name), formatNumber(pickupIncome(model)), tostring(model:GetAttribute("Rarity") or "?"), formatNumber(model:GetAttribute("WeightKg")))
				text.Parent = tag
				tag.Parent = espFolder
			end
		end
	end
	for _, child in ipairs(espFolder:GetChildren()) do
		if not seen[child.Name] then child:Destroy() end
	end
end

local function zoneCenter(index)
	local hitboxes = workspace:FindFirstChild("Build") and workspace.Build:FindFirstChild("ZoneHitboxes")
	local part = hitboxes and hitboxes:FindFirstChild(tostring(index))
	if not part then return nil end
	local pos = part:IsA("BasePart") and part.Position or part:GetPivot().Position
	local floor = groundBelow(Vector3.new(pos.X, 20, pos.Z), { character() })
	return (floor or Vector3.new(pos.X, 3, pos.Z)) + Vector3.new(0, 3, 0)
end

--!mv:omit
local function httpPostJson(url, body)
	local sender = (typeof(request) == "function" and request) or (typeof(http_request) == "function" and http_request)
	if not sender and type(getgenv) == "function" then
		local env = getgenv()
		sender = type(env.request) == "function" and env.request or (type(env.http) == "table" and env.http.request) or nil
	end
	if type(sender) ~= "function" then return false, "This executor cannot send web requests" end
	local ok, result = pcall(sender, { Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = body })
	if not ok then return false, tostring(result) end
	local code = type(result) == "table" and tonumber(result.StatusCode or result.Status) or nil
	if code and (code < 200 or code >= 300) then return false, "Discord replied with HTTP " .. code end
	return true
end

local webhookStatus
local webhookSentAt = 0

--!mv:omit
local function postWebhook(title, description, colour, force)
	if not force and store["Toggle>Webhook>Discord Webhook>Enable webhook"] ~= true then return false, "disabled" end
	local url = tostring(store["Input>Webhook>Discord Webhook>Webhook URL"] or "")
	if not url:find("^https://") then return false, "Add a Discord webhook URL first" end
	local wait = 2 - (now() - webhookSentAt)
	if wait > 0 then task.wait(wait) end
	webhookSentAt = now()
	local name = tostring(store["Input>Webhook>Discord Webhook>Bot name"] or "")
	local ok, body = pcall(HttpService.JSONEncode, HttpService, {
		username = name ~= "" and name or "Linkhive",
		embeds = { {
			title = tostring(title),
			description = tostring(description),
			color = colour or 0xFFC700,
			footer = { text = "Linkhive - " .. GAME_NAME },
			timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		} },
	})
	if not ok then return false, "Could not encode the message" end
	local sent, err = httpPostJson(url, body)
	setText(webhookStatus, sent and ("Last post: " .. tostring(title)) or ("Post failed: " .. tostring(err)))
	return sent, err
end

sendWebhook = function(title, description, colour)
	task.spawn(postWebhook, title, description, colour)
end

local function sessionSummary()
	local elapsed = math.max(now() - Stats.startedAt, 1)
	local gained = (tonumber(attr("Cash")) or 0) - Stats.startCash
	return ("Eggs broken: %d\nAnimals banked: %d\nPlaced: %d   Sold: %d\nCash: $%s (+$%s, $%s/h)\nSpeed power: %s\nSession: %s"):format(
		Stats.eggs, Stats.banked, Stats.placed, Stats.sold,
		formatNumber(attr("Cash")), formatNumber(gained), formatNumber(gained / elapsed * 3600),
		formatNumber(attr("SpeedPower")), formatClock(elapsed))
end

local connections = {}

do
	local banked = G.remote("AnimalBankedRemote")
	if banked then
		table.insert(connections, banked.OnClientEvent:Connect(function(list)
			bankedSignal += 1
			if type(list) ~= "table" then return end
			for _, entry in ipairs(list) do
				local name = type(entry) == "table" and tostring(entry.Name) or tostring(entry)
				local count = type(entry) == "table" and tonumber(entry.Count) or 1
				Stats.banked += count
				local info = pickupInfo[name] or {}
				local rarity = tostring(info.rarity or "Unknown")
				local text = ("**%s** (%s, %skg) is safe on your plot."):format(name, rarity, formatNumber(info.kg))
				if store["Toggle>Webhook>Events>Animal banked"] ~= false then
					sendWebhook("Animal banked", text, 0x2E7D32)
				end
				local rareFrom = rarityRank(store["Dropdown>Webhook>Events>Rare from"] or "Mythic")
				if store["Toggle>Webhook>Events>Rare animal"] and rarityRank(info.rarity) >= rareFrom then
					sendWebhook("Rare animal stolen", text, 0xFF55CC)
				end
				if store["Toggle>Farm>Status>Verbose notifications"] then notify("Banked", name .. " (" .. rarity .. ")", 2) end
			end
		end))
	end

	for _, name in ipairs({ "EggHitConfirmed", "EggHitRejected" }) do
		local remote = G.remote(name)
		if remote then
			table.insert(connections, remote.OnClientEvent:Connect(function(egg)
				if typeof(egg) == "Instance" then hitReplies[egg] = (hitReplies[egg] or 0) + 1 end
			end))
		end
	end

	local caughtAt = 0
	table.insert(connections, LocalPlayer:GetAttributeChangedSignal("BeingChased"):Connect(function()
		if LocalPlayer:GetAttribute("BeingChased") ~= nil then return end
		local before = bankedSignal
		task.delay(0.6, function()
			if bankedSignal == before and not carrying() and now() - caughtAt > 2 and farmOn then
				caughtAt = now()
				Stats.caught += 1
				if store["Toggle>Webhook>Events>Caught by a guard"] then
					sendWebhook("Caught", "A guard took the carry back.", 0xB3261E)
				end
			end
		end)
	end))
end

--!mv:omit
local function shutdown()
	farmOn = false
	blockAfkRejoin = false
	table.clear(workers)
	for _, conn in pairs(playerConns) do pcall(function() conn:Disconnect() end) end
	for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
	pcall(function() fpsConn:Disconnect() end)
	pcall(function() gui:Destroy() end)
	pcall(function()
		for _, child in ipairs(guiParent():GetChildren()) do
			if child.Name == "Linkhive" or child.Name == "LinkhiveGui" then child:Destroy() end
		end
	end)
end

if typeof(getgenv) == "function" then
	getgenv().__LH_BSE_INSTANCE = { stop = shutdown }
end

local win
if Airflow then
	local ok, res = pcall(function()
		return Airflow:CreateWindow({
			Name = HUB_NAME,
			LoadingSubtitle = "discord.gg/Linkhive",
			Icon = AIRFLOW_ICON,
			Theme = "Linkhive",
			ToggleUIKeybind = "G",
			Size = UDim2.fromOffset(640, 480),
			MinSize = Vector2.new(360, 320),
			OpenButton = { Title = "Linkhive Hub", Icon = AIRFLOW_ICON },
			Loading = {
				Enabled = true,
				Title = "Linkhive Hub",
				Text = "Starting",
				Steps = { "Reading game data", "Loading interface", "Almost there" },
				Duration = 1.2,
			},
			ConfigurationSaving = { Enabled = false },
			Parent = guiParent(),
		})
	end)
	if ok then win = res else warn("[Linkhive] CreateWindow failed: " .. tostring(res)) end
end

-- Airflow hides tabs created before its intro ends and ships a zero-width tab scrollbar.
--!mv:omit
local function revealTabs()
	if not win then return end
	for _, afTab in ipairs(type(win.Tabs) == "table" and win.Tabs or {}) do
		local button = afTab and afTab._button
		if button then pcall(function() button.Visible = true end) end
	end
	pcall(function()
		if win.TabList and win.TabList.ScrollBarThickness == 0 then win.TabList.ScrollBarThickness = 4 end
	end)
end

-- Elements are built a frame budget at a time so injecting never hitches the game.
local BUILD_BUDGET = 0.012
local buildFrame = os.clock()
--!mv:omit
local function buildYield()
	if os.clock() - buildFrame < BUILD_BUDGET then return end
	task.wait()
	buildFrame = os.clock()
end

local handles = {}
local restoreQueue = {}

--!mv:omit
local function tCall(tab, short, long, arg)
	local fn = tab[short]
	if type(fn) ~= "function" then fn = tab[long] end
	if type(fn) ~= "function" then return nil end
	local ok, el = pcall(fn, tab, arg)
	buildYield()
	return ok and el or nil
end

local function tSection(tab, name) return tCall(tab, "Section", "CreateSection", name) end
local function tParagraph(tab, cfg) return tCall(tab, "Paragraph", "CreateParagraph", cfg) end

--!mv:omit
local function tLabel(tab, cfg)
	if type(tab.Label) == "function" then return tCall(tab, "Label", "Label", cfg) end
	return tCall(tab, "CreateParagraph", "CreateLabel", { Title = cfg.Name, Name = cfg.Name, Content = cfg.Text, Text = cfg.Text })
end

-- Keys are "Kind>Tab>Section>Name", the same scheme every Linkhive port saves with.
--!mv:omit
local function bind(kind, tab, section, name, default, callback, build)
	local key = kind .. ">" .. tab.Name .. ">" .. section .. ">" .. name
	if store[key] == nil then store[key] = default end
	local value = store[key]
	local el = build(value, function(v)
		store[key] = v
		saveSoon()
		if callback then task.spawn(pcall, callback, v) end
	end)
	handles[key] = el
	if kind == "Toggle" and value == true and callback then table.insert(restoreQueue, callback) end
	return el
end

local function addToggle(tab, section, name, desc, default, callback)
	return bind("Toggle", tab, section, name, default == true, callback, function(value, onChange)
		return tCall(tab, "Toggle", "CreateToggle", { Name = name, Desc = desc, Default = value, Callback = onChange })
	end)
end

local function addSlider(tab, section, name, desc, min, max, step, default, suffix, callback)
	return bind("Slider", tab, section, name, default, callback, function(value, onChange)
		return tCall(tab, "Slider", "CreateSlider", { Name = name, Desc = desc, Min = min, Max = max, Step = step, Suffix = suffix, Default = tonumber(value) or default, Callback = onChange })
	end)
end

local function addDropdown(tab, section, name, desc, options, default, multi, callback)
	return bind("Dropdown", tab, section, name, default, callback, function(value, onChange)
		return tCall(tab, "Dropdown", "CreateDropdown", { Name = name, Desc = desc, Options = options, Multi = multi == true, Placeholder = multi and "Any" or nil, Default = value, Callback = onChange })
	end)
end

local function addInput(tab, section, name, desc, placeholder, default, callback)
	return bind("Input", tab, section, name, default or "", callback, function(value, onChange)
		return tCall(tab, "Input", "CreateInput", { Name = name, Desc = desc, PlaceholderText = placeholder, Default = value, Callback = onChange })
	end)
end

local function addButton(tab, name, desc, style, callback)
	return tCall(tab, "Button", "CreateButton", {
		Name = name,
		Desc = desc,
		Style = style,
		Callback = function() task.spawn(pcall, callback) end,
	})
end

local function toggleWorker(name, interval, fn)
	return function(on)
		if on then worker(name, interval, fn) else stopWorker(name) end
	end
end

local labels = {}

local tabBuilders = {}

tabBuilders.Home = function(tab)
	tSection(tab, "Welcome")
	labels.hello = tLabel(tab, { Name = "Hello", Text = "Loading your profile..." })
	labels.account = tLabel(tab, { Name = "Account", Text = "Reading account data..." })
	labels.session = tLabel(tab, { Name = "Session", Text = "Reading session data..." })

	tSection(tab, "Live Stats")
	labels.status = tLabel(tab, { Name = "Now", Text = "idle" })
	labels.stats = tLabel(tab, { Name = "Stats", Text = "..." })
	labels.field = tLabel(tab, { Name = "Field", Text = "..." })

	tSection(tab, "Quick actions")
	addButton(tab, "Teleport to plot", "Jump to your base", nil, function()
		local point = bankPoint()
		if point then leaveTreadmill() moveTo(point) end
	end)
	addButton(tab, "Leave treadmill", "Same as jumping off the belt", nil, leaveTreadmill)
	addButton(tab, "Drop carried animal", "Let go of whatever you are holding", nil, function() G.fire("DropCarriedRemote") end)
	addButton(tab, "Reset character", "Respawn if you get stuck", "Danger", function()
		local h = humanoid()
		if h then h.Health = 0 end
	end)
end

tabBuilders.Farm = function(tab)
	tSection(tab, "Auto farm")
	addToggle(tab, "Auto farm", "Auto break & steal", "Break eggs, grab what hatches, bring it home and bank it. Drops other players leave behind are taken too", false, function(on)
		farmOn = on
		if on then
			worker("farm", 0.2, exclusive(farmCycle))
		else
			stopWorker("farm")
			setStatus("idle")
		end
	end)

	tSection(tab, "Eggs")
	addToggle(tab, "Eggs", "Break eggs", "Off = only steal drops that are already on the ground", true)
	addDropdown(tab, "Eggs", "Priority", "Which egg to break next", { "Best zone", "Fewest hits", "Heaviest", "Nearest" }, "Best zone")
	addSlider(tab, "Eggs", "Max hits per egg", "Skip eggs that need more pickaxe hits than this at your damage", 1, 200, 1, 40, " hits")
	addDropdown(tab, "Eggs", "Zones", "Only break eggs in these zones (none ticked = any)", ZONE_LABELS, {}, true)
	addDropdown(tab, "Eggs", "Egg types", "Only these eggs, weakest first (none ticked = any)", EGG_TYPES, {}, true)
	addInput(tab, "Eggs", "Min egg weight", "Skip eggs lighter than this many kg", "e.g. 50", "")
	addToggle(tab, "Eggs", "Train when idle", "Walk onto your treadmill whenever nothing is worth breaking", true)

	tSection(tab, "Drops")
	addToggle(tab, "Drops", "Steal dropped animals", "Grab animals lying on the field before breaking anything new", true)
	addDropdown(tab, "Drops", "Drop priority", "Which drop to go for first. Highest income uses the game's own cash per second for that animal", { "Highest income", "Rarest", "Closest to home" }, "Highest income")
	addInput(tab, "Drops", "Min income/s", "Ignore drops earning less than this per second (5K, 2M ...)", "e.g. 5K", "")
	addToggle(tab, "Drops", "Snipe in any zone", "Go for the best drop anywhere, even in zones you can't outrun yet. Live at 7K speed power every zone 6-7 snipe got pulled back and caught; only worth it once your power is high", false)
	addSlider(tab, "Drops", "Hold after teleport", "Teleport escape only: seconds to stay put after a teleport or respawn before grabbing. Under ~6 s the jump home gets rejected, and repeated rejections get the account banned", 0, 15, 0.5, 6, " s")
	addSlider(tab, "Drops", "Max home distance", "Only break eggs and take drops this close to a safe zone. Guards speed up the further they chase: live, carries banked every time up to 190 studs out and were caught every time from 240. 0 = any distance", 0, 2000, 10, 200, " st")
	addDropdown(tab, "Drops", "Escape mode", "How a grabbed animal gets home. Glide walks it home at Carry speed and never gets pulled back; with Only zones I can outrun on, the guard is always slower. Teleport waits the hold above, jumps to just before the red line and walks across; if the server pulls the jump back it walks home from there", { "Glide", "Teleport" }, "Glide")
	addSlider(tab, "Drops", "Walk in from", "Teleport escape lands this many studs before the red safe-zone line and walks the animal across it", 10, 30, 1, 20, " st")
	addToggle(tab, "Drops", "Only zones I can outrun", "Skip eggs and drops whose guard would be faster than you, using the game's own chase math (rare and big animals need more speed power)", true)
	addToggle(tab, "Drops", "Only drops near me", "Ignore drops further away than the chain radius", false)
	addToggle(tab, "Drops", "Fill satchel before banking", "With a bigger satchel, pick up nearby drops before heading home", true)
	addSlider(tab, "Drops", "Chain radius", "How far to look for another drop while carrying", 10, 400, 5, 60, " st")
	addToggle(tab, "Drops", "Skip filtered hatches", "Leave your own hatch on the ground when it fails the filters below", false)
	addDropdown(tab, "Drops", "Min rarity", "Ignore drops below this rarity", RARITIES, RARITIES[1])
	addDropdown(tab, "Drops", "Rarities", "Only these rarities (none ticked = any)", RARITIES, {}, true)
	addInput(tab, "Drops", "Min weight", "Ignore drops lighter than this many kg", "e.g. 100", "")

	tSection(tab, "Status")
	addToggle(tab, "Status", "Verbose notifications", "Toast every banked animal", false)
	labels.farmStatus = tLabel(tab, { Name = "Status", Text = "idle" })
end

tabBuilders.Plot = function(tab)
	tSection(tab, "Placement")
	addToggle(tab, "Placement", "Auto place animals", "Put banked animals on your plot while there is room", true, toggleWorker("place", 4, exclusive(function()
		if farmOn then return end
		placeAll()
	end)))
	addButton(tab, "Place now", "Single pass", nil, exclusive(placeAll))
	addToggle(tab, "Placement", "Auto equip best", "Let the game swap your best animals onto the plot", false, toggleWorker("equipBest", 60, function()
		G.fire("PetsInventoryRemote", "EquipBest", nil)
	end))
	addToggle(tab, "Placement", "Auto upgrade plot", "Buy plot upgrades (more animal slots) when affordable", false, toggleWorker("upgradePlot", 6, upgradePlot))

	tSection(tab, "Sell")
	addToggle(tab, "Sell", "Auto sell animals", "Sell animals you are holding that the filters below do not keep", false, toggleWorker("sell", 10, function()
		if not farmOn then sellAnimals() end
	end))
	addToggle(tab, "Sell", "Only when plot is full", "Keep everything while there is still room to place it", true)
	addDropdown(tab, "Sell", "Keep rarity from", "Never sell this rarity or anything rarer", RARITIES, "Mythic")
	addDropdown(tab, "Sell", "Never sell rarities", "Extra rarities to always keep", RARITIES, {}, true)
	addInput(tab, "Sell", "Keep heavier than", "Never sell animals at or above this many kg", "e.g. 500", "")
	addButton(tab, "Sell now", "One pass with the filters above, ignoring plot space", "Danger", function() sellAnimals(true) end)

	tSection(tab, "Merge eggs")
	addToggle(tab, "Merge eggs", "Auto hatch ready eggs", "Hatch your merge machine eggs once they are ready", false, toggleWorker("mergeHatch", 15, hatchMergeEggs))
end

tabBuilders.Progress = function(tab)
	tSection(tab, "Treadmill")
	addToggle(tab, "Treadmill", "Auto treadmill", "Stay on your treadmill while the farm is off", false, toggleWorker("treadmill", 3, exclusive(function()
		if not farmOn then enterTreadmill() end
	end)))
	addToggle(tab, "Treadmill", "Auto upgrade treadmill", "Unlock and upgrade the treadmill when affordable", false, toggleWorker("upgradeTreadmill", 6, upgradeTreadmill))
	addButton(tab, "Walk onto treadmill", "Start a session now", nil, exclusive(enterTreadmill))

	tSection(tab, "Shops")
	addToggle(tab, "Shops", "Auto buy pickaxe", "Buy and equip the next pickaxe tier when affordable", false, toggleWorker("pickaxe", 8, buyNextPickaxe))
	addToggle(tab, "Shops", "Auto buy trails", "Buy the next trail when affordable and wear the best one", false, toggleWorker("trails", 12, buyNextTrail))

	tSection(tab, "Free rewards")
	addToggle(tab, "Free rewards", "Auto claim", "Index, offline cash and group rewards", true, toggleWorker("claims", 60, claimRewards))
	addButton(tab, "Claim now", "Single pass", nil, claimRewards)
end

tabBuilders.Teleport = function(tab)
	tSection(tab, "Zones")
	for i, label in ipairs(ZONE_LABELS) do
		local zone = ZONES[i]
		addButton(tab, "Zone " .. label, ("Guard: %s   Recommended power: %s"):format(tostring(zone.Guard), formatNumber(zone.RequiredPower)), nil, function()
			local point = zoneCenter(i)
			if point then leaveTreadmill() moveTo(point) end
		end)
	end
	tSection(tab, "Places")
	addButton(tab, "My plot", "Your base", nil, function()
		local point = bankPoint()
		if point then leaveTreadmill() moveTo(point) end
	end)
	addButton(tab, "Fuse machine", "Middle of the map", nil, function()
		local m = workspace:FindFirstChild("FuseMachine")
		if m then leaveTreadmill() moveTo(m:GetPivot().Position + Vector3.new(0, 4, 8)) end
	end)
	addButton(tab, "Egg machine", "Middle of the map", nil, function()
		local m = workspace:FindFirstChild("EggMachine")
		if m then leaveTreadmill() moveTo(m:GetPivot().Position + Vector3.new(0, 4, 8)) end
	end)
end

tabBuilders.Player = function(tab)
	ensurePlayerLoop()
	tSection(tab, "Movement")
	addDropdown(tab, "Movement", "Travel mode", "Empty-handed trips. Glide moves at 1.6x walk speed (faster gets snapped back by the server). Fast also respawn-teleports (about 1.6 s anywhere) for trips that would glide over 4 s; frequent resets make the server ignore hits. Carries always glide at Carry speed", { "Glide", "Fast", "Respawn teleport", "Teleport" }, "Glide")
	addSlider(tab, "Movement", "Carry speed", "Speed home with an animal, times your walk speed. The server moves a carrier at its own pace and banks when that copy arrives; above ~1.6x the gap grows on long trips until the animal is dropped and the anti-cheat kicks (live: 2x over 260 studs lost 3/3, then a kick)", 1, 2, 0.1, 1.6, "x")
	addToggle(tab, "Movement", "Custom walk speed", "Override the game walk speed. The server checks movement against your real speed, so keep it modest", false)
	addSlider(tab, "Movement", "Walk speed", "Game base is 18", 16, 300, 1, 60, "")
	addToggle(tab, "Movement", "Custom jump power", "Override jump power", false)
	addSlider(tab, "Movement", "Jump power", "Default is 50", 20, 250, 1, 60, "")
	addToggle(tab, "Movement", "Infinite jump", "Jump again in mid air", false)
	addToggle(tab, "Movement", "Noclip", "Walk through walls", false)

	tSection(tab, "Visuals")
	addToggle(tab, "Visuals", "Drop ESP", "Name, rarity and weight over every animal on the ground", false, function(on)
		toggleWorker("esp", 1, refreshEsp)(on)
		if not on then refreshEsp() end
	end)

	tSection(tab, "Utility")
	addToggle(tab, "Utility", "Anti AFK", "Stop Roblox from idling you out", true)
	addToggle(tab, "Utility", "Block AFK server move", "The game moves idle players to another server after 18 minutes, which would stop the hub", true, function(on)
		blockAfkRejoin = on
		if on then hookAfkRejoin() end
	end)
end

tabBuilders.Webhook = function(tab)
	tSection(tab, "Discord Webhook")
	tParagraph(tab, { Name = "How it works", Title = "How it works", Content = "Paste a Discord webhook URL, switch the sender on and pick the events you want. Linkhive posts a short embed for each one." })
	addInput(tab, "Discord Webhook", "Webhook URL", "https://discord.com/api/webhooks/...", "https://discord.com/api/webhooks/...", "")
	addInput(tab, "Discord Webhook", "Bot name", "Name the posts show", "Linkhive", "Linkhive")
	addToggle(tab, "Discord Webhook", "Enable webhook", "Nothing is posted while this is off", false)

	tSection(tab, "Events")
	addToggle(tab, "Events", "Animal banked", "Post every animal that reaches your plot", true)
	addToggle(tab, "Events", "Rare animal", "Extra post when the banked animal is rare", false)
	addDropdown(tab, "Events", "Rare from", "This rarity and above counts as rare", RARITIES, "Mythic")
	addToggle(tab, "Events", "Caught by a guard", "Post when a guard takes the carry back", false)
	addToggle(tab, "Events", "Session summary", "Post totals every few minutes", false, toggleWorker("summary", 60, function()
		local every = (tonumber(store["Slider>Webhook>Events>Summary every"]) or 30) * 60
		if now() - (Stats.summaryAt or Stats.startedAt) < every then return end
		Stats.summaryAt = now()
		postWebhook("Session summary", sessionSummary(), 0xFFC700)
	end))
	addSlider(tab, "Events", "Summary every", "Minutes between summaries", 5, 240, 5, 30, " min")

	tSection(tab, "Test")
	webhookStatus = tLabel(tab, { Name = "Status", Text = "Idle" })
	addButton(tab, "Send test message", "Posts a sample embed to the URL above", nil, function()
		local ok, err = postWebhook("Linkhive test", "If you can read this, the webhook is wired up correctly.\n\n" .. sessionSummary(), 0xFFC700, true)
		setText(webhookStatus, ok and "Test message sent" or ("Test failed: " .. tostring(err)))
	end)
end

--!mv:omit
local function importConfig(raw)
	raw = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^LHCFG1:", "")
	if #raw < 2 then return nil, "Nothing to import" end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(decoded) ~= "table" then return nil, "That is not a Linkhive config" end
	local applied = 0
	for key, value in pairs(decoded) do
		if type(key) == "string" and not key:find("^Input>Config>") then
			store[key] = value
			local el = handles[key]
			if el and type(el.Set) == "function" then pcall(el.Set, el, value) end
			applied += 1
		end
	end
	saveNow()
	return applied
end

tabBuilders.Config = function(tab)
	tSection(tab, "Share config")
	tParagraph(tab, { Name = "How it works", Title = "How it works", Content = "Every setting saves itself to " .. CONFIG_FILE .. ". Press Copy and send the text to a friend; they paste it below and press Import." })
	local configStatus
	addButton(tab, "Copy my config", "Puts every setting on the clipboard", nil, function()
		local out = {}
		for key, value in pairs(store) do
			if not key:find("^Input>Webhook>") and not key:find("^Input>Config>") then out[key] = value end
		end
		local text = "LHCFG1:" .. HttpService:JSONEncode(out)
		local copied = typeof(setclipboard) == "function" and pcall(setclipboard, text)
		setText(configStatus, copied and ("Copied " .. #text .. " characters (webhook URL left out)") or "Clipboard is not available on this executor")
	end)
	addInput(tab, "Share config", "Pasted config", "Paste a shared config here", "LHCFG1:{...}", "")
	addButton(tab, "Import pasted config", "Apply the pasted settings", "Danger", function()
		local applied, err = importConfig(store["Input>Config>Share config>Pasted config"])
		setText(configStatus, applied and ("Imported " .. applied .. " settings") or err)
	end)
	configStatus = tLabel(tab, { Name = "Status", Text = "Ready" })

	tSection(tab, "Profile")
	addButton(tab, "Save now", "Force a write to disk", nil, function()
		saveNow()
		setText(configStatus, "Saved")
	end)
	addButton(tab, "Reset to defaults", "Wipes the saved file. Re-inject afterwards", "Danger", function()
		store = {}
		saveNow()
		setText(configStatus, "Reset. Re-inject to load the defaults")
	end)
	addButton(tab, "Unload Linkhive", "Stop every loop and close the window", "Danger", shutdown)
end

tabBuilders.Developer = function(tab)
	tSection(tab, "Team")
	tParagraph(tab, { Name = "Who builds Linkhive", Title = "Who builds Linkhive", Content = "The developers behind Linkhive and its " .. GAME_NAME .. " automation suite." })
	tCall(tab, "Button", "CreateButton", {
		Name = "Linkhive.lol", Description = "Lead Developer", Desc = "Lead Developer",
		Icon = AIRFLOW_ICON, IconSize = 32, UntintIcon = true,
		Callback = function() notify("Linkhive.lol", "Lead Developer", 4) end,
	})
	tCall(tab, "Button", "CreateButton", {
		Name = "afkar.lol", Description = "Developer", Desc = "Developer",
		Icon = AFKAR_AVATAR, IconSize = 32, UntintIcon = true,
		Callback = function() notify("afkar.lol", "Developer", 4) end,
	})
	tParagraph(tab, { Name = "Credits", Title = "Credits", Content = "Interface built on Airflow-UI by PookiePepelsss." })
	addButton(tab, "Copy Discord", "discord.gg/Linkhive", nil, function()
		pcall(setclipboard, "discord.gg/Linkhive")
		notify("Developer", "Copied", 2)
	end)

	tSection(tab, "Server")
	addButton(tab, "Rejoin", "Same server", nil, function()
		pcall(TeleportService.TeleportToPlaceInstance, TeleportService, PLACE_ID, game.JobId, LocalPlayer)
	end)
	addButton(tab, "Server hop", "Any other server", nil, function()
		pcall(TeleportService.Teleport, TeleportService, PLACE_ID, LocalPlayer)
	end)

	tSection(tab, "Diagnostics")
	labels.diag = tLabel(tab, { Name = "Diagnostics", Text = "..." })
	addButton(tab, "Copy last error", "For bug reports", nil, function()
		pcall(setclipboard, tostring(Stats.lastError or "none"))
	end)
end

tabBuilders.Updates = function(tab)
	tSection(tab, "What's new")
	tParagraph(tab, { Name = HUB_VERSION, Title = HUB_VERSION, Content = "First release for " .. GAME_NAME .. ".\n- Auto break & steal: break eggs, grab the hatch and any dropped animal, bank it at home\n- Zone, egg type, hits, weight and rarity filters\n- Respawn teleport to any egg or drop in about 2s, carries glide to the nearest safe spot\n- Auto place, sell, equip best and plot upgrades\n- Treadmill training, treadmill / pickaxe / trail upgrades, free rewards\n- Drop ESP, movement tweaks, AFK protection\n- Webhook, shareable config" })
end

local TAB_ORDER = { "Home", "Farm", "Plot", "Progress", "Teleport", "Player", "Webhook", "Config", "Developer", "Updates" }

local pillLabel

--!mv:omit
local function buildPill()
	if not UIKit or type(UIKit.corner) ~= "function" then return end
	local frame = Instance.new("Frame")
	frame.Name = "LinkhivePill"
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.new(0, 18, 1, -18)
	frame.Size = UDim2.new(0, 230, 0, 36)
	frame.BackgroundColor3 = C.BG
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	frame.ZIndex = 500
	frame.Parent = gui
	UIKit.corner(frame, 10)
	if type(UIKit.addLivingStroke) == "function" then UIKit.addLivingStroke(frame, 1.2) end

	local title = UIKit.label(frame, "LINKHIVE", UDim2.new(1, -16, 0, 14), C.TEXT, Enum.Font.GothamBold)
	title.Position = UDim2.new(0, 10, 0, 3)
	title.TextSize = 11
	title.ZIndex = 501
	if type(UIKit.liveGrad) == "function" then pcall(UIKit.liveGrad, title) end

	pillLabel = UIKit.label(frame, "idle", UDim2.new(1, -16, 0, 12), C.DIM, Enum.Font.GothamMedium)
	pillLabel.Position = UDim2.new(0, 10, 0, 18)
	pillLabel.TextSize = 9.5
	pillLabel.ZIndex = 501

	if type(UIKit.drag) == "function" then pcall(UIKit.drag, frame, frame) end
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, 0, 1, 0)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.ZIndex = 502
	button.Parent = frame
	button.MouseButton1Click:Connect(function()
		if win then pcall(function() win:Toggle(not win.Open) end) end
	end)
end

--!mv:omit
local function fieldSummary()
	local eggs, pickups = 0, 0
	for _, egg in ipairs(CollectionService:GetTagged("BreakableEgg")) do
		if egg:IsA("BasePart") and eggLive(egg) then eggs += 1 end
	end
	for _, model in ipairs(CollectionService:GetTagged("AnimalPickup")) do
		if model.Parent then pickups += 1 end
	end
	return eggs, pickups
end

--!mv:omit
local function refreshLabels()
	local elapsed = math.max(now() - Stats.startedAt, 1)
	local gained = (tonumber(attr("Cash")) or 0) - Stats.startCash
	local hour = tonumber(os.date("%H")) or 12
	setText(labels.hello, ("%s, %s. Welcome back to Linkhive."):format(greetingForHour(hour), LocalPlayer.DisplayName or LocalPlayer.Name))
	local free, placed, max = plotSlots()
	setText(labels.account, ("Cash: $%s (%s/s)   |   Speed power: %s   |   Pickaxe: tier %s (%s dmg)   |   Satchel: %s/%s   |   Plot: %d/%d"):format(
		formatNumber(attr("Cash")), formatNumber(attr("CashPerSecond")), formatNumber(attr("SpeedPower")),
		tostring(attr("PickaxeTier") or "?"), formatNumber(pickaxeDamage()),
		tostring(attr("CarryCount") or 0), tostring(attr("SatchelCapacity") or 1), placed or 0, max or 0))
	setText(labels.session, ("Players: %d   |   Frame rate: %d fps   |   Server uptime: %s   |   Session: %s   |   Earned: $%s ($%s/h)"):format(
		#Players:GetPlayers(), currentFps, formatClock(workspace.DistributedGameTime), formatClock(elapsed),
		formatNumber(gained), formatNumber(gained / elapsed * 3600)))
	setText(labels.status, status)
	setText(labels.farmStatus, status)
	setText(labels.stats, ("Eggs broken: %d   |   Grabbed: %d   |   Banked: %d   |   Placed: %d   |   Sold: %d   |   Refused: %d   |   Caught: %d"):format(
		Stats.eggs, Stats.grabs, Stats.banked, Stats.placed, Stats.sold, Stats.refused, Stats.caught))
	local eggs, pickups = fieldSummary()
	setText(labels.field, ("%d eggs standing, %d animals on the ground, your damage %s per hit"):format(eggs, pickups, formatNumber(pickaxeDamage())))
	setText(labels.diag, ("Version %s   |   Workers: %s   |   Last error: %s"):format(HUB_VERSION, (function()
		local names = {}
		for name, on in pairs(workers) do if on then table.insert(names, name) end end
		table.sort(names)
		return #names > 0 and table.concat(names, ", ") or "none"
	end)(), tostring(Stats.lastError or "none")))
	if pillLabel then
		pcall(function()
			pillLabel.Text = ("%s  |  banked %d"):format(status, Stats.banked)
		end)
	end
end

task.spawn(function()
	if blockAfkRejoin then hookAfkRejoin() end
	ensurePlayerLoop()

	if win then
		local tabs = {}
		for _, name in ipairs(TAB_ORDER) do
			local ok, tab = pcall(function() return win:CreateTab({ Name = name }) end)
			if ok and tab then tabs[name] = tab end
		end
		if tabs.Home then pcall(tabBuilders.Home, tabs.Home) end
		pcall(function() win:SelectTab("Home") end)
		local function openWindow()
			if win and not win.Open then pcall(function() win:Toggle(true) end) end
		end
		openWindow()
		for _, d in ipairs({ 1.4, 2.2, 3.2 }) do task.delay(d, openWindow) end
		revealTabs()

		for _, name in ipairs(TAB_ORDER) do
			if name ~= "Home" and tabs[name] then
				local ok, err = pcall(tabBuilders[name], tabs[name])
				if not ok then warn("[Linkhive] building " .. name .. " failed: " .. tostring(err)) end
			end
		end
		revealTabs()
		for _, d in ipairs({ 0.5, 1.5, 3.0 }) do task.delay(d, revealTabs) end
	end
	pcall(buildPill)

	for _, callback in ipairs(restoreQueue) do task.spawn(pcall, callback, true) end
	table.clear(restoreQueue)

	while gui.Parent do
		pcall(refreshLabels)
		task.wait(1)
	end
end)
