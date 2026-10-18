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
	  AnimalService        EquipAnimal / UnEquipAnimal
	  AnimalSellService    Request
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

	G.eggConfig = (function()
		local cfg = srcFolder and srcFolder:FindFirstChild("GameConfiguration")
		local gameplay = cfg and cfg:FindFirstChild("Gameplay")
		local mod = gameplay and gameplay:FindFirstChild("eggConfig")
		if not mod then return nil end
		local ok, t = pcall(require, mod)
		return ok and t or nil
	end)()

	G.animalConfig = (function()
		local cfg = srcFolder and srcFolder:FindFirstChild("GameConfiguration")
		local gameplay = cfg and cfg:FindFirstChild("Gameplay")
		local mod = gameplay and gameplay:FindFirstChild("animalConfig")
		if not mod then return nil end
		local ok, t = pcall(require, mod)
		return ok and t or nil
	end)()

	G.zoneConfig = (function()
		local cfg = srcFolder and srcFolder:FindFirstChild("GameConfiguration")
		local gameplay = cfg and cfg:FindFirstChild("Gameplay")
		local mod = gameplay and gameplay:FindFirstChild("zoneConfig")
		if not mod then return nil end
		local ok, t = pcall(require, mod)
		return ok and t or nil
	end)()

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

-- ============================================================================
-- Static game data
-- ============================================================================
local RARITY_ORDER = {
	Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6,
	Divine = 7, Eternal = 8, Celestial = 9, Radiant = 10, Royal = 11, Astral = 12, Eclipse = 13,
}

local RARITY_NAMES = { "Any", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Eternal", "Celestial", "Radiant", "Royal", "Astral", "Eclipse" }

local VARIANT_MULT = { Normal = 1, Golden = 1.15, Diamond = 1.25, Ruby = 1.3, Rainbow = 1.5 }

local function rarityRank(name)
	return RARITY_ORDER[tostring(name or "")] or 0
end

local function minRarityRank()
	return rarityRank(store["Dropdown>Farm>Steal>Min rarity"] or "Any")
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
							biome = biome.Name,
							name = tostring(egg:GetAttribute("EggName") or egg.Name),
							rarity = tostring(egg:GetAttribute("Rarity") or "Common"),
							variant = tostring(egg:GetAttribute("Variant") or "Normal"),
							mutation = egg:GetAttribute("Mutation"),
							weight = tonumber(egg:GetAttribute("WeightKg")) or 0,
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
local function pickEgg(list)
	local mode = store["Dropdown>Farm>Steal>Priority"] or "Rarity"
	local biomeFilter = store["Dropdown>Farm>Steal>Biome"] or "All"
	local needRank = minRarityRank()
	local here = position()

	local best, bestScore = nil, -math.huge
	for _, egg in ipairs(list) do
		if biomeFilter == "All" or egg.biome == biomeFilter then
			if rarityRank(egg.rarity) >= needRank then
				local score
				if mode == "Nearest" then
					score = -(here and (egg.position - here).Magnitude or 0)
				elseif mode == "Weight" then
					score = egg.weight
				else
					score = rarityRank(egg.rarity) * 1e9 + egg.weight
				end
				if score > bestScore then best, bestScore = egg, score end
			end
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
	lastStealAt = 0,
	lastError = nil,
}

--!mv:omit
local function logError(where, err)
	Stats.lastError = where .. ": " .. tostring(err)
end

local function smoothMove(destPos, stepDist)
	local c = character()
	local rp = c and c:FindFirstChild("HumanoidRootPart")
	if not c or not rp then return false end
	local start = rp.Position
	local dist = (destPos - start).Magnitude
	local stepSize = stepDist or 25
	local steps = math.clamp(math.ceil(dist / stepSize), 1, 35)
	for i = 1, steps do
		local target = start:Lerp(destPos, i / steps)
		pcall(function()
			c:PivotTo(CFrame.new(target))
			rp.AssemblyLinearVelocity = Vector3.zero
		end)
		task.wait(0.03)
	end
	pcall(function()
		c:PivotTo(CFrame.new(destPos))
		rp.AssemblyLinearVelocity = Vector3.zero
	end)
	return true
