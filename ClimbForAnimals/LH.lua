--[[
	Linkhive :: Climb For Animals Eggs
	Place: 85738654635245  |  Creator: 100% GRIND (group 263413590)

	UI stack is the Linkhive/StealAnEgg one:
	  * Airflow-UI shell + the "Linkhive" amber theme
	  * ui/Linkhive_UI.luau       palette + drawing primitives   (LH_UI_BASE)
	  * ui/Linkhive_Overlays.luau Notify / Banner / RiskBadge / Splash

	Game layer talks to the Knit services that the client already trusts:
	  EggSpawnService      ClaimEgg / DropEgg
	  EggHatchService      Hatch / CompleteHatch
	  EggPlacementService  RequestToPlace
	  TreadmillService     ActivateTreadmill / DeactivateTreadmill / RequestToUpgrade
	  AnimalLoadoutService Request("EquipBest")
	  AnimalSellService    Request("SellList", keys)
	  IndexService         ClaimAll
	  DailyRewardsService  Claim
	  GroupRewardService   ClaimReward
	  CashFlowService      ClaimOfflineCash
	  RebirthService       Request

	Every remote goes through G.remote(), which is promise-aware, timeout
	guarded and never throws. A dead remote only kills its own feature.
]]

-- ============================================================================
-- MoonVeil dev shims (kept so the file parses/runs un-obfuscated)
-- ============================================================================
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

-- ============================================================================
-- Single instance
-- Re-injecting used to leave the previous copy running, and two copies fight
-- over the character: one teleports away while the other is claiming, so both
-- starve. Any earlier copy is shut down before this one starts.
-- ============================================================================
if typeof(getgenv) == "function" then
	local previous = getgenv().__LH_CFA_INSTANCE
	if previous and type(previous.stop) == "function" then pcall(previous.stop) end
end

-- ============================================================================
-- Constants
-- ============================================================================
local HUB_NAME = "Linkhive"
local HUB_VERSION = "1.0.0" -- agents, do not change 
local CONFIG_DIR = "Linkhive/ClimbForAnimals/"
local CONFIG_FILE = CONFIG_DIR .. "Config.json"

local AIRFLOW_URL = "https://raw.githubusercontent.com/PookiePepelsss/Airflow-UI/refs/heads/main/Source.luau"
local AIRFLOW_CACHE = "Linkhive_Airflow_CFA.luau"
local AIRFLOW_ICON = "rbxassetid://95796400321273"
local AFKAR_AVATAR = "rbxassetid://77873955243924"

local LH_UI_BASE = "https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/"
local LH_UI_CACHE_PREFIX = "Linkhive_CFA_"
local LH_UI_FILES = {
	UI       = "Linkhive_UI.luau",
	Overlays = "Linkhive_Overlays.luau",
}

local PLACE_ID = 85738654635245

-- ============================================================================
-- Services
-- ============================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

-- ============================================================================
-- Small utilities
-- ============================================================================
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
local function httpGet(url)
	local body
	pcall(function() body = game:HttpGet(url) end)
	return body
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

--!mv:omit
local function writeCache(name, text)
	pcall(function()
		if type(writefile) == "function" and type(text) == "string" then writefile(name, text) end
	end)
end

-- Network-first, cache-fallback fetch.
--!mv:omit
local function fetchSource(url, cacheName, minLength)
	local cached = readCache(cacheName)
	local remote = httpGet(url)
	if type(remote) == "string" and #remote >= (minLength or 64) then
		if remote ~= cached then writeCache(cacheName, remote) end
		return remote
	end
	return cached
end

local function formatNumber(n)
	n = tonumber(n) or 0
	local units = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
	local idx = 1
	while n >= 1000 and idx <= #units do
		n /= 1000
		idx += 1
	end
	if idx == 1 then return tostring(math.floor(n)) end
	return string.format("%.2f%s", n, units[idx - 1])
end

local function countKeys(t)
	local n = 0
	if type(t) == "table" then
		for _ in pairs(t) do n += 1 end
	end
	return n
end

local function formatClock(secs)
	secs = math.floor(secs or 0)
	local h = math.floor(secs / 3600)
	local m = math.floor((secs % 3600) / 60)
	local s = secs % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%02d:%02d", m, s)
end

local function greetingForHour(hour)
	if hour < 12 then return "Good morning" end
	if hour < 18 then return "Good afternoon" end
	return "Good evening"
end

local currentFps = 60
RunService.RenderStepped:Connect(function(dt)
	currentFps = math.floor(1 / math.max(dt, 0.001))
end)

-- ============================================================================
-- Config store
-- ============================================================================
local store = {}
do
	pcall(function()
		if type(isfile) == "function" and isfile(CONFIG_FILE) then
			local text = readfile(CONFIG_FILE)
			local decoded = HttpService:JSONDecode(text)
			if type(decoded) == "table" then store = decoded end
		end
	end)
end

local saving = false
--!mv:omit
local function saveSoon()
	if saving then return end
	saving = true
	task.delay(0.5, function()
		saving = false
		pcall(function()
			if type(writefile) == "function" then
				if type(makefolder) == "function" then pcall(makefolder, CONFIG_DIR) end
				writefile(CONFIG_FILE, HttpService:JSONEncode(store))
			end
		end)
	end)
end

-- ============================================================================
-- Airflow shell
-- ============================================================================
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

	if not Airflow then
		warn("[Linkhive] Airflow-UI could not be loaded. The window will not appear.")
	end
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

-- ============================================================================
-- ScreenGui (built before anything else so overlays have a home)
-- ============================================================================
local gui = Instance.new("ScreenGui")
gui.Name = "LinkhiveGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.IgnoreGuiInset = true
pcall(function() gui.Parent = guiParent() end)
if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

-- ============================================================================
-- Linkhive UI modules (remote, same source the StealAnEgg hub uses)
-- ============================================================================
local UIKit, Overlays = nil, nil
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
		if ok2 and typeof(fn) == "function" then return fn end
		if ok2 and type(fn) == "table" then return fn end
		return nil
	end

	local uiFactory = loadModule(LH_UI_FILES.UI)
	if uiFactory then
		local ok, api = pcall(uiFactory, { gui = gui, services = { TweenService = TweenService, UserInputService = UserInputService, Players = Players } })
		if ok and type(api) == "table" then UIKit = api end
	end

	local overlayFactory = loadModule(LH_UI_FILES.Overlays)
	if overlayFactory and UIKit then
		local ok, api = pcall(overlayFactory, { ui = UIKit, gui = gui, airflow = Airflow, services = { TweenService = TweenService } })
		if ok and type(api) == "table" then Overlays = api end
	end
end

local C = (UIKit and UIKit.C) or {
	BG = Color3.fromHex("#FFC700"),
	TEXT = Color3.fromHex("#2B1F00"),
	ROW = Color3.fromHex("#FFF0C4"),
	BORDER = Color3.fromHex("#C79400"),
	RED = Color3.fromRGB(179, 38, 30),
	GREEN = Color3.fromRGB(30, 122, 60),
	DIM = Color3.fromHex("#9A7B00"),
}

--!mv:omit
local function notify(title, text, duration)
	if Overlays and Overlays.Notify then
		pcall(Overlays.Notify, title, text, duration)
		return
	end
	pcall(function()
		if Airflow and Airflow.Notify then
			Airflow:Notify({ Title = tostring(title or ""), Content = tostring(text or ""), Type = "Info", Duration = duration or 4 })
		end
	end)
end

-- Labels come back as plain TextLabel instances, paragraphs as Airflow elements.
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

-- Declared up front: the steal pipeline posts to it.
local sendWebhook

-- ============================================================================
-- Game adapter
-- ============================================================================
local G = {}

do
	local srcFolder = ReplicatedStorage:WaitForChild("src", 30)
	local packages = srcFolder and srcFolder:WaitForChild("Packages", 30)
	local knitModule = packages and packages:WaitForChild("knit", 30)

	if knitModule then
		local ok, mod = pcall(require, knitModule)
		if ok and type(mod) == "table" then G.knit = mod end
	end
	if not G.knit then
		warn("[Linkhive] Knit framework not found - remote features are disabled.")
	end

	G.RemoteFolder = (function()
		if not packages then return nil end
		local idx = packages:FindFirstChild("_Index")
		if not idx then return nil end
		local knitPkg = idx:FindFirstChild("sleitnick_knit@1.7.0")
		return knitPkg and knitPkg:FindFirstChild("knit")
	end)()

	local function requireAt(...)
		local node = srcFolder
		for _, name in ipairs({ ... }) do node = node and node:FindFirstChild(name) end
		if not node then return nil end
		local ok, t = pcall(require, node)
		return ok and t or nil
	end

	G.eggConfig = requireAt("GameConfiguration", "Gameplay", "eggConfig")
	G.animalConfig = requireAt("GameConfiguration", "Gameplay", "animalConfig")
	G.zoneConfig = requireAt("GameConfiguration", "Gameplay", "zoneConfig")
	G.staminaConfig = requireAt("GameConfiguration", "Economy", "staminaUpgradeConfig")
	G.sellConfig = requireAt("GameConfiguration", "Economy", "animalSellConfig")
	G.earning = requireAt("utility", "earningCurve")

	G.startCFrame = (function()
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local bar = assets and assets:FindFirstChild("HeightBar")
		local cf = bar and bar:FindFirstChild("StartCFrame")
		return cf
	end)()