end

--!mv:omit
local function grabEgg(egg)
	local prompt = egg.prompt
	if not prompt or not prompt.Parent then return false, "prompt gone" end

	local anchor = egg.anchor
	local targetPos = anchor.WorldPosition + Vector3.new(0, 1.2, 0)

	local tc = G.ctrl("TreadmillController")
	if tc and tc.OnTreadmill then
		pcall(function() tc:DeactivateTreadmill() end)
		tc.OnTreadmill = false
	end
	if tc then tc.DisableActivation = true end

	local h = humanoid()
	if h then
		pcall(function()
			h:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
			h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		end)
	end

	smoothMove(targetPos, 28)
	task.wait(0.12)

	pcall(function() fireproximityprompt(prompt) end)

	local t0 = now()
	while now() - t0 < 1.6 and not carrying() do
		task.wait(0.05)
	end

	if h then
		pcall(function()
			h:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
			h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
		end)
	end
	if tc then tc.DisableActivation = false end

	if carrying() then
		Stats.steals += 1
		Stats.lastStealAt = now()
		return true, carrying()
	end
	return false, "server did not register the grab"
end

--!mv:omit
local function goToLobby()
	local start = G.startCFrame
	local base = start and start.Position or Vector3.new(2212.15, 73.3, -749.58)
	local lobbyPos = base + Vector3.new(0, 3, 0)
	local cur = position()
	if cur and (lobbyPos - cur).Magnitude > 30 then
		smoothMove(lobbyPos, 35)
	else
		teleportTo(lobbyPos)
	end
	return true
end

--!mv:omit
local function claimCarried()
	if not carrying() then return false, "not carrying" end
	goToLobby()
	task.wait(0.25)

	if not carrying() then
		Stats.claims += 1
		return true, { Status = true }
	end

	local ok, res = G.remote("EggSpawnService", "ClaimEgg")
	if not ok then
		local ok2, res2 = G.invoke("EggSpawnService", "ClaimEgg")
		ok, res = ok2, res2
	end
	if not carrying() or (type(res) == "table" and res.Status) then
		Stats.claims += 1
		return true, res or { Status = true }
	end
	if not ok then return false, tostring(res) end
	return false, (type(res) == "table" and tostring(res.Reason)) or "rejected"
end

--!mv:omit
local function stealCycle()
	if carrying() then
		local ok, res = claimCarried()
		if ok then
			local name = type(res) == "table" and tostring(res.EggName or "egg") or "egg"
			notify("Egg claimed", name, 3)
			sendWebhook(("Claimed **%s**"):format(name))
		else
			logError("claim", res)
		end
		return
	end

	local list = scanEggs()
	if #list == 0 then return end

	local egg = pickEgg(list)
	if not egg then return end

	local ok, res = grabEgg(egg)
	if not ok then
		logError("steal", res)
		return
	end

	notify("Egg grabbed", egg.rarity .. " " .. egg.name, 2.5)
	sendWebhook(("Grabbed **%s %s** (%s)"):format(egg.rarity, egg.name, egg.biome))

	local claimed = claimCarried()
	if claimed then
		notify("Egg claimed", egg.name, 3)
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
local function petScore(name, data)
	local cfg = G.animalConfig and G.animalConfig[name]
	local cps = (type(cfg) == "table" and tonumber(cfg.CashPerSecond)) or 0
	local variant = VARIANT_MULT[tostring(data.Variant or "Normal")] or 1
	local scale = tonumber(data.AssetScale) or 1
	return cps * variant * math.max(scale, 0.1)
end

--!mv:omit
local function inventoryAnimals()
	local dc = G.ctrl("DataController")
	if not dc then return {}, {} end
	local inv = dc:GetValue("Inventory") or {}
	local equipped = dc:GetValue("EquippedAnimals") or {}
	local list = {}
	for key, item in pairs(inv) do
		if type(item) == "table" and item.Handler == "Animal" then
			local data = item.CustomData or {}
			table.insert(list, {
				key = key,
				name = tostring(item.Name or key),
				data = data,
				score = petScore(tostring(item.Name or ""), data),
				equipped = equipped[key] ~= nil,
			})
		end
	end
	table.sort(list, function(a, b) return a.score > b.score end)
	return list, equipped
end

--!mv:omit
local function equipBest()
	local dc = G.ctrl("DataController")
	if not dc then return false, "no DataController" end
	local maxAnimals = tonumber(dc:GetValue("MaxAnimals")) or 0
	local list, equipped = inventoryAnimals()

	local equippedCount = 0
	for _ in pairs(equipped) do equippedCount += 1 end
	if equippedCount >= maxAnimals then return false, "already full" end

	local base = ownBase()
	local home = base and base:FindFirstChild("Home")
	local origin = home and home.Position or position() or Vector3.zero

	local placed = 0
	for _, entry in ipairs(list) do
		if equippedCount + placed >= maxAnimals then break end
		if not entry.equipped then
			local offset = Vector3.new((placed % 4) * 4 - 6, 1, math.floor(placed / 4) * 4 - 4)
			local ok = G.remote("AnimalService", "EquipAnimal", entry.key, CFrame.new(origin + offset))
			if not ok then
				ok = select(1, G.invoke("AnimalService", "EquipAnimal", entry.key, CFrame.new(origin + offset)))
			end
			if ok then
				placed += 1
				Stats.equips += 1
			end
			task.wait(0.2)
		end
	end
	if placed > 0 then notify("Pets", ("Equipped %d animal(s)"):format(placed), 3) end
	return placed > 0, placed
end

--!mv:omit
local function sellDuplicates()
	local list = inventoryAnimals()
	local seen = {}
	local sold = 0
	for _, entry in ipairs(list) do
		local baseName = entry.name
		if not entry.equipped then
			if seen[baseName] then
				local ok = G.remote("AnimalSellService", "Request", entry.key)
				if not ok then ok = select(1, G.invoke("AnimalSellService", "Request", entry.key)) end
				if ok then sold += 1 end
				task.wait(0.2)
			else
				seen[baseName] = true
			end
		end
	end
	if sold > 0 then notify("Pets", ("Sold %d duplicate(s)"):format(sold), 3) end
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
local function addDropdown(tab, sectionName, name, desc, options, default, callback)
	if not tab then return end
	local key = "Dropdown>" .. tab.Name .. ">" .. sectionName .. ">" .. name
	local value = store[key]
	if value == nil then value = default end
	local el = tDropdown(tab, {
		Name = name,
		Desc = desc,
		Options = options,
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
		goToLobby()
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
	addDropdown(farm, "Steal", "Priority", "How the next egg is chosen", { "Rarity", "Weight", "Nearest" }, "Rarity")
	addDropdown(farm, "Steal", "Min rarity", "Ignore eggs below this tier", RARITY_NAMES, "Any")
	addDropdown(farm, "Steal", "Biome", "Restrict to a single biome", (function()
		local list = { "All" }
		local root = spawnedEggsRoot()
		if root then
			for _, b in ipairs(root:GetChildren()) do
				if #b:GetChildren() > 0 then table.insert(list, b.Name) end
			end
		end
		table.sort(list)
		return list
	end)(), "All")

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
		if on then worker("pets", 4, equipBest) else stopWorker("pets") end
	end)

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
	tParagraph(updates, { Name = "1.0.0", Content = "Initial release.\n- Auto steal / claim pipeline\n- Auto treadmill sessions\n- Auto equip best pets\n- Infinite stamina and walk speed\n- Auto hatch / place\n- Free reward claiming\n- Config, webhook and diagnostics" })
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
				setText(statsHomeLabel, string.format("Steals: %d   |   Claims: %d   |   Equips: %d   |   Hatches: %d",
					Stats.steals, Stats.claims, Stats.equips, Stats.hatches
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