end

function G.svc(name)
	if not G.knit then return nil end
	local ok, s = pcall(G.knit.GetService, name)
	if ok and type(s) == "table" then return s end
	return nil
end

function G.ctrl(name)
	if not G.knit then return nil end
	local ok, c = pcall(G.knit.GetController, name)
	if ok and type(c) == "table" then return c end
	return nil
end

-- Promise-aware remote call. Returns ok, value.
--!mv:omit
function G.remote(serviceName, method, ...)
	local svc = G.svc(serviceName)
	if not svc then return false, "service " .. serviceName .. " unavailable" end
	if type(svc[method]) ~= "function" then return false, serviceName .. "." .. method .. " missing" end

	local args = table.pack(...)
	local ok, result = pcall(function()
		return svc[method](svc, table.unpack(args, 1, args.n))
	end)
	if not ok then return false, tostring(result) end

	if type(result) == "table" and type(result.andThen) == "function" then
		local done, value, failed = false, nil, false
		pcall(function()
			result:andThen(function(v) done, value = true, v end)
			result:catch(function(e) done, failed, value = true, true, tostring(e) end)
		end)
		local t0 = now()
		while not done and now() - t0 < 4 do task.wait(0.05) end
		if not done then return false, "timeout" end
		if failed then return false, tostring(value) end
		return true, value
	end

	return true, result
end

-- Direct RemoteFunction invoke, used when the Knit proxy is wedged.
--!mv:omit
function G.invoke(serviceName, functionName, ...)
	local folder = G.RemoteFolder
	if not folder then return false, "no knit folder" end
	local services = folder:FindFirstChild("Services")
	local svc = services and services:FindFirstChild(serviceName)
	local rf = svc and svc:FindFirstChild("RF") and svc.RF:FindFirstChild(functionName)
	if not rf then return false, "no remote" end
	local args = table.pack(...)
	local ok, res = pcall(function()
		return rf:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not ok then return false, tostring(res) end
	return true, res
end

-- ============================================================================
-- Character helpers
-- ============================================================================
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

local function position()
	local rp = rootPart()
	return rp and rp.Position or nil
end

--!mv:omit
local function teleport(cf)
	local c = character()
	if not c or not cf then return false end
	local ok = pcall(function() c:PivotTo(cf) end)
	if ok then
		local rp = c:FindFirstChild("HumanoidRootPart")
		if rp then
			pcall(function()
				rp.AssemblyLinearVelocity = Vector3.zero
				rp.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
	return ok
end

--!mv:omit
local function teleportTo(vec)
	return teleport(CFrame.new(vec))
end

local function carrying()
	return LocalPlayer:GetAttribute("CarryingEgg")
end

local carryStartedAt = 0
LocalPlayer:GetAttributeChangedSignal("CarryingEgg"):Connect(function()
	if carrying() then carryStartedAt = now() end
end)

-- ============================================================================
-- Static game data
-- ============================================================================
local RARITY_ORDER = {
	Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6,
	Divine = 7, Eternal = 8, Celestial = 9, Radiant = 10, Royal = 11, Astral = 12, Eclipse = 13,
}

local RARITY_NAMES = { "Any", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Eternal", "Celestial", "Radiant", "Royal", "Astral", "Eclipse" }

local PICK_RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Eternal", "Celestial", "Radiant", "Royal", "Astral", "Eclipse" }
local PET_RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Eternal", "Celestial", "Radiant", "Royal", "Astral", "Eclipse", "Exclusive" }
local VARIANTS = { "Normal", "Golden", "Diamond", "Ruby", "Rainbow" }
local MUTATIONS = { "None", "Lava", "Hacked", "Candy", "Festive" }

local function rarityRank(name)
	return RARITY_ORDER[tostring(name or "")] or 0
end

local function minRarityRank()
	return rarityRank(store["Dropdown>Farm>Steal>Min rarity"] or "Any")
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

-- "5K", "2.5m", "1e6" and plain numbers.
local function parseAmount(text)
	local raw = tostring(text or ""):gsub(",", "")
	local number, suffix = raw:match("^%s*([%d%.eE%+%-]+)%s*(%a?)")
	local value = tonumber(number)
	if not value then return nil end
	local scale = ({ K = 1e3, M = 1e6, B = 1e9, T = 1e12 })[suffix:upper()]
	return value * (scale or 1)
end

local function eggDefs()
	return G.eggConfig and G.eggConfig.Eggs or {}
end

local function sortedBiomes()
	local seen, list = {}, {}
	for _, def in pairs(eggDefs()) do
		if def.Biome and not seen[def.Biome] then
			seen[def.Biome] = true
			table.insert(list, def.Biome)
		end
	end
	local zones = G.zoneConfig or {}
	table.sort(list, function(a, b)
		local ha = zones[a] and zones[a].Height or math.huge
		local hb = zones[b] and zones[b].Height or math.huge
		if ha ~= hb then return ha < hb end
		return a < b
	end)
	return list
end

local function sortedKeys(t)
	local list = {}
	for name in pairs(t or {}) do table.insert(list, name) end
	table.sort(list)
	return list
end

-- Rarity and biome of a pet come from the egg that hatches it.
local petOrigin = {}
for eggName, def in pairs(eggDefs()) do
	local animal = def.Animal or eggName
	if not petOrigin[animal] then petOrigin[animal] = def end
end

local function petRarity(name)
	local origin = petOrigin[name]
	local cfg = G.animalConfig and G.animalConfig[name]
	return (origin and origin.Rarity) or (cfg and cfg.Rarity) or "Common"
end

local function incomeOf(animal, scale, variant, mutation)
	if not G.earning then return 0 end
	local ok, cps = pcall(G.earning.GetCashPerSecond, animal, scale, variant, mutation)
	return ok and tonumber(cps) or 0
end

-- ============================================================================
-- Egg scanning
-- ============================================================================
local function spawnedEggsRoot()
	return workspace:FindFirstChild("SpawnedEggs")
end

--!mv:omit
local function scanEggs()
	local list = {}
	local root = spawnedEggsRoot()
	if not root then return list end

	for _, biome in ipairs(root:GetChildren()) do
		for _, egg in ipairs(biome:GetChildren()) do
			if egg.Name ~= "Nest" then
				local hitbox = egg:FindFirstChild("Hitbox")
				local anchor = hitbox and hitbox:FindFirstChild("PromptAnchor")
				local prompt = anchor and anchor:FindFirstChild("StealPrompt")
				if prompt and prompt.Enabled and prompt.Parent then
					local prim = egg.PrimaryPart or egg:FindFirstChildWhichIsA("BasePart")
					local pos = prim and prim.Position or (anchor and anchor.WorldPosition)
					if pos then
						table.insert(list, {
							model = egg,
							prompt = prompt,
							anchor = anchor,
							id = tostring(egg:GetAttribute("EggId") or ""),
							biome = biome.Name,
							name = tostring(egg:GetAttribute("EggName") or egg.Name),
							rarity = tostring(egg:GetAttribute("Rarity") or "Common"),
							variant = tostring(egg:GetAttribute("Variant") or "Normal"),
							mutation = tostring(egg:GetAttribute("Mutation") or "None"),
							weight = tonumber(egg:GetAttribute("WeightKg")) or 0,
							scale = tonumber(egg:GetAttribute("AssetScale")) or 1,
							position = pos,
						})
					end
				end
			end
		end
	end
	return list
end

--!mv:omit
local function eggIncome(egg)
	if egg.income == nil then
		local def = eggDefs()[egg.name]
		egg.income = incomeOf(def and def.Animal or egg.name, egg.scale, egg.variant, egg.mutation ~= "None" and egg.mutation or nil)
	end
	return egg.income
end

--!mv:omit
local function pickEgg(list, lowestOnly, targetY)
	local mode = store["Dropdown>Farm>Steal>Priority"] or "Rarity"
	local needRank = minRarityRank()
	local biomes = selection("Dropdown>Farm>Steal>Biomes")
	local rarities = selection("Dropdown>Farm>Steal>Rarities")
	local types = selection("Dropdown>Farm>Steal>Egg types")
	local variants = selection("Dropdown>Farm>Steal>Variants")
	local mutations = selection("Dropdown>Farm>Steal>Mutations")
	local minWeight = parseAmount(store["Input>Farm>Steal>Min weight"]) or 0
	local minIncome = parseAmount(store["Input>Farm>Steal>Min income/s"]) or 0
	local here = position()

	local best, bestScore = nil, -math.huge
	for _, egg in ipairs(list) do
		if passes(biomes, egg.biome) and passes(rarities, egg.rarity) and passes(types, egg.name)
			and passes(variants, egg.variant) and passes(mutations, egg.mutation)
			and rarityRank(egg.rarity) >= needRank and egg.weight >= minWeight
			and (minIncome <= 0 or eggIncome(egg) >= minIncome) then
			local score
			if targetY then
				-- Probing for the height ceiling: go to the height we want to test.
				score = -math.abs(egg.position.Y - targetY)
			elseif lowestOnly then
				-- Everything above is being refused: retest the cheapest egg.
				score = -egg.position.Y
			elseif mode == "Nearest" then
				score = -(here and (egg.position - here).Magnitude or 0)
			elseif mode == "Weight" then
				score = egg.weight
			elseif mode == "Income" then
				score = eggIncome(egg)
			else
				score = rarityRank(egg.rarity) * 1e9 + egg.weight
			end
			if score > bestScore then best, bestScore = egg, score end
		end
	end
	return best
end

-- ============================================================================
-- Steal pipeline
-- ============================================================================
local Stats = {
	steals = 0,
	claims = 0,
	equips = 0,
	hatches = 0,
	claimsIndex = 0,
	refusals = 0,
	lastStealAt = 0,
	lastError = nil,
}

--!mv:omit
local function logError(where, err)
	Stats.lastError = where .. ": " .. tostring(err)
end

-- The server refuses a claim that lands before the carry has settled
-- ("The egg slipped away!"), and once it refuses, that carry is dead: every
-- later claim on the same egg is refused too. The dwell is measured from the
-- moment the client sees CarryingEgg, which is already a little after the
-- server started the carry, so it needs margin on top of the server's own
-- threshold. Everything below was measured live.
local CLAIM_DWELL = 1.35
local CLAIM_ATTEMPTS = 2
local GRAB_POLL = 0.9
local GRAB_FIRE_INTERVAL = 0.06
local DESCENT_SPEED = 600
local BLACKLIST_SECONDS = 12
local BADFLOOR_RETRY = 600
local failStreak = 0
local claimBusy = false
local climbScale = 1
local backoffUntil = 0
local eggBlacklist = {}
local badFloor
local badFloorSetAt = 0
local goodCeiling = 0

local function climbSpeed()
	return math.clamp((tonumber(store["Slider>Farm>Steal>Climb speed"]) or 65) * climbScale, 20, 100)
end

local function claimDwell()
	-- Floor of 1.2s: below that the claim is refused and the egg is lost, and
	-- the client's carry timer starts after the server's, so 1.2 is the real
	-- minimum rather than the raw server threshold.
	return math.clamp(tonumber(store["Slider>Farm>Steal>Claim dwell"]) or CLAIM_DWELL, 1.2, 2.5)
end

local function instantMovement()
	return store["Toggle>Farm>Steal>Instant teleport"] ~= false
end

local function verbose()
	return store["Toggle>Farm>Steal>Verbose notifications"] == true
end

local function stopAtNight()
	return store["Toggle>Farm>Steal>Stop at night"] ~= false
end

-- Day/night is owned by the game's own controller.
--!mv:omit
local function isNight()
	local cycle = G.ctrl("DayCycleController")
	return cycle ~= nil and cycle.IsNight == true
end

-- ============================================================================
-- Guard bypass
-- Capture is decided on the client: GuardController.requestCapture() is what
-- asks the server to jail the carrier. Never asking means guards never jail,
-- never drop the egg and never send you back to the lobby.
-- ============================================================================
local guardsPatched = false

--!mv:omit
local function patchGuards()
	if guardsPatched then return true end
	local gc = G.ctrl("GuardController")
	if not gc then return false end
	local ok = pcall(function()
		gc.requestCapture = function() return end
	end)
	if not ok then return false end
	guardsPatched = true
	return true
end

-- Patch as soon as Knit hands out the controller: a guard that catches you
-- during startup costs a 15 second jail.
task.spawn(function()
	for _ = 1, 40 do
		if store["Toggle>Farm>Steal>Ignore guards"] == false then return end
		if patchGuards() then return end
		task.wait(0.25)
	end
end)

-- ============================================================================
-- Movement
-- ============================================================================
-- Standing position in the lobby. The server checks that the player is really
-- on the lobby floor, so this is floor + 3 studs, not StartCFrame + 3.
local lobbyStand

--!mv:omit
local function lobbyPosition()
	if lobbyStand then return lobbyStand end
	local start = G.startCFrame
	local base = start and start.Position or Vector3.new(2212.15, 73.3, -749.58)
	local floorY = base.Y - 2.5
	pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local c = character()
		params.FilterDescendantsInstances = c and { c } or {}
		local hit = workspace:Raycast(base + Vector3.new(0, 40, 0), Vector3.new(0, -400, 0), params)
		if hit then floorY = hit.Position.Y end
	end)
	lobbyStand = Vector3.new(base.X, floorY + 3, base.Z)
	return lobbyStand
end

-- The server refuses grabs after a single jump of a few hundred studs (the
-- higher the egg, the longer the jump), so long hops go in short steps.
local HOP_STEP = 100
local HOP_GAP = 0.05

--!mv:omit
local function hopTo(dest)
	local c = character()
	local rp = c and c:FindFirstChild("HumanoidRootPart")
	if not rp then return false end
	while c.Parent do
		local delta = dest - rp.Position
		local last = delta.Magnitude <= HOP_STEP
		local point = last and dest or rp.Position + delta.Unit * HOP_STEP
		local ok = pcall(function()
			c:PivotTo(CFrame.new(point))
			rp.AssemblyLinearVelocity = Vector3.zero
			rp.AssemblyAngularVelocity = Vector3.zero
		end)
		if not ok then return false end
		if last then return true end
		task.wait(HOP_GAP)
	end
	return false
end

--!mv:omit
local function travel(dest, speed)
	local c = character()
	local rp = c and c:FindFirstChild("HumanoidRootPart")
	if not rp then return false end
	local from = rp.Position
	local distance = math.max((dest - from).Magnitude, 1)
	local t0 = now()
	local alpha = 0
	while alpha < 1 do
		alpha = math.min((now() - t0) * speed / distance, 1)
		if not c.Parent then return false end
		pcall(function()
			c:PivotTo(CFrame.new(from:Lerp(dest, alpha)))
			rp.AssemblyLinearVelocity = Vector3.zero
		end)
		RunService.Heartbeat:Wait()
	end
	return true
end

-- Grab. The prompt is fired straight after the hop instead of after a fixed
-- pause: the client only re-arms a prompt once it has caught up with the new
-- position, so a single early fire is silently dropped. Firing again a few
-- times over ~1s is what makes the grab reliable.
--!mv:omit
local function grabEgg(egg)
	local prompt = egg.prompt
	if not prompt or not prompt.Parent then return false, "prompt gone" end
	if not prompt.Enabled then return false, "egg taken" end

	local anchor = egg.anchor
	if not anchor then return false, "no anchor" end

	local tc = G.ctrl("TreadmillController")
	if tc and tc.OnTreadmill then
		pcall(function() tc:DeactivateTreadmill() end)
		tc.OnTreadmill = false
	end
	if tc then tc.DisableActivation = true end

	local dest = anchor.WorldPosition + Vector3.new(0, 1.2, 0.5)
	if instantMovement() then
		hopTo(dest)
	else
		travel(dest, climbSpeed())
	end

	-- Keep firing until the server hands the egg over. A single fire is often
	-- dropped while the client is still catching up with the hop, so the prompt
	-- is fired again every GRAB_FIRE_INTERVAL for the whole window. A prompt that
	-- is briefly disabled is retried rather than abandoned; only an egg that
	-- actually left the world ends the attempt.
	local grabbed = false
	local deadline = now() + GRAB_POLL
	while now() < deadline do
		if carrying() ~= nil then grabbed = true; break end
		if not prompt.Parent then break end
		if typeof(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		else
			pcall(function()
				prompt:InputHoldBegin()
				task.wait(prompt.HoldDuration + 0.05)
				prompt:InputHoldEnd()
			end)
		end
		task.wait(GRAB_FIRE_INTERVAL)
	end
	if carrying() ~= nil then grabbed = true end

	if tc then tc.DisableActivation = false end
	if not grabbed then return false, "server refused the grab" end

	Stats.steals += 1
	Stats.lastStealAt = now()
	return true
end

--!mv:omit
local function goToLobby()
	local dest = lobbyPosition()
	if instantMovement() then return hopTo(dest) end
	return travel(dest, DESCENT_SPEED)
end

-- Number of eggs in the inventory. A claim is only counted as successful once
-- this goes up; the ClaimEgg reply itself reports a failure even when the egg
-- did land ("The carry ended before the claim settled").
--!mv:omit
local function eggStock()
	local dc = G.ctrl("DataController")
	if not dc then return -1 end
	local ok, inv = pcall(function() return dc:GetValue("Inventory") end)
	if not ok or type(inv) ~= "table" then return -1 end
	local n = 0
	for _, item in pairs(inv) do
		if type(item) == "table" and item.Handler == "Egg" then n += 1 end
	end
	return n
end

-- Claim. The game's own EggCarryController claims the moment the zone flips to
-- Lobby and retries once a second, which races our own call and produces
-- bogus failures, so it is held off while we claim ourselves.
--!mv:omit
local function claimCarried()
	if claimBusy then return false, "busy" end
	if not carrying() then return false, "not carrying" end
	claimBusy = true

	local controller = G.ctrl("EggCarryController")
	if controller then controller.Claiming = true end

	local claimed, res = false, nil
	local ok, err = pcall(function()
		local before = eggStock()
		local countable = before >= 0
		goToLobby()

		local spare = claimDwell() - (now() - carryStartedAt)
		if spare > 0 then task.wait(spare) end
		if not carrying() then
			res = "egg dropped on the way"
			return
		end

		for attempt = 1, CLAIM_ATTEMPTS do
			if controller then controller.ClaimRejected = false end
			local callOk, value = G.remote("EggSpawnService", "ClaimEgg")
			if not callOk then callOk, value = G.invoke("EggSpawnService", "ClaimEgg") end

			-- The reply is not a reliable verdict: it reports a failure even when
			-- the egg did land, so the game's own ClaimRejected flag and the
			-- inventory are used instead.
			local t0 = now()
			while now() - t0 < 0.8 do
				if countable and eggStock() > before then break end
				if controller and controller.ClaimRejected then break end
				if not carrying() then break end
				task.wait(0.03)
			end
			task.wait(0.12)

			local rejected = controller and controller.ClaimRejected == true
			local gained = countable and eggStock() > before
			local success
			if countable then
				success = gained
			else
				success = (not carrying() and not rejected)
			end
			if success then
				claimed, res = true, value
				break
			end

			res = type(value) == "table" and tostring(value.Reason) or tostring(value)
			if not carrying() then break end
			if attempt < CLAIM_ATTEMPTS then task.wait(0.15) end
		end
	end)

	if controller then controller.Claiming = false end
	claimBusy = false

	if not ok then return false, err end
	if claimed then
		Stats.claims += 1
	elseif carrying() then
		-- That carry is dead now: every further claim on it is refused, so
		-- retrying would wedge the loop in the lobby forever. Drop it and let
		-- the next cycle steal a fresh egg instead.
		pcall(function()
			if controller and type(controller.DropEgg) == "function" then
				controller:DropEgg()
			end
		end)
		task.wait(0.25)
	end
	return claimed, res
end

--!mv:omit
local function respawn()
	local h = humanoid()
	if not h then return end
	h.Health = 0
	task.wait(1)
	local t0 = now()
	while now() - t0 < 12 do
		local fresh = humanoid()
		if fresh and fresh.Health > 0 and rootPart() then break end
		task.wait(0.25)
	end
	task.wait(1.5)
end

--!mv:omit
local function reportClaim(res)
	local name = type(res) == "table" and tostring(res.EggName or "egg") or "egg"
	notify("Egg claimed", name, 3)
	sendWebhook(("Claimed **%s**"):format(name))
end

--!mv:omit
local function freshEggs(list)
	local t = now()
	local out = {}
	for _, egg in ipairs(list) do
		local expiry = egg.id and egg.id ~= "" and eggBlacklist[egg.id]
		if not expiry or expiry <= t then table.insert(out, egg) end
	end
	return out
end

-- Grab refusals are not random: they follow height. The server hands over eggs
-- up to the biome the account has unlocked and refuses everything above it, so
-- one refusal is treated as a ceiling for every egg above that point. That
-- converges in a single attempt instead of re-probing the whole mountain, and
-- the ceiling is dropped again every few minutes in case the account progressed.
--!mv:omit
local function noteRefusal(egg)
	if egg and egg.id and egg.id ~= "" then
		eggBlacklist[egg.id] = now() + BLACKLIST_SECONDS
	end
	local y = egg and egg.position and egg.position.Y
	-- A refusal below a height that already worked is a transient burst, not a
	-- ceiling, so it must not drag the ceiling down and reopen the mountain.
	if y and y > goodCeiling and (not badFloor or y < badFloor) then
		badFloor = y
		badFloorSetAt = now()
	end
end

--!mv:omit
local function noteSuccess(egg)
	local y = egg and egg.position and egg.position.Y
	if not y then return end
	if y > goodCeiling then goodCeiling = y end
	-- Only a success at or above the refused height proves the ceiling wrong.
	if badFloor and y >= badFloor then badFloor = nil end
end

-- The server only hands over eggs inside the height the account's stamina can
-- climb to; anything above that is refused no matter how the grab is made.
--!mv:omit
local function reachHeight()
	local dc = G.ctrl("DataController")
	local cfg = G.staminaConfig
	if not dc or not cfg or type(cfg.GetReachHeight) ~= "function" then return nil end
	local ok, level = pcall(dc.GetValue, dc, "StaminaLevel")
	if not ok or not level then return nil end
	local okReach, height = pcall(cfg.GetReachHeight, level)
	return okReach and tonumber(height) or nil
end

--!mv:omit
local function upgradeStamina()
	local dc = G.ctrl("DataController")
	local upgrades = G.ctrl("StaminaUpgradeController")
	local cfg = G.staminaConfig
	if not dc or not upgrades or not cfg then return end
	local okLevel, level = pcall(dc.GetValue, dc, "StaminaLevel")
	local okCash, cash = pcall(dc.GetValue, dc, "Cash")
	if not okLevel or not okCash or not level then return end
	local okPrice, price = pcall(cfg.GetPrice, level)
	if not okPrice or not price or (tonumber(cash) or 0) < price then return end
	pcall(upgrades.Purchase, upgrades)
end

--!mv:omit
local function usableEggs(list)
	if badFloor and now() - badFloorSetAt > BADFLOOR_RETRY then badFloor = nil end
	local reach = reachHeight()
	if not badFloor and not reach then return list end
	local out = {}
	for _, egg in ipairs(list) do
		local y = egg.position.Y
		if (not badFloor or y < badFloor) and (not reach or y <= reach) then
			table.insert(out, egg)
		end
	end
	return out
end

-- Between a height that worked and one that was refused, the real ceiling is
-- unknown. Bisecting that gap costs about four grabs instead of walking the
-- whole mountain one biome at a time.
--!mv:omit
local function probeTarget()
	if not badFloor then return nil end
	if badFloor - goodCeiling > 250 then return (goodCeiling + badFloor) / 2 end
	return nil
end

--!mv:omit
local function stealCycle()
	if now() < backoffUntil then return end
	if not rootPart() then return end

	if carrying() then
		local ok, res = claimCarried()
		if ok then reportClaim(res) elseif res ~= "busy" then logError("claim", res) end
		return
	end

	-- Anything already carried is still claimed above; only new grabs stop.
	if stopAtNight() and isNight() then return end

	local candidates = freshEggs(scanEggs())
	if #candidates == 0 then return end
	local usable = usableEggs(candidates)
	local pool, lowest = usable, false
	if #pool == 0 then
		-- Every biome is currently blocked: retest the lowest one, since that is
		-- the first to unlock as the account progresses.
		pool, lowest = candidates, true
	end
	local probe = (not lowest) and probeTarget() or nil
	local egg = pickEgg(pool, lowest, probe)
	if not egg then return end

	local grabbed, reason = grabEgg(egg)
	if not grabbed then
		logError("steal", reason)
		Stats.refusals += 1

		-- The server refuses grabs for a while after a burst of them, so the
		-- failed egg is skipped, the ceiling is lowered to its height and the
		-- loop backs off instead of hammering, which only keeps it alive.
		noteRefusal(egg)
		failStreak += 1
		if store["Toggle>Farm>Steal>Auto recover"] ~= false then
			backoffUntil = now() + math.min(0.35 * 2 ^ (failStreak - 1), 2)
			-- A respawn is the one thing that reliably clears a long refusal
			-- streak, so it is kept as a last resort rather than a first move.
			if failStreak >= 20 then
				failStreak = 0
				backoffUntil = now() + 1
				eggBlacklist = {}
				if verbose() then notify("Steal", "Grabs refused, respawning", 3) end
				respawn()
			end
		else
			backoffUntil = now() + 0.35
		end
		if verbose() then
			notify("Steal", ("%s refused (%d in a row)"):format(egg.name, failStreak), 2)
		end
		return
	end
	failStreak = 0
	backoffUntil = 0
	noteSuccess(egg)

	if verbose() then
		notify("Egg grabbed", egg.rarity .. " " .. egg.name, 1.5)
		sendWebhook(("Grabbed **%s %s** (%s)"):format(egg.rarity, egg.name, egg.biome))
	end

	local ok, res = claimCarried()
	if ok then
		if verbose() then reportClaim(res) end
	elseif res ~= "busy" then
		logError("claim", res)
	end
end

-- ============================================================================
-- Webhook
-- ============================================================================
--!mv:omit
sendWebhook = function(text)
	if store["Toggle>Webhook>Delivery>Enabled"] ~= true then return end
	local url = store["Input>Webhook>Delivery>URL"]
	if type(url) ~= "string" or not url:find("^https://") then return end
	if typeof(request) ~= "function" then return end

	task.spawn(function()
		pcall(function()
			request({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = HttpService:JSONEncode({
					username = "Linkhive",
					content = tostring(text),
				}),
			})
		end)
	end)
end
-- ============================================================================
local workers = {}

--!mv:omit
local function worker(name, interval, fn)
	if workers[name] then return end
	workers[name] = true

	task.spawn(function()
		while workers[name] do
			local ok, err = pcall(fn)
			if not ok then logError(name, err) end
			local t0 = now()
			while workers[name] and now() - t0 < interval do task.wait(0.1) end
		end
		workers[name] = false
	end)
end

--!mv:omit
local function stopWorker(name)
	workers[name] = false
end

--!mv:omit
local function shutdown()
	for name in pairs(workers) do workers[name] = false end
	pcall(function()
		local hui = (typeof(gethui) == "function" and gethui()) or game:GetService("CoreGui")
		for _, child in ipairs(hui:GetChildren()) do
			if child.Name == "LinkhiveGui" or child.Name == "Linkhive" then child:Destroy() end
		end
	end)
end

if typeof(getgenv) == "function" then
	getgenv().__LH_CFA_INSTANCE = { stop = shutdown }
end

-- ============================================================================
-- Feature: treadmill
-- ============================================================================
--!mv:omit
local function ownBase()
	local structures = workspace:FindFirstChild("Structures")
	local bases = structures and structures:FindFirstChild("Bases")
	if not bases then return nil end
	for _, base in ipairs(bases:GetChildren()) do
		local plaque = base:FindFirstChild("BaseOwner")
		if plaque then
			for _, d in ipairs(plaque:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text == "YOUR BASE" then return base end
			end
		end
	end
	return nil
end

--!mv:omit
local function treadmillTick()
	local base = ownBase()
	local cf = base and base:FindFirstChild("TreadmillCFrame")
	if cf then
		teleport(cf.CFrame * CFrame.new(0, 3, 0))
		task.wait(0.15)
	end
	local ok, res = G.remote("TreadmillService", "ActivateTreadmill", HttpService:GenerateGUID(false))
	if not ok then
		local ok2, res2 = G.invoke("TreadmillService", "ActivateTreadmill", HttpService:GenerateGUID(false))
		ok, res = ok2, res2
	end
	return ok, res
end

-- ============================================================================
-- Feature: pets
-- ============================================================================
--!mv:omit
local function inventoryAnimals()
	local dc = G.ctrl("DataController")
	if not dc then return {} end
	local inv = dc:GetValue("Inventory") or {}
	local equipped = dc:GetValue("EquippedAnimals") or {}
	local list = {}
	for key, item in pairs(inv) do
		if type(item) == "table" and item.Handler == "Animal" then
			local data = item.CustomData or {}
			local name = tostring(item.Name or key)
			local variant = tostring(data.Variant or "Normal")
			local mutation = data.Mutation and tostring(data.Mutation) or nil
			local origin = petOrigin[name]
			table.insert(list, {
				key = key,
				item = item,
				name = name,
				rarity = petRarity(name),
				biome = origin and origin.Biome or "Unknown",
				variant = variant,
				mutation = mutation or "None",
				gender = tostring(data.Gender or "Unknown"),
				income = incomeOf(name, data.AssetScale, variant, mutation),
				equipped = equipped[key] ~= nil,
			})
		end
	end
	table.sort(list, function(a, b) return a.income > b.income end)
	return list
end

--!mv:omit
local function equipBest()
	local ok, res = G.remote("AnimalLoadoutService", "Request", "EquipBest")
	if not ok then ok, res = G.invoke("AnimalLoadoutService", "Request", "EquipBest") end
	if ok and type(res) == "table" and res.Status then
		Stats.equips += 1
		return true
	end
	return false, type(res) == "table" and res.Reason or res
end

--!mv:omit
local function sellFilters()
	return {
		rarities = selection("Dropdown>Pets>Auto sell>Rarities"),
		types = selection("Dropdown>Pets>Auto sell>Pet types"),
		variants = selection("Dropdown>Pets>Auto sell>Variants"),
		mutations = selection("Dropdown>Pets>Auto sell>Mutations"),
		genders = selection("Dropdown>Pets>Auto sell>Genders"),
		biomes = selection("Dropdown>Pets>Auto sell>Origin biomes"),
		maxIncome = parseAmount(store["Input>Pets>Auto sell>Max income/s"]),
		keep = math.max(math.floor(tonumber(store["Slider>Pets>Auto sell>Keep best per type"]) or 1), 0),
	}
end

--!mv:omit
local function sellable(item)
	if not G.sellConfig then return true end
	local ok, quote = pcall(G.sellConfig.GetQuote, item, LocalPlayer)
	return ok and quote ~= nil
end

--!mv:omit
local function sellCandidates()
	local f = sellFilters()
	if not (f.rarities or f.types or f.variants or f.mutations or f.genders or f.biomes or f.maxIncome) then
		return {}, "pick at least one filter"
	end

	local candidates, seen = {}, {}
	for _, pet in ipairs(inventoryAnimals()) do
		seen[pet.name] = (seen[pet.name] or 0) + 1
		if not pet.equipped and seen[pet.name] > f.keep
			and passes(f.rarities, pet.rarity) and passes(f.types, pet.name)
			and passes(f.variants, pet.variant) and passes(f.mutations, pet.mutation)
			and passes(f.genders, pet.gender) and passes(f.biomes, pet.biome)
			and (not f.maxIncome or pet.income < f.maxIncome)
			and sellable(pet.item) then
			table.insert(candidates, pet)
		end
	end
	return candidates
end

--!mv:omit
local function sellMatching(dryRun)
	local candidates, problem = sellCandidates()
	if problem then
		if dryRun then notify("Auto sell", problem, 3) end
		return 0
	end
	if dryRun then
		notify("Auto sell", ("%d pet(s) match your filters"):format(#candidates), 4)
		return #candidates
	end

	local batchSize = G.sellConfig and G.sellConfig.MaxSellList or 200
	local sold = 0
	for first = 1, #candidates, batchSize do
		local keys = {}
		for i = first, math.min(first + batchSize - 1, #candidates) do
			table.insert(keys, candidates[i].key)
		end
		local ok, res = G.remote("AnimalSellService", "Request", "SellList", keys)
		if ok and type(res) == "table" and res.Status then
			sold += #keys
		else
			logError("sell", type(res) == "table" and res.Reason or res)
		end
		task.wait(0.3)
	end
	if sold > 0 then
		notify("Auto sell", ("Sold %d pet(s)"):format(sold), 3)
		sendWebhook(("Sold %d pet(s)"):format(sold))
	end
	return sold
end

-- ============================================================================
-- Feature: eggs (hatch / place)
-- ============================================================================
--!mv:omit
local function ownedEggs()
	local dc = G.ctrl("DataController")
	if not dc then return {} end
	local inv = dc:GetValue("Inventory") or {}
	local list = {}
	for key, item in pairs(inv) do
		if type(item) == "table" and item.Handler == "Egg" then
			table.insert(list, { key = key, name = tostring(item.Name or key), data = item.CustomData or {} })
		end
	end
	return list
end

--!mv:omit
local function hatchOwned()
	local eggs = ownedEggs()
	if #eggs == 0 then return false, "no eggs" end
	local hatched = 0
	for _, egg in ipairs(eggs) do
		local ok, res = G.remote("EggHatchService", "Hatch", egg.key)
		if not ok then
			local ok2, res2 = G.invoke("EggHatchService", "Hatch", egg.key)
			ok, res = ok2, res2
		end
		if ok and type(res) == "table" and res.Status and res.ReferenceName then
			G.remote("EggHatchService", "CompleteHatch", res.ReferenceName)
			hatched += 1
			Stats.hatches += 1
		end
		task.wait(0.4)
	end
	if hatched > 0 then notify("Hatch", ("Hatched %d egg(s)"):format(hatched), 3) end
	return hatched > 0, hatched
end

--!mv:omit
local function placeEggs()
	local eggs = ownedEggs()
	if #eggs == 0 then return false, "no eggs" end
	local base = ownBase()
	local home = base and base:FindFirstChild("Home")
	local origin = home and home.Position or position() or Vector3.zero
	local placed = 0
	for i, egg in ipairs(eggs) do
		local cf = CFrame.new(origin + Vector3.new((i % 4) * 5 - 8, 1, math.floor(i / 4) * 5 - 5))
		local ok = G.remote("EggPlacementService", "RequestToPlace", egg.key, cf)
		if not ok then ok = select(1, G.invoke("EggPlacementService", "RequestToPlace", egg.key, cf)) end
		if ok then placed += 1 end
		task.wait(0.3)
	end
	if placed > 0 then notify("Place", ("Placed %d egg(s)"):format(placed), 3) end
	return placed > 0, placed
end

-- ============================================================================
-- Feature: claims
-- ============================================================================
local CLAIM_TARGETS = {
	{ service = "IndexService", method = "ClaimAll", label = "Index" },
	{ service = "DailyRewardsService", method = "Claim", label = "Daily reward" },
	{ service = "GroupRewardService", method = "ClaimReward", label = "Group reward" },
	{ service = "CashFlowService", method = "ClaimOfflineCash", label = "Offline cash" },
}

--!mv:omit
local function claimAll()
	local got = {}
	for _, target in ipairs(CLAIM_TARGETS) do
		local ok, res = G.remote(target.service, target.method)
		if not ok then
			ok, res = G.invoke(target.service, target.method)
		end
		if ok and res ~= nil then
			table.insert(got, target.label)
			Stats.claimsIndex += 1
		end
		task.wait(0.15)
	end
	if #got > 0 then
		local text = table.concat(got, ", ")
		notify("Claims", text, 3)
		sendWebhook("Claimed: " .. text)
	end
	return #got > 0, got
end

-- ============================================================================
-- Feature: player
-- ============================================================================
local playerLoopConn

--!mv:omit
local function ensurePlayerLoop()
	if playerLoopConn then return end
	playerLoopConn = RunService.Heartbeat:Connect(function()
		local h = humanoid()
		if not h then return end

		-- Infinite stamina (StaminaController is fully client-side)
		if store["Toggle>Player>Stamina>Infinite stamina"] then
			local sc = G.ctrl("StaminaController")
			if sc then
				local maxStamina = sc.GetMaxStamina and sc:GetMaxStamina() or 100
				if sc.Stamina < maxStamina then sc.Stamina = maxStamina end
			end
		end

		-- Walk speed
		if store["Toggle>Player>Movement>Custom walk speed"] then
			local speed = tonumber(store["Slider>Player>Movement>Walk speed"]) or 26
			if math.abs(h.WalkSpeed - speed) > 0.5 then h.WalkSpeed = speed end
		end
	end)
end

--!mv:omit
local function antiAfk()
	ensurePlayerLoop()
	local ok = pcall(function()
		LocalPlayer.Idled:Connect(function()
			local vu = game:GetService("VirtualUser")
			vu:CaptureController()
			vu:ClickButton2(Vector2.new())
		end)
	end)
	return ok
end

--!mv:omit
local function autoRebirth()
	local ok, res = G.remote("RebirthService", "Request")
	if not ok then ok, res = G.invoke("RebirthService", "Request") end
	if ok then notify("Rebirth", "Requested", 3) end
	return ok, res
end

-- ============================================================================
-- UI
-- ============================================================================
local win
if Airflow then
	local ok, res = pcall(function()
		return Airflow:CreateWindow({
			Name = HUB_NAME,
			LoadingSubtitle = "Climb For Animals Eggs",
			Icon = AIRFLOW_ICON,
			Theme = "Linkhive",
			ToggleUIKeybind = "G",
			Size = UDim2.fromOffset(620, 460),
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

-- Airflow hides every sidebar tab created before its intro finishes and ships
-- the tab list with ScrollBarThickness = 0, so tabs past the fold vanish.
--!mv:omit
local function revealTabs()
	if not win then return end
	local afTabs = win.Tabs
	if type(afTabs) == "table" then
		for _, afTab in ipairs(afTabs) do
			local button = afTab and afTab._button
			if button then pcall(function() button.Visible = true end) end
		end
	end
	pcall(function()
		local list = win.TabList
		if list and list.ScrollBarThickness == 0 then list.ScrollBarThickness = 4 end
	end)
end

local handles = {}

-- Airflow exposes the short names (Tab:Toggle, Tab:Slider, Tab:Section ...).
-- Some builds / adapters expose Create* instead, so resolve per call.
--!mv:omit
local function tCall(tab, short, long, arg)
	local fn = tab[short]
	if type(fn) == "function" then return fn(tab, arg) end
	fn = tab[long]
	if type(fn) == "function" then return fn(tab, arg) end
	return nil
end

local function tSection(tab, name)
	return tCall(tab, "Section", "CreateSection", name)
end

local function tToggle(tab, cfg)
	return tCall(tab, "Toggle", "CreateToggle", cfg)
end

local function tSlider(tab, cfg)
	return tCall(tab, "Slider", "CreateSlider", cfg)
end

local function tDropdown(tab, cfg)
	return tCall(tab, "Dropdown", "CreateDropdown", cfg)
end

local function tInput(tab, cfg)
	return tCall(tab, "Input", "CreateInput", cfg)
end

local function tButton(tab, cfg)
	return tCall(tab, "Button", "CreateButton", cfg)
end

local function tParagraph(tab, cfg)
	return tCall(tab, "Paragraph", "CreateParagraph", cfg)
end

--!mv:omit
local function tLabel(tab, cfg)
	if type(tab.Label) == "function" then return tab:Label(cfg) end
	-- Fallback builds only expose paragraphs; they still return a settable element.
	if type(tab.CreateParagraph) == "function" then
		return tab:CreateParagraph({ Title = cfg.Name, Content = cfg.Text })
	end
	if type(tab.CreateLabel) == "function" then return tab:CreateLabel(cfg) end
	return nil
end

--!mv:omit
local function addToggle(tab, sectionName, name, desc, default, callback)
	if not tab then return end
	local key = "Toggle>" .. tab.Name .. ">" .. sectionName .. ">" .. name
	local value = store[key]
	if value == nil then value = default == true end
	local el = tToggle(tab, {
		Name = name,
		Desc = desc,
		Default = value,
		Callback = function(v)
			store[key] = v
			saveSoon()
			if callback then pcall(callback, v) end
		end,
	})
	handles[key] = el
	return el
end

--!mv:omit
local function addSlider(tab, sectionName, name, desc, min, max, step, default, suffix, callback)
	if not tab then return end
	local key = "Slider>" .. tab.Name .. ">" .. sectionName .. ">" .. name
	local value = tonumber(store[key])
	if value == nil then value = default end
	local el = tSlider(tab, {
		Name = name,
		Desc = desc,
		Min = min,
		Max = max,
		Step = step,
		Suffix = suffix,
		Default = value,
		Callback = function(v)
			store[key] = v
			saveSoon()
			if callback then pcall(callback, v) end
		end,
	})
	handles[key] = el
	return el
end

--!mv:omit
local function addDropdown(tab, sectionName, name, desc, options, default, callback, multi)
	if not tab then return end
	local key = "Dropdown>" .. tab.Name .. ">" .. sectionName .. ">" .. name
	local value = store[key]
	if value == nil then value = default end
	local el = tDropdown(tab, {
		Name = name,
		Desc = desc,
		Options = options,
		Multi = multi == true,
		Placeholder = multi and "Any" or nil,
		Default = value,
		Callback = function(v)
			store[key] = v
			saveSoon()
			if callback then pcall(callback, v) end
		end,
	})
	handles[key] = el
	return el
end

--!mv:omit
local function addInput(tab, sectionName, name, desc, placeholder, default, callback)
	if not tab then return end
	local key = "Input>" .. tab.Name .. ">" .. sectionName .. ">" .. name
	local value = store[key]
	if value == nil then value = default or "" end
	local el = tInput(tab, {
		Name = name,
		Desc = desc,
		PlaceholderText = placeholder,
		Default = value,
		Callback = function(v)
			store[key] = v
			saveSoon()
			if callback then pcall(callback, v) end
		end,
	})
	handles[key] = el
	return el
end

--!mv:omit
local function addButton(tab, name, desc, style, callback)
	if not tab then return end
	return tButton(tab, {
		Name = name,
		Desc = desc,
		Style = style,
		Callback = function() pcall(callback) end,
	})
end

-- ============================================================================
-- Tabs
-- ============================================================================
local tabs = {}

-- Declared at file scope so the live status loop can reach them after the
-- `if win then ... end` block has closed.
local helloLabel, accountLabel, sessionLabel, statsHomeLabel, petLabel, statsLabel

if win then
	-- ---------------------------------------------------------------- Home --
	local home = win:CreateTab({ Name = "Home" })
	tabs.Home = home

	tSection(home, "Welcome")
	helloLabel = tLabel(home, { Name = "Hello", Text = "Loading your profile..." })
	accountLabel = tLabel(home, { Name = "Account", Text = "Reading account data..." })
	sessionLabel = tLabel(home, { Name = "Session", Text = "Reading session data..." })

	tSection(home, "Live Stats")
	statsHomeLabel = tLabel(home, { Name = "Stats", Text = "Reading live state..." })
	addButton(home, "Refresh stats", "Update stats snapshot", nil, function()
		if statsHomeLabel then
			setText(statsHomeLabel, ("steals %d | claims %d | equips %d | hatches %d"):format(Stats.steals, Stats.claims, Stats.equips, Stats.hatches))
		end
		notify("Stats", "Refreshed live stats", 2)
	end)

	tSection(home, "Quick actions")
	addButton(home, "Teleport to base", "Jump to your plot", nil, function()
		local base = ownBase()
		local home_ = base and base:FindFirstChild("Home")
		if home_ then teleportTo(home_.Position + Vector3.new(0, 5, 6)) end
	end)
	addButton(home, "Teleport to lobby", "Back to the climb start", nil, function()
		task.spawn(goToLobby)
	end)
	addButton(home, "Reset character", "Respawn if you get stuck", nil, function()
		local h = humanoid()
		if h then h.Health = 0 end
	end)

	-- ---------------------------------------------------------------- Farm --
	local farm = win:CreateTab({ Name = "Farm" })
	tabs.Farm = farm

	tSection(farm, "Steal")
	addToggle(farm, "Steal", "Auto steal egg", "Grab the best egg in range, then claim it in the lobby", false, function(on)
		if on then
			worker("steal", 0.4, stealCycle)
		else
			stopWorker("steal")
		end
	end)
	addToggle(farm, "Steal", "Auto claim carried egg", "Claim as soon as you are holding something", false, function(on)
		if on then
			worker("claim", 0.5, function()
				if carrying() then claimCarried() end
			end)
		else
			stopWorker("claim")
		end
	end)
	addDropdown(farm, "Steal", "Priority", "How the next egg is chosen", { "Rarity", "Weight", "Income", "Nearest" }, "Rarity")
	addToggle(farm, "Steal", "Stop at night", "Pause grabbing while it is night. An egg already in hand is still claimed", true)
	addToggle(farm, "Steal", "Instant teleport", "Hop straight to the egg and back instead of climbing. Off = the old studs-per-second crawl", true)
	addToggle(farm, "Steal", "Ignore guards", "Stop the client from ever asking the server to jail you. Guards still walk around, they just cannot catch you", true, function(on)
		if on then patchGuards() end
	end)
	addToggle(farm, "Steal", "Verbose notifications", "Show a toast for every grab and claim. Off keeps the loop quiet and fast", false)
	addToggle(farm, "Steal", "Auto recover", "Skip an egg the server refuses and back off instead of hammering it", true)
	addToggle(farm, "Steal", "Auto upgrade stamina", "Buy stamina upgrades when affordable. Stamina decides how high you can climb, and the server refuses eggs above that", false, function(on)
		if on then worker("upgradeStamina", 3, upgradeStamina) else stopWorker("upgradeStamina") end
	end)
	addSlider(farm, "Steal", "Claim dwell", "How long the egg is held before claiming. Under ~1.2s the server refuses the claim and the egg is lost", 1.2, 2.5, 0.05, 1.35, " s")
	addSlider(farm, "Steal", "Climb speed", "Studs per second, only used when Instant teleport is off", 30, 100, 5, 65, " st/s")

	tSection(farm, "Steal filters")
	addDropdown(farm, "Steal", "Min rarity", "Ignore eggs below this tier", RARITY_NAMES, "Any")
	addDropdown(farm, "Steal", "Rarities", "Only these rarities (none ticked = any)", PICK_RARITIES, {}, nil, true)
	addDropdown(farm, "Steal", "Biomes", "Only eggs from these areas, lowest first", (function()
		local list = sortedBiomes()
		if #list > 0 then return list end
		local root = spawnedEggsRoot()
		for _, b in ipairs(root and root:GetChildren() or {}) do table.insert(list, b.Name) end
		return list
	end)(), {}, nil, true)
	addDropdown(farm, "Steal", "Egg types", "Only these eggs (type to search)", sortedKeys(eggDefs()), {}, nil, true)
	addDropdown(farm, "Steal", "Variants", "Only these variants", VARIANTS, {}, nil, true)
	addDropdown(farm, "Steal", "Mutations", "Only these mutations (None = unmutated)", MUTATIONS, {}, nil, true)
	addInput(farm, "Steal", "Min weight", "Skip eggs lighter than this many kg", "e.g. 50", "")
	addInput(farm, "Steal", "Min income/s", "Skip eggs whose pet would earn less than this per second (5K, 2M ...)", "e.g. 5K", "")

	tSection(farm, "Eggs")
	addToggle(farm, "Eggs", "Auto hatch", "Hatch every egg in your inventory", false, function(on)
		if on then worker("hatch", 1.5, hatchOwned) else stopWorker("hatch") end
	end)
	addToggle(farm, "Eggs", "Auto place", "Place your owned eggs on your plot", false, function(on)
		if on then worker("place", 2, placeEggs) else stopWorker("place") end
	end)
	addButton(farm, "Hatch once", "Single pass over your inventory", nil, function() hatchOwned() end)
	addButton(farm, "Place once", "Single pass over your inventory", nil, function() placeEggs() end)

	-- ---------------------------------------------------------------- Pets --
	local pets = win:CreateTab({ Name = "Pets" })
	tabs.Pets = pets

	tSection(pets, "Loadout")
	addToggle(pets, "Loadout", "Auto equip best", "Fill every animal slot with your highest earners", false, function(on)
		if on then worker("pets", 20, equipBest) else stopWorker("pets") end
	end)
	addButton(pets, "Equip best now", "Single pass", nil, function() task.spawn(equipBest) end)

	tSection(pets, "Auto sell")
	addToggle(pets, "Auto sell", "Auto sell pets", "Sell unequipped pets that match every filter below. Needs at least one filter", false, function(on)
		if on then worker("sell", 8, sellMatching) else stopWorker("sell") end
	end)
	addDropdown(pets, "Auto sell", "Rarities", "Only these rarities (none ticked = any)", PET_RARITIES, {}, nil, true)
	addDropdown(pets, "Auto sell", "Pet types", "Only these pets (type to search)", sortedKeys(G.animalConfig), {}, nil, true)
	addDropdown(pets, "Auto sell", "Variants", "Only these variants", VARIANTS, {}, nil, true)
	addDropdown(pets, "Auto sell", "Mutations", "Only these mutations (None = unmutated)", MUTATIONS, {}, nil, true)
	addDropdown(pets, "Auto sell", "Genders", "Only these genders", { "Male", "Female" }, {}, nil, true)
	addDropdown(pets, "Auto sell", "Origin biomes", "Only pets that hatch from these areas", sortedBiomes(), {}, nil, true)
	addInput(pets, "Auto sell", "Max income/s", "Only pets earning less than this per second (5K, 2M ...)", "e.g. 5K", "")
	addSlider(pets, "Auto sell", "Keep best per type", "Never sell the top N copies of each pet, equipped ones included", 0, 5, 1, 1, "")
	addButton(pets, "Preview sell", "Count the pets that match right now", nil, function() task.spawn(sellMatching, true) end)
	addButton(pets, "Sell matching now", "One pass with the filters above", "Danger", function() task.spawn(sellMatching) end)

	tSection(pets, "Inventory")
	petLabel = tLabel(pets, { Name = "Pets", Text = "..." })

	-- -------------------------------------------------------------- Player --
	local player = win:CreateTab({ Name = "Player" })
	tabs.Player = player

	tSection(player, "Stamina")
	addToggle(player, "Stamina", "Infinite stamina", "Stamina is tracked client-side, so it can simply be pinned", false, function(on)
		ensurePlayerLoop()
		if on then notify("Stamina", "Pinned to maximum", 3) end
	end)

	tSection(player, "Movement")
	addToggle(player, "Movement", "Custom walk speed", "Overrides the game walk speed every frame", false, function(on)
		ensurePlayerLoop()
		if not on then
			local h = humanoid()
			local ssc = G.ctrl("SpeedStateController")
			if h and ssc and ssc.State then pcall(function() ssc:updateWalkSpeed() end) end
		end
	end)
	addSlider(player, "Movement", "Walk speed", "Base is 26", 16, 200, 1, 60, "", function(v)
		local h = humanoid()
		if h and store["Toggle>Player>Movement>Custom walk speed"] then h.WalkSpeed = v end
	end)

	tSection(player, "Utility")
	addToggle(player, "Utility", "Anti AFK", "Nudge the client so you are not idled out", true, function(on)
		if on then antiAfk() end
	end)
	addToggle(player, "Utility", "Auto rebirth", "Request a rebirth whenever it is available", false, function(on)
		if on then worker("rebirth", 15, autoRebirth) else stopWorker("rebirth") end
	end)

	-- --------------------------------------------------------- Progression --
	local progression = win:CreateTab({ Name = "Progression" })
	tabs.Progression = progression

	tSection(progression, "Treadmill")
	addToggle(progression, "Treadmill", "Auto treadmill", "Re-arm the treadmill session on your plot", false, function(on)
		if on then
			worker("treadmill", 12, treadmillTick)
		else
			stopWorker("treadmill")
			G.remote("TreadmillService", "DeactivateTreadmill")
		end
	end)
	addToggle(progression, "Treadmill", "Auto upgrade treadmill", "Automatically buy treadmill upgrades when affordable", false, function(on)
		if on then
			worker("upgradeTreadmill", 5, function()
				local ok = G.remote("TreadmillService", "RequestToUpgrade")
				if not ok then G.invoke("TreadmillService", "RequestToUpgrade") end
			end)
		else
			stopWorker("upgradeTreadmill")
		end
	end)

	tSection(progression, "Free rewards")
	addToggle(progression, "Free rewards", "Auto claim", "Poll index, daily, group chest and offline cash", false, function(on)
		if on then worker("claims", 30, claimAll) else stopWorker("claims") end
	end)

	tSection(progression, "Stats")
	statsLabel = tLabel(progression, { Name = "Stats", Text = "..." })
	addButton(progression, "Refresh stats", "Snapshot the session counters", nil, function()
		local text = ("steals %d | claims %d | equips %d | hatches %d"):format(Stats.steals, Stats.claims, Stats.equips, Stats.hatches)
		setText(statsLabel, text)
	end)

	-- -------------------------------------------------------------- Config --
	local config = win:CreateTab({ Name = "Config" })
	tabs.Config = config

	tSection(config, "Profile")
	tParagraph(config, {
		Name = "How it works",
		Content = "Every toggle, slider and dropdown is saved to Linkhive/ClimbForAnimals/Config.json and restored on the next injection.",
	})
	addButton(config, "Save now", "Force a write to disk", nil, function()
		pcall(function()
			if type(makefolder) == "function" then pcall(makefolder, CONFIG_DIR) end
			if type(writefile) == "function" then writefile(CONFIG_FILE, HttpService:JSONEncode(store)) end
		end)
		notify("Config", "Saved", 3)
	end)
	addButton(config, "Copy to clipboard", "Share your settings", nil, function()
		local ok = pcall(function() setclipboard(HttpService:JSONEncode(store)) end)
		notify("Config", ok and "Copied" or "Clipboard unavailable", 3)
	end)
	addInput(config, "Profile", "Paste config", "Paste a Linkhive config JSON and press Import", "", "", nil)
	addButton(config, "Import pasted config", "Apply the JSON from the box above", "Danger", function()
		local raw = store["Input>Profile>Paste config"]
		if type(raw) ~= "string" or #raw < 2 then notify("Config", "Nothing to import", 3) return end
		local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
		if not ok or type(decoded) ~= "table" then notify("Config", "That is not valid JSON", 3) return end
		local applied = 0
		for key, value in pairs(decoded) do
			if type(key) == "string" and type(value) ~= "function" then
				store[key] = value
				local el = handles[key]
				if el and type(el.Set) == "function" then pcall(el.Set, el, value) end
				applied += 1
			end
		end
		saveSoon()
		notify("Config", ("Imported %d settings"):format(applied), 4)
	end)

	-- ------------------------------------------------------------- Webhook --
	local webhook = win:CreateTab({ Name = "Webhook" })
	tabs.Webhook = webhook

	tSection(webhook, "Delivery")
	addToggle(webhook, "Delivery", "Enabled", "Send session events to a Discord webhook", false, nil)
	addInput(webhook, "Delivery", "URL", "https://discord.com/api/webhooks/...", "https://discord.com/api/webhooks/", "", nil)
	addButton(webhook, "Send test", "Post a test message", nil, function()
		local url = store["Input>Webhook>Delivery>URL"]
		if type(url) ~= "string" or not url:find("^https://") then notify("Webhook", "Set a URL first", 3) return end
		if typeof(request) ~= "function" then notify("Webhook", "request() unavailable", 3) return end
		task.spawn(function()
			local ok = pcall(function()
				request({
					Url = url,
					Method = "POST",
					Headers = { ["Content-Type"] = "application/json" },
					Body = HttpService:JSONEncode({ username = "Linkhive", content = "Linkhive connected to Climb For Animals Eggs" }),
				})
			end)
			notify("Webhook", ok and "Sent" or "Failed", 3)
		end)
	end)

	-- ----------------------------------------------------------- Developer --
	local developer = win:CreateTab({ Name = "Developer" })
	tabs.Developer = developer

	tSection(developer, "Team")
	tParagraph(developer, { Name = "Who builds Linkhive", Content = "The developers behind Linkhive and its Climb For Animals Eggs automation suite." })
	tButton(developer, {
		Name = "Linkhive.lol",
		Description = "Lead Developer",
		Icon = AIRFLOW_ICON,
		IconSize = 32,
		UntintIcon = true,
		Callback = function()
			notify("Linkhive.lol", "Lead Developer", 4)
		end,
	})
	tButton(developer, {
		Name = "afkar.lol",
		Description = "Developer",
		Icon = AFKAR_AVATAR,
		IconSize = 32,
		UntintIcon = true,
		Callback = function()
			notify("afkar.lol", "Developer", 4)
		end,
	})
	tParagraph(developer, { Name = "Credits", Content = "Interface built on Airflow-UI by PookiePepelsss." })
	addButton(developer, "Copy Discord", "discord.gg/Linkhive", nil, function()
		pcall(function() setclipboard("discord.gg/Linkhive") end)
		notify("Developer", "Copied", 2)
	end)
	addButton(developer, "Rejoin place", "Queue into the same place", nil, function()
		pcall(function()
			game:GetService("TeleportService"):Teleport(PLACE_ID, LocalPlayer)
		end)
	end)

	-- ------------------------------------------------------------- Updates --
	local updates = win:CreateTab({ Name = "Updates" })
	tabs.Updates = updates

	tSection(updates, "Changelog")
	tParagraph(updates, { Name = "1.0.0", Content = "Initial release.\n- Auto steal / claim pipeline with rarity, area, egg type, variant, mutation, weight and income filters\n- Auto treadmill sessions\n- Auto equip best pets\n- Auto sell pets by rarity, type, variant, mutation, gender, origin and income\n- Infinite stamina and walk speed\n- Auto hatch / place\n- Free reward claiming\n- Config, webhook and diagnostics" })
end

-- ============================================================================
-- Floating Linkhive pill
-- Built from the same primitives the StealAnEgg Dock module uses (palette C,
-- corner / label / living stroke / drag), so the overlay matches the window.
-- ============================================================================
local pillLabel

--!mv:omit
local function buildPill()
	if not UIKit or type(UIKit.corner) ~= "function" then return end

	local frame = Instance.new("Frame")
	frame.Name = "LinkhivePill"
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.new(0, 18, 1, -18)
	frame.Size = UDim2.new(0, 214, 0, 36)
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
	button.AutoButtonColor = false
	button.ZIndex = 502
	button.Parent = frame
	button.MouseButton1Click:Connect(function()
		if win then pcall(function() win:Toggle(not win.Open) end) end
	end)
end

-- ============================================================================
-- Boot
-- ============================================================================
task.spawn(function()
	if win then
		pcall(function() win:SelectTab("Home") end)
		-- Airflow ignores Toggle() until its intro animation finishes, so keep
		-- asking until the window actually reports itself open.
		local function openWindow()
			if win and not win.Open then pcall(function() win:Toggle(true) end) end
		end
		openWindow()
		for _, d in ipairs({ 1.4, 2.2, 3.2 }) do task.delay(d, openWindow) end
		revealTabs()
		for _, d in ipairs({ 0.5, 1.5, 3.0 }) do
			task.delay(d, function() pcall(revealTabs) end)
		end
	end
	pcall(buildPill)

	-- Restore saved toggles that are meant to run on inject.
	task.delay(1.5, function()
		if store["Toggle>Farm>Steal>Ignore guards"] ~= false then patchGuards() end
		for key, value in pairs(store) do
			if type(key) == "string" and value == true then
				local el = handles[key]
				if el and type(el.Get) == "function" then
					local ok, current = pcall(el.Get, el)
					if ok and current ~= true and type(el.Set) == "function" then
						pcall(el.Set, el, true)
					end
				end
			end
		end
	end)

	-- Live status line
	task.spawn(function()
		while true do
			local dc = G.ctrl("DataController")
			local rawName = LocalPlayer and (LocalPlayer.DisplayName or LocalPlayer.Name) or "friend"
			local hour = tonumber(os.date("%H")) or 12

			if helloLabel then
				setText(helloLabel, string.format("%s, %s. Welcome back to Linkhive.", greetingForHour(hour), rawName))
			end

			if accountLabel and dc then
				local list = inventoryAnimals()
				local placed = dc:GetValue("PlacedEggs")
				local placedCount = (type(placed) == "table" and countKeys(placed)) or 0
				setText(accountLabel, string.format("Cash: $%s   |   Speed: %s   |   Animals owned: %d   |   Placed eggs: %d",
					formatNumber(dc:GetValue("Cash")),
					formatNumber(dc:GetValue("Speed")),
					#list,
					placedCount
				))
			end

			if sessionLabel then
				setText(sessionLabel, string.format("Players in this server: %d   |   Frame rate: %d fps   |   Server uptime: %s",
					#Players:GetPlayers(),
					currentFps,
					formatClock(workspace.DistributedGameTime)
				))
			end

			if statsHomeLabel then
				setText(statsHomeLabel, string.format("Steals: %d   |   Claims: %d   |   Refused: %d   |   Equips: %d   |   Hatches: %d",
					Stats.steals, Stats.claims, Stats.refusals, Stats.equips, Stats.hatches
				))
			end

			if petLabel then
				local list = inventoryAnimals()
				setText(petLabel, ("%d animal(s) owned"):format(#list))
			end

			if pillLabel then
				pcall(function()
					pillLabel.Text = ("steals %d  claims %d  equips %d"):format(Stats.steals, Stats.claims, Stats.equips)
				end)
			end
			task.wait(1)
		end
	end)
end)

if not win then
	warn("[Linkhive] No window was created. Airflow-UI is required for the interface.")
end
