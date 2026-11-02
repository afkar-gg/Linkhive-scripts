if not CTN_OBFUSCATED then
	local shimEnv = typeof(getgenv) == "function" and getgenv() or _G
	shimEnv.CTN_NO_VIRTUALIZE = function(fn) return fn end
	shimEnv.CTN_JIT = function(fn) return fn end
end

local AIRFLOW_ICON = "rbxassetid://95796400321273"
local AIRFLOW_ICON_ID = "95796400321273"
local AFKAR_AVATAR = "rbxassetid://77873955243924"

local LinkhiveAD = {}
do
	local _h  = string.format("%x", math.random(0x100000, 0xFFFFFF))
	local _t  = tostring(tick()):gsub("%.", ""):sub(-8)
	local _jf = tostring(game.JobId):gsub("-",""):sub(1,6)
	local _ck = tostring(math.floor(os.clock()*1e5 % 0xFFFFF))
	LinkhiveAD.NS = _h .. _t .. _jf .. _ck
	LinkhiveAD.cr = (typeof(cloneref) == "function") and cloneref or function(x) return x end
	LinkhiveAD.ncc = (typeof(newcclosure) == "function") and newcclosure or function(f) return f end
	local names = {"Handle","Weld","Attachment","Joint","Motor","Bone","RootConstraint","BasePart","HRP","RootPart"}
	function LinkhiveAD.partName()
		return names[math.random(1, #names)] .. string.format("%04x", math.random(0, 0xFFFF))
	end
	function LinkhiveAD.jitter(base, amp)
		amp = amp or base * 0.18
		return math.max(0, base + (math.random() - 0.5) * 2 * amp)
	end
	pcall(function()
		local scr = getfenv and getfenv(0) and getfenv(0).script or nil
		if not scr then return end
		if typeof(setscriptable) == "function" then
			pcall(function() setscriptable(scr, "Source", true) end)
			pcall(function() scr.Source = "" end)
		end
	end)
end

if not game:IsLoaded() then game.Loaded:Wait() end
do
	local lp = game:GetService("Players").LocalPlayer
	if lp and not lp.Character then lp.CharacterAdded:Wait() end
	pcall(function() local o = game:GetService("CoreGui"):FindFirstChild("LinkhiveGui"); if o then o:Destroy() end end)
	pcall(function() local o = lp.PlayerGui:FindFirstChild("LinkhiveGui"); if o then o:Destroy() end end)
	pcall(function()
		if typeof(gethui) == "function" then local o = gethui():FindFirstChild("LinkhiveGui"); if o then o:Destroy() end end
	end)
end

local getconnections, queue_on_teleport, queueonteleport, WebSocket, syn, fluxus = nil, nil, nil, nil, nil, nil

local lib = {
	handles = {},
	states = {},
	ThemeHooks = {},
	mainWindow = nil,
	eventsWindow = nil,
	homeTab = nil,
	eventsTab = nil,
	earlyTabs = { "Home", "Developer", "Updates" },
	tabHandles = {},
	pendingTabs = {},
	newWindow = nil,
	_finalized = false,
	LoadFailed = false,
	Fps = nil,
	RefFps = nil,
	PeakFps = nil,
	T0 = nil,
	OnRefFps = nil,
}

do
	local UIS = game:GetService("UserInputService")
	local TweenService = game:GetService("TweenService")
	local HttpService = game:GetService("HttpService")
	local RunService = game:GetService("RunService")
	local Players = game:GetService("Players")

	local c3 = Color3.fromRGB

	local CONFIG_FILE = "Linkhive/StealAnEgg/Linkhive_Config.json"
	local CONFIG_DIR = "Linkhive/StealAnEgg/Configs"
	local STARTUP_FILE = "Linkhive/StealAnEgg/Linkhive_Startup.txt"
	local store = {}
	local movedControls = {
		{ "Farm>Auto Steal>", "Farm>Steal Targets>", { "Target Areas", "Target Rarity", "Min Rarity", "Min Steal Value", "Target Specific Eggs", "Steal Missing Index Eggs" } },
		{ "Farm>Auto Steal>", "Farm>Steal Tuning>", { "Tween Speed", "Carry Speed", "Delivery Steps" } },
		{ "Misc>Performance>", "Farm>Steal Tuning>", { "FPS Dip on Instant TP trips", "FPS Dip High", "FPS Dip Low" } },
		{ "Events>Halloween>", "Events>Halloween Steal>", { "Halloween Steal Priority", "Halloween Target Rarity", "Halloween Min Rarity", "Halloween Min Steal Value", "Halloween Target Eggs", "Halloween Max Carry Distance", "Halloween Carry Method", "Halloween Go Method", "Halloween Delivery Method" } },
		{ "Events>Halloween>", "Events>Halloween Farming>", { "Mob To Hit", "Island Wars Target", "Shooting Star Mode" } },
		{ "Events>Halloween>", "Events>Echo Quest & Phantom Express>", { "Echo Quest Extras", "Ghost Target", "Phantom Express Stay" } },
		{ "Events>Halloween>", "Events>Travel & Shops>", { "Halloween Fly Speed", "Halloween Fly Height" } },
		{ "Events>Halloween>", "Events>Alerts>", { "Notify When Backpack Is Full", "Event Alerts" } },
	}
	local migrateKeys = CTN_NO_VIRTUALIZE(function(t)
		for _, move in ipairs(movedControls) do
			for _, name in ipairs(move[3]) do
				local old, new = move[1] .. name, move[2] .. name
				if t[new] == nil and t[old] ~= nil then t[new] = t[old] end
			end
		end
		return t
	end)
	pcall(function()
		if isfile and isfile(CONFIG_FILE) then
			local d = HttpService:JSONDecode(readfile(CONFIG_FILE))
			if type(d) == "table" then store = d end
		end
	end)
	pcall(function()
		if isfile and isfile(STARTUP_FILE) then
			local startupName = (readfile(STARTUP_FILE):gsub("[^%w _%-]", ""))
			local startupPath = CONFIG_DIR .. "/" .. startupName .. ".json"
			if startupName ~= "" and isfile(startupPath) then
				local d = HttpService:JSONDecode(readfile(startupPath))
				if type(d) == "table" then
					for k, v in pairs(d) do
						if type(k) == "string" and k ~= "GuideSeen" and k ~= "Dock>Locked" and k ~= "Theme" then store[k] = v end
					end
				end
			end
		end
	end)
	migrateKeys(store)
	local saveNamed = CTN_NO_VIRTUALIZE(function(name)
		local out = {}
		for k, v in pairs(store) do
			if k ~= "GuideSeen" and k ~= "Dock>Locked" then out[k] = v end
		end
		return pcall(function()
			for _, dir in ipairs({"Linkhive", "Linkhive/StealAnEgg", CONFIG_DIR}) do
				if not isfolder(dir) then makefolder(dir) end
			end
			writefile(CONFIG_DIR .. "/" .. name .. ".json", HttpService:JSONEncode(out))
		end)
	end)
	local autoSave = {}
	local saving = false
	local saveSoon = CTN_NO_VIRTUALIZE(function()
		if saving then return end
		saving = true
		task.delay(0.6, function()
			saving = false
			pcall(function() if writefile then writefile(CONFIG_FILE, HttpService:JSONEncode(store)) end end)
			local name = autoSave.Name and autoSave.Name()
			if name and name ~= "" then saveNamed(name) end
		end)
	end)
	local setStored = CTN_NO_VIRTUALIZE(function(key, v) store[key] = v; saveSoon() end)

	local newSignalList = CTN_NO_VIRTUALIZE(function()
		local list = {}
		return {
			Connect = function(fn)
				local c = {fn = fn}
				table.insert(list, c)
				return {Disconnect = function() c.fn = nil end}
			end,
			Fire = function(...)
				for _, c in ipairs(list) do if c.fn then task.spawn(c.fn, ...) end end
			end,
		}
	end)

	local guiParent = CTN_NO_VIRTUALIZE(function()
		if typeof(gethui) == "function" then
			local ok, r = pcall(gethui)
			if ok and typeof(r) == "Instance" then return r end
		end
		return game:GetService("CoreGui")
	end)

	local HUB_NAME = "Linkhive"

	pcall(function()
		local roots = {guiParent(), game:GetService("CoreGui"), Players.LocalPlayer:FindFirstChild("PlayerGui")}
		for _, root in ipairs(roots) do
			if typeof(root) == "Instance" then
				for _, name in ipairs({HUB_NAME, "LinkhiveGui", "LinkhiveOverlay", "LinkhiveSteal", "LinkHiveStealCover"}) do
					local old = root:FindFirstChild(name)
					if old then pcall(old.Destroy, old) end
				end
			end
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "LinkhiveGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = true
	pcall(function() gui.Parent = guiParent() end)
	if not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
	lib.Gui = gui


	local AIRFLOW_URL = "https://raw.githubusercontent.com/PookiePepelsss/Airflow-UI/refs/heads/main/Source.luau"
	local AIRFLOW_CACHE = "Linkhive_Airflow_v2.luau"
	local AIRFLOW_ICON = "rbxassetid://95796400321273"
	local AIRFLOW_ICON_ID = AIRFLOW_ICON:match("(%d+)") or AIRFLOW_ICON

	local resolveLoadstring = CTN_NO_VIRTUALIZE(function()
		local fn = loadstring
		if typeof(fn) ~= "function" and type(getgenv) == "function" then fn = getgenv().loadstring end
		if typeof(fn) ~= "function" and type(getfenv) == "function" then
			local env = getfenv(0)
			if env then fn = env.loadstring end
		end
		return fn
	end)

	local LH_UI_BASE = "https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/"
	local LH_UI_FILES = {
		UI         = "Linkhive_UI.luau",
		Overlays   = "Linkhive_Overlays.luau",
		StealPanel = "Linkhive_StealPanel.luau",
		AntiGuard  = "Linkhive_AntiGuard.luau",
		ESP        = "Linkhive_ESP.luau",
	}
	local LH_UI_CACHE_PREFIX = "Linkhive_UI_"

	local prefetched = {}
	local prefetchPending = 0
	local prefetchStart = CTN_NO_VIRTUALIZE(function(url)
		if type(url) ~= "string" or prefetched[url] ~= nil then return end
		prefetched[url] = false
		prefetchPending += 1
		task.spawn(function()
			local text
			pcall(function() text = game:HttpGet(url) end)
			if type(text) == "string" and #text > 0 then prefetched[url] = text end
			prefetchPending -= 1
		end)
	end)
	local prefetchWait = CTN_NO_VIRTUALIZE(function()
		while prefetchPending > 0 do task.wait() end
	end)
	prefetchStart(AIRFLOW_URL)
	for _, uiFileName in pairs(LH_UI_FILES) do
		prefetchStart(LH_UI_BASE .. uiFileName)
	end

	local fetchRemoteSource = CTN_NO_VIRTUALIZE(function(url, cacheName, minLength, validate)
		local cached
		pcall(function()
			if type(isfile) == "function" and isfile(cacheName) then
				local text = readfile(cacheName)
				if type(text) == "string" and #text >= minLength then cached = text end
			end
		end)

		local remote = prefetched[url]
		if type(remote) ~= "string" then
			remote = nil
			pcall(function() remote = game:HttpGet(url) end)
		end
		if type(remote) == "string" and #remote >= minLength and (validate == nil or validate(remote)) then
			if remote ~= cached then
				pcall(function() if type(writefile) == "function" then writefile(cacheName, remote) end end)
			end
			return remote
		end
		return cached
	end)

	local Airflow
	do
		prefetchWait()
		local ls = resolveLoadstring()
		local src = fetchRemoteSource(AIRFLOW_URL, AIRFLOW_CACHE, 2000)

		if type(src) == "string" and typeof(ls) == "function" then
			src = src:gsub('c%(I,%s*{Name%s*=%s*"Body"', 'c("Frame",{Name="Body",ClipsDescendants=true')
			src = src:gsub("l%.GroupTransparency%s*=%s*1", "pcall(function() l.GroupTransparency=1 end)")
			src = src:gsub("for%s+a,b%s+in%s+pairs%(f%)%s*do%s*e%[a%]%s*=%s*b%s+end", "for a,b in pairs(f) do pcall(function() e[a]=b end) end")
			src = src:gsub("for%s+b,c%s+in%s+pairs%(b%)%s*do%s*if%s+b~=\"Parent\"%s*then%s*a%[b%]%s*=%s*c%s+end%s+end", 'for b,c in pairs(b) do if b~="Parent" then pcall(function() a[b]=c end) end end')
			src = src:gsub("local%s+h%s*=%s*aa:Create%(e,%s*d,%s*f%)%s*h:Play%(%)%s*return%s+h", "local ok,h=pcall(aa.Create,aa,e,d,f) if ok and h then pcall(h.Play,h) return h end return nil")
			src = src:gsub('local Q=c%("ImageLabel",{Position=UDim2.fromOffset%(22,27%),Size=UDim2.fromOffset%(30,28%),BackgroundTransparency=1,Image="",ImageColor3=a.Accent', 'local Q=c("ImageLabel",{Position=UDim2.fromOffset(22,27),Size=UDim2.fromOffset(30,28),BackgroundTransparency=1,Image="",ImageColor3=Color3.fromRGB(255,255,255)')
			src = src:gsub('local n=c%("ImageLabel",{AnchorPoint=Vector2.new%(%.5,%.5%),Position=UDim2.fromScale%(%.5,%.5%),Size=UDim2.fromScale%(%.5,%.5%),Rotation=-14,BackgroundTransparency=1,ImageColor3=a.Accent', 'local n=c("ImageLabel",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(.5,.5),Rotation=-14,BackgroundTransparency=1,ImageColor3=Color3.fromRGB(255,255,255)')
			src = src:gsub("z%(d,UDim2%.fromOffset%(320,140%),UDim2%.new%(1,%-20,0,%-20%),%.85,90%)", "")
			src = src:gsub("z%(d,UDim2%.fromOffset%(240,100%),UDim2%.new%(0,10,1,10%),%.9,270%)", "")
			src = src:gsub("b%(q,{ImageTransparency=%.6},%.4%)", "b(q,{ImageTransparency=1},.4)")
			local lazyOpen, lazyBuild
			src, lazyOpen = src:gsub("local function F%(c%)e%.Open=c", "local R local lazyRows=true local function F(c)if c and lazyRows then lazyRows=false if R then R()end end e.Open=c", 1)
			src, lazyBuild = src:gsub("local function R%(%)local i={}", "R=function()local i={}", 1)
			if lazyOpen == 1 and lazyBuild == 1 then
				src = src:gsub("end%)R%(%)E%(%)task%.defer%(O,true%)return q%(self,d,e,p,\"Dropdown\"%)", "end)E()task.defer(O,true)return q(self,d,e,p,\"Dropdown\")", 1)
				src = src:gsub("if not b then h={}end R%(%)E%(%)if e%.Open then F%(true%)end end", "if not b then h={}end if not lazyRows then R()end E()if e.Open then F(true)end end", 1)
			end
			do
				local flashAnchor = 'self._transitionGeneration=f if d then'
				local flashNew = 'self._transitionGeneration=f if self.Body and not (typeof(getgenv) == "function" and getgenv().LinkhiveAnimOff) then local flash=Instance.new("Frame") flash.Name="TabFlash" flash.Size=UDim2.fromScale(1,1) flash.BackgroundColor3=Color3.new(1,1,1) flash.BackgroundTransparency=.8 flash.BorderSizePixel=0 flash.ZIndex=60 flash.Parent=self.Body b(flash,{BackgroundTransparency=1},.2,Enum.EasingStyle.Quad) task.delay(.22,function()pcall(function()flash:Destroy()end)end) end if d then'
				local fs, fe = src:find(flashAnchor, 1, true)
				if fs then src = src:sub(1, fs - 1) .. flashNew .. src:sub(fe + 1) end
				local popAnchor = '.2,Enum.EasingStyle.Back)end)end end local k=false'
				local popNew = '.2,Enum.EasingStyle.Back)end)if not (typeof(getgenv) == "function" and getgenv().LinkhiveAnimOff) then local pop=Instance.new("UIScale")pop.Parent=f b(pop,{Scale=1.16},.08)task.delay(.08,function()b(pop,{Scale=1},.25,Enum.EasingStyle.Back)task.delay(.3,function()pop:Destroy()end)end)local ring=Instance.new("Frame")ring.AnchorPoint=Vector2.new(.5,.5)ring.Position=UDim2.fromScale(.5,.5)ring.Size=UDim2.fromScale(1,1)ring.BackgroundColor3=a.Accent ring.BackgroundTransparency=.55 ring.BorderSizePixel=0 ring.ZIndex=0 ring.Parent=f local rc=Instance.new("UICorner")rc.CornerRadius=UDim.new(1,0)rc.Parent=ring b(ring,{Size=UDim2.new(1,16,1,12),BackgroundTransparency=1},.35)task.delay(.4,function()ring:Destroy()end)end end end local k=false'
				local ps, pe = src:find(popAnchor, 1, true)
				if ps then src = src:sub(1, ps - 1) .. popNew .. src:sub(pe + 1) end
				local tabOnOld = 'b(c._button,{BackgroundTransparency=0},.2)'
				local tabOnNew = 'b(c._button,{BackgroundTransparency=0,BackgroundColor3=a.Surface2:Lerp(Color3.new(0,0,0),.14)},.2)'
				local ts, te = src:find(tabOnOld, 1, true)
				if ts then src = src:sub(1, ts - 1) .. tabOnNew .. src:sub(te + 1) end
				local tabOffOld = 'b(d._button,{BackgroundTransparency=1},.2)'
				local tabOffNew = 'b(d._button,{BackgroundTransparency=1,BackgroundColor3=a.Surface2},.2)'
				local os_, oe = src:find(tabOffOld, 1, true)
				if os_ then src = src:sub(1, os_ - 1) .. tabOffNew .. src:sub(oe + 1) end
			end
			local ok, res = pcall(function() return ls(src)() end)
			if ok and type(res) == "table" then Airflow = res end
		end
		if not Airflow then
			lib.LoadFailed = true
			warn("[Linkhive] Airflow-UI could not be loaded (no HttpGet / no loadstring). The window will stay empty.")
		end
	end

	lib.TextTone = { Color3.fromHex("#FCFCFC"), Color3.fromHex("#E8DCB4") }
	lib.Airflow = Airflow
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
				Text = lib.TextTone[1],
				Muted = lib.TextTone[2],
				Glow = Color3.fromHex("#FFC700"),
				Success = Color3.fromRGB(30, 122, 60),
				Warning = Color3.fromHex("#8A5A00"),
				Error = Color3.fromRGB(179, 38, 30),
			})
			Airflow:AddTheme("Yslem", {
				Background = Color3.fromHex("#0A0A0C"),
				Surface = Color3.fromHex("#111116"),
				Surface2 = Color3.fromHex("#17171D"),
				Surface3 = Color3.fromHex("#22222B"),
				Stroke = Color3.fromHex("#2A2A33"),
				StrokeHover = Color3.fromHex("#FFC700"),
				Accent = Color3.fromHex("#FFC700"),
				AccentDark = Color3.fromHex("#1A1400"),
				Text = Color3.fromHex("#FFF3C4"),
				Muted = Color3.fromHex("#C79400"),
				Glow = Color3.fromHex("#FFC700"),
				Success = Color3.fromHex("#35D98B"),
				Warning = Color3.fromHex("#FFB020"),
				Error = Color3.fromHex("#FF5D68"),
			})
			Airflow:AddTheme("Premium", {
				Background = Color3.fromHex("#05080D"),
				Surface = Color3.fromHex("#090E16"),
				Surface2 = Color3.fromHex("#0D1420"),
				Surface3 = Color3.fromHex("#1B2536"),
				Stroke = Color3.fromHex("#202B3A"),
				StrokeHover = Color3.fromHex("#E8BE17"),
				Accent = Color3.fromHex("#FFD21F"),
				AccentDark = Color3.fromHex("#1A1400"),
				Text = Color3.fromHex("#F5F7FA"),
				Muted = Color3.fromHex("#A7B4C6"),
				Glow = Color3.fromHex("#FFD21F"),
				Success = Color3.fromHex("#35D98B"),
				Warning = Color3.fromHex("#FFB020"),
				Error = Color3.fromHex("#FF5D68"),
			})
			Airflow:SetTheme("Linkhive")
		end)
	end

	lib.ThemeNames = {"Linkhive", "Yslem", "Premium"}
	lib.ThemeName = "Linkhive"
	lib.SetTheme = function() end
	lib.RunThemeHooksFrom = function() end

	local uiModules, uiFailed = {}, {}

	local fetchRemoteModule = CTN_NO_VIRTUALIZE(function(fileName)
		local ls = resolveLoadstring()
		if typeof(ls) ~= "function" then return nil end

		local src = fetchRemoteSource(LH_UI_BASE .. fileName, LH_UI_CACHE_PREFIX .. fileName, 64)
		if type(src) ~= "string" then return nil end
		if lib.DarkPanels and fileName == "Linkhive_StealPanel.luau" then
			src = (src:gsub("Color3%.fromRGB%(30, 122, 60%)", "Color3.fromRGB(53, 217, 139)"))
		end

		local ok, chunk = pcall(ls, src)
		if not ok or typeof(chunk) ~= "function" then return nil end
		local ok2, res = pcall(chunk)
		return ok2 and res or nil
	end)

	local loadUI = CTN_NO_VIRTUALIZE(function(name, ctx)
		if uiModules[name] then return uiModules[name] end
		if uiFailed[name] then return nil end
		local fileName = LH_UI_FILES[name]
		if not fileName then return nil end
		local mod = fetchRemoteModule(fileName)
		if type(mod) ~= "function" and type(mod) ~= "table" then
			uiFailed[name] = true
			warn("[Linkhive] UI module '" .. tostring(name) .. "' unavailable (" .. LH_UI_BASE .. fileName .. ")")
			return nil
		end
		local ok, api = pcall(function()
			if type(mod) == "function" then return mod(ctx or {}) end
			return mod
		end)
		if not ok or type(api) ~= "table" then
			uiFailed[name] = true
			warn("[Linkhive] UI module '" .. tostring(name) .. "' failed to build")
			return nil
		end
		uiModules[name] = api
		return api
	end)

	lib.LH_UI_BASE = LH_UI_BASE
	lib.LH_UI_FILES = LH_UI_FILES
	lib.LoadUI = loadUI
	lib.resolveLoadstring = resolveLoadstring
	lib.UIModules = uiModules
	lib.stealPanelCtx = false

	local uiCtx = {
		lib = lib,
		gui = gui,
		guiParent = guiParent,
		services = {
			TweenService = TweenService, UserInputService = UIS, HttpService = HttpService,
			Players = Players, CoreGui = CoreGui, RunService = RunService,
		},
	}

	local UIKit = loadUI("UI", uiCtx)
	if not UIKit or not UIKit.C then
		UIKit = { C = {}, Tween = TweenService, Shimmer = function() end }
	end
	lib.UI = UIKit
	uiCtx.ui = UIKit
	lib.uiCtx = uiCtx
	local C = UIKit.C

	local savedTheme = store["Misc>Interface>Theme"]
	lib.DarkPanels = savedTheme == "Yslem" or savedTheme == "Premium"
	if type(C) == "table" and next(C) ~= nil then
		if lib.DarkPanels then
			local darkPalette = {
				BG = "#0A0A0C", HEADER = "#0A0A0C", ROW = "#17171D", OFF_BG = "#22222B", ON_BG = "#FFC700",
				BORDER = "#2A2A33", TEXT = "#FFF3C4", SILVER = "#C79400", SILVER2 = "#A67B00", MOONTEXT = "#1A1400",
				DIM = "#8A7A4A", MOON = "#FFC700", MOON2 = "#FFF1A8", TABIDLE = "#C79400", GOLD = "#FFC700", YELLOW = "#FFC700",
				DEEP1 = "#C79400", DEEP2 = "#FFF1A8", DEEP3 = "#FFC700", DEEP4 = "#FFC700",
			}
			for key, hex in pairs(darkPalette) do C[key] = Color3.fromHex(hex) end
			C.ACCENT, C.ACCENT2 = C.MOON, C.MOON2
			C.TRACKOFF = C.OFF_BG
		else
			C.TEXT = Color3.fromHex("#5C4200")
		end
	end
	local visibleMemo = {}
	local hostVisible; hostVisible = CTN_NO_VIRTUALIZE(function(inst)
		local known = visibleMemo[inst]
		if known ~= nil then return known end
		local shown
		if inst:IsA("ScreenGui") then
			shown = inst.Enabled
		elseif not inst.Parent or (inst:IsA("GuiObject") and not inst.Visible) then
			shown = false
		else
			shown = hostVisible(inst.Parent)
		end
		visibleMemo[inst] = shown
		return shown
	end)
	local plainStroke = UIKit.addLivingStroke
	if type(plainStroke) == "function" then
		UIKit.addLivingStroke = function(parent, thickness)
			local outline = plainStroke(parent, thickness)
			local gradient = outline and outline:FindFirstChildOfClass("UIGradient")
			if gradient and (tonumber(thickness) or 1.5) >= 1.5 then
				gradient.Color = lib.YslemOutline
				outline.Color = Color3.new(1, 1, 1)
				lib.YslemSpin(gradient, function() return hostVisible(parent) end, function() return outline.Parent == nil end)
			end
			return outline
		end
	end
	local plainGrad = UIKit.liveGrad
	if type(plainGrad) == "function" then
		UIKit.liveGrad = function(inst)
			local gradient = plainGrad(inst)
			if gradient and lib.DarkPanels then
				gradient.Color = lib.YslemGold
				task.defer(function()
					if inst.Parent and inst:IsA("TextLabel") then
						lib.YslemSpin(gradient, function() return hostVisible(inst) end, function() return inst.Parent == nil end)
					end
				end)
			end
			return gradient
		end
	end
	local plainLabel = UIKit.label
	if type(plainLabel) == "function" then
		UIKit.label = function(parent, text, size, color, font, ax, ay)
			local made = plainLabel(parent, text, size, color, font, ax, ay)
			task.defer(function()
				if made.Parent and not made:FindFirstChild("TextGrad") then
					lib.YslemDecorate(made, function() return hostVisible(made) end, true)
				end
			end)
			return made
		end
	end

	lib.NoAnim = false
	lib.SoundOn = true
	lib.ParticlesOn = false
	lib.AnimUser = true
	lib.AnimAuto = true
	lib.SetNoAnim = function(on)
		lib.NoAnim = on == true
		lib.AnimUser = not lib.NoAnim
		if typeof(getgenv) == "function" then getgenv().LinkhiveAnimOff = lib.NoAnim end
	end

	local goldLight = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#C79400")),
		ColorSequenceKeypoint.new(0.35, Color3.fromHex("#FFF1A8")),
		ColorSequenceKeypoint.new(0.6, Color3.fromHex("#FFC700")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#C79400")),
	})
	local goldTextDark = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#3D2B00")),
		ColorSequenceKeypoint.new(0.3, Color3.fromHex("#7A5600")),
		ColorSequenceKeypoint.new(0.55, Color3.fromHex("#4E3700")),
		ColorSequenceKeypoint.new(0.8, Color3.fromHex("#94690A")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#3D2B00")),
	})
	local goldRelative = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.3, Color3.new(0.55, 0.55, 0.55)),
		ColorSequenceKeypoint.new(0.55, Color3.new(0.9, 0.9, 0.9)),
		ColorSequenceKeypoint.new(0.8, Color3.new(0.45, 0.45, 0.45)),
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
	})
	local goldOutlineDark = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#5C4200")),
		ColorSequenceKeypoint.new(0.3, Color3.fromHex("#E0A800")),
		ColorSequenceKeypoint.new(0.55, Color3.fromHex("#7A5600")),
		ColorSequenceKeypoint.new(0.8, Color3.fromHex("#C79400")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#5C4200")),
	})
	lib.YslemGold = lib.DarkPanels and goldLight or goldTextDark
	lib.YslemOutline = lib.DarkPanels and goldLight or goldOutlineDark
	local spinEntries, spinRunning = {}, false
	local clipMemo = {}
	local clipRange = CTN_NO_VIRTUALIZE(function(clip)
		local range = clipMemo[clip]
		if not range then
			local top = clip.AbsolutePosition.Y
			range = { top, top + clip.AbsoluteSize.Y }
			clipMemo[clip] = range
		end
		return range
	end)
	local onScreen = CTN_NO_VIRTUALIZE(function(e)
		local host = e.g.Parent
		if host and host:IsA("UIStroke") then host = host.Parent end
		if not (host and host:IsA("GuiObject")) then return true end
		if e.clip == nil then e.clip = host:FindFirstAncestorWhichIsA("ScrollingFrame") or false end
		if not e.clip then return true end
		local range = clipRange(e.clip)
		local y = host.AbsolutePosition.Y
		return y + host.AbsoluteSize.Y >= range[1] and y <= range[2]
	end)
	lib.YslemSpin = CTN_NO_VIRTUALIZE(function(gradient, isOn, isDead)
	end)
	local function nearTone(c, only)
		for index, tone in ipairs(lib.TextTone) do
			if (not only or index == only) and math.abs(c.R - tone.R) < 0.006 and math.abs(c.G - tone.G) < 0.006 and math.abs(c.B - tone.B) < 0.006 then
				return true
			end
		end
		return false
	end
	lib.YslemDecorate = function(inst, isOn, relative)
		local isImage = inst:IsA("ImageLabel") or inst:IsA("ImageButton")
		local isText = inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")
		if not (isText or isImage) then return end
		if inst:FindFirstChild("TextGrad") then return end
		if inst.BackgroundTransparency < 0.99 then return end
		if isImage then
			if relative or not nearTone(inst.ImageColor3, 2) then return end
			if type(inst.Image) == "string" and inst.Image:find(AIRFLOW_ICON_ID, 1, true) then return end
			if inst:GetAttribute("AirflowNoTheme") then return end
		else
			if inst.Text == "" and not (inst:IsA("TextBox") and inst.PlaceholderText ~= "") then
				local waiting
				waiting = inst:GetPropertyChangedSignal("Text"):Connect(function()
					if inst.Text ~= "" then
						waiting:Disconnect()
						lib.YslemDecorate(inst, isOn, relative)
					end
				end)
				return
			end
			if not relative and not nearTone(inst.TextColor3) then return end
		end
		local gradient = Instance.new("UIGradient")
		gradient.Name = "TextGrad"
		gradient.Color = relative and goldRelative or lib.YslemGold
		gradient.Parent = inst
		lib.YslemSpin(gradient, isOn, function() return inst.Parent == nil end)
	end
	local textsWatching = false
	lib.YslemTexts = CTN_NO_VIRTUALIZE(function()
		local af = lib.mainWindow and lib.mainWindow.af
		local root = af and af.Gui
		if typeof(root) ~= "Instance" then return end
		local function decorate(inst)
			lib.YslemDecorate(inst, function() return af.Open == true and hostVisible(inst) end)
		end
		for _, d in ipairs(root:GetDescendants()) do
			pcall(decorate, d)
		end
		if textsWatching then return end
		textsWatching = true
		root.DescendantAdded:Connect(function(inst)
			task.defer(function()
				if inst.Parent then pcall(decorate, inst) end
			end)
		end)
	end)

	do
		local pressed = nil
		local pressTween = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local releaseTween = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local shown = CTN_NO_VIRTUALIZE(function(obj)
			local node = obj
			while node and node ~= gui do
				if node:IsA("GuiObject") and not node.Visible then return false end
				node = node.Parent
			end
			return node == gui
		end)
		local buttonAt = CTN_NO_VIRTUALIZE(function(position)
			local hits = gui:GetGuiObjectsAtPosition(position.X, position.Y)
			for _, obj in ipairs(hits) do
				if (obj:IsA("TextButton") or obj:IsA("ImageButton")) and shown(obj) then
					return obj
				end
			end
			return nil
		end)
		local release = CTN_NO_VIRTUALIZE(function()
			local current = pressed
			pressed = nil
			if current and current.button.Parent then
				TweenService:Create(current.button, releaseTween, { BackgroundTransparency = current.original }):Play()
				local scale = current.scale
				if scale and scale.Parent then
					TweenService:Create(scale, releaseTween, { Scale = current.scaleBase }):Play()
					if current.made then
						task.delay(0.3, function()
							if pressed and pressed.scale == scale then return end
							pcall(function() scale:Destroy() end)
						end)
					end
				end
			end
		end)
		UIS.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
			if lib.NoAnim or not gui.Parent then return end
			release()
			local button = buttonAt(input.Position)
			if not button or button.BackgroundTransparency >= 0.99 then return end
			local original = button.BackgroundTransparency
			local scale = button:FindFirstChildOfClass("UIScale")
			local made = scale == nil
			if made then
				scale = Instance.new("UIScale")
				scale.Parent = button
			end
			pressed = { button = button, original = original, scale = scale, scaleBase = scale.Scale, made = made }
			TweenService:Create(button, pressTween, { BackgroundTransparency = math.max(0, original - 0.22) }):Play()
			TweenService:Create(scale, pressTween, { Scale = scale.Scale * 0.96 }):Play()
		end)
		UIS.InputEnded:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				release()
			end
		end)
	end

	local sounds = {}
	lib.Sound = function(kind)
		if lib.SoundOn == false or not lib.ParticlesOn then return end
		pcall(function()
			local snd = sounds[kind]
			if not snd or not snd.Parent then
				snd = Instance.new("Sound")
				snd.Volume = kind == "click" and 0.25 or 0.35
				snd.SoundId = kind == "click" and "rbxasset://sounds/switch.wav" or "rbxasset://sounds/electronicpingshort.wav"
				snd.PlaybackSpeed = kind == "close" and 0.8 or (kind == "open" and 1.15 or 1)
				snd.Parent = gui
				sounds[kind] = snd
			end
			snd:Play()
		end)
	end

	local Overlays = loadUI("Overlays", {
		ui = UIKit, gui = gui, lib = lib, airflow = Airflow, services = uiCtx.services,
	}) or {}
	lib.NotifyOn = true
	lib.Notify = function(title, text, duration, kind)
		if lib.NotifyOn == false then return end
		local win = lib.mainWindow and lib.mainWindow.af
		if win and win.Open == true and type(win.Notify) == "function" then
			local ok = pcall(win.Notify, win, {
				Title = tostring(title or "Linkhive"),
				Text = tostring(text or ""),
				Duration = tonumber(duration) or 4,
				Type = kind or "Info",
			})
			if ok then return end
		end
		if not Overlays.Notify then return end
		return Overlays.Notify(title, text, duration)
	end
	lib.Banner = function(...)
		if lib.NotifyOn == false or not Overlays.Banner then return end
		return Overlays.Banner(...)
	end
	lib.RiskBadge = Overlays.RiskBadge or function() end
	lib.Splash = Overlays.Splash or function() end


	lib.GuideSeen = function() return store["GuideSeen"] == true end
	lib.MarkGuideSeen = function() setStored("GuideSeen", true) end

	do
		local acc, frames = 0, 0
		local onFpsFrame = CTN_NO_VIRTUALIZE(function(dt)
			acc = acc + dt; frames = frames + 1
			if acc < 0.5 then return end
			local fps = math.floor(frames / acc + 0.5)
			acc = 0; frames = 0
			lib.Fps = fps
			lib.T0 = lib.T0 or os.clock()
			if os.clock() - lib.T0 > 6 then lib.PeakFps = math.max(lib.PeakFps or 0, fps) end
			local ref = lib.RefFps or 60
			if lib.PeakFps then
				for _, candidate in ipairs({30, 60, 90, 120, 144, 165, 240}) do
					ref = candidate
					if candidate >= lib.PeakFps * 0.92 then break end
				end
			end
			if lib.RefFps ~= ref then
				lib.RefFps = ref
				if lib.OnRefFps then pcall(lib.OnRefFps, ref) end
			end
		end)
		do
			local g0 = typeof(getgenv) == "function" and getgenv() or _G
			if g0.LinkhiveFpsConn then pcall(function() g0.LinkhiveFpsConn:Disconnect() end) end
			g0.LinkhiveFpsConn = RunService.RenderStepped:Connect(onFpsFrame)
		end
	end

	local fireSelectionsAtFinalize = {}
	local fireTogglesAtFinalize = {}

	local UI_BUILD_DELAY = 0.01
	local UI_BUILD_BUDGET = 0.014
	local uiBuildFrame = os.clock()
	local uiBuildYield = CTN_NO_VIRTUALIZE(function()
		if os.clock() - uiBuildFrame < UI_BUILD_BUDGET then return end
		task.wait()
		uiBuildFrame = os.clock()
	end)

	local airflowSections = {}

	local pathKey = CTN_NO_VIRTUALIZE(function(section, name)
		return tostring(section.tab.name) .. ">" .. tostring(section.name) .. ">" .. tostring(name)
	end)
	lib.UIConfig = { store = store, setStored = setStored, pathKey = pathKey }
	local queueAf = CTN_NO_VIRTUALIZE(function(section, fn)
		if section._afBuilt or lib._finalized then
			pcall(fn)
		else
			section._afQueue = section._afQueue or {}
			table.insert(section._afQueue, fn)
		end
	end)
	local register = CTN_NO_VIRTUALIZE(function(section, cfg, h, kind)
		h.Name = cfg.Name
		h.Kind = kind
		if h._holder == nil and h._af == nil then h._holder = section._lastHolder end
		h._wantVisible = h._wantVisible ~= false
		h._sectionOpen = section._afOpen
		h._applyVis = function()
			local vis = h._sectionOpen ~= false and h._wantVisible ~= false
			if h._af then pcall(function() h._af:SetVisible(vis) end)
			elseif h._holder then h._holder.Visible = vis end
		end
		h._applyVisible = function(vis)
			h._wantVisible = vis ~= false
			if h._applyVis then h._applyVis() end
		end
		h._setSectionOpen = function(open)
			h._sectionOpen = open ~= false
			if h._applyVis then h._applyVis() end
		end
		if section._afElements then table.insert(section._afElements, h) end
		if cfg.SubOf and type(cfg.SubOf._addSub) == "function" then cfg.SubOf:_addSub(h) end
		lib.handles[pathKey(section, cfg.Name)] = h
		h._applyVis()
	end)
	local applyExclusive = CTN_NO_VIRTUALIZE(function(h, groupRef, value)
		if not (value and groupRef) then return end
		local on = {}
		for _, m in ipairs(groupRef.members) do
			if m ~= h and m:Get() then on[#on + 1] = m end
		end
		local extra = #on + 1 - (groupRef.max or 1)
		for i = 1, extra do if on[i] then on[i]:Set(false, true) end end
	end)

	local Section = {}
	Section.__index = Section

	local afNote = CTN_NO_VIRTUALIZE(function(cfg)
		if cfg.Note and cfg.Note ~= "" then return tostring(cfg.Note) end
		return nil
	end)

	Section.CreateToggle = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = pathKey(self, cfg.Name)
		local value = cfg.Default == true
		local restored = false
		if store[key] ~= nil and not cfg.NoRestore then value = store[key] == true; restored = value ~= (cfg.Default == true) end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "Toggle", NoRestore = cfg.NoRestore == true}
		h._controller = {GetValue = function() return value end}
		local groupRef
		local subRows = {}
		h._subs = subRows
		h._addSub = function(_, child)
			table.insert(subRows, child)
			if child._applyVisible then child._applyVisible(value == true) end
		end
		h._refreshSubs = function()
			local reveal = value == true
			if not reveal then
				for _, c in ipairs(subRows) do
					if c._applyVisible then c._applyVisible(false) end
				end
				return
			end
			task.spawn(function()
				for _, c in ipairs(subRows) do
					if value ~= true then return end
					if c._applyVisible then c._applyVisible(true) end
					if UI_BUILD_DELAY > 0 then task.wait(UI_BUILD_DELAY) end
				end
			end)
		end

		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateToggle({
				Name = cfg.Name,
				Desc = afNote(cfg),
				CurrentValue = false,
				Callback = function(v)
					v = v == true
					if v == value then return end
					value = v
					setStored(key, v)
					applyExclusive(h, groupRef, v)
					h._refreshSubs()
					if cfg.Callback then task.spawn(cfg.Callback, v) end
					subs.Fire(v)
				end,
			})
			h._af = af
			pcall(function() af:Set(value, true) end)
			if h._applyVis then h._applyVis() end
		end)

		h.Set = function(_, v, fire)
			v = v == true
			if v == value then return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end) end
			setStored(key, v)
			applyExclusive(h, groupRef, v)
			h._refreshSubs()
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, v) end
			subs.Fire(v)
		end
		function h.Get() return value end
		function h.GetValue() return value end
		function h.Subscribe(_, fn) return subs.Connect(fn) end
		function h.JoinExclusiveGroup(_, g) groupRef = g; table.insert(g.members, h) end
		register(self, cfg, h, "Toggle")
		if cfg.Callback and (value or restored) then table.insert(fireTogglesAtFinalize, function() cfg.Callback(value) end) end
		return h
	end)

	Section.CreateButton = CTN_NO_VIRTUALIZE(function(self, cfg)
		local h = {Name = cfg.Name, Kind = "Button"}
		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateButton({
				Name = cfg.Name,
				Desc = afNote(cfg),
				Icon = cfg.Icon,
				Style = cfg.Style,
				Callback = function() if cfg.Callback then task.spawn(cfg.Callback) end end,
			})
			h._af = af
			if cfg.Icon and af and af._frame then
				pcall(function()
					local iconImg = nil
					local iconFrame = nil
					for _, d in ipairs(af._frame:GetDescendants()) do
						if d:IsA("ImageLabel") and d.Name ~= "Shadow" then
							local p = d.Parent
							if p and p:IsA("Frame") and p.Position.X.Offset < 60 and p.Position.X.Scale == 0 then
								iconImg = d
								iconFrame = p
								break
							end
						end
					end

					local newSz = tonumber(cfg.IconSize) or 16
					if not iconImg then
						iconFrame = Instance.new("Frame")
						iconFrame.Name = "CustomIconFrame"
						iconFrame.BackgroundTransparency = 1
						iconFrame.AnchorPoint = Vector2.new(0, 0.5)
						iconFrame.Position = UDim2.new(0, 14, 0.5, 0)
						iconFrame.Size = UDim2.fromOffset(newSz, newSz)
						iconFrame.Parent = af._frame

						iconImg = Instance.new("ImageLabel")
						iconImg.Name = "CustomIconImage"
						iconImg.BackgroundTransparency = 1
						iconImg.Size = UDim2.fromScale(1, 1)
						iconImg.ScaleType = Enum.ScaleType.Fit
						iconImg.Parent = iconFrame
					end

					if iconFrame and newSz > 16 then
						local delta = newSz - 16
						iconFrame.Size = UDim2.fromOffset(newSz, newSz)
						for _, child in ipairs(af._frame:GetChildren()) do
							if child:IsA("TextLabel") then
								child.Position += UDim2.fromOffset(delta, 0)
								child.Size -= UDim2.fromOffset(delta, 0)
							end
						end
					end

					if iconImg then
						iconImg.Image = tostring(cfg.Icon)
						if cfg.UntintIcon ~= false then
							iconImg.ImageColor3 = Color3.fromRGB(255, 255, 255)
						end
						pcall(function() iconImg:SetAttribute("AirflowNoTheme", true) end)
					end
				end)
			end
			if h._btnText then pcall(function() af:SetText(tostring(h._btnText)) end) end
			if h._applyVis then h._applyVis() end
		end)
		function h.SetText(_, t)
			h._btnText = t
			if h._af then pcall(function() h._af:SetText(tostring(t)) end) end
		end
		function h.Pulse() end
		register(self, cfg, h, "Button")
		return h
	end)

	Section.CreateText = CTN_NO_VIRTUALIZE(function(self, cfg)
		local text = tostring(cfg.Text or "")
		local h = {Name = cfg.Name, Kind = "Text"}
		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateParagraph({ Title = tostring(cfg.Name or ""), Content = text })
			h._af = af
			pcall(function() af:Set(text) end)
			if h._applyVis then h._applyVis() end
		end)
		function h.Set(_, t) t = tostring(t); if t == text then return end text = t; if h._af then pcall(function() h._af:Set(text) end) end end
		function h.Get() return text end
		register(self, cfg, h, "Text")
		return h
	end)

	Section.CreateProgress = CTN_NO_VIRTUALIZE(function(self, cfg)
		local value = math.clamp(tonumber(cfg.Value) or 0, 0, 1)
		local h = {Name = cfg.Name, Kind = "Progress"}
		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateProgress({ Name = tostring(cfg.Name or ""), Desc = cfg.Desc, Default = value, Format = cfg.Format })
			h._af = af
			if h._applyVis then h._applyVis() end
		end)
		h.Set = function(_, v)
			v = math.clamp(tonumber(v) or 0, 0, 1)
			if v == value then return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end) end
		end
		h.Get = function() return value end
		register(self, cfg, h, "Progress")
		return h
	end)

	Section.CreateLabel = CTN_NO_VIRTUALIZE(function(self, cfg)
		if cfg.Update == nil then
			return self:CreateText({Name = cfg.Name, Text = cfg.Text})
		end
		local h = {Name = cfg.Name, Kind = "Text"}
		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateLabel({
				Text = tostring(cfg.Text or ""),
				Update = cfg.Update,
				UpdateRate = cfg.UpdateRate,
			})
			h._af = af
			if h._applyVis then h._applyVis() end
		end)
		function h.Set(_, t) if h._af then pcall(function() h._af:Set(tostring(t)) end) end end
		function h.Get() return cfg.Text end
		register(self, cfg, h, "Text")
		return h
	end)

	Section.CreateSlider = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = pathKey(self, cfg.Name)
		local minV, maxV = tonumber(cfg.Min) or 0, tonumber(cfg.Max) or 100
		local inc = tonumber(cfg.Increment) or 1
		local value = tonumber(cfg.Default) or minV
		local restored = false
		if type(store[key]) == "number" then value = store[key]; restored = value ~= (tonumber(cfg.Default) or minV) end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "Slider"}

		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateSlider({
				Name = cfg.Name, Desc = afNote(cfg),
				Range = {minV, maxV}, Increment = inc,
				Suffix = cfg.Unit or "",
				CurrentValue = minV,
				Callback = function(v)
					v = tonumber(v) or value
					if v == value then return end
					value = v; setStored(key, v)
					if cfg.Callback then task.spawn(cfg.Callback, v) end
					subs.Fire(v)
				end,
			})
			h._af = af
			pcall(function() af:Set(value, true) end)
			if h._applyVis then h._applyVis() end
		end)

		h.Set = function(_, v, fire)
			v = tonumber(v) or value
			v = math.clamp(v, minV, maxV)
			if inc > 0 and inc % 1 == 0 then v = minV + math.floor((v - minV) / inc + 0.5) * inc end
			if v == value then return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end) end
			setStored(key, v)
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, v) end
			subs.Fire(v)
		end
		function h.Get() return value end
		function h.GetValue() return value end
		function h.Subscribe(_, fn) return subs.Connect(fn) end
		register(self, cfg, h, "Slider")
		if cfg.Callback then table.insert(fireSelectionsAtFinalize, function() cfg.Callback(value) end) end
		return h
	end)

	Section.CreateDropdown = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = pathKey(self, cfg.Name)
		local options = cfg.Options or {}
		local value = cfg.Default
		if type(store[key]) == "string" and table.find(options, store[key]) then value = store[key] end
		if value == nil then value = options[1] end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "Dropdown"}

		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateDropdown({
				Name = cfg.Name, Desc = afNote(cfg), Options = options,
				CurrentOption = nil, Placeholder = "None",
				Callback = function(opt)
					if opt == nil or opt == value then return end
					value = opt; setStored(key, opt)
					if cfg.Callback then task.spawn(cfg.Callback, opt) end
					subs.Fire(opt)
				end,
			})
			h._af = af
			if value ~= nil then pcall(function() af:Set(value, true) end) end
			if h._applyVis then h._applyVis() end
		end)

		h.Set = function(_, v, fire)
			if v == nil or v == value then return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end) end
			setStored(key, v)
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, v) end
			subs.Fire(v)
		end
		function h.Get() return value end
		function h.GetValue() return value end
		function h.Subscribe(_, fn) return subs.Connect(fn) end
		function h.SetOptions(_, opts, default, fire)
			options = opts or {}
			local nv = default
			if nv == nil or not table.find(options, nv) then nv = table.find(options, value) and value or options[1] end
			value = nil
			h:Set(nv, fire == true)
			if value == nil then value = nv end
		end
		register(self, cfg, h, "Dropdown")
		if cfg.Callback then table.insert(fireSelectionsAtFinalize, function() cfg.Callback(value) end) end
		return h
	end)

	Section.CreateMultiDropdown = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = pathKey(self, cfg.Name)
		local options = cfg.Options or {}
		local selected = {}
		if type(cfg.Default) == "table" then
			for k, v in pairs(cfg.Default) do
				if v == true and type(k) == "string" then selected[k] = true elseif type(v) == "string" then selected[v] = true end
			end
		end
		local restored = false
		if type(store[key]) == "table" then
			selected = {}
			for k, v in pairs(store[key]) do if v == true then selected[k] = true end end
			restored = next(selected) ~= nil
		end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "MultiDropdown"}
		local function copy() local c = {}; for k in pairs(selected) do c[k] = true end; return c end
		local function asList(t) local l = {}; for k in pairs(t or {}) do l[#l + 1] = k end; return l end

		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateDropdown({
				Name = cfg.Name, Desc = afNote(cfg), Options = options,
				MultipleOptions = true, CurrentOption = {},
				Placeholder = "All",
				Callback = function(list)
					selected = {}
					if type(list) == "table" then for _, o in ipairs(list) do selected[o] = true end end
					setStored(key, copy())
					if cfg.Callback then task.spawn(cfg.Callback, copy()) end
					subs.Fire(copy())
				end,
			})
			h._af = af
			local init = asList(selected)
			if #init > 0 then pcall(function() af:Set(init, true) end) end
			if h._applyVis then h._applyVis() end
		end)

		function h.Get() return copy() end
		function h.GetValue() return copy() end
		function h.Subscribe(_, fn) return subs.Connect(fn) end
		h.Set = function(_, v, fire)
			selected = {}
			if type(v) == "table" then
				for k, x in pairs(v) do
					if x == true and type(k) == "string" then selected[k] = true elseif type(x) == "string" then selected[x] = true end
				end
			end
			if h._af then pcall(function() h._af:Set(asList(selected), true) end) end
			setStored(key, copy())
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, copy()) end
			subs.Fire(copy())
		end
		function h.SetOptions(_, opts) options = opts or {} end
		register(self, cfg, h, "MultiDropdown")
		if cfg.Callback and (restored or next(selected) ~= nil) then table.insert(fireSelectionsAtFinalize, function() cfg.Callback(copy()) end) end
		return h
	end)

	Section.CreateInput = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = pathKey(self, cfg.Name)
		local value = cfg.Default and tostring(cfg.Default) or ""
		if type(store[key]) == "string" then value = store[key] end
		local h = {Name = cfg.Name, Kind = "Input"}

		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateInput({
				Name = cfg.Name, Desc = afNote(cfg),
				PlaceholderText = cfg.Placeholder or "",
				CurrentValue = "",
				MaxLength = cfg.MaxLength,
				Callback = function(t) value = tostring(t or ""); setStored(key, value) end,
			})
			h._af = af
			pcall(function() af:Set(value, true) end)
			if h._applyVis then h._applyVis() end
		end)

		function h.Get() return value end
		function h.GetValue() return value end
		h.Set = function(_, v, fire)
			value = tostring(v or "")
			if h._af then pcall(function() h._af:Set(value, true) end) end
			setStored(key, value)
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, value) end
		end
		register(self, cfg, h, "Input")
		return h
	end)

	Section.CreateColorPicker = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = pathKey(self, cfg.Name)
		local value = typeof(cfg.Default) == "Color3" and cfg.Default or Color3.new(1, 1, 1)
		local restored = false
		if type(store[key]) == "string" then
			local ok, c = pcall(Color3.fromHex, store[key])
			if ok then value, restored = c, true end
		end
		local h = {Name = cfg.Name, Kind = "ColorPicker"}

		queueAf(self, function()
			if not self.afTab then return end
			local af = self.afTab:CreateColorPicker({
				Name = cfg.Name, Desc = afNote(cfg), Color = value,
				Callback = function(c)
					if typeof(c) ~= "Color3" or c == value then return end
					value = c
					setStored(key, c:ToHex())
					if cfg.Callback then task.spawn(cfg.Callback, c) end
				end,
			})
			h._af = af
			if h._applyVis then h._applyVis() end
		end)

		h.Set = function(_, c, fire)
			if type(c) == "string" then
				local ok, parsed = pcall(Color3.fromHex, c)
				c = ok and parsed or nil
			end
			if typeof(c) ~= "Color3" then return end
			value = c
			if h._af then pcall(function() h._af:Set(c, true) end) end
			setStored(key, c:ToHex())
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, c) end
		end
		h.Get = function() return value end
		h.GetValue = h.Get
		register(self, cfg, h, "ColorPicker")
		if cfg.Callback and restored then table.insert(fireSelectionsAtFinalize, function() cfg.Callback(value) end) end
		return h
	end)

	local FORCE_SECTIONS_OPEN = true
	local sectionStartsOpen = CTN_NO_VIRTUALIZE(function(cfg)
		if FORCE_SECTIONS_OPEN then return true end
		return cfg.Expanded ~= false
	end)
	Section._afSetOpen = CTN_NO_VIRTUALIZE(function(self, open)
		self._afOpen = open ~= false
		for _, el in ipairs(self._afElements or {}) do
			if el._setSectionOpen then el._setSectionOpen(self._afOpen) end
		end
		if self._afHeading then
			local mark = self._afOpen and "v  " or ">  "
			pcall(function() self._afHeading:Set(mark .. tostring(self.name)) end)
		end
	end)
	Section._afBuild = CTN_NO_VIRTUALIZE(function(self, onStep)
		if self._afBuilt then return end
		self._afBuilt = true
		local af
		pcall(function() af = self.afTab:CreateSection(tostring(self.name)) end)
		self._afHeading = af
		if af and af._frame then
			pcall(function()
				local btn = Instance.new("TextButton", af._frame)
				btn.Size = UDim2.new(1, 0, 1, 0); btn.Position = UDim2.new(0, 0, 0, 0)
				btn.BackgroundTransparency = 1; btn.Text = ""; btn.AutoButtonColor = false
				btn.ZIndex = 5
				btn.MouseButton1Click:Connect(function() self:_afSetOpen(not self._afOpen) end)
			end)
		end
		local queue = self._afQueue
		self._afQueue = nil
		for _, fn in ipairs(queue or {}) do
			pcall(fn)
			if onStep then onStep() end
		end
		self:_afSetOpen(self._afOpen)
	end)
	local Tab = {}
	Tab.__index = Tab
	Tab.CreateSection = CTN_NO_VIRTUALIZE(function(self, cfg)
		local target = self
		local sec = setmetatable({
			name = cfg.Name, tab = target, window = target.window,
			mode = "airflow", afTab = target.afTab, count = 0,
		}, Section)
		sec._afQueue = {}
		sec._afElements = {}
		sec._afOpen = sectionStartsOpen(cfg)
		table.insert(airflowSections, sec)
		if lib._finalized then sec:_afBuild() end
		return sec
	end)
	for _, name in ipairs({"CreateToggle", "CreateButton", "CreateText", "CreateLabel", "CreateSlider", "CreateDropdown", "CreateMultiDropdown", "CreateInput"}) do
		Tab[name] = function(self, cfg)
			self._default = self._default or self:CreateSection({Name = "General", Expanded = true})
			return self._default[name](self._default, cfg)
		end
	end

	local newToolWindowImpl = CTN_NO_VIRTUALIZE(function(cfg)
		if not lib.stealPanelCtx then return nil end
		local m = lib.LoadUI("StealPanel", lib.stealPanelCtx)
		if m and m.newToolWindow then return m.newToolWindow(cfg) end
		return nil
	end)
	lib.NewToolWindow = newToolWindowImpl

	local makeMainWindow = CTN_NO_VIRTUALIZE(function(cfg)
		local w = tonumber(cfg.w) or 640
		local h = tonumber(cfg.h) or 480
		local afWin
		if Airflow then
			local ok, res = pcall(function()
				return Airflow:CreateWindow({
					Name = HUB_NAME,
					LoadingSubtitle = "discord.gg/Linkhive",
					Icon = AIRFLOW_ICON,
					Theme = "Linkhive",
					ToggleUIKeybind = "G",
					Size = UDim2.fromOffset(w, h),
					MinSize = Vector2.new(360, 320),
					OpenButton = { Title = "Linkhive Hub", Icon = AIRFLOW_ICON },
					Loading = {
						Enabled = true, Title = "Linkhive Hub", Text = "Starting",
						Steps = {"Preparing interface", "Loading icons", "Loading modules", "Almost there"},
						Duration = 1.2,
					},
					ConfigurationSaving = { Enabled = false },
					Parent = guiParent(),
				})
			end)
			if ok then afWin = res end
		end

		if afWin then
			local loaderGui = type(getgenv) == "function" and getgenv().LinkhiveLoaderGui
			if loaderGui then
				getgenv().LinkhiveLoaderGui = nil
				pcall(loaderGui.Destroy, loaderGui)
			end

			pcall(function()
				local ICON_WHITE = Color3.fromRGB(255, 255, 255)
				local function isLinkhiveIcon(inst)
					return inst:IsA("ImageLabel")
						and type(inst.Image) == "string"
						and inst.Image:find(AIRFLOW_ICON_ID, 1, true) ~= nil
				end
				local function untint(inst)
					if isLinkhiveIcon(inst) and inst.ImageColor3 ~= ICON_WHITE then
						inst.ImageColor3 = ICON_WHITE
					end
				end
				local function watch(inst)
					if not isLinkhiveIcon(inst) then return end
					pcall(function() inst:SetAttribute("AirflowNoTheme", true) end)
					untint(inst)
					pcall(function()
						inst:GetPropertyChangedSignal("ImageColor3"):Connect(function() untint(inst) end)
					end)
				end
				local function sweep(slice)
					if afWin._logo then watch(afWin._logo) end
					local winGui = afWin.Gui or guiParent():FindFirstChild(HUB_NAME)
					if winGui then
						pcall(function() winGui.DisplayOrder = 100 end)
						local sliceStart = os.clock()
						for i, d in ipairs(winGui:GetDescendants()) do
							watch(d)
							if slice and i % 256 == 0 and os.clock() - sliceStart > 0.003 then
								task.wait()
								sliceStart = os.clock()
							end
						end
						if not afWin._iconHooked then
							afWin._iconHooked = true
							winGui.DescendantAdded:Connect(function(d) pcall(watch, d) end)
						end
					end
				end
				sweep()
				for _, d in ipairs({0.4, 1.5, 3.0}) do
					task.delay(d, function() pcall(sweep, true) end)
				end
			end)

			local function fastSelectTab(winSelf, targetTab)
				if type(targetTab) == "string" then
					for _, t in ipairs(winSelf.Tabs or {}) do
						if t.Name == targetTab then targetTab = t; break end
					end
				end
				if type(targetTab) ~= "table" or winSelf.CurrentTab == targetTab then return end
				local prevTab = winSelf.CurrentTab
				winSelf.CurrentTab = targetTab
				local theme = winSelf.Theme or (Airflow and Airflow.Theme) or {}
				local mutedColor = theme.Muted or Color3.fromHex("#7A5F00")
				local textColor = theme.Text or Color3.fromHex("#2B1F00")
				local accentColor = theme.Accent or Color3.fromHex("#5C4200")

				if prevTab then
					if prevTab._button then
						pcall(function()
							TweenService:Create(prevTab._button, TweenInfo.new(0.15), {BackgroundTransparency = 1}):Play()
						end)
					end
					if prevTab._stroke then
						pcall(function()
							TweenService:Create(prevTab._stroke, TweenInfo.new(0.15), {Transparency = 1}):Play()
						end)
					end
					if prevTab._label then
						pcall(function()
							TweenService:Create(prevTab._label, TweenInfo.new(0.15), {TextColor3 = mutedColor}):Play()
						end)
					end
					if prevTab._icon then
						pcall(function()
							TweenService:Create(prevTab._icon, TweenInfo.new(0.15), {ImageColor3 = mutedColor}):Play()
						end)
					end
					if prevTab._page then
						prevTab._page.Visible = false
					end
				end

				if targetTab._button then
					pcall(function()
						TweenService:Create(targetTab._button, TweenInfo.new(0.15), {BackgroundTransparency = 0}):Play()
					end)
				end
				if targetTab._stroke then
					pcall(function()
						TweenService:Create(targetTab._stroke, TweenInfo.new(0.15), {Transparency = 0}):Play()
					end)
				end
				if targetTab._label then
					pcall(function()
						TweenService:Create(targetTab._label, TweenInfo.new(0.15), {TextColor3 = textColor}):Play()
					end)
				end
				if targetTab._icon then
					pcall(function()
						TweenService:Create(targetTab._icon, TweenInfo.new(0.15), {ImageColor3 = accentColor}):Play()
					end)
				end

				pcall(function() winSelf:_placeIndicator(targetTab) end)
				pcall(function() winSelf:_revealCards(targetTab) end)

				local newPage = targetTab._page
				if newPage then
					if winSelf.Content and newPage.Parent ~= winSelf.Content then
						newPage.Parent = winSelf.Content
					end
					newPage.Position = UDim2.fromOffset(0, 0)
					newPage.Visible = true
				end
			end

			afWin.SelectTab = fastSelectTab
			local meta = getmetatable(afWin)
			if meta and meta ~= afWin then
				meta.SelectTab = fastSelectTab
			end

			local function fastToggle(winSelf, on)
				if not winSelf._introDone then return end
				if on == nil then on = not winSelf.Open end
				if on == winSelf.Open then return end
				winSelf.Open = on

				local root = winSelf.Root
				local shadow = winSelf.Shadow
				if not root then return end

				if winSelf._toggleTweens then
					for _, tw in ipairs(winSelf._toggleTweens) do pcall(tw.Cancel, tw) end
				end
				local tweens = {}
				winSelf._toggleTweens = tweens
				local SLIDE = 36

				if on then
					local home = winSelf._homePos or root.Position
					winSelf._homePos = home
					root.Position = UDim2.new(home.X.Scale, home.X.Offset + SLIDE, home.Y.Scale, home.Y.Offset)
					root.Visible = true
					local openTween = TweenService:Create(root, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = home})
					table.insert(tweens, openTween)
					pcall(openTween.Play, openTween)
					if shadow then
						shadow.ImageTransparency = 1
						local shadowTween = TweenService:Create(shadow, TweenInfo.new(0.32), {ImageTransparency = 0.6})
						table.insert(tweens, shadowTween)
						pcall(shadowTween.Play, shadowTween)
					end
				else
					local home = root.Position
					winSelf._homePos = home
					local closeTween = TweenService:Create(root, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
						Position = UDim2.new(home.X.Scale, home.X.Offset + SLIDE, home.Y.Scale, home.Y.Offset),
					})
					table.insert(tweens, closeTween)
					pcall(closeTween.Play, closeTween)
					if shadow then
						local shadowTween = TweenService:Create(shadow, TweenInfo.new(0.18), {ImageTransparency = 1})
						table.insert(tweens, shadowTween)
						pcall(shadowTween.Play, shadowTween)
					end
					task.delay(0.24, function()
						if not winSelf.Open and root then
							root.Visible = false
							if winSelf._homePos then root.Position = winSelf._homePos end
						end
					end)
				end
			end

			afWin.Toggle = fastToggle
			if meta and meta ~= afWin then
				meta.Toggle = fastToggle
			end
		end

		local main = {name = cfg.name or "main", isMain = true, tabs = {}, order = {}, current = nil, af = afWin}
		main.AddTab = function(_, name, hidden, display)
			local label_ = tostring(display or name)
			local afTab
			if afWin then
				local ok, res = pcall(function() return afWin:CreateTab({ Name = label_ }) end)
				if ok then
					afTab = res
				else
					warn("[Linkhive] Airflow could not create the '" .. label_ .. "' tab: " .. tostring(res))
				end
				if afTab == nil then
					warn("[Linkhive] the '" .. label_ .. "' tab has no Airflow handle and will not be shown.")
				end
			end
			local tab = setmetatable({name = name, mode = "airflow", afTab = afTab, window = main}, Tab)
			main.tabs[name] = tab
			table.insert(main.order, name)
			return tab
		end
		function main.Select(_, name)
			if not main.tabs[name] then return end
			main.current = name
			if afWin then pcall(function() afWin:SelectTab(name) end) end
		end
		function main.SetOpen(_, on)
			if afWin then pcall(function() afWin:Toggle(on == true) end) end
		end
		function main.IsOpen()
			return afWin ~= nil and afWin.Open == true
		end
		main.content = gui
		return main
	end)

	local Win = {}
	Win.__index = Win
	Win.GetDefaultTab = CTN_NO_VIRTUALIZE(function(self) return self.defaultTab end)
	Win.CreateTab = CTN_NO_VIRTUALIZE(function(self, cfg) return self.main:AddTab(cfg.Name) end)
	Win.CreateState = CTN_NO_VIRTUALIZE(function(self, cfg)
		local key = "State>" .. tostring(cfg.Name)
		local value = cfg.Default == true
		if store[key] ~= nil then value = store[key] == true end
		local subs = newSignalList()
		local st = {Name = cfg.Name}
		function st.Get() return value end
		st.Set = function(_, v)
			v = v == true
			if v == value then return end
			value = v; setStored(key, v); subs.Fire(v)
		end
		function st.Subscribe(_, fn) return subs.Connect(fn) end
		lib.states[cfg.Name] = st
		return st
	end)
	Win.GetState = CTN_NO_VIRTUALIZE(function(self, name) return lib.states[name] end)
	Win.CreateExclusiveGroup = CTN_NO_VIRTUALIZE(function(self, cfg) return {members = {}, max = cfg.MaxActive or 1, Name = cfg.Name} end)

	lib.CreateWindow = CTN_NO_VIRTUALIZE(function(self, cfg)
		local main = makeMainWindow({name = "main", w = 640, h = 480})
		lib.mainWindow = main
		do
			local af = main and main.af
			local stroke = af and af.BodyStroke
			if typeof(stroke) == "Instance" and stroke:IsA("UIStroke") and not stroke:FindFirstChildOfClass("UIGradient") then
				local gradient = Instance.new("UIGradient")
				gradient.Color = lib.YslemOutline
				gradient.Parent = stroke
				stroke.Color = Color3.new(1, 1, 1)
				stroke.Thickness = math.max(stroke.Thickness, 2)
				lib.YslemSpin(gradient, function() return af.Open == true end, function() return stroke.Parent == nil end)
			end
		end
		pcall(lib.YslemTexts)
		lib.eventsWindow = main
		lib.newWindow = nil
		lib._finalized = false
		table.clear(airflowSections)
		local w = setmetatable({main = main, events = main}, Win)
		table.clear(lib.tabHandles)
		for _, earlyName in ipairs(lib.earlyTabs) do
			local earlyTab = main:AddTab(earlyName, false, earlyName)
			lib.tabHandles[earlyName] = earlyTab
			if earlyName == "Home" then lib.homeTab = earlyTab end
		end
		w.defaultTab = main:AddTab(cfg.DefaultTab or "Main")
		lib.eventsTab = main:AddTab("Events", false, "Events")
		return w
	end)

	local importConfig = CTN_NO_VIRTUALIZE(function(text)
		text = (tostring(text or ""):gsub("^%s+", ""))
		text = (text:gsub("%s+$", ""))
		local body = text:match("^LHCFG1:(.+)$") or text:match("^SHCFG1:(.+)$") or text
		local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
		if not ok or type(data) ~= "table" then return nil, "That is not a valid config" end
		migrateKeys(data)
		local n = 0
		for key, v in pairs(data) do
			if type(key) == "string" and key ~= "GuideSeen" and key ~= "Dock>Locked" and key ~= "Theme" then
				local tv = type(v)
				if tv == "boolean" or tv == "number" or tv == "string" or tv == "table" then
					local h = lib.handles[key]
					if h and h.NoRestore then
					elseif h and type(h.Set) == "function" then
						if pcall(h.Set, h, v, true) then n = n + 1 end
					elseif key:sub(1, 6) == "State>" then
						local st = lib.states[key:sub(7)]
						if st then pcall(st.Set, st, v); n = n + 1 end
					else
						store[key] = v; n = n + 1
					end
				end
			end
		end
		saveSoon()
		return n
	end)

	local buildConfigTab = CTN_NO_VIRTUALIZE(function()
		local main = lib.mainWindow
		if not main then return end
		local tab = main:AddTab("Config", false, "Config")
		local sec = tab:CreateSection({Name = "Share config", Expanded = true})
		sec:CreateText({Name = "How it works", Text = "Press Copy and send the text to a friend. They paste it in the box and press Import: every setting is applied at once."})
		local status
		local function say(t) if status then status:Set(t) end end
		sec:CreateButton({Name = "Copy my config", ButtonText = "Copy", ConfirmText = "Copied", Callback = function()
			local out = {}
			for k, v in pairs(store) do
				if k ~= "GuideSeen" and k ~= "Dock>Locked" then out[k] = v end
			end
			local ok, json = pcall(function() return HttpService:JSONEncode(out) end)
			if not ok then say("Could not read the config"); return end
			local text = "LHCFG1:" .. json
			local copied = pcall(function() setclipboard(text) end)
			say(copied and ("Copied " .. #text .. " characters") or "Clipboard is not available on this executor")
		end})
		local paste = sec:CreateInput({Name = "Pasted config", Placeholder = "Paste a shared config here", Default = ""})
		sec:CreateButton({Name = "Import pasted config", ButtonText = "Import", ConfirmText = "Done", Callback = function()
			local n, err = importConfig(paste:Get())
			if n then say("Imported " .. n .. " settings"); paste:Set("", false) else say(err) end
		end})
		status = sec:CreateText({Name = "Status", Text = "Ready"})

		local csec = tab:CreateSection({Name = "Saved configs", Expanded = true})
		local cname = csec:CreateInput({Name = "Config Name", Placeholder = "Name of the config", Default = ""})
		local clistText, cstatus
		local function csay(t) if cstatus then cstatus:Set(t) end end
		local function cclean(n) return ((tostring(n or ""):gsub("[^%w _%-]", ""):gsub("^%s+", ""):gsub("%s+$", ""))):sub(1, 40) end
		local function cpath(n) return CONFIG_DIR .. "/" .. n .. ".json" end
		local function cnames()
			local names = {}
			pcall(function()
				if type(listfiles) == "function" and type(isfolder) == "function" and isfolder(CONFIG_DIR) then
					for _, f in ipairs(listfiles(CONFIG_DIR)) do
						local n = tostring(f):match("([^/\\]+)%.json$")
						if n then names[#names + 1] = n end
					end
				end
			end)
			table.sort(names)
			return names
		end
		local function crefresh()
			if clistText then
				local names = cnames()
				clistText:Set(#names > 0 and table.concat(names, ", ") or "none yet")
			end
		end
		csec:CreateButton({Name = "Save Config", ButtonText = "Save", ConfirmText = "Saved", Callback = function()
			local n = cclean(cname:Get())
			if n == "" then csay("Type a name first") return end
			csay(saveNamed(n) and ("Saved " .. n) or "Could not write the file on this executor")
			crefresh()
		end})
		csec:CreateButton({Name = "Load Config", ButtonText = "Load", ConfirmText = "Loaded", Callback = function()
			local n = cclean(cname:Get())
			local ok, text = pcall(function() return readfile(cpath(n)) end)
			if n == "" or not ok then csay("No saved config with that name") return end
			local count, err = importConfig(text)
			csay(count and ("Loaded " .. n .. ": " .. count .. " settings") or err)
		end})
		csec:CreateButton({Name = "Delete Config", ButtonText = "Delete", ConfirmText = "Deleted", Callback = function()
			local n = cclean(cname:Get())
			local ok = n ~= "" and pcall(function() delfile(cpath(n)) end)
			csay(ok and ("Deleted " .. n) or "No saved config with that name")
			crefresh()
		end})
		csec:CreateToggle({Name = "Auto Load Config", Default = false, Note = "Loads the config named above every time the script starts", Callback = function(on)
			pcall(function()
				if on == true then
					local n = cclean(cname:Get())
					if n ~= "" then writefile(STARTUP_FILE, n) end
				elseif isfile(STARTUP_FILE) then
					delfile(STARTUP_FILE)
				end
			end)
		end})
		csec:CreateToggle({Name = "Auto Save Config", Default = false, Note = "Saves every setting change into the config named above", Callback = function(on)
			autoSave.Name = on == true and function() return cclean(cname:Get()) end or nil
			if on ~= true then return end
			if cclean(cname:Get()) == "" then csay("Type a config name to auto save into") return end
			saveSoon()
			task.delay(0.8, crefresh)
		end})
		clistText = csec:CreateText({Name = "Saved Configs", Text = "none yet"})
		cstatus = csec:CreateText({Name = "Config Status", Text = "Ready"})
		crefresh()

		local msec = tab:CreateSection({Name = "Maintenance", Expanded = true})
		msec:CreateButton({Name = "Turn Off All Toggles", ButtonText = "Turn Off", ConfirmText = "Done", Note = "Switches off every enabled toggle of the feature tabs", Callback = function()
			local skip = {Config = true, Webhook = true, Server = true, Misc = true, Home = true}
			local count = 0
			for key, h in pairs(lib.handles) do
				if type(h) == "table" and h.Kind == "Toggle" and type(h.Get) == "function" and h:Get() == true and not skip[tostring(key):match("^([^>]+)>")] then
					if pcall(h.Set, h, false) then count = count + 1 end
				end
			end
			csay("Switched off " .. count .. " toggle(s)")
		end})
		msec:CreateButton({Name = "Reset To Defaults", ButtonText = "Reset", ConfirmText = "Reset", Note = "Forgets every saved setting; run the script again to see the defaults", Callback = function()
			for k in pairs(store) do
				if k ~= "GuideSeen" then store[k] = nil end
			end
			pcall(function() if writefile then writefile(CONFIG_FILE, HttpService:JSONEncode(store)) end end)
			csay("Settings forgotten, run the script again")
		end})
	end)

	local revealTabs = CTN_NO_VIRTUALIZE(function()
		local win = lib.mainWindow
		local afWin = win and win.af
		if not afWin then return end
		local afTabs = afWin.Tabs
		if type(afTabs) == "table" then
			for _, afTab in ipairs(afTabs) do
				local button = afTab and afTab._button
				if button then pcall(function() button.Visible = true end) end
			end
		end
		pcall(function()
			local list = afWin.TabList
			if list and list.ScrollBarThickness == 0 then
				list.ScrollBarThickness = 4
			end
		end)
	end)

	lib.Finalize = CTN_NO_VIRTUALIZE(function(self, cfg)
		local main = lib.mainWindow
		buildConfigTab()
		for _, lateTab in ipairs(lib.pendingTabs) do
			local late = lib.tabHandles[lateTab.name] or main:AddTab(lateTab.name, false, lateTab.name)
			lib.tabHandles[lateTab.name] = late
			if lateTab.build then pcall(lateTab.build, late) end
		end
		local initialTab = cfg and cfg.MainTab
		local initialTabName = (initialTab and initialTab.name) or (main and main.order and main.order[1])

		if main then
			main:Select(initialTabName)
			main:SetOpen(store["Misc>Interface>Open On Launch"] ~= false)
		end
		revealTabs()

		local primarySections = {}
		local remainingSections = {}

		for _, sec in ipairs(airflowSections) do
			if sec.tab and sec.tab.name == initialTabName then
				table.insert(primarySections, sec)
			else
				table.insert(remainingSections, sec)
			end
		end

		local function stepYield()
			uiBuildYield()
		end

		for _, sec in ipairs(primarySections) do
			pcall(function() sec:_afBuild(stepYield) end)
		end

		task.spawn(function()
			for _, sec in ipairs(remainingSections) do
				pcall(function() sec:_afBuild(stepYield) end)
			end
			lib._finalized = true
		end)

		task.delay(2.5, function() pcall(lib.YslemTexts) end)
		task.delay(7, function() pcall(lib.YslemTexts) end)
		for _, d in ipairs({0.5, 1.5, 3.0}) do
			task.delay(d, function() pcall(revealTabs) end)
		end
		task.delay(3, function() lib.ParticlesOn = true end)
		for _, fn in ipairs(fireSelectionsAtFinalize) do pcall(fn) end
		table.clear(fireSelectionsAtFinalize)
		task.defer(function()
			for _, fn in ipairs(fireTogglesAtFinalize) do task.spawn(pcall, fn) end
			table.clear(fireTogglesAtFinalize)
		end)
	end)

	lib.CreateWindow = lib.CreateWindow
end
local LinkhiveLib = lib

local fn, v, linkhiveWindow, defaultTab, Players, RunService, ReplicatedStorage, CoreGui, UserInputService, localPlayer
local networking, safeRequire, tbl, uiParent, generateRandomId, addCleanup, legacySliders, createValueSlider, fixNoneLabel, scheduler
local saeApi, mutationLabel, stealPriorityOptions, stealPriority, autoStealToggle, espSection, espModule, color, sequence, palettes

local zeroPartVelocity = CTN_NO_VIRTUALIZE(function(part)
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
end)

local drivePartVelocity = CTN_NO_VIRTUALIZE(function(part, velocity)
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = Vector3.zero
end)

local placePart = CTN_NO_VIRTUALIZE(function(part, cFrame)
	part.CFrame = cFrame
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
end)

local setPartVelocityXZ = CTN_NO_VIRTUALIZE(function(part, vx, vz)
	part.AssemblyLinearVelocity = Vector3.new(vx, part.AssemblyLinearVelocity.Y, vz)
end)

local standHumanoid = CTN_NO_VIRTUALIZE(function(humanoid)
	humanoid.PlatformStand = false
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Physics or state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end)

local jumpHumanoid = CTN_NO_VIRTUALIZE(function(humanoid)
	humanoid.Jump = true
end)

local moveHumanoidTo = CTN_NO_VIRTUALIZE(function(humanoid, position)
	humanoid:MoveTo(position)
end)

local runHumanoid = CTN_NO_VIRTUALIZE(function(humanoid, part, vx, vz, direction)
	part.AssemblyLinearVelocity = Vector3.new(vx, part.AssemblyLinearVelocity.Y, vz)
	if humanoid and direction then
		humanoid:Move(direction, false)
	end
end)

local setPromptHold = CTN_NO_VIRTUALIZE(function(prompt)
	prompt.HoldDuration = 0
end)

local pivotPosition = CTN_NO_VIRTUALIZE(function(instance)
	return instance:GetPivot().Position
end)

local hopHumanoid = CTN_NO_VIRTUALIZE(function(part, humanoid)
	if humanoid then
		humanoid.PlatformStand = false
		humanoid.Jump = true
	end
	part.AssemblyLinearVelocity = Vector3.new(0, 45, 0)
end)

do
	local CollectionService, ProximityPromptService, autoFavoriteSection, healState, minRarityOptions, rarityNumberByName

	do
		fn = CTN_NO_VIRTUALIZE(function(debugMessage)
			local genv = typeof(getgenv) == "function" and getgenv() or _G

			if type(genv.LinkhiveDebugPrint) == "function" then
				pcall(genv.LinkhiveDebugPrint, debugMessage)
			end
		end)

		v = LinkhiveLib

		v.ManualQuickDefaults = {
			PinnedFeatures = { "Player > Movement > Speed Boost", "Player > Movement > Boost Speed" },
			Keybinds = { ["Player > Movement > Speed Boost"] = "Q" },
			PinGroups = {},
			LeftCenterHidden = true,
		}

		linkhiveWindow = v:CreateWindow({ Name = "Linkhive", DefaultTab = "Farm" })
		defaultTab = linkhiveWindow:GetDefaultTab()
		Players = game:GetService("Players")
		RunService = game:GetService("RunService")
		ReplicatedStorage = game:GetService("ReplicatedStorage")
		CoreGui = game:GetService("CoreGui")
		UserInputService = game:GetService("UserInputService")
		CollectionService = game:GetService("CollectionService")
		game:GetService("LocalizationService")
		ProximityPromptService = game:GetService("ProximityPromptService")
		localPlayer = Players.LocalPlayer
		networking = (function()
			local real = ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networking")
			local function find(name)
				local r = real:FindFirstChild(name)
				if r then return r end
				if type(name) == "string" and name:find("aide", 1, true) then
					local fam = name:match("^(%a+/[%w_]+/)")
					if fam then
						for _, c in ipairs(real:GetChildren()) do
							if c.Name:sub(1, #fam) == fam and c.Name:find("Finish", 1, true) then return c end
						end
					end
				end
				return nil
			end
			return setmetatable({}, {__index = function(_, k)
				if k == "FindFirstChild" then return function(_, n) return find(n) end end
				if k == "WaitForChild" then return function(_, n, t) return find(n) or real:WaitForChild(n, t) end end
				local v = real[k]
				if type(v) == "function" then return function(_, ...) return v(real, ...) end end
				return v
			end})
		end)()

		safeRequire = CTN_NO_VIRTUALIZE(function(moduleGetter)
			local ok, result = pcall(function()
				return require(moduleGetter())
			end)

			return ok and result or nil
		end)

		tbl = {
			EggState = safeRequire(function()
				return ReplicatedStorage.Client.EggState
			end),
			AreaEggSlotIdentity = safeRequire(function()
				return ReplicatedStorage.Shared.Util.AreaEggSlotIdentity
			end),
			AreaEggs = safeRequire(function()
				return ReplicatedStorage.Shared.Types.AreaEggs
			end),
			ToolGameplayGuard = safeRequire(function()
				return ReplicatedStorage.Client.ToolGameplayGuard
			end),
			Assets = safeRequire(function()
				return ReplicatedStorage.Data.Assets
			end),
			Guards = safeRequire(function()
				return ReplicatedStorage.Data.Guards
			end),
			EggRecords = safeRequire(function()
				return ReplicatedStorage.Shared.Util.EggRecords
			end),
			Mutations = safeRequire(function()
				return ReplicatedStorage.Shared.Modules.Mutations
			end),
			Save = safeRequire(function()
				return ReplicatedStorage.Shared.Save
			end),
			FuseKernel = safeRequire(function()
				return ReplicatedStorage.Shared.Util.FuseKernel
			end),
			AreaEggCycle = safeRequire(function()
				return ReplicatedStorage.Shared.Util.AreaEggCycle
			end),
			AreaEggResetWall = safeRequire(function()
				return ReplicatedStorage.Client.AreaEggResetWall
			end),
			AreaEggResetCycle = safeRequire(function()
				return ReplicatedStorage.Data.AreaEggResetCycle
			end),
			Gears = safeRequire(function()
				return ReplicatedStorage.Data.Gears
			end),
			Areas = safeRequire(function()
				return ReplicatedStorage.Data.Areas
			end),
			LimitedEgg = safeRequire(function()
				return ReplicatedStorage.Data.LimitedEgg
			end),
			BrainrotEgg = safeRequire(function()
				return ReplicatedStorage.Data.BrainrotEgg
			end),
			MonsterEgg = safeRequire(function()
				return ReplicatedStorage.Data.MonsterEgg
			end),
		}

		local save = tbl.Save

		if type(save) == "table" and (type(save.Get) ~= "function" or type(save.FieldSignal) ~= "function") then
			tbl.Save = setmetatable({
				Get = type(save.Get) == "function" and save.Get or save.Peek,
				FieldSignal = type(save.FieldSignal) == "function" and save.FieldSignal or save.Watch,
			}, { __index = save })
		end

		local getUiParent = CTN_JIT(function()
			if typeof(gethui) == "function" then
				local ok, result = pcall(gethui)
				if ok and typeof(result) == "Instance" then
					return result
				end
			end

			return CoreGui
		end)

		uiParent = getUiParent()

		do
			local rng = Random.new()
			local str = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

			generateRandomId = function()
				local idLength = rng:NextInteger(12, 20)
				local charBuffer = table.create(idLength)

				for i = 1, idLength do
					local charIndex = rng:NextInteger(1, #str)
					charBuffer[i] = string.sub("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", charIndex, charIndex)
				end

				return table.concat(charBuffer)
			end
		end

		do
			local cleanupCallbacks = {}

			addCleanup = CTN_NO_VIRTUALIZE(function(cleanupFn)
				table.insert(cleanupCallbacks, cleanupFn)
			end)

			legacySliders = {}

			createValueSlider = CTN_NO_VIRTUALIZE(function(sliderParent, sliderCfg)
				local n = 1000
				local minExponent = 3
				local maxExponent = 12

				local function roundSig(roundValue)
					if roundValue <= 0 then
						return 0
					end
					local roundUnit = 10 ^ (math.floor(math.log10(roundValue)) - 2)
					return math.floor(roundValue / roundUnit + 0.5) * roundUnit
				end

				local function sliderToValue(sliderPosA)
					local clampedPos = math.clamp(tonumber(sliderPosA) or 0, 0, 1000)
					if clampedPos <= 0 then
						return 0
					end
					return roundSig(10 ^ (minExponent + (maxExponent - minExponent) * clampedPos / n))
				end

				local function valueToSlider(sliderRawValue)
					local sliderNum = tonumber(sliderRawValue) or 0
					if sliderNum <= 0 then
						return 0
					end
					local exponentRange = maxExponent - minExponent
					return math.clamp(math.floor((math.log10(sliderNum) - minExponent) / exponentRange * n * 100 + 0.5) / 100, 0, 1000)
				end

				local function formatNumber(formatValue)
					local str = string.format(formatValue >= 100 and "%.0f" or (formatValue >= 10 and "%.1f" or "%.2f"), formatValue)

					if string.find(str, ".", 1, true) then
						str = string.gsub(string.gsub(str, "0+$", ""), "%.$", "")
					end

					return str
				end

				local function formatRate(rateSliderPos)
					local rateRawValue = sliderToValue(rateSliderPos)
					if rateRawValue <= 0 then
						return "Off"
					end

					if rateRawValue < 1000000 then
						return formatNumber(rateRawValue / 1000) .. " K/s"
					end

					if rateRawValue < 1e9 then
						return formatNumber(rateRawValue / 1000000) .. " M/s"
					end
					return formatNumber(rateRawValue / 1e9) .. " B/s"
				end

				local function formatShort(shortSliderPos)
					local shortRawValue = sliderToValue(shortSliderPos)
					if shortRawValue <= 0 then
						return "0"
					end

					if shortRawValue < 1000000 then
						return formatNumber(shortRawValue / 1000) .. "k"
					end
					return (string.gsub(string.gsub(string.format("%.3f", shortRawValue / 1000000), "0+$", ""), "%.$", ""))
				end

				local suffixMultipliers = { k = 1000, m = 1000000, b = 1e9, t = 1e12 }

				local function parseValue(parseText)
					local parseNormalized = string.gsub(string.lower((string.gsub(tostring(parseText or ""), "[%s,/]", ""))), "s$", "")
					if parseNormalized == "" or parseNormalized == "off" then
						return 0
					end
					local parseNumText, parseSuffix = string.match(parseNormalized, "^([%d%.]+)([kmbt]?)$")
					local num = tonumber(parseNumText)
					if not num then
						return nil
					end
					return valueToSlider(num * (suffixMultipliers[parseSuffix] or 1000000))
				end

				local valueSlider = sliderParent:CreateSlider({
					Name = sliderCfg.Name,
					Note = sliderCfg.Note,
					SubOf = sliderCfg.SubOf,
					Min = 0,
					Max = n,
					Default = valueToSlider(sliderCfg.Default or 0),
					AllowDecimals = true,
					Increment = 0.01,
					ValueFormat = formatRate,
					ValueParse = parseValue,
					Callback = function(onSliderChange)
						if type(sliderCfg.OnRaw) == "function" then
							sliderCfg.OnRaw(sliderToValue(onSliderChange))
						end
					end,
				})

				local value = type(valueSlider) == "table" and rawget(valueSlider, "Instance") or nil

				if typeof(value) == "Instance" then
					for _, descendant in ipairs(value:GetDescendants()) do
						if descendant:IsA("TextBox") then
							local connection = descendant.Focused:Connect(function()
								task.defer(function()
									if descendant:IsFocused() then
										local ok, result = pcall(valueSlider.Get, valueSlider)
										descendant.Text = formatShort(ok and result or 0)
										descendant.CursorPosition = #descendant.Text + 1
										descendant.SelectionStart = 1
									end
								end)
							end)

							addCleanup(function()
								pcall(function()
									connection:Disconnect()
								end)
							end)
						end
					end
				end

				if type(sliderCfg.Legacy) == "string" and type(sliderCfg.SectionName) == "string" then
					table.insert(legacySliders, { Handle = valueSlider, Name = sliderCfg.Name, Legacy = sliderCfg.Legacy, Section = sliderCfg.SectionName, StepOf = valueToSlider })
				end

				return valueSlider
			end)

			local text = "All"

			fixNoneLabel = function(labelHandle)
				if type(labelHandle) ~= "table" then
					return labelHandle
				end
				local value = rawget(labelHandle, "Instance")
				if typeof(value) ~= "Instance" then
					return labelHandle
				end
				local flag = false

				local fixText = CTN_JIT(function(textLabel)
					if flag then
						return
					end

					if textLabel.Text == "None" then
						flag = true
						textLabel.Text = text
						flag = false
					end
				end)

				local handleDescendant = CTN_JIT(function(descendant)
					if not descendant:IsA("TextLabel") or descendant.Name ~= "Value" then
						return
					end
					fixText(descendant)

					local connection = descendant:GetPropertyChangedSignal("Text"):Connect(function()
						fixText(descendant)
					end)

					addCleanup(function()
						pcall(function()
							connection:Disconnect()
						end)
					end)
				end)

				for _, descendant in ipairs(value:GetDescendants()) do
					handleDescendant(descendant)
				end

				local connection = value.DescendantAdded:Connect(handleDescendant)

				addCleanup(function()
					pcall(function()
						connection:Disconnect()
					end)
				end)

				return labelHandle
			end

			local genv = typeof(getgenv) == "function" and getgenv() or _G
			local LinkhiveSaeCleanup = genv.LinkhiveSaeCleanup

			if type(LinkhiveSaeCleanup) == "function" then
				pcall(LinkhiveSaeCleanup)
			end

			genv.LinkhiveSaeCleanup = function()
				for i = #cleanupCallbacks, 1, -1 do
					pcall(cleanupCallbacks[i])
				end

				table.clear(cleanupCallbacks)
			end
		end

		do
			local n = 0
			local scanValues = nil

			scanValues = function(scanValue, scanDepth)
				local depthValue = scanDepth or 0

				if type(scanValue) == "table" then
					if depthValue > 3 then
						return
					end
					local scannedCount = 0

					for k, scanEntryValue in pairs(scanValue) do
						scannedCount += 1

						if not (scannedCount > 20) then
							scanValues(k, depthValue + 1)
							scanValues(scanEntryValue, depthValue + 1)
							continue
						end

						break
					end
				elseif typeof(scanValue) == "Instance" then
					pcall(scanValue.GetFullName, scanValue)
				else
					n += #tostring(scanValue)
				end
			end

			local connections = {}

			local trackConnection = CTN_JIT(function(trackedConnection)
				connections[#connections + 1] = trackedConnection
			end)

			local disconnectAll = CTN_JIT(function()
				for _, trackedConn in ipairs(connections) do
					pcall(function()
						trackedConn:Disconnect()
					end)
				end

				table.clear(connections)
			end)

			local LinkhiveToolKeeper = CTN_JIT(function()
				disconnectAll()

				for _, remoteName in ipairs({
					"RE/GearSatchel/Lost",
					"RE/GearSatchel/Gained",
					"RE/RigSync/ProbeSatchel",
					"RE/RigSync/SeedSatchel",
					"RE/RigSync/CorrectionBegan",
					"RE/RigSync/Refresh",
					"RE/ToolTrigger/Trigger",
					"RE/BatSwing/Trigger",
				}) do
					local remoteInst = networking:FindFirstChild(remoteName)

					if remoteInst and remoteInst:IsA("RemoteEvent") then
						trackConnection(remoteInst.OnClientEvent:Connect(function(...)
							scanValues({ ... })
						end))
					end
				end

				local function watchBackpack(backpack)
					if not backpack then
						return
					end

					trackConnection(backpack.ChildRemoved:Connect(function(child)
						if child:IsA("Tool") then
							scanValues({ child.Name, child.Parent })
						end
					end))

					trackConnection(backpack.ChildAdded:Connect(function(child)
						if child:IsA("Tool") then
							scanValues({ child.Name })
						end
					end))
				end

				watchBackpack(localPlayer:FindFirstChildOfClass("Backpack"))

				trackConnection(localPlayer.ChildAdded:Connect(function(child)
					if child:IsA("Backpack") then
						watchBackpack(child)
					end
				end))

				task.spawn(function()
					pcall(function()
						local saveSnapshot = tbl.Save.Get()
						scanValues({ saveSnapshot.GearInventory, saveSnapshot.Inventory }, 2)
					end)
				end)
			end)
			local toolEnv = typeof(getgenv) == "function" and getgenv() or _G
			toolEnv.LinkhiveToolKeeper = LinkhiveToolKeeper
			task.defer(LinkhiveToolKeeper)
			addCleanup(disconnectAll)
		end

		do
			local n = 0.35
			local idleSeconds = 5
			local taskList = {}
			local flag = true

			scheduler = {
				Add = function(runCallback, minGap)
					minGap = minGap or n
					local taskRecord = { Run = runCallback, Gap = minGap, MinGap = minGap, Idle = idleSeconds, Repeat = false, Hold = 0 }
					table.insert(taskList, taskRecord)
					return taskRecord
				end,
				Wake = CTN_NO_VIRTUALIZE(function()
					flag = true
				end),
				Backoff = function(backoffTask, holdSeconds)
					if backoffTask then
						backoffTask.Hold = tonumber(holdSeconds) or 6
					end
				end,
			}

			local runSchedulerBeat = CTN_NO_VIRTUALIZE(function(deltaTime)
				local wasWoken = flag
				flag = false
				local beatStart = os.clock()
				local ran = 0

				for _, loopTask in ipairs(taskList) do
					loopTask.Gap = loopTask.Gap + deltaTime
					loopTask.Idle = loopTask.Idle + deltaTime

					if loopTask.Hold > 0 then
						loopTask.Hold = loopTask.Hold - deltaTime
					elseif loopTask.Gap >= loopTask.MinGap and (wasWoken or loopTask.Pending or loopTask.Repeat or loopTask.Idle >= idleSeconds) then
						if ran > 0 and os.clock() - beatStart > 0.004 then
							loopTask.Pending = true
						else
							ran += 1
							loopTask.Pending = false
							loopTask.Gap = 0
							loopTask.Idle = 0
							local ok, result = pcall(loopTask.Run, loopTask)
							loopTask.Repeat = ok and result == true
						end
					end
				end
			end)

			local connection = RunService.Heartbeat:Connect(runSchedulerBeat)

			addCleanup(function()
				connection:Disconnect()
			end)
		end

		local autoStealSection = defaultTab:CreateSection({ Name = "Auto Steal", Expanded = true })
		local stealTargetSection = defaultTab:CreateSection({ Name = "Steal Targets", Expanded = true })
		local stealTuningSection = defaultTab:CreateSection({ Name = "Steal Tuning", Expanded = false })
		local autoPlaceEggSection = defaultTab:CreateSection({ Name = "Auto Place Egg", Expanded = false })
		local autoTreadmillSection = defaultTab:CreateSection({ Name = "Auto Treadmill", Expanded = false })
		local autoHatchEquipSection = defaultTab:CreateSection({ Name = "Auto Hatch & Equip", Expanded = false })
		local autoSellSection = defaultTab:CreateSection({ Name = "Auto Sell", Expanded = false })
		local autoFuseSection = defaultTab:CreateSection({ Name = "Auto Fuse Machine", Expanded = false })
		autoFavoriteSection = defaultTab:CreateSection({ Name = "Auto Favorite", Expanded = false })
		healState = { Paused = false }

		do
			local n = 0.5
			local currentHumanoid = nil
			local savedHumanoidState = nil
			local healthConnections = {}
			local flag = false
			local lastTickTime = 0

			local disconnectHealth = CTN_NO_VIRTUALIZE(function()
				for i = #healthConnections, 1, -1 do
					local healthConnection = healthConnections[i]

					if healthConnection and healthConnection.Connected then
						healthConnection:Disconnect()
					end

					healthConnections[i] = nil
				end
			end)

			local restoreHumanoid = CTN_NO_VIRTUALIZE(function()
				disconnectHealth()
				local activeHumanoid = currentHumanoid
				local humanoidState = savedHumanoidState
				currentHumanoid = nil
				savedHumanoidState = nil
				if not activeHumanoid or not activeHumanoid.Parent or not humanoidState then
					return
				end

				pcall(function()
					activeHumanoid.BreakJointsOnDeath = humanoidState.BreakJointsOnDeath
					activeHumanoid.RequiresNeck = humanoidState.RequiresNeck
					activeHumanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, humanoidState.DeadEnabled)
				end)
			end)

			local disableDeathStates = CTN_NO_VIRTUALIZE(function(deathHumanoid)
				if not deathHumanoid or not deathHumanoid.Parent then
					return false
				end

				return pcall(function()
					deathHumanoid.BreakJointsOnDeath = false
					deathHumanoid.RequiresNeck = false
					deathHumanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
				end) and deathHumanoid.BreakJointsOnDeath == false and deathHumanoid.RequiresNeck == false and deathHumanoid:GetStateEnabled(Enum.HumanoidStateType.Dead) == false
			end)

			local healHumanoid = CTN_NO_VIRTUALIZE(function(healTarget)
				if healState.Paused or healTarget ~= currentHumanoid or not healTarget or not healTarget.Parent or flag then
					return false
				end
				local maxHealth = healTarget.MaxHealth
				if maxHealth <= 0 then
					return false
				end

				if maxHealth == math.huge or healTarget.Health >= maxHealth then
					return true
				end
				flag = true

				local ok = pcall(function()
					healTarget.Health = maxHealth
				end)

				flag = false
				return ok and healTarget.Health >= maxHealth
			end)

			local attachHumanoid = CTN_NO_VIRTUALIZE(function(attachTarget)
				if attachTarget == currentHumanoid and attachTarget and attachTarget.Parent then
					return true
				end
				restoreHumanoid()
				if not attachTarget or not attachTarget:IsA("Humanoid") or not attachTarget.Parent then
					return false
				end
				currentHumanoid = attachTarget

				savedHumanoidState = {
					BreakJointsOnDeath = attachTarget.BreakJointsOnDeath,
					RequiresNeck = attachTarget.RequiresNeck,
					DeadEnabled = attachTarget:GetStateEnabled(Enum.HumanoidStateType.Dead),
				}

				if not disableDeathStates(attachTarget) then
					restoreHumanoid()
					return false
				end
				healHumanoid(attachTarget)

				healthConnections[#healthConnections + 1] = attachTarget.HealthChanged:Connect(function()
					healHumanoid(attachTarget)
				end)

				healthConnections[#healthConnections + 1] = attachTarget:GetPropertyChangedSignal("MaxHealth"):Connect(function()
					healHumanoid(attachTarget)
				end)

				healthConnections[#healthConnections + 1] = attachTarget.StateChanged:Connect(function(old, new)
					if new == Enum.HumanoidStateType.Dead and not healState.Paused then
						disableDeathStates(attachTarget)
						healHumanoid(attachTarget)
					end
				end)

				lastTickTime = os.clock()
				return true
			end)

			local getLocalHumanoid = CTN_NO_VIRTUALIZE(function()
				local character = localPlayer.Character
				return character and character:FindFirstChildOfClass("Humanoid") or nil
			end)

			local connection = localPlayer.CharacterAdded:Connect(function()
				task.defer(function()
					attachHumanoid(getLocalHumanoid())
				end)
			end)

			local healBeat = CTN_NO_VIRTUALIZE(function()
				local now = os.clock()
				if healState.Paused or now - lastTickTime < n then
					return
				end
				lastTickTime = now
				local localHumanoid = getLocalHumanoid()
				if localHumanoid ~= currentHumanoid then
					attachHumanoid(localHumanoid)
					return
				end

				if localHumanoid then
					disableDeathStates(localHumanoid)
					healHumanoid(localHumanoid)
				end
			end)
			local connection2 = RunService.Heartbeat:Connect(healBeat)

			task.defer(function()
				attachHumanoid(getLocalHumanoid())
			end)

			addCleanup(function()
				if connection then
					connection:Disconnect()
				end

				if connection2 then
					connection2:Disconnect()
				end

				restoreHumanoid()
			end)
		end

		local batToolNames = { "bat", "katana", "axe", "staff", "club", "hammer", "sword", "blade" }

		saeApi = {
			StealTuningSection = stealTuningSection,
			Steal = { Active = false, LastFinishedAt = 0, Carrying = false },
			SafeCarry = {
				Enabled = true,
				SkipUnsafe = false,
				WaitGuard = false,
				SameSpeedBigEggs = false,
				Blocked = {},
				StretchSeconds = 6,
				BeatGuard = false,
				SlowUntil = 0,
				SlowFactor = 0.3,
				InstantSteal = false,
				Teleport = true,
				Relay = true,
				GoMethod = "Teleport",
				RedoStuds = 150,
				PingExtra = 0,
				StopMode = false,
				LineDrop = false,
				Stops = 3,
				StopTime = 0.7,
				LineGap = 12,
				LineWait = 15,
				DirectBudget = 450,
				DirectMargin = 1.2,
				CrossNow = false,
				CrossSpeed = 231,
				PickupSpeed = 154,
				HopRatio = 1.515,
				CrossRatio = 1,
				PickupRatio = 0.667,
				FarFromLine = 150,
				DropDelay = 0.19,
				LineApproach = 0.97,
				ReJump = true,
				ShakeTime = 0,
				SnapPickup = false,
				Hops = true,
				HopStep = 350,
				HopGap = 0.1,
				HopLift = 42,
				HopStop = 14,
				GetUp = true,
				ShakeInside = 1,
				CarryScale = 1,
				EasyRatio = 1.3,
				LastSkip = nil,
				Category = nil,
				PlanOk = true,
				LightMult = 0.96,
				Height = 70,
				ClimbShare = 0.5,
				Approach = "Run",
				RunSpeed = 1,
				RunWait = 0,
				RunAnimate = true,
				RunHeight = 50,
				SnapLimit = 90,
				StraightRun = true,
				RunStyle = "Velocity",
				CarryStyle = "Velocity",
				SpeedJitter = 0,
				Wobble = 0,
				LaneOffset = 0,
				JumpsPerMinute = 0,
				PausesPerMinute = 0,
				ReactMin = 0.2,
				ReactMax = 0.6,
				CarryReact = 0,
				SpeedRatio = 1.5,
				ExcessSeconds = 5.5,
				GuardMargin = 4,
				GuardRatio = 1.06,
				MinRatio = 1.1,
				BaseWait = 6.5,
				FreeJump = 1500,
				WaitRate = 0.9,
				RecoverTries = math.huge,
				GuessMult = 0.93,
				CarryRatio = 0.9,
				Mult = 1,
				Seen = {},
				JumpDistance = 0,
				JumpAt = 0,
				LastDelivered = 0,
				LastFailed = 0,
				Handle = nil,
			},
			Movement = {
				Owner = nil,
				PlaceWanted = false,
				StealFirst = false,
				MutationWanted = false,
				FracturedWanted = false,
			},
			AntiGuard = {
				Enabled = false,
				Busy = false,
				BusySince = 0,
				HitArms = 0,
				Handle = nil,
				Render = nil,
			},
			IsBatTool = function(tool)
				if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
					return false
				end

				if tool:GetAttribute("IsBat") == true then
					return true
				end
				local attribute = tool:GetAttribute("GearName")

				if type(attribute) == "string" then
					local gears = tbl.Gears
					local directory = type(gears) == "table" and gears.Directory or nil
					local flag = type(directory) == "table" and directory[attribute] or nil
					return type(flag) == "table" and flag.BatControllerData ~= nil
				end

				if tool:GetAttribute("ItemType") ~= nil then
					return false
				end
				local toolName = string.lower(tool.Name)

				for _, batName in ipairs(batToolNames) do
					if string.find(toolName, batName, 1, true) then
						return true
					end
				end

				return false
			end,
			FindBat = function()
				local character = localPlayer.Character
				local tool = character and character:FindFirstChildWhichIsA("Tool")
				if saeApi.IsBatTool(tool) then
					return tool
				end
				local backpack = localPlayer:FindFirstChildOfClass("Backpack")

				if backpack then
					for _, child in ipairs(backpack:GetChildren()) do
						if saeApi.IsBatTool(child) then
							return child
						end
					end
				end

				if character then
					for _, child in ipairs(character:GetChildren()) do
						if saeApi.IsBatTool(child) then
							return child
						end
					end
				end

				return nil
			end,
			IsNight = CTN_NO_VIRTUALIZE(function()
				local areaEggCycle = tbl.AreaEggCycle
				if type(areaEggCycle) ~= "table" or type(areaEggCycle.IsNightPhase) ~= "function" then
					return false
				end
				local ok, result = pcall(areaEggCycle.IsNightPhase, workspace:GetServerTimeNow())
				return ok and result == true
			end),
			WallSealed = CTN_NO_VIRTUALIZE(function()
				local areaEggResetWall = tbl.AreaEggResetWall
				if type(areaEggResetWall) ~= "table" or type(areaEggResetWall.IsSealed) ~= "function" then
					return false
				end
				local ok, result = pcall(areaEggResetWall.IsSealed)
				return ok and result == true
			end),
			WallOpenDelay = CTN_NO_VIRTUALIZE(function()
				local areaEggResetCycle = tbl.AreaEggResetCycle
				if type(areaEggResetCycle) ~= "table" then
					return 5
				end
				return (tonumber(areaEggResetCycle.WallCountdownDelayAfterDayStartsSeconds) or 2) + (tonumber(areaEggResetCycle.WallCountdownSeconds) or 3)
			end),
			ClaimMovement = CTN_NO_VIRTUALIZE(function(owner)
				local movement = saeApi.Movement
				if movement.Owner == nil or movement.Owner == owner or movement.Owner == "treadmill" and owner ~= "treadmill" or movement.Owner == "scramble" and owner == "steal" then
					movement.Owner = owner
					return true
				end
				return false
			end),
			ReleaseMovement = CTN_NO_VIRTUALIZE(function(movementOwner)
				if saeApi.Movement.Owner == movementOwner then
					saeApi.Movement.Owner = nil
				end
			end),
		}

		do
			local shieldMethods = { "Humanoid Swap", "Disable Monitor" }
			saeApi.ShieldMethods = shieldMethods
			local shieldMethod = shieldMethods[1]
			local shieldRequests = {}
			local disabledConnections = {}
			local connection = nil
			local n = 0
			local swapState = { Original = nil, Clone = nil, Links = {} }
			local connection2 = nil
			local humanoidListeners = {}

			local notifyListeners = CTN_NO_VIRTUALIZE(function()
				for _, listenerFn in ipairs(humanoidListeners) do
					task.defer(function()
						pcall(listenerFn)
					end)
				end
			end)

			saeApi.OnHumanoidChanged = function(changedListener)
				table.insert(humanoidListeners, changedListener)
				local listenerConnection

				listenerConnection = {
					Connected = true,
					Disconnect = function()
						listenerConnection.Connected = false
						local listenerIndex = table.find(humanoidListeners, changedListener)

						if listenerIndex then
							table.remove(humanoidListeners, listenerIndex)
						end
					end,
				}

				return listenerConnection
			end

			local bindControls = CTN_NO_VIRTUALIZE(function(humanoid)
				pcall(function()
					local playerScripts = localPlayer:FindFirstChild("PlayerScripts")
					local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")

					if playerModule then
						local controls = require(playerModule):GetControls()

						if type(controls) == "table" then
							controls.humanoid = humanoid
						end
					end
				end)
			end)

			local restartAnimate = CTN_NO_VIRTUALIZE(function(animCharacter)
				local animate = animCharacter and animCharacter:FindFirstChild("Animate")

				if animate and animate:IsA("LocalScript") then
					task.spawn(function()
						animate.Enabled = false
						task.wait()
						animate.Enabled = true
					end)
				end
			end)

			local disconnectSwapLinks = CTN_NO_VIRTUALIZE(function()
				for _, link in ipairs(swapState.Links) do
					pcall(function()
						link:Disconnect()
					end)
				end

				table.clear(swapState.Links)
			end)

			local gateState = { Gate = false, Pending = false, Died = false, BodyAt = 0, RigAt = 0 }
			local gateLinks = {}
			do
				local watch = CTN_JIT(function(character)
					gateState.Died = false
					if not character then
						return
					end
					local function hook(child)
						if child:IsA("Humanoid") then
							table.insert(gateLinks, child.Died:Connect(function()
								gateState.Died = true
							end))
						end
					end
					for _, child in ipairs(character:GetChildren()) do
						hook(child)
					end
					table.insert(gateLinks, character.ChildAdded:Connect(hook))
				end)
				table.insert(gateLinks, localPlayer.CharacterRemoving:Connect(function()
					gateState.Pending = not gateState.Died
				end))
				table.insert(gateLinks, localPlayer.CharacterAdded:Connect(function(character)
					watch(character)
					gateState.Gate = gateState.Pending
					gateState.BodyAt = os.clock()
					gateState.Pending = false
				end))
				watch(localPlayer.Character)
				local rigRefresh = networking and networking:FindFirstChild("RE/RigSync/Refresh")
				if rigRefresh and rigRefresh:IsA("RemoteEvent") then
					table.insert(gateLinks, rigRefresh.OnClientEvent:Connect(function()
						gateState.RigAt = os.clock()
					end))
				end
				addCleanup(function()
					for _, link in ipairs(gateLinks) do
						pcall(function() link:Disconnect() end)
					end
					table.clear(gateLinks)
				end)
			end

			saeApi.UndoSwap = function()
				disconnectSwapLinks()
				local character = localPlayer.Character
				local original = swapState.Original
				local clone = swapState.Clone
				local swapStateRef = swapState
				swapState.Original = nil
				swapStateRef.Clone = nil

				if original and clone and character and original.Parent == nil and clone.Parent == character then
					original.Parent = character
					workspace.CurrentCamera.CameraSubject = original
					bindControls(original)

					pcall(function()
						clone:Destroy()
					end)

					restartAnimate(character)
					notifyListeners()
				end
			end

			local groundedStates = {
				[Enum.HumanoidStateType.Running] = true,
				[Enum.HumanoidStateType.RunningNoPhysics] = true,
				[Enum.HumanoidStateType.Landed] = true,
			}

			saeApi.Grounded = CTN_NO_VIRTUALIZE(function(groundedHumanoid)
				if not groundedHumanoid then
					local character = localPlayer.Character
					groundedHumanoid = character and character:FindFirstChildOfClass("Humanoid")
				end

				if not groundedHumanoid or groundedHumanoid.Health <= 0 or groundedHumanoid.FloorMaterial == Enum.Material.Air then
					return false
				end
				return groundedStates[groundedHumanoid:GetState()] == true
			end)

			saeApi.ShieldPaused = false

			saeApi.WalkSpeed = CTN_NO_VIRTUALIZE(function()
				local character = localPlayer.Character
				character = character and character:FindFirstChildOfClass("Humanoid")
				character = character and character.WalkSpeed or 16
				local original = swapState.Original

				if original and original.Health > 0 then
					character = math.min(character, original.WalkSpeed)
				end

				local ok, result = pcall(function()
					local leaderstats = localPlayer:FindFirstChild("leaderstats")
					leaderstats = leaderstats and leaderstats:FindFirstChild("Speed")
					local TreadmillUtil = require(ReplicatedStorage.Shared.Util.TreadmillUtil)
					return leaderstats and TreadmillUtil.SpeedPowerToWalkSpeed(leaderstats.Value) or nil
				end)

				local resultWalkSpeed

				if ok and tonumber(result) and result > 0 then
					resultWalkSpeed = math.min(character, result)
				else
					resultWalkSpeed = character
				end

				return resultWalkSpeed
			end)

			local swapHumanoid = CTN_NO_VIRTUALIZE(function()
				local character = localPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if not humanoid or humanoid.Health <= 0 then
					return
				end

				if swapState.Clone and swapState.Clone.Parent == character then
					return
				end

				if not saeApi.Grounded(humanoid) then
					return
				end
				if gateState.Gate then
					if humanoid:GetState() == Enum.HumanoidStateType.Landed then
						return
					end
					if gateState.RigAt < gateState.BodyAt and os.clock() - gateState.BodyAt < 4 then
						return
					end
					gateState.Gate = false
				end
				local clone = humanoid:Clone()
				humanoid.Parent = nil
				clone.Parent = character
				workspace.CurrentCamera.CameraSubject = clone
				bindControls(clone)
				restartAnimate(character)
				local swapStateAlias = swapState
				swapState.Original = humanoid
				swapStateAlias.Clone = clone
				notifyListeners()

				table.insert(swapState.Links, humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
					if clone.Parent ~= nil then
						clone.WalkSpeed = humanoid.WalkSpeed
					end
				end))

				local animator = humanoid:FindFirstChildOfClass("Animator")
				local animator2 = clone:FindFirstChildOfClass("Animator")

				if animator and animator2 then
					table.insert(swapState.Links, animator.AnimationPlayed:Connect(function(playedTrack)
						local animation = playedTrack.Animation
						if not animation or clone.Parent == nil then
							return
						end

						local ok, result = pcall(function()
							return animator2:LoadAnimation(animation)
						end)

						if not ok or not result then
							return
						end

						pcall(function()
							result.Priority = playedTrack.Priority
							result.Looped = playedTrack.Looped
							local speed = playedTrack.Speed
							result:Play(0.05, math.max(playedTrack.WeightTarget, 0.01), speed)
						end)

						local connection3 = nil

						connection3 = playedTrack.Stopped:Connect(function()
							connection3:Disconnect()

							pcall(function()
								result:Stop(0.1)
							end)
						end)
					end))
				end

				table.insert(swapState.Links, clone.Died:Connect(function()
					disconnectSwapLinks()
					local swapStateFinal = swapState
					swapState.Original = nil
					swapStateFinal.Clone = nil
					local character2 = localPlayer.Character

					if character2 and humanoid.Parent == nil then
						humanoid.Parent = character2
						workspace.CurrentCamera.CameraSubject = humanoid
						bindControls(humanoid)
						notifyListeners()
					end

					pcall(function()
						clone:Destroy()
					end)

					humanoid.Health = 0
				end))
			end)

			local disableUgiConnections = CTN_NO_VIRTUALIZE(function()
				if type(getconnections) ~= "function" then
					return
				end

				for _, heartbeatSignal in ipairs({ RunService.Heartbeat, RunService.PreSimulation, RunService.PostSimulation }) do
					local ok, result = pcall(getconnections, heartbeatSignal)

					if ok and type(result) == "table" then
						for _, ugiConnection in ipairs(result) do
							local ok2, result2 = pcall(function()
								return ugiConnection.Function
							end)

							local flag = ok2 and type(result2) == "function"
							local flag2 = false
							local result3 = nil

							if flag then
								flag2, result3 = pcall(debug.info, result2, "s")
							end

							if flag2 and string.find(tostring(result3), "UGI", 1, true) then
								local ok3, result4 = pcall(function()
									return ugiConnection.Enabled
								end)

								if not ok3 or result4 ~= false then
									if pcall(function()
										ugiConnection:Disable()
									end) then
										table.insert(disabledConnections, ugiConnection)
									end
								end
							end
						end
					end
				end
			end)

			local stopShield = CTN_NO_VIRTUALIZE(function()
				if connection then
					connection:Disconnect()
					connection = nil
				end

				if connection2 then
					connection2:Disconnect()
					connection2 = nil
				end

				for _, restoreConnection in ipairs(disabledConnections) do
					pcall(function()
						restoreConnection:Enable()
					end)
				end

				table.clear(disabledConnections)
			end)

			local shieldTick = CTN_NO_VIRTUALIZE(function()
				if saeApi.ShieldPaused then
					return
				end

				if shieldMethod == shieldMethods[1] then
					swapHumanoid()
				else
					disableUgiConnections()
				end
			end)

			local startShield = CTN_NO_VIRTUALIZE(function()
				shieldTick()
				n = 0

				local function shieldBeat(deltaTime)
					n += deltaTime
					local character = localPlayer.Character
					local flag = shieldMethod == shieldMethods[1]

					if flag then
						flag = not (swapState.Clone and character and swapState.Clone.Parent == character)
					end

					if (flag and 0.25 or 3) <= n then
						n = 0
						shieldTick()
					end
				end
				connection = RunService.Heartbeat:Connect(shieldBeat)

				connection2 = localPlayer.CharacterAdded:Connect(function(character)
					disconnectSwapLinks()
					local swapStateChar = swapState
					swapState.Original = nil
					swapStateChar.Clone = nil
					if shieldMethod ~= shieldMethods[1] then
						return
					end

					task.spawn(function()
						character:WaitForChild("Humanoid", 10)
						task.wait(1)

						if connection and localPlayer.Character == character then
							shieldTick()
						end
					end)
				end)
			end)

			saeApi.Swapped = CTN_NO_VIRTUALIZE(function()
				if shieldMethod ~= shieldMethods[1] then
					return true
				end
				local character = localPlayer.Character
				return swapState.Clone ~= nil and character ~= nil and swapState.Clone.Parent == character
			end)

			saeApi.Shield = CTN_NO_VIRTUALIZE(function(shieldKey, shieldEnabled)
				shieldRequests[shieldKey] = shieldEnabled == true or nil
				if next(shieldRequests) == nil then
					stopShield()
					return
				end

				if connection then
					return
				end
				startShield()
			end)

			saeApi.SetShieldMethod = function(shieldMethodName)
				if not table.find(shieldMethods, shieldMethodName) or shieldMethodName == shieldMethod then
					return
				end
				local flag = connection ~= nil
				stopShield()
				shieldMethod = shieldMethodName

				if flag and next(shieldRequests) ~= nil then
					startShield()
				end
			end

			addCleanup(stopShield)
		end

		saeApi.Shield("load", true)

		saeApi.Toggle = CTN_NO_VIRTUALIZE(function(toggleHandle, toggleFallback)
			if type(toggleHandle) ~= "table" then
				return toggleFallback == true
			end

			local ok, result = pcall(function()
				local controller = toggleHandle._controller
				return type(controller) == "table" and type(controller.GetValue) == "function" and controller.GetValue()
			end)

			if ok and type(result) == "boolean" then
				return result
			end

			for _, getterName in ipairs({ "Get", "GetValue" }) do
				local ok2, result2 = pcall(function()
					return toggleHandle[getterName]
				end)

				if ok2 and type(result2) == "function" then
					local ok3, result3 = pcall(result2, toggleHandle)
					if ok3 and type(result3) == "boolean" then
						return result3
					end
				end
			end

			return toggleFallback == true
		end)

		saeApi.Root = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			return humanoidRootPart and humanoidRootPart:IsDescendantOf(workspace) and humanoidRootPart or nil
		end)

		saeApi.PlacedPoints = function()
			local placedEggRenders = workspace:FindFirstChild("PlacedEggRenders")
			local placedPoints = {}
			if not placedEggRenders then
				return placedPoints
			end
			local str = tostring(localPlayer.UserId)

			for _, child in ipairs(placedEggRenders:GetChildren()) do
				if string.find(child.Name, str, 1, true) then
					local ok, result = pcall(function()
						return child:IsA("Model") and child:GetPivot() or child.CFrame
					end)

					if ok then
						table.insert(placedPoints, result.Position)
					end
				end
			end

			return placedPoints
		end

		saeApi.OwnPlot = function()
			local plots = workspace:FindFirstChild("Plots")
			if not plots then
				return nil
			end

			for _, child in ipairs(plots:GetChildren()) do
				local plotSign = child:FindFirstChild("PlotSign")
				plotSign = plotSign and plotSign:FindFirstChild("PlayerPlotSign")
				plotSign = plotSign and plotSign:FindFirstChild("Frame")
				plotSign = plotSign and plotSign:FindFirstChild("PlayerName")

				if plotSign and plotSign:IsA("TextLabel") then
					local plotSignText = string.lower(plotSign.Text)
					if plotSignText == string.lower(localPlayer.Name) or plotSignText == string.lower(localPlayer.DisplayName) then
						return child
					end
				end
			end

			return nil
		end

		local averagePlacedPoints = CTN_JIT(function()
			local placedPointList = saeApi.PlacedPoints()
			if #placedPointList == 0 then
				return nil
			end
			local vector = Vector3.zero

			for _, placedPoint in ipairs(placedPointList) do
				vector += placedPoint
			end

			return vector / #placedPointList
		end)

		saeApi.PenAnchor = function()
			local penAnchor = averagePlacedPoints()
			if penAnchor then
				return penAnchor
			end
			local ownPlot = saeApi.OwnPlot()
			if not ownPlot then
				return nil
			end
			local toUpdate = ownPlot:FindFirstChild("ToUpdate")
			local starterPen = toUpdate and toUpdate:FindFirstChild("StarterPen") or ownPlot:FindFirstChild("CenterPoint")
			if not starterPen then
				return nil
			end

			local ok, result = pcall(function()
				return starterPen:IsA("Model") and starterPen:GetPivot() or starterPen.CFrame
			end)

			return ok and result.Position or nil
		end

		saeApi.Plot = function()
			local plotForBelt = saeApi.OwnPlot()
			if plotForBelt then
				return plotForBelt
			end
			local plots = workspace:FindFirstChild("Plots")
			local plotAnchor = averagePlacedPoints()
			if not plots or not plotAnchor then
				return nil
			end
			local huge = math.huge
			local nearestPlot = nil

			for _, child in ipairs(plots:GetChildren()) do
				local ok, result, result2 = pcall(function()
					return child:GetBoundingBox()
				end)

				if ok and result and result2 then
					local plotLocalPoint = result:PointToObjectSpace(plotAnchor)
					local n = result2.X / 2
					local flag = math.abs(plotLocalPoint.X) <= n

					if flag then
						local halfXSize = result2.Z / 2
						flag = math.abs(plotLocalPoint.Z) <= halfXSize
					end

					if flag then
						return child
					end
					local magnitude = (result.Position - plotAnchor).Magnitude

					if magnitude < huge then
						nearestPlot = child
						huge = magnitude
					end
				end
			end

			if nearestPlot and huge <= 60 then
				return nearestPlot
			end
			return nil
		end

		saeApi.Belt = function()
			local beltPlot = saeApi.Plot()
			if not beltPlot then
				return nil
			end
			local treadmillBottom = beltPlot:FindFirstChild("TreadmillBottom")
			if treadmillBottom and treadmillBottom:IsA("BasePart") then
				return treadmillBottom
			end
			local clientTreadmillRenders = workspace:FindFirstChild("__ClientTreadmillRenders")
			clientTreadmillRenders = clientTreadmillRenders and clientTreadmillRenders:FindFirstChild("TreadmillRender_" .. beltPlot.Name)
			local boundingBoxPart = clientTreadmillRenders and (clientTreadmillRenders:FindFirstChild("BoundingBoxPart") or clientTreadmillRenders:IsA("Model") and clientTreadmillRenders.PrimaryPart or clientTreadmillRenders:FindFirstChildWhichIsA("BasePart"))
			if boundingBoxPart then
				return boundingBoxPart
			end
			local treadmillUpgrade = beltPlot:FindFirstChild("TreadmillUpgrade")
			return treadmillUpgrade and treadmillUpgrade:FindFirstChildWhichIsA("BasePart") or nil
		end

		saeApi.DistanceTo = function(distanceTarget)
			local rootForDistance = saeApi.Root()
			if not rootForDistance or not distanceTarget then
				return math.huge
			end
			return (rootForDistance.Position - distanceTarget).Magnitude
		end

		do
			local beltSavedParts = {}
			local n = 0

			local getTreadmillParts = CTN_NO_VIRTUALIZE(function()
				local treadmillPlot = saeApi.Plot()
				if not treadmillPlot then
					return {}
				end
				local treadmillParts = {}

				for _, treadmillChildName in ipairs({ "TreadmillBottom", "TreadmillUpgrade" }) do
					local treadmillChild = treadmillPlot:FindFirstChild(treadmillChildName)

					if treadmillChild then
						if treadmillChild:IsA("BasePart") then
							table.insert(treadmillParts, treadmillChild)
						else
							for _, descendant in ipairs(treadmillChild:GetDescendants()) do
								if descendant:IsA("BasePart") then
									table.insert(treadmillParts, descendant)
								end
							end
						end
					end
				end

				local clientTreadmillRenders = workspace:FindFirstChild("__ClientTreadmillRenders")
				clientTreadmillRenders = clientTreadmillRenders and clientTreadmillRenders:FindFirstChild("TreadmillRender_" .. treadmillPlot.Name)

				if clientTreadmillRenders then
					for _, descendant in ipairs(clientTreadmillRenders:GetDescendants()) do
						if descendant:IsA("BasePart") then
							table.insert(treadmillParts, descendant)
						end
					end
				end

				return treadmillParts
			end)

			local hideBeltParts = CTN_NO_VIRTUALIZE(function()
				for _, hiddenPart in ipairs(getTreadmillParts()) do
					if not beltSavedParts[hiddenPart] then
						beltSavedParts[hiddenPart] = {
							CFrame = hiddenPart.CFrame,
							CanTouch = hiddenPart.CanTouch,
							CanCollide = hiddenPart.CanCollide,
							Transparency = hiddenPart.Transparency,
						}

						pcall(function()
							hiddenPart.CanTouch = false
							hiddenPart.CanCollide = false
							hiddenPart.Transparency = 1
							hiddenPart.CFrame = hiddenPart.CFrame - Vector3.new(0, 120, 0)
						end)
					end
				end
			end)

			local restoreBeltParts = CTN_NO_VIRTUALIZE(function()
				for k, savedPartState in pairs(beltSavedParts) do
					if k and k.Parent then
						pcall(function()
							k.CFrame = savedPartState.CFrame
							k.CanTouch = savedPartState.CanTouch
							k.CanCollide = savedPartState.CanCollide
							k.Transparency = savedPartState.Transparency
						end)
					end
				end

				table.clear(beltSavedParts)
			end)

			saeApi.HoldBelt = CTN_NO_VIRTUALIZE(function()
				n += 1
				hideBeltParts()
			end)

			saeApi.ReleaseBelt = CTN_NO_VIRTUALIZE(function()
				n = math.max(0, n - 1)

				if n == 0 then
					restoreBeltParts()
				end
			end)

			saeApi.BeltRestCFrame = function(part)
				local saved = beltSavedParts[part]
				return saved and saved.CFrame or part.CFrame
			end

			saeApi.BeltHeld = function()
				return n > 0
			end

			saeApi.RefreshBeltHide = function()
				if n > 0 then
					hideBeltParts()
				end
			end

			addCleanup(function()
				n = 0
				restoreBeltParts()
			end)

			saeApi.LeaveBelt = function()
				local rfTreadmillAskDoff = networking:FindFirstChild("RF/Treadmill/AskDoff")

				if rfTreadmillAskDoff and rfTreadmillAskDoff:IsA("RemoteFunction") then
					pcall(rfTreadmillAskDoff.InvokeServer, rfTreadmillAskDoff)
				end
			end

			saeApi.Treadmill = { Riding = false }

			saeApi.ResetBelt = function()
				n = 0
				restoreBeltParts()
			end

			saeApi.OnBelt = CTN_NO_VIRTUALIZE(function()
				local beltPart = saeApi.Belt()
				if not beltPart or beltSavedParts[beltPart] then
					return false
				end
				local beltRoot = saeApi.Root()
				if not beltRoot then
					return false
				end
				local beltLocalPoint = beltPart.CFrame:PointToObjectSpace(beltRoot.Position)
				local beltHalfX = beltPart.Size.X / 2 + 2
				local flag = math.abs(beltLocalPoint.X) <= beltHalfX

				if flag then
					local beltHalfZ = beltPart.Size.Z / 2 + 2
					flag = math.abs(beltLocalPoint.Z) <= beltHalfZ
				end

				return flag and beltLocalPoint.Y >= -2 and beltLocalPoint.Y <= beltPart.Size.Y / 2 + 8
			end)
		end

		saeApi.ExitBelt = CTN_NO_VIRTUALIZE(function()
			saeApi.Treadmill.Riding = false
			saeApi.LeaveBelt()
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid then
				pcall(function()
					humanoid.Jump = true
					humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				end)
			end

			task.wait(0.35)
		end)

		saeApi.Flying = false
		saeApi.Driving = 0

		saeApi.BeginFlight = CTN_NO_VIRTUALIZE(function()
			saeApi.Flying = true
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid then
				humanoid.PlatformStand = true

				pcall(function()
					humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				end)
			end

			return saeApi.Root() ~= nil
		end)

		saeApi.SetFlightVelocity = function(assemblyLinearVelocity)
			local flightRoot = saeApi.Root()

			if flightRoot then
				flightRoot.AssemblyLinearVelocity = assemblyLinearVelocity
				flightRoot.AssemblyAngularVelocity = Vector3.zero
			end
		end

		saeApi.EndFlight = CTN_NO_VIRTUALIZE(function()
			saeApi.Flying = false
			local endFlightRoot = saeApi.Root()

			if endFlightRoot then
				pcall(function()
					endFlightRoot.AssemblyLinearVelocity = Vector3.zero
					endFlightRoot.AssemblyAngularVelocity = Vector3.zero
				end)
			end

			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid then
				humanoid.PlatformStand = false
			end
		end)

		do
			local godModeStates = {
				Enum.HumanoidStateType.FallingDown,
				Enum.HumanoidStateType.Ragdoll,
				Enum.HumanoidStateType.Physics,
				Enum.HumanoidStateType.Seated,
				Enum.HumanoidStateType.PlatformStanding,
			}

			local savedCollisions = {}
			local flag = false

			saeApi.GodMode = CTN_NO_VIRTUALIZE(function(godModeEnabled)
				local character = localPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if not character or not humanoid then
					return
				end

				if godModeEnabled then
					flag = true

					for _, disabledState in ipairs(godModeStates) do
						pcall(function()
							humanoid:SetStateEnabled(disabledState, false)
						end)
					end

					pcall(function()
						humanoid.BreakJointsOnDeath = false
					end)

					for _, descendant in ipairs(character:GetDescendants()) do
						if descendant:IsA("BasePart") and savedCollisions[descendant] == nil then
							savedCollisions[descendant] = descendant.CanCollide

							pcall(function()
								descendant.CanCollide = false
							end)
						end
					end
				elseif flag then
					flag = false

					for _, reenabledState in ipairs(godModeStates) do
						pcall(function()
							humanoid:SetStateEnabled(reenabledState, true)
						end)
					end

					for k, savedCollision in pairs(savedCollisions) do
						if k and k.Parent then
							pcall(function()
								k.CanCollide = savedCollision
							end)
						end
					end

					table.clear(savedCollisions)
				end
			end)
		end

		saeApi.GodTick = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoid.Health < humanoid.MaxHealth then
				pcall(function()
					humanoid.Health = humanoid.MaxHealth
				end)
			end
		end)

		saeApi.StopWalking = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoidRootPart then
				pcall(function()
					humanoid:MoveTo(humanoidRootPart.Position)
					humanoid:Move(Vector3.zero, false)
				end)
			end
		end)

		local walkToPoint = CTN_JIT(function(walkTarget, walkReach, walkTimeout, walkCancel)
			local n = tonumber(walkReach) or 6
			local walkTimeoutLimit = tonumber(walkTimeout) or 10
			local walkElapsed = 0
			local flag = nil
			local walkStuckTime = 0
			local jumpCooldown = 0

			while walkElapsed < walkTimeoutLimit do
				if type(walkCancel) == "function" and walkCancel() then
					saeApi.StopWalking()
					return false
				end
				local character = localPlayer.Character
				local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
				character = character and character:FindFirstChildOfClass("Humanoid")
				if not humanoidRootPart or not character or character.Health <= 0 then
					return false
				end

				if (humanoidRootPart.Position - walkTarget).Magnitude <= n then
					saeApi.StopWalking()
					return true
				end
				flag = flag and (humanoidRootPart.Position - flag).Magnitude < 1

				if flag then
					walkStuckTime += 0.2
				else
					walkStuckTime = 0
				end

				flag = humanoidRootPart.Position
				jumpCooldown = math.max(0, jumpCooldown - 0.2)

				if walkStuckTime >= 0.8 and jumpCooldown <= 0 then
					saeApi.LeaveBelt()

					pcall(function()
						character.Jump = true
					end)

					walkStuckTime = 0
					jumpCooldown = 1.5
				end

				character:MoveTo(walkTarget)
				walkElapsed += task.wait(0.2)
			end

			saeApi.StopWalking()
			return saeApi.DistanceTo(walkTarget) <= n
		end)

		saeApi.WalkTo = function(walkToTarget, walkToReach, walkToTimeout, walkToCancel)
			saeApi.Driving = saeApi.Driving + 1
			local ok, result = pcall(walkToPoint, walkToTarget, walkToReach, walkToTimeout, walkToCancel)
			saeApi.Driving = math.max(0, saeApi.Driving - 1)
			return ok and result == true
		end

		local mutationNames = {
			Boss = "Fractured",
			GreatBloom = "Spirit Bloom",
			Sakura = "Bloom",
			Monstrous = "Parasite",
		}

		task.spawn(function()
			local mutations = tbl.Mutations

			local ok, result = pcall(function()
				return mutations.All()
			end)

			if ok and type(result) == "table" then
				for k, mutationEntry in pairs(result) do
					local id = type(mutationEntry) == "table" and (mutationEntry.Id or k) or nil
					local label = type(mutationEntry) == "table" and mutationEntry.Label or nil

					if id ~= nil and type(label) == "string" and label ~= "" then
						mutationNames[tostring(id)] = label
					end
				end
			end
		end)

		mutationLabel = function(mutationId)
			return mutationNames[tostring(mutationId)] or tostring(mutationId)
		end

		local enabledAreas, n, targetRarities, targetCategories, forcedQueue, priorityUids, cancelledUids, flag, indexEggValues, minStealValue, carryHeightOffset
		local maxRunSpeed, stopSteal, userCustomAreas
		enabledAreas = {}

		--!mv:omit
		local ISLANDS = {
			{ "Forest", 600, 722 },
			{ "Lake", 722, 901 },
			{ "Desert", 901, 1125 },
			{ "Jungle", 1125, 1405 },
			{ "Snow", 1405, 1759 },
			{ "Volcano", 1759, 2166 },
			{ "Abyss Ocean", 2166, 2634 },
			{ "Prehistoric", 2634, 3207 },
			{ "Cosmic", 3207, 3928 },
			{ "Cherry Blossom", 3928, 4411 },
			{ "Titan Temple", 4411, 5577 },
			{ "Light Dark", 5577, 6524 },
			{ "Enchanted Forest", 6524, math.huge },
		}

		local islandForPosition = CTN_NO_VIRTUALIZE(function(pos)
			if typeof(pos) ~= "Vector3" then
				return nil
			end
			local x = pos.X
			for _, island in ipairs(ISLANDS) do
				if x >= island[2] and x < island[3] then
					return island[1]
				end
			end
			if x >= 6524 then
				return "Enchanted Forest"
			end
			return nil
		end)

		local isOutsideArea = CTN_NO_VIRTUALIZE(function(areaName, record)
			if type(areaName) == "string" then
				local a = string.lower(areaName)
				if string.find(a, "halloween", 1, true)
					or string.find(a, "dimension", 1, true)
					or string.find(a, "event", 1, true)
					or string.find(a, "minigame", 1, true)
					or string.find(a, "lobby", 1, true)
				then
					return true
				end
			end
			if type(record) == "table" and typeof(record.BottomCFrame) == "CFrame" then
				local pos = record.BottomCFrame.Position
				if pos.Y > 2500 or pos.Y < -500 or pos.X < 450 or pos.X > 25000 or pos.Z < -2000 or pos.Z > 1000 then
					return true
				end
			end
			return false
		end)

		do
			local areaList = {
				"Forest",
				"Lake",
				"Desert",
				"Jungle",
				"Snow",
				"Volcano",
				"Abyss Ocean",
				"Prehistoric",
				"Cosmic",
				"Cherry Blossom",
				"Titan Temple",
				"Light Dark",
				"Enchanted Forest",
			}

			local areaSet = {}

			for _, areaName in ipairs(areaList) do
				areaSet[areaName] = true
			end

			local areasDir = tbl.Areas and tbl.Areas.Directory
			if type(areasDir) == "table" then
				for id, data in pairs(areasDir) do
					local name = type(data) == "table" and (data.DisplayName or data._id or data.Name) or tostring(id)
					if type(name) == "string" and not isOutsideArea(name) and not areaSet[name] then
						areaSet[name] = true
						table.insert(areaList, name)
					end
					if type(id) == "string" and not isOutsideArea(id) and not areaSet[id] then
						areaSet[id] = true
						table.insert(areaList, id)
					end
				end
			end

			task.spawn(function()
				local eggState = tbl.EggState

				local ok, result = pcall(function()
					return eggState.ReadFieldEggs()
				end)

				if ok and type(result) == "table" and type(result.Records) == "table" then
					for _, record in pairs(result.Records) do
						local areaId = type(record) == "table" and record.AreaId or nil

						if type(areaId) == "string" and not isOutsideArea(areaId, record) then
							if not areaSet[areaId] then
								areaSet[areaId] = true
								table.insert(areaList, areaId)
							end
							if enabledAreas and enabledAreas[areaId] == nil and not userCustomAreas then
								enabledAreas[areaId] = true
							end
						end
					end
				end
			end)

			minRarityOptions = { "Any" }
			rarityNumberByName = { Any = 0 }
			local rarityNames = {}
			local directory = tbl.Assets and tbl.Assets.Directory

			if type(directory) == "table" then
				for _, rarityAsset in pairs(directory) do
					local rarity = type(rarityAsset) == "table" and rarityAsset.Rarity or nil
					local flag2 = type(rarity) == "table"

					if flag2 then
						flag2 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					local rarityNum = flag2 or nil

					if rarityNum then
						local str = rarityNames[rarityNum]

						if not str then
							str = tostring(rarity.DisplayName or rarity._id or rarityNum)
						end

						rarityNames[rarityNum] = str
					end
				end
			end

			if next(rarityNames) == nil then
				rarityNames = {
					"Common",
					"Uncommon",
					"Rare",
					"Epic",
					"Legendary",
					"Mythic",
					"Cosmic",
					"Secret",
					"Eternal",
					"Divine",
				}
			end

			local sortedRarities = {}

			for k in pairs(rarityNames) do
				table.insert(sortedRarities, k)
			end

			table.sort(sortedRarities)

			for _, sortedRarityNum in ipairs(sortedRarities) do
				table.insert(minRarityOptions, rarityNames[sortedRarityNum])
				rarityNumberByName[rarityNames[sortedRarityNum]] = sortedRarityNum
			end

			saeApi.MinRarityOptions, saeApi.RarityNumberByName = minRarityOptions, rarityNumberByName
			stealPriorityOptions = { "Best Rarity", "Biggest Weight", "Best Mutation", "Highest Value", "Lowest Value" }
			enabledAreas = {}
			n = 0
			targetRarities = {}
			targetCategories = {}
			forcedQueue = {}
			priorityUids = {}
			cancelledUids = {}
			saeApi.Steal.RiftPriority = false
			saeApi.Steal.RiftNeeds = {}
			flag = false
			indexEggValues = {}
			minStealValue = 0
			stealPriority = stealPriorityOptions[4]
			carryHeightOffset = 27.4
			maxRunSpeed = 400
			stopSteal = nil

			autoStealToggle = autoStealSection:CreateToggle({
				Name = "Auto Steal",
				Default = false,
				NoRestore = true,
				Callback = function()
					if stopSteal then
						stopSteal()
					end
				end,
			})

			userCustomAreas = false
			for _, areaNameLoop in ipairs(areaList) do
				enabledAreas[areaNameLoop] = true
			end

			fixNoneLabel(stealTargetSection:CreateMultiDropdown({
				Name = "Target Areas",
				Options = areaList,
				Default = areaList,
				Callback = function(areaSelected)
					local selectedAreas = {}
					local count = 0

					if type(areaSelected) == "table" then
						for k, areaValue in pairs(areaSelected) do
							if areaValue == true and type(k) == "string" then
								selectedAreas[k] = true
								count += 1
							elseif type(areaValue) == "string" then
								selectedAreas[areaValue] = true
								count += 1
							end
						end
					end

					if count == 0 or count >= #areaList then
						userCustomAreas = false
						for _, fallbackAreaName in ipairs(areaList) do
							selectedAreas[fallbackAreaName] = true
						end
					else
						userCustomAreas = true
					end

					enabledAreas = selectedAreas
				end,
			}))
		end

		local targetRarityList = {}
		for i = 2, #minRarityOptions do
			table.insert(targetRarityList, minRarityOptions[i])
		end

		fixNoneLabel(stealTargetSection:CreateMultiDropdown({
			Name = "Target Rarity",
			Note = "Only steal eggs of the chosen rarities (empty = all)",
			Options = targetRarityList,
			Default = {},
			Callback = function(raritySel)
				local selectedRarities = {}
				if type(raritySel) == "table" then
					for k, v in pairs(raritySel) do
						if v == true and type(k) == "string" then
							selectedRarities[k] = true
						elseif type(v) == "string" then
							selectedRarities[v] = true
						end
					end
				end
				targetRarities = selectedRarities
			end,
		}))

		stealTargetSection:CreateDropdown({
			Name = "Min Rarity",
			Note = "Steal eggs of the chosen rarity and every rarity above it",
			Options = minRarityOptions,
			Default = minRarityOptions[1],
			Callback = function(rarityName)
				n = rarityNumberByName[rarityName] or 0
			end,
		})

		createValueSlider(stealTargetSection, {
			Name = "Min Steal Value",
			Note = "Skip eggs worth less than this. Drag or type 250k, 50m, 1.5b",
			Legacy = "Min Value To Steal",
			SectionName = "Auto Steal",
			OnRaw = function(rawStealValue)
				minStealValue = rawStealValue
			end,
		})

		do
			local eggOptions = {}
			local optionCategory = {}
			local directory = tbl.Assets and tbl.Assets.Directory
			local eggRecords = {}

			if type(directory) == "table" then
				for k, eggAsset in pairs(directory) do
					local rarity = type(eggAsset) == "table" and eggAsset.Rarity or nil
					local rarity2 = type(rarity) == "table"

					if rarity2 then
						rarity2 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					rarity2 = rarity2 or nil

					if rarity2 then
						local insert = table.insert
						local eggRecord = { Category = tostring(k) }
						local tostring = tostring
						k = eggAsset.DisplayName or k
						eggRecord.Name = tostring(k)
						eggRecord.Rarity = rarity2
						eggRecord.RarityName = tostring(rarity.DisplayName or rarity._id or rarity2)
						insert(eggRecords, eggRecord)
					end
				end
			end

			table.sort(eggRecords, function(sortEggA, sortEggB)
				if sortEggA.Rarity ~= sortEggB.Rarity then
					return sortEggA.Rarity > sortEggB.Rarity
				end
				return sortEggA.Name < sortEggB.Name
			end)

			for _, eggRecordItem in ipairs(eggRecords) do
				local str = string.format("%s [%s]", eggRecordItem.Name, eggRecordItem.RarityName)

				if optionCategory[str] then
					str = string.format("%s [%s] (%s)", eggRecordItem.Name, eggRecordItem.RarityName, eggRecordItem.Category)
				end

				table.insert(eggOptions, str)
				optionCategory[str] = eggRecordItem.Category
			end

			saeApi.EggOptions, saeApi.EggOptionCategory = eggOptions, optionCategory

			fixNoneLabel(stealTargetSection:CreateMultiDropdown({
				Name = "Target Specific Eggs",
				Note = "Only steal these eggs (empty = all)",
				Options = eggOptions,
				Default = {},
				Callback = function(selectedEggs)
					local selectedCategories = {}

					if type(selectedEggs) == "table" then
						for k, selectedValue in pairs(selectedEggs) do
							k = selectedValue == true and type(k) == "string" and k

							if k then
								selectedValue = k
							else
								selectedValue = type(selectedValue) == "string" and selectedValue
							end

							selectedValue = selectedValue or nil

							if selectedValue and optionCategory[selectedValue] then
								selectedCategories[optionCategory[selectedValue]] = true
							end
						end
					end

					targetCategories = selectedCategories
				end,
			}))
		end

		do
			local indexScanInterval = 5
			local claimInterval = 5
			local claimCooldown = 60
			local indexToggle = nil
			local nextIndexScan = 0
			local nextClaim = 0
			local flag2 = false
			local lastClaimById = {}

			local getSaveData = CTN_JIT(function()
				local save2 = tbl.Save

				if type(save2) == "table" and type(save2.Get) == "function" then
					local ok, result = pcall(save2.Get)
					if ok and type(result) == "table" then
						return result
					end
				end

				return nil
			end)

			local buildMissingIndex = CTN_JIT(function()
				local saveData = getSaveData()
				local directory = tbl.Areas and tbl.Areas.Directory
				local directory2 = tbl.Assets and tbl.Assets.Directory
				if not saveData or type(directory) ~= "table" or type(directory2) ~= "table" then
					return
				end
				local index = type(saveData.Index) == "table" and saveData.Index or {}
				local ownedCategories2 = {}
				local pairs = pairs
				local inventory = saveData.Inventory or {}

				for _, invItem2 in pairs(inventory) do
					if type(invItem2) == "table" and invItem2.Category ~= nil then
						ownedCategories2[tostring(invItem2.Category)] = true
					end
				end

				local invPairs2 = pairs
				local eggInventory = saveData.EggInventory or {}

				for _, eggInvItem2 in invPairs2(eggInventory) do
					if type(eggInvItem2) == "table" and eggInvItem2.AssetCategory ~= nil then
						ownedCategories2[tostring(eggInvItem2.AssetCategory)] = true
					end
				end

				local missingValues = {}

				for _, dropAsset in pairs(directory) do
					local flag3 = type(dropAsset) == "table" and type(dropAsset.Rarity) == "table"

					if flag3 then
						flag3 = tonumber(dropAsset.Rarity.RarityNumber or dropAsset.Rarity.Rank)
					end

					flag3 = flag3 or 0
					local dropPairs = pairs
					local dropTable = type(dropAsset) == "table" and dropAsset.DropTable or {}

					for _, dropEntry in dropPairs(dropTable) do
						local flag4 = type(dropEntry) == "table" and dropEntry[1] or nil
						local dropWeight = type(dropEntry) == "table" and tonumber(dropEntry[2]) or 0
						local flag5 = flag4 ~= nil and directory2[flag4] or nil

						if type(flag5) == "table" and dropWeight > 0 and flag5.DontRoll ~= true then
							local str = tostring(flag4)

							if index[flag4] ~= true and not ownedCategories2[str] and (missingValues[str] == nil or flag3 > missingValues[str]) then
								missingValues[str] = flag3
							end
						end
					end
				end

				indexEggValues = missingValues
			end)

			local function invokeRemote(invokeRemoteName, ...)
				local invokeRemoteInst = networking:FindFirstChild(invokeRemoteName)
				if not invokeRemoteInst or not invokeRemoteInst:IsA("RemoteFunction") then
					return false
				end
				local ok, result = pcall(invokeRemoteInst.InvokeServer, invokeRemoteInst, ...)
				return ok and result ~= false
			end

			local collectAssetIds = CTN_JIT(function(moduleTable, listPaths)
				local collectedIds = {}
				if type(moduleTable) ~= "table" then
					return collectedIds
				end

				for _, listPath in ipairs(listPaths) do
					local flag3 = moduleTable

					for _, listKey in ipairs(listPath) do
						flag3 = type(flag3) == "table" and flag3[listKey] or nil
					end

					local ipairs = ipairs
					local listNode = type(flag3) == "table" and flag3 or {}

					for _, listEntry in ipairs(listNode) do
						if type(listEntry) == "table" and listEntry.AssetId ~= nil then
							table.insert(collectedIds, listEntry.AssetId)
						end
					end
				end

				return collectedIds
			end)

			local limitedEggModules = {
				{
					Id = "LimitedEgg",
					Gear = "GravityDisruptor",
					Module = "LimitedEgg",
					Lists = { { "Entries" }, { "MechaReroll", "Entries" } },
				},
				{
					Id = "BrainrotEgg",
					Gear = "BeeLauncher",
					Module = "BrainrotEgg",
					Lists = { { "Entries" } },
				},
				{
					Id = "MonsterEgg",
					Gear = "BeeLauncher",
					Module = "MonsterEgg",
					Lists = { { "Entries" }, { "MechaEntries" } },
				},
			}

			local claimIndexEggs = CTN_JIT(function()
				local saveData2 = getSaveData()
				if not saveData2 then
					return
				end
				local index = type(saveData2.Index) == "table" and saveData2.Index or {}
				local indexClaimedCategories = type(saveData2.IndexClaimedCategories) == "table" and saveData2.IndexClaimedCategories or {}

				for k, indexEntryValue in pairs(index) do
					if indexEntryValue == true and indexClaimedCategories[k] ~= true then
						invokeRemote("RF/Codex/AskRedeemAll")
						break
					end
				end

				local gearInventory = type(saveData2.GearInventory) == "table" and saveData2.GearInventory or {}

				for _, moduleConfig in ipairs(limitedEggModules) do
					local flag3 = (tonumber(gearInventory[moduleConfig.Gear]) or 0) <= 0

					if flag3 then
						flag3 = os.clock() >= (lastClaimById[moduleConfig.Id] or 0)
					end

					if flag3 then
						local moduleAssetIds = collectAssetIds(tbl[moduleConfig.Module], moduleConfig.Lists)
						local flag4 = #moduleAssetIds > 0

						for _, moduleAssetId in ipairs(moduleAssetIds) do
							if index[moduleAssetId] ~= true then
								flag4 = false
								break
							end
						end

						if flag4 then
							lastClaimById[moduleConfig.Id] = os.clock() + claimCooldown
							invokeRemote("RF/Codex/AskRedeemLimitedEgg", moduleConfig.Id)
						end
					end
				end
			end)

			scheduler.Add(function()
				local now = os.clock()

				if flag and now >= nextIndexScan then
					nextIndexScan = now + indexScanInterval
					pcall(buildMissingIndex)
				end

				if not flag2 and now >= nextClaim and saeApi.Toggle(saeApi.IndexClaimHandle, false) then
					flag2 = true
					nextClaim = now + claimInterval

					task.spawn(function()
						pcall(claimIndexEggs)
						flag2 = false
					end)
				end

				return false
			end)

			indexToggle = stealTargetSection:CreateToggle({
				Name = "Steal Missing Index Eggs",
				Note = "Also steal eggs missing from your index, highest area first",
				Default = false,
				Callback = function()
					flag = saeApi.Toggle(indexToggle, false) == true
					nextIndexScan = 0

					if not flag then
						indexEggValues = {}
					end

					scheduler.Wake()
				end,
			})

			saeApi.IndexClaimRestart = function()
				nextClaim = 0
				scheduler.Wake()
			end
		end

		saeApi.Steal.PriorityHandle = autoStealSection:CreateDropdown({
			Name = "Steal Priority",
			Options = stealPriorityOptions,
			Default = stealPriorityOptions[4],
			Callback = function(priorityValue)
				if table.find(stealPriorityOptions, priorityValue) then
					stealPriority = priorityValue

					if type(saeApi.ResortSteal) == "function" then
						saeApi.ResortSteal()
					end
				end
			end,
		})

		saeApi.SafeCarry.RunHandle = stealTuningSection:CreateSlider({
			Name = "Tween Speed",
			Note = "Over 100% may glitch",
			Min = 50,
			Max = 115,
			Default = 100,
			Increment = 1,
			Unit = "%",
			Callback = function(speedPercent)
				saeApi.SafeCarry.RunSpeed = math.clamp(tonumber(speedPercent) or 100, 50, 115) / 100
			end,
		})

		saeApi.SafeCarry.CarryHandle = stealTuningSection:CreateSlider({
			Name = "Carry Speed",
			Min = 80,
			Max = 115,
			Default = 100,
			Increment = 1,
			Unit = "%",
			Callback = function(carryPercent)
				saeApi.SafeCarry.CarryScale = math.clamp(tonumber(carryPercent) or 100, 80, 115) / 100
			end,
		})

		saeApi.SafeCarry.StopsHandle = stealTuningSection:CreateSlider({
			Name = "Delivery Steps",
			Note = "Delivery Stop: stops on the way home. 3 is recommended; fewer steps is possible but the chance it works drops (1 = no stop)",
			Min = 1,
			Max = 6,
			Default = 3,
			Increment = 1,
			Callback = function(stopsValue)
				local previous = saeApi.SafeCarry.Stops or 3
				local v = math.clamp(math.floor(tonumber(stopsValue) or 3), 1, 6)
				saeApi.SafeCarry.Stops = v

				if v <= 2 and v < previous and LinkhiveLib.ParticlesOn and LinkhiveLib.RiskBadge then
					LinkhiveLib.RiskBadge("DELIVERY STEPS: " .. v .. " - RISKY",
						"Fewer stops is faster, but the server can reject the delivery, pull you back, or the guard can send the egg back to its nest. 3 is the safe value.", 10)
				end
			end,
		})

		saeApi.GoMethod = {
			Names = { "Run", "Fly", "Teleport" },
			Current = CTN_NO_VIRTUALIZE(function()
				return saeApi.SafeCarry.GoMethod or "Teleport"
			end),
			Active = CTN_NO_VIRTUALIZE(function()
				return saeApi.GoEffective or saeApi.SafeCarry.GoMethod or "Teleport"
			end),
			Pick = CTN_NO_VIRTUALIZE(function(eggEntry)
				local sc = saeApi.SafeCarry
				local method = sc.GoMethod or "Teleport"
				saeApi.GoEffective = nil
				return method
			end),
			Apply = CTN_NO_VIRTUALIZE(function(name)
				local sc = saeApi.SafeCarry

				if not table.find(saeApi.GoMethod.Names, name) then
					name = "Teleport"
				end
				sc.GoMethod = name
				saeApi.GoEffective = nil
				sc.RunHeight = (name == "Fly") and 50 or 0
				sc.Teleport = name == "Teleport"

				local handle = sc.GoHandle
				if handle and type(handle.Set) == "function" then
					pcall(handle.Set, handle, name, false)
				end
			end),
		}

		saeApi.SafeCarry.Cap = CTN_NO_VIRTUALIZE(function(ratio)
			return math.min(ratio, 1.15)
		end)

		saeApi.NoticeLib = LinkhiveLib

		local TweenService = game:GetService("TweenService")
		local stealCoverGui = nil
		local stealCoverBg = nil
		local stealCoverTitleLabel = nil
		local stealCoverSubLabel = nil
		local stealCoverStatusLabel = nil
		local stealCoverGen = 0

		local hideStealCover = CTN_NO_VIRTUALIZE(function()
			stealCoverGen += 1
			local curGen = stealCoverGen
			local currentGui = stealCoverGui
			local currentBg = stealCoverBg
			local currentTitle = stealCoverTitleLabel
			local currentSub = stealCoverSubLabel
			local currentStatus = stealCoverStatusLabel

			if not currentGui or not currentGui.Parent then
				stealCoverGui = nil
				stealCoverBg = nil
				stealCoverTitleLabel = nil
				stealCoverSubLabel = nil
				stealCoverStatusLabel = nil
				return
			end

			pcall(function()
				local tInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				if currentBg then TweenService:Create(currentBg, tInfo, { BackgroundTransparency = 1 }):Play() end
				if currentTitle then TweenService:Create(currentTitle, tInfo, { TextTransparency = 1 }):Play() end
				if currentSub then TweenService:Create(currentSub, tInfo, { TextTransparency = 1 }):Play() end
				if currentStatus then TweenService:Create(currentStatus, tInfo, { TextTransparency = 1 }):Play() end
			end)

			task.delay(0.3, function()
				if stealCoverGen == curGen then
					if currentGui then
						pcall(function() currentGui:Destroy() end)
					end
					if stealCoverGui == currentGui then
						stealCoverGui = nil
						stealCoverBg = nil
						stealCoverTitleLabel = nil
						stealCoverSubLabel = nil
						stealCoverStatusLabel = nil
					end
				end
			end)
		end)

		--!mv:omit
		local stealCoverStage = 1

		local setStealCoverStatus = CTN_NO_VIRTUALIZE(function(stageOrText)
			if stealCoverStatusLabel then
				pcall(function()
					local s = tostring(stageOrText or ""):lower()
					if s == "safe" or s == "drop" or s == "3" or s:find("safe") or s:find("drop") then
						stealCoverStage = 3
					elseif s == "steal" or s == "prompt" or s == "grab" or s == "2" or s:find("steal") or s:find("prompt") then
						stealCoverStage = math.max(stealCoverStage, 2)
					elseif s == "teleport" or s == "going" or s == "1" then
						if stealCoverStage < 2 then
							stealCoverStage = 1
						end
					end
					local s1 = stealCoverStage == 1 and '<font color="#FFFFFF"><b>Teleporting to the egg...</b></font>' or '<font color="#777777">Teleporting to the egg...</font>'
					local s2 = stealCoverStage == 2 and '<font color="#FFFFFF"><b>Stealing the egg...</b></font>' or '<font color="#777777">Stealing the egg...</font>'
					local s3 = stealCoverStage == 3 and '<font color="#FFFFFF"><b>Bringing to the safe zone...</b></font>' or '<font color="#777777">Bringing to the safe zone...</font>'
					stealCoverStatusLabel.Text = s1 .. ' <font color="#444444">|</font> ' .. s2 .. ' <font color="#444444">|</font> ' .. s3
				end)
			end
		end)

		local getEggPetName = CTN_NO_VIRTUALIZE(function(egg)
			if type(egg) == "table" then
				if egg.Category and tostring(egg.Category) ~= "" and tostring(egg.Category) ~= "nil" then
					return tostring(egg.Category)
				end
				if egg.Name and tostring(egg.Name) ~= "" and tostring(egg.Name) ~= "nil" then
					return tostring(egg.Name)
				end
			end
			return "Egg"
		end)

		local showStealCover = CTN_NO_VIRTUALIZE(function(petName)
			stealCoverGen += 1
			local curGen = stealCoverGen
			stealCoverStage = 1
			local nameText = "Stealing " .. tostring(petName or "Egg") .. "..."

			if stealCoverGui and stealCoverGui.Parent and stealCoverBg then
				if stealCoverTitleLabel then
					stealCoverTitleLabel.Text = nameText
				end
				setStealCoverStatus("teleport")
				pcall(function()
					local tInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					TweenService:Create(stealCoverBg, tInfo, { BackgroundTransparency = 0 }):Play()
					if stealCoverTitleLabel then TweenService:Create(stealCoverTitleLabel, tInfo, { TextTransparency = 0 }):Play() end
					if stealCoverSubLabel then TweenService:Create(stealCoverSubLabel, tInfo, { TextTransparency = 0 }):Play() end
					if stealCoverStatusLabel then TweenService:Create(stealCoverStatusLabel, tInfo, { TextTransparency = 0 }):Play() end
				end)
				return
			end

			if stealCoverGui then
				pcall(function() stealCoverGui:Destroy() end)
				stealCoverGui = nil
			end

			local screen = Instance.new("ScreenGui")
			screen.Name = "LinkHiveStealCover"
			screen.IgnoreGuiInset = true
			screen.ResetOnSpawn = false
			screen.DisplayOrder = 10
			stealCoverGui = screen

			local bg = Instance.new("Frame")
			bg.Name = "Background"
			bg.Size = UDim2.fromScale(1, 1)
			bg.Position = UDim2.fromScale(0, 0)
			bg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			bg.BackgroundTransparency = 1
			bg.BorderSizePixel = 0
			bg.Active = false
			bg.Parent = screen
			stealCoverBg = bg

			local centerFrame = Instance.new("Frame")
			centerFrame.Name = "CenterContainer"
			centerFrame.Size = UDim2.new(1, -40, 0, 100)
			centerFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			centerFrame.Position = UDim2.fromScale(0.5, 0.5)
			centerFrame.BackgroundTransparency = 1
			centerFrame.Parent = bg

			local list = Instance.new("UIListLayout")
			list.FillDirection = Enum.FillDirection.Vertical
			list.HorizontalAlignment = Enum.HorizontalAlignment.Center
			list.VerticalAlignment = Enum.VerticalAlignment.Center
			list.SortOrder = Enum.SortOrder.LayoutOrder
			list.Padding = UDim.new(0, 8)
			list.Parent = centerFrame

			local title = Instance.new("TextLabel")
			title.Name = "TitleLabel"
			title.LayoutOrder = 1
			title.Size = UDim2.new(1, 0, 0, 32)
			title.BackgroundTransparency = 1
			title.Font = Enum.Font.GothamBold
			title.TextSize = 22
			title.TextColor3 = Color3.fromRGB(255, 255, 255)
			title.Text = nameText
			title.TextTransparency = 1
			title.TextXAlignment = Enum.TextXAlignment.Center
			title.Parent = centerFrame
			stealCoverTitleLabel = title

			local sub = Instance.new("TextLabel")
			sub.Name = "SubLabel"
			sub.LayoutOrder = 2
			sub.Size = UDim2.new(1, 0, 0, 24)
			sub.BackgroundTransparency = 1
			sub.Font = Enum.Font.Gotham
			sub.TextSize = 13
			sub.TextColor3 = Color3.fromRGB(160, 160, 170)
			sub.Text = "If the steal failed, your account stats were too low. or your ping were too high."
			sub.TextTransparency = 1
			sub.TextWrapped = true
			sub.TextXAlignment = Enum.TextXAlignment.Center
			sub.Parent = centerFrame
			stealCoverSubLabel = sub

			local statusLabel = Instance.new("TextLabel")
			statusLabel.Name = "StatusLabel"
			statusLabel.Size = UDim2.new(1, -40, 0, 30)
			statusLabel.AnchorPoint = Vector2.new(0.5, 1)
			statusLabel.Position = UDim2.new(0.5, 0, 1, -40)
			statusLabel.BackgroundTransparency = 1
			statusLabel.Font = Enum.Font.GothamMedium
			statusLabel.TextSize = 13
			statusLabel.TextColor3 = Color3.fromRGB(180, 180, 190)
			statusLabel.TextTransparency = 1
			statusLabel.RichText = true
			statusLabel.Text = '<font color="#FFFFFF"><b>Teleporting to the egg...</b></font> <font color="#444444">|</font> <font color="#777777">Stealing the egg...</font> <font color="#444444">|</font> <font color="#777777">Bringing to the safe zone...</font>'
			statusLabel.TextXAlignment = Enum.TextXAlignment.Center
			statusLabel.Parent = bg
			stealCoverStatusLabel = statusLabel
			stealCoverStage = 1
			setStealCoverStatus("teleport")

			local targetParent = nil
			if typeof(gethui) == "function" then
				pcall(function() targetParent = gethui() end)
			end
			if not targetParent then
				pcall(function() targetParent = game:GetService("CoreGui") end)
			end
			if not targetParent and localPlayer then
				targetParent = localPlayer:FindFirstChildOfClass("PlayerGui")
			end
			if not targetParent then
				pcall(function()
					local lp = game:GetService("Players").LocalPlayer
					if lp then targetParent = lp:FindFirstChildOfClass("PlayerGui") end
				end)
			end
			screen.Parent = targetParent
			stealCoverGui = screen

			pcall(function()
				local tInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				TweenService:Create(bg, tInfo, { BackgroundTransparency = 0 }):Play()
				TweenService:Create(title, tInfo, { TextTransparency = 0 }):Play()
				TweenService:Create(sub, tInfo, { TextTransparency = 0 }):Play()
				TweenService:Create(statusLabel, tInfo, { TextTransparency = 0 }):Play()
			end)
		end)

		saeApi.HideStealCover = hideStealCover
		saeApi.SetStealCoverStatus = setStealCoverStatus
		saeApi.ShowStealCover = showStealCover
		saeApi.GetEggPetName = getEggPetName
		pcall(function() (typeof(getgenv) == "function" and getgenv() or _G).saeApi = saeApi end)

		saeApi.Method = {
			Names = { "Normal", "Blatant", "Delivery Stop", "Instant Steal" },
			Current = CTN_NO_VIRTUALIZE(function()
				local sc = saeApi.SafeCarry

				if sc.InstantSteal then
					return "Instant Steal"
				end

				if sc.Yslem then
					return "Blatant"
				end

				if sc.LineDrop then
					return "Delivery Stop"
				end
				return "Normal"
			end),
			Apply = CTN_NO_VIRTUALIZE(function(name)
				local sc = saeApi.SafeCarry
				local ag = saeApi.AntiGuard

				if not table.find(saeApi.Method.Names, name) then
					name = "Blatant"
				end

				saeApi.MethodApplying = true
				sc.InstantSteal = name == "Instant Steal"
				sc.Yslem = name == "Blatant"
				sc.Relay = name == "Blatant"
				sc.StopMode = name == "Delivery Stop"
				sc.LineDrop = name == "Delivery Stop"

				if name == "Blatant" then
					saeApi.GoMethod.Apply("Teleport")
				end
				sc.Teleport = sc.GoMethod == "Teleport"
				sc.HopStop = 48
				sc.SnapPickup = false

				if name == "Blatant" and saeApi.GoMethod.Current() == "Fly" then
					saeApi.GoMethod.Apply("Run")
				end
				sc.SpeedJitter = sc.LineDrop and 0 or 0.08

				if name ~= "Normal" then
					local handle = ag.Handle

					if handle and type(handle.Set) == "function" then
						pcall(handle.Set, handle, false)
					end
					ag.Enabled = false
				end

				local methodHandle = sc.MethodHandle

				if methodHandle and type(methodHandle.Set) == "function" then
					pcall(methodHandle.Set, methodHandle, name, false)
				end
				saeApi.MethodApplying = false

				if name ~= "Normal" and LinkhiveLib and LinkhiveLib.Banner then
					LinkhiveLib.Banner(name .. ": max 115%, faster = bug", 5)
				end

				if ag.Render and saeApi.UiDefer then
					saeApi.UiDefer(function()
						pcall(ag.Render, false)
					end)
				end

				if saeApi.StealPanelSync then
					pcall(saeApi.StealPanelSync)
				end
			end),
		}

		LinkhiveLib.TripStatus = function()
			local now = os.clock()
			local sc = saeApi.SafeCarry

			if sc.LastFailed and now - sc.LastFailed < 3 and sc.LastFailed > (sc.LastDelivered or 0) then
				return 1, "fail"
			end

			if sc.LastDelivered and now - sc.LastDelivered < 2 then
				return 1, "done"
			end
			local trip = saeApi.Trip

			if trip and now - (trip.At or 0) < 1.5 then
				return trip.Progress or 0, "run"
			end

			if saeApi.Steal.Carrying then
				return 0.03, "run"
			end
			return nil
		end

		saeApi.SafeCarry.TpFpsCap = true

		saeApi.SafeCarry.DipHigh = 50
		saeApi.SafeCarry.DipLow = 40
		saeApi.UserFpsCap = nil
		saeApi.DipValues = CTN_NO_VIRTUALIZE(function()
			local sc = saeApi.SafeCarry
			local high = math.clamp(math.floor(tonumber(sc.DipHigh) or 50), 40, 240)
			local low = math.clamp(math.floor(tonumber(sc.DipLow) or 40), 40, high)
			return high, low
		end)
		local pingLast = 0
		saeApi.DipInterval = CTN_NO_VIRTUALIZE(function()
			do
				local ok, value = pcall(function()
					return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
				end)
				pingLast = ok and tonumber(value) or 0
			end
			if pingLast <= 200 then
				return 0.2
			end
			return math.clamp(pingLast / 1000, 0.2, 1)
		end)
		saeApi.RestoreFps = CTN_NO_VIRTUALIZE(function()
			if type(setfpscap) ~= "function" then
				return
			end
			local user = tonumber(saeApi.UserFpsCap)
			local normal = user ~= nil and math.clamp(math.floor(user), 0, 1000) or 240
			pcall(setfpscap, normal)
		end)
		saeApi.ServerSyncDelay = CTN_NO_VIRTUALIZE(function(base)
			local ping, fps = 0.1, 60
			pcall(function()
				ping = localPlayer:GetNetworkPing()
			end)
			pcall(function()
				fps = workspace:GetRealPhysicsFPS()
			end)
			return math.clamp(base + ping + 2 / math.max(fps, 10) + saeApi.PingLag() + (saeApi.DropExtra or 0), base, 1.8)
		end)
		saeApi.HoldForServer = CTN_NO_VIRTUALIZE(function(base, keep, cancel)
			local need = saeApi.ServerSyncDelay(base)
			local waited, frames = 0, 0
			while (waited < need or frames < 3) and waited < need + 0.3 do
				if cancel and cancel() then
					return
				end
				local r = saeApi.Root()
				if r then
					pcall(function()
						r.AssemblyLinearVelocity = Vector3.zero
						r.AssemblyAngularVelocity = Vector3.zero
					end)
				end
				if keep then
					keep()
				end
				waited += RunService.Heartbeat:Wait()
				frames += 1
			end
		end)

		saeApi.HoldForDrop = CTN_NO_VIRTUALIZE(function(base, isOff, fix, cancel, keep)
			local need = saeApi.ServerSyncDelay(base)
			local total, calm, steady = 0, 0, 0
			while total < need + 0.8 and (calm < need or steady < 3) do
				if cancel and cancel() then
					return false
				end
				local r = saeApi.Root()
				if r then
					if isOff(r) then
						calm, steady = 0, 0
						pcall(fix)
					else
						steady += 1
					end
					pcall(function()
						r.AssemblyLinearVelocity = Vector3.zero
						r.AssemblyAngularVelocity = Vector3.zero
					end)
				end
				if keep then
					keep()
				end
				local dt = RunService.Heartbeat:Wait()
				total += dt
				calm += dt
			end
			return calm >= need and steady >= 3
		end)

		saeApi.PingLag = CTN_NO_VIRTUALIZE(function()
			local now = os.clock()
			if now - (saeApi.PingLagAt or 0) > 0.5 then
				saeApi.PingLagAt = now
				local rtt = 0
				local ok, value = pcall(function()
					return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() / 1000
				end)
				if ok and type(value) == "number" then
					rtt = value
				else
					pcall(function()
						rtt = localPlayer:GetNetworkPing() * 2
					end)
				end
				saeApi.PingLagValue = (saeApi.PingLagValue or rtt) * 0.7 + rtt * 0.3
			end
			local extra = tonumber(saeApi.SafeCarry.PingExtra) or 0
			return math.clamp((saeApi.PingLagValue or 0) - 0.1, 0, 0.8) + extra
		end)

		saeApi.SafeCarry.GoHandle = autoStealSection:CreateDropdown({
			Name = "Go Method",
			Note = "How you reach the egg: Run (on the ground), Fly (above the ground), or Teleport (instant reposition with anticheat recovery)",
			Options = saeApi.GoMethod.Names,
			Default = "Teleport",
			Callback = function(goMethodName)
				if table.find(saeApi.GoMethod.Names, goMethodName) and saeApi.GoMethod.Current() ~= goMethodName then
					saeApi.GoMethod.Apply(goMethodName)
				end
			end,
		})

		saeApi.SafeCarry.MethodHandle = autoStealSection:CreateDropdown({
			Name = "Delivery Method",
			Note = "Blatant (https://afkar.fyi/script/199294bahlil) / Normal (walk) / Delivery Stop / Instant Steal",
			Options = saeApi.Method.Names,
			Default = "Blatant",
			Callback = function(deliveryMethodName)
				if saeApi.MethodReady and table.find(saeApi.Method.Names, deliveryMethodName) and saeApi.Method.Current() ~= deliveryMethodName then
					saeApi.Method.Apply(deliveryMethodName)
				end
			end,
		})

		saeApi.SafeCarry.RedoHandle = autoStealSection:CreateSlider({
			Name = "Semi Redo Distance",
			Note = "Semi TP: if the egg ends up this many studs or more from the safe zone (the guard sent it back, someone took it), teleport to it again instead of trying to bring it home from there. 0 turns it off",
			Min = 0,
			Max = 2500,
			Default = 150,
			Increment = 10,
			Unit = " studs",
			Callback = function(studs)
				saeApi.SafeCarry.RedoStuds = math.clamp(tonumber(studs) or 150, 0, 2500)
			end,
		})

		saeApi.SafeCarry.PingHandle = autoStealSection:CreateSlider({
			Name = "Extra Ping Delay",
			Note = "The wait between the last hop to the safe zone and dropping the egg already grows with your ping, and so do hops and landings. Raise this if the egg still drops at the wrong spot or is not taken; it adds directly to those waits",
			Min = 0,
			Max = 500,
			Default = 0,
			Increment = 25,
			Unit = "ms",
			Callback = function(ms)
				saeApi.SafeCarry.PingExtra = math.clamp((tonumber(ms) or 0) / 1000, 0, 0.5)
			end,
		})

		saeApi.MethodReady = true

		saeApi.PostClone = function()
			saeApi.DropClone()
			local character = localPlayer.Character
			if not character then
				return
			end
			local was = character.Archivable
			character.Archivable = true
			local copy = character:Clone()
			character.Archivable = was

			if copy then
				for _, d in ipairs(copy:GetDescendants()) do
					if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") then
						pcall(function()
							d:Destroy()
						end)
					elseif d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanTouch = false
						d.CanQuery = false
					end
				end

				copy.Name = "Clone"
				copy.Parent = workspace
				saeApi.StealClone = copy
			end
		end

		saeApi.ClearClones = CTN_NO_VIRTUALIZE(function()
			if LinkhiveLib.ReleaseCamera and not (LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen()) then
				pcall(LinkhiveLib.ReleaseCamera)
			end
			pcall(saeApi.DropClone)
		end)

		saeApi.DropClone = function()
			local copy = saeApi.StealClone
			saeApi.StealClone = nil

			if copy then
				pcall(function()
					copy:Destroy()
				end)
			end
		end

		saeApi.SafeCarry.CarryFps = 35
		saeApi.CarryCap = {
			Active = false,
			On = function(fps)
				local cap = saeApi.CarryCap
				if cap.Active or type(setfpscap) ~= "function" then
					return
				end
				cap.Active = true
				cap.At = os.clock()
				cap.Pulse = fps == "pulse"
				if fps == "pulse" then
					cap.Gen = (cap.Gen or 0) + 1
					local mine = cap.Gen

					task.spawn(function()
						local high = true
						local step = saeApi.DipInterval()

						while cap.Active and cap.Gen == mine do
							local dipHigh, dipLow = saeApi.DipValues()
							pcall(setfpscap, high and dipHigh or dipLow)
							high = not high
							task.wait(step)
						end
					end)
				else
					pcall(setfpscap, math.clamp(math.floor(tonumber(fps) or tonumber(saeApi.SafeCarry.CarryFps) or 35), 5, 240))
				end
				task.delay(60, function()
					if cap.Active and os.clock() - cap.At >= 59 then
						cap.Off()
					end
				end)
			end,
			Off = function()
				local cap = saeApi.CarryCap
				if not cap.Active then
					return
				end
				cap.Active = false
				saeApi.RestoreFps()
			end,
		}

		LinkhiveLib.OnRefFps = function(ref)
			local sc = saeApi.SafeCarry

			if sc.CarryFpsUser then
				return
			end
			local v = math.clamp(math.floor(ref * 35 / 60 + 0.5), 5, 240)
			sc.CarryFps = v
			local handle = sc.CarryFpsHandle

			if handle and type(handle.Set) == "function" then
				pcall(handle.Set, handle, v, false)
			end
		end

		do
			local A = {
				Enabled = false,
				Detail = 2,
				Active = false,
				Events = {},
				Meta = {},
				T0 = 0,
				RelocateAt = 0,
				ImpulseAt = 0,
				Last = nil,
				Run = 0,
				SetQueue = nil,
				CopyNext = nil,
			}
			saeApi.Analyzer = A

			local ser; ser = CTN_NO_VIRTUALIZE(function(v, depth)
				depth = depth or 0
				local t = typeof(v)

				if t == "number" then
					return tostring(math.floor(v * 1000 + 0.5) / 1000)
				elseif t == "string" then
					return '"' .. (#v > (A.Detail >= 3 and 200 or 48) and (string.sub(v, 1, A.Detail >= 3 and 200 or 48) .. '~') or v) .. '"'
				elseif t == "boolean" or t == "nil" then
					return tostring(v)
				elseif t == "Vector2" then
					return string.format("(%.2f, %.2f)", v.X, v.Y)
				elseif t == "Vector3" then
					return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
				elseif t == "CFrame" then
					local p = v.Position
					return string.format("CF(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
				elseif t == "Instance" then
					return v.ClassName .. ":" .. v.Name
				elseif t == "table" then
					if depth >= (A.Detail >= 2 and 2 or 1) then
						return "{...}"
					end
					local parts, n = {}, 0

					for k, val in pairs(v) do
						n += 1

						if n > (A.Detail == 1 and 8 or (A.Detail == 2 and 16 or 30)) then
							parts[#parts + 1] = "..."
							break
						end
						parts[#parts + 1] = tostring(k) .. "=" .. ser(val, depth + 1)
					end

					table.sort(parts)
					return "{" .. table.concat(parts, ", ") .. "}"
				end
				return t
			end)
			A.Ser = ser

			A.GuardObjects = function()
				local list = {}
				local seen = {}

				local consider = CTN_JIT(function(inst)
					if seen[inst] then
						return
					end

					if inst:IsA("Model") then
						local lower = string.lower(inst.Name)

						if inst:GetAttribute("GuardState") ~= nil or string.find(lower, "guard", 1, true) or string.find(lower, "sentry", 1, true) then
							seen[inst] = true
							list[#list + 1] = inst
						end
					end
				end)

				for _, child in ipairs(workspace:GetChildren()) do
					consider(child)

					if child:IsA("Folder") then
						for _, inner in ipairs(child:GetChildren()) do
							consider(inner)
						end
					end
				end

				local world = workspace:FindFirstChild("World")

				if world then
					for _, name in ipairs({ "Sentries", "Guards" }) do
						local folder = world:FindFirstChild(name)

						if folder then
							for _, inner in ipairs(folder:GetDescendants()) do
								consider(inner)
							end
						end
					end
				end

				return list
			end

			A.Island = CTN_NO_VIRTUALIZE(function()
				local area = saeApi.Steal.CarryAreaId

				if type(area) ~= "string" or area == "" then
					area = localPlayer:GetAttribute("AreaId")
				end
				return type(area) == "string" and area ~= "" and area or "unknown"
			end)

			A.Event = CTN_NO_VIRTUALIZE(function(name, data)
				if not A.Active or #A.Events >= (A.Detail == 1 and 120 or (A.Detail == 2 and 300 or 600)) then
					return
				end
				A.Events[#A.Events + 1] = string.format("[%6.2f] %s %s", os.clock() - A.T0, name, data ~= nil and ser(data) or "")
			end)

			local copy = CTN_JIT(function(text)
				local fn = setclipboard or toclipboard
				if type(fn) == "function" then
					return pcall(fn, text)
				end
				return false
			end)
			A.Copy = copy

			A.Begin = function(method, ladder)
				A.Run += 1
				local run = A.Run
				A.Active = true
				A.T0 = os.clock()
				A.Events = {}
				local root = saeApi.Root()
				local home = nil

				if type(saeApi.StealHome) == "function" then
					local ok, value = pcall(saeApi.StealHome)
					home = ok and value or nil
				end

				local sc = saeApi.SafeCarry
				local meta = {}
				meta[#meta + 1] = os.date("%H:%M:%S") .. " place " .. tostring(game.PlaceId) .. (A.Detail >= 2 and (" job " .. tostring(game.JobId)) or "")
				local exName = "?"

				if typeof(identifyexecutor) == "function" then
					local okExec, nameExec = pcall(identifyexecutor)
					exName = okExec and tostring(nameExec) or "?"
				end

				meta[#meta + 1] = "exec: " .. exName
				meta[#meta + 1] = "island: " .. A.Island() .. " / me: " .. tostring(localPlayer:GetAttribute("AreaId"))
				meta[#meta + 1] = "egg: " .. tostring(sc.Category) .. " x" .. tostring(sc.Mult)
				meta[#meta + 1] = "method: " .. tostring(method) .. " " .. table.concat(ladder or {}, ">")
				meta[#meta + 1] = string.format("ws %s root %s home %s", tostring(saeApi.WalkSpeed()), root and ser(root.Position) or "?", home and ser(home) or "?")

				if root and home then
					meta[#meta + 1] = string.format("dist %.0f", (root.Position - home).Magnitude)
				end

				local line = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				line = line and line:FindFirstChild("Areas")
				line = line and line:FindFirstChild("SeparationLine")
				meta[#meta + 1] = "line: " .. (line and line:IsA("BasePart") and ser(line.Position) or "none")
				meta[#meta + 1] = "AG: " .. tostring(saeApi.AntiGuard.Enabled) .. " " .. tostring(type(saeApi.AntiGuard.ProfileName) == "function" and select(2, pcall(saeApi.AntiGuard.ProfileName)) or "?")
				local guards = tbl.Guards
				local entry = type(guards) == "table" and type(guards.Directory) == "table" and guards.Directory[tostring(saeApi.Steal.CarryAreaId)] or nil
				meta[#meta + 1] = A.Detail >= 2 and ("guard: " .. ser(entry)) or ("guard ws: " .. tostring(type(entry) == "table" and entry.WalkSpeed or "?"))

				local keys = { "LineDrop", "StopMode", "Stops", "Hops", "HopRatio", "HopGap", "HopLift", "DirectBudget", "DirectMargin", "LineWait", "CarryRatio", "Height" }
				local cfg = {}

				if A.Detail >= 3 then
					for k, v in pairs(sc) do
						local t = type(v)

						if t == "number" or t == "boolean" or t == "string" then
							cfg[#cfg + 1] = tostring(k) .. "=" .. ser(v)
						end
					end

					table.sort(cfg)
				else
					if A.Detail == 2 then
						for _, k in ipairs({ "StopTime", "FarFromLine", "CrossRatio", "CrossSpeed", "PickupSpeed", "HopStep", "HopStop", "DropDelay", "LineApproach", "ReJump", "RunSpeed", "CarryScale", "CarryFps" }) do
							keys[#keys + 1] = k
						end
					end

					for _, k in ipairs(keys) do
						cfg[#cfg + 1] = k .. "=" .. ser(sc[k])
					end
				end

				meta[#meta + 1] = "cfg: " .. table.concat(cfg, " ")
				A.Meta = meta
				A.Event("begin", method)

				task.spawn(function()
					local last = 0

					while A.Active and A.Run == run do
						task.wait(A.Detail == 1 and 1 or (A.Detail == 2 and 0.5 or 0.25))
						local r = saeApi.Root()
						local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")

						if r then
							local ping = 0
							pcall(function()
								ping = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
							end)
							A.Event("pos", string.format("%s v%.0f %s c=%s ag=%s %dms", ser(r.Position), r.AssemblyLinearVelocity.Magnitude, humanoid and string.gsub(tostring(humanoid:GetState()), "Enum.HumanoidStateType.", "") or "?", tostring(saeApi.Steal.Carrying), tostring(saeApi.AntiGuard.Busy), ping))
						end

						if os.clock() - last >= (A.Detail == 1 and 2 or 1) and r then
							last = os.clock()
							local found = {}

							for _, child in ipairs(A.GuardObjects()) do
								found[#found + 1] = { Name = child.Name, State = child:GetAttribute("GuardState") or "?", Dist = (child:GetPivot().Position - r.Position).Magnitude }
							end

							table.sort(found, function(x, y)
								return x.Dist < y.Dist
							end)

							local limit = A.Detail == 1 and 1 or (A.Detail == 2 and 3 or 8)

							for gi = 1, math.min(limit, #found) do
								local g = found[gi]
								A.Event("guard", string.format("%s %s %.0f", g.Name, tostring(g.State), g.Dist))
							end
						end
					end
				end)
			end

			A.Record = CTN_NO_VIRTUALIZE(function(island, level, ok)
				saeApi.MethodStats = saeApi.MethodStats or {}
				local byIsland = saeApi.MethodStats[island]

				if not byIsland then
					byIsland = {}
					saeApi.MethodStats[island] = byIsland
				end

				local s = byIsland[level]

				if not s then
					s = { Ok = 0, Fail = 0, Streak = 0, At = 0 }
					byIsland[level] = s
				end

				if ok then
					s.Ok += 1
					s.Streak = 0
				else
					s.Fail += 1
					s.Streak += 1
					s.At = os.clock()
				end
			end)

			A.Finish = function(ok, reason)
				if not A.Active then
					return
				end
				A.Event("end", { ok = ok, reason = reason })
				A.Active = false
				local out = { "Linkhive report: " .. (ok and "DELIVERED" or "FAILED") .. " (" .. tostring(reason) .. ") " .. string.format("%.1fs", os.clock() - A.T0) }

				for _, line in ipairs(A.Meta) do
					out[#out + 1] = line
				end

				out[#out + 1] = "--"

				for _, line in ipairs(A.Events) do
					out[#out + 1] = line
				end

				local parts = {}

				for island, levels in pairs(saeApi.MethodStats or {}) do
					for level, s in pairs(levels) do
						parts[#parts + 1] = string.format("%s/%s %d-%d", island, level, s.Ok, s.Fail)
					end
				end

				out[#out + 1] = "stats: " .. (#parts > 0 and table.concat(parts, ", ") or "-")
				local text = table.concat(out, "\n")

				local cap = A.Detail == 1 and 3200 or (A.Detail == 2 and 8000 or 24000)

				if #text > cap then
					text = string.sub(text, 1, math.floor(cap * 0.35)) .. "\n...\n" .. string.sub(text, -math.floor(cap * 0.62))
				end

				A.Last = text

				local tl = table.concat(A.Events, "\n")

				if #tl > 3400 then
					tl = "...\n" .. string.sub(tl, -3400)
				end

				A.LastTimeline = string.format("[timeline] %s (%s)\n%s", ok and "DELIVERED" or "FAILED", tostring(reason), tl)
				A.SetQueue(text, "report")

				if A.Enabled then
					A.CopyNext("report")
				end
			end

			A.Queues = { report = { Parts = {}, Next = 1, N = 4 }, scan = { Parts = {}, Next = 1, N = 5 } }

			A.SetQueue = function(text, which, forcedParts)
				local q = A.Queues[which or "report"]

				if which == "scan" then
					q.N = forcedParts or 5
				end
				text = string.gsub(text, "[^\n\32-\126]", "?")
				local target = math.max(1, math.ceil(#text / q.N))
				q.Parts = {}
				local current = {}
				local size = 0

				for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
					while #line > target * 2 do
						current[#current + 1] = string.sub(line, 1, target)
						line = string.sub(line, target + 1)
						q.Parts[#q.Parts + 1] = table.concat(current, "\n")
						current = {}
						size = 0
					end

					current[#current + 1] = line
					size += #line + 1

					if size >= target and #q.Parts < q.N - 1 then
						q.Parts[#q.Parts + 1] = table.concat(current, "\n")
						current = {}
						size = 0
					end
				end

				q.Parts[#q.Parts + 1] = table.concat(current, "\n")

				while #q.Parts < q.N do
					q.Parts[#q.Parts + 1] = "(end)"
				end

				while #q.Parts > q.N do
					q.Parts[q.N] = q.Parts[q.N] .. "\n" .. table.remove(q.Parts)
				end

				q.Next = 1
			end

			A.CopyNext = function(which)
				which = which or "report"
				local q = A.Queues[which]
				local label = which == "scan" and "scan" or "report"

				if #q.Parts == 0 then
					pcall(saeApi.Notify, "Analyzer", "No " .. label .. " yet")
					return false
				end

				if q.Next > q.N then
					q.Next = 1
				end

				local k = q.Next
				local ok = copy(string.format("[%s %d/%d]\n%s", label, k, q.N, q.Parts[k]))

				if not ok then
					pcall(saeApi.Notify, "Analyzer", string.format("%s part %d/%d: copy FAILED, press again", label, k, q.N))
					return false
				end

				q.Next = k + 1

				if k < q.N then
					pcall(saeApi.Notify, "Analyzer", string.format("%s part %d/%d copied. Paste it, then press the same button", label, k, q.N))
				else
					pcall(saeApi.Notify, "Analyzer", string.format("%s part %d/%d copied. All parts done", label, q.N, q.N))
				end
				return true
			end

			local hook = CTN_JIT(function(name, fn)
				local remote = networking:FindFirstChild(name)

				if remote and remote:IsA("RemoteEvent") then
					local ok, connection = pcall(function()
						return remote.OnClientEvent:Connect(fn)
					end)

					if ok and connection then
						addCleanup(function()
							connection:Disconnect()
						end)
					end
				end
			end)

			hook("RE/Alerts/Raise", function(...)
				A.Event("alert", { ... })
			end)

			hook("RE/RigSync/Refresh", function(...)
				local args = { ... }
				local first = args[1]

				if (type(first) == "table" and first.Action == "Relocate") or (type(first) == "string" and first:find('"Action":"Relocate"', 1, true)) then
					A.RelocateAt = os.clock()
				end

				if type(first) == "table" and first.Action == "BeginImpulse" then
					A.ImpulseAt = os.clock()
				end

				A.Event("rigsync", args)
			end)

			hook("RE/EggWorld/FieldEggRedeemVerdict", function(...)
				A.Event("verdict", { ... })
			end)

			local eggState = tbl.EggState
			local carryChanged = type(eggState) == "table" and eggState.CarryChanged or nil

			if type(carryChanged) == "table" and type(carryChanged.Connect) == "function" then
				pcall(function()
					local connection = carryChanged:Connect(function(...)
						A.Event("carry", { ... })
					end)

					addCleanup(function()
						pcall(function()
							connection:Disconnect()
						end)
					end)
				end)
			end

			saeApi.MethodStats = {}

			local sc0 = saeApi.SafeCarry
			local Tune = { JumpCap = math.huge, JumpGap = 0.15, Jumped = nil, Ratio = 1.0, Min = 0.85, Max = 1.3, HopRatio = sc0.HopRatio, HopGap = sc0.HopGap, DefaultHopRatio = sc0.HopRatio, DefaultHopGap = sc0.HopGap }
			saeApi.Tune = Tune

			Tune.Apply = CTN_NO_VIRTUALIZE(function()
				local sc = saeApi.SafeCarry
				sc.EasyRatio = Tune.Ratio
				sc.HopRatio = Tune.HopRatio
				sc.HopGap = Tune.HopGap
			end)

			Tune.Learn = CTN_NO_VIRTUALIZE(function(mode, island, ok, rejected)
				local jumped = Tune.Jumped
				Tune.Jumped = nil

				if mode == "Instant TP" and jumped then
					if ok then
						Tune.JumpCap = math.min(1e6, math.max(Tune.JumpCap, jumped.Longest) * 1.3)
					elseif rejected then
						Tune.JumpCap = math.max(40, math.min(Tune.JumpCap, jumped.Longest) * 0.6)
						Tune.JumpGap = math.min(0.4, Tune.JumpGap + 0.05)
						A.Event("tune", string.format("jump cap %d, gap %.2f", Tune.JumpCap, Tune.JumpGap))
					end
					return
				end

				if ok then
					Tune.Ratio = math.min(Tune.Max, Tune.Ratio + 0.03)
					Tune.HopRatio = math.min(Tune.DefaultHopRatio, Tune.HopRatio + 0.05)
					Tune.HopGap = math.max(Tune.DefaultHopGap, Tune.HopGap - 0.01)
					return
				end

				if not rejected then
					return
				end

				if mode == "Normal" then
					Tune.Ratio = math.max(Tune.Min, Tune.Ratio - 0.05)
				else
					Tune.HopRatio = math.max(0.9, Tune.HopRatio - 0.15)
					Tune.HopGap = math.min(0.2, Tune.HopGap + 0.02)
				end
				A.Event("tune", string.format("hop %.2f every %.2fs, walk %.2f", Tune.HopRatio, Tune.HopGap, Tune.Ratio))
			end)
		end

		saeApi.AntiGuard.Handle = autoStealSection:CreateToggle({
			Name = "Anti Guard",
			Note = "Evade guard strikes when grabbing eggs",
			Default = false,
			Callback = function(antiGuardState)
				if type(antiGuardState) ~= "boolean" then
					antiGuardState = saeApi.Toggle(saeApi.AntiGuard.Handle, true)
				end

				saeApi.AntiGuard.Enabled = antiGuardState == true

				if saeApi.AntiGuard.Enabled and not saeApi.MethodApplying and saeApi.Method and saeApi.Method.Current() ~= "Normal" then
					saeApi.AntiGuard.Enabled = false
					pcall(saeApi.AntiGuard.Handle.Set, saeApi.AntiGuard.Handle, false)
					if saeApi.NoticeLib and saeApi.NoticeLib.Banner then
						pcall(saeApi.NoticeLib.Banner, "Anti Guard is off while " .. saeApi.Method.Current() .. " is selected", 4)
					end
				end

				if saeApi.StealPanelSync then
					pcall(saeApi.StealPanelSync)
				end

				if saeApi.AntiGuard.Render and saeApi.UiDefer then
					saeApi.UiDefer(function()
						pcall(saeApi.AntiGuard.Render, false)
					end)
				end
			end,
		})
		saeApi.AntiGuard.PanelHandle = saeApi.AntiGuard.Handle

		local stealPanelToggle = autoStealSection:CreateToggle({
			Name = "Steal Panel",
			Note = "Show or hide the Steal Panel window",
			Default = true,
			Callback = function(showPanel)
				if type(showPanel) ~= "boolean" then
					showPanel = true
				end
				if saeApi.OpenStealPanel then
					pcall(saeApi.OpenStealPanel, showPanel)
				end
			end,
		})
		saeApi.StealPanelToggle = stealPanelToggle

		local stealToggleRef = nil
		local str = "None"
		local str2 = "Idle"
		local flag2 = false
		local stealGeneration = 0
		local nextAttemptByUid = {}
		local attemptCooldown = 20
		local uid = nil
		local shouldCancelSteal

		shouldCancelSteal = CTN_NO_VIRTUALIZE(function(cancelUid)
			local external = saeApi.ExternalCancel
			if external and cancelUid == external.Token then
				return external.Cancel() == true
			end
			if cancelUid ~= stealGeneration then
				return true
			end
			if uid and forcedQueue[uid] then
				return false
			end
			return not saeApi.Toggle(stealToggleRef, false)
		end)

		local computeNextReset

		do
			local scheduledWakes = {}

			local scheduleWake = CTN_NO_VIRTUALIZE(function(wakeTime)
				if type(wakeTime) ~= "number" or scheduledWakes[wakeTime] then
					return
				end
				scheduledWakes[wakeTime] = true

				task.delay(math.max(0, wakeTime - workspace:GetServerTimeNow()) + 0.05, function()
					scheduledWakes[wakeTime] = nil
					scheduler.Wake()
				end)
			end)

			local lastNightAt = 0

			computeNextReset = CTN_NO_VIRTUALIZE(function()
				local areaEggCycle = tbl.AreaEggCycle
				if type(areaEggCycle) ~= "table" then
					return nil
				end

				local ok, result, result2, result3, result4 = pcall(function()
					local serverTimeNow = workspace:GetServerTimeNow()
					local nextResetTime = areaEggCycle.NextResetTime
					return serverTimeNow, areaEggCycle.IsNightPhase(serverTimeNow), areaEggCycle.NextNightTime(serverTimeNow), nextResetTime(serverTimeNow)
				end)

				if not ok or type(result4) ~= "number" then
					return nil
				end

				if result2 == true then
					lastNightAt = result4 + saeApi.WallOpenDelay()
					scheduleWake(lastNightAt)
					return lastNightAt, "night", result
				end

				if saeApi.WallSealed() then
					scheduleWake(result + 0.3)
					return math.max(lastNightAt, result), "wall", result
				end

				if type(result3) == "number" and result3 > result then
					scheduleWake(result3)
				end

				return nil
			end)
		end

		do
			local areaEggResetWall = tbl.AreaEggResetWall
			local changed = type(areaEggResetWall) == "table" and areaEggResetWall.Changed or nil

			if changed and type(changed.Connect) == "function" then
				local ok, result = pcall(function()
					return changed:Connect(function()
						scheduler.Wake()
					end)
				end)

				if ok and result then
					addCleanup(function()
						pcall(function()
							result:Disconnect()
						end)
					end)
				end
			end
		end

		local resetDelay = 8
		local priorUids = nil
		local snapshotDeadline = 0
		local isNightPending, resetSnapshot, isSnapshotSatisfied

		local getUidSet = CTN_NO_VIRTUALIZE(function(excludeFirstArea)
			local uidSet = {}
			local str3 = "FirstAreaEgg_" .. tostring(localPlayer.UserId)
			local eggState = tbl.EggState

			if type(eggState) == "table" and type(eggState.ReadFieldEggs) == "function" then
				task.spawn(function()
					local ok, result = pcall(eggState.ReadFieldEggs)

					if ok and type(result) == "table" and type(result.Records) == "table" then
						for _, record in pairs(result.Records) do
							local flag3 = type(record) == "table" and type(record.Uid) == "string"

							if flag3 then
								flag3 = not (excludeFirstArea and string.sub(record.Uid, 1, #str3) == str3)
							end

							if flag3 then
								uidSet[record.Uid] = true
							end
						end
					end
				end)
			end

			return uidSet
		end)

		isNightPending = function()
			if priorUids == nil then
				return false
			end

			if saeApi.IsNight() then
				return true
			end

			if snapshotDeadline == math.huge then
				snapshotDeadline = os.clock() + resetDelay
			end

			return false
		end

		resetSnapshot = CTN_NO_VIRTUALIZE(function()
			if priorUids and snapshotDeadline == math.huge then
				return
			end
			priorUids = getUidSet(true)
			snapshotDeadline = math.huge
			table.clear(forcedQueue)
			table.clear(cancelledUids)
			table.clear(priorityUids)
			table.clear(nextAttemptByUid)
			uid = nil
		end)

		isSnapshotSatisfied = CTN_NO_VIRTUALIZE(function()
			if not priorUids then
				return false
			end

			if os.clock() >= snapshotDeadline then
				priorUids = nil
				return false
			end
			local uidSetCheck = getUidSet()
			if next(uidSetCheck) == nil then
				return true
			end
			local flag3 = false
			local flag4 = false

			for k in pairs(uidSetCheck) do
				if priorUids[k] then
					flag3 = true
				else
					flag4 = true
				end
			end

			if not flag3 then
				priorUids = nil
				return false
			end
			return not flag4
		end)

		local buildStealList

		do
			local categoryInfo = CTN_NO_VIRTUALIZE(function(categoryArg)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag3 = type(directory) == "table" and directory[tostring(categoryArg)] or nil
				local rarity = type(flag3) == "table" and type(flag3.Rarity) == "table" and flag3.Rarity or nil
				local categoryInfoRec = {}

				local rName = type(flag3) == "table" and type(flag3.Rarity) == "table" and (flag3.Rarity.DisplayName or flag3.Rarity._id or flag3.Rarity.Name) or nil
				if rarity then
					rarity = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				categoryInfoRec.RarityNumber = rarity or 0
				categoryInfoRec.RarityName = rName or (rarity and rarityNames and rarityNames[rarity]) or "Unknown"
				categoryInfoRec.EarningRate = type(flag3) == "table" and tonumber(flag3.EarningRate) or 0
				return categoryInfoRec
			end)

			local mutationMultiplier = CTN_NO_VIRTUALIZE(function(mutationsArg)
				local mutations = tbl.Mutations

				if type(mutations) == "table" and type(mutations.EarningsFor) == "function" then
					local ok, result = pcall(mutations.EarningsFor, type(mutationsArg) == "table" and mutationsArg or {})
					if ok and type(result) == "number" then
						return result
					end
				end

				return 1
			end)

			local weightForScale = CTN_NO_VIRTUALIZE(function(weightCategory, weightScale)
				local eggRecords = tbl.EggRecords

				if type(eggRecords) == "table" and type(eggRecords.WeightKgForScale) == "function" then
					local ok, result = pcall(eggRecords.WeightKgForScale, weightCategory, weightScale)
					if ok and type(result) == "number" then
						return result
					end
				end

				return 0
			end)

			buildStealList = CTN_NO_VIRTUALIZE(function(includeAll, allowCarried)
				local records = nil
				local eggState = tbl.EggState

				if type(eggState) == "table" and type(eggState.ReadFieldEggs) == "function" then
					task.spawn(function()
						local ok, result = pcall(eggState.ReadFieldEggs)

						if ok and type(result) == "table" and type(result.Records) == "table" and next(result.Records) ~= nil then
							records = result.Records
						end
					end)
				end

				if not records then
					local rfEggWorldAskFieldEggSnapshot = networking:FindFirstChild("RF/EggWorld/AskFieldEggSnapshot")
					if not rfEggWorldAskFieldEggSnapshot or not rfEggWorldAskFieldEggSnapshot:IsA("RemoteFunction") then
						return {}
					end
					local ok, result = pcall(rfEggWorldAskFieldEggSnapshot.InvokeServer, rfEggWorldAskFieldEggSnapshot)
					records = ok and type(result) == "table" and result.Records or nil
				end

				if type(records) ~= "table" then
					return {}
				end
				local candidates = {}
				local presentUids = {}

				for _, record in pairs(records) do
					local uid2 = type(record) == "table" and record.Uid or nil

					if uid2 and record.State ~= "Claimed" then
						presentUids[uid2] = true
					end

					local flag3 = record.State == "Carried" and allowCarried == true and includeAll ~= true and not (saeApi.Steal.Carrying and uid2 == saeApi.Steal.CarryUid)
					local flag4

					if uid2 then
						flag4 = record.State == "Slot" or record.State == "Dropped" or flag3
					else
						flag4 = uid2
					end

					local forcedEntry = uid2 and forcedQueue[uid2] or nil
					local flag5 = uid2 and priorityUids[uid2] == true or false
					local flag6 = includeAll ~= true and flag and uid2 and indexEggValues[tostring(record.AssetCategory)] or nil
					local flag7 = includeAll ~= true and saeApi.Steal.RiftPriority == true and uid2 ~= nil and saeApi.Steal.RiftNeeds[tostring(record.AssetCategory)] == true
					local rawArea = type(record.AreaId) == "string" and record.AreaId or nil
					local eggPos = typeof(record.BottomCFrame) == "CFrame" and record.BottomCFrame.Position or nil
					local areaName = rawArea or (eggPos and islandForPosition(eggPos)) or "Forest"
					local isOutside = isOutsideArea(areaName, record)
					local areaAllowed = false
					if not isOutside then
						if not userCustomAreas then
							areaAllowed = true
						else
							areaAllowed = (rawArea and enabledAreas[rawArea] == true) or enabledAreas[areaName] == true
						end
					end
					local flag8 = (includeAll == true and not isOutside) or forcedEntry ~= nil or flag5 or flag7 or flag6 ~= nil or areaAllowed
					local flag9 = includeAll ~= true and forcedEntry == nil and cancelledUids[uid2] == true
					local flag10 = priorUids ~= nil and priorUids[uid2] == true
					flag4 = flag4 and typeof(record.BottomCFrame) == "CFrame"
					local flag11

					if flag4 then
						flag11 = (nextAttemptByUid[uid2] or 0) <= os.clock()
					else
						flag11 = flag4
					end

					if flag11 and flag8 and not flag9 and not flag10 then
						local candidateInfo = categoryInfo(record.AssetCategory)
						local str3 = tostring(record.AssetCategory)
						local flag12 = candidateInfo.RarityNumber >= n
						local flagRarity = next(targetRarities) == nil or targetRarities[candidateInfo.RarityName] == true
						local flag13 = next(targetCategories) == nil or targetCategories[str3] == true
						local candidateScale = tonumber(record.AssetScale) or 1
						local candidateMutationMult = mutationMultiplier(record.Mutations)
						local scaleWeight = candidateScale > 5 and (candidateScale / 5) ^ 1.2 * 19.637875755794113 or candidateScale ^ 1.85
						local flag14 = minStealValue <= 0 or candidateInfo.EarningRate * scaleWeight * candidateMutationMult >= minStealValue
						flag14 = flag12 and flagRarity and flag13 and flag14
						local flag15 = flag7 and not flag14 and not flag5 and forcedEntry == nil and flag6 == nil
						local lastSkip = includeAll ~= true and saeApi.SafeCarry.Unsafe({ Uid = uid2, Category = str3 })

						if lastSkip then
							forcedQueue[uid2] = nil
							priorityUids[uid2] = nil
							saeApi.SafeCarry.LastSkip = lastSkip
						elseif includeAll == true or forcedEntry or flag5 or flag7 or flag6 ~= nil or flag14 then
							table.insert(candidates, {
								Uid = uid2,
								Category = str3,
								Scale = candidateScale,
								State = record.State,
								Rarity = candidateInfo.RarityNumber,
								Weight = weightForScale(record.AssetCategory, candidateScale),
								Mutation = candidateMutationMult,
								Value = candidateInfo.EarningRate * scaleWeight * candidateMutationMult,
								CFrame = record.BottomCFrame,
								AreaId = tostring(record.AreaId),
								Rift = includeAll ~= true and flag7,
								RiftOnly = includeAll ~= true and flag15,
								Index = flag6,
								Forced = includeAll ~= true and forcedEntry and forcedEntry.At or nil,
								Priority = includeAll ~= true and flag5,
							})
						end
					end
				end

				if next(presentUids) ~= nil then
					for k in pairs(forcedQueue) do
						if not presentUids[k] then
							forcedQueue[k] = nil
						end
					end

					for k in pairs(priorityUids) do
						if not presentUids[k] then
							priorityUids[k] = nil
						end
					end

					for k in pairs(cancelledUids) do
						if not presentUids[k] then
							cancelledUids[k] = nil
						end
					end
				end

				table.sort(candidates, function(sortCandidateA, sortCandidateB)
					if sortCandidateA.Forced ~= nil ~= (sortCandidateB.Forced ~= nil) then
						return sortCandidateA.Forced ~= nil
					end

					if sortCandidateA.Forced and sortCandidateB.Forced and sortCandidateA.Forced ~= sortCandidateB.Forced then
						return sortCandidateA.Forced < sortCandidateB.Forced
					end

					if sortCandidateA.Priority ~= sortCandidateB.Priority then
						return sortCandidateA.Priority == true
					end

					if sortCandidateA.RiftOnly ~= sortCandidateB.RiftOnly then
						return sortCandidateB.RiftOnly == true
					end

					if sortCandidateA.Index ~= nil ~= (sortCandidateB.Index ~= nil) then
						return sortCandidateA.Index ~= nil
					end

					if sortCandidateA.Index and sortCandidateB.Index and sortCandidateA.Index ~= sortCandidateB.Index then
						return sortCandidateA.Index > sortCandidateB.Index
					end

					if stealPriority == stealPriorityOptions[2] and sortCandidateA.Weight ~= sortCandidateB.Weight then
						return sortCandidateA.Weight > sortCandidateB.Weight
					end

					if stealPriority == stealPriorityOptions[3] and sortCandidateA.Mutation ~= sortCandidateB.Mutation then
						return sortCandidateA.Mutation > sortCandidateB.Mutation
					end

					if stealPriority == stealPriorityOptions[4] and sortCandidateA.Value ~= sortCandidateB.Value then
						return sortCandidateA.Value > sortCandidateB.Value
					end

					if stealPriority == stealPriorityOptions[5] and sortCandidateA.Value ~= sortCandidateB.Value then
						return sortCandidateA.Value < sortCandidateB.Value
					end

					if sortCandidateA.Rarity ~= sortCandidateB.Rarity then
						return sortCandidateA.Rarity > sortCandidateB.Rarity
					end

					if sortCandidateA.Value ~= sortCandidateB.Value then
						return sortCandidateA.Value > sortCandidateB.Value
					end
					return tostring(sortCandidateA.Uid) < tostring(sortCandidateB.Uid)
				end)

				return candidates
			end)
		end

		local proximityLimit = 6
		local applyMove, haltRoot, detach, isRagdolled2, startTeleport

		do
			local teleportTarget = nil
			local connection = nil

			applyMove = CTN_NO_VIRTUALIZE(function(movePart, moveTarget, moveSpeed, moveDt, moveStateTable)
				local moveDelta = moveTarget - movePart.Position
				local magnitude = moveDelta.Magnitude
				local clampedDt = math.max(moveDt, 0.0041666666666666666)
				local vector = Vector3.zero

				if magnitude > 0.01 then
					vector = moveDelta.Unit * math.min(moveSpeed, magnitude / clampedDt)
				end

				local assemblyLinearVelocity = vector + Vector3.new(0, workspace.Gravity * clampedDt * 0.5, 0)

				if magnitude > 2 then
					if not moveStateTable.mark then
						moveStateTable.mark = magnitude
						moveStateTable.clock = 0
					end

					moveStateTable.clock = moveStateTable.clock + moveDt

					if moveStateTable.clock >= 0.4 then
						if moveStateTable.mark - magnitude < moveSpeed * 0.1 then
							pcall(function()
								movePart.CFrame = movePart.CFrame + moveDelta.Unit * math.min(magnitude, moveSpeed * clampedDt)
							end)
						end

						moveStateTable.mark = magnitude
						moveStateTable.clock = 0
					end
				else
					moveStateTable.mark = nil
				end

				pcall(function()
					movePart.AssemblyLinearVelocity = assemblyLinearVelocity
					movePart.AssemblyAngularVelocity = Vector3.zero
				end)

				return magnitude <= 0.5
			end)

			haltRoot = CTN_NO_VIRTUALIZE(function()
				local haltRootInst = saeApi.Root()

				if haltRootInst then
					pcall(function()
						haltRootInst.AssemblyLinearVelocity = Vector3.zero
						haltRootInst.AssemblyAngularVelocity = Vector3.zero
					end)
				end
			end)

			local connection2 = nil
			local moveState = {}

			detach = CTN_NO_VIRTUALIZE(function()
				teleportTarget = nil

				if connection then
					connection:Disconnect()
					connection = nil
				end

				if connection2 then
					connection2:Disconnect()
					connection2 = nil
				end
			end)

			isRagdolled2 = CTN_NO_VIRTUALIZE(function()
				local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
				return num ~= nil and num > workspace:GetServerTimeNow()
			end)

			local flag3 = false

			local alwaysTrue = CTN_NO_VIRTUALIZE(function()
				if flag3 then
					return true
				end
				return true
			end)

			local applyTeleportPose = CTN_NO_VIRTUALIZE(function(poseRoot, poseGoal)
				local rotation = poseRoot.CFrame.Rotation
				poseRoot.CFrame = CFrame.new(poseGoal) * rotation
				poseRoot.AssemblyLinearVelocity = Vector3.zero
				poseRoot.AssemblyAngularVelocity = Vector3.zero
			end)

			startTeleport = CTN_NO_VIRTUALIZE(function(teleportArg, teleportActive)
				teleportTarget = teleportArg
				flag3 = teleportActive == true
				if connection or not teleportArg then
					return
				end
				moveState = {}

				local function teleportBeat()
					if not teleportTarget or alwaysTrue() or isRagdolled2() or saeApi.AntiGuard.Busy then
						return
					end
					local teleportRoot = saeApi.Root()
					if not teleportRoot then
						return
					end

					pcall(applyTeleportPose, teleportRoot, teleportTarget)
				end
				connection = RunService.Heartbeat:Connect(teleportBeat)

				local function teleportPresim(deltaTime)
					if not teleportTarget or not alwaysTrue() or isRagdolled2() or saeApi.AntiGuard.Busy then
						return
					end
					local teleportRoot2 = saeApi.Root()

					if teleportRoot2 then
						applyMove(teleportRoot2, teleportTarget, 400, deltaTime, moveState)
					end
				end
				connection2 = RunService.PreSimulation:Connect(teleportPresim)
			end)
		end

		addCleanup(detach)
		local stopTeleport

		stopTeleport = CTN_NO_VIRTUALIZE(function()
			detach()
			saeApi.EndFlight()
			saeApi.GodMode(false)
			local character = localPlayer.Character
			character = character and character:FindFirstChildOfClass("Humanoid")

			if character then
				character.PlatformStand = false
			end
		end)

		local carryTimeout, isSlotClear, findCarryPrompt

		do
			local slotMargin = 1.5
			carryTimeout = 0.6

			local horizontalDistance = CTN_NO_VIRTUALIZE(function(distancePosA, distancePosB)
				local x = distancePosB.X
				return (Vector3.new(distancePosA.X, 0, distancePosA.Z) - Vector3.new(x, 0, distancePosB.Z)).Magnitude
			end)

			local getPivotPos = CTN_NO_VIRTUALIZE(function(pivotModel)
				local ok, result = pcall(function()
					return pivotModel:GetPivot().Position
				end)

				return ok and result or nil
			end)

			isSlotClear = CTN_NO_VIRTUALIZE(function(slotPart, slotExcludeName, slotTarget)
				local slotDistance = horizontalDistance(slotPart.Position, slotTarget)
				local areaEggSlotsClient = workspace:FindFirstChild("AreaEggSlotsClient")

				if areaEggSlotsClient then
					for _, child in ipairs(areaEggSlotsClient:GetChildren()) do
						if child:IsA("Model") and child.Name ~= slotExcludeName then
							local slotPivot = getPivotPos(child)
							if slotPivot and horizontalDistance(slotPivot, slotPart.Position) + slotMargin < slotDistance then
								return false
							end
						end
					end
				end

				for _, child in ipairs(workspace:GetChildren()) do
					if child:IsA("Model") and child.Name ~= slotExcludeName and #child.Name == 32 and child:FindFirstChild("Hitbox") then
						local worldPivot = getPivotPos(child)
						if worldPivot and horizontalDistance(worldPivot, slotPart.Position) + slotMargin < slotDistance then
							return false
						end
					end
				end

				return true
			end)

			saeApi.Steal.WrongEgg = CTN_NO_VIRTUALIZE(function(carryUid)
				local steal = saeApi.Steal
				if type(carryUid) ~= "string" or not steal.Carrying or steal.CarryUid == carryUid then
					return false
				end
				local eggState = tbl.EggState

				if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
					pcall(eggState.DropFieldEgg, "PlayerRequest")
				end

				local waitElapsed = 0

				while steal.Carrying and waitElapsed < 1 do
					waitElapsed += RunService.Heartbeat:Wait()
				end

				steal.Carrying = false
				steal.CarryUid = carryUid
				return true
			end)

			findCarryPrompt = CTN_NO_VIRTUALIZE(function(promptUid, promptTarget, promptMaxDistance)
				local scanMaxDistance = promptMaxDistance or 14
				local closestCarryAreaEgg = nil
				local closestPromptPart = nil

				for _, child in ipairs(workspace:GetChildren()) do
					if child.Name == "SmartPromptPart" and child:IsA("BasePart") then
						local carryAreaEgg = child:FindFirstChild("CarryAreaEgg")

						if carryAreaEgg and carryAreaEgg:IsA("ProximityPrompt") then
							local promptDistance = horizontalDistance(child.Position, promptTarget)

							if promptDistance < scanMaxDistance then
								scanMaxDistance = promptDistance
								closestCarryAreaEgg = carryAreaEgg
								closestPromptPart = child
							end
						end
					end
				end

				if not closestCarryAreaEgg or not closestPromptPart then
					return nil
				end

				if type(promptUid) == "string" and not isSlotClear(closestPromptPart, promptUid, promptTarget) then
					return nil
				end
				return closestCarryAreaEgg, closestPromptPart
			end)
		end

		local carryFieldEggByUid

		carryFieldEggByUid = CTN_NO_VIRTUALIZE(function(carryEggUid)
			local eggState = tbl.EggState

			if type(carryEggUid) == "string" and type(eggState) == "table" and type(eggState.CarryFieldEgg) == "function" then
				pcall(eggState.CarryFieldEgg, carryEggUid)
			end
		end)

		local waitForCorrectEgg

		do
			local currentCarryUid = CTN_NO_VIRTUALIZE(function()
				local carryUid = saeApi.Steal.CarryUid
				return type(carryUid) == "string" and carryUid or nil
			end)

			local carryUidMatches = CTN_NO_VIRTUALIZE(function(matchUid)
				local carryUid = currentCarryUid()
				if not carryUid or type(matchUid) ~= "string" then
					return true
				end
				return carryUid == matchUid
			end)

			local isUidInHand = CTN_NO_VIRTUALIZE(function(handUid)
				if type(handUid) ~= "string" then
					return false
				end
				local handRecords = buildStealList(false, true)
				if #handRecords == 0 then
					return true
				end

				for _, handRecord in ipairs(handRecords) do
					if handRecord.Uid == handUid then
						return true
					end
				end

				return false
			end)

			local releaseHeldEgg = CTN_NO_VIRTUALIZE(function(releasePlayer)
				local eggState = tbl.EggState

				if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
					pcall(eggState.DropFieldEgg, "PlayerRequest")
				end

				local releaseElapsed = 0

				while saeApi.Steal.Carrying and releaseElapsed < 1 and not shouldCancelSteal(releasePlayer) do
					releaseElapsed += RunService.Heartbeat:Wait()
				end
			end)

			waitForCorrectEgg = CTN_NO_VIRTUALIZE(function(waitEggUid, waitPlayer)
				local waitElapsed = 0

				while not saeApi.Steal.Carrying and waitElapsed < carryTimeout and not shouldCancelSteal(waitPlayer) do
					waitElapsed += RunService.Heartbeat:Wait()
				end

				if not saeApi.Steal.Carrying then
					str2 = "The egg never reached the hand"
					return false
				end

				if carryUidMatches(waitEggUid) then
					return true
				end
				local currentUid = currentCarryUid()
				if isUidInHand(currentUid) then
					str2 = "Holding another egg that still matches, delivering it"
					return true
				end
				str2 = "Wrong egg in hand, dropping it"
				releaseHeldEgg(waitPlayer)
				return false
			end)
		end

		local grabEggAtPrompt

		grabEggAtPrompt = CTN_NO_VIRTUALIZE(function(grabEggRecord, grabPlayer)
			local eggState = tbl.EggState
			local position = typeof(grabEggRecord.CFrame) == "CFrame" and grabEggRecord.CFrame.Position or nil
			if not position then
				return false
			end
			local grabElapsed = 0
			local huge = math.huge
			local missStreak = 0

			while grabElapsed < 1.5 do
				if shouldCancelSteal(grabPlayer) then
					return false
				end

				if saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(grabEggRecord.Uid) then
					return true
				end

				if huge >= 0.06 then
					local grabPrompt = findCarryPrompt(grabEggRecord.Uid, position)

					if grabPrompt then
						pcall(setPromptHold, grabPrompt)

						missStreak = 0

						if typeof(fireproximityprompt) == "function" then
							pcall(fireproximityprompt, grabPrompt)
							if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
								pcall(saeApi.SetStealCoverStatus, "steal")
							end
						end
					else
						missStreak += 1
						if missStreak >= 4 then
							return false
						end

						if type(eggState) == "table" and type(eggState.CarryFieldEgg) == "function" then
							pcall(eggState.CarryFieldEgg, grabEggRecord.Uid)
						end
					end

					huge = 0
				end

				local result = RunService.Heartbeat:Wait()
				grabElapsed += result
				huge += result
			end

			return saeApi.Steal.Carrying == true
		end)

		local isRagdolled

		local ragdollModule = safeRequire(function()
			return ReplicatedStorage.Shared.Modules.Ragdoll
		end)

		isRagdolled = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character

			if type(ragdollModule) == "table" and type(ragdollModule.IsRagdolled) == "function" then
				local ok, result = pcall(ragdollModule.IsRagdolled, character)
				if ok and result == true then
					return true
				end
			end

			local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
			if num and num > workspace:GetServerTimeNow() then
				return true
			end
			character = character and character:FindFirstChildOfClass("Humanoid")
			if character then
				local state = character:GetState()
				return state == Enum.HumanoidStateType.Physics or state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown
			end
			return false
		end)

		local nearestNodeTo, jumpWaitLimit, snapDistance, moveToPoint, stealHome, isGuardSleeping, guardStrikePoint

		do
			local waitForEggAvailable = CTN_NO_VIRTUALIZE(function(availableUid, snapshotPlayer)
				if saeApi.Steal.Carrying then
					return true
				end
				local rfEggWorldAskFieldEggSnapshot = networking:FindFirstChild("RF/EggWorld/AskFieldEggSnapshot")
				if not rfEggWorldAskFieldEggSnapshot or not rfEggWorldAskFieldEggSnapshot:IsA("RemoteFunction") then
					return false
				end
				local availabilityElapsed = 0

				while availabilityElapsed < 1 do
					if shouldCancelSteal(snapshotPlayer) or saeApi.Steal.Carrying then
						return saeApi.Steal.Carrying == true
					end
					local ok, result = pcall(rfEggWorldAskFieldEggSnapshot.InvokeServer, rfEggWorldAskFieldEggSnapshot)
					ok = ok and type(result) == "table" and result.Records or nil

					if type(ok) == "table" then
						local flag3 = false

						for _, snapshotRecord in pairs(ok) do
							if type(snapshotRecord) == "table" and snapshotRecord.Uid == availableUid and (snapshotRecord.State == "Slot" or snapshotRecord.State == "Dropped") then
								flag3 = true
								break
							end
						end

						if not flag3 then
							return saeApi.Steal.Carrying == true
						end
					end

					availabilityElapsed += task.wait(0.3)
				end

				return saeApi.Steal.Carrying == true
			end)

			local distanceToEggNode = CTN_NO_VIRTUALIZE(function(distEgg)
				local distRoot = saeApi.Root()
				local position = typeof(distEgg.CFrame) == "CFrame" and distEgg.CFrame.Position or nil
				if not distRoot or not position then
					return math.huge
				end
				return (distRoot.Position - position).Magnitude
			end)

			nearestNodeTo = CTN_NO_VIRTUALIZE(function(nodes)
				local huge = math.huge
				local bestNode = nil

				for _, candidateNode in ipairs(nodes) do
					local nodeDistance = distanceToEggNode(candidateNode)

					if nodeDistance < huge then
						huge = nodeDistance
						bestNode = candidateNode
					end
				end

				return bestNode, huge
			end)

			jumpWaitLimit = 20
			snapDistance = 90
			local standupTries = 6

			moveToPoint = CTN_NO_VIRTUALIZE(function(moveTarget, movePlayer, mustBeCarrying, moveMaxSpeed, abortIfDisplaced, extraCheck)
				detach()
				local moveRoot = saeApi.Root()
				if not moveRoot then
					return false
				end
				local character = localPlayer.Character
				local position = moveRoot.Position
				local moveState = {}
				local position2 = nil
				local flag3 = nil
				local str3 = nil
				local moveStepElapsed = 0

				local function allowMove()
					if moveMaxSpeed ~= nil then
						return true
					end
					return true
				end

				local function stepMove(deltaTime)
					moveStepElapsed += deltaTime
					if shouldCancelSteal(movePlayer) then
						flag3 = false
						return nil
					end

					if mustBeCarrying and not saeApi.Steal.Carrying then
						flag3 = false
						str3 = "dropped"
						return nil
					end

					if extraCheck then
						local extraCheckResult = extraCheck()

						if extraCheckResult then
							flag3 = false
							str3 = extraCheckResult
							return nil
						end
					end

					local stepRoot = saeApi.Root()

					if not stepRoot or moveStepElapsed >= 25 or localPlayer.Character ~= character then
						flag3 = false
						str3 = "respawned"
						return nil
					end

					return stepRoot
				end

				local function applyStepPose(stepRoot, stepPos, stepCf)
					stepRoot.CFrame = CFrame.new(stepPos) * stepCf
					stepRoot.AssemblyLinearVelocity = Vector3.zero
					stepRoot.AssemblyAngularVelocity = Vector3.zero
				end

				local function stepBeat(deltaTime)
					if flag3 ~= nil or allowMove() or saeApi.AntiGuard.Busy then
						return
					end
					local beatRoot = stepMove(deltaTime)
					if not beatRoot then
						return
					end

					if proximityLimit < (beatRoot.Position - position).Magnitude then
						if abortIfDisplaced then
							flag3 = false
							str3 = "displaced"
							return
						end

						position = beatRoot.Position
					end

					local speedLimit = (moveMaxSpeed or 400) * (os.clock() < (saeApi.SafeCarry.SlowUntil or 0) and saeApi.SafeCarry.SlowFactor or 1)
					local moveSpeed

					if saeApi.SafeCarry.Enabled and saeApi.SafeCarry.Pace then
						moveSpeed = math.min(speedLimit, saeApi.SafeCarry.Pace())
					else
						moveSpeed = speedLimit
					end

					local toTarget = moveTarget - position
					local stepDistance = moveSpeed * deltaTime
					local flag4 = toTarget.Magnitude <= math.max(stepDistance, 0.05)
					position = flag4 and moveTarget or position + toTarget.Unit * stepDistance
					local vector = Vector3.new(toTarget.X, 0, toTarget.Z)
					local cframe = vector.Magnitude > 0.05 and CFrame.lookAt(Vector3.zero, vector.Unit) or beatRoot.CFrame.Rotation

					pcall(applyStepPose, beatRoot, position, cframe)

					if flag4 then
						flag3 = true
					end
				end
				local connection = RunService.Heartbeat:Connect(stepBeat)

				local function stepPresim(deltaTime)
					if flag3 ~= nil or not allowMove() or saeApi.AntiGuard.Busy then
						return
					end
					local presimRoot = stepMove(deltaTime)
					if not presimRoot then
						return
					end
					local presimSpeedLimit = (moveMaxSpeed or 400) * (os.clock() < (saeApi.SafeCarry.SlowUntil or 0) and saeApi.SafeCarry.SlowFactor or 1)
					local presimSpeed

					if saeApi.SafeCarry.Enabled and saeApi.SafeCarry.Pace then
						presimSpeed = math.min(presimSpeedLimit, saeApi.SafeCarry.Pace())
					else
						presimSpeed = presimSpeedLimit
					end

					if abortIfDisplaced and position2 and (presimRoot.Position - position2).Magnitude > proximityLimit + presimSpeed * deltaTime then
						flag3 = false
						str3 = "displaced"
						return
					end

					if applyMove(presimRoot, moveTarget, presimSpeed, deltaTime, moveState) then
						flag3 = true
					end

					position2 = presimRoot.Position
					position = presimRoot.Position
				end
				local connection2 = RunService.PreSimulation:Connect(stepPresim)

				while flag3 == nil do
					RunService.Heartbeat:Wait()
				end

				connection:Disconnect()
				connection2:Disconnect()

				if allowMove() and not flag3 then
					haltRoot()
				end

				if flag3 then
					startTeleport(moveTarget, moveMaxSpeed ~= nil)
				end

				return flag3, str3
			end)

			local homeWaypoints = {
				{
					Path = { "GearGiver_Slap", "Podium" },
					Offset = Vector3.new(-16.415, 21.072, -6.106),
				},
				{
					Path = { "World", "Machines", "RiftMachine", "Rift", "Meshes/VoidPortal_Cube.003" },
					Offset = Vector3.new(-26.776, 1.75, 18.665),
				},
				{
					Path = { "__OBJECTS", "Machines", "RiftMachine", "Rift", "Meshes/VoidPortal_Cube.003" },
					Offset = Vector3.new(-26.776, 1.75, 18.665),
				},
			}

			stealHome = CTN_NO_VIRTUALIZE(function()
				for _, waypoint in ipairs(homeWaypoints) do
					local waypointNode = workspace

					for _, partName in ipairs(waypoint.Path) do
						waypointNode = waypointNode and waypointNode:FindFirstChild(partName) or nil
					end

					if waypointNode and waypointNode:IsA("BasePart") then
						return waypointNode.CFrame:PointToWorldSpace(waypoint.Offset)
					end
				end

				return Vector3.new(528.7, 70.57, -364.11)
			end)

			saeApi.StealHome = stealHome

			saeApi.InsideBase = CTN_NO_VIRTUALIZE(function(insidePosition)
				if not insidePosition then
					insidePosition = saeApi.Root()
					insidePosition = insidePosition and insidePosition.Position
				end

				if insidePosition == nil then
					return false
				end
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				local areas = world and world:FindFirstChild("Areas")
				areas = areas and areas:FindFirstChild("SeparationLine")
				return insidePosition.X < (areas and areas:IsA("BasePart") and areas.Position.X or 552)
			end)

			local pivotCharacter = CTN_NO_VIRTUALIZE(function(character, cFrame)
				character:PivotTo(cFrame)
			end)

			local teleportCharacterTo = CTN_NO_VIRTUALIZE(function(teleportPosition)
				if saeApi.AntiGuard.Busy then
					return false
				end
				local character = localPlayer.Character
				local teleportRoot = saeApi.Root()
				if not character or not teleportRoot then
					return false
				end
				local rotation = teleportRoot.CFrame.Rotation
				local cFrame = CFrame.new(teleportPosition) * rotation

				pcall(pivotCharacter, character, cFrame)

				if (teleportRoot.Position - teleportPosition).Magnitude > 3 then
					pcall(placePart, teleportRoot, cFrame)
				end

				local descendants = character:GetDescendants()
				for i = 1, #descendants do
					local descendant = descendants[i]
					if descendant:IsA("BasePart") then
						pcall(zeroPartVelocity, descendant)
					end
				end

				return true
			end)

			local snapPartsToRoot = CTN_NO_VIRTUALIZE(function(snapPosition)
				if saeApi.AntiGuard.Busy then
					return
				end
				local character = localPlayer.Character
				local snapPartsRoot = saeApi.Root()
				if not character or not snapPartsRoot or not snapPosition then
					return
				end

				if (snapPartsRoot.Position - snapPosition).Magnitude > 6 then
					teleportCharacterTo(snapPosition)
					return
				end

				for _, descendant in ipairs(character:GetDescendants()) do
					if descendant:IsA("BasePart") and descendant ~= snapPartsRoot and (descendant.Position - snapPartsRoot.Position).Magnitude > 12 then
						pcall(placePart, descendant, snapPartsRoot.CFrame)
					end
				end
			end)

			local waitForStand = CTN_NO_VIRTUALIZE(function(standPlayer, standPosition)
				local standElapsed = 0
				local standScan = 0

				while true do
					if not (standElapsed < standupTries) then
						return not shouldCancelSteal(standPlayer)
					else
						if shouldCancelSteal(standPlayer) then
							break
						end
						local character = localPlayer.Character
						local flag3 = isRagdolled()

						if not flag3 and character then
							standScan += 1
							if standScan >= 4 then
								standScan = 0
								local descendants = character:GetDescendants()
								for i = 1, #descendants do
									local descendant = descendants[i]
									if descendant:IsA("Constraint") and string.find(descendant.Name, "RagdollConstraint", 1, true) then
										flag3 = true
										break
									end
								end
							end
						end

						if not flag3 then
							return not shouldCancelSteal(standPlayer)
						end
						snapPartsToRoot(standPosition)
						standElapsed += RunService.Heartbeat:Wait()
					end
				end

				return false
			end)

			local guardForArea = CTN_NO_VIRTUALIZE(function(guardArea)
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("GuardAreas")
				if not world or not guardArea or not guardArea.AreaId then
					return nil
				end
				local name = tostring(guardArea.AreaId)
				local folder = world:FindFirstChild(name)
					or world:FindFirstChild(string.gsub(name, "%s+", ""))
					or world:FindFirstChild(string.gsub(name, "%s+", "") .. "Zone")
				return folder and folder:FindFirstChild("Guard") or nil
			end)

			isGuardSleeping = CTN_NO_VIRTUALIZE(function(sleepArea)
				local sleepingGuard = guardForArea(sleepArea)
				return sleepingGuard ~= nil and sleepingGuard:GetAttribute("GuardState") == "Sleeping"
			end)

			local guardOffset = 3

			guardStrikePoint = CTN_NO_VIRTUALIZE(function(strikeArea)
				local strikeGuard = guardForArea(strikeArea)
				local position = typeof(strikeArea.CFrame) == "CFrame" and strikeArea.CFrame.Position or nil
				if not strikeGuard or not position then
					return nil, nil
				end

				local ok, result = pcall(function()
					return strikeGuard:GetPivot().Position
				end)

				if not ok then
					return nil, nil
				end
				local vector = Vector3.new(position.X - result.X, 0, position.Z - result.Z)
				if vector.Magnitude < 0.1 then
					return nil, nil
				end
				local guardApproachPoint = result + vector.Unit * guardOffset
				return Vector3.new(guardApproachPoint.X, position.Y + 3, guardApproachPoint.Z), result
			end)

			local watchRagdollLanding = CTN_NO_VIRTUALIZE(function(armPlayer, destination)
				local armLandingWatch = { Landed = false, Destination = destination }
				local antiGuard = saeApi.AntiGuard
				antiGuard.HitArms = antiGuard.HitArms + 1
				saeApi.AntiGuard.HitArmedAt = os.clock()

				armLandingWatch.Link = localPlayer:GetAttributeChangedSignal("RagdollEndTime"):Connect(function()
					if armLandingWatch.Landed or shouldCancelSteal(armPlayer) then
						return
					end
					local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
					if not num or num <= workspace:GetServerTimeNow() then
						return
					end
					local armRoot = saeApi.Root()
					if not armRoot then
						return
					end
					armLandingWatch.Landed = true
					detach()
					saeApi.SafeCarry.JumpDistance = (armLandingWatch.Destination - armRoot.Position).Magnitude
					saeApi.SafeCarry.JumpAt = os.clock()

					pcall(function()
						armRoot.CFrame = CFrame.new(armLandingWatch.Destination)
						armRoot.AssemblyLinearVelocity = Vector3.zero
					end)
				end)

				armLandingWatch.Stop = function()
					if armLandingWatch.Link then
						armLandingWatch.Link:Disconnect()
						armLandingWatch.Link = nil
						saeApi.AntiGuard.HitArms = math.max(0, saeApi.AntiGuard.HitArms - 1)
					end
				end

				return armLandingWatch
			end)

			local awaitLanding = CTN_NO_VIRTUALIZE(function(landingPlayer, watch, onTick)
				local character = localPlayer.Character
				character = character and character:FindFirstChildOfClass("Humanoid")

				if character then
					character.PlatformStand = false
				end

				local landElapsed = 0
				local carryLostAt = nil

				while not watch.Landed and landElapsed < jumpWaitLimit do
					if shouldCancelSteal(landingPlayer) then
						break
					end

					if onTick then
						onTick(watch)
					end

					if not saeApi.Steal.Carrying then
						carryLostAt = carryLostAt or landElapsed
						if landElapsed - carryLostAt > 1 then
							break
						end
					end

					landElapsed += RunService.Heartbeat:Wait()
				end

				watch.Stop()
				return watch.Landed
			end)

			local teleportSnapDistance = 20

			local grabEggTimed = CTN_NO_VIRTUALIZE(function(timedEgg, timedGrabPlayer, grabDuration, movePosition)
				local position = typeof(timedEgg.CFrame) == "CFrame" and timedEgg.CFrame.Position or nil
				if not position then
					return false
				end
				local timedGrabElapsed = 0
				local huge = math.huge

				while timedGrabElapsed < grabDuration do
					if shouldCancelSteal(timedGrabPlayer) then
						return false
					end

					if saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(timedEgg.Uid) then
						return true
					end

					if huge >= 0.1 then
						local timedPrompt = findCarryPrompt(timedEgg.Uid, position)

						if timedPrompt then
							pcall(setPromptHold, timedPrompt)

							if typeof(fireproximityprompt) == "function" then
								pcall(fireproximityprompt, timedPrompt)
								if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
									pcall(saeApi.SetStealCoverStatus, "steal")
								end
							end
						else
							carryFieldEggByUid(timedEgg.Uid)
						end

						huge = 0
					end

					if movePosition then
						snapPartsToRoot(movePosition)
					end

					local result = RunService.Heartbeat:Wait()
					timedGrabElapsed += result
					huge += result
				end

				return saeApi.Steal.Carrying == true
			end)

			local secureEgg = CTN_NO_VIRTUALIZE(function(secureEggTarget, securePlayer, alreadyCarrying, secureGuard)
				local position = typeof(secureEggTarget.CFrame) == "CFrame" and secureEggTarget.CFrame.Position or nil
				if not position then
					return false
				end
				local jumpPoint = position + Vector3.new(0, 3, 0)
				local character = localPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")

				if humanoid and character:FindFirstChildWhichIsA("Tool") then
					pcall(function()
						humanoid:UnequipTools()
					end)
				end

				if alreadyCarrying then
					startTeleport(jumpPoint, true)
					str2 = "Waiting to stand up"
					if not waitForStand(securePlayer, jumpPoint) then
						return false
					end

					if saeApi.SafeCarry.Enabled and secureGuard == nil and saeApi.SafeCarry.Settle then
						if not saeApi.SafeCarry.Settle(securePlayer, secureEggTarget) then
							return false
						end
					end
				else
					str2 = "Jumping to the egg"
					local secureRoot = saeApi.Root()

					if secureRoot and (jumpPoint - secureRoot.Position).Magnitude <= snapDistance then
						pcall(function()
							local rotation = secureRoot.CFrame.Rotation
							secureRoot.CFrame = CFrame.new(jumpPoint) * rotation
							secureRoot.AssemblyLinearVelocity = Vector3.zero
							secureRoot.AssemblyAngularVelocity = Vector3.zero
						end)
					elseif not moveToPoint(jumpPoint, securePlayer, nil, 400) then
						return false
					end
				end

				if shouldCancelSteal(securePlayer) then
					return false
				end
				local flag3 = secureGuard and typeof(secureGuard.CFrame) == "CFrame"
				local secureLandingWatch = nil

				if flag3 then
					secureLandingWatch = watchRagdollLanding(securePlayer, secureGuard.CFrame.Position + Vector3.new(0, 3, 0))
				end

				local str3 = "FirstAreaEgg_" .. tostring(localPlayer.UserId)
				local flag4 = type(secureEggTarget.Uid) == "string" and string.sub(secureEggTarget.Uid, 1, #str3) == str3 and string.match(secureEggTarget.Uid, "_([%w ]+:Slot_%d+)$") or nil
				secureGuard = secureGuard and flag4
				local flag5 = false

				if secureGuard then
					local eggState = tbl.EggState

					if type(eggState) == "table" and type(eggState.CarryFieldEgg) == "function" then
						str2 = "Taking the starter egg"

						task.spawn(function()
							pcall(eggState.CarryFieldEgg, secureEggTarget.Uid, flag4)
						end)

						local starterElapsed = 0

						while not saeApi.Steal.Carrying and starterElapsed < 0.8 do
							if shouldCancelSteal(securePlayer) then
								return false
							end
							starterElapsed += RunService.Heartbeat:Wait()
						end

						flag5 = saeApi.Steal.Carrying == true
					end
				end

				if not flag5 then
					str2 = "Taking the egg"
					flag5 = grabEggAtPrompt(secureEggTarget, securePlayer)

					if not flag5 and not shouldCancelSteal(securePlayer) then
						moveToPoint(jumpPoint, securePlayer, nil, 400)
						flag5 = grabEggAtPrompt(secureEggTarget, securePlayer)
					end
				end

				if not flag5 and not waitForEggAvailable(secureEggTarget.Uid, securePlayer) then
					if secureLandingWatch then
						secureLandingWatch.Stop()
					end

					nextAttemptByUid[secureEggTarget.Uid] = os.clock() + attemptCooldown
					str2 = "That egg would not come free"
					return false
				end

				if secureLandingWatch then
					local reGuardPatrolForestStrike = networking:FindFirstChild("RE/GuardPatrol/ForestStrike")
					local forestGuard = guardForArea(secureEggTarget) or guardForArea({ AreaId = "Forest" })
					local humanoidRootPart = forestGuard and forestGuard:FindFirstChild("HumanoidRootPart")

					if reGuardPatrolForestStrike and reGuardPatrolForestStrike:IsA("RemoteEvent") and humanoidRootPart then
						str2 = "Calling the guard strike"

						pcall(function()
							reGuardPatrolForestStrike:FireServer({ EggUid = secureEggTarget.Uid, GuardCFrame = humanoidRootPart.CFrame })
						end)
					end
				end

				saeApi.Steal.LastFinishedAt = os.clock()
				return true, secureLandingWatch
			end)

			local huge = math.huge
			local huge2 = math.huge

			local nearestPromptPart = CTN_NO_VIRTUALIZE(function(promptPosition, maxDistance, promptUid)
				local bestPrompt = nil
				local bestPart = nil

				for _, child in ipairs(workspace:GetChildren()) do
					if child.Name == "SmartPromptPart" and child:IsA("BasePart") then
						local carryAreaEgg = child:FindFirstChild("CarryAreaEgg")

						if carryAreaEgg and carryAreaEgg:IsA("ProximityPrompt") then
							local magnitude = (child.Position - promptPosition).Magnitude

							if magnitude < maxDistance then
								maxDistance = magnitude
								bestPrompt = carryAreaEgg
								bestPart = child
							end
						end
					end
				end

				if bestPrompt and bestPart and type(promptUid) == "string" and not isSlotClear(bestPart, promptUid, promptPosition) then
					return nil
				end
				return bestPrompt, bestPart
			end)

			local nodePosition = CTN_NO_VIRTUALIZE(function(nodeUid)
				local areaEggSlotsClient = workspace:FindFirstChild("AreaEggSlotsClient")
				local foundNode = workspace:FindFirstChild(nodeUid) or areaEggSlotsClient and areaEggSlotsClient:FindFirstChild(nodeUid)
				if not foundNode then
					return nil
				end

				local ok, result = pcall(function()
					return foundNode:GetPivot().Position
				end)

				return ok and result or nil
			end)

			local eggBottomPosition = CTN_NO_VIRTUALIZE(function(bottomUid)
				local rfEggWorldAskFieldEggSnapshot = networking:FindFirstChild("RF/EggWorld/AskFieldEggSnapshot")
				if not rfEggWorldAskFieldEggSnapshot or not rfEggWorldAskFieldEggSnapshot:IsA("RemoteFunction") then
					return nil
				end
				local ok, result = pcall(rfEggWorldAskFieldEggSnapshot.InvokeServer, rfEggWorldAskFieldEggSnapshot)
				local records = ok and type(result) == "table" and result.Records or nil
				if type(records) ~= "table" then
					return nil
				end

				for _, record in pairs(records) do
					if type(record) == "table" and record.Uid == bottomUid and typeof(record.BottomCFrame) == "CFrame" then
						return record.BottomCFrame.Position, true
					end
				end

				return nil, true
			end)

			local isHeldByOther = CTN_NO_VIRTUALIZE(function(heldUid)
				local eggModel = workspace:FindFirstChild(heldUid)
				if not eggModel then
					return false
				end

				for _, descendant in ipairs(eggModel:GetDescendants()) do
					if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") or descendant:IsA("RigidConstraint") then
						local ok, result, result2 = pcall(function()
							return descendant.Part0, descendant.Part1
						end)

						if ok then
							for _, jointPart in ipairs({ result, result2 }) do
								if typeof(jointPart) == "Instance" and not jointPart:IsDescendantOf(eggModel) then
									local model = jointPart:FindFirstAncestorOfClass("Model")
									if model and model ~= localPlayer.Character and Players:GetPlayerFromCharacter(model) then
										return true
									end
								end
							end
						end
					end
				end

				return false
			end)

			local chaseAndGrabEgg = CTN_NO_VIRTUALIZE(function(chasePlayer, chaseUid)
				local state = 1
				local chaseEgg, carryUid, targetPosition, vector, connection, chaseElapsed, staleCount, huge3, lastEggPos, lastEggPosAt, dropElapsed, huge4, flag3, chaseRoot, eggPos, bottomPos, snapshotOk, now, flag4, velocity, flag5, chasePrompt

				while true do
					if state == 1 then
						chaseEgg = chasePlayer
						carryUid = chaseUid

						if carryUid then
							state = 3
						else
							state = 2
						end
					elseif state == 2 then
						carryUid = saeApi.Steal.CarryUid
						state = 3
					elseif state == 3 then
						if type(carryUid) ~= "string" then
							state = 50
						else
							state = 4
						end
					elseif state == 4 then
						detach()
						str2 = "Following the egg"
						targetPosition = nil
						vector = Vector3.zero

						local function followPresim(deltaTime)
							local followRoot = saeApi.Root()
							if not followRoot or not targetPosition or saeApi.Steal.Carrying or shouldCancelSteal(chaseEgg) then
								return
							end

							if isRagdolled2() then
								if not saeApi.SafeCarry.Enabled and (followRoot.Position - targetPosition).Magnitude > 2 then
									teleportCharacterTo(targetPosition)
								end

								return
							end

							local chaseDelta = math.max(deltaTime, 0.0041666666666666666)
							local desiredVelocity = vector + (targetPosition - followRoot.Position) / math.max(0.08, chaseDelta)
							local enabled = saeApi.SafeCarry.Enabled and saeApi.SafeCarry.Pace() or maxRunSpeed + vector.Magnitude

							if desiredVelocity.Magnitude > enabled then
								desiredVelocity = desiredVelocity.Unit * enabled
							end

							local assemblyLinearVelocity = desiredVelocity + Vector3.new(0, workspace.Gravity * chaseDelta * 0.5, 0)

							pcall(drivePartVelocity, followRoot, assemblyLinearVelocity)
						end
						connection = RunService.PreSimulation:Connect(followPresim)

						chaseElapsed = 0
						staleCount = 0
						huge3 = math.huge
						lastEggPos = nil
						lastEggPosAt = nil
						dropElapsed = 0
						huge4 = math.huge
						state = 5
					elseif state == 5 then
						flag3 = false

						if not (chaseElapsed < huge2) then
							state = 47
						else
							state = 6
						end
					elseif state == 6 then
						if shouldCancelSteal(chaseEgg) then
							state = 47
						else
							state = 7
						end
					elseif state == 7 then
						if saeApi.Steal.Carrying then
							state = 8
						else
							state = 11
						end
					elseif state == 8 then
						if saeApi.Steal.WrongEgg(carryUid) then
							state = 10
						else
							state = 9
						end
					elseif state == 9 then
						flag3 = true
						state = 47
					elseif state == 10 then
						str2 = "Picked up the wrong egg, dropped it"
						state = 11
					elseif state == 11 then
						chaseRoot = saeApi.Root()

						if not chaseRoot then
							state = 47
						else
							state = 12
						end
					elseif state == 12 then
						eggPos = nodePosition(carryUid)

						if eggPos then
							state = 21
						else
							state = 13
						end
					elseif state == 13 then
						if huge3 >= 0.5 then
							state = 14
						else
							state = 22
						end
					elseif state == 14 then
						bottomPos, snapshotOk = eggBottomPosition(carryUid)

						if bottomPos then
							state = 20
						else
							state = 15
						end
					elseif state == 15 then
						huge3 = 0

						if snapshotOk then
							state = 17
						else
							state = 16
						end
					elseif state == 16 then
						eggPos = bottomPos
						state = 22
					elseif state == 17 then
						staleCount += 1

						if not (staleCount >= 4) then
							state = 19
						else
							state = 18
						end
					elseif state == 18 then
						str2 = "The egg is gone"
						state = 47
					elseif state == 19 then
						eggPos = bottomPos
						state = 22
					elseif state == 20 then
						staleCount = 0
						huge3 = 0
						eggPos = bottomPos
						state = 22
					elseif state == 21 then
						staleCount = 0
						state = 22
					elseif state == 22 then
						if eggPos then
							state = 23
						else
							state = 32
						end
					elseif state == 23 then
						now = os.clock()

						if lastEggPos then
							state = 25
						else
							state = 24
						end
					elseif state == 24 then
						flag4 = lastEggPos
						state = 26
					elseif state == 25 then
						flag4 = lastEggPosAt
						state = 26
					elseif state == 26 then
						if flag4 then
							state = 27
						else
							state = 28
						end
					elseif state == 27 then
						flag4 = now > lastEggPosAt
						state = 28
					elseif state == 28 then
						if flag4 then
							state = 29
						else
							state = 31
						end
					elseif state == 29 then
						velocity = (eggPos - lastEggPos) / math.max(now - lastEggPosAt, 0.0041666666666666666)

						if not (velocity.Magnitude < 3000) then
							state = 31
						else
							state = 30
						end
					elseif state == 30 then
						vector = vector:Lerp(velocity, 0.3)
						state = 31
					elseif state == 31 then
						targetPosition = eggPos + Vector3.new(0, 3, 0)
						lastEggPos = eggPos
						lastEggPosAt = now
						state = 32
					elseif state == 32 then
						if not (dropElapsed >= 0.4) then
							state = 36
						else
							state = 33
						end
					elseif state == 33 then
						if isHeldByOther(carryUid) then
							state = 35
						else
							state = 34
						end
					elseif state == 34 then
						str2 = "Egg dropped, taking it back"
						dropElapsed = 0
						state = 36
					elseif state == 35 then
						str2 = "Another player has the egg, following it until it drops"
						dropElapsed = 0
						state = 36
					elseif state == 36 then
						if targetPosition then
							state = 38
						else
							state = 37
						end
					elseif state == 37 then
						flag5 = targetPosition
						state = 39
					elseif state == 38 then
						flag5 = (targetPosition - chaseRoot.Position).Magnitude <= (saeApi.SafeCarry.Teleport and 30 or teleportSnapDistance)
						state = 39
					elseif state == 39 then
						if flag5 then
							state = 40
						else
							state = 41
						end
					elseif state == 40 then
						flag5 = huge4 >= (saeApi.SafeCarry.Teleport and 0.03 or 0.1)
						state = 41
					elseif state == 41 then
						if flag5 then
							state = 42
						else
							state = 46
						end
					elseif state == 42 then
						chasePrompt = nearestPromptPart(targetPosition - Vector3.new(0, 3, 0), saeApi.SafeCarry.Teleport and 10 or 6, carryUid)

						if chasePrompt then
							state = 44
						else
							state = 43
						end
					elseif state == 43 then
						task.spawn(carryFieldEggByUid, carryUid)
						huge4 = 0
						state = 46
					elseif state == 44 then
						pcall(setPromptHold, chasePrompt)

						huge4 = 0

						if typeof(fireproximityprompt) ~= "function" then
							state = 46
						else
							state = 45
						end
					elseif state == 45 then
						pcall(fireproximityprompt, chasePrompt)
						if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
							pcall(saeApi.SetStealCoverStatus, "steal")
						end

						if saeApi.SafeCarry.Teleport then
							task.spawn(carryFieldEggByUid, carryUid)
						end
						state = 46
					elseif state == 46 then
						local result = RunService.Heartbeat:Wait()
						chaseElapsed += result
						huge4 += result
						huge3 += result
						dropElapsed += result
						state = 5
					elseif state == 47 then
						connection:Disconnect()
						haltRoot()

						if flag3 then
							state = 49
						else
							state = 48
						end
					elseif state == 48 then
						flag3 = saeApi.Steal.Carrying == true
						state = 49
					elseif state == 49 then
						return flag3
					elseif state == 50 then
						return false
					end
				end
			end)

			local flyAndGrabEgg = CTN_NO_VIRTUALIZE(function(flyEgg, flyPlayer)
				local position = typeof(flyEgg.CFrame) == "CFrame" and flyEgg.CFrame.Position or nil
				if not position then
					return false
				end

				if saeApi.InsideBase() and not saeApi.InsideBase(position) then
					local flyHome = stealHome()

					if flyHome then
						str2 = "Leaving the base through the safe zone"
						if not moveToPoint(flyHome + Vector3.new(0, 3, 0), flyPlayer, nil, 400) then
							return false
						end
					end
				end

				str2 = "Flying to the egg"
				if not moveToPoint(position + Vector3.new(0, 3, 0), flyPlayer, nil, 400) then
					return false
				end
				str2 = "Taking the egg"
				local flyGrabbed = grabEggTimed(flyEgg, flyPlayer, 0.6, nil)

				if not flyGrabbed and not shouldCancelSteal(flyPlayer) then
					flyGrabbed = grabEggAtPrompt(flyEgg, flyPlayer)
				end

				if not flyGrabbed and not waitForEggAvailable(flyEgg.Uid, flyPlayer) then
					nextAttemptByUid[flyEgg.Uid] = os.clock() + attemptCooldown
					return false
				end
				saeApi.Steal.LastFinishedAt = os.clock()
				return true
			end)

			local guardClaim = { Uid = nil, Freed = nil, Token = nil }
			local claimRange = 3

			local findThreateningGuard = CTN_NO_VIRTUALIZE(function()
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("GuardAreas")
				local guardRoot = saeApi.Root()
				if not world or not guardRoot then
					return nil
				end
				local str3 = tostring(localPlayer.UserId)
				local carryAreaId = saeApi.Steal.CarryAreaId and guardForArea({ AreaId = tostring(saeApi.Steal.CarryAreaId) }) or nil
				local huge3 = math.huge
				local nearestGuard = nil

				for _, child in ipairs(world:GetChildren()) do
					local guard = child:FindFirstChild("Guard")

					if guard then
						if tostring(guard:GetAttribute("TargetPlayer")) == str3 or tostring(guard:GetAttribute("WakeTargetPlayer")) == str3 then
							return guard
						end

						local ok, result = pcall(function()
							return guard:GetPivot().Position
						end)

						if ok then
							local magnitude = (result - guardRoot.Position).Magnitude

							if magnitude < huge3 then
								nearestGuard = guard
								huge3 = magnitude
							end
						end
					end
				end

				return carryAreaId or nearestGuard
			end)

			local strikeGuardThenChase = CTN_NO_VIRTUALIZE(function(strikePlayer, strikeUid, guardPos)
				local targetGuard = findThreateningGuard()
				if not targetGuard then
					return false
				end
				local strikeLandingWatch = watchRagdollLanding(strikePlayer, guardPos + Vector3.new(0, 3, 0))
				local strikeElapsed = 0

				while true do
					if not strikeLandingWatch.Landed and strikeElapsed < jumpWaitLimit and not shouldCancelSteal(strikePlayer) then
						local ok, result = pcall(pivotPosition, targetGuard)

						local strikeRoot = saeApi.Root()

						if not (not ok or not strikeRoot) then
							if guardOffset + 5 < (result - strikeRoot.Position).Magnitude then
								local vector = Vector3.new(strikeRoot.Position.X - result.X, 0, strikeRoot.Position.Z - result.Z)
								local strikeApproachPoint = result + (vector.Magnitude > 0.1 and vector.Unit * guardOffset or Vector3.zero)

								moveToPoint(Vector3.new(strikeApproachPoint.X, result.Y + 3, strikeApproachPoint.Z), strikePlayer, nil, 400, true, function()
									if strikeLandingWatch.Landed then
										return "hit"
									end
									return nil
								end)
							end

							strikeElapsed += RunService.Heartbeat:Wait()
							continue
						end
					end

					break
				end

				strikeLandingWatch.Stop()
				if not strikeLandingWatch.Landed then
					return false
				end
				return chaseAndGrabEgg(strikePlayer, strikeUid)
			end)

			saeApi.SafeCarry.Dangers = {}
			saeApi.SafeCarry.DangerAt = 0

			saeApi.SafeCarry.RefreshDangers = function()
				local safeCarry = saeApi.SafeCarry
				local dangerAt = safeCarry.DangerAt
				if os.clock() - dangerAt < 1 then
					return safeCarry.Dangers
				end
				safeCarry.DangerAt = os.clock()
				local dangers = {}

				local function addDangerBox(inst)
					local ok, result, result2 = pcall(function()
						if inst:IsA("Model") then
							return inst:GetBoundingBox()
						end

						if inst:IsA("BasePart") then
							return inst.CFrame, inst.Size
						end
					end)

					if ok and result and result2 then
						local abs = math.abs
						local z = result2.Z
						local halfSize = Vector3.new(math.abs(result2.X), 0, abs(z)) * 0.5
						local rotatedHalf = (result - result.Position):VectorToWorldSpace(halfSize)
						local x = halfSize.X
						local z2 = halfSize.Z
						local halfX = math.max(math.abs(rotatedHalf.X), x, z2)
						local x2 = halfSize.X
						local z3 = halfSize.Z
						local halfZ = math.max(math.abs(rotatedHalf.Z), x2, z3)

						table.insert(dangers, {
							MinX = result.Position.X - halfX,
							MaxX = result.Position.X + halfX,
							MinZ = result.Position.Z - halfZ,
							MaxZ = result.Position.Z + halfZ,
							Name = inst.Name,
						})
					end
				end

				local function isHazardName(name)
					if name == "ScrambleLocalVisuals" or name == "DrScrambleEvent" then
						return false
					end
					local lowerName = string.lower(name)
					return string.find(lowerName, "portal", 1, true) or string.find(lowerName, "teleport", 1, true) or string.find(lowerName, "mech", 1, true) or string.find(lowerName, "arena", 1, true) or string.find(lowerName, "scramble", 1, true)
				end

				for _, child in ipairs(workspace:GetChildren()) do
					if (child:IsA("Model") or child:IsA("BasePart") or child:IsA("Folder")) and isHazardName(child.Name) then
						if child:IsA("Folder") then
							for _, child2 in ipairs(child:GetChildren()) do
								addDangerBox(child2)
							end
						else
							addDangerBox(child)
						end
					end
				end

				local world = workspace:FindFirstChild("World")
				world = world and world:FindFirstChild("Build")

				if world then
					for _, child in ipairs(world:GetChildren()) do
						if isHazardName(child.Name) then
							for _, child2 in ipairs(child:GetChildren()) do
								addDangerBox(child2)
							end
						end
					end
				end

				safeCarry.Dangers = dangers
				return dangers
			end

			saeApi.SafeCarry.Avoid = CTN_NO_VIRTUALIZE(function(from, to)
				for _, danger in ipairs(saeApi.SafeCarry.RefreshDangers()) do
					local minX = danger.MinX - 12
					local maxX = danger.MaxX + 12
					local minZ = danger.MinZ - 12
					local maxZ = danger.MaxZ + 12
					local iterFn, stateTable, controlVar = ipairs({ { from.X, to.X - from.X, minX, maxX }, { from.Z, to.Z - from.Z, minZ, maxZ } })
					local flag3 = true
					local tMin = 0
					local tMax = 1

					for _, axis in iterFn, stateTable, controlVar do
						local origin = axis[1]
						local axisDelta = axis[2]
						local boxLow = axis[3]
						local boxHigh = axis[4]

						if math.abs(axisDelta) < 1e-06 then
							if origin < boxLow or origin > boxHigh then
								flag3 = false
							end
						else
							local tA = (boxLow - origin) / axisDelta
							local tB = (boxHigh - origin) / axisDelta
							local tNear, tFar

							if tA > tB then
								tNear = tB
								tFar = tA
							else
								tNear = tA
								tFar = tB
							end

							local newMin = math.max(tMin, tNear)
							local newMax = math.min(tMax, tFar)

							if newMin > newMax then
								flag3 = false
								tMin = newMin
								tMax = newMax
							else
								tMin = newMin
								tMax = newMax
							end
						end
					end

					if flag3 and not (from.X >= minX and from.X <= maxX and from.Z >= minZ and from.Z <= maxZ) then
						local zLow = minZ - 2
						local zHigh = maxZ + 2
						local flag4 = math.abs(from.Z - zLow) <= math.abs(from.Z - zHigh) and zLow or zHigh

						if flag4 < -440 or flag4 > -290 then
							flag4 = flag4 == zLow and zHigh or zLow
						end

						local flag5 = math.abs(from.X - minX) <= math.abs(from.X - maxX) and minX or maxX

						if math.abs(from.Z - flag4) < 3 then
							flag5 = math.abs(to.X - minX) <= math.abs(to.X - maxX) and minX or maxX
						end

						return Vector3.new(flag5, to.Y, flag4), danger.Name
					end
				end

				return to, nil
			end)

			saeApi.SafeCarry.NewHuman = CTN_NO_VIRTUALIZE(function(carrying)
				local safeCarry = saeApi.SafeCarry
				local laneOffset = safeCarry.LaneOffset
				local humanState

				humanState = {
					Clock = 0,
					Factor = 1,
					Target = 1,
					NextShift = 0,
					Phase = math.random() * 3.1415926535897931 * 2,
					Period = 2 + math.random() * 2.5,
					PauseUntil = 0,
					Lane = (math.random() * 2 - 1) * laneOffset,
					Step = function(stepDeltaTime, humanoid, onGround)
						humanState.Clock = humanState.Clock + stepDeltaTime

						if humanState.NextShift <= humanState.Clock then
							humanState.NextShift = humanState.Clock + 0.5 + math.random()
							local speedJitter = math.max(safeCarry.SpeedJitter, 0)

							if carrying then
								humanState.Target = 1 - math.random() * speedJitter
							else
								humanState.Target = 1 + (math.random() * 2 - 1) * speedJitter
							end
						end

						humanState.Factor = humanState.Factor + (humanState.Target - humanState.Factor) * math.min(stepDeltaTime * 3, 1)
						local wobble = safeCarry.Wobble
						local wobbleOffset = math.sin(humanState.Clock * 2 * 3.1415926535897931 / humanState.Period + humanState.Phase) * wobble
						onGround = onGround and humanoid and safeCarry.JumpsPerMinute > 0

						if onGround then
							local jumpChance = safeCarry.JumpsPerMinute / 60 * stepDeltaTime
							onGround = math.random() < jumpChance
						end

						if onGround then
							pcall(function()
								humanoid.Jump = true
							end)
						end

						local flag3 = false

						if not carrying then
							if humanState.Clock < humanState.PauseUntil then
								flag3 = true
							else
								local flag4 = safeCarry.PausesPerMinute > 0

								if flag4 then
									local pauseChance = safeCarry.PausesPerMinute / 60 * stepDeltaTime
									flag4 = math.random() < pauseChance
								end

								if flag4 then
									humanState.PauseUntil = humanState.Clock + 0.3 + math.random() * 0.9
									flag3 = true
								end
							end
						end

						return humanState.Factor, humanState.Lane + wobbleOffset, flag3
					end,
				}

				return humanState
			end)

			saeApi.SafeCarry.React = CTN_NO_VIRTUALIZE(function(min, max)
				local lo = math.max(0, math.min(min, max))
				local hi = math.max(min, max, 0)
				return lo + math.random() * (hi - lo)
			end)

			saeApi.SafeCarry.RunTo = CTN_NO_VIRTUALIZE(function(runToEgg, runToPlayer)
				local safeCarry = saeApi.SafeCarry
				local position = typeof(runToEgg.CFrame) == "CFrame" and runToEgg.CFrame.Position or nil
				if not position then
					return false
				end
				detach()
				local character = localPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")

				if humanoid then
					humanoid.PlatformStand = false

					if character:FindFirstChildWhichIsA("Tool") then
						pcall(function()
							humanoid:UnequipTools()
						end)
					end
				end

				local runHuman = safeCarry.NewHuman(false)
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("SeparationLine")
				local x = world and world:IsA("BasePart") and world.Position.X or 552
				local runHome = stealHome()
				local runRoot = saeApi.Root()
				local str3 = "field"
				local z = runRoot and runRoot.Position.Z or position.Z

				if runRoot and runHome and runRoot.Position.X < x - 2 then
					local z2 = runHome.Z

					if (Vector3.new(runRoot.Position.X, 0, runRoot.Position.Z) - Vector3.new(runHome.X, 0, runHome.Z)).Magnitude > 20 then
						str3 = "safe"
					end

					z = z2
				end

				if safeCarry.GoMethod == "Semi TP" or safeCarry.GoMethod == "Instant Steal" or safeCarry.GoMethod == nil then
					str3 = "field"
				end

				local runLaneZ = math.clamp(z + runHuman.Lane, -425, -300)
				local runY = position.Y + 3
				local runHeight = (str3 == "safe" and safeCarry.Teleport) and 0 or safeCarry.RunHeight

				local function snapToHeight(height)
					local snapRoot = saeApi.Root()
					local character2 = localPlayer.Character
					local flag3 = not snapRoot or not character2 or math.abs(snapRoot.Position.Y - height) < 1

					if not flag3 then
						local snapLimit = safeCarry.SnapLimit
						flag3 = math.abs(snapRoot.Position.Y - height) > snapLimit
					end

					if flag3 then
						return false
					end

					pcall(function()
						local rotation = snapRoot.CFrame.Rotation
						character2:PivotTo(CFrame.new(Vector3.new(snapRoot.Position.X, height, snapRoot.Position.Z)) * rotation)
						snapRoot.AssemblyLinearVelocity = Vector3.new(snapRoot.AssemblyLinearVelocity.X, 0, snapRoot.AssemblyLinearVelocity.Z)
					end)

					return true
				end

				local function raiseToRunHeight()
					if runHeight <= 0.5 then
						return
					end
					snapToHeight(runY + runHeight)
				end

				local legSpeed = nil
				local arrivedByTp = false
				local startRoot = saeApi.Root()
				local goActive = saeApi.GoMethod.Active()

				local function standHeight()
					local h = 3
					pcall(function()
						local character2 = localPlayer.Character
						local r = saeApi.Root()
						local hum = character2 and character2:FindFirstChildOfClass("Humanoid")
						if character2 and r then
							local box, boxSize = character2:GetBoundingBox()
							local value = r.Position.Y - (box.Position.Y - boxSize.Y / 2)
							if value > 1 and value < 12 then
								h = value
							end
							if hum and hum.HipHeight > 0.2 then
								local exact = hum.HipHeight + r.Size.Y / 2
								if exact > 1 and exact < 12 then
									h = exact
								end
							end
						end
					end)
					return h + 0.05
				end

				local groundSkip, groundSkipAt = nil, 0
				local function groundAt(pos, from)
					local found = nil
					pcall(function()
						if not groundSkip or os.clock() - groundSkipAt > 1 then
							groundSkip = { saeApi.StealClone }
							groundSkipAt = os.clock()
						end
						local origin = Vector3.new(pos.X, from, pos.Z)
						local hit = workspace:Raycast(origin, Vector3.new(0, -200, 0), RaycastParams.new())
						if hit then
							found = hit.Position
						end
					end)
					return found
				end

				local function landFor(egg)
					local approachDir = nil
					local flat = Vector3.new(startRoot.Position.X - egg.X, 0, startRoot.Position.Z - egg.Z)
					if flat.Magnitude > 1 then
						approachDir = flat.Unit
					end
					local dir = approachDir or Vector3.new(-1, 0, 0)
					local stand = 2.5
					pcall(function()
						if runToEgg.CanCollide then
							stand = math.clamp(math.sqrt(runToEgg.Size.X ^ 2 + runToEgg.Size.Z ^ 2) / 2 + 2.2, 2.5, 7)
						end
					end)
					local base = Vector3.new(egg.X + dir.X * stand, egg.Y + 3, egg.Z + dir.Z * stand)
					local hit = groundAt(base, egg.Y + 6)
					if hit and math.abs(hit.Y - egg.Y) < 12 then
						return Vector3.new(base.X, hit.Y + standHeight(), base.Z)
					end
					hit = groundAt(base, egg.Y + 40)
					if hit and math.abs(hit.Y - egg.Y) < 40 then
						return Vector3.new(base.X, hit.Y + standHeight(), base.Z)
					end
					return base
				end

				if goActive == "Teleport" and startRoot then
					local at = landFor(position)
					local function placeAt(p)
						local r = saeApi.Root()
						if r then
							pcall(function()
								r.CFrame = CFrame.new(p) * r.CFrame.Rotation
								r.AssemblyLinearVelocity = Vector3.zero
								r.AssemblyAngularVelocity = Vector3.zero
							end)
						end
					end

					local function pinFor(point, t, stopWhen)
						local w = 0
						while w < t and not shouldCancelSteal(runToPlayer) do
							if stopWhen and stopWhen() then
								return true
							end
							local r = saeApi.Root()
							if r and (r.Position - point).Magnitude > 1.5 then
								placeAt(point)
							end
							w += RunService.Heartbeat:Wait()
						end
						return stopWhen ~= nil and stopWhen() or false
					end

					local DODGE_BASE = Vector3.new(540.4, 70.8, -383.3)
					local DODGE_TRIP = Vector3.new(5846.0, 17010.1, 15699.4)
					local DODGE_TRIP_HOLD = 0.15
					local DODGE_R1_WAIT = 1.2
					local DODGE_R2_WAIT = 1.6
					local DODGE_PICK_DELAY = 0.35

					placeAt(DODGE_BASE)
					pinFor(DODGE_BASE, 0.15)
					local ping = saeApi.PingLag()
					local r1Wait, r2Wait = DODGE_R1_WAIT + ping, DODGE_R2_WAIT + ping
					local pickDelay = math.max(DODGE_PICK_DELAY, ping * 2.5)
					local before = state.PulledAt
					placeAt(at)
					local r1 = pinFor(at, r1Wait, function()
						return state.PulledAt > before
					end)
					local r1At = r1 and state.PulledAt or nil
					local r2At = nil
					if r1At then
						local nearAt = state.RelocPos and (Vector3.new(state.RelocPos.X - at.X, 0, state.RelocPos.Z - at.Z).Magnitude <= 25)
						if nearAt then
							r2At = r1At
						else
							pinFor(DODGE_TRIP, DODGE_TRIP_HOLD)
							placeAt(at)
							local mark = state.PulledAt
							pinFor(at, r2Wait, function()
								if state.PulledAt > mark then
									mark = state.PulledAt
									if state.RelocPos and (Vector3.new(state.RelocPos.X - at.X, 0, state.RelocPos.Z - at.Z).Magnitude <= 25) then
										r2At = state.PulledAt
										return true
									end
								end
								return false
							end)
						end
					end
					if not r2At and r1At then
						placeAt(DODGE_BASE)
						return false
					end
					pinFor(at, pickDelay)
					local waited = 0
					while not (saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(runToEgg.Uid)) and waited < 2.5 and not shouldCancelSteal(runToPlayer) do
						local r = saeApi.Root()
						if r and (r.Position - at).Magnitude > 1.5 then
							placeAt(at)
						end
						local dt = RunService.Heartbeat:Wait()
						waited += dt
						pcall(grabEggTimed, runToEgg, runToPlayer, 0.4, nil)
					end
					if not (saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(runToEgg.Uid)) and not shouldCancelSteal(runToPlayer) then
						pcall(grabEggTimed, runToEgg, runToPlayer, 1, nil)
					end
					if saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(runToEgg.Uid) then
						arrivedByTp = true
					else
						placeAt(DODGE_BASE)
						return false
					end
				end

				if str3 == "field" and not arrivedByTp then
					raiseToRunHeight()
				end

				local now = os.clock()
				local now2 = os.clock()
				local now3 = os.clock()
				local position2 = runRoot and runRoot.Position or nil

				local function moveToward(moveTowardRoot, moveTowardTarget, speedMul, stop)
					local vector = Vector3.new(moveTowardTarget.X - moveTowardRoot.Position.X, 0, moveTowardTarget.Z - moveTowardRoot.Position.Z)
					local magnitude = vector.Magnitude
					local unit = magnitude > 0.01 and vector.Unit or Vector3.zero

					if runHeight > 0.5 and str3 == "field" and not stop then
						local runSpeed = safeCarry.Cap(legSpeed or safeCarry.RunSpeed)
						local runStyleSpeed = math.max(saeApi.WalkSpeed() * runSpeed * speedMul, 8)
						local runClimbShare = math.clamp(safeCarry.ClimbShare, 0.1, 0.9)
						local magnitude2 = Vector3.new(position.X - moveTowardRoot.Position.X, 0, position.Z - moveTowardRoot.Position.Z).Magnitude

						if magnitude2 <= 3 then
							if snapToHeight(runY) then
								return
							end
						end

						local runWantY = magnitude2 <= 3 and runY or runY + runHeight
						if math.abs(runWantY - moveTowardRoot.Position.Y) > 2 and snapToHeight(runWantY) then
							return
						end
						local runVy = math.clamp((runWantY - moveTowardRoot.Position.Y) / 0.12, -runStyleSpeed * runClimbShare, runStyleSpeed * runClimbShare)
						local runHorizontal = unit * math.min(math.sqrt(math.max(runStyleSpeed * runStyleSpeed - runVy * runVy, 0)), magnitude / 0.05)

						pcall(function()
							moveTowardRoot.AssemblyLinearVelocity = Vector3.new(runHorizontal.X, runVy, runHorizontal.Z)
						end)

						return
					end

					pcall(function()
						if stop or magnitude <= 0.01 then
							if humanoid then
								if safeCarry.RunStyle == "Walk" then
									humanoid:MoveTo(moveTowardRoot.Position)
								end

								humanoid:Move(Vector3.zero, false)
							end

							if safeCarry.RunStyle ~= "Walk" then
								moveTowardRoot.AssemblyLinearVelocity = Vector3.new(0, moveTowardRoot.AssemblyLinearVelocity.Y, 0)
							end
						elseif safeCarry.RunStyle == "Walk" then
							if humanoid then
								humanoid:MoveTo(moveTowardRoot.Position + unit * math.min(magnitude, 30))
							end
						else
							local runSpeed = safeCarry.Cap(legSpeed or safeCarry.RunSpeed)
							local flatVelocity = unit * math.min(math.max(saeApi.WalkSpeed() * runSpeed * speedMul, 8), magnitude / 0.05)
							moveTowardRoot.AssemblyLinearVelocity = Vector3.new(flatVelocity.X, moveTowardRoot.AssemblyLinearVelocity.Y, flatVelocity.Z)

							if safeCarry.RunAnimate and humanoid then
								humanoid:Move(unit, false)
							end
						end
					end)
				end

				while os.clock() - now < 240 do
					if shouldCancelSteal(runToPlayer) then
						return false
					end
					if arrivedByTp then
						break
					end
					local runLoopRoot = saeApi.Root()
					if not runLoopRoot then
						return false
					end
					local now4 = os.clock()
					local runDelta = math.max(now4 - now2, 0.0041666666666666666)
					local vector = Vector3.new(position.X - runLoopRoot.Position.X, 0, position.Z - runLoopRoot.Position.Z)
					if str3 == "field" and vector.Magnitude <= 2.5 and (runHeight <= 0.5 or runLoopRoot.Position.Y - runY < 4) then
						break
					end
					local runStepSpeed, runStepLane, flag3 = runHuman.Step(runDelta, humanoid, humanoid and humanoid.FloorMaterial ~= Enum.Material.Air)

					if vector.Magnitude <= 15 then
						flag3 = false
					end

					local vector2 = position

					if str3 == "safe" and runHome then
						if (Vector3.new(runHome.X, 0, runHome.Z) - Vector3.new(runLoopRoot.Position.X, 0, runLoopRoot.Position.Z)).Magnitude <= 6 then
							str3 = "field"
							raiseToRunHeight()
						end

						str2 = "Walking out to the safe zone"
						vector2 = runHome
					else
						if not safeCarry.StraightRun and runHeight <= 0.5 and math.abs(position.X - runLoopRoot.Position.X) > 25 then
							vector2 = Vector3.new(position.X, position.Y, math.clamp(runLaneZ + runStepLane, -425, -300))
						end

						str2 = string.format("Running to the egg, %d studs left", math.floor(vector.Magnitude + 0.5))
					end

					local runAvoidedPoint, runDangerName = safeCarry.Avoid(runLoopRoot.Position, vector2)

					if runDangerName then
						str2 = "Walking around " .. tostring(runDangerName)
					end

					moveToward(runLoopRoot, runAvoidedPoint, runStepSpeed, flag3)

					if now4 - now3 >= 1.5 then
						if not flag3 and position2 and (runLoopRoot.Position - position2).Magnitude < 3 and humanoid then
							pcall(jumpHumanoid, humanoid)
						end

						position2 = runLoopRoot.Position
						now3 = now4
					end

					RunService.Heartbeat:Wait()
					now2 = now4
				end

				local postRunRoot = saeApi.Root()

				if postRunRoot then
					moveToward(postRunRoot, postRunRoot.Position, 1, true)
				end

				local vector = nil

				if postRunRoot then
					local vector2 = Vector3.new(postRunRoot.Position.X - position.X, 0, postRunRoot.Position.Z - position.Z)
					local vector3 = vector2.Magnitude > 0.1 and vector2.Unit * 2 or Vector3.zero
					vector = Vector3.new(position.X + vector3.X, postRunRoot.Position.Y, position.Z + vector3.Z)
				end

				local function applyHoldPose(holdRoot, holdX, holdZ)
					local diff = Vector3.new(holdX - holdRoot.Position.X, 0, holdZ - holdRoot.Position.Z)
					if diff.Magnitude > 1.5 then
						local rotation = holdRoot.CFrame.Rotation
						holdRoot.CFrame = CFrame.new(holdX, holdRoot.Position.Y, holdZ) * rotation
					end
					holdRoot.AssemblyLinearVelocity = Vector3.new(0, math.min(holdRoot.AssemblyLinearVelocity.Y, 0), 0)
				end

				local function holdBeat()
					local waitRoot = saeApi.Root()
					if not waitRoot or not vector or saeApi.Steal.Carrying or saeApi.AntiGuard.Busy then
						return
					end
					pcall(applyHoldPose, waitRoot, vector.X, vector.Z)
				end
				local connection = RunService.Heartbeat:Connect(holdBeat)

				local function finishRun(result)
					connection:Disconnect()
					return result
				end

				local runGuard = guardForArea(runToEgg)
				local now4 = os.clock()
				local reactDelay = safeCarry.React(safeCarry.ReactMin, safeCarry.ReactMax)

				while true do
					if shouldCancelSteal(runToPlayer) then
						return (finishRun(false))
					elseif arrivedByTp and saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(runToEgg.Uid) then
						break
					else
						local guardWaited = os.clock() - now4
						local guardWaitTime = safeCarry.RunWait + reactDelay
						local flag3 = not safeCarry.WaitGuard or not runGuard or runGuard:GetAttribute("GuardState") == "Sleeping"
						if guardWaited >= guardWaitTime and (flag3 or guardWaited >= guardWaitTime + 15) then
							break
						end
						str2 = guardWaited < guardWaitTime and string.format("Waiting before the grab, %.1fs", guardWaitTime - guardWaited) or "Waiting for the guard to sleep"
						RunService.Heartbeat:Wait()
					end
				end

				str2 = "Taking the egg"
				local runGrabbed = grabEggTimed(runToEgg, runToPlayer, 0.8, nil)

				if not runGrabbed and not shouldCancelSteal(runToPlayer) then
					runGrabbed = grabEggAtPrompt(runToEgg, runToPlayer)
				end

				finishRun()
				if not runGrabbed then
					return false
				end
				saeApi.Steal.LastFinishedAt = os.clock()
				return true
			end)

			do
				local innerRunTo = saeApi.SafeCarry.RunTo
				saeApi.SafeCarry.RunTo = CTN_NO_VIRTUALIZE(function(...)
					local packed = table.pack(pcall(innerRunTo, ...))
					if saeApi.SemiRotate then
						local info = saeApi.SemiRotate
						saeApi.SemiRotate = nil
						pcall(function()
							info.Hum.AutoRotate = info.Old
						end)
					end
					if saeApi.SemiFrozen and not (packed[1] and packed[2] == true) then
						saeApi.SemiFrozen = false
						pcall(LinkhiveLib.ReleaseCamera)
					end
					if not packed[1] then
						error(packed[2], 0)
					end
					return table.unpack(packed, 2, packed.n)
				end)
			end

			saeApi.SafeCarry.Pace = CTN_NO_VIRTUALIZE(function()
				local paceRunSpeed = tonumber(saeApi.SafeCarry.RunSpeed) or 1
				paceRunSpeed = saeApi.SafeCarry.Cap(paceRunSpeed)
				return math.max(saeApi.WalkSpeed() * paceRunSpeed, 16)
			end)

			saeApi.SafeCarry.Plan = CTN_NO_VIRTUALIZE(function(areaId, distance, mult)
				local safeCarry = saeApi.SafeCarry
				local character = localPlayer.Character

				if character then
					character:FindFirstChildOfClass("Humanoid")
				end

				local planWalkSpeed = saeApi.WalkSpeed()
				mult = mult or safeCarry.Mult or 1

				if safeCarry.SameSpeedBigEggs then
					mult = math.max(mult, safeCarry.LightMult)
				end

				local planCarrySpeed = planWalkSpeed * safeCarry.Cap(safeCarry.CarryRatio) * mult
				local fastSpeed = planCarrySpeed * safeCarry.SpeedRatio
				local excess = safeCarry.ExcessSeconds * planCarrySpeed
				local limit

				if distance and distance > excess then
					limit = math.min(fastSpeed, planCarrySpeed * distance / (distance - excess))
				else
					limit = fastSpeed
				end

				local guards = tbl.Guards
				local flag3 = type(guards) == "table" and type(guards.Directory) == "table" and guards.Directory[tostring(areaId)] or nil
				local planGuardSpeed = type(flag3) == "table" and tonumber(flag3.WalkSpeed) or 0

				if not safeCarry.BeatGuard then
					return math.min(math.max(math.min(planCarrySpeed * safeCarry.EasyRatio, limit), planCarrySpeed), math.max(planWalkSpeed * 1.15, planCarrySpeed)), true, planCarrySpeed, limit, planGuardSpeed
				end
				local guardTarget = math.max(planGuardSpeed + safeCarry.GuardMargin, planCarrySpeed * safeCarry.MinRatio)
				local planBeatSpeed = math.max(guardTarget, planGuardSpeed * safeCarry.GuardRatio)

				if limit < guardTarget then
					local stretchFast = planCarrySpeed * safeCarry.SpeedRatio
					local stretchExcess = safeCarry.StretchSeconds * planCarrySpeed
					local stretchLimit

					if distance and distance > stretchExcess then
						stretchLimit = math.min(stretchFast, planCarrySpeed * distance / (distance - stretchExcess))
					else
						stretchLimit = stretchFast
					end

					local stretchTarget = planGuardSpeed + math.max(safeCarry.GuardMargin, 1)
					if stretchTarget <= stretchLimit then
						return stretchTarget, true, planCarrySpeed, stretchLimit, planGuardSpeed
					end
				end

				return math.max(math.min(planBeatSpeed, limit), planCarrySpeed), guardTarget <= limit, planCarrySpeed, limit, planGuardSpeed
			end)

			saeApi.SafeCarry.Unsafe = CTN_NO_VIRTUALIZE(function(unsafeEgg)
				local safeCarry = saeApi.SafeCarry
				if not safeCarry.Enabled or type(unsafeEgg) ~= "table" or not unsafeEgg.Uid or not safeCarry.Blocked[unsafeEgg.Uid] then
					return nil
				end
				return string.format("the guard caught you with this %s before, skipping it", tostring(unsafeEgg.Category))
			end)

			saeApi.SafeCarry.Settle = CTN_NO_VIRTUALIZE(function(settlePlayer, settleEgg)
				local safeCarry = saeApi.SafeCarry
				local character = localPlayer.Character

				if character then
					character:FindFirstChildOfClass("Humanoid")
				end

				math.max(saeApi.WalkSpeed() * safeCarry.CarryRatio * (safeCarry.Seen[tostring(settleEgg.Category)] or safeCarry.GuessMult) * safeCarry.WaitRate, 1)
				local baseWait = safeCarry.BaseWait
				local settleGuard = guardForArea(settleEgg)

				while true do
					if shouldCancelSteal(settlePlayer) then
						return false
					else
						local settleElapsed = os.clock() - (safeCarry.JumpAt or 0)
						local flag3 = not safeCarry.WaitGuard or not settleGuard or settleGuard:GetAttribute("GuardState") == "Sleeping"
						if settleElapsed >= baseWait and (flag3 or settleElapsed >= baseWait + 15) then
							break
						end

						if settleElapsed < baseWait then
							str2 = string.format("Letting the jump settle, %.1fs", baseWait - settleElapsed)
						else
							str2 = "Waiting for the guard to sleep"
						end

						RunService.Heartbeat:Wait()
					end
				end

				return true
			end)

			saeApi.MonitorAction = saeApi.MonitorAction or function(monitorFn)
				local ok, result = pcall(debug.getconstants, monitorFn)
				if not ok or type(result) ~= "table" then
					return false
				end

				for _, constant in pairs(result) do
					local flag3 = type(constant) == "string"

					if flag3 then
						flag3 = constant == "Relocate" or constant == "SetWalkSpeed" or constant == "BeginRagdoll" or constant == "EndRagdoll" or constant == "BeginImpulse"
					end

					if flag3 then
						return true
					end
				end

				return false
			end

			saeApi.SafeCarry.Regrab = CTN_NO_VIRTUALIZE(function(regrabPlayer, uid, force)
				local sc = saeApi.SafeCarry

				if saeApi.Steal.Carrying then
					return true
				end

				if not sc.Teleport or (saeApi.AntiGuard.Enabled and not force) then
					return false
				end

				if saeApi.EggTooFar and saeApi.EggTooFar(uid or saeApi.Steal.CarryUid) then
					str2 = "Semi TP: the egg moved too far away, starting over"
					return false
				end

				local eggPos = eggBottomPosition(uid or saeApi.Steal.CarryUid)
				local root = saeApi.Root()

				if eggPos and root and Vector3.new(root.Position.X - eggPos.X, 0, root.Position.Z - eggPos.Z).Magnitude > 40 then
					str2 = "Instant TP: the egg fell far behind, teleporting onto it"
					pcall(function()
						root.CFrame = CFrame.new(eggPos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 1.5707963267948966, 0)
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
					end)
				else
					str2 = "Instant TP: the egg fell close, running back to it"
				end

				return chaseAndGrabEgg(regrabPlayer, uid) and saeApi.Steal.Carrying and not saeApi.Steal.WrongEgg(uid or saeApi.Steal.CarryUid)
			end)

			saeApi.SafeCarry.LineDropHome = CTN_NO_VIRTUALIZE(function(lineDropPlayer)
				if LinkhiveLib.ReleaseCamera and not (LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen()) then pcall(LinkhiveLib.ReleaseCamera) end
				local safeCarry = saeApi.SafeCarry
				local steal = saeApi.Steal
				local carryUid = steal.CarryUid
				local lineDropHome = stealHome()
				local lineDropRoot = saeApi.Root()
				if type(carryUid) ~= "string" or not lineDropHome or not lineDropRoot then
					return false
				end
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("SeparationLine")
				local x = world and world:IsA("BasePart") and world.Position.X or 552.2
				local y = world and world:IsA("BasePart") and world.Position.Y or 67.67
				local disabledConnections = {}

				pcall(function()
					for _, signal in ipairs({ RunService.Heartbeat, RunService.PreSimulation, RunService.PostSimulation }) do
						for _, connection in ipairs(getconnections(signal)) do
							local ok, result = pcall(function()
								return connection.Function
							end)

							if ok and type(result) == "function" then
								local ok2, result2 = pcall(debug.info, result, "s")

								if ok2 and string.find(tostring(result2), "UGI", 1, true) and not saeApi.MonitorAction(result) then
									local ok3, result3 = pcall(function()
										return connection.Enabled
									end)

									if not ok3 or result3 ~= false then
										if pcall(function()
											connection:Disable()
										end) then
											table.insert(disabledConnections, connection)
										end
									end
								end
							end
						end
					end
				end)

				local flag3 = false
				local connection = nil

				pcall(function()
					connection = networking["RE/RigSync/Refresh"].OnClientEvent:Connect(function(rigSyncAction)
						if (type(rigSyncAction) == "table" and rigSyncAction.Action == "Relocate") or (type(rigSyncAction) == "string" and rigSyncAction:find('"Action":"Relocate"', 1, true)) then
							flag3 = true
						end
					end)
				end)

				local currentCamera = workspace.CurrentCamera
				local cameraState = nil

				local function freezeCamera()
					if cameraState or not currentCamera or safeCarry.StopMode then
						return
					end
					cameraState = { Type = currentCamera.CameraType, CFrame = currentCamera.CFrame }
					saeApi.CameraFrozen = cameraState.Type

					pcall(function()
						currentCamera.CameraType = Enum.CameraType.Scriptable
						currentCamera.CFrame = cameraState.CFrame
					end)
				end

				local function restoreCamera()
					if not cameraState or not currentCamera then
						return
					end
					local savedCamera = cameraState
					cameraState = nil
					saeApi.CameraFrozen = nil

					pcall(function()
						currentCamera.CameraType = savedCamera.Type
					end)
				end

				local function cleanupLineDrop()
					restoreCamera()
					pcall(saeApi.CarryCap.Off)
					pcall(saeApi.DropClone)

					if connection then
						connection:Disconnect()
						connection = nil
					end

					for _, reEnableConnection in ipairs(disabledConnections) do
						pcall(function()
							reEnableConnection:Enable()
						end)
					end

					table.clear(disabledConnections)
				end

				local now = os.clock()

				local function moveToForDuration(durationTarget, durationSpeed, moveDuration, stopFn)
					local durationElapsed = 0

					while durationElapsed < moveDuration and not shouldCancelSteal(lineDropPlayer) do
						local moveLoopRoot = saeApi.Root()
						if not moveLoopRoot then
							return false
						end

						if stopFn and stopFn() then
							return true
						end
						local vector = Vector3.new(durationTarget.X - moveLoopRoot.Position.X, 0, durationTarget.Z - moveLoopRoot.Position.Z)
						if vector.Magnitude < 2.5 then
							return true
						end
						local moveVelocity = vector.Unit * math.min(durationSpeed, vector.Magnitude / 0.05)

						pcall(setPartVelocityXZ, moveLoopRoot, moveVelocity.X, moveVelocity.Z)

						durationElapsed += RunService.Heartbeat:Wait()
					end

					return false
				end

				detach()
				local lineLaneZ = math.clamp(lineDropRoot.Position.Z, -425, -300)
				local vector = Vector3.new(x + (safeCarry.Hops and safeCarry.HopStop or safeCarry.LineGap), y + 3.35, lineLaneZ)

				local crossCheckpoint = Vector3.new(x - 7, lineDropHome.Y, lineLaneZ)
				local function crossLine(ratio, stopFn)
					moveToForDuration(crossCheckpoint, saeApi.WalkSpeed() * ratio, 6, stopFn)

					if steal.Carrying and safeCarry.LastDelivered < now and not shouldCancelSteal(lineDropPlayer) then
						moveToForDuration(lineDropHome, saeApi.WalkSpeed() * ratio, 6, stopFn)
					end
				end

				if lineDropRoot.Position.X < x - 2 then
					str2 = "Already in the safe zone"

					if not steal.Carrying then
						chaseAndGrabEgg(lineDropPlayer, carryUid)
					end

					if steal.Carrying then
						saeApi.ClearClones()
					end

					if steal.Carrying and safeCarry.LastDelivered < now and not shouldCancelSteal(lineDropPlayer) then
						crossLine(safeCarry.Cap(safeCarry.CrossRatio), function()
							return safeCarry.LastDelivered >= now or not steal.Carrying
						end)
					end
					local settle = 0

					while settle < 2 and safeCarry.LastDelivered < now and steal.Carrying and not shouldCancelSteal(lineDropPlayer) do
						settle += RunService.Heartbeat:Wait()
					end
					cleanupLineDrop()
					return safeCarry.LastDelivered >= now
				end

				local function findEggRecord()
					local rfEggWorldAskFieldEggSnapshot = networking:FindFirstChild("RF/EggWorld/AskFieldEggSnapshot")

					local ok, result = pcall(function()
						return rfEggWorldAskFieldEggSnapshot:InvokeServer()
					end)

					local records = ok and type(result) == "table" and result.Records or nil

					if type(records) == "table" then
						for _, record in pairs(records) do
							if type(record) == "table" and record.Uid == carryUid then
								return record
							end
						end
					end

					return nil
				end

				local magnitude = Vector3.new(lineDropRoot.Position.X - x, 0, lineDropRoot.Position.Z - lineLaneZ).Magnitude
				local max = math.max
				local carryRatio = safeCarry.Cap(safeCarry.CarryRatio)
				local directCarrySpeed = max(saeApi.WalkSpeed() * carryRatio * (tonumber(safeCarry.Mult) or safeCarry.LightMult), 1)
				local directMargin = safeCarry.DirectMargin
				local directTime = math.max(0, (magnitude - safeCarry.DirectBudget) / directCarrySpeed) + directMargin

				if safeCarry.CrossNow then
					directTime = safeCarry.DirectMargin
				end

				local function landAtLine()
					local landRoot = saeApi.Root()
					if not landRoot then
						return
					end

					if safeCarry.Teleport and landRoot.Position.X <= vector.X + 1 and landRoot.Position.Y > vector.Y - 25 then
						pcall(function()
							landRoot.AssemblyLinearVelocity = Vector3.zero
						end)
						return
					end

					pcall(function()
						landRoot.CFrame = CFrame.new(vector) * CFrame.Angles(0, 1.5707963267948966, 0)
						landRoot.AssemblyLinearVelocity = Vector3.zero
						landRoot.AssemblyAngularVelocity = Vector3.zero
					end)
				end

				freezeCamera()

				if safeCarry.Hops then
					local hopRoot = saeApi.Root()

					if hopRoot then
						local hopY = hopRoot.Position.Y + safeCarry.HopLift
						local x2 = hopRoot.Position.X
						local hopRatio = safeCarry.HopRatio
						local hopStep = math.max(saeApi.WalkSpeed() * hopRatio, 40)
						local hopStartX = x2
						local hopStops = 0
						local hopRetries = 0
						local lastImpulse = saeApi.Analyzer.ImpulseAt
						local function eggAtNest()
							local record = findEggRecord()
							return record ~= nil and record.State == "Slot"
						end
						local hopStopsWanted = safeCarry.StopMode and not safeCarry.Straight and math.clamp(math.floor(tonumber(safeCarry.Stops) or 3) - 1, 0, 5) or 0

						if not (LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen()) then
							pcall(saeApi.PostClone)
						end

						if not (safeCarry.Teleport and safeCarry.TpFpsCap == false) then
							pcall(saeApi.CarryCap.On)
						end

						local midRegrabs = 0

						while x2 - hopStep > vector.X and (steal.Carrying or (safeCarry.Teleport and not safeCarry.StopMode and midRegrabs < 4 and not shouldCancelSteal(lineDropPlayer) and (function()
							midRegrabs += 1
							local regrabbed = saeApi.SafeCarry.Regrab(lineDropPlayer, carryUid)
							local regrabRoot = saeApi.Root()

							if regrabbed and regrabRoot then
								x2 = math.min(x2, regrabRoot.Position.X)
							end

							return regrabbed
						end)())) and not shouldCancelSteal(lineDropPlayer) do
							x2 -= hopStep
							saeApi.Trip = { Phase = "Hopping", Progress = (hopStartX - x2) / math.max(hopStartX - vector.X, 1), Stop = hopStops + 1, Stops = hopStopsWanted + 1, At = os.clock() }
							pcall(saeApi.Analyzer.Event, "hop", string.format("x=%.0f", x2))
							str2 = string.format("Line Drop: hopping home, X %d", math.floor(x2))
							local hopHeld = 0

							while hopHeld < safeCarry.HopGap do
								local hopLoopRoot = saeApi.Root()

								if hopLoopRoot then
									pcall(placePart, hopLoopRoot, CFrame.new(x2, hopY, lineLaneZ) * CFrame.Angles(0, 1.5707963267948966, 0))
								end

								hopHeld += RunService.Heartbeat:Wait()
							end

							local checkRoot = saeApi.Root()
							local impulsed = saeApi.Analyzer.ImpulseAt > lastImpulse
							lastImpulse = math.max(lastImpulse, saeApi.Analyzer.ImpulseAt)
							local tooFast = checkRoot ~= nil and checkRoot.AssemblyLinearVelocity.Magnitude > 150
							local pulledBack = flag3 or impulsed or tooFast or (checkRoot ~= nil and checkRoot.Position.X - x2 > 10)

							if pulledBack and steal.Carrying and not shouldCancelSteal(lineDropPlayer) then
								flag3 = false
								if eggAtNest() then
									cleanupLineDrop()
									str2 = "Delivery Stop: the egg went back to its nest, stopping"
									pcall(saeApi.Analyzer.Event, "nest", "egg back at its origin")
									return false
								end
								hopRetries += 1
								pcall(saeApi.Analyzer.Event, "pullback", string.format("retry %d at x=%.0f", hopRetries, x2))

								if hopRetries <= 6 then
									str2 = string.format("Delivery Stop: pulled back, retry %d/6", hopRetries)
									saeApi.Trip = { Phase = "Hopping", Progress = (hopStartX - x2) / math.max(hopStartX - vector.X, 1), Stop = hopStops + 1, Stops = hopStopsWanted + 1, At = os.clock() }
									local settleT = 0

									while settleT < 0.25 and not shouldCancelSteal(lineDropPlayer) do
										settleT += RunService.Heartbeat:Wait()
									end

									local realRoot = saeApi.Root()

									if realRoot then
										x2 = math.min(realRoot.Position.X, hopStartX)
									end

									continue
								else
									str2 = "Delivery Stop: pulled back too often, finishing from here"
								end
							end

							if hopStops < hopStopsWanted and (hopStartX - x2) / math.max(hopStartX - vector.X, 1) >= (hopStops + 1) / (hopStopsWanted + 1) then
								hopStops += 1
								str2 = string.format("Delivery step %d/%d", hopStops, hopStopsWanted + 1)
								pcall(saeApi.Analyzer.Event, "step", string.format("%d/%d at x=%.0f", hopStops, hopStopsWanted + 1, x2))

								local function tripStop()
									saeApi.Trip = { Phase = "Stop", Progress = (hopStartX - x2) / math.max(hopStartX - vector.X, 1), Stop = hopStops, Stops = hopStopsWanted + 1, At = os.clock() }
								end

								tripStop()
								local stepRoot = saeApi.Root()
								local ground = nil

								if stepRoot then
									local params = RaycastParams.new()
									params.FilterType = Enum.RaycastFilterType.Exclude
									params.FilterDescendantsInstances = { localPlayer.Character, saeApi.StealClone }
									params.IgnoreWater = true
									local hit = workspace:Raycast(Vector3.new(x2, hopY + 5, lineLaneZ), Vector3.new(0, -400, 0), params)

									if hit and hit.Material ~= Enum.Material.Water then
										ground = hit.Position
									end
								end

								pcall(saeApi.Analyzer.Event, "ground", ground ~= nil and string.format("y=%.1f", ground.Y) or "none")

								if ground and carryUid then
									pcall(function()
										stepRoot.CFrame = CFrame.new(ground + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 1.5707963267948966, 0)
										stepRoot.AssemblyLinearVelocity = Vector3.zero
										stepRoot.AssemblyAngularVelocity = Vector3.zero
									end)

									local stepSpot = ground + Vector3.new(0, 3.5, 0)

									saeApi.HoldForDrop(0.12, function(r)
										local off = r.Position - stepSpot
										return Vector3.new(off.X, 0, off.Z).Magnitude > 4 or math.abs(off.Y) > 8
									end, function()
										local r = saeApi.Root()
										if r then
											r.CFrame = CFrame.new(stepSpot) * CFrame.Angles(0, 1.5707963267948966, 0)
										end
									end, function()
										return shouldCancelSteal(lineDropPlayer)
									end, tripStop)

									str2 = string.format("Delivery step %d/%d: dropping the egg", hopStops, hopStopsWanted + 1)
									pcall(function()
										local list = (LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen()) and LinkhiveLib.SemiLog
										if list and stepRoot then
											list[#list + 1] = string.format("%.1f Delivery Stop: the clown drops the egg (step %d) at x=%.0f z=%.0f", os.clock() % 1000, hopStops, stepRoot.Position.X, stepRoot.Position.Z)
										end
									end)
									local eggState = tbl.EggState

									if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
										pcall(eggState.DropFieldEgg, "PlayerRequest")
									end

									local dropWait = 0

									while steal.Carrying and dropWait < 1 and not shouldCancelSteal(lineDropPlayer) do
										dropWait += RunService.Heartbeat:Wait()
										tripStop()
									end

									if hopStops == 1 and saeApi.SemiAtDrop and LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen() then
										saeApi.SemiFrozen = false
										saeApi.SemiAtDrop = false
										pcall(LinkhiveLib.ReleaseCamera)
									end

									if not steal.Carrying and eggAtNest() then
										cleanupLineDrop()
										str2 = "Delivery Stop: the egg went back to its nest, stopping"
										return false
									end

									if not steal.Carrying then
										str2 = string.format("Delivery step %d/%d: taking the egg back", hopStops, hopStopsWanted + 1)
										tripStop()

										if not chaseAndGrabEgg(lineDropPlayer, carryUid) or not steal.Carrying then
											cleanupLineDrop()
											str2 = "Delivery Stop: could not take the egg back"
											return false
										end
									end

									local backRoot = saeApi.Root()

									if backRoot then
										pcall(function()
											backRoot.CFrame = CFrame.new(x2, hopY, lineLaneZ) * CFrame.Angles(0, 1.5707963267948966, 0)
											backRoot.AssemblyLinearVelocity = Vector3.zero
											backRoot.AssemblyAngularVelocity = Vector3.zero
										end)
									end
								else
									local held = 0

									while held < 0.3 and steal.Carrying and not shouldCancelSteal(lineDropPlayer) do
										local stopRoot = saeApi.Root()

										if stopRoot then
											pcall(placePart, stopRoot, CFrame.new(x2, hopY, lineLaneZ) * CFrame.Angles(0, 1.5707963267948966, 0))
										end

										held += RunService.Heartbeat:Wait()
										tripStop()
									end
								end
							end
						end
					end
				end

				if safeCarry.StopMode and not steal.Carrying then
					local nestRecord = findEggRecord()

					if nestRecord and nestRecord.State == "Slot" then
						cleanupLineDrop()
						str2 = "Delivery Stop: the egg went back to its nest, stopping"
						return false
					end
				end

				str2 = "Line Drop: landing next to the line"

				pcall(function()
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { localPlayer.Character, saeApi.StealClone }
					params.IgnoreWater = true
					local hit = workspace:Raycast(vector + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)

					if hit and hit.Material ~= Enum.Material.Water and math.abs(hit.Position.Y - vector.Y) < 40 then
						vector = Vector3.new(vector.X, hit.Position.Y + 3.5, vector.Z)
					end
				end)

				landAtLine()

				for attempt = 1, 3 do
					local settle = 0

					while settle < (safeCarry.Teleport and 0.08 or 0.15) and not shouldCancelSteal(lineDropPlayer) do
						settle += RunService.Heartbeat:Wait()
					end
					local landed = saeApi.Root()

					if steal.Carrying and landed and ((safeCarry.Teleport and landed.Position.X - vector.X > 12) or (not safeCarry.Teleport and Vector3.new(landed.Position.X - vector.X, 0, landed.Position.Z - vector.Z).Magnitude > 12) or landed.Position.Y < vector.Y - 25) then
						str2 = "Line Drop: landing retry " .. attempt
						landAtLine()
					else
						break
					end
				end

				if safeCarry.Teleport then
					saeApi.ClearClones()
				end

				if safeCarry.Hops and steal.Carrying then
					local teleporting = safeCarry.Teleport
					saeApi.HoldForDrop(teleporting and 0.05 or safeCarry.DropDelay, function(r)
						if r.Position.Y < vector.Y - 25 then
							return true
						end
						if teleporting then
							return r.Position.X - vector.X > 6
						end
						return Vector3.new(r.Position.X - vector.X, 0, r.Position.Z - vector.Z).Magnitude > 6
					end, landAtLine, function()
						return not steal.Carrying or shouldCancelSteal(lineDropPlayer)
					end)

					if steal.Carrying then
						str2 = "Line Drop: dropping the egg next to the line"
						if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
							pcall(saeApi.SetStealCoverStatus, "safe")
						end
						local eggState = tbl.EggState

						if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
							pcall(eggState.DropFieldEgg, "PlayerRequest")
						end

						local dropWait = 0

												while steal.Carrying and dropWait < 1 and not shouldCancelSteal(lineDropPlayer) do
							dropWait += RunService.Heartbeat:Wait()
						end

						if saeApi.SemiAtDrop and not steal.Carrying and LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen() then
							saeApi.SemiFrozen = false
							saeApi.SemiAtDrop = false
							pcall(LinkhiveLib.ReleaseCamera)
						end

						if safeCarry.Teleport and not steal.Carrying then
							restoreCamera()
							saeApi.ClearClones()
							str2 = "Instant TP: egg down, forcing the grab"
							local dropRoot = saeApi.Root()

							if dropRoot then
								pcall(function()
									dropRoot.AssemblyLinearVelocity = Vector3.zero
									dropRoot.AssemblyAngularVelocity = Vector3.zero
								end)
							end
							chaseAndGrabEgg(lineDropPlayer, carryUid)

							if steal.Carrying then
								saeApi.ClearClones()

								if not saeApi.AntiGuard.Enabled then
									cleanupLineDrop()
									str2 = "Instant TP: egg retaken, heading to the safe zone"
									return saeApi.SafeCarry.Home(lineDropPlayer)
								end
							end
						end
					end
				end

				restoreCamera()

				if safeCarry.ShakeTime > 0 then
					local vector2 = Vector3.new(x - safeCarry.ShakeInside, vector.Y, lineLaneZ)
					local flag4 = false
					local shakeElapsed = 0

					while shakeElapsed < safeCarry.ShakeTime and steal.Carrying and not shouldCancelSteal(lineDropPlayer) do
						str2 = "Line Drop: shaking at the line"
						flag4 = not flag4
						local shakeRoot = saeApi.Root()

						if shakeRoot then
							pcall(placePart, shakeRoot, CFrame.new(flag4 and vector2 or vector) * CFrame.Angles(0, 1.5707963267948966, 0))
						end

						shakeElapsed += RunService.Heartbeat:Wait()
					end

					landAtLine()
				end

				local flag4 = directTime < safeCarry.LineWait
				local lineWaitElapsed = 0
				local reJumpCount = 1

				while true do
					local flag5 = steal.Carrying and lineWaitElapsed < safeCarry.LineWait

					if flag5 then
						flag5 = not (flag4 and lineWaitElapsed >= directTime)
					end

					if flag5 and not shouldCancelSteal(lineDropPlayer) then
						if flag4 then
							str2 = string.format("Line Drop: stepping over the line in %.1fs", math.max(directTime - lineWaitElapsed, 0))
						else
							str2 = string.format("Line Drop: crossing needs %.1fs, waiting for the guard, %.0fs left", directTime, safeCarry.LineWait - lineWaitElapsed)
						end

						if flag3 and safeCarry.ReJump and reJumpCount < 40 and not isRagdolled() then
							flag3 = false
							reJumpCount += 1
							str2 = "Line Drop: pulled back, jumping to the line again"
							landAtLine()
						end

						lineWaitElapsed += RunService.Heartbeat:Wait()
						continue
					end

					break
				end

				if steal.Carrying and flag4 and lineWaitElapsed >= directTime and not shouldCancelSteal(lineDropPlayer) then
					str2 = "Line Drop: stepping over the line"
					local crossRatio = safeCarry.Cap(safeCarry.CrossRatio)

					crossLine(crossRatio, function()
						return safeCarry.LastDelivered >= now or not steal.Carrying
					end)

					local crossWait = 0

					while crossWait < 1.5 and safeCarry.LastDelivered < now and steal.Carrying and not shouldCancelSteal(lineDropPlayer) do
						crossWait += RunService.Heartbeat:Wait()
					end

					if safeCarry.LastDelivered >= now then
						cleanupLineDrop()
						return true
					end
				end

				if steal.Carrying then
					cleanupLineDrop()
					str2 = "Line Drop: the guard never came, dropping the egg"
					local eggState = tbl.EggState

					if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
						pcall(eggState.DropFieldEgg, "PlayerRequest")
					end

					return false
				end

				if safeCarry.GetUp then
					task.spawn(function()
						local getUpWait = 0

						while getUpWait < 1.5 do
							local character = localPlayer.Character
							local humanoid = character and character:FindFirstChildOfClass("Humanoid")

							if humanoid then
								pcall(standHumanoid, humanoid)
							end

							getUpWait += RunService.Heartbeat:Wait()
						end
					end)
				end

				local snapWait = 0

				while not safeCarry.SnapPickup and not safeCarry.GetUp and isRagdolled() and snapWait < 6 and not shouldCancelSteal(lineDropPlayer) do
					str2 = "Line Drop: egg is down at the line, getting up"
					snapWait += RunService.Heartbeat:Wait()
				end

				local pickupAttempts = 0

				while not shouldCancelSteal(lineDropPlayer) and pickupAttempts < 6 do
					pickupAttempts += 1
					local lineEggPos = eggBottomPosition(carryUid)

					if not lineEggPos then
						cleanupLineDrop()
						str2 = "Line Drop: the egg is gone"
						return false
					end

					local lineEggRecord = findEggRecord()

					if lineEggRecord and lineEggRecord.State == "Slot" then
						cleanupLineDrop()
						str2 = "Line Drop: the egg went back to its nest"
						return false
					end

					str2 = "Line Drop: picking the egg up at the line"

					if safeCarry.Teleport then
						str2 = "Instant TP: taking the egg back"

						if chaseAndGrabEgg(lineDropPlayer, carryUid) and steal.Carrying then
							break
						end
					end
					local pickupTime

					if safeCarry.SnapPickup then
						local snapPickupRoot = saeApi.Root()

						if snapPickupRoot then
							pcall(function()
								snapPickupRoot.CFrame = CFrame.new(lineEggPos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 1.5707963267948966, 0)
								snapPickupRoot.AssemblyLinearVelocity = Vector3.zero
							end)
						end

						pickupTime = 5
					else
						local pickupRatio = safeCarry.Cap(safeCarry.PickupRatio)
						moveToForDuration(lineEggPos, saeApi.WalkSpeed() * pickupRatio, 5)
						pickupTime = 2.5
					end

					local pickupElapsed = 0

					while not steal.Carrying and pickupElapsed < pickupTime and not shouldCancelSteal(lineDropPlayer) do
						if safeCarry.Teleport and flag3 then
							flag3 = false
							lineEggPos = eggBottomPosition(carryUid) or lineEggPos
							local backRoot = saeApi.Root()

							if backRoot then
								str2 = "Instant TP: pulled back, returning to the egg"
								pcall(function()
									backRoot.CFrame = CFrame.new(lineEggPos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 1.5707963267948966, 0)
									backRoot.AssemblyLinearVelocity = Vector3.zero
								end)
							end
						end

						task.spawn(carryFieldEggByUid, carryUid)

						if safeCarry.SnapPickup then
							local snapFollowRoot = saeApi.Root()
							lineEggPos = eggBottomPosition(carryUid) or lineEggPos

							if snapFollowRoot and Vector3.new(snapFollowRoot.Position.X - lineEggPos.X, 0, snapFollowRoot.Position.Z - lineEggPos.Z).Magnitude > 3 then
								pcall(function()
									snapFollowRoot.CFrame = CFrame.new(lineEggPos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 1.5707963267948966, 0)
									snapFollowRoot.AssemblyLinearVelocity = Vector3.zero
								end)
							end
						end

						pickupElapsed += task.wait((safeCarry.SnapPickup or safeCarry.Teleport) and 0.08 or 0.15)
					end

					if steal.Carrying and not steal.WrongEgg(carryUid) then
						if safeCarry.Teleport then
							saeApi.ClearClones()
						end
						break
					end
				end

				if not steal.Carrying then
					cleanupLineDrop()
					str2 = "Line Drop: could not pick the egg up again"
					return false
				end

				local lineFinalRoot = saeApi.Root()

				if lineFinalRoot and lineFinalRoot.Position.X - x > safeCarry.FarFromLine then
					cleanupLineDrop()
					str2 = "Line Drop: egg ended up far from the line, carrying it home safely"
					return saeApi.SafeCarry.Home(lineDropPlayer)
				end

				if safeCarry.Teleport and not saeApi.AntiGuard.Enabled then
					cleanupLineDrop()
					return saeApi.SafeCarry.Home(lineDropPlayer)
				end

				str2 = "Line Drop: stepping over the line"
				local crossRatio = safeCarry.Cap(safeCarry.CrossRatio)

				crossLine(crossRatio, function()
					return safeCarry.LastDelivered >= now or not steal.Carrying
				end)

				local finalRoot = saeApi.Root()

				if finalRoot then
					pcall(function()
						finalRoot.AssemblyLinearVelocity = Vector3.new(0, finalRoot.AssemblyLinearVelocity.Y, 0)
					end)
				end

				local finalWait = 0

				while finalWait < 2 and safeCarry.LastDelivered < now and steal.Carrying and not shouldCancelSteal(lineDropPlayer) do
					finalWait += RunService.Heartbeat:Wait()
				end

				cleanupLineDrop()
				return safeCarry.LastDelivered >= now
			end)

			saeApi.SafeCarry.Home = CTN_NO_VIRTUALIZE(function(homePlayer)
				local safeCarry = saeApi.SafeCarry
				local carryHome = stealHome()
				local homeRoot = saeApi.Root()
				if not carryHome or not homeRoot then
					return false
				end
				detach()
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("SeparationLine")
				local checkpointX = (world and world:IsA("BasePart") and world.Position.X or 552) - 7
				local character = localPlayer.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")

				if humanoid then
					humanoid.PlatformStand = false
				end

				local now = os.clock()
				local baseSpeed = 0

				local function planCarry()
					local planRoot = saeApi.Root()
					if not planRoot then
						return
					end
					local homeCarrySpeed, planOk, homeGuardSpeed, planMaxSpeed, beatGuardSpeed = safeCarry.Plan(saeApi.Steal.CarryAreaId, (Vector3.new(planRoot.Position.X, 0, planRoot.Position.Z) - Vector3.new(carryHome.X, 0, carryHome.Z)).Magnitude + math.max(0, safeCarry.Height) * 2, safeCarry.Mult)
					local scaledSpeed = homeCarrySpeed * safeCarry.CarryScale
					if saeApi.SemiSlowRun then
						scaledSpeed = math.min(scaledSpeed, math.max(saeApi.WalkSpeed() * 0.8, 8))
					end
					baseSpeed = scaledSpeed
					safeCarry.PlanOk = planOk
					safeCarry.FloorSpeed = safeCarry.BeatGuard and math.min(beatGuardSpeed + math.max(safeCarry.GuardMargin, 1), planMaxSpeed) or 0
					str2 = string.format("Carrying home at %d (carry %d, guard %d, max %d)%s", math.floor(scaledSpeed + 0.5), math.floor(homeGuardSpeed + 0.5), math.floor(beatGuardSpeed + 0.5), math.floor(planMaxSpeed + 0.5), planOk and "" or ", guard is faster, going at your max safe speed")
				end

				local function raiseToCarryHeight()
					local carryHeight = saeApi.SemiSlowRun and 0 or math.max(0, safeCarry.Height)
					local raiseRoot = saeApi.Root()
					local character2 = localPlayer.Character
					if carryHeight <= 0.5 or not raiseRoot or not character2 then
						return
					end
					local targetY = carryHome.Y + carryHeight
					if targetY - 2 <= raiseRoot.Position.Y then
						return
					end
					local rotation = raiseRoot.CFrame.Rotation
					local targetCFrame = CFrame.new(Vector3.new(raiseRoot.Position.X, targetY, raiseRoot.Position.Z)) * rotation

					pcall(function()
						character2:PivotTo(targetCFrame)
						raiseRoot.AssemblyLinearVelocity = Vector3.zero
						raiseRoot.AssemblyAngularVelocity = Vector3.zero
					end)
				end

				planCarry()
				local homeHuman = safeCarry.NewHuman(true)
				local homeHumanRoot = saeApi.Root()
				local homeLaneZ = math.clamp((homeHumanRoot and homeHumanRoot.Position.Z or carryHome.Z) + homeHuman.Lane, -425, -300)
				local now2 = os.clock()

				if safeCarry.CarryReact > 0 and not (safeCarry.Teleport and not saeApi.AntiGuard.Enabled) then
					local reactUntil = os.clock() + safeCarry.React(0, safeCarry.CarryReact)

					while os.clock() < reactUntil and not shouldCancelSteal(homePlayer) do
						RunService.Heartbeat:Wait()
					end
				end

				local recoverTries = 0

				if safeCarry.CarryStyle ~= "Walk" then
					raiseToCarryHeight()
				end

				while not shouldCancelSteal(homePlayer) do
					local carryLoopRoot = saeApi.Root()
					if not carryLoopRoot then
						return false
					end

					if not saeApi.Steal.Carrying then
						if now <= safeCarry.LastDelivered then
							return true
						end
						task.wait(safeCarry.Teleport and 0.03 or 0.1)
						if now <= safeCarry.LastDelivered then
							return true
						end

						if now <= safeCarry.LastFailed then
							str2 = "Delivery was rewound, too fast for your speed"
							return false
						end

						if not safeCarry.PlanOk and saeApi.Steal.CarryUid then
							safeCarry.Blocked[saeApi.Steal.CarryUid] = true
							str2 = string.format("The guard caught you with %s, it is faster than your max safe speed, skipping this egg", tostring(safeCarry.Category))
							return false
						end

						recoverTries += 1
						if safeCarry.RecoverTries < recoverTries then
							str2 = "The egg is gone"
							return false
						end
						str2 = "Egg dropped, taking it back"
						if not (saeApi.SafeCarry.Teleport and not saeApi.AntiGuard.Enabled and saeApi.SafeCarry.Regrab(homePlayer, saeApi.Steal.CarryUid)) and not chaseAndGrabEgg(homePlayer) then
							str2 = "Could not take the egg back"
							return false
						end
						local recoverWait = 0

						while isRagdolled() and recoverWait < 4 and not shouldCancelSteal(homePlayer) do
							recoverWait += RunService.Heartbeat:Wait()
						end

						local deliverTime = math.min(now, os.clock())
						planCarry()

						if safeCarry.CarryStyle ~= "Walk" then
							raiseToCarryHeight()
						end

						carryLoopRoot = saeApi.Root()
						if not carryLoopRoot then
							return false
						end
						now = deliverTime
					end

					local now3 = os.clock()
					local homeDelta = math.max(now3 - now2, 0.0041666666666666666)
					local flag3 = safeCarry.CarryStyle == "Walk"
					local climbHeight = (flag3 or saeApi.SemiSlowRun) and 0 or math.max(0, safeCarry.Height)
					local homeStepSpeed, homeStepLane = homeHuman.Step(homeDelta, climbHeight <= 0.5 and humanoid or nil, humanoid and humanoid.FloorMaterial ~= Enum.Material.Air)
					if safeCarry.Teleport and not saeApi.AntiGuard.Enabled then
						homeStepSpeed, homeStepLane = 1, 0
					end
					local laneZClamped = math.clamp(homeLaneZ + homeStepLane, -425, -300)
					local vector = carryLoopRoot.Position.X > checkpointX + 2 and Vector3.new(checkpointX, carryLoopRoot.Position.Y, laneZClamped) or carryHome
					local homeAvoidedPoint, homeDangerName = safeCarry.Avoid(carryLoopRoot.Position, vector)

					if not homeDangerName then
						homeAvoidedPoint = vector
					end

					local vector2 = Vector3.new(homeAvoidedPoint.X - carryLoopRoot.Position.X, 0, homeAvoidedPoint.Z - carryLoopRoot.Position.Z)
					if vector2.Magnitude < 2 and homeAvoidedPoint == carryHome then
						break
					end
					local carryStepSpeed = math.max(baseSpeed * homeStepSpeed, safeCarry.FloorSpeed or 0)

					if os.clock() < (safeCarry.SlowUntil or 0) then
						carryStepSpeed *= safeCarry.SlowFactor
					end

					if flag3 then
						if humanoid and vector2.Magnitude > 0.01 then
							pcall(moveHumanoidTo, humanoid, carryLoopRoot.Position + vector2.Unit * math.min(vector2.Magnitude, 30))
						end
					elseif climbHeight > 0.5 then
						local homeClimbShare = math.clamp(safeCarry.ClimbShare, 0.1, 0.9)
						local y = carryHome.Y
						local remainingX = math.max(0, carryLoopRoot.Position.X - checkpointX)
						local descent = climbHeight * math.sqrt(1 - homeClimbShare * homeClimbShare) / homeClimbShare
						local homeWantY = y + climbHeight

						if homeAvoidedPoint == carryHome or remainingX <= descent then
							homeWantY = y + climbHeight * math.clamp((homeAvoidedPoint == carryHome and 0 or remainingX) / math.max(descent, 1), 0, 1)
						end

						local homeVy = math.clamp((homeWantY - carryLoopRoot.Position.Y) / 0.12, -carryStepSpeed * homeClimbShare, carryStepSpeed * homeClimbShare)
						local homeHorizontal = math.sqrt(math.max(carryStepSpeed * carryStepSpeed - homeVy * homeVy, 0))
						local vector3 = vector2.Magnitude > 0.01 and vector2.Unit * math.min(homeHorizontal, vector2.Magnitude / 0.05) or Vector3.zero

						pcall(drivePartVelocity, carryLoopRoot, Vector3.new(vector3.X, homeVy, vector3.Z))
					else
						local vector3 = vector2.Magnitude > 0.01 and vector2.Unit * math.min(carryStepSpeed, vector2.Magnitude / 0.05) or Vector3.zero

						pcall(runHumanoid, humanoid, carryLoopRoot, vector3.X, vector3.Z,
							(safeCarry.RunAnimate and humanoid and vector2.Magnitude > 0.01) and vector2.Unit or nil)
					end

					RunService.Heartbeat:Wait()
					now2 = now3
				end

				if humanoid then
					pcall(function()
						local endRoot = saeApi.Root()

						if safeCarry.CarryStyle == "Walk" and endRoot then
							humanoid:MoveTo(endRoot.Position)
						end

						humanoid:Move(Vector3.zero, false)
					end)
				end

				local finalSettle = 0

				while finalSettle < 2 and not shouldCancelSteal(homePlayer) do
					if safeCarry.LastDelivered >= now then
						return true
					end

					if now <= safeCarry.LastFailed then
						str2 = "Delivery was rewound, too fast for your speed"
						return false
					end

					if not saeApi.Steal.Carrying then
						break
					end
					finalSettle += RunService.Heartbeat:Wait()
				end

				if saeApi.Steal.Carrying then
					task.wait(0.2)
					if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
						pcall(saeApi.SetStealCoverStatus, "safe")
					end
					local eggState = tbl.EggState

					if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
						pcall(eggState.DropFieldEgg, "PlayerRequest")
					end
				end

				return safeCarry.LastDelivered >= now
			end)

			local InstantEngine = (function()
				local conns, alive = {}, true
				local EggState = tbl.EggState
				local AreaEggSlotIdentity = tbl.AreaEggSlotIdentity
				local remote = CTN_NO_VIRTUALIZE(function(name)
					return networking:FindFirstChild(name)
				end)
				local root = CTN_NO_VIRTUALIZE(function()
					return saeApi.Root()
				end)
				local walkSpeed = CTN_NO_VIRTUALIZE(function()
					local ok, result = pcall(function()
						local leaderstats = localPlayer:FindFirstChild("leaderstats")
						leaderstats = leaderstats and leaderstats:FindFirstChild("Speed")
						local TreadmillUtil = require(ReplicatedStorage.Shared.Util.TreadmillUtil)
						return leaderstats and TreadmillUtil.SpeedPowerToWalkSpeed(leaderstats.Value) or nil
					end)
					if ok and tonumber(result) and result > 0 then
						return result
					end
					return math.max(saeApi.WalkSpeed(), 16)
				end)

local CFG = {
	SpeedCap = 1.15,
	HopRatio = 1.515,
	HopMin = 40,
	HopGap = 0.06,
	HopGapMin = 0.06,
	HopGapMax = 0.2,
	BaseGapMin = 0.06,
	BaseGapMax = 0.2,
	BaseSettle = 0.08,
	HopRetries = 6,
	HopLift = 42,
	DimStep = 40,
	LandOffset = 14,
	LandSettle = 0.08,
	DropDelay = 0.05,
	GrabInterval = 0.03,
	RegrabFar = 40,
	Height = 70,
	ClimbShare = 0.5,
	CarryRatio = 0.9,
	EasyRatio = 1.3,
}
local FPS = { 60, 30, 0.15 }

local RELAY_SAFE = Vector3.new(542.93, 71.5, -405.58)
local PRE_GRAB_DELAY = 1.5
local RUN_RATIO = 1.05
local FIRST_HIT_WAIT = 1.4
local DODGE_LANE_Z = -382
local DODGE_Y = 152
local DODGE_DROP_POINT = Vector3.new(659.17, 70.83, -419.78)
local DODGE_BURST_STUDS = 855
local DODGE_BURST_SPEED = 5500
local DODGE_CRUISE_SPEED = 2200
local DODGE_DESCENT_STUDS = 120
local DODGE_DROP_WAIT = 0.2
local DODGE_MIN_DROP = 2.5
local DODGE_REGRAB_WAIT = 1.04
local DODGE_BASE = Vector3.new(540.4, 70.8, -383.3)
local DODGE_TRIP = Vector3.new(5846.0, 17010.1, 15699.4)
local DODGE_TRIP_HOLD = 0.15
local DODGE_R1_WAIT = 1.2
local DODGE_R2_WAIT = 1.6
local DODGE_PICK_DELAY = 0.35
local MAX_ATTEMPTS = 3

local state = { Carrying = false, Uid = nil, Delivered = 0, Busy = false, Cancel = false, Mult = 1, PulledAt = 0, HeldSeen = 0, GuessedDrop = false, RelocPos = nil, WakeReq = 0, CarryAt = nil, Ragdoll = false }
local semi = { Dodge = true, DodgeGo = true, TakeFirstHit = true, WakeWait = 2.8, Frozen = false, Home = nil, Kind = nil, AtDrop = false, SlowRun = false, Fails = 0, ResetDone = false, Rotate = nil, ExitPath = nil, Log = {} }

local netPing = CTN_NO_VIRTUALIZE(function()
	local ping = 0.1
	pcall(function()
		ping = localPlayer:GetNetworkPing()
	end)
	return math.clamp(tonumber(ping) or 0.1, 0, 1)
end)

local swapped = CTN_NO_VIRTUALIZE(function()
	if type(saeApi.Swapped) == "function" then
		return saeApi.Swapped()
	end
	return true
end)

local slog = CTN_NO_VIRTUALIZE(function(msg)
	local r = root()
	local entry = string.format("%.1f %s | y=%s", os.clock() % 1000, msg, r and string.format("%.0f", r.Position.Y) or "nil")
	local list = semi.Log
	list[#list + 1] = entry
	if #list > 300 then
		table.remove(list, 1)
	end
	if LinkhiveLib and type(LinkhiveLib.SemiLog) == "table" then
		local sList = LinkhiveLib.SemiLog
		sList[#sList + 1] = entry
		if #sList > 300 then
			table.remove(sList, 1)
		end
	end
end)

pcall(function()
	if typeof(getgenv) == "function" then
		getgenv().YslemSemiReport = function()
			return table.concat(semi.Log, "\n")
		end
	end
end)

if type(EggState) == "table" and type(EggState.CarryChanged) == "table" and type(EggState.CarryChanged.Connect) == "function" then
	conns[#conns + 1] = EggState.CarryChanged:Connect(function(carryPayload)
		local carrying = type(carryPayload) == "table" and carryPayload.IsCarrying == true
		if carrying and carryPayload.GuardDisabled == true then
			carrying = false
		end
		state.GuessedDrop = false
		if carrying then
			state.HeldSeen = os.clock()
			if not state.Carrying then
				state.CarryAt = os.clock()
				state.CarryLogged = false
			end
			state.WakeReq = carryPayload.RunBackWakeDelayRequired
		else
			state.CarryAt = nil
		end
		if carrying and type(carryPayload.Uid) == "string" then
			state.Uid = carryPayload.Uid
			local mult = tonumber(carryPayload.SpeedMultiplier)
			if mult and mult > 0 then
				state.Mult = mult
			end
		end
		state.Carrying = carrying
	end)
end

pcall(function()
	conns[#conns + 1] = remote("RE/EggWorld/FieldEggRedeemVerdict").OnClientEvent:Connect(function()
		state.Delivered = os.clock()
	end)
end)

pcall(function()
	conns[#conns + 1] = remote("RE/Alerts/Raise").OnClientEvent:Connect(function(arg)
		if type(arg) == "table" and type(arg.Text) == "string" and string.find(string.lower(arg.Text), "delivery failed", 1, true) then
			state.DeliveryFailedAt = os.clock()
		end
	end)
end)

pcall(function()
	conns[#conns + 1] = remote("RE/RigSync/Refresh").OnClientEvent:Connect(function(rigRefreshAction)
		if type(rigRefreshAction) == "string" then
			local ok, decoded = pcall(function()
				return game:GetService("HttpService"):JSONDecode(rigRefreshAction)
			end)
			rigRefreshAction = ok and decoded or nil
		end
		if type(rigRefreshAction) ~= "table" then
			return
		end
		if rigRefreshAction.Action == "Relocate" then
			state.PulledAt = os.clock()
			local a = rigRefreshAction.Arguments
			if type(a) == "table" and tonumber(a[1]) and tonumber(a[2]) and tonumber(a[3]) then
				state.RelocPos = Vector3.new(tonumber(a[1]), tonumber(a[2]), tonumber(a[3]))
			else
				state.RelocPos = nil
			end
		elseif rigRefreshAction.Action == "BeginRagdoll" then
			state.Ragdoll = true
			state.RagdollAt = os.clock()
			state.RagdollArgs = type(rigRefreshAction.Arguments) == "table" and rigRefreshAction.Arguments or nil
			local r = root()
			if r then
				pcall(function()
					r.AssemblyLinearVelocity = Vector3.zero
				end)
			end
			pcall(function()
				local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.PlatformStand = false
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end)
		elseif rigRefreshAction.Action == "EndRagdoll" then
			state.Ragdoll = false
			state.RagdollEnd = os.clock()
		end
	end)
end)

local takeEgg = CTN_NO_VIRTUALIZE(function(uid)
	if type(uid) == "string" then
		if type(EggState) == "table" and type(EggState.CarryFieldEgg) == "function" then
			pcall(EggState.CarryFieldEgg, uid)
		end
		local rf = remote("RF/EggWorld/AskFieldEggCarry")
		if rf and typeof(rf) == "Instance" and rf:IsA("RemoteFunction") then
			pcall(rf.InvokeServer, rf, { Uid = uid })
		end
	end
end)

local dropEgg = CTN_NO_VIRTUALIZE(function()
	if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
		pcall(saeApi.SetStealCoverStatus, "safe")
	end
	if type(EggState) == "table" and type(EggState.DropFieldEgg) == "function" then
		pcall(EggState.DropFieldEgg, "PlayerRequest")
	end
	local rf = remote("RF/EggWorld/AskFieldEggDrop")
	if rf and typeof(rf) == "Instance" and rf:IsA("RemoteFunction") then
		pcall(rf.InvokeServer, rf, { Reason = "PlayerRequest" })
	end
end)

local promptNear = CTN_NO_VIRTUALIZE(function(position, radius)
	local best, bestDistance = nil, radius
	for _, child in ipairs(workspace:GetChildren()) do
		if child.Name == "SmartPromptPart" and child:IsA("BasePart") then
			local prompt = child:FindFirstChild("CarryAreaEgg") or child:FindFirstChildWhichIsA("ProximityPrompt")
			if prompt and prompt:IsA("ProximityPrompt") then
				local distance = (child.Position - position).Magnitude
				if distance < bestDistance then
					best, bestDistance = prompt, distance
				end
			end
		end
	end
	return best
end)

local heldByMe = CTN_NO_VIRTUALIZE(function(uid)
	local character = localPlayer.Character
	if not character then
		return false
	end
	if type(EggState) == "table" and type(EggState.ReadCarryState) == "function" then
		local ok, cs = pcall(EggState.ReadCarryState)
		if ok and type(cs) == "table" and cs.IsCarrying == true then
			if type(uid) == "string" and type(cs.Uid) == "string" then
				return cs.Uid == uid
			end
			return true
		end
	end
	if type(uid) ~= "string" then
		return false
	end
	local egg = workspace:FindFirstChild(uid)
	local slots = workspace:FindFirstChild("AreaEggSlotsClient")
	egg = egg or (slots and slots:FindFirstChild(uid))
	if not egg then
		return false
	end
	for _, d in ipairs(egg:GetDescendants()) do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			local ok, a, b = pcall(function()
				return d.Part0, d.Part1
			end)
			if ok and ((a and a:IsDescendantOf(character)) or (b and b:IsDescendantOf(character))) then
				return true
			end
		end
	end
	return false
end)

task.spawn(function()
	while alive do
		task.wait(0.2)
		local authoritativeCarrying = false
		if type(EggState) == "table" and type(EggState.ReadCarryState) == "function" then
			local ok, cs = pcall(EggState.ReadCarryState)
			if ok and type(cs) == "table" and cs.IsCarrying == true then
				authoritativeCarrying = true
			end
		end
		if not state.Carrying then
			if (state.GuessedDrop and heldByMe(state.Uid)) or authoritativeCarrying then
				state.GuessedDrop, state.Carrying, state.HeldSeen = false, true, os.clock()
			end
		elseif heldByMe(state.Uid) or authoritativeCarrying then
			state.HeldSeen = os.clock()
		elseif os.clock() - state.HeldSeen > math.max(3.0, 6 * netPing()) then
			state.Carrying, state.GuessedDrop = false, true
		end
	end
end)

local snapshot = CTN_NO_VIRTUALIZE(function()
	local list = {}
	local records = nil
	if type(EggState) == "table" and type(EggState.ReadFieldEggs) == "function" then
		local okSnap, snap = pcall(EggState.ReadFieldEggs)
		if okSnap and type(snap) == "table" and type(snap.Records) == "table" then
			records = snap.Records
		end
	end
	if not records then
		local ok, result = pcall(function()
			local rf = remote("RF/EggWorld/AskFieldEggSnapshot")
			return rf and rf:InvokeServer()
		end)
		records = ok and type(result) == "table" and result.Records or nil
	end
	if type(records) ~= "table" then
		return list
	end
	for _, record in pairs(records) do
		if type(record) == "table" and type(record.Uid) == "string" and (record.State == "Slot" or record.State == "Dropped") and typeof(record.BottomCFrame) == "CFrame" then
			list[#list + 1] = record
		end
	end
	return list
end)

local eggPosition = CTN_NO_VIRTUALIZE(function(uid)
	for _ = 1, 3 do
		for _, record in ipairs(snapshot()) do
			if record.Uid == uid then
				return record.BottomCFrame.Position
			end
		end
		RunService.Heartbeat:Wait()
	end
	return nil
end)

local status = CTN_NO_VIRTUALIZE(function(text)
	str2 = text
	if getgenv then
		pcall(function() getgenv().__lh_status = text end)
	end
end)

local frozenCamera = CTN_NO_VIRTUALIZE(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return function() end
	end
	local oldType = camera.CameraType
	local frame = camera.CFrame
	pcall(function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = frame
	end)
	return function()
		pcall(function()
			camera.CameraType = oldType
		end)
	end
end)

local fpsGen = 0
local fpsOn = CTN_NO_VIRTUALIZE(function()
	if typeof(setfpscap) ~= "function" or saeApi.SafeCarry.TpFpsCap == false then
		return
	end
	fpsGen += 1
	local mine = fpsGen
	saeApi.FpsDipOn = true
	task.spawn(function()
		local high = true
		local step = saeApi.DipInterval()
		local started = os.clock()
		while fpsGen == mine and os.clock() - started < 60 do
			local dipHigh, dipLow = saeApi.DipValues()
			pcall(setfpscap, high and dipHigh or dipLow)
			high = not high
			task.wait(step)
		end
		if fpsGen == mine then
			saeApi.FpsDipOn = false
			saeApi.RestoreFps()
		end
	end)
end)

local fpsOff = CTN_NO_VIRTUALIZE(function()
	fpsGen += 1
	saeApi.FpsDipOn = false
	saeApi.RestoreFps()
end)

local stealClone = nil
local dropClone = CTN_NO_VIRTUALIZE(function()
	local copy = stealClone
	stealClone = nil
	if copy then
		pcall(function()
			copy:Destroy()
		end)
	end
end)

local postClone = CTN_NO_VIRTUALIZE(function()
	dropClone()
	local character = localPlayer.Character
	if not character then
		return
	end
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if copy then
		for _, d in ipairs(copy:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("AnimationController") or d:IsA("Sound") then
				pcall(function()
					d:Destroy()
				end)
			elseif d:IsA("Humanoid") then
				pcall(function()
					d.PlatformStand = true
					d.AutoRotate = false
					d.WalkSpeed = 0
					d.JumpPower = 0
					d.JumpHeight = 0
					d.BreakJointsOnDeath = false
					d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				end)
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
		copy.Name = "Clone"
		copy.Parent = workspace
		stealClone = copy
	end
end)

local randomName = CTN_NO_VIRTUALIZE(function()
	return string.format("%08x", math.random(0, 2147483647))
end)

local clone = { At = nil }
local plantclone = CTN_NO_VIRTUALIZE(function(pos)
	pcall(postClone)
	local copy = stealClone
	local r = root()
	if copy and r then
		pcall(function()
			copy.Name = randomName()
			copy:PivotTo(CFrame.new(pos) * r.CFrame.Rotation)
		end)
	end
	clone.At = pos
	slog(string.format("clone planted at %.1f %.1f %.1f", pos.X, pos.Y, pos.Z))
end)

local viewState = nil

local cloneModel = CTN_NO_VIRTUALIZE(function(model, parent)
	local map = {}
	for _, d in ipairs(model:GetDescendants()) do
		map[d] = d.Archivable
		pcall(function()
			d.Archivable = true
		end)
	end
	local was = model.Archivable
	model.Archivable = true
	local ok, result = pcall(function()
		return model:Clone()
	end)
	model.Archivable = was
	for inst, value in pairs(map) do
		pcall(function()
			inst.Archivable = value
		end)
	end
	if not ok or not result then
		return nil
	end
	result.Name = randomName()
	for _, d in ipairs(result:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("BodyMover") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
			pcall(function()
				d:Destroy()
			end)
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	result.Parent = parent
	return result
end)

local promptSaved = nil
local hidePrompts = CTN_NO_VIRTUALIZE(function(hide)
	pcall(function()
		local service = game:GetService("ProximityPromptService")
		if hide then
			promptSaved = promptSaved or { guis = {}, max = nil }
			if promptSaved.max == nil then
				local okMax, current = pcall(function()
					return service.MaxPromptsVisible
				end)
				if okMax then
					promptSaved.max = current
				end
			end
			pcall(function()
				service.MaxPromptsVisible = 0
			end)
			local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
			if playerGui then
				for _, promptGui in ipairs(playerGui:GetChildren()) do
					local guiName = string.lower(promptGui.Name)
					if promptGui:IsA("ScreenGui") and promptGui.Enabled and not string.find(guiName, "yslem", 1, true) and not string.find(guiName, "linkhive", 1, true)
						and (string.find(guiName, "prompt", 1, true) or string.find(guiName, "interact", 1, true)) then
						promptGui.Enabled = false
						promptSaved.guis[#promptSaved.guis + 1] = promptGui
					end
				end
			end
		elseif promptSaved then
			local saved = promptSaved
			promptSaved = nil
			for _, promptGui in ipairs(saved.guis) do
				pcall(function()
					promptGui.Enabled = true
				end)
			end
			if saved.max ~= nil then
				pcall(function()
					service.MaxPromptsVisible = saved.max
				end)
			end
		end
	end)
end)

local sinkName = nil
local touchSaved = nil
local sinkInput = CTN_NO_VIRTUALIZE(function(on)
	pcall(function()
		local cas = game:GetService("ContextActionService")
		if on then
			if sinkName then
				return
			end
			sinkName = "YslemFreeze" .. tostring(math.random(100000, 999999))
			cas:BindActionAtPriority(sinkName, function()
				return Enum.ContextActionResult.Sink
			end, false, 3000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down,
				Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Space, Enum.KeyCode.Thumbstick1, Enum.KeyCode.ButtonA)
		elseif sinkName then
			local name = sinkName
			sinkName = nil
			cas:UnbindAction(name)
		end
	end)
	pcall(function()
		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		local touch = playerGui and playerGui:FindFirstChild("TouchGui")
		if on then
			if touch and touch:IsA("ScreenGui") and not touchSaved then
				touchSaved = { Gui = touch, Enabled = touch.Enabled }
				touch.Enabled = false
			end
		elseif touchSaved then
			local saved = touchSaved
			touchSaved = nil
			saved.Gui.Enabled = saved.Enabled
		end
	end)
end)

local viewControls = CTN_NO_VIRTUALIZE(function(on)
	hidePrompts(not on)
	sinkInput(not on)
	pcall(function()
		local scripts = localPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local controls = require(module):GetControls()
			if on then
				controls:Enable()
			else
				controls:Disable()
			end
		end
	end)
end)

local releaseView = CTN_NO_VIRTUALIZE(function()
	local view = viewState
	if not view then
		return
	end
	viewState = nil
	semi.Frozen = false
	viewControls(true)
	if view.BindName then
		pcall(function()
			RunService:UnbindFromRenderStep(view.BindName)
		end)
	end
	if view.Link then
		pcall(function()
			view.Link:Disconnect()
		end)
	end
	if view.Beat then
		pcall(function()
			view.Beat:Disconnect()
		end)
	end
	for _, part in ipairs(view.Hidden) do
		pcall(function()
			part.LocalTransparencyModifier = 0
		end)
	end
	for _, extra in ipairs(view.Extras) do
		pcall(function()
			extra.Inst.Enabled = extra.Prev
		end)
	end
	pcall(function()
		view.Camera.CameraType = view.CameraType
		if view.Follow then
			local liveChar = localPlayer.Character
			local liveHum = liveChar and liveChar:FindFirstChildOfClass("Humanoid")
			if liveHum then
				view.Camera.CameraSubject = liveHum
			end
		end
	end)
	for _, copy in ipairs(view.Copies) do
		pcall(function()
			copy:Destroy()
		end)
	end
end)

local freezeView = CTN_NO_VIRTUALIZE(function(character, offset, cameraCFrame, forced)
	local camera = workspace.CurrentCamera
	if viewState or not character or not camera then
		return false
	end
	offset = offset or Vector3.zero
	local view = { Camera = camera, CameraType = camera.CameraType, CameraCFrame = cameraCFrame or camera.CFrame, Copies = {}, Hidden = {}, Parts = {}, Extras = {} }
	viewState = view
	view.Forced = forced == true
	view.Follow = (typeof(getgenv) == "function" and getgenv().YslemCamFollow ~= false) or true
	if not view.Forced then
		task.delay(120, function()
			if viewState == view then
				releaseView()
			end
		end)
	end

	local hiddenSet, extraSet = {}, {}
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
			hiddenSet[d] = true
			view.Hidden[#view.Hidden + 1] = d
			if d:IsA("BasePart") then
				view.Parts[#view.Parts + 1] = d
			end
		end
	end
	local lastScan = os.clock()

	local function scanExtras()
		for _, d in ipairs(character:GetDescendants()) do
			if not extraSet[d] and (d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
				or d:IsA("Highlight") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Light")) then
				extraSet[d] = true
				local okEnabled, enabledValue = pcall(function()
					return d.Enabled
				end)
				view.Extras[#view.Extras + 1] = { Inst = d, Prev = okEnabled and enabledValue or false }
			end
		end
	end
	pcall(scanExtras)

	local function tick()
		if os.clock() - lastScan > 0.5 then
			lastScan = os.clock()
			if view.Semi then
				hidePrompts(true)
			end
			pcall(function()
				for _, d in ipairs(character:GetDescendants()) do
					if not hiddenSet[d] and (d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture")) then
						hiddenSet[d] = true
						view.Hidden[#view.Hidden + 1] = d
						if d:IsA("BasePart") then
							view.Parts[#view.Parts + 1] = d
						end
					end
				end
				for _, copy in ipairs(view.Copies) do
					if copy.Parent ~= camera then
						copy.Parent = camera
					end
				end
				scanExtras()
			end)
		end
		local shown = view.Follow and 0 or 1
		pcall(function()
			for _, part in ipairs(view.Parts) do
				if part.LocalTransparencyModifier ~= shown then
					part.LocalTransparencyModifier = shown
				end
			end
		end)
		if #view.Extras > 0 then
			pcall(function()
				for _, extra in ipairs(view.Extras) do
					if extra.Inst.Enabled then
						extra.Inst.Enabled = false
					end
				end
			end)
		end
		pcall(function()
			local live = workspace.CurrentCamera
			if live and live ~= camera then
				camera = live
				view.Camera = live
			end
			if view.Follow then
				local liveChar = localPlayer.Character
				local liveHum = liveChar and liveChar:FindFirstChildOfClass("Humanoid")
				if liveHum then
					if camera.CameraType ~= Enum.CameraType.Custom then
						camera.CameraType = Enum.CameraType.Custom
					end
					if camera.CameraSubject ~= liveHum then
						camera.CameraSubject = liveHum
					end
					return
				end
			end
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			camera.CFrame = view.CameraCFrame
		end)
	end

	tick()
	view.BindName = randomName()
	if not pcall(function()
		RunService:BindToRenderStep(view.BindName, Enum.RenderPriority.Last.Value + 1, tick)
	end) then
		view.BindName = nil
		view.Link = RunService.RenderStepped:Connect(tick)
	end
	view.Beat = RunService.Heartbeat:Connect(tick)

	local ok, copy = false, nil
	if not view.Follow then
		ok, copy = pcall(cloneModel, character, camera)
	end
	if ok and copy then
		if offset.Magnitude > 0.01 then
			for _, d in ipairs(copy:GetDescendants()) do
				if d:IsA("BasePart") then
					pcall(function()
						d.CFrame = d.CFrame + offset
					end)
				end
			end
		end
		view.Copies[#view.Copies + 1] = copy
	end

	view.Semi = true
	viewControls(false)
	semi.Frozen = true
	return true
end)

local releaseBackHome = CTN_NO_VIRTUALIZE(function(home)
	local frozen = viewState
	if not frozen then
		return
	end
	if typeof(home) ~= "Vector3" then
		releaseView()
		return
	end
	local started = os.clock()
	while os.clock() - started < 7 and viewState == frozen do
		local r = root()
		if not r or r.Position.Y < 5000 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	for _ = 1, 10 do
		if viewState ~= frozen then
			return
		end
		local r = root()
		if r then
			pcall(function()
				r.CFrame = CFrame.new(home) * r.CFrame.Rotation
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			end)
		end
		RunService.Heartbeat:Wait()
	end
	if viewState == frozen then
		releaseView()
	end
end)

local lineInfo = CTN_NO_VIRTUALIZE(function()
	local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
	world = world and world:FindFirstChild("Areas")
	world = world and world:FindFirstChild("SeparationLine")
	local ok = world and world:IsA("BasePart")
	return ok and world.Position.X or 552.2, ok and world.Position.Y or 67.67
end)

local homePoint = CTN_NO_VIRTUALIZE(function()
	for _, def in ipairs({
		{ { "GearGiver_Slap", "Podium" }, Vector3.new(-16.415, 21.072, -6.106) },
		{ { "World", "Machines", "RiftMachine", "Rift", "Meshes/VoidPortal_Cube.003" }, Vector3.new(-26.776, 1.75, 18.665) },
		{ { "__OBJECTS", "Machines", "RiftMachine", "Rift", "Meshes/VoidPortal_Cube.003" }, Vector3.new(-26.776, 1.75, 18.665) },
	}) do
		local node = workspace
		for _, name in ipairs(def[1]) do
			node = node and node:FindFirstChild(name) or nil
		end
		if node and node:IsA("BasePart") then
			return node.CFrame:PointToWorldSpace(def[2])
		end
	end
	return Vector3.new(528.7, 70.57, -364.11)
end)

local place = CTN_NO_VIRTUALIZE(function(position)
	local r = root()
	if not r then
		return
	end
	pcall(function()
		r.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(90), 0)
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
	end)
end)

local boundsOf = CTN_NO_VIRTUALIZE(function(instance)
	if instance:IsA("Model") then
		return instance:GetBoundingBox()
	elseif instance:IsA("BasePart") then
		return instance.CFrame, instance.Size
	end
end)

local dangerCache, dangerAt = {}, 0
local dangers = CTN_NO_VIRTUALIZE(function()
	if os.clock() - dangerAt < 5 then
		return dangerCache
	end
	dangerAt = os.clock()
	local list = {}
	local function add(inst)
		local ok, cf, size = pcall(boundsOf, inst)
		if ok and cf and size then
			local half = Vector3.new(math.abs(size.X), 0, math.abs(size.Z)) * 0.5
			local rot = (cf - cf.Position):VectorToWorldSpace(half)
			local rx = math.max(math.abs(rot.X), half.X, half.Z)
			local rz = math.max(math.abs(rot.Z), half.X, half.Z)
			list[#list + 1] = { MinX = cf.Position.X - rx, MaxX = cf.Position.X + rx, MinZ = cf.Position.Z - rz, MaxZ = cf.Position.Z + rz }
		end
	end
	local function bad(name)
		if name == "ScrambleLocalVisuals" or name == "DrScrambleEvent" then
			return false
		end
		name = string.lower(name)
		return string.find(name, "portal", 1, true) or string.find(name, "teleport", 1, true) or string.find(name, "mech", 1, true) or string.find(name, "arena", 1, true) or string.find(name, "scramble", 1, true)
	end
	for _, child in ipairs(workspace:GetChildren()) do
		if (child:IsA("Model") or child:IsA("BasePart") or child:IsA("Folder")) and bad(child.Name) then
			if child:IsA("Folder") then
				for _, inner in ipairs(child:GetChildren()) do
					add(inner)
				end
			else
				add(child)
			end
		end
	end
	local build = workspace:FindFirstChild("World")
	build = build and build:FindFirstChild("Build")
	if build then
		for _, child in ipairs(build:GetChildren()) do
			if bad(child.Name) then
				for _, inner in ipairs(child:GetChildren()) do
					add(inner)
				end
			end
		end
	end
	dangerCache = list
	return list
end)

local avoid = CTN_NO_VIRTUALIZE(function(from, to)
	local list = dangers()
	for i = 1, #list do
		local d = list[i]
		local x0, x1, z0, z1 = d.MinX - 12, d.MaxX + 12, d.MinZ - 12, d.MaxZ + 12
		local inside = from.X >= x0 and from.X <= x1 and from.Z >= z0 and from.Z <= z1
		if not inside then
			local t0, t1, hit = 0, 1, true
			local pos, delta = from.X, to.X - from.X
			if math.abs(delta) < 1e-6 then
				if pos < x0 or pos > x1 then
					hit = false
				end
			else
				local ta, tb = (x0 - pos) / delta, (x1 - pos) / delta
				if ta > tb then
					ta, tb = tb, ta
				end
				t0, t1 = math.max(t0, ta), math.min(t1, tb)
				if t0 > t1 then
					hit = false
				end
			end
			if hit then
				pos, delta = from.Z, to.Z - from.Z
				if math.abs(delta) < 1e-6 then
					if pos < z0 or pos > z1 then
						hit = false
					end
				else
					local ta, tb = (z0 - pos) / delta, (z1 - pos) / delta
					if ta > tb then
						ta, tb = tb, ta
					end
					t0, t1 = math.max(t0, ta), math.min(t1, tb)
					if t0 > t1 then
						hit = false
					end
				end
			end
			if hit then
				local zLow, zHigh = z0 - 2, z1 + 2
				local z = math.abs(from.Z - zLow) <= math.abs(from.Z - zHigh) and zLow or zHigh
				if z < -440 or z > -290 then
					z = z == zLow and zHigh or zLow
				end
				local x = math.abs(from.X - x0) <= math.abs(from.X - x1) and x0 or x1
				if math.abs(from.Z - z) < 3 then
					x = math.abs(to.X - x0) <= math.abs(to.X - x1) and x0 or x1
				end
				return Vector3.new(x, to.Y, z)
			end
		end
	end
	return to
end)

local eggNow = CTN_NO_VIRTUALIZE(function(uid, cache)
	local node = workspace:FindFirstChild(uid)
	local slots = workspace:FindFirstChild("AreaEggSlotsClient")
	node = node or (slots and slots:FindFirstChild(uid))
	if node then
		local ok, pos = pcall(function()
			return node:GetPivot().Position
		end)
		if ok and pos then
			cache.Pos, cache.At = pos, os.clock()
			return pos
		end
	end
	if os.clock() - cache.At >= 0.5 then
		cache.At = os.clock()
		cache.Pos = eggPosition(uid) or cache.Pos
	end
	return cache.Pos
end)

local holdStill = CTN_NO_VIRTUALIZE(function()
	local function zero()
		local r = root()
		if r then
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
	zero()
	local link
	pcall(function()
		if RunService.Stepped then
			link = RunService.Stepped:Connect(zero)
		end
	end)
	return function()
		if link then
			pcall(function()
				link:Disconnect()
			end)
		end
	end
end)

local ragdollWait = CTN_NO_VIRTUALIZE(function()
	local seen = state.RagdollAt
	if not (state.Ragdoll and seen and os.clock() - seen < 12) then
		return false
	end
	state.Hits = (state.Hits or 0) + 1
	status("Knocked down, staying still")
	local kb = state.RagdollArgs
	slog(string.format("hit by the guard (%d this trip): staying still until the ragdoll ends, knock-back %s", state.Hits, kb and string.format("%.0f,%.0f,%.0f", tonumber(kb[2]) or 0, tonumber(kb[3]) or 0, tonumber(kb[4]) or 0) or "?"))
	local release = holdStill()
	local stop = os.clock() + 8
	while state.Ragdoll and os.clock() < stop and not state.Cancel do
		RunService.Heartbeat:Wait()
		local r = root()
		if r then
			pcall(zeroPartVelocity, r)
		end
	end
	release()
	state.Ragdoll = false
	local calm = 0
	while calm < 0.15 and not state.Cancel do
		calm += RunService.Heartbeat:Wait()
	end
	return true
end)

local grab = CTN_NO_VIRTUALIZE(function(uid, timeout)
	local cache = { At = 0 }
	local waited, since = 0, 1
	while not state.Carrying and waited < timeout and not state.Cancel do
		local stillFrom = os.clock()
		if ragdollWait() then
			timeout += os.clock() - stillFrom
			since = 1
		end
		local r = root()
		local egg = eggNow(uid, cache)
		local dt = math.max(RunService.Heartbeat:Wait(), 1 / 240)
		waited += dt
		since += dt
		if r and egg then
			local delta = egg - r.Position
			if delta.Magnitude > 2 then
				local pace = math.max(walkSpeed() * CFG.SpeedCap, 16)
				local v = delta / math.max(0.08, dt)
				if v.Magnitude > pace then
					v = v.Unit * pace
				end
				pcall(function()
					r.AssemblyLinearVelocity = v + Vector3.new(0, workspace.Gravity * dt * 0.5, 0)
					r.AssemblyAngularVelocity = Vector3.zero
				end)
			end
			if since >= CFG.GrabInterval then
				since = 0
				local prompt = promptNear(egg - Vector3.new(0, 3, 0), 16)
				if prompt then
					pcall(setPromptHold, prompt)
					if typeof(fireproximityprompt) == "function" then
						pcall(fireproximityprompt, prompt)
					end
					if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
						pcall(saeApi.SetStealCoverStatus, "steal")
					end
				end
				task.spawn(takeEgg, uid)
			end
		elseif since >= CFG.GrabInterval then
			since = 0
			task.spawn(takeEgg, uid)
		end
	end
	local r = root()
	if r then
		pcall(function()
			r.AssemblyLinearVelocity = Vector3.zero
		end)
	end
	return state.Carrying and state.Uid == uid
end)

local eggTooFar = CTN_NO_VIRTUALIZE(function(uid, known)
	local limit = tonumber(saeApi.SafeCarry.RedoStuds) or 0
	if limit <= 0 or saeApi.GoMethod.Active() ~= "Semi TP" then
		return false
	end
	local egg = known or eggNow(uid, { At = 0 })
	if egg and egg.X - (lineInfo()) >= limit then
		saeApi.EggFarAt = os.clock()
		saeApi.EggFarPos = egg
		return true
	end
	return false
end)
saeApi.EggTooFar = eggTooFar

local regrab = CTN_NO_VIRTUALIZE(function(uid)
	if state.Carrying then
		return true
	end
	local r = root()
	local prompt = r and promptNear(r.Position, 16)
	local egg = prompt and prompt.Parent and prompt.Parent:IsA("BasePart") and prompt.Parent.Position
	if not egg then
		egg = eggNow(uid, { At = 0 }) or eggPosition(uid)
	end
	local gap = r and egg and Vector3.new(r.Position.X - egg.X, 0, r.Position.Z - egg.Z).Magnitude or 0
	if gap > 1500 and prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
		egg = prompt.Parent.Position
		gap = Vector3.new(r.Position.X - egg.X, 0, r.Position.Z - egg.Z).Magnitude
	end
	if gap > 1500 then
		slog(string.format("the egg is %.0f studs away: no teleport that long to take it back", gap))
		status("The egg is too far to take back")
		return false
	end
	if r and egg and gap > CFG.RegrabFar then
		status("The egg fell far behind, taking it back")
		local startPos = r.Position
		local targetPos = egg + Vector3.new(0, 3, 0)
		local speed = math.max(walkSpeed() * (CFG.SpeedCap or 1.15) * (state.Mult or 1), 24)
		local dist = (Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)).Magnitude
		local moved = 0
		local lastT = os.clock()
		while moved < dist and not state.Cancel do
			local now = os.clock()
			local dt = math.min(now - lastT, 0.1)
			lastT = now
			moved = math.min(moved + speed * dt, dist)
			local frac = dist > 0 and (moved / dist) or 1
			place(startPos:Lerp(targetPos, frac))
			RunService.Heartbeat:Wait()
		end
		place(targetPos)
	else
		status("The egg fell close, taking it back")
	end
	return grab(uid, 3)
end)

local groundY = CTN_NO_VIRTUALIZE(function(position, fallback)
	local y = fallback
	pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { localPlayer.Character }
		params.IgnoreWater = true
		params.RespectCanCollide = true
		local hit = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
		if hit and hit.Material ~= Enum.Material.Water and math.abs(hit.Position.Y - fallback) < 40 then
			y = hit.Position.Y + 3.5
		end
	end)
	return y
end)

local carrySpeed = CTN_NO_VIRTUALIZE(function(distance)
	local ws = walkSpeed()
	if semi.SlowRun or saeApi.SemiSlowRun then
		return math.max(ws * 0.8 * state.Mult, 8)
	end
	local base = ws * math.min(CFG.CarryRatio, CFG.SpeedCap) * state.Mult
	local fast = base * 1.5
	local excess = 5.5 * base
	local limit = fast
	if distance and distance > excess then
		limit = math.min(fast, base * distance / (distance - excess))
	end
	return math.min(math.max(math.min(base * CFG.EasyRatio, limit), base), math.max(ws * CFG.SpeedCap, base))
end)

local tpHome = CTN_NO_VIRTUALIZE(function(lineX, laneZ, started)
	local home = homePoint()
	local steps = { Vector3.new(lineX - 7, home.Y, laneZ), home }
	status("Safe zone: teleporting")
	for _, target in ipairs(steps) do
		local tries = 0
		while state.Carrying and state.Delivered < started and not state.Cancel and tries < 3 do
			tries += 1
			local pulledBefore = state.PulledAt
			local held = 0
			while held < math.max(CFG.HopGap, 0.1) do
				place(target)
				held += RunService.Heartbeat:Wait()
			end
			local check = root()
			local pulled = state.PulledAt > pulledBefore or (check ~= nil and Vector3.new(check.Position.X - target.X, 0, check.Position.Z - target.Z).Magnitude > 10)
			if not pulled then
				break
			end
		end
	end
	local waited = 0
	while state.Carrying and state.Delivered < started and not state.Cancel and waited < 1 do
		waited += RunService.Heartbeat:Wait()
	end
	if state.Carrying and state.Delivered < started and not state.Cancel then
		local at = root()
		if at and Vector3.new(at.Position.X - home.X, 0, at.Position.Z - home.Z).Magnitude > 6 then
			place(home)
			RunService.Heartbeat:Wait()
		end
		status("Safe zone: dropping the egg on the base")
		dropEgg()
		local confirm = 0
		while state.Delivered < started and confirm < 1 and not state.Cancel do
			confirm += RunService.Heartbeat:Wait()
		end
	end
	return state.Delivered >= started
end)

local runHome = CTN_NO_VIRTUALIZE(function(lineX, laneZ)
	local started = os.clock()
	local home = homePoint()
	local checkpoint = lineX - 7
	local height = (semi.SlowRun or saeApi.SemiSlowRun) and 0 or CFG.Height
	local share = math.clamp(CFG.ClimbShare, 0.1, 0.9)
	local descent = height * math.sqrt(1 - share * share) / share
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end

	local r = root()
	if r and character and height > 0.5 and home.Y + height - 2 > r.Position.Y then
		pcall(function()
			character:PivotTo(CFrame.new(Vector3.new(r.Position.X, home.Y + height, r.Position.Z)) * r.CFrame.Rotation)
			r.AssemblyLinearVelocity = Vector3.zero
			r.AssemblyAngularVelocity = Vector3.zero
		end)
	end

	local start = root()
	local speed = carrySpeed(start and (Vector3.new(start.Position.X - home.X, 0, start.Position.Z - home.Z).Magnitude + math.max(0, height) * 2) or nil)

	local last = os.clock()
	local timeout = 0
	status("Safe zone")
	while state.Carrying and state.Delivered < started and not state.Cancel and timeout < 25 do
		r = root()
		if not r then
			return false
		end
		local now = os.clock()
		local dt = math.max(now - last, 1 / 240)
		last = now
		timeout += dt

		local toHome = r.Position.X <= checkpoint + 2
		local target = toHome and home or Vector3.new(checkpoint, home.Y, laneZ)
		if toHome and Vector3.new(home.X - r.Position.X, 0, home.Z - r.Position.Z).Magnitude < 2 then
			break
		end
		local aim = avoid(r.Position, target)
		local flat = Vector3.new(aim.X - r.Position.X, 0, aim.Z - r.Position.Z)
		local remaining = toHome and 0 or math.max(0, r.Position.X - checkpoint)
		local wantY = home.Y + height
		if toHome or remaining <= descent then
			wantY = home.Y + height * math.clamp(remaining / math.max(descent, 1), 0, 1)
		end
		local vy = math.clamp((wantY - r.Position.Y) / 0.12, -speed * share, speed * share)
		local horizontal = math.sqrt(math.max(speed * speed - vy * vy, 0))
		local v = flat.Magnitude > 0.01 and flat.Unit * math.min(horizontal, flat.Magnitude / 0.05) or Vector3.zero
		pcall(function()
			r.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
		end)
		RunService.Heartbeat:Wait()
	end

	if humanoid then
		pcall(function()
			humanoid:Move(Vector3.zero, false)
		end)
	end

	local settle = 0
	while settle < 2 and state.Delivered < started and state.Carrying and not state.Cancel do
		settle += RunService.Heartbeat:Wait()
	end
	if state.Carrying and state.Delivered < started and not state.Cancel then
		task.wait(0.2)
		dropEgg()
		local waited = 0
		while state.Delivered < started and waited < 1 do
			waited += RunService.Heartbeat:Wait()
		end
	end
	return state.Delivered >= started
end)

local applyLag = CTN_NO_VIRTUALIZE(function()
	local lag = saeApi.PingLag()
	CFG.HopGapMin = CFG.BaseGapMin + lag * 0.5
	CFG.HopGapMax = math.max(CFG.BaseGapMax, CFG.HopGapMin + 0.14)
	CFG.LandSettle = CFG.BaseSettle + lag * 0.6
	CFG.HopGap = math.max(CFG.HopGap, CFG.HopGapMin)
	return lag
end)

local treadmillMounted = CTN_NO_VIRTUALIZE(function()
	local snapshot = remote("RF/Treadmill/AskRenderSnapshot")
	if not snapshot or not snapshot:IsA("RemoteFunction") then
		return nil
	end
	local ok, ids = pcall(snapshot.InvokeServer, snapshot)
	if not ok or type(ids) ~= "table" then
		return nil
	end
	return table.find(ids, localPlayer.UserId) ~= nil
end)

local treadmillStand = CTN_NO_VIRTUALIZE(function()
	local ok, standAt = pcall(function()
		local PlotState = require(ReplicatedStorage.Client.PlotState)
		local slot = type(PlotState.ResolveLocalSlot) == "function" and PlotState.ResolveLocalSlot() or PlotState.GetMySlot()
		local plots = type(PlotState.ResolveFolder) == "function" and PlotState.ResolveFolder() or PlotState.GetPlotsFolder()
		local plot = plots and slot and plots:FindFirstChild(tostring(slot))
		local bottom = plot and plot:FindFirstChild("TreadmillBottom")
		if not (bottom and bottom:IsA("BasePart")) then
			return nil
		end
		pcall(function()
			bottom.CanCollide = true
		end)
		local restCFrame = (type(saeApi) == "table" and type(saeApi.BeltRestCFrame) == "function") and saeApi.BeltRestCFrame(bottom) or bottom.CFrame
		local character = localPlayer.Character
		local r = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not r or not humanoid then
			return nil
		end
		local feet = humanoid.RigType == Enum.HumanoidRigType.R15 and (r.Size.Y * 0.5 + math.max(humanoid.HipHeight, 0.5)) or (r.Size.Y * 0.5 + 2)
		return (restCFrame * CFrame.new(0, bottom.Size.Y * 0.5 + feet + 0.05, 0)).Position
	end)
	return ok and standAt or nil
end)

local treadmillReset = CTN_NO_VIRTUALIZE(function(budget)
	if state.BeltRefused then
		return false
	end
	if type(saeApi) == "table" and type(saeApi.ResetBelt) == "function" then
		saeApi.ResetBelt()
	end
	local wear = remote("RF/Treadmill/AskWearStill")
	local doff = remote("RF/Treadmill/AskDoff")
	local stand = treadmillStand()
	if not (wear and doff and stand) or state.Cancel then
		slog("treadmill reset: not available (remote or stand missing)")
		return false
	end
	local started = os.clock()
	local ping = netPing()
	local hardEnd = started + (tonumber(budget) or 1.8)
	local function pause(t)
		local w = 0
		while w < t and not state.Cancel do
			w += RunService.Heartbeat:Wait()
		end
	end
	place(stand)
	pause(0.12)
	local mounted = false
	local tries = 0
	local mountBy = math.min(hardEnd, started + math.max(0.7, 4 * ping))
	-- One wear call is normally enough: a plain refusal is the server answering, not a
	-- lost packet, so only an inconclusive reply (nil / a thrown call) is worth a second
	-- try. The snapshot probe is a last resort, because at ~0.4 s per round trip on this
	-- server it alone can spend the whole window.
	while not state.Cancel and tries < 2 and os.clock() < mountBy do
		tries += 1
		local ok, res = pcall(wear.InvokeServer, wear)
		if ok and (res == true or tostring(res):find("Already", 1, true)) then
			mounted = true
			break
		end
		if ok and res ~= nil then
			break
		end
		if tries < 2 then
			pause(0.06)
		end
	end
	if not mounted and os.clock() < mountBy then
		mounted = treadmillMounted() == true
	end
	if not mounted then
		state.BeltRefused = true
		slog(string.format("treadmill reset: the server refused the wear after %.2f s, skipping it for the rest of the trip", os.clock() - started))
		return false
	end
	if mounted then
		pause(0.2)
	end
	local released = false
	local releaseBy = math.min(hardEnd, os.clock() + math.max(0.7, 4 * ping))
	while not state.Cancel and os.clock() < releaseBy do
		local ok, res = pcall(doff.InvokeServer, doff)
		if ok and (res == true or tostring(res):find("Not", 1, true)) then
			released = true
			break
		end
		if os.clock() >= releaseBy then
			break
		end
		pause(0.06)
		if treadmillMounted() == false then
			released = true
			break
		end
	end
	slog(string.format("treadmill reset: worn=%s, taken off=%s, %.2f s", tostring(mounted), tostring(released), os.clock() - started))
	return mounted and released
end)

local getOffTreadmill = CTN_NO_VIRTUALIZE(function()
	for _ = 1, 3 do
		local r = root()
		if not r or not r.Anchored or state.Cancel then
			return true
		end
		local askDoff = remote("RF/Treadmill/AskDoff")
		if askDoff and askDoff:IsA("RemoteFunction") then
			pcall(askDoff.InvokeServer, askDoff)
		end
		local heldWait, limit = 0, 1.5 + netPing()
		while heldWait < limit and not state.Cancel do
			local rr = root()
			if not rr or not rr.Anchored then
				return true
			end
			heldWait += RunService.Heartbeat:Wait()
		end
	end
	local r = root()
	return not (r and r.Anchored)
end)

local eggPart = CTN_NO_VIRTUALIZE(function(uid)
	local node = workspace:FindFirstChild(uid)
	local slots = workspace:FindFirstChild("AreaEggSlotsClient")
	node = node or (slots and slots:FindFirstChild(uid))
	if not node then
		return nil
	end
	if node:IsA("BasePart") then
		return node
	end
	return node:FindFirstChild("Hitbox", true) or node:FindFirstChildWhichIsA("BasePart", true)
end)

local groundSkip, groundSkipAt = nil, 0
local groundAt = CTN_NO_VIRTUALIZE(function(pos, from)
	local found = nil
	pcall(function()
		if not groundSkip or os.clock() - groundSkipAt > 1 then
			groundSkip = { stealClone }
			groundSkipAt = os.clock()
			local slots = workspace:FindFirstChild("AreaEggSlotsClient")
			if slots then
				groundSkip[#groundSkip + 1] = slots
			end
			for _, child in ipairs(workspace:GetChildren()) do
				if child:IsA("Model") and #child.Name == 32 and child:FindFirstChild("Hitbox") then
					groundSkip[#groundSkip + 1] = child
				end
			end
		end
		local list = { localPlayer.Character }
		for _, v in ipairs(groundSkip) do
			list[#list + 1] = v
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = list
		params.IgnoreWater = true
		pcall(function()
			params.RespectCanCollide = true
		end)
		local origin = Vector3.new(pos.X, from, pos.Z)
		for _ = 1, 4 do
			local hit = workspace:Raycast(origin, Vector3.new(0, -400, 0), params)
			if not hit then
				break
			end
			if hit.Material ~= Enum.Material.Water and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
				found = hit.Position
				break
			end
			origin = hit.Position - Vector3.new(0, 0.05, 0)
		end
	end)
	return found
end)

local standHeight = CTN_NO_VIRTUALIZE(function()
	local h = 3
	pcall(function()
		local character = localPlayer.Character
		local r = root()
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if character and r then
			local box, boxSize = character:GetBoundingBox()
			local value = r.Position.Y - (box.Position.Y - boxSize.Y / 2)
			if value > 1 and value < 12 then
				h = value
			end
			if hum and hum.HipHeight > 0.2 then
				local exact = hum.HipHeight + r.Size.Y / 2
				if exact > 1 and exact < 12 then
					h = exact
				end
			end
		end
	end)
	return h + 0.05
end)

local landFor = CTN_NO_VIRTUALIZE(function(at, uid, approachDir, high)
	if not at then
		return nil
	end
	local dir = approachDir
	if not dir then
		local r = root()
		if r then
			local flat = Vector3.new(r.Position.X - at.X, 0, r.Position.Z - at.Z)
			if flat.Magnitude > 1 then
				dir = flat.Unit
			end
		end
	end
	dir = dir or Vector3.new(-1, 0, 0)
	local stand = 2.5
	if uid then
		pcall(function()
			local part = eggPart(uid)
			if part and part.CanCollide then
				stand = math.clamp(math.sqrt(part.Size.X ^ 2 + part.Size.Z ^ 2) / 2 + 2.2, 2.5, 7)
			end
		end)
	end
	local base = Vector3.new(at.X + dir.X * stand, at.Y + 3, at.Z + dir.Z * stand)
	if high then
		local top = groundAt(base, at.Y + 160)
		if top and math.abs(top.Y - at.Y) < 150 then
			return Vector3.new(base.X, top.Y + standHeight(), base.Z)
		end
		return nil
	end
	local hit = groundAt(base, at.Y + 6)
	if hit and math.abs(hit.Y - at.Y) < 12 then
		return Vector3.new(base.X, hit.Y + standHeight(), base.Z)
	end
	hit = groundAt(base, at.Y + 40)
	if hit and math.abs(hit.Y - at.Y) < 40 then
		return Vector3.new(base.X, hit.Y + standHeight(), base.Z)
	end
	return base
end)

local clown = { At = nil }

local plantClown = CTN_NO_VIRTUALIZE(function(pos)
	pcall(postClone)
	local copy = stealClone
	local r = root()
	if copy and r then
		pcall(function()
			copy.Name = randomName()
			copy:PivotTo(CFrame.new(pos) * r.CFrame.Rotation)
		end)
	end
	clown.At = pos
	slog(string.format("Clown planted at %.1f %.1f %.1f", pos.X, pos.Y, pos.Z))
end)

local relayFlow = CTN_NO_VIRTUALIZE(function(uid, started, releaseCamera, semiFrozen)
	local function held()
		return state.Carrying and state.Uid == uid
	end

	local function wait(t)
		local w = 0
		while w < t and not state.Cancel do
			w += RunService.Heartbeat:Wait()
		end
	end

	local safe = Vector3.new(RELAY_SAFE.X, groundY(RELAY_SAFE, RELAY_SAFE.Y), RELAY_SAFE.Z)

	local function finish()
		clown.At = nil
		if semiFrozen and typeof(semi.Home) == "Vector3" and root() and not state.Cancel then
			status("Relay: the clown goes back to the player")
			place(semi.Home)
			wait(0.3)
		end
		releaseCamera()
		if semiFrozen then
			releaseView()
		end
		dropClone()
	end

	local burst

	local function ragdollGuard(around)
		local seen = state.RagdollAt
		if not (state.Ragdoll and seen and os.clock() - seen < 12) then
			return false
		end
		status("Relay: knocked down, staying still")
		slog(string.format("Relay: ragdolled %.2f s after the pickup, holding still, carrying=%s", os.clock() - (state.CarryAt or seen), tostring(held())))
		local release = holdStill()
		local stop = os.clock() + 8
		while state.Ragdoll and os.clock() < stop and not state.Cancel do
			RunService.Heartbeat:Wait()
			local r = root()
			if r then
				pcall(zeroPartVelocity, r)
			end
		end
		release()
		state.Ragdoll = false
		wait(0.15)
		slog(string.format("Relay: ragdoll over after %.2f s, carrying=%s", os.clock() - seen, tostring(held())))
		if not held() and not state.Cancel then
			status("Relay: taking the egg back")
			local got = burst(3, around)
			slog(string.format("Relay: egg taken back after the ragdoll=%s", tostring(got)))
		end
		return true
	end

	local firstPick = state.CarryAt

	burst = function(seconds, around)
		local cache = { At = 0, Pos = around }
		local waited, since = 0, 1
		local lift = Vector3.new(0, 3.2, 0)
		local foot = Vector3.new(0, 3, 0)
		while not held() and waited < seconds and not state.Cancel do
			if state.Ragdoll and state.RagdollAt and os.clock() - state.RagdollAt < 12 then
				RunService.Heartbeat:Wait()
				continue
			end
			local egg = eggNow(uid, cache) or around
			local r = root()
			local dt = math.max(RunService.Heartbeat:Wait(), 1 / 240)
			waited += dt
			since += dt
			if r and egg then
				place(egg + lift)
				local character = localPlayer.Character
				pcall(hopHumanoid, r, character and character:FindFirstChildOfClass("Humanoid"))
				if since >= CFG.GrabInterval then
					since = 0
					local prompt = promptNear(egg - foot, 16)
					if prompt then
						pcall(setPromptHold, prompt)
						if typeof(fireproximityprompt) == "function" then
							pcall(fireproximityprompt, prompt)
						end
					end
					task.spawn(takeEgg, uid)
				end
			end
		end
		return held()
	end

	if not held() then
		status("Relay: confirming the carry")
		local synced = 0
		while not held() and synced < 2.5 and not state.Cancel do
			synced += RunService.Heartbeat:Wait()
		end
		if not held() then
			finish()
			return false
		end
	end

	local dropAt
	local bank = typeof(semi.Home) == "Vector3" and semi.Home or safe

	do
		local dropX = DODGE_DROP_POINT.X
		local lane = DODGE_LANE_Z
		local cruiseY = DODGE_Y
		local dropPos = DODGE_DROP_POINT
		local r0 = root()
		local startX = r0 and r0.Position.X or dropX
		local totalDist = math.abs(startX - dropX)
		slog(string.format("Dodge: %.0f studs from x=%.0f to the drop x=%.1f on lane z=%.1f y=%.0f, %.2f s after the pickup", totalDist, startX, dropX, lane, cruiseY, firstPick and (os.clock() - firstPick) or -1))
		status("Dodge: running the chain")
		local dir = startX > dropX and -1 or 1
		local travelled = 0
		local pulls = 0
		local chainStart = os.clock()
		local firstFrame = true
		local chainOk = true

		while travelled < totalDist and not state.Cancel do
			local dt = firstFrame and 0 or math.min(RunService.Heartbeat:Wait(), 0.1)

			if state.Ragdoll then
				ragdollGuard(nil)
				if not held() then
					chainOk = false
					break
				end
				local rr = root()
				if rr then
					travelled = math.clamp((rr.Position.X - startX) * dir, 0, totalDist)
				end
				continue
			end

			if not held() then
				chainOk = false
				break
			end

			local speed = travelled < DODGE_BURST_STUDS and DODGE_BURST_SPEED or DODGE_CRUISE_SPEED
			local pulledBefore = state.PulledAt
			travelled = math.min(travelled + speed * dt, totalDist)
			local slowLen = DODGE_DESCENT_STUDS
			local yNow = cruiseY

			if slowLen > 0 and totalDist - travelled < slowLen then
				yNow = cruiseY + (dropPos.Y - cruiseY) * (1 - (totalDist - travelled) / slowLen)
			end

			local frac = slowLen > 0 and totalDist - travelled < slowLen and (1 - (totalDist - travelled) / slowLen) or 0
			place(Vector3.new(startX + dir * travelled, yNow, lane + (dropPos.Z - lane) * frac))

			if firstFrame then
				firstFrame = false
				if firstPick and not state.CarryLogged then
					state.CarryLogged = true
					slog(string.format("Dodge: first write %.2f s after the carry started", os.clock() - firstPick))
				end
			end

			if state.PulledAt > pulledBefore then
				pulls += 1
				slog(string.format("Dodge: the server pulled us back at %.0f studs (%d)", travelled, pulls))
				if pulls > 3 then
					chainOk = false
					break
				end
			end
		end

		slog(string.format("Dodge: chain done=%s in %.2f s", tostring(chainOk and travelled >= totalDist), os.clock() - chainStart))

		if not chainOk or state.Cancel or not held() then
			status("Dodge: the chain was interrupted")
			finish()
			return false
		end

		status("Dodge: at the drop spot")
		local holdEnd = os.clock() + DODGE_DROP_WAIT
		local minDrop = DODGE_MIN_DROP

		if firstPick then
			holdEnd = math.max(holdEnd, firstPick + minDrop)
		end

		slog(string.format("Dodge: at the drop spot %.2f s after the pickup, holding until %.2f s", os.clock() - (firstPick or os.clock()), holdEnd - (firstPick or os.clock())))

		while os.clock() < holdEnd and not state.Cancel and held() do
			place(dropPos)
			RunService.Heartbeat:Wait()
		end

		for attempt = 1, 4 do
			if not held() or state.Cancel then
				break
			end

			local rr = root()

			if rr and (rr.Position - dropPos).Magnitude > 1 then
				place(dropPos)
			end

			local settleUntil = os.clock() + (attempt == 1 and 0 or math.max(0.15, 2 * netPing()))

			while os.clock() < settleUntil and not state.Cancel and held() do
				place(dropPos)
				RunService.Heartbeat:Wait()
			end

			if not held() then
				break
			end

			slog(string.format("Dodge: drop button (try %d) %.2f s after the pickup, RunBackWakeDelayRequired=%s", attempt, os.clock() - (firstPick or os.clock()), tostring(state.WakeReq)))
			dropEgg()

			local dropUntil = os.clock() + 0.3

			while held() and os.clock() < dropUntil and not state.Cancel do
				place(dropPos)
				RunService.Heartbeat:Wait()
			end

			if not held() then
				break
			end
		end

		local released = not held()

		if not released then
			slog("Dodge: the drop did not go through")
			status("Dodge: the drop did not go through")
			finish()
			return false
		end

		local droppedAt = os.clock()
		dropAt = nil
		local polled = 0

		while polled < 1.2 and not state.Cancel do
			dropAt = eggNow(uid, { At = 0 })
			if dropAt then
				break
			end
			place(dropPos)
			polled += RunService.Heartbeat:Wait()
		end

		if dropAt and (dropAt - dropPos).Magnitude > 1500 then
			state.NestBack = true
			slog(string.format("the egg went back to its nest %.2f s after the pickup", os.clock() - (firstPick or os.clock())))
			finish()
			status("The egg went back to its nest")
			return false
		end

		slog(string.format("Dodge: egg seen after the drop at %s, %.0f studs from the drop spot", dropAt and string.format("%.1f %.1f %.1f", dropAt.X, dropAt.Y, dropAt.Z) or "nowhere", dropAt and (dropAt - dropPos).Magnitude or -1))
		plantClown(dropPos)
		status("Dodge: treadmill before the regrab")

		local okTread = treadmillReset(DODGE_REGRAB_WAIT + 0.6)
		local resetDoneAt = os.clock()
		slog(string.format("Dodge: treadmill before the regrab done=%s, %.2f s after the drop", tostring(okTread), resetDoneAt - droppedAt))

		local back = clown.At or dropPos
		slog(string.format("Dodge: re-teleport to the clown at %.1f %.1f %.1f", back.X, back.Y, back.Z))
		place(back)

		local regrabEnd = math.max(droppedAt + DODGE_REGRAB_WAIT, resetDoneAt)

		while os.clock() < regrabEnd and not state.Cancel do
			place(back)
			RunService.Heartbeat:Wait()
		end

		status("Dodge: taking the egg back")
		dropAt = eggNow(uid, { At = 0 }) or dropAt

		if dropAt then
			place(dropAt + Vector3.new(0, 3.2, 0))
		end

		local got = burst(1.5, dropAt or back)
		slog(string.format("Dodge: taken back=%s %.2f s after the drop, RunBackWakeDelayRequired=%s", tostring(got), os.clock() - droppedAt, tostring(state.WakeReq)))

		if not got and not state.Cancel then
			local again = eggNow(uid, { At = 0 }) or dropAt
			if again then
				place(again + Vector3.new(0, 3.2, 0))
			end
			got = burst(2.5, again or dropAt or back)
		end

		if not got and not state.Cancel then
			place(back)
			wait(0.2)
			local last = eggNow(uid, { At = 0 }) or dropAt or back
			got = burst(3, last)
		end

		if not got then
			slog("Dodge: could not take the egg back")
			status("Could not take the egg back")
			finish()
			return false
		end

		status("Dodge: running to the clown's spot")
		slog(string.format("Dodge: running to the clown's spot %.1f %.1f %.1f, %.2f s after the pickup", bank.X, bank.Y, bank.Z, os.clock() - (firstPick or os.clock())))

		do
			local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.PlatformStand = false
			end

			local runEnd = os.clock() + 25
			local lastRun = os.clock()

			while not state.Cancel and state.Delivered < started and os.clock() < runEnd and held() do
				local rr = root()
				if not rr then
					break
				end
				if state.Ragdoll then
					ragdollGuard(nil)
					continue
				end
				local nowRun = os.clock()
				local dtRun = math.min(nowRun - lastRun, 0.1)
				lastRun = nowRun
				local toBank = Vector3.new(bank.X - rr.Position.X, 0, bank.Z - rr.Position.Z)
				if toBank.Magnitude < 2 then
					break
				end
				local aim = avoid(rr.Position, bank)
				local flat = Vector3.new(aim.X - rr.Position.X, 0, aim.Z - rr.Position.Z)
				local stepLen = math.min(DODGE_CRUISE_SPEED * dtRun, toBank.Magnitude)
				local dir2 = flat.Magnitude > 0.01 and flat.Unit or toBank.Unit
				place(Vector3.new(rr.Position.X + dir2.X * stepLen, bank.Y, rr.Position.Z + dir2.Z * stepLen))
				RunService.Heartbeat:Wait()
			end

			pcall(function()
				local rr = root()
				if rr then
					rr.AssemblyLinearVelocity = Vector3.zero
				end
			end)
		end

		local verdictBy = os.clock() + 4

		while not state.Cancel and state.Delivered < started and os.clock() < verdictBy do
			RunService.Heartbeat:Wait()
		end

		slog(string.format("Dodge: verdict=%s %.2f s after the pickup", tostring(state.Delivered >= started), os.clock() - (firstPick or os.clock())))
	end

	status("Relay: waiting for the deposit")
	local depositBy = os.clock() + 8

	while not state.Cancel and state.Delivered < started and os.clock() < depositBy do
		if state.Ragdoll then
			ragdollGuard(nil)
			depositBy = os.clock() + 8
		end
		wait(0.1)
	end

	slog(string.format("Relay: banked=%s", tostring(state.Delivered >= started)))

	if state.Delivered < started and firstPick and state.DeliveryFailedAt and state.DeliveryFailedAt > firstPick then
		semi.WakeWait = math.min(15, semi.WakeWait + 2.5)
		slog(string.format("Relay: the server refused the delivery %.1f s after the pickup, next try waits %.1f s", state.DeliveryFailedAt - firstPick, semi.WakeWait))
	end

	if state.Delivered < started and held() and not state.Cancel then
		local lineX = lineInfo()
		local r = root()
		local laneZ = r and math.clamp(r.Position.Z, -425, -300) or -364
		slog("Relay: no deposit from the safe zone, running home")
		local wasSlow = semi.SlowRun
		semi.SlowRun = true
		local okHome = runHome(lineX, laneZ)
		semi.SlowRun = wasSlow
		finish()
		return okHome
	end

	finish()
	return state.Delivered >= started
end)

local instantTP = CTN_NO_VIRTUALIZE(function(uid)
	local started = os.clock()
	applyLag()
	local lineX, lineY = lineInfo()
	local r = root()
	if not r then
		return false
	end
	local viewFrozen = viewState ~= nil
	local extSemiFrozen = not viewFrozen and (LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen() or false)
	local semiFrozen = viewFrozen or extSemiFrozen
	local laneZ = math.clamp((extSemiFrozen and saeApi.SemiLaneZ) or r.Position.Z, -425, -300)
	local hopZ = math.clamp(r.Position.Z, -425, -300)
	local landing = Vector3.new(lineX + CFG.LandOffset, lineY + 3.35, laneZ)
	local semiKind = viewFrozen and semi.Kind or saeApi.SemiKind
	local semiPlain = viewFrozen and semi.Plain or false
	local semiSlowRun = viewFrozen and semi.SlowRun or saeApi.SemiSlowRun
	local semiAtDrop = viewFrozen and semi.AtDrop or saeApi.SemiAtDrop
	local semiOnly = semiFrozen and semiKind ~= "decoy" and not semiPlain
	local semiEnd = (semiFrozen and not semiPlain) or semiSlowRun == true

	local hopStep = math.max(walkSpeed() * CFG.HopRatio * (semiOnly and 0.85 or 1), CFG.HopMin)
	local hopY = r.Position.Y + CFG.HopLift
	local x = r.Position.X
	local retries = 0
	local shrinks = 0
	local releaseCamera = semiFrozen and function() end or frozenCamera()
	state.ReleaseCamera = releaseCamera
	if not semiFrozen then
		pcall(postClone)
	end
	if not semi.Dodge then
		fpsOn()
	end

	if saeApi.SafeCarry.Yslem == true then
		local okRelay = relayFlow(uid, started, releaseCamera, semiFrozen)
		fpsOff()
		return okRelay
	end

	while x - hopStep > landing.X and not state.Cancel do
		if not state.Carrying then
			if not regrab(uid) then
				break
			end
			local current = root()
			if current then
				x = math.min(x, current.Position.X)
			end
			continue
		end

		local nextX = x - hopStep
		status(string.format("Instant TP: hopping home, X %d", math.floor(nextX)))
		local pulledBefore = state.PulledAt
		local gy = groundY(Vector3.new(nextX, 70, hopZ), 70)
		local thisHopY = math.max(gy + CFG.HopLift, hopY)
		local held = 0
		while held < CFG.HopGap do
			place(Vector3.new(nextX, thisHopY, hopZ))
			held += RunService.Heartbeat:Wait()
		end

		local check = root()
		local pulled = state.PulledAt > pulledBefore or (check ~= nil and (check.Position.X - nextX > 10 or check.AssemblyLinearVelocity.Magnitude > 150))
		if pulled and state.Carrying and not state.Cancel then
			retries += 1
			CFG.HopGap = math.min(CFG.HopGapMax, CFG.HopGap + 0.02)
			if retries > CFG.HopRetries then
				shrinks += 1
				retries = 0
				if shrinks > 4 then
					break
				end
				hopStep = math.max(hopStep * 0.7, CFG.HopMin * 0.5)
				CFG.HopGap = math.min(CFG.HopGapMax, CFG.HopGap + 0.02)
				status(string.format("Instant TP: pulled back too often, shorter hops (%d/4)", shrinks))
			end
			status(string.format("Instant TP: pulled back, retry %d/%d", retries, CFG.HopRetries))
			local settle = 0
			while settle < 0.12 and not state.Cancel do
				place(Vector3.new(x, thisHopY, hopZ))
				settle += RunService.Heartbeat:Wait()
			end
		else
			x = nextX
			CFG.HopGap = math.max(CFG.HopGapMin, CFG.HopGap - 0.01)
		end
	end

	if shrinks > 4 and x > landing.X + hopStep then
		slog(string.format("Instant TP: could not finish hopping, stopped at X=%.0f (landing=%.0f)", x, landing.X))
		return false
	end

	status("Instant TP: landing next to the line")
	landing = Vector3.new(landing.X, groundY(landing, landing.Y), landing.Z)
	local function onSpot()
		local current = root()
		return current ~= nil and current.Position.X <= landing.X + 12 and math.abs(current.Position.Y - landing.Y) <= 10
	end
	local function land()
		local current = root()
		if current and current.Position.X <= landing.X + 1 and math.abs(current.Position.Y - landing.Y) <= 10 then
			pcall(function()
				current.AssemblyLinearVelocity = Vector3.zero
			end)
			return
		end
		place(landing)
	end
	land()
	for attempt = 1, 5 do
		local settle = 0
		while settle < CFG.LandSettle and not state.Cancel do
			settle += RunService.Heartbeat:Wait()
		end
		if state.Carrying and not onSpot() then
			status("Instant TP: landing retry " .. attempt)
			land()
		else
			break
		end
	end
	dropClone()

	if state.Carrying and not state.Cancel then
		local ping = netPing()
		local validateDelay = math.max(0.25, ping * 2.5 + (saeApi.SafeCarry and saeApi.SafeCarry.PingExtra or 0.1))
		status(string.format("Instant TP: validating safe zone (%.0f ms)", validateDelay * 1000))
		local holdUntil = os.clock() + validateDelay
		while os.clock() < holdUntil and state.Carrying and not state.Cancel do
			place(landing)
			RunService.Heartbeat:Wait()
		end
		if state.Carrying and not state.Cancel and not onSpot() then
			land()
			local settle = 0
			while settle < CFG.LandSettle and not state.Cancel do
				settle += RunService.Heartbeat:Wait()
			end
		end
		if not state.Carrying or state.Cancel then
		elseif not onSpot() then
			status("Instant TP: not on the drop spot, going home with the egg")
		else
			status("Instant TP: dropping the egg")
			if semiFrozen then
				local at = root()
				if at then
					slog(string.format("Instant TP: the clone drops the egg at x=%.0f z=%.0f (line %+.0f)", at.Position.X, at.Position.Z, at.Position.X - lineX))
				end
			end
			for attempt = 1, 3 do
				if attempt > 1 then
					local retryWait = os.clock() + math.max(0.15, ping * 2)
					while os.clock() < retryWait and state.Carrying and not state.Cancel do
						place(landing)
						RunService.Heartbeat:Wait()
					end
				end
				dropEgg()
				local waited = 0
				while state.Carrying and waited < 0.8 and not state.Cancel do
					waited += RunService.Heartbeat:Wait()
				end
				if not state.Carrying or state.Cancel then
					break
				end
				status("Instant TP: the drop was not confirmed, trying again")
				if not onSpot() then
					land()
				end
			end
			local current = root()
			if current then
				pcall(function()
					current.AssemblyLinearVelocity = Vector3.zero
					current.AssemblyAngularVelocity = Vector3.zero
				end)
			end
			local dropSpot = root()
			if dropSpot and not state.Cancel then
				local looked = 0
				while looked < 0.25 and not state.Cancel do
					looked += RunService.Heartbeat:Wait()
				end
				local lies = eggNow(uid, { At = 0 })
				if lies then
					local away = (lies - dropSpot.Position).Magnitude
					slog(string.format("timeline: the egg lies %.0f studs from the drop spot %.2f s after the drop", away, looked))
					if away > 120 then
						state.NestBack = true
						slog("the egg went back to its nest after the drop")
						releaseCamera()
						if viewFrozen then
							releaseView()
						elseif extSemiFrozen then
							saeApi.SemiFrozen = false
							saeApi.SemiLaneZ = nil
							pcall(LinkhiveLib.ReleaseCamera)
						end
						dropClone()
						fpsOff()
						status("The egg went back to its nest")
						return false
					end
				end
			end
			releaseCamera()
			if viewFrozen and semiAtDrop == true then
				releaseView()
			elseif extSemiFrozen and semiAtDrop == true then
				saeApi.SemiFrozen = false
				saeApi.SemiLaneZ = nil
				pcall(LinkhiveLib.ReleaseCamera)
			end
			dropClone()
			status("Instant TP: taking the egg back")
			local tookBack = grab(uid, 3) or regrab(uid)
			for _ = 1, 3 do
				if tookBack or state.Cancel then
					break
				end
				status("Instant TP: the egg is not in the hands yet, trying again")
				tookBack = regrab(uid) or grab(uid, 2)
			end
			if not tookBack then
				fpsOff()
				status("Could not take the egg back")
				return false
			end
			dropClone()
		end
	end
	releaseCamera()

	local ok = false
	local function goHome()
		if semiEnd then
			for round = 1, 2 do
				if tpHome(lineX, laneZ, started) then
					return true
				end
				if not state.Carrying or state.Cancel then
					return state.Delivered >= started
				end
				status(string.format("Instant TP: teleport home again (%d/2)", round))
			end
		end
		return runHome(lineX, laneZ)
	end
	if state.Carrying then
		ok = goHome()
	end
	local again = 0
	while not ok and state.Delivered < started and not state.Cancel and again < 2 do
		again += 1
		status(string.format("Instant TP: not delivered yet, going home again (%d/2)", again))
		if not state.Carrying and not regrab(uid) then
			break
		end
		local current = root()
		if current and current.Position.X > lineX + 8 then
			place(Vector3.new(lineX + 8, math.max(current.Position.Y, lineY + 3.35), current.Position.Z))
			RunService.Heartbeat:Wait()
		end
		ok = goHome()
	end
	fpsOff()
	return ok or state.Delivered >= started
end)

local inBiome = CTN_NO_VIRTUALIZE(function()
	local r = root()
	return r ~= nil and r.Position.Y > 5000
end)

local jumpNow = CTN_NO_VIRTUALIZE(function()
	local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum and not hum.PlatformStand then
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			hum.Jump = true
		end)
	end
end)

local zoneRoots = CTN_NO_VIRTUALIZE(function()
	local out = {}
	local base = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
	base = base and base:FindFirstChild("Build")
	for _, name in ipairs({ "FuseBiomeZone", "EnchantedTreeInterior" }) do
		local node = base and base:FindFirstChild(name)
		if node then
			out[#out + 1] = node
		end
	end
	return out
end)

local zoneExits = CTN_NO_VIRTUALIZE(function()
	local list, all = {}, {}
	for _, zone in ipairs(zoneRoots()) do
		for _, d in ipairs(zone:GetDescendants()) do
			all[#all + 1] = d
		end
	end
	local good = { "exit", "leave", "return", "back", "home", "portal", "gate", "door", "out", "teleport", "warp", "spawn", "lobby", "world", "main" }
	local bad = { "fusion", "shrine", "pad", "place", "sell", "buy", "shop", "lion", "whale" }
	local function score(inst, extra)
		local label = string.lower(inst.Name .. " " .. (inst.Parent and inst.Parent.Name or "") .. " " .. (extra or ""))
		for _, w in ipairs(bad) do
			if string.find(label, w, 1, true) then
				return 0
			end
		end
		for _, w in ipairs(good) do
			if string.find(label, w, 1, true) then
				return 1
			end
		end
		return 0
	end
	pcall(function()
		for _, d in ipairs(all) do
			if d:IsA("ProximityPrompt") and score(d, d.ActionText .. " " .. d.ObjectText) > 0 then
				list[#list + 1] = d
			elseif d:IsA("BasePart") and d.Size.Magnitude < 250 and score(d) > 0 then
				list[#list + 1] = d
			end
			if #list >= 16 then
				break
			end
		end
	end)
	return list
end)

local leaveByExits = CTN_NO_VIRTUALIZE(function()
	local list = zoneExits()
	local function posOf(c)
		if c:IsA("ProximityPrompt") then
			local part = c.Parent
			local reach = math.max(3, math.min(c.MaxActivationDistance - 1.5, 8))
			if part and part:IsA("BasePart") then
				return part.Position, reach
			end
			if part and part:IsA("Attachment") then
				return part.WorldPosition, reach
			end
			return nil, 0
		end
		return c.Position, 1.5
	end
	local tried = {}
	local deadline = os.clock() + 16
	while os.clock() < deadline and not state.Cancel do
		if not inBiome() then
			return true
		end
		local r0 = root()
		if not r0 then
			break
		end
		local best, bestD, bestReach, bestPos
		for _, c in ipairs(list) do
			if not tried[c] and c.Parent then
				local tp, rc = posOf(c)
				if tp then
					local d = (tp - r0.Position).Magnitude
					if semi.ExitPath and c:GetFullName() == semi.ExitPath then
						d = d - 1e6
					end
					if not bestD or d < bestD then
						best, bestD, bestReach, bestPos = c, d, rc, tp
					end
				end
			end
		end
		if not best then
			break
		end
		tried[best] = true
		slog("walking to " .. best.Name)
		bestD = math.max(bestD, 0)
		local speed = math.max(walkSpeed() * 1.1, walkSpeed() * 1.8, 22)
		local legEnd = os.clock() + math.min(bestD / speed + 1.5, 7)
		local lastJump = 0
		while os.clock() < legEnd and os.clock() < deadline and not state.Cancel do
			if not inBiome() then
				pcall(function()
					semi.ExitPath = best:GetFullName()
				end)
				slog("out through " .. best.Name)
				return true
			end
			local r = root()
			local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
			if not r or not hum then
				break
			end
			local flat = Vector3.new(bestPos.X - r.Position.X, 0, bestPos.Z - r.Position.Z)
			local dist = (r.Position - bestPos).Magnitude
			if best:IsA("ProximityPrompt") and dist <= bestReach + 1 then
				if typeof(fireproximityprompt) == "function" then
					pcall(fireproximityprompt, best)
				end
				local w = 0
				while w < 1.2 and inBiome() and not state.Cancel do
					w += RunService.Heartbeat:Wait()
				end
				break
			end
			pcall(function()
				hum:MoveTo(bestPos)
				if flat.Magnitude > 2 then
					local dir = flat.Unit
					r.AssemblyLinearVelocity = Vector3.new(dir.X * speed, r.AssemblyLinearVelocity.Y, dir.Z * speed)
				end
			end)
			if os.clock() - lastJump > 0.7 and (dist < 14 or (r.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude < 1) then
				lastJump = os.clock()
				jumpNow()
			end
			RunService.Heartbeat:Wait()
		end
	end
	return not inBiome()
end)

local walkOut = CTN_NO_VIRTUALIZE(function()
	status("Semi TP: waiting for the return")
	local t0 = os.clock()
	while inBiome() and os.clock() - t0 < 5.5 and not state.Cancel do
		RunService.Heartbeat:Wait()
	end
	if not inBiome() then
		return true
	end
	leaveByExits()
	if not inBiome() then
		return true
	end
	local arrival = root() and root().Position or nil
	local backDirs = {}
	do
		local r = root()
		if r then
			local look = r.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.1 then
				backDirs[#backDirs + 1] = -flat.Unit
				backDirs[#backDirs + 1] = flat.Unit
			end
		end
		backDirs[#backDirs + 1] = Vector3.new(-1, 0, 0)
	end
	local stepsDone = 0
	for _, dir in ipairs(backDirs) do
		for _ = 1, 2 do
			if not inBiome() or state.Cancel then
				break
			end
			local r = root()
			if r and arrival then
				local origin = r.Position
				local moveEnd = os.clock() + 0.45
				while inBiome() and os.clock() < moveEnd and not state.Cancel do
					pcall(function()
						r.AssemblyLinearVelocity = Vector3.new(dir.X * 110, 0, dir.Z * 110)
					end)
					RunService.Heartbeat:Wait()
					if (r.Position - origin).Magnitude >= 30 or r.Position.Y < arrival.Y - 6 then
						break
					end
				end
				pcall(function()
					r.AssemblyLinearVelocity = Vector3.zero
				end)
			end
			stepsDone += 1
			task.wait(0.15)
		end
		if not inBiome() then
			break
		end
		if arrival and root() then
			place(arrival)
		end
	end
	slog("went back " .. stepsDone .. " times, inBiome=" .. tostring(inBiome()))
	local t1 = os.clock()
	while inBiome() and os.clock() - t1 < 8 and not state.Cancel do
		RunService.Heartbeat:Wait()
	end
	return not inBiome()
end)

local returnFront = CTN_NO_VIRTUALIZE(function(cancelFn)
	local function cancelled()
		return alive == false or state.Cancel or (type(cancelFn) == "function" and cancelFn() == true)
	end
	local reached = false
	pcall(function()
		if inBiome() then
			walkOut()
		end
		local waited = 0
		while root() and root().Position.Y > 5000 and waited < 8 and not cancelled() do
			waited += RunService.Heartbeat:Wait()
		end
		local r = root()
		if not r or cancelled() then
			return
		end
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
		end
		local lineX = lineInfo()
		local home = homePoint()
		local hopZ = math.clamp(r.Position.Z, -425, -300)
		local frontX = lineX - 7
		local hopStep = math.max(walkSpeed() * CFG.HopRatio * 0.85, CFG.HopMin)
		local hopY = r.Position.Y + CFG.HopLift
		local x = r.Position.X
		local gap = CFG.HopGap
		local retries, shrinks = 0, 0
		status("Going back to the front")
		while x - frontX > hopStep and not cancelled() do
			local nextX = x - hopStep
			local pulledBefore = state.PulledAt
			local held = 0
			while held < gap and not cancelled() do
				place(Vector3.new(nextX, hopY, hopZ))
				held += RunService.Heartbeat:Wait()
			end
			local check = root()
			local pulled = state.PulledAt > pulledBefore or (check ~= nil and check.Position.X - nextX > 10)
			if pulled then
				retries += 1
				gap = math.min(CFG.HopGapMax, gap + 0.02)
				if retries > CFG.HopRetries then
					if shrinks >= 2 then
						break
					end
					shrinks += 1
					retries = 0
					hopStep = math.max(hopStep * 0.6, CFG.HopMin * 0.5)
				end
				local settle = 0
				while settle < 0.12 and not cancelled() do
					place(Vector3.new(x, hopY, hopZ))
					settle += RunService.Heartbeat:Wait()
				end
			else
				x = nextX
			end
		end
		if cancelled() then
			return
		end
		for _, target in ipairs({ Vector3.new(frontX, home.Y, hopZ), home }) do
			local held = 0
			while held < math.max(gap, 0.1) and not cancelled() do
				place(target)
				held += RunService.Heartbeat:Wait()
			end
		end
		local settle = 0
		while settle < 0.4 and not cancelled() do
			settle += RunService.Heartbeat:Wait()
		end
		local at = root()
		reached = at ~= nil and Vector3.new(at.Position.X - home.X, 0, at.Position.Z - home.Z).Magnitude <= 20
	end)
	return reached
end)

local decoy = { Clone = nil, Connection = nil, Camera = nil, FixedCFrame = CFrame.new(Vector3.new(528.5, 70.6, -364.6)) * CFrame.Angles(0, math.rad(90), 0), OriginalSubject = nil }

local visualCache = { character = nil, base = {}, tex = {}, frames = 0 }

local rebuildVisualCache = CTN_NO_VIRTUALIZE(function(character)
	local base, tex = {}, {}
	local descendants = character:GetDescendants()
	for i = 1, #descendants do
		local inst = descendants[i]
		if inst:IsA("BasePart") then
			base[#base + 1] = inst
		elseif inst:IsA("Decal") or inst:IsA("Texture") then
			tex[#tex + 1] = inst
		end
	end
	visualCache.character = character
	visualCache.base = base
	visualCache.tex = tex
	visualCache.frames = 0
end)

local applyVisuals = CTN_NO_VIRTUALIZE(function(hidden)
	local character = localPlayer.Character
	if not character then
		visualCache.character = nil
		return
	end
	if visualCache.character ~= character or visualCache.frames >= 8 then
		rebuildVisualCache(character)
	end
	visualCache.frames = visualCache.frames + 1
	local base = visualCache.base
	for i = 1, #base do
		local part = base[i]
		if part.LocalTransparencyModifier ~= hidden then
			part.LocalTransparencyModifier = hidden
		end
	end
	local tex = visualCache.tex
	for i = 1, #tex do
		local inst = tex[i]
		if inst.Transparency ~= hidden then
			inst.Transparency = hidden
		end
	end
end)

local restoreCharacterVisuals = CTN_NO_VIRTUALIZE(function()
	applyVisuals(0)
end)

local hideCharacterVisuals = CTN_NO_VIRTUALIZE(function()
	applyVisuals(1)
end)

local dropDecoy = CTN_NO_VIRTUALIZE(function()
	if decoy.Connection then
		pcall(function()
			decoy.Connection:Disconnect()
		end)
		decoy.Connection = nil
	end
	if decoy.Clone then
		pcall(function()
			decoy.Clone:Destroy()
		end)
		decoy.Clone = nil
	end
	restoreCharacterVisuals()
	decoy.Camera = nil
	decoy.OriginalSubject = nil
end)

local spawnDecoy = CTN_NO_VIRTUALIZE(function()
	dropDecoy()
	local character = localPlayer.Character
	if not character then
		return
	end

	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if not copy then
		return
	end

	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("AnimationController") or d:IsA("Sound") then
			pcall(function()
				d:Destroy()
			end)
		elseif d:IsA("Humanoid") then
			pcall(function()
				d.PlatformStand = true
				d.AutoRotate = false
				d.WalkSpeed = 0
				d.JumpPower = 0
				d.JumpHeight = 0
				d.BreakJointsOnDeath = false
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			end)
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		elseif d:IsA("Decal") or d:IsA("Texture") then
			pcall(function()
				d:Destroy()
			end)
		end
	end

	copy.Name = string.format("%08x", math.random(0, 2147483647))
	copy.Parent = workspace
	decoy.Clone = copy

	pcall(function()
		copy:PivotTo(decoy.FixedCFrame)
	end)

	local camera = workspace.CurrentCamera
	if camera then
		decoy.Camera = camera
		decoy.OriginalSubject = camera.CameraSubject
		local subject = copy:FindFirstChild("HumanoidRootPart") or copy:FindFirstChild("Head") or copy:FindFirstChildWhichIsA("BasePart")
		pcall(function()
			camera.CameraSubject = subject
		end)
	end

	hideCharacterVisuals()

	local function pivotDecoy(model, cf)
		model:PivotTo(cf)
	end

	local function decoyPivotFrame()
		local clone = decoy.Clone
		if clone and clone.Parent then
			pcall(pivotDecoy, clone, decoy.FixedCFrame)
		end
		hideCharacterVisuals()
	end
	decoy.Connection = RunService.RenderStepped:Connect(decoyPivotFrame)
end)

local restoreAfterDecoy = CTN_NO_VIRTUALIZE(function()
	if decoy.Camera then
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local subject = humanoid or decoy.OriginalSubject
		if subject then
			pcall(function()
				decoy.Camera.CameraSubject = subject
			end)
		end
	end
	restoreCharacterVisuals()
	dropDecoy()
end)

local treadmillPoint = CTN_NO_VIRTUALIZE(function()
	for _, def in ipairs({
		{ { "World", "Machines", "Treadmill" } },
		{ { "__OBJECTS", "Machines", "Treadmill" } },
		{ { "World", "Machines", "SpeedMachine" } },
		{ { "__OBJECTS", "Machines", "SpeedMachine" } },
	}) do
		local node = workspace
		for _, name in ipairs(def[1]) do
			node = node and node:FindFirstChild(name) or nil
		end
		if node then
			if node:IsA("BasePart") then
				return node.Position
			end
			local part = node:FindFirstChildWhichIsA("BasePart", true)
			if part then
				return part.Position
			end
		end
	end
	return Vector3.new(528.7, 70.57, -364.11)
end)

local goToTreadmill = CTN_NO_VIRTUALIZE(function()
	local target = treadmillPoint()
	if not target then
		return false
	end

	local r = root()
	if not r then
		return false
	end

	status("Returning to treadmill")
	local started = os.clock()
	local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
	while os.clock() - started < 25 and not state.Cancel do
		r = root()
		if not r then
			break
		end
		local flat = Vector3.new(target.X - r.Position.X, 0, target.Z - r.Position.Z)
		if flat.Magnitude <= 5 then
			break
		end
		local unit = flat.Magnitude > 0.01 and flat.Unit or Vector3.zero
		local speed = math.max(walkSpeed() * CFG.SpeedCap, 16)
		local v = unit * math.min(speed, flat.Magnitude / 0.05)
		pcall(runHumanoid, humanoid, r, v.X, v.Z, unit.Magnitude > 0 and unit or nil)
		RunService.Heartbeat:Wait()
	end

	r = root()
	if r then
		pcall(runHumanoid, humanoid, r, 0, 0, humanoid and Vector3.zero or nil)
	end
	return true
end)

local dodgeRoute = CTN_NO_VIRTUALIZE(function(ctx)
	local function held()
		if type(EggState) == "table" and type(EggState.ReadCarryState) == "function" then
			local ok, cs = pcall(EggState.ReadCarryState)
			if ok and type(cs) == "table" then
				if cs.IsCarrying == true then
					if not ctx.Uid or not cs.Uid or cs.Uid == ctx.Uid then
						state.Carrying, state.Uid, state.HeldSeen = true, cs.Uid or ctx.Uid, os.clock()
						return true
					end
				else
					return false
				end
			end
		end
		return state.Carrying and (not ctx.Uid or not state.Uid or state.Uid == ctx.Uid)
	end
	local function near(a, b, d)
		return a and b and Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude <= d
	end
	local function pinFor(point, t, stopWhen)
		local w = 0
		while w < t and not state.Cancel do
			if stopWhen and stopWhen() then
				return true
			end
			local r = root()
			if r and (r.Position - point).Magnitude > 1 then
				place(point)
			end
			w += RunService.Heartbeat:Wait()
		end
		return stopWhen ~= nil and stopWhen() or false
	end
	if not root() then
		return false
	end
	getOffTreadmill()
	local eggPos = ctx.EggPos()
	local at = ctx.LandFor(eggPos)
	if not at then
		slog("Dodge route: no ground next to the egg")
		return false
	end
	local from = DODGE_BASE
	place(DODGE_BASE)
	pinFor(DODGE_BASE, 0.15)
	local ping = netPing()
	local r1Wait = math.max(2.4, DODGE_R1_WAIT + ping * 3)
	local r2Wait = math.max(3.2, DODGE_R2_WAIT + ping * 3)
	local pickDelay = math.max(DODGE_PICK_DELAY, ping * 2.5)
	local before = state.PulledAt
	local jumpAt = os.clock()
	place(at)
	slog(string.format("Dodge route: jump of %.0f studs from %.0f %.0f %.0f to %.1f %.1f %.1f", (at - from).Magnitude, from.X, from.Y, from.Z, at.X, at.Y, at.Z))
	local r1 = pinFor(at, r1Wait, function()
		return state.PulledAt > before
	end)
	local r1At = r1 and state.PulledAt or nil
	local r2At = nil
	if r1At then
		local toStart = state.RelocPos and near(state.RelocPos, at, 25) and "the arrival" or (state.RelocPos and string.format("%.0f %.0f %.0f", state.RelocPos.X, state.RelocPos.Y, state.RelocPos.Z) or "?")
		slog(string.format("Dodge route: R1 %.2f s after the jump, target %s", r1At - jumpAt, toStart))
		if state.RelocPos and near(state.RelocPos, at, 25) then
			r2At = r1At
		else
			local tripStart = os.clock()
			pinFor(DODGE_TRIP, DODGE_TRIP_HOLD)
			place(at)
			slog(string.format("Dodge route: round trip held %.2f s, back on the arrival", os.clock() - tripStart))
			local mark = state.PulledAt
			pinFor(at, r2Wait, function()
				if state.PulledAt > mark then
					mark = state.PulledAt
					if state.RelocPos and near(state.RelocPos, at, 25) then
						r2At = state.PulledAt
						return true
					end
				end
				return false
			end)
		end
	else
		slog(string.format("Dodge route: no Relocate within %.2f s after the jump (ping %.0f ms)", r1Wait, ping * 1000))
	end
	if r2At then
		slog(string.format("Dodge route: R2 to the arrival %.2f s after R1", r2At - (r1At or r2At)))
	elseif r1At then
		slog("Dodge route: no R2 to the arrival: the server did not accept the jump, back to the base")
		place(DODGE_BASE)
		return false
	end
	plantclone(at)
	pinFor(at, math.max(0, (r2At or os.clock()) + pickDelay - os.clock()))
	local since, waited = 1, 0
	local grabLimit = math.max(4.5, 6 * ping)
	while not held() and waited < grabLimit and not state.Cancel do
		local r = root()
		local egg = ctx.EggPos() or eggPos
		if r and (r.Position - at).Magnitude > 1.5 then
			place(at)
		end
		local dt = RunService.Heartbeat:Wait()
		waited += dt
		since += dt
		if since >= CFG.GrabInterval then
			since = 0
			local prompt = promptNear(egg, 12)
			if prompt and typeof(fireproximityprompt) == "function" then
				pcall(function()
					prompt.HoldDuration = 0
				end)
				pcall(fireproximityprompt, prompt)
				if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
					pcall(saeApi.SetStealCoverStatus, "steal")
				end
			end
			task.spawn(takeEgg, ctx.Uid)
		end
	end
	if not held() and not state.Cancel then
		ctx.Grab(ctx.Uid, 1)
		local grace = 0
		while not held() and grace < math.max(1.5, 3 * ping) and not state.Cancel do
			grace += RunService.Heartbeat:Wait()
		end
	end
	slog(string.format("Dodge route: carrying=%s %.2f s after the jump", tostring(held()), os.clock() - jumpAt))
	if not held() then
		place(DODGE_BASE)
		return false
	end
	return "near"
end)

semi.DodgeRoute = dodgeRoute

local semiGo = CTN_NO_VIRTUALIZE(function(uid, egg)
	if inBiome() then
		walkOut()
		if state.Cancel then
			return false, "cancelled"
		end
	end
	local startRoot = root()
	if not startRoot then
		return false, "Semi TP: no character yet"
	end
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local startCF = startRoot.CFrame
	local cache = { At = 0, Pos = egg }
	local function eggPos()
		return eggNow(uid, cache) or egg
	end

	local camera = workspace.CurrentCamera
	local camOffset = camera and (camera.CFrame.Position - startRoot.Position) or Vector3.new(0, 8, 14)
	local camRot = camera and camera.CFrame.Rotation or CFrame.new()

	semi.Kind, semi.AtDrop, semi.Home, semi.Plain = nil, false, nil, false
	slog(string.format("Semi TP from %.0f,%.0f,%.0f to the egg %.0f,%.0f,%.0f", startRoot.Position.X, startRoot.Position.Y, startRoot.Position.Z, egg.X, egg.Y, egg.Z))

	if Vector3.new(egg.X - startRoot.Position.X, 0, egg.Z - startRoot.Position.Z).Magnitude <= 60 then
		semi.Kind = "decoy"
		semi.AtDrop = true
		local spotAt = startRoot.Position
		local okFreeze = freezeView(character, Vector3.zero, nil)
		semi.Home = okFreeze and spotAt or nil
		slog("egg close: decoy at home, frozen=" .. tostring(okFreeze))
		return true, { Decoy = true }
	end

	semi.Kind = "semi"
	semi.AtDrop = true
	for _ = 1, 3 do
		RunService.Heartbeat:Wait()
	end
	local shieldSince = os.clock()
	while not swapped() and os.clock() - shieldSince < 5 and not state.Cancel do
		pcall(function()
			local r0 = root()
			if r0 then
				r0.AssemblyLinearVelocity = Vector3.zero
			end
			if humanoid then
				humanoid:Move(Vector3.zero, false)
			end
		end)
		RunService.Heartbeat:Wait()
	end
	slog(string.format("shield=%s after %.2f s", tostring(swapped()), os.clock() - shieldSince))
	local safeStand = Vector3.new(RELAY_SAFE.X, groundY(RELAY_SAFE, RELAY_SAFE.Y), RELAY_SAFE.Z)
	local atNow = root()
	local lineNow = lineInfo()
	local needMove = atNow and Vector3.new(atNow.Position.X - safeStand.X, 0, atNow.Position.Z - safeStand.Z).Magnitude > 3
	if needMove then
		if atNow.Position.X > lineNow + 100 then
			status("Semi TP: hopping back to the base first")
			returnFront()
			if state.Cancel then
				return false, "cancelled"
			end
		end
		status("Semi TP: going to the safe-zone point")
		place(safeStand)
		for _ = 1, 8 do
			RunService.Heartbeat:Wait()
		end
		pcall(function()
			local r1 = root()
			if r1 then
				r1.AssemblyLinearVelocity = Vector3.zero
				r1.AssemblyAngularVelocity = Vector3.zero
			end
		end)
	end
	local freezeAt = root()
	local freezeSpot = freezeAt and freezeAt.Position or safeStand
	local function freezeNow()
		return freezeView(character, Vector3.zero, CFrame.new(freezeSpot + camOffset) * camRot)
	end
	local okFreeze = freezeNow()
	if not okFreeze then
		releaseView()
		okFreeze = freezeNow()
	end
	semi.Home = okFreeze and freezeSpot or nil
	slog("player frozen at the safe-zone point = " .. tostring(okFreeze))
	for _ = 1, 6 do
		RunService.Heartbeat:Wait()
	end
	pcall(function()
		local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			semi.Rotate = { Hum = hum, Old = hum.AutoRotate }
			hum.AutoRotate = false
		end
	end)

	local approachDir = nil
	pcall(function()
		local flat = Vector3.new(startRoot.Position.X - egg.X, 0, startRoot.Position.Z - egg.Z)
		if flat.Magnitude > 1 then
			approachDir = flat.Unit
		end
	end)
	local function landForAt(at, high)
		return landFor(at, uid, approachDir, high)
	end
	semi.LandFor = landForAt

	status("Dodge: jump to the egg")
	local touchWon = dodgeRoute({ Uid = uid, EggPos = eggPos, LandFor = landForAt, Grab = grab })
	slog("Dodge route: " .. tostring(touchWon))
	if not touchWon then
		releaseView()
		local r = root()
		if r then
			pcall(function()
				r.CFrame = startCF
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			end)
		end
		task.wait(0.2)
		return false, "Dodge: the jump to the egg was not accepted"
	end
	semi.Plain = true
	return true, { Arrived = true, Plain = true }
end)

local runToEgg = CTN_NO_VIRTUALIZE(function(uid, egg, opts)
	opts = opts or {}
	local ratio = math.min(opts.Ratio or CFG.SpeedCap, CFG.SpeedCap)
	local height = opts.Height or 0
	local lineX = lineInfo()
	local home = homePoint()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
		if character:FindFirstChildWhichIsA("Tool") then
			pcall(function()
				humanoid:UnequipTools()
			end)
		end
	end

	local r = root()
	if not r then
		return false
	end
	local stage = "field"
	if not opts.Field and r.Position.X < lineX - 2 and Vector3.new(r.Position.X - home.X, 0, r.Position.Z - home.Z).Magnitude > 20 then
		stage = "safe"
	end

	local runY = egg.Y + 3
	local function snapToHeight(target)
		local at = root()
		local current = localPlayer.Character
		if not at or not current or math.abs(at.Position.Y - target) < 1 or math.abs(at.Position.Y - target) > 90 then
			return false
		end
		pcall(function()
			current:PivotTo(CFrame.new(Vector3.new(at.Position.X, target, at.Position.Z)) * at.CFrame.Rotation)
			at.AssemblyLinearVelocity = Vector3.new(at.AssemblyLinearVelocity.X, 0, at.AssemblyLinearVelocity.Z)
		end)
		return true
	end
	if stage == "field" and height > 0.5 then
		snapToHeight(runY + height)
	end

	local started, lastCheck, lastPos, lastTake = os.clock(), os.clock(), r.Position, 0
	while os.clock() - started < 120 and not state.Cancel do
		if ragdollWait() then
			started += 1
		end
		r = root()
		if not r then
			return false
		end
		local flatEgg = Vector3.new(egg.X - r.Position.X, 0, egg.Z - r.Position.Z)
		if state.Carrying and state.Uid == uid then
			break
		end
		if stage == "field" and flatEgg.Magnitude <= 2.5 and (height <= 0.5 or r.Position.Y - runY < 4) then
			break
		end
		local target = egg
		if stage == "safe" then
			if Vector3.new(home.X - r.Position.X, 0, home.Z - r.Position.Z).Magnitude <= 6 then
				stage = "field"
				if height > 0.5 then
					snapToHeight(runY + height)
				end
			else
				target = home
			end
		end

		local waypoint = avoid(r.Position, target)
		local flat = Vector3.new(waypoint.X - r.Position.X, 0, waypoint.Z - r.Position.Z)
		local unit = flat.Magnitude > 0.01 and flat.Unit or Vector3.zero
		local speed = math.max(walkSpeed() * ratio, 8)
		if height > 0.5 and stage == "field" then
			local wantY = flatEgg.Magnitude <= 3 and runY or runY + height
			if (flatEgg.Magnitude <= 3 and snapToHeight(runY)) or (math.abs(wantY - r.Position.Y) > 2 and snapToHeight(wantY)) then
				RunService.Heartbeat:Wait()
				continue
			end
			local vy = math.clamp((wantY - r.Position.Y) / 0.12, -speed * 0.5, speed * 0.5)
			local horizontal = unit * math.min(math.sqrt(math.max(speed * speed - vy * vy, 0)), flat.Magnitude / 0.05)
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(horizontal.X, vy, horizontal.Z)
			end)
		else
			local v = unit * math.min(speed, flat.Magnitude / 0.05)
			pcall(runHumanoid, humanoid, r, v.X, v.Z, unit.Magnitude > 0 and unit or nil)
		end

		if os.clock() - lastCheck >= 1.5 then
			if (r.Position - lastPos).Magnitude < 3 and humanoid and flatEgg.Magnitude > 15 then
				pcall(jumpHumanoid, humanoid)
			end
			lastPos, lastCheck = r.Position, os.clock()
		end

		if stage == "field" and flatEgg.Magnitude <= 9 and os.clock() - lastTake > 0.1 then
			lastTake = os.clock()
			task.spawn(takeEgg, uid)
		end
		RunService.Heartbeat:Wait()
	end

	r = root()
	if r then
		pcall(runHumanoid, humanoid, r, 0, 0, humanoid and Vector3.zero or nil)
	end
	return state.Carrying or (r ~= nil and Vector3.new(egg.X - r.Position.X, 0, egg.Z - r.Position.Z).Magnitude <= 6)
end)

				local E = {}

				function E.lastUid()
					return state.Uid
				end

				function E.deliver(uid, cancelFn)
					state.Cancel = false
					state.Uid = uid
					local isYslem = saeApi.SafeCarry.Yslem or saeApi.SafeCarry.InstantSteal or saeApi.SafeCarry.Teleport or saeApi.Method.Current() == "Blatant" or saeApi.Method.Current() == "Instant Steal"
					if saeApi.Steal.Carrying == true and not state.Carrying then
						state.Carrying, state.HeldSeen, state.GuessedDrop = true, os.clock(), false
					end
					local running = true
					task.spawn(function()
						while running do
							if cancelFn and cancelFn() then
								state.Cancel = true
							end
							task.wait(0.05)
						end
					end)
					local ok, result = pcall(instantTP, uid)
					running = false
					pcall(fpsOff)
					if isYslem then
						saeApi.HideStealCover()
					end
					if not ok then
						return false
					end
					return result == true
				end

				E.hop = CTN_NO_VIRTUALIZE(function(target, reach, cancelFn, stepCap)
					applyLag()
					local r = root()
					if not r then
						return false
					end
					local landing = target + Vector3.new(0, 3, 0)
					local hopY = math.max(r.Position.Y, landing.Y) + CFG.HopLift
					local firstStep = math.max(walkSpeed() * CFG.HopRatio, CFG.HopMin)
					if stepCap then
						firstStep = math.min(firstStep, stepCap)
					end
					local hopStep, hopGap, retries = firstStep, CFG.HopGap, 0
					local started, reached = os.clock(), false
					fpsOn()
					while os.clock() - started < 20 and not (cancelFn and cancelFn()) do
						r = root()
						if not r then
							break
						end
						if (landing - r.Position).Magnitude <= reach then
							reached = true
							break
						end
						local flat = Vector3.new(landing.X - r.Position.X, 0, landing.Z - r.Position.Z)
						local nextPos = landing
						if flat.Magnitude > hopStep then
							local at = r.Position + flat.Unit * hopStep
							nextPos = Vector3.new(at.X, hopY, at.Z)
						end
						local pulledBefore = state.PulledAt
						local held = 0
						while held < hopGap do
							place(nextPos)
							held += RunService.Heartbeat:Wait()
						end
						local check = root()
						if state.PulledAt > pulledBefore or (check ~= nil and (check.Position - nextPos).Magnitude > 10) then
							retries += 1
							if retries > CFG.HopRetries then
								break
							end
							hopGap = math.min(CFG.HopGapMax, hopGap + 0.02)
							hopStep = math.max(hopStep * 0.8, CFG.HopMin * 0.4)
							local settle = 0
							while settle < 0.12 do
								settle += RunService.Heartbeat:Wait()
							end
						else
							retries = math.max(0, retries - 1)
							hopStep = math.min(firstStep, hopStep * 1.08)
							hopGap = math.max(CFG.HopGapMin, hopGap - 0.01)
						end
					end
					fpsOff()
					r = root()
					if r then
						pcall(function()
							r.AssemblyLinearVelocity = Vector3.zero
						end)
					end
					return reached
				end)

				local worldResetTime = 0
				local lastResetCheck = 0

				local getWorldTime = CTN_JIT(function()
					local ok, result = pcall(function()
						local lighting = game:GetService("Lighting")
						return lighting.ClockTime
					end)
					if ok and type(result) == "number" then
						return result
					end
					return 0
				end)

				task.spawn(function()
					while alive do
						task.wait(1)
						if state.Busy then
							local now = os.clock()
							if now - lastResetCheck >= 1 then
								lastResetCheck = now
								local wt = getWorldTime()
								if wt < 0.5 and worldResetTime > 0 and os.clock() - worldResetTime > 60 then
									worldResetTime = 0
									state.Cancel = true
									status("World reset detected")
								elseif wt >= 0.5 then
									worldResetTime = now
								end
							end
						end
					end
				end)

				local runTrip = CTN_JIT(function(uid, cancelFn, useDecoy, toTreadmill)
					state.Cancel = false
					state.Died = false
					state.Uid = uid
					state.BeltRefused = nil
					worldResetTime, lastResetCheck = 0, 0
					if saeApi.Steal.Carrying == true and not state.Carrying then
						state.Carrying, state.HeldSeen, state.GuessedDrop = true, os.clock(), false
					end

					local running = true
					local tripChar = localPlayer.Character
					task.spawn(function()
						while running and alive do
							if cancelFn and cancelFn() then
								state.Cancel = true
							end
							local nowChar = localPlayer.Character
							local hum = tripChar and tripChar:FindFirstChildOfClass("Humanoid")
							if nowChar ~= tripChar or not tripChar or (hum and hum.Health <= 0) then
								if not state.Cancel then
									state.Died = true
									state.Cancel = true
									status("Died: stopped, waiting for the respawn")
									slog("the body died, the trip is stopped and nothing moves the new body")
								end
								return
							end
							task.wait(0.05)
						end
					end)

					local delivered = false
					local isYslem = saeApi.SafeCarry.Yslem or saeApi.SafeCarry.InstantSteal or saeApi.SafeCarry.Teleport or saeApi.Method.Current() == "Blatant" or saeApi.Method.Current() == "Instant Steal"
					if isYslem then
						local petName = nil
						pcall(function()
							for _, record in ipairs(buildStealList(true, true)) do
								if record.Uid == uid then
									petName = saeApi.GetEggPetName(record)
									break
								end
							end
						end)
						saeApi.ShowStealCover(petName or "Egg")
					end
					if saeApi.Shield and type(saeApi.Swapped) == "function" then
						pcall(saeApi.Shield, "steal", true)
					end

					if useDecoy then
						spawnDecoy()
					end

					local maxTries = useDecoy and 1 or MAX_ATTEMPTS
					for attempt = 1, maxTries do
						if state.Cancel or state.Died then
							break
						end
						state.Hits = 0
						state.Ragdoll = false
						state.NestBack = false
						local failReason = nil
						local ok, err = pcall(function()
							status("Looking for the egg")
							local egg = eggPosition(uid) or eggNow(uid, { At = 0 })
							if not egg then
								failReason = "egg disappeared from field"
								status("That egg is gone")
								return
							end
							if state.Carrying and state.Uid ~= uid then
								dropEgg()
								local waited = 0
								while state.Carrying and waited < 1 do
									waited += RunService.Heartbeat:Wait()
								end
							end
							state.NestBack = false
							if inBiome() then
								walkOut()
							end
							local r1 = root()
							local lineX1 = lineInfo()
							if r1 and r1.Position.Y < 5000 and r1.Position.X > lineX1 + 800 and (egg - r1.Position).Magnitude > 100 then
								slog(string.format("Semi TP: the body stands %.0f studs past the line, hopping back to the base first", r1.Position.X - lineX1))
								status("Semi TP: hopping back to the base first")
								returnFront(cancelFn)
								if state.Cancel then
									return
								end
							end
							status("Going to the egg")
							local reached = false
							if not useDecoy then
								local okSemi, info = semiGo(uid, egg)
								if okSemi then
									semi.SlowRun = not (info.Plain or semi.Plain)
									local inHand = state.Carrying and state.Uid == uid
									local current = egg
									if not inHand then
										current = eggNow(uid, { At = 0, Pos = egg }) or egg
									end
									if info.Arrived or inHand then
										reached = true
									elseif info.Plain then
										reached = runToEgg(uid, current)
									elseif info.Decoy then
										reached = runToEgg(uid, current, { Field = true, Ratio = 1 })
									else
										reached = runToEgg(uid, current, { Field = true, Ratio = info.Ratio or 1.1, Height = 50 })
									end
								else
									slog("Semi TP failed (" .. tostring(info) .. "), falling back to run")
									status("Running to the egg")
									reached = runToEgg(uid, egg)
								end
							else
								reached = runToEgg(uid, egg)
							end
							if not reached then
								failReason = failReason or "could not reach the egg"
								status("Could not reach the egg")
								return
							end
							local inHandNow = state.Carrying and state.Uid == uid
							if not inHandNow then
								status("Taking the egg")
							end
							if not inHandNow and not grab(uid, 4) then
								local taken = false
								if not state.Cancel then
									slog("the egg would not come free: back to the safe zone, treadmill reset, one more try")
									local safeAt = Vector3.new(RELAY_SAFE.X, groundY(RELAY_SAFE, RELAY_SAFE.Y), RELAY_SAFE.Z)
									local here = root()
									if here and here.Position.X > lineInfo() + 100 then
										returnFront(cancelFn)
									end
									if not state.Cancel then
										place(safeAt)
										local calm = 0
										while calm < 0.15 and not state.Cancel do
											calm += RunService.Heartbeat:Wait()
										end
										treadmillReset()
										place(safeAt)
										calm = 0
										while calm < 0.15 and not state.Cancel do
											calm += RunService.Heartbeat:Wait()
										end
										local current = eggNow(uid, { At = 0, Pos = egg }) or egg
										if runToEgg(uid, current, { Field = true, Ratio = RUN_RATIO }) then
											taken = grab(uid, 4)
										end
									end
								end
								if not taken then
									failReason = "the egg would not come free"
									status("The egg would not come free")
									return
								end
							end
							delivered = instantTP(uid)
							if not delivered then
								failReason = state.NestBack and "the egg went back to its nest after the drop" or "delivery failed"
							end
							status(delivered and "Delivered" or "Delivery failed")
						end)
						fpsOff()
						dropClone()
						if state.ReleaseCamera then
							pcall(state.ReleaseCamera)
							state.ReleaseCamera = nil
						end
						semi.SlowRun = false
						semi.AtDrop = false
						semi.Plain = false
						if state.Died then
							local from = os.clock()
							while os.clock() - from < 15 and (localPlayer.Character == tripChar or not root()) do
								task.wait(0.1)
							end
							local calm = os.clock()
							while os.clock() - calm < 2.5 and not (swapped() and os.clock() - calm > 1.5) do
								task.wait(0.1)
							end
							if viewState then
								releaseView()
							end
						elseif viewState and viewState.Forced then
							slog("H-Claim: the view stays frozen (forced)")
						elseif viewState then
							if state.Cancel and semi.Home then
								releaseBackHome(semi.Home)
							else
								releaseView()
							end
						end
						semi.Kind, semi.Home = nil, nil
						if semi.Rotate then
							local info = semi.Rotate
							semi.Rotate = nil
							pcall(function()
								info.Hum.AutoRotate = info.Old
							end)
						end
						if not ok then
							failReason = failReason or tostring(err)
							status("Error: " .. tostring(err))
						end
						slog("delivery " .. (delivered and "DONE" or "NOT done") .. ", " .. tostring(failReason or ""))

						local why0 = tostring(failReason or "")
						local eggGone = string.find(why0, "egg disappeared", 1, true) ~= nil
						local willRetry = not delivered and not state.Cancel and not state.Died and attempt < maxTries and not string.find(why0, "no character", 1, true)
						slog(string.format("retry gate: delivered=%s cancel=%s died=%s gone=%s attempt=%d/%d -> %s", tostring(delivered), tostring(state.Cancel), tostring(state.Died), tostring(eggGone), attempt, maxTries, tostring(willRetry)))
						if willRetry then
							status("Delivery failed, treadmill then retry")
							slog(string.format("attempt %d/%d failed (%s): clean restart through the treadmill", attempt, maxTries, why0))
							local function waitBeat(t)
								local w = 0
								while w < t and not state.Cancel do
									w += RunService.Heartbeat:Wait()
								end
							end
							if eggGone then
								local seen = eggPosition(uid) ~= nil or eggNow(uid, { At = 0 }) ~= nil
								local back = 0
								while not seen and back < 1.2 and not state.Cancel do
									local w = 0
									while w < 0.4 and not state.Cancel do
										w += RunService.Heartbeat:Wait()
									end
									back += 0.4
									seen = eggPosition(uid) ~= nil or eggNow(uid, { At = 0 }) ~= nil
								end
								willRetry = not state.Cancel and not state.Died and seen
								slog(string.format("the egg was off the snapshot, came back=%s after %.2f s", tostring(seen), back))
							else
								if state.Carrying then
									dropEgg()
									local w = 0
									while state.Carrying and w < 1 and not state.Cancel do
										w += RunService.Heartbeat:Wait()
									end
								end
								waitBeat(0.6)
								local here = root()
								if here and here.Position.X > lineInfo() + 100 and not state.Cancel then
									returnFront(cancelFn)
								end
								if not state.Cancel then
									treadmillReset()
									waitBeat(0.4)
								end
								willRetry = not state.Cancel and not state.Died and root() ~= nil
							end
						end
						if willRetry then
							semi.Fails = semi.Fails + 1
						else
							if not delivered then
								semi.Fails = semi.Fails + 1
								if state.Carrying then
									dropEgg()
									local w = 0
									while state.Carrying and w < 1 do
										w += RunService.Heartbeat:Wait()
									end
								end
								local w = 0
								while w < 0.6 and not state.Cancel do
									w += RunService.Heartbeat:Wait()
								end
								if not state.Cancel and not state.Died then
									local here = root()
									local lineX = lineInfo()
									if here and here.Position.X > lineX + 10 then
										slog("Semi TP failed, hopping back to the front of the base")
										returnFront(cancelFn)
									end
								end
							else
								semi.Fails = 0
								semi.ResetDone = false
								if toTreadmill and not state.Cancel then
									goToTreadmill()
								end
							end
							break
						end
					end

					running = false
					if isYslem then
						saeApi.HideStealCover()
					end
					if saeApi.Shield then
						pcall(saeApi.Shield, "steal", false)
					end
					if useDecoy then
						restoreAfterDecoy()
					end
					fpsOff()
					dropClone()
					if viewState then
						releaseView()
					end
					if state.ReleaseCamera then
						pcall(state.ReleaseCamera)
						state.ReleaseCamera = nil
					end
					if not delivered then
						local rStuck = root()
						local needUnstick = rStuck ~= nil and rStuck.Anchored == true
						if not needUnstick then
							local okM, mNow = pcall(treadmillMounted)
							needUnstick = okM and mNow == true
						end
						if needUnstick then
							local doffClean = remote("RF/Treadmill/AskDoff")
							local homePos = saeApi.StealHome and saeApi.StealHome() or nil
							local unstickEnd = os.clock() + 3.5
							while os.clock() < unstickEnd do
								if doffClean then pcall(doffClean.InvokeServer, doffClean) end
								if homePos then place(homePos) end
								rStuck = root()
								local freeNow = rStuck ~= nil and rStuck.Anchored ~= true
									and (homePos == nil or (rStuck.Position - homePos).Magnitude <= 14)
								local okM2, mNow2 = pcall(treadmillMounted)
								if freeNow and not (okM2 and mNow2 == true) then
									break
								end
								RunService.Heartbeat:Wait()
							end
						end
					end
					state.Busy = false

					return delivered == true
				end)

				local runStandalone = CTN_NO_VIRTUALIZE(function(uid, cancelFn, useDecoy, toTreadmill)
					if state.Busy then
						return false
					end
					state.Busy = true
					local okRun, delivered = pcall(runTrip, uid, cancelFn, useDecoy, toTreadmill)
					state.Busy = false
					if not okRun then
						status("Delivery error: " .. tostring(delivered))
						slog("the trip crashed: " .. tostring(delivered))
						return false
					end
					return delivered == true
				end)

				E.returnFront = CTN_NO_VIRTUALIZE(function(cancelFn)
					if state.Busy then
						return false
					end
					state.Busy = true
					local reached = returnFront(cancelFn)
					state.Busy = false
					return reached
				end)

				function E.instantTPRun(uid, cancelFn)
					return runStandalone(uid, cancelFn, false, false)
				end

				function E.instantSteal(uid, cancelFn)
					return runStandalone(uid, cancelFn, true, true)
				end

				E.goTreadmill = CTN_NO_VIRTUALIZE(function(cancelFn)
					if state.Busy then
						return
					end
					state.Busy, state.Cancel = true, false
					local watching = true
					task.spawn(function()
						while watching do
							if cancelFn and cancelFn() then
								state.Cancel = true
							end
							task.wait(0.05)
						end
					end)
					pcall(goToTreadmill)
					watching = false
					state.Busy = false
				end)

				addCleanup(function()
					alive = false
					state.Cancel = true
					fpsOff()
					dropClone()
					releaseView()
					restoreAfterDecoy()
					for _, c in ipairs(conns) do
						pcall(function()
							c:Disconnect()
						end)
					end
				end)
				return E
			end)()

			saeApi.InstantEngine = InstantEngine
			saeApi.SafeCarry.InstantHome = CTN_NO_VIRTUALIZE(function(instantPlayer)
				local uid = saeApi.Steal.CarryUid
				if type(uid) ~= "string" then
					uid = InstantEngine.lastUid()
				end
				if type(uid) == "string" then
					return InstantEngine.deliver(uid, function()
						return shouldCancelSteal(instantPlayer)
					end)
				end
				return saeApi.SafeCarry.LineDropHome(instantPlayer)
			end)
			saeApi.SafeCarry.RelayHome = saeApi.SafeCarry.InstantHome

			saeApi.SafeCarry.InstantTPRun = CTN_NO_VIRTUALIZE(function(instantEgg, instantGen)
				local instantUid = type(instantEgg) == "table" and instantEgg.Uid or nil
				if type(instantUid) ~= "string" then
					return false
				end
				return InstantEngine.instantTPRun(instantUid, function()
					return shouldCancelSteal(instantGen)
				end)
			end)

			saeApi.SafeCarry.InstantStealRun = CTN_NO_VIRTUALIZE(function(instantEgg, instantGen)
				local instantUid = type(instantEgg) == "table" and instantEgg.Uid or nil
				if type(instantUid) ~= "string" then
					return false
				end
				return InstantEngine.instantSteal(instantUid, function()
					return shouldCancelSteal(instantGen)
				end)
			end)

			local deliverOnce = CTN_NO_VIRTUALIZE(function(deliverPlayer)
				local antiGuard = saeApi.AntiGuard

				if antiGuard.Enabled and not (saeApi.SafeCarry.StopMode or saeApi.SafeCarry.Teleport) then
					local startWait = 0

					while not antiGuard.Busy and startWait < 1 and not shouldCancelSteal(deliverPlayer) do
						str2 = "Waiting for Anti Guard to start"
						startWait += RunService.Heartbeat:Wait()
					end

					local busy = antiGuard.Busy
					local busyWait = 0

					while antiGuard.Busy and busyWait < 30 and not shouldCancelSteal(deliverPlayer) do
						str2 = "Anti Guard is slipping past the guard"
						busyWait += RunService.Heartbeat:Wait()
					end

					if busy then
						local holdWait = 0
						local idleSettle = 0

						while holdWait < 10 and not shouldCancelSteal(deliverPlayer) do
							local ragdolled = isRagdolled()
							local ok, result = pcall(saeApi.Steal.HeldByMe)
							ok = ok and result == true
							local flag3 = not ragdolled
							if flag3 and not ok then
								break
							end

							if flag3 and ok and not antiGuard.Busy then
								idleSettle += RunService.Heartbeat:Wait()
								if not (idleSettle >= (saeApi.SafeCarry.Teleport and 0.1 or 0.3)) then
									continue
								end
								break
							end

							str2 = ragdolled and "The guard hit you, waiting until you can move" or "Waiting for Anti Guard to finish"
							holdWait += RunService.Heartbeat:Wait()
							idleSettle = 0
						end

						local ok, result = pcall(saeApi.Steal.HeldByMe)

						if ok and not result then
							saeApi.Steal.Carrying = false
						end

						local safeCarry = saeApi.SafeCarry
						local stealHomePos = stealHome()
						local riseTargetY = not (safeCarry.Teleport or safeCarry.StopMode) and stealHomePos and safeCarry.Enabled and safeCarry.CarryStyle ~= "Walk" and safeCarry.Height > 0.5 and stealHomePos.Y + safeCarry.Height or nil
						local riseProgress = (safeCarry.Teleport or safeCarry.StopMode) and 0.7 or 0

						while riseProgress < 0.8 and saeApi.Steal.Carrying and not shouldCancelSteal(deliverPlayer) do
							str2 = riseProgress < 0.6 and "Anti Guard done, rising up" or "Anti Guard done, getting ready"
							local carryRoot = saeApi.Root()

							if carryRoot and riseTargetY then
								local riseDeltaY = riseTargetY - carryRoot.Position.Y
								local riseVelocity = riseProgress < 0.6 and math.clamp(riseDeltaY / math.max(0.6 - riseProgress, 0.1), -120, 120) or math.clamp(riseDeltaY / 0.2, -30, 30)

								pcall(drivePartVelocity, carryRoot, Vector3.new(0, riseVelocity, 0))
							end

							riseProgress += RunService.Heartbeat:Wait()
						end

						local ok2, result2 = pcall(saeApi.Steal.HeldByMe)

						if ok2 and not result2 then
							saeApi.Steal.Carrying = false
						else
							saeApi.SafeCarry.SlowUntil = os.clock() + 2
						end
					end
				end

				local handCheckTimer = 0

				while not saeApi.Steal.Carrying and handCheckTimer < carryTimeout and not shouldCancelSteal(deliverPlayer) do
					str2 = "Checking the egg in hand"
					handCheckTimer += RunService.Heartbeat:Wait()
				end

				if not saeApi.Steal.Carrying then
					str2 = "The egg is gone, staying to look for it"
					local retaken = (saeApi.SafeCarry.Teleport and saeApi.SafeCarry.Regrab(deliverPlayer, nil, true)) or chaseAndGrabEgg(deliverPlayer)

					if not retaken then
						str2 = "The egg is gone"
						return false
					end

					if saeApi.SafeCarry.Teleport then
						saeApi.ClearClones()
						str2 = "Egg retaken, carrying it home"
						return saeApi.SafeCarry.InstantHome(deliverPlayer)
					end
				end

				if saeApi.SafeCarry.Relay or saeApi.SafeCarry.Teleport then
					saeApi.ClearClones()
					return saeApi.SafeCarry.RelayHome(deliverPlayer)
				end

				if saeApi.SafeCarry.LineDrop then
					return saeApi.SafeCarry.LineDropHome(deliverPlayer)
				end

				if saeApi.SafeCarry.Enabled then
					return saeApi.SafeCarry.Home(deliverPlayer)
				end
				local homeTargetPos = stealHome()
				local homeRoot = saeApi.Root()
				if not homeTargetPos or not homeRoot then
					return false
				end
				local cruiseY = math.max(homeRoot.Position.Y, homeTargetPos.Y) + carryHeightOffset

				local function priorityStatus()
					if guardClaim.Uid and guardClaim.Freed and saeApi.Steal.Carrying then
						return "priority"
					end
					return nil
				end

				local flag3 = true
				local dropRetryCount = 0

				while true do
					local loopRoot = saeApi.Root()

					if not loopRoot then
						return false
					else
						str2 = "Flying home"
						local position = loopRoot.Position
						local waypointY = math.max(cruiseY, position.Y)
						local moveOk, moveStatus = moveToPoint(Vector3.new(position.X + (homeTargetPos.X - position.X) * 0.25, position.Y + (waypointY - position.Y) * 0.7, position.Z + (homeTargetPos.Z - position.Z) * 0.25), deliverPlayer, flag3, nil, nil, priorityStatus)

						if moveOk then
							moveOk, moveStatus = moveToPoint(Vector3.new(homeTargetPos.X, waypointY, homeTargetPos.Z), deliverPlayer, flag3, nil, nil, priorityStatus)
						end

						if moveOk then
							moveOk, moveStatus = moveToPoint(homeTargetPos, deliverPlayer, flag3, nil, nil, priorityStatus)
						end

						if moveOk then
							local character = localPlayer.Character
							character = character and character:FindFirstChildOfClass("Humanoid")

							if character then
								character.PlatformStand = false
							end

							task.wait(0.2)
							if not saeApi.Steal.Carrying then
								str2 = "Arrived without the egg"
								return false
							end
							local eggState = tbl.EggState

							if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
								pcall(eggState.DropFieldEgg, "PlayerRequest")
							end

							return true
						end

						if moveStatus == "priority" then
							local uid2 = guardClaim.Uid
							local freed = guardClaim.Freed
							local bestEggRecord = guardClaim
							guardClaim.Uid = nil
							bestEggRecord.Freed = nil
							local swapRoot = saeApi.Root()
							if not swapRoot or not uid2 or not freed then
								return false
							end

							if (freed - swapRoot.Position).Magnitude <= maxRunSpeed * claimRange then
								str2 = "Best egg fell nearby, swapping eggs"
								local eggState = tbl.EggState

								if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
									pcall(eggState.DropFieldEgg, "PlayerRequest")
								end

								local swapCarryTimer = 0

								while saeApi.Steal.Carrying and swapCarryTimer < 1 do
									swapCarryTimer += RunService.Heartbeat:Wait()
								end

								if not chaseAndGrabEgg(deliverPlayer, uid2) then
									return false
								end
							else
								str2 = "Best egg fell far away, riding a guard hit to it"
								if not strikeGuardThenChase(deliverPlayer, uid2, freed) then
									return false
								end
							end

							local postSwapRoot = saeApi.Root()
							dropRetryCount = 0

							if postSwapRoot then
								cruiseY = math.max(postSwapRoot.Position.Y, homeTargetPos.Y) + carryHeightOffset
							end

							continue
						end

						if moveStatus == "dropped" and dropRetryCount < huge then
							dropRetryCount += 1
							if not chaseAndGrabEgg(deliverPlayer) then
								return false
							end
							continue
						end

						break
					end
				end

				return false
			end)

			local deliverAttempt = CTN_NO_VIRTUALIZE(function(deliveryEgg)
				local sc = saeApi.SafeCarry
				local A = saeApi.Analyzer
				local mode = saeApi.Method.Current()
				local island = A.Island()
				pcall(A.Begin, mode, { mode })
				saeApi.Tune.Apply()
				if sc.Teleport and not saeApi.AntiGuard.Enabled then
					sc.HopGap = math.max(0.05, (tonumber(sc.HopGap) or 0.1) * 0.6)
					sc.DirectMargin = math.max(0.6, math.min(tonumber(sc.DirectMargin) or 1.2, 0.9))
				end
				A.Event("tune", string.format("hop %.2f every %.2fs, walk %.2f", saeApi.Tune.HopRatio, saeApi.Tune.HopGap, saeApi.Tune.Ratio))

				local attemptAt = os.clock()
				A.Event("attempt", mode)
				local okCall, callResult = pcall(deliverOnce, deliveryEgg)
				pcall(saeApi.CarryCap.Off)

				if saeApi.CameraFrozen then
					local cam = workspace.CurrentCamera
					local savedType = saeApi.CameraFrozen
					saeApi.CameraFrozen = nil

					if cam then
						pcall(function()
							cam.CameraType = savedType
						end)
					end
				end
				local ok = okCall and callResult == true

				if not okCall then
					A.Event("error", tostring(callResult))
				end

				local rejected = sc.LastFailed >= attemptAt
				local relocated = A.RelocateAt >= attemptAt
				local cancelled = shouldCancelSteal(deliveryEgg)
				local reason

				if ok then
					reason = "delivered with " .. mode
				elseif rejected then
					reason = "server rejected the delivery"
					sc.DirectMargin = math.min((tonumber(sc.DirectMargin) or 1.2) + 0.3, 3)
					A.Event("margin", sc.DirectMargin)
				elseif relocated then
					reason = "server moved the player back"
				elseif cancelled then
					reason = "cancelled"
				else
					reason = "the egg was lost on the way"
				end

				if ok or rejected or relocated or not cancelled then
					A.Record(island, mode, ok)
					saeApi.Tune.Learn(mode, island, ok, rejected or relocated)
				end

				if ok then
					sc.DirectMargin = math.max((sc.Teleport and not saeApi.AntiGuard.Enabled) and 0.6 or 1.0, (tonumber(sc.DirectMargin) or 1.2) - 0.05)
				end

				pcall(A.Finish, ok, reason)
				return ok
			end)

			saeApi.SafeCarry.DeliverCarried = function(cancelFn)
				if saeApi.ExternalCancel or saeApi.Steal.Active then
					return false
				end
				if not saeApi.ClaimMovement("steal") then
					return false
				end
				local token = {}
				saeApi.ExternalCancel = { Token = token, Cancel = cancelFn }
				saeApi.Steal.Active = true
				if saeApi.Treadmill.Riding or saeApi.OnBelt() then
					saeApi.ExitBelt()
				end
				saeApi.HoldBelt()
				local ok, delivered = pcall(deliverAttempt, token)
				pcall(stopTeleport)
				saeApi.Steal.Active = false
				saeApi.Steal.LastFinishedAt = os.clock()
				saeApi.ExternalCancel = nil
				saeApi.ReleaseMovement("steal")
				return ok and delivered == true
			end

			local formatCompactNumber = CTN_NO_VIRTUALIZE(function(numValue)
				local scaledNumber = tonumber(numValue) or 0
				local unitSuffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local suffixIndex = 1

				while math.abs(scaledNumber) >= 1000 and suffixIndex < #unitSuffixes do
					scaledNumber /= 1000
					suffixIndex += 1
				end

				return string.format(suffixIndex == 1 and "%.0f%s" or "%.2f%s", scaledNumber, unitSuffixes[suffixIndex])
			end)

			local describeEgg = CTN_NO_VIRTUALIZE(function(eggInfo)
				if not eggInfo then
					return "None"
				end
				local format = string.format
				local str3 = tostring(eggInfo.Category)
				local eggScale = tonumber(eggInfo.Scale) or 0
				local tostring = tostring
				local areaId = eggInfo.AreaId
				local baseDesc = format("%s  %.2fx  |  value %s  |  %s", str3, eggScale, formatCompactNumber(eggInfo.Value), tostring(areaId))
				local str4

				if eggInfo.State == "Dropped" then
					str4 = baseDesc .. "  |  dropped"
				elseif eggInfo.State == "Carried" then
					str4 = baseDesc .. "  |  carried by a player"
				else
					str4 = baseDesc
				end

				return str4
			end)

			local flag3 = false
			local stealRetryInterval = 0.5
			local stealCooldown = 0.6
			local nextScanAt = 0
			local nextIdleAt = 0

			local runSteal = CTN_NO_VIRTUALIZE(function()
				local stealGen = stealGeneration
				saeApi.Steal.Active = true

				saeApi.Steal.Carrying = saeApi.Steal.Carrying == true

				if not saeApi.Steal.Carrying then
					saeApi.Steal.CarryUid = nil
				end

				local eggList = buildStealList(false, true)
				local targetEgg = nil
				local carriedEgg = nil
				local lastSkip = nil

				for _, eggEntry in ipairs(eggList) do
					if eggEntry.State == "Carried" then
						carriedEgg = carriedEgg or eggEntry
					else
						local unsafeReason = saeApi.SafeCarry.Unsafe(eggEntry)

						if unsafeReason then
							lastSkip = lastSkip or unsafeReason
						else
							targetEgg = eggEntry
							break
						end
					end
				end

				local candidateEggs = { targetEgg }
				uid = targetEgg and targetEgg.Uid or nil
				saeApi.Steal.Wanted = targetEgg ~= nil
				str = describeEgg(targetEgg)

				if carriedEgg then
					str ..= "  |  watching " .. tostring(carriedEgg.Category)
				end

				if not targetEgg then
					saeApi.Steal.Active = false
					lastSkip = lastSkip or saeApi.SafeCarry.LastSkip
					saeApi.SafeCarry.LastSkip = nil
					str2 = carriedEgg and "Best egg is carried, waiting for it" or lastSkip and "Skipped: " .. lastSkip or "No egg matches"
					return false
				end

				if not saeApi.ClaimMovement("steal") then
					saeApi.Steal.Active = false
					str2 = "Waiting for Auto Place"
					return false
				end

				if saeApi.Treadmill.Riding or saeApi.OnBelt() then
					saeApi.ExitBelt()
				end

				flag3 = true
				saeApi.HoldBelt()

				saeApi.GoMethod.Pick(targetEgg)

				if (saeApi.SafeCarry.Teleport or saeApi.SafeCarry.InstantSteal or saeApi.SafeCarry.Yslem) and saeApi.GoMethod.Active() ~= "Semi TP" then
					local isInstantSteal = saeApi.SafeCarry.InstantSteal == true
					local isYslem = saeApi.SafeCarry.Yslem or saeApi.SafeCarry.InstantSteal or saeApi.SafeCarry.Teleport or saeApi.Method.Current() == "Blatant" or saeApi.Method.Current() == "Instant Steal"
					if isYslem then
						saeApi.ShowStealCover(saeApi.GetEggPetName(targetEgg))
					end
					local instantOk, instantDelivered = pcall(function()
						if isInstantSteal then
							return saeApi.SafeCarry.InstantStealRun(targetEgg, stealGen)
						else
							return saeApi.SafeCarry.InstantTPRun(targetEgg, stealGen)
						end
					end)
					if isYslem then
						saeApi.HideStealCover()
					end
					stopTeleport()
					saeApi.Steal.Active = false
					saeApi.Steal.LastFinishedAt = os.clock()
					if not instantDelivered and (saeApi.Steal.Carrying or (type(EggState) == "table" and type(EggState.ReadCarryState) == "function" and EggState.ReadCarryState().IsCarrying)) then
						for _ = 1, 8 do
							if type(EggState) == "table" and type(EggState.DropFieldEgg) == "function" then
								pcall(EggState.DropFieldEgg, "PlayerRequest")
							end
							task.wait(0.2)
							if not (type(EggState) == "table" and type(EggState.ReadCarryState) == "function" and EggState.ReadCarryState().IsCarrying) then
								break
							end
						end
					end
					local methodName = isInstantSteal and "Instant Steal" or (isYslem and "Blatant" or "Instant TP")
					if not instantOk then
						str2 = methodName .. " error: " .. tostring(instantDelivered)
					else
						str2 = instantDelivered and "Delivered" or str2
					end
					if uid then
						local finishedRecord = forcedQueue[uid]
						if finishedRecord and finishedRecord.Once then
							forcedQueue[uid] = nil
						end
						uid = nil
					end
					guardClaim.Uid = nil
					guardClaim.Freed = nil
					guardClaim.Token = nil

					if str2 == "Delivered" and not saeApi.IsNight() then
						saeApi.Movement.StealFirst = true
					end

					if not saeApi.Steal.Wanted then
						nextIdleAt = os.clock() + stealCooldown
					end

					saeApi.ReleaseMovement("steal")
					flag2 = false
					scheduler.Wake()
					return true
				end

				local function finishSteal(statusMessage)
					str2 = statusMessage
					local reachedTarget = flyAndGrabEgg(targetEgg, stealGen)
					local flag4 = false
					local str3 = nil

					if reachedTarget then
						if waitForCorrectEgg(targetEgg.Uid, stealGen) then
							flag4 = deliverAttempt(stealGen)
							str3 = nil
						else
							str3 = str2
						end
					end

					stopTeleport()
					saeApi.Steal.Active = false
					saeApi.Steal.LastFinishedAt = os.clock()
					str3 = flag4 and "Delivered" or str3
					local str4

					if str3 then
						str4 = str3
					else
						str4 = reachedTarget and "Run ended" or "That egg would not come free"
					end

					str2 = str4
					return true
				end

				local playerRoot = saeApi.Root()
				local position = typeof(targetEgg.CFrame) == "CFrame" and targetEgg.CFrame.Position or nil

				if playerRoot and position then
					local flag4 = (position - playerRoot.Position).Magnitude <= teleportSnapDistance
					local areaId = targetEgg.AreaId
					local flag5 = localPlayer:GetAttribute("AreaId") == areaId
					local semiRoute = false
					pcall(function()
						if saeApi.GoMethod.Active() == "Semi TP" and saeApi.SafeCarry.Enabled and saeApi.SafeCarry.Approach == "Run" then
							semiRoute = true
						end
					end)
					if (flag4 or flag5) and not semiRoute then
						return (finishSteal("Target is right here, taking it"))
					end
				end

				if saeApi.SafeCarry.Enabled and saeApi.SafeCarry.Approach == "Run" then
					local runToResult = saeApi.SafeCarry.RunTo(targetEgg, stealGen)
					local semiTrip = saeApi.SemiTrip == true
					saeApi.SemiTrip = false
					local function semiNote(msg)
						local list = LinkhiveLib.SemiLog
						if semiTrip and list then
							list[#list + 1] = string.format("%.1f %s", os.clock() % 1000, msg)
						end
					end
					semiNote("RunTo returned " .. tostring(runToResult) .. ", carrying=" .. tostring(saeApi.Steal.Carrying) .. ", " .. tostring(str2))
					local flag4, runFailReason

					if runToResult then
						saeApi.SemiSlowRun = semiTrip and saeApi.GoMethod.Active() == "Semi TP" and saeApi.SemiFreeze ~= false
						if waitForCorrectEgg(targetEgg.Uid, stealGen) then
							local redoEgg = targetEgg
							local redos = 0
							while true do
								local attemptAt = os.clock()
								flag4 = deliverAttempt(stealGen)
								saeApi.SemiSlowRun = nil
								if flag4 or redos >= 3 or (saeApi.EggFarAt or 0) < attemptAt or not saeApi.EggFarPos or shouldCancelSteal(stealGen) then
									break
								end
								redos += 1
								local copied, copy = pcall(table.clone, redoEgg)
								redoEgg = copied and copy or redoEgg
								redoEgg.CFrame = CFrame.new(saeApi.EggFarPos)
								saeApi.EggFarAt = nil
								str2 = "Semi TP: the egg moved too far away, teleporting to it again"
								local again = saeApi.SafeCarry.RunTo(redoEgg, stealGen)
								saeApi.SemiTrip = false
								if not again or not waitForCorrectEgg(targetEgg.Uid, stealGen) then
									break
								end
								saeApi.SemiSlowRun = semiTrip and saeApi.GoMethod.Active() == "Semi TP" and saeApi.SemiFreeze ~= false
							end
							runFailReason = nil
						else
							runFailReason = str2
							flag4 = false
						end
					else
						nextAttemptByUid[targetEgg.Uid] = os.clock() + attemptCooldown
						runFailReason = nil
						flag4 = false
					end

					if LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen() then
						saeApi.SemiFrozen = false
						pcall(LinkhiveLib.ReleaseCamera)
					end
					saeApi.SemiLaneZ = nil
					saeApi.SemiStop = nil
					saeApi.SemiAtDrop = false
					saeApi.SemiSlowRun = nil
					saeApi.SemiLand = nil
					saeApi.SemiHome = nil
					semiNote("delivery " .. (flag4 and "DONE" or "NOT done") .. ", " .. tostring(runFailReason or str2))
					local instantEngine = saeApi.InstantEngine
					if flag4 and saeApi.SafeCarry.InstantSteal and instantEngine and instantEngine.goTreadmill then
						pcall(instantEngine.goTreadmill, function()
							return shouldCancelSteal(stealGen)
						end)
					end
					if semiTrip then
						if flag4 then
							saeApi.SemiFails = 0
						else
							saeApi.SemiFails = (saeApi.SemiFails or 0) + 1
							local untilAt = os.clock() + 1.5
							while os.clock() < untilAt and not shouldCancelSteal(stealGen) do
								RunService.Heartbeat:Wait()
							end
						end
					end
					if saeApi.GoMethod.Active() == "Semi TP" then
						if flag4 then
							saeApi.SemiHintFails = 0
							saeApi.SemiResetDone = false
						elseif not shouldCancelSteal(stealGen) then
							local why = tostring(runFailReason or str2 or "unknown")
							if not saeApi.SemiResetDone then
								saeApi.SemiResetDone = true
								if LinkhiveLib.Banner then
									pcall(LinkhiveLib.Banner, string.format("Semi TP failed (%s). Going back to the front", why), 5)
								end
								local engine = saeApi.InstantEngine
								if engine and engine.returnFront then
									pcall(engine.returnFront, function()
										return shouldCancelSteal(stealGen)
									end)
								end
							else
								saeApi.SemiHintFails = (saeApi.SemiHintFails or 0) + 1
								if os.clock() - (saeApi.SemiHintAt or 0) > 8 and LinkhiveLib.Banner then
									saeApi.SemiHintAt = os.clock()
									pcall(LinkhiveLib.Banner, string.format("Semi TP failed again (%s). Turn Auto Steal OFF, then ON again", why), 7)
								end
							end
						end
					end
					stopTeleport()
					saeApi.Steal.Active = false
					saeApi.Steal.LastFinishedAt = os.clock()
					str2 = flag4 and "Delivered" or runFailReason or (runToResult and "Run ended" or "That egg would not come free")
					return true
				end

				local priorityEggList = buildStealList(true)
				local str3 = "FirstAreaEgg_" .. tostring(localPlayer.UserId)
				local filteredEggs = {}

				for _, scannedEgg in ipairs(priorityEggList) do
					if isGuardSleeping(scannedEgg) or type(scannedEgg.Uid) == "string" and string.sub(scannedEgg.Uid, 1, #str3) == str3 then
						table.insert(filteredEggs, scannedEgg)
					end
				end

				if #filteredEggs ~= 0 then
					priorityEggList = filteredEggs
				end

				local closestEgg, closestDist = nearestNodeTo(priorityEggList)

				if not closestEgg then
					saeApi.Steal.Active = false
					str2 = "No egg matches"
					return false
				end

				if closestEgg.Uid == targetEgg.Uid then
					return (finishSteal("Target is the closest egg, taking it"))
				end
				local _, guardHitPos = guardStrikePoint(closestEgg)
				local sleepingEgg

				if guardHitPos and playerRoot then
					local ipairsIter, ipairsState, ipairsControl = ipairs(priorityEggList)
					local huge3 = math.huge
					sleepingEgg = closestEgg

					for _, nearbyEgg in ipairsIter, ipairsState, ipairsControl do
						local position2 = typeof(nearbyEgg.CFrame) == "CFrame" and nearbyEgg.CFrame.Position or nil

						if nearbyEgg.Uid ~= targetEgg.Uid and nearbyEgg.AreaId == closestEgg.AreaId and position2 then
							local magnitude = (position2 - playerRoot.Position).Magnitude

							if snapDistance < (position2 - guardHitPos).Magnitude then
								magnitude += snapDistance
							end

							if magnitude < huge3 then
								huge3 = magnitude
								sleepingEgg = nearbyEgg
							end
						end
					end
				else
					sleepingEgg = closestEgg
				end

				str2 = string.format("Sleeping guard egg %d studs away", math.floor(closestDist + 0.5))

				if not sleepingEgg then
					saeApi.Steal.Active = false
					str2 = "No egg matches"
					return false
				end

				local holdOk, holdHandle = secureEgg(sleepingEgg, stealGen, false, candidateEggs[1])
				if not holdOk then
					saeApi.Steal.Active = false
					return false
				end
				local uid2 = nil
				local uid3 = targetEgg.Uid
				local candidateIndex = 0

				while true do
					if holdHandle and not shouldCancelSteal(stealGen) then
						str2 = "Holding for the guard hit"

						if awaitLanding(stealGen, holdHandle, function(heldEgg)
							if not uid2 and guardClaim.Uid and guardClaim.Freed then
								uid2 = guardClaim.Uid
								heldEgg.Destination = guardClaim.Freed + Vector3.new(0, 3, 0)
								local fallenEggRecord = guardClaim
								guardClaim.Uid = nil
								fallenEggRecord.Freed = nil
								str2 = "Best egg fell, jumping to it instead"
							end
						end) then
							candidateIndex += 1

							if uid2 then
								uid3 = uid2
								chaseAndGrabEgg(stealGen, uid2)
								break
							else
								local nextCandidate = candidateEggs[candidateIndex]
								local holdOk2
								holdOk2, holdHandle = secureEgg(nextCandidate, stealGen, true, candidateEggs[candidateIndex + 1])

								if holdOk2 then
									if nextCandidate and type(nextCandidate.Uid) == "string" then
										uid3 = nextCandidate.Uid
									end

									continue
								end
							end
						end
					end

					break
				end

				if not waitForCorrectEgg(uid3, stealGen) then
					local savedStatus = str2
					stopTeleport()
					saeApi.Steal.Active = false
					saeApi.Steal.LastFinishedAt = os.clock()
					str2 = savedStatus
					return true
				end

				local deliverResult = deliverAttempt(stealGen)
				stopTeleport()
				saeApi.Steal.Active = false
				saeApi.Steal.LastFinishedAt = os.clock()
				str2 = deliverResult and "Delivered" or "Run ended"
				return true
			end)

			local eggState = tbl.EggState

			if type(eggState) == "table" then
				for _, eggEventName in ipairs({ "FieldRefreshed", "FieldShifted", "FieldGone", "SnapshotRefreshed" }) do
					local eggSignal = eggState[eggEventName]

					if type(eggSignal) == "table" and type(eggSignal.Connect) == "function" then
						local ok, result = pcall(eggSignal.Connect, eggSignal, function()
							scheduler.Wake()
						end)

						if ok and result then
							addCleanup(function()
								pcall(function()
									result:Disconnect()
								end)
							end)
						end
					end
				end
			end

			scheduler.Add(CTN_NO_VIRTUALIZE(function()
				if not saeApi.Toggle(stealToggleRef, false) and next(forcedQueue) == nil then
					return false
				end
				local nightDeadline, fieldPhase, phaseNow = computeNextReset()

				if nightDeadline then
					if fieldPhase == "night" then
						resetSnapshot()
					end

					saeApi.Movement.StealFirst = true
					saeApi.Steal.Wanted = false

					if flag2 then
						stealGeneration += 1
						saeApi.Steal.Active = false
						stopTeleport()
						saeApi.StopWalking()
					end

					local phaseSecondsLeft = math.max(0, math.ceil(nightDeadline - phaseNow))

					if fieldPhase == "wall" then
						str2 = string.format("Field wall up, %ds", phaseSecondsLeft)
					else
						str2 = string.format("Night, going again in %ds", phaseSecondsLeft)
					end

					return false
				end

				if priorUids and snapshotDeadline == math.huge then
					snapshotDeadline = os.clock() + resetDelay
				end

				if flag2 then
					return true
				end

				if isSnapshotSatisfied() then
					str2 = "Night over, waiting for the field to reset"
					scheduler.Wake()
					return false
				end

				local stealFirst = saeApi.Movement.StealFirst
				local owner = saeApi.Movement.Owner
				local flag6 = saeApi.Movement.PlaceWanted and not stealFirst

				if not flag6 then
					flag6 = owner ~= nil and owner ~= "steal" and owner ~= "treadmill" and owner ~= "scramble"
				end

				if flag6 then
					if os.clock() >= nextScanAt then
						nextScanAt = os.clock() + stealRetryInterval
						local ok, result = pcall(buildStealList, false, false)
						ok = ok and type(result) == "table" and result[1] ~= nil
						saeApi.Steal.Wanted = ok

						if ok then
							saeApi.Movement.StealFirst = true
						end
					end

					if saeApi.Steal.Wanted then
						local tostring = tostring
						owner = owner or "Auto Place"
						str2 = "Egg found, waiting for " .. tostring(owner) .. " to stop"
					else
						str2 = "Waiting for " .. tostring(owner or "Auto Place")
					end

					return true
				end

				if os.clock() < nextIdleAt then
					return true
				end
				saeApi.Movement.StealFirst = false
				flag2 = true

				task.spawn(function()
					local ok = pcall(runSteal)

					if flag3 then
						flag3 = false
						saeApi.ReleaseBelt()
					end

					if not ok then
						stopTeleport()
						saeApi.Steal.Active = false
					end

					local finishedUid = uid
					uid = nil
					local finishedRecord = finishedUid and forcedQueue[finishedUid]

					if finishedRecord and finishedRecord.Once then
						forcedQueue[finishedUid] = nil
					end

					local bestEggRecord2 = guardClaim
					local bestEggRecord3 = guardClaim
					guardClaim.Uid = nil
					bestEggRecord2.Freed = nil
					bestEggRecord3.Token = nil

					if str2 == "Delivered" and not saeApi.IsNight() then
						saeApi.Movement.StealFirst = true
					end

					if not saeApi.Steal.Wanted then
						nextIdleAt = os.clock() + stealCooldown
					end

					saeApi.ReleaseMovement("steal")
					flag2 = false
					scheduler.Wake()
				end)

				return true
			end))
		end

		stealToggleRef = autoStealToggle

		stopSteal = CTN_NO_VIRTUALIZE(function()
			stealGeneration += 1
			table.clear(nextAttemptByUid)
			saeApi.Steal.Active = false
			saeApi.Steal.Wanted = false
			local stealToggleOn = saeApi.Toggle(stealToggleRef, false)
			saeApi.Shield("steal", stealToggleOn)
			if not stealToggleOn and LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen() then
				saeApi.SemiFrozen = false
				pcall(LinkhiveLib.ReleaseBackHome, saeApi.SemiHome)
			end

			if not stealToggleOn then
				saeApi.Movement.StealFirst = false
				table.clear(forcedQueue)
				table.clear(priorityUids)
				table.clear(cancelledUids)
			end

			stopTeleport()
			saeApi.StopWalking()
			scheduler.Wake()
		end)

		do
			local function resetStealState()
				stealGeneration += 1
				saeApi.Steal.Active = false
				pcall(saeApi.HideStealCover)
				if LinkhiveLib.IsSemiFrozen and LinkhiveLib.IsSemiFrozen() then
					saeApi.SemiFrozen = false
					pcall(LinkhiveLib.ReleaseBackHome, saeApi.SemiHome)
				end
				stopTeleport()
				saeApi.StopWalking()
			end

			local function isStealToggleOn()
				return saeApi.Toggle(stealToggleRef, false) == true
			end

			saeApi.CancelSteal = function(cancelledUid)
				if type(cancelledUid) ~= "string" then
					return
				end
				pcall(saeApi.HideStealCover)
				forcedQueue[cancelledUid] = nil
				priorityUids[cancelledUid] = nil
				cancelledUids[cancelledUid] = true

				if flag2 and uid == cancelledUid then
					resetStealState()
				end

				scheduler.Wake()
			end

			saeApi.StealQueue = function()
				local queueUids = {}

				for k in pairs(forcedQueue) do
					table.insert(queueUids, k)
				end

				table.sort(queueUids, function(uidA, uidB)
					local at = forcedQueue[uidA].At
					local at2 = forcedQueue[uidB].At
					if at ~= at2 then
						return at < at2
					end
					return uidA < uidB
				end)

				return queueUids
			end

			saeApi.PrioritizeSteal = function(priorityUid)
				if type(priorityUid) ~= "string" or isNightPending() then
					return
				end
				local minAt = 0

				for _, queueRecord in pairs(forcedQueue) do
					if queueRecord.At < minAt then
						minAt = queueRecord.At
					end
				end

				forcedQueue[priorityUid] = { At = minAt - 1, Once = false }
				cancelledUids[priorityUid] = nil
				nextAttemptByUid[priorityUid] = nil

				if isStealToggleOn() and flag2 and not saeApi.Steal.Carrying and uid ~= priorityUid then
					resetStealState()
				end

				scheduler.Wake()
			end

			saeApi.MoveInPlan = function(movedUid, moveDir)
				if type(movedUid) ~= "string" or moveDir ~= -1 and moveDir ~= 1 or isNightPending() then
					return
				end
				local stealPlan = saeApi.StealPlan()
				local planIndex = table.find(stealPlan, movedUid)
				local newPlanIndex = planIndex and planIndex + moveDir
				if not newPlanIndex or newPlanIndex < 1 or newPlanIndex > #stealPlan then
					return
				end
				table.remove(stealPlan, planIndex)
				table.insert(stealPlan, newPlanIndex, movedUid)
				local maxChangedIndex = math.max(planIndex, newPlanIndex)

				for i, planUid in ipairs(stealPlan) do
					if i <= maxChangedIndex or forcedQueue[planUid] then
						local planRecord = forcedQueue[planUid]

						if planRecord then
							planRecord.At = i
						else
							forcedQueue[planUid] = { At = i, Once = false }
						end

						cancelledUids[planUid] = nil
					end
				end

				if flag2 and not saeApi.Steal.Carrying and uid and stealPlan[1] ~= uid then
					resetStealState()
				end

				scheduler.Wake()
			end

			saeApi.StealPlan = function()
				if not saeApi.Toggle(stealToggleRef, false) or saeApi.IsNight() then
					return {}, nil
				end
				local planUids = {}

				if uid then
					table.insert(planUids, uid)
				end

				local ok, result = pcall(buildStealList, false, true)

				if ok and type(result) == "table" then
					for _, planEgg in ipairs(result) do
						if planEgg.Uid ~= uid then
							table.insert(planUids, planEgg.Uid)
						end
					end
				end

				return planUids, uid
			end

			saeApi.SetPriority = function(setPriorityUid, priorityOn)
				if priorityOn then
					saeApi.PrioritizeSteal(setPriorityUid)
				else
					saeApi.CancelSteal(setPriorityUid)
				end
			end

			saeApi.ResortSteal = function()
				if flag2 and not saeApi.Steal.Carrying and uid and not forcedQueue[uid] then
					local ok, result = pcall(buildStealList, false, true)

					if ok and type(result) == "table" then
						local firstAvailableEgg = nil

						for _, resortEgg in ipairs(result) do
							if resortEgg.State ~= "Carried" then
								firstAvailableEgg = resortEgg
								break
							else
								firstAvailableEgg = nil
							end
						end

						if not firstAvailableEgg or firstAvailableEgg.Uid ~= uid then
							resetStealState()
						end
					end
				end

				scheduler.Wake()
			end

			saeApi.StealNow = function(stealNowUid, stealOnce)
				if type(stealNowUid) ~= "string" or isNightPending() then
					return
				end

				if not forcedQueue[stealNowUid] then
					local maxAt = 0

					for _, nowRecord in pairs(forcedQueue) do
						if maxAt < nowRecord.At then
							maxAt = nowRecord.At
						end
					end

					forcedQueue[stealNowUid] = { At = maxAt + 1, Once = stealOnce == true }
				end

				cancelledUids[stealNowUid] = nil
				nextAttemptByUid[stealNowUid] = nil
				local flag3 = isStealToggleOn() and flag2 and not saeApi.Steal.Carrying and uid ~= stealNowUid

				if flag3 then
					flag3 = not (uid and forcedQueue[uid])
				end

				if flag3 then
					resetStealState()
				end

				scheduler.Wake()
			end
		end

		addCleanup(function()
			saeApi.GodMode(false)
			saeApi.ReleaseMovement("steal")
			stopTeleport()
		end)

		saeApi.UiQueue = {}

		saeApi.UiDefer = function(uiCallback)
			table.insert(saeApi.UiQueue, uiCallback)
		end

		saeApi.Notify = function(notifyTitle, notifyText)
			if type(v) == "table" and type(v.Notify) == "function" then
				pcall(v.Notify, notifyTitle, notifyText, 5)
			end
		end

		local flushUiQueue = CTN_NO_VIRTUALIZE(function()
			local uiQueue = saeApi.UiQueue
			if #uiQueue == 0 then
				return
			end
			saeApi.UiQueue = {}

			for _, queuedCallback in ipairs(uiQueue) do
				pcall(queuedCallback)
			end
		end)

		local connection = RunService.Heartbeat:Connect(flushUiQueue)

		addCleanup(function()
			pcall(function()
				connection:Disconnect()
			end)
		end)

		saeApi.Rift = { Requirements = {}, At = 0, Busy = false, Next = 0, Handles = {}, Restart = {} }

		saeApi.RiftOn = function(riftKey)
			local riftHandle = saeApi.Rift.Handles[riftKey]
			return riftHandle ~= nil and saeApi.Toggle(riftHandle, false) == true
		end

		do
			local riftCooldown = 8

			local findAssetEntry = CTN_NO_VIRTUALIZE(function(assetCategory)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag3 = type(directory) == "table" and directory[tostring(assetCategory)] or nil
				return type(flag3) == "table" and flag3 or nil
			end)

			saeApi.EggRarity = function(rarityEgg)
				local rarity = findAssetEntry(rarityEgg.AssetCategory)
				rarity = rarity and rarity.Rarity or nil
				local flag3 = type(rarity) == "table"

				if flag3 then
					flag3 = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				return flag3 or 0
			end

			saeApi.EggIncome = function(incomeEgg)
				local incomeEntry = findAssetEntry(incomeEgg.AssetCategory)
				incomeEntry = incomeEntry and tonumber(incomeEntry.EarningRate) or 0
				local incomeScale = tonumber(incomeEgg.AssetScale) or 0
				if incomeScale <= 0 then
					return 0
				end
				local baseIncome = incomeScale > 5 and (incomeScale / 5) ^ 1.2 * 19.637875755794113 or incomeScale ^ 1.85
				local mutations = tbl.Mutations
				local flag3 = type(mutations) == "table" and type(mutations.EarningsFor) == "function"
				local mutationMult = 1

				if flag3 then
					local ok
					ok, mutationMult = pcall(mutations.EarningsFor, type(incomeEgg.Mutations) == "table" and incomeEgg.Mutations or {})
					local flag4 = ok and type(mutationMult) == "number"
					local defaultMult = 1

					if not flag4 then
						mutationMult = defaultMult
					end
				end

				return incomeEntry * baseIncome * mutationMult
			end

			saeApi.RiftShortfall = function()
				local shortfallCounts = {}

				for _, requirement in ipairs(saeApi.Rift.Requirements) do
					shortfallCounts[requirement] = (shortfallCounts[requirement] or 0) + 1
				end

				if next(shortfallCounts) == nil then
					return shortfallCounts
				end
				local save2 = tbl.Save
				local flag3 = type(save2) == "table" and type(save2.Get) == "function"
				local result = nil

				if flag3 then
					local ok
					ok, result = pcall(save2.Get)
					result = ok and type(result) == "table" and result or nil
				end

				if not result then
					return {}
				end
				local equippedSet = {}
				local pairs = pairs
				local equippedAssets = result.EquippedAssets or {}

				for _, equippedAsset in pairs(equippedAssets) do
					equippedSet[equippedAsset] = true
				end

				local pairsFn = pairs
				local inventory = result.Inventory or {}

				for k, invItem in pairsFn(inventory) do
					local str3 = type(invItem) == "table" and tostring(invItem.Category) or nil
					local flag4

					if str3 then
						flag4 = (shortfallCounts[str3] or 0) > 0
					else
						flag4 = str3
					end

					flag4 = flag4 and invItem.InFuse ~= true and invItem.IsFavorite ~= true and not equippedSet[k]

					if flag4 then
						shortfallCounts[str3] = shortfallCounts[str3] - 1
					end
				end

				for k, leftCount in pairs(shortfallCounts) do
					if leftCount <= 0 then
						shortfallCounts[k] = nil
					end
				end

				return shortfallCounts
			end

			local function isAnyRiftOn()
				for k in pairs(saeApi.Rift.Handles) do
					if saeApi.RiftOn(k) then
						return true
					end
				end

				return false
			end

			scheduler.Add(function()
				local rift = saeApi.Rift
				local busy = rift.Busy

				if not busy then
					local next_ = rift.Next
					busy = os.clock() < next_
				end

				if busy or not isAnyRiftOn() then
					return false
				end
				rift.Busy = true
				rift.Next = os.clock() + riftCooldown

				task.spawn(function()
					local rfScrambleTradeInAskState = networking:FindFirstChild("RF/ScrambleTradeIn/AskState")

					if rfScrambleTradeInAskState and rfScrambleTradeInAskState:IsA("RemoteFunction") then
						local ok, result = pcall(rfScrambleTradeInAskState.InvokeServer, rfScrambleTradeInAskState)

						if ok and type(result) == "table" then
							local requirements = {}

							if result.Unlocked == true and type(result.Requirements) == "table" then
								for _, requirement in ipairs(result.Requirements) do
									table.insert(requirements, tostring(requirement))
								end
							end

							rift.Requirements = requirements
							rift.At = os.clock()
						end
					end

					rift.Busy = false
					scheduler.Wake()
				end)

				return false
			end)
		end

		local placeRuleOptions = { "Always", "Steal Idle", "After Steal", "Night Only" }
		local placeOrderOptions = { "Biggest Size", "Highest Value", "Smallest Size", "Backpack Order" }
		local selectedPlaceRule = placeRuleOptions[1]
		local selectedPlaceOrder = placeOrderOptions[2]
		local placeRaritySet = {}
		local placeSpecificSet = {}
		local placeMinValue = 0

		do
			local refreshPlaceEggs = CTN_NO_VIRTUALIZE(function()
				if type(saeApi.PlaceEggRefresh) == "function" then
					saeApi.PlaceEggRefresh()
				end
			end)

			local selectedNames = CTN_NO_VIRTUALIZE(function(selection)
				local nameList = {}

				if type(selection) == "table" then
					for k, selValue in pairs(selection) do
						k = selValue == true and type(k) == "string" and k or type(selValue) == "string" and selValue or nil

						if k then
							table.insert(nameList, k)
						end
					end
				end

				return nameList
			end)

			saeApi.PlaceEggStatusRow = autoPlaceEggSection:CreateText({ Name = "Pen Status", Text = "Pen status unknown" })

			saeApi.PlaceEggHandle = autoPlaceEggSection:CreateToggle({
				Name = "Auto Place Egg",
				Default = false,
				Callback = function()
					if type(saeApi.PlaceEggRestart) == "function" then
						saeApi.PlaceEggRestart()
					end
				end,
			})

			local placeEggHandle = saeApi.PlaceEggHandle

			autoPlaceEggSection:CreateDropdown({
				Name = "Place Egg Rule",
				Options = placeRuleOptions,
				Default = placeRuleOptions[1],
				SubOf = placeEggHandle,
				Callback = function(ruleArg)
					if table.find(placeRuleOptions, ruleArg) then
						selectedPlaceRule = ruleArg
					end
				end,
			})

			autoPlaceEggSection:CreateDropdown({
				Name = "Place Egg Order",
				Options = placeOrderOptions,
				Default = placeOrderOptions[2],
				SubOf = placeEggHandle,
				Callback = function(orderArg)
					if table.find(placeOrderOptions, orderArg) then
						selectedPlaceOrder = orderArg
					end
				end,
			})

			local rarityOptions = {}

			for i = 2, #minRarityOptions do
				table.insert(rarityOptions, minRarityOptions[i])
			end

			if #rarityOptions > 0 then
				fixNoneLabel(autoPlaceEggSection:CreateMultiDropdown({
					Name = "Place Rarities",
					Note = "Only place eggs of the picked rarities (empty = all)",
					Options = rarityOptions,
					Default = {},
					SubOf = placeEggHandle,
					Callback = function(raritySel)
						local raritySet = {}

						for _, rarityName in ipairs(selectedNames(raritySel)) do
							local rarityNum = rarityNumberByName[rarityName]

							if rarityNum and rarityNum > 0 then
								raritySet[rarityNum] = true
							end
						end

						placeRaritySet = raritySet
						refreshPlaceEggs()
					end,
				}))
			end

			local eggOptions = {}
			local displayToCategory = {}
			local directory = tbl.Assets and tbl.Assets.Directory
			local sortedEggEntries = {}

			if type(directory) == "table" then
				for k, assetEntry in pairs(directory) do
					local rarity = type(assetEntry) == "table" and assetEntry.Rarity or nil
					local rarity2 = type(rarity) == "table"

					if rarity2 then
						rarity2 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					rarity2 = rarity2 or nil

					if rarity2 then
						local insert = table.insert
						local eggEntryRecord = { Category = tostring(k) }
						local tostring = tostring
						k = assetEntry.DisplayName or k
						eggEntryRecord.Name = tostring(k)
						eggEntryRecord.Rarity = rarity2
						eggEntryRecord.RarityName = tostring(rarity.DisplayName or rarity._id or rarity2)
						insert(sortedEggEntries, eggEntryRecord)
					end
				end
			end

			table.sort(sortedEggEntries, function(entryA, entryB)
				if entryA.Rarity ~= entryB.Rarity then
					return entryA.Rarity > entryB.Rarity
				end
				return entryA.Name < entryB.Name
			end)

			for _, sortedEntry in ipairs(sortedEggEntries) do
				local str3 = string.format("%s [%s]", sortedEntry.Name, sortedEntry.RarityName)

				if displayToCategory[str3] then
					str3 = string.format("%s [%s] (%s)", sortedEntry.Name, sortedEntry.RarityName, sortedEntry.Category)
				end

				table.insert(eggOptions, str3)
				displayToCategory[str3] = sortedEntry.Category
			end

			if #eggOptions > 0 then
				fixNoneLabel(autoPlaceEggSection:CreateMultiDropdown({
					Name = "Place Specific Eggs",
					Note = "Only place these eggs (empty = all)",
					Options = eggOptions,
					Default = {},
					SubOf = placeEggHandle,
					Callback = function(eggSel)
						local specificSet = {}

						for _, selName in ipairs(selectedNames(eggSel)) do
							if displayToCategory[selName] then
								specificSet[displayToCategory[selName]] = true
							end
						end

						placeSpecificSet = specificSet
						refreshPlaceEggs()
					end,
				}))
			end

			local valueUnits = {
				["K/s"] = { Min = 0, Max = 1000, Mult = 1000 },
				["M/s"] = { Min = 0, Max = 1000, Mult = 1000000 },
				["B/s"] = { Min = 0, Max = 100, Mult = 1e9 },
			}

			local minValueNumber = 0
			local str3 = "M/s"

			local setMinPlaceValue = CTN_NO_VIRTUALIZE(function(valueArg, unitArg)
				if valueArg ~= nil then
					minValueNumber = math.max(0, math.floor(tonumber(valueArg) or minValueNumber))
				end

				if unitArg ~= nil then
					str3 = tostring(unitArg)
				end

				placeMinValue = minValueNumber * (valueUnits[str3] or valueUnits["M/s"]).Mult
			end)

			createValueSlider(autoPlaceEggSection, {
				Name = "Min Place Value",
				Note = "Skip eggs worth less than this (0 = off)",
				SubOf = placeEggHandle,
				Legacy = "Place Min Value",
				SectionName = "Auto Place Egg",
				OnRaw = function(rawValue)
					setMinPlaceValue(math.floor(rawValue / 1000), "K/s")
				end,
			})
		end

		do
			local penReachDist = 5
			local penFlyDist = 26
			local placeRetryDelay = 6
			local maxPlaceAttempts = 8
			local placeNextAt = 0
			local maxPlacedEggs = 30
			local recentStealWindow = 12
			local placeEggHandle = nil
			local placeEggStatusRow = nil
			local str3 = "Pen status unknown"
			local flag3 = false
			local failedPlaceUids = {}
			local placeRunGen = 0
			local lastPlacedCount = nil
			local penAltOffset = 30

			local invokeRemoteFn = CTN_NO_VIRTUALIZE(function(remoteName, remoteArgs)
				local remoteInst = networking:FindFirstChild(remoteName)
				if not remoteInst or not remoteInst:IsA("RemoteFunction") then
					return false, nil
				end
				return pcall(remoteInst.InvokeServer, remoteInst, remoteArgs)
			end)

			local findEggAsset = CTN_NO_VIRTUALIZE(function(lookupEgg)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag4 = type(directory) == "table" and directory[tostring(lookupEgg.AssetCategory)] or nil
				return type(flag4) == "table" and flag4 or nil
			end)

			local eggRarityOf = CTN_NO_VIRTUALIZE(function(rarityLookupEgg)
				local rarity = findEggAsset(rarityLookupEgg)
				rarity = rarity and rarity.Rarity or nil
				local flag4 = type(rarity) == "table"
				local num

				if flag4 then
					num = tonumber(rarity.RarityNumber or rarity.Rank)
				else
					num = flag4
				end

				return num or 0
			end)

			local eggIncomeOf = CTN_NO_VIRTUALIZE(function(incomeLookupEgg)
				local incomeEntry2 = findEggAsset(incomeLookupEgg)
				incomeEntry2 = incomeEntry2 and tonumber(incomeEntry2.EarningRate) or 0
				local incomeScale2 = tonumber(incomeLookupEgg.AssetScale) or 0
				if incomeScale2 <= 0 then
					return 0
				end
				local baseIncome2 = incomeScale2 > 5 and (incomeScale2 / 5) ^ 1.2 * 19.637875755794113 or incomeScale2 ^ 1.85
				local mutations = tbl.Mutations
				local flag4 = type(mutations) == "table" and type(mutations.EarningsFor) == "function"
				local mutationMult2 = 1

				if flag4 then
					local ok
					ok, mutationMult2 = pcall(mutations.EarningsFor, type(incomeLookupEgg.Mutations) == "table" and incomeLookupEgg.Mutations or {})
					ok = ok and type(mutationMult2) == "number"
					local defaultMult2 = 1

					if not ok then
						mutationMult2 = defaultMult2
					end
				end

				return incomeEntry2 * baseIncome2 * mutationMult2
			end)

			local backpackSlots = CTN_NO_VIRTUALIZE(function()
				local slotMap = {}
				local backpack = localPlayer:FindFirstChildOfClass("Backpack")
				if not backpack then
					return slotMap
				end
				local slotCounter = 0

				for _, child in ipairs(backpack:GetChildren()) do
					local attribute = child:GetAttribute("UID")

					if type(attribute) == "string" then
						slotCounter += 1
						slotMap[attribute] = slotCounter
					end
				end

				return slotMap
			end)

			local collectPlaceCandidates = CTN_NO_VIRTUALIZE(function()
				local eggState = tbl.EggState
				if type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
					return {}
				end
				local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
				if not ok or type(result) ~= "table" then
					return {}
				end
				local slotMap2 = backpackSlots()
				local riftShortfall = {}

				if saeApi.RiftOn("Place") then
					riftShortfall = saeApi.RiftShortfall()

					for _, ownerEgg in pairs(result) do
						if type(ownerEgg) == "table" and ownerEgg.Placement ~= nil then
							local str4 = tostring(ownerEgg.AssetCategory)

							if (riftShortfall[str4] or 0) > 0 then
								riftShortfall[str4] = riftShortfall[str4] - 1
							end
						end
					end
				end

				local candidates = {}

				for k, candidateEggRec in pairs(result) do
					if type(candidateEggRec) == "table" and candidateEggRec.Placement == nil and not failedPlaceUids[k] then
						local candidateIncome = eggIncomeOf(candidateEggRec)
						local str4 = tostring(candidateEggRec.AssetCategory)
						local flag4 = next(placeRaritySet) == nil or placeRaritySet[eggRarityOf(candidateEggRec)] == true
						local flag5 = next(placeSpecificSet) == nil or placeSpecificSet[str4] == true
						local flag6 = placeMinValue <= 0 or candidateIncome >= placeMinValue
						local flag7 = (riftShortfall[str4] or 0) > 0

						if flag7 then
							riftShortfall[str4] = riftShortfall[str4] - 1
						end

						if flag7 then
							flag6 = flag7
						else
							flag6 = flag4 and flag5 and flag6
						end

						if flag6 then
							table.insert(candidates, {
								Uid = k,
								Scale = tonumber(candidateEggRec.AssetScale) or 0,
								Income = candidateIncome,
								Slot = slotMap2[k] or math.huge,
								Rift = flag7,
							})
						end
					end
				end

				table.sort(candidates, function(candA, candB)
					if candA.Rift ~= candB.Rift then
						return candA.Rift
					end

					if selectedPlaceOrder == placeOrderOptions[2] and candA.Income ~= candB.Income then
						return candA.Income > candB.Income
					end

					if selectedPlaceOrder == placeOrderOptions[3] and candA.Scale ~= candB.Scale then
						return candA.Scale < candB.Scale
					end

					if selectedPlaceOrder == placeOrderOptions[4] and candA.Slot ~= candB.Slot then
						return candA.Slot < candB.Slot
					end
					return candA.Scale > candB.Scale
				end)

				return candidates
			end)

			local canPlaceNow = CTN_NO_VIRTUALIZE(function(placedCountArg)
				if placedCountArg == 0 then
					return false
				end
				local steal = saeApi.Steal
				if selectedPlaceRule == placeRuleOptions[2] then
					return not steal.Active and not steal.Carrying
				end

				if selectedPlaceRule == placeRuleOptions[3] then
					local flag4 = steal.LastFinishedAt > 0

					if flag4 then
						local lastFinishedAt = steal.LastFinishedAt
						flag4 = os.clock() - lastFinishedAt <= recentStealWindow
					end

					return flag4
				end

				if selectedPlaceRule == placeRuleOptions[4] then
					return saeApi.IsNight()
				end
				return true
			end)

			local computeCapacity = CTN_NO_VIRTUALIZE(function()
				local eggState = tbl.EggState
				local flag4 = type(eggState) == "table" and type(eggState.ReadOwnerEggs) == "function"
				local placedEggCount = 0

				if flag4 then
					local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)

					if ok and type(result) == "table" then
						for _, capEgg in pairs(result) do
							if type(capEgg) == "table" and capEgg.Placement ~= nil then
								placedEggCount += 1
							end
						end
					end
				end

				local save2 = tbl.Save
				local flag5 = type(save2) == "table" and type(save2.Get) == "function"
				local result = nil

				if flag5 then
					local ok
					ok, result = pcall(save2.Get)
					result = ok and type(result) == "table" and result or nil
				end

				local flag6 = result and type(result.EquippedAssets) == "table"
				local equippedCount = 0

				if flag6 then
					for k in pairs(result.EquippedAssets) do
						equippedCount += 1
					end
				end

				local basesModule = safeRequire(function()
					return ReplicatedStorage.Data.Bases
				end)

				local flag7 = type(basesModule) == "table" and type(basesModule.GetAssetEquipCapacity) == "function"
				local ok = nil

				if flag7 then
					local result2
					ok, result2 = pcall(basesModule.GetAssetEquipCapacity, result and tonumber(result.BaseUpgradeLevel) or 0)
					ok = ok and tonumber(result2) or nil
				end

				if not ok then
					local rfPenRosterAskWearLimit = networking:FindFirstChild("RF/PenRoster/AskWearLimit")

					if rfPenRosterAskWearLimit and rfPenRosterAskWearLimit:IsA("RemoteFunction") then
						local result2
						ok, result2 = pcall(rfPenRosterAskWearLimit.InvokeServer, rfPenRosterAskWearLimit)
						ok = ok and tonumber(result2) or nil
					end
				end

				ok = ok or 0
				return ok - placedEggCount - equippedCount, ok, placedEggCount, equippedCount
			end)

			local gridY = -0.5
			local gridMin = -24

			local penPositions = CTN_NO_VIRTUALIZE(function()
				local eggState = tbl.EggState
				local penPosList = {}
				if type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
					return penPosList
				end
				local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
				if not ok or type(result) ~= "table" then
					return penPosList
				end

				for _, penEgg in pairs(result) do
					local placement = type(penEgg) == "table" and penEgg.Placement or nil
					local localCFrame = type(placement) == "table" and placement.LocalCFrame or nil

					if typeof(localCFrame) == "CFrame" then
						table.insert(penPosList, Vector2.new(localCFrame.Position.X, localCFrame.Position.Z))
					end
				end

				return penPosList
			end)

			local gridRng = Random.new()

			local buildGridSlots = CTN_NO_VIRTUALIZE(function(occupiedPositions)
				local gridSlots = {}

				for i = gridMin, 8, 4 do
					for i2 = 4, 30, 4 do
						local vector2 = Vector2.new(i, i2)
						local flag4 = true

						for _, occupiedPos in ipairs(occupiedPositions) do
							if (occupiedPos - vector2).Magnitude < penReachDist then
								flag4 = false
								break
							end
						end

						if flag4 then
							table.insert(gridSlots, CFrame.new(i, gridY, i2))
						end
					end
				end

				for i = #gridSlots, 2, -1 do
					local swapIndex = gridRng:NextInteger(1, i)
					local swapTemp = gridSlots[i]
					gridSlots[i] = gridSlots[swapIndex]
					gridSlots[swapIndex] = swapTemp
				end

				return gridSlots
			end)

			local updatePlaceStatus = CTN_NO_VIRTUALIZE(function()
				local slotsLeft, capacity, placedCount, equippedCount2 = computeCapacity()
				local eggState = tbl.EggState
				local flag4 = type(eggState) == "table" and type(eggState.ReadOwnerEggs) == "function"
				local unplacedCount = 0

				if flag4 then
					local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)

					if ok and type(result) == "table" then
						for _, statusEgg in pairs(result) do
							if type(statusEgg) == "table" and statusEgg.Placement == nil then
								unplacedCount += 1
							end
						end
					end
				end

				str3 = string.format("Eggs placed %d/%d  -  %d/%d pets equipped, %d in bag", placedCount, 30, equippedCount2, capacity, unplacedCount)
				return slotsLeft, placedCount
			end)

			local flyPath = CTN_NO_VIRTUALIZE(function(flyTarget, cancelFn)
				local flyRoot = saeApi.Root()
				if not flyRoot then
					return false
				end
				local position = flyRoot.Position
				local flyTimeout = (flyTarget - position).Magnitude / math.max(400, 1) + 3
				local flag4 = nil
				local flyElapsed = 0

				local function flyBeat(deltaTime)
					if flag4 ~= nil or saeApi.AntiGuard.Busy then
						return
					end
					flyElapsed += deltaTime
					local hbRoot = saeApi.Root()
					if not hbRoot or cancelFn() or flyElapsed > flyTimeout then
						flag4 = false
						return
					end

					if (hbRoot.Position - position).Magnitude > 6 then
						position = hbRoot.Position
					end

					local deltaVec = flyTarget - position
					local stepDist = maxRunSpeed * deltaTime
					local flag5 = deltaVec.Magnitude <= math.max(stepDist, 0.05)
					position = flag5 and flyTarget or position + deltaVec.Unit * stepDist
					local vector = Vector3.new(deltaVec.X, 0, deltaVec.Z)
					local cframe = vector.Magnitude > 0.05 and CFrame.lookAt(Vector3.zero, vector.Unit) or hbRoot.CFrame.Rotation

					pcall(function()
						hbRoot.CFrame = CFrame.new(position) * cframe
						hbRoot.AssemblyLinearVelocity = Vector3.zero
						hbRoot.AssemblyAngularVelocity = Vector3.zero
					end)

					if flag5 then
						flag4 = true
					end
				end
				local connection2 = RunService.Heartbeat:Connect(flyBeat)

				while flag4 == nil do
					RunService.Heartbeat:Wait()
				end

				connection2:Disconnect()
				return flag4
			end)

			local separationLineX = CTN_NO_VIRTUALIZE(function()
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("SeparationLine")
				return world and world:IsA("BasePart") and world.Position.X or 552
			end)

			local flyToPoint = nil

			local oppositeHomePos = CTN_NO_VIRTUALIZE(function(checkPos)
				local homeCheckRoot = saeApi.Root()
				if not homeCheckRoot or type(saeApi.StealHome) ~= "function" then
					return nil
				end
				local sepLineX = separationLineX()
				if homeCheckRoot.Position.X < sepLineX == (checkPos.X < sepLineX) then
					return nil
				end
				local ok, result = pcall(saeApi.StealHome)
				if not ok or typeof(result) ~= "Vector3" then
					return nil
				end

				if (result - checkPos).Magnitude <= 12 or (homeCheckRoot.Position - result).Magnitude <= 12 then
					return nil
				end
				return result
			end)

			flyToPoint = CTN_NO_VIRTUALIZE(function(destPos, destCancel, moveOwner, skipHome)
				local moveRoot = saeApi.Root()
				if not moveRoot then
					return false
				end

				if not skipHome then
					local oppHomePos = oppositeHomePos(destPos)
					if oppHomePos and not flyToPoint(oppHomePos, destCancel, moveOwner, true) then
						return false
					end

					if destCancel and destCancel() then
						return false
					end
					moveRoot = saeApi.Root()
					if not moveRoot then
						return false
					end
				end

				saeApi.Shield(moveOwner or "place", true)
				saeApi.Driving = saeApi.Driving + 1
				task.wait(0.2)
				local raisedDest = destPos + Vector3.new(0, 3, 0)
				local moveAltitude = (moveOwner == "rally") and (math.max(moveRoot.Position.Y, raisedDest.Y) + 2) or (math.max(moveRoot.Position.Y, raisedDest.Y) + penAltOffset)

				local ok, result = pcall(function()
					return flyPath(Vector3.new(moveRoot.Position.X, moveAltitude, moveRoot.Position.Z), destCancel) and flyPath(Vector3.new(raisedDest.X, moveAltitude, raisedDest.Z), destCancel) and flyPath(raisedDest, destCancel)
				end)

				ok = ok and result == true
				saeApi.Driving = math.max(0, saeApi.Driving - 1)
				saeApi.Shield(moveOwner or "place", false)
				return ok
			end)

			saeApi.FlyTo = function(flyDest, flyCancel, flyOwner)
				return flyToPoint(flyDest, flyCancel, flyOwner or "fly")
			end

			saeApi.FlyDirect = function(flyDest, flyCancel, flyOwner)
				return flyToPoint(flyDest, flyCancel, flyOwner or "rally", true)
			end

			saeApi.FlyTrack = function(trackPoints, trackCancel, trackOwner, speedScale, onProgress)
				local count = #trackPoints
				local startRoot = saeApi.Root()
				if not startRoot or count == 0 then
					return false
				end

				local path = {}
				for i = 1, count do
					local p0 = trackPoints[math.max(i - 1, 1)]
					local p1 = trackPoints[i]
					local p2 = trackPoints[math.min(i + 1, count)]
					local p3 = trackPoints[math.min(i + 2, count)]
					local pieces = math.max(1, math.ceil((p2 - p1).Magnitude / 5))
					for k = 0, pieces - 1 do
						local t = k / pieces
						path[#path + 1] = (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (t * t) + (p1 * 3 - p0 - p2 * 3 + p3) * (t * t * t)) * 0.5
					end
				end
				path[#path + 1] = trackPoints[count]

				local pathCount = #path
				local index, bestDistance = 1, math.huge
				local early = math.max(2, math.floor(pathCount * 0.15))
				for i = 1, early do
					local d = (path[i] - startRoot.Position).Magnitude
					if d < bestDistance then
						index, bestDistance = i, d
					end
				end
				if bestDistance > 200 then
					for i = early + 1, pathCount do
						local d = (path[i] - startRoot.Position).Magnitude
						if d < bestDistance then
							index, bestDistance = i, d
						end
					end
				end

				local speed = maxRunSpeed * math.clamp(tonumber(speedScale) or 1, 0.5, 3)
				saeApi.Shield(trackOwner or "rally", true)
				saeApi.Driving = saeApi.Driving + 1

				local ok, finished = pcall(CTN_NO_VIRTUALIZE(function()
					local pos = startRoot.Position
					local rotation = startRoot.CFrame.Rotation
					local bestIndex, lastAdvance, skips = index, os.clock(), 0
					local startedAt = os.clock()
					local lastReport = 0

					while os.clock() - startedAt < 240 do
						local dt = math.min(RunService.Heartbeat:Wait(), 0.1)
						local trackRoot = saeApi.Root()
						if not trackRoot or trackCancel() then
							return false
						end
						if (trackRoot.Position - pos).Magnitude > 40 then
							pos = trackRoot.Position
						end

						local reach = math.max(speed * dt * 1.5, 4)
						while index < pathCount and (path[index] - pos).Magnitude <= reach do
							index += 1
						end
						if index >= pathCount and (path[pathCount] - pos).Magnitude <= reach then
							return true
						end

						local aim = path[math.min(index + 2, pathCount)]
						local delta = aim - pos
						if delta.Magnitude > 0.01 then
							pos = pos + delta.Unit * math.min(speed * dt, delta.Magnitude)
						end
						local flat = Vector3.new(delta.X, 0, delta.Z)
						if flat.Magnitude > 0.5 then
							rotation = CFrame.lookAt(Vector3.zero, flat.Unit).Rotation
						end
						trackRoot.CFrame = CFrame.new(pos) * rotation
						trackRoot.AssemblyLinearVelocity = Vector3.zero
						trackRoot.AssemblyAngularVelocity = Vector3.zero

						if index > bestIndex then
							bestIndex, lastAdvance = index, os.clock()
						elseif os.clock() - lastAdvance > 0.6 then
							skips += 1
							if skips > 14 then
								return false
							end
							index = math.min(index + 3, pathCount)
							bestIndex, lastAdvance = index, os.clock()
							pos = path[index] + Vector3.new(0, 2, 0)
						end

						if onProgress and os.clock() - lastReport > 0.4 then
							lastReport = os.clock()
							pcall(onProgress, math.floor(index / pathCount * count + 0.5), count)
						end
					end
					return false
				end))

				local endRoot = saeApi.Root()
				if endRoot then
					pcall(function()
						endRoot.AssemblyLinearVelocity = Vector3.zero
					end)
				end
				saeApi.Driving = math.max(0, saeApi.Driving - 1)
				saeApi.Shield(trackOwner or "rally", false)
				return ok and finished == true
			end

			local runPlaceEgg = CTN_NO_VIRTUALIZE(function()
				local eggState = tbl.EggState
				if type(eggState) ~= "table" or type(eggState.PlantEgg) ~= "function" then
					return false
				end
				local placeCandidates = collectPlaceCandidates()
				if not canPlaceNow(#placeCandidates) then
					return false
				end
				updatePlaceStatus()
				local _, _, placedEggsNow = computeCapacity()
				local remainingSlots = maxPlacedEggs - (tonumber(placedEggsNow) or 0)
				if remainingSlots <= 0 then
					return false
				end
				local penAnchor = saeApi.PenAnchor()
				if not penAnchor then
					return false
				end
				saeApi.Movement.PlaceWanted = true
				if not saeApi.ClaimMovement("place") then
					return "waiting"
				end
				local placeGen = placeRunGen

				local function isPlaceCancelled()
					if placeGen ~= placeRunGen or not saeApi.Toggle(placeEggHandle, false) then
						return true
					end

					if saeApi.IsNight() then
						return false
					end
					return selectedPlaceRule == placeRuleOptions[4] or saeApi.Movement.StealFirst
				end

				if saeApi.Treadmill.Riding or saeApi.OnBelt() then
					saeApi.ExitBelt()
				end

				local function flyToPen()
					saeApi.HoldBelt()
					local ok, result = pcall(flyToPoint, penAnchor, isPlaceCancelled)
					saeApi.ReleaseBelt()
					return ok and result and true or false
				end

				if penFlyDist < saeApi.DistanceTo(penAnchor) then
					str3 = "Flying to the pen"

					if not flyToPen() then
						saeApi.LeaveBelt()
						placeNextAt = os.clock() + placeRetryDelay
						return false
					end
				end

				saeApi.LeaveBelt()
				if isPlaceCancelled() then
					return false
				end

				local function ensureAtPen()
					if saeApi.DistanceTo(penAnchor) <= penFlyDist then
						return true
					end

					if isPlaceCancelled() then
						return false
					end
					str3 = "Pen out of reach, flying back"
					return flyToPen() and saeApi.DistanceTo(penAnchor) <= penFlyDist
				end

				if not ensureAtPen() then
					str3 = "Could not reach the pen, trying again soon"
					placeNextAt = os.clock() + placeRetryDelay
					return false
				end

				local occupiedPenPositions = penPositions()
				local placedThisPass = 0
				local failStreak = 0

				for _, candEgg in ipairs(placeCandidates) do
					if placedThisPass >= remainingSlots or isPlaceCancelled() then
						break
					end

					if not ensureAtPen() then
						str3 = "Pen out of reach, stopping this pass"
						break
					end

					local ok, result = pcall(eggState.WearEggTool, candEgg.Uid)

					if not (ok and result ~= false) then
						failedPlaceUids[candEgg.Uid] = true
					else
						task.wait(0.15)
						local slotAttempts = 0
						local placedEgg = false

						for _, slotCFrame in ipairs(buildGridSlots(occupiedPenPositions)) do
							if isPlaceCancelled() or slotAttempts >= maxPlaceAttempts then
								break
							end

							slotAttempts += 1
							local AskPlaceEgg, placeResult = invokeRemoteFn("RF/EggWorld/AskPlaceEgg", { Uid = candEgg.Uid, LocalCFrame = slotCFrame })

							if AskPlaceEgg and placeResult ~= false then
								table.insert(occupiedPenPositions, Vector2.new(slotCFrame.Position.X, slotCFrame.Position.Z))
								placedThisPass += 1
								placedEgg = true
								break
							end

							task.wait()
						end

						if placedEgg then
							failStreak = 0
						else
							failedPlaceUids[candEgg.Uid] = true
							failStreak += 1

							if failStreak >= 2 then
								break
							end
						end
					end
				end

				if type(eggState.DoffEggTool) == "function" then
					pcall(eggState.DoffEggTool)
				end

				if placedThisPass == 0 then
					placeNextAt = os.clock() + placeRetryDelay
				end

				return placedThisPass > 0
			end)

			scheduler.Add(function()
				local _, placedCountOut = updatePlaceStatus()

				if placeEggStatusRow and type(placeEggStatusRow.Set) == "function" then
					pcall(placeEggStatusRow.Set, placeEggStatusRow, str3)
				end

				local num = tonumber(placedCountOut)
				local flag4 = num ~= nil and lastPlacedCount ~= nil and num < lastPlacedCount

				if num then
					lastPlacedCount = num
				end

				if flag4 then
					table.clear(failedPlaceUids)
				end

				if not saeApi.Toggle(placeEggHandle, false) then
					saeApi.Movement.PlaceWanted = false
					saeApi.ReleaseMovement("place")
					return false
				end

				if flag3 then
					return false
				end

				if os.clock() < placeNextAt then
					saeApi.Movement.PlaceWanted = false
					return false
				end

				if saeApi.Movement.StealFirst and not saeApi.IsNight() then
					saeApi.Movement.PlaceWanted = false
					return false
				end
				flag3 = true

				task.spawn(function()
					local ok, result = pcall(runPlaceEgg)

					if not (ok and result == "waiting") then
						saeApi.Movement.PlaceWanted = false
					end

					saeApi.ReleaseMovement("place")
					flag3 = false
					scheduler.Wake()
				end)

				return false
			end)

			placeEggHandle = saeApi.PlaceEggHandle
			placeEggStatusRow = saeApi.PlaceEggStatusRow

			saeApi.PlaceEggRestart = function()
				table.clear(failedPlaceUids)
				placeRunGen += 1
				saeApi.StopWalking()
				scheduler.Wake()
			end

			saeApi.PlaceEggRefresh = function()
				table.clear(failedPlaceUids)
				scheduler.Wake()
			end

			saeApi.Rift.Restart.Place = function()
				table.clear(failedPlaceUids)
				scheduler.Wake()
			end
		end

		local save2 = tbl.Save

		if type(save2) == "table" and type(save2.FieldSignal) == "function" then
			for _, saveFieldName in ipairs({ "EggInventory", "EquippedAssets", "BaseUpgradeLevel" }) do
				local ok, result = pcall(save2.FieldSignal, saveFieldName)

				if ok and type(result) == "table" and type(result.Connect) == "function" then
					local ok2, result2 = pcall(result.Connect, result, function()
						scheduler.Wake()
					end)

					if ok2 and result2 then
						addCleanup(function()
							pcall(function()
								result2:Disconnect()
							end)
						end)
					end
				end
			end
		end

		saeApi.Steal.HeldByMe = function()
			local carryUid = saeApi.Steal.CarryUid
			local character = localPlayer.Character
			if type(carryUid) ~= "string" or not character then
				return false
			end
			local carriedModel = workspace:FindFirstChild(carryUid)
			if not carriedModel then
				return false
			end

			for _, descendant in ipairs(carriedModel:GetDescendants()) do
				if descendant:IsA("WeldConstraint") or descendant:IsA("JointInstance") then
					local ok, result, result2 = pcall(function()
						return descendant.Part0, descendant.Part1
					end)

					if ok and (result and result:IsDescendantOf(character) or result2 and result2:IsDescendantOf(character)) then
						return true
					end
				end
			end

			return false
		end

		do
			local hbAccum = 0

			local schedulerHeartbeat = CTN_NO_VIRTUALIZE(function(deltaTime)
				hbAccum += deltaTime
				if hbAccum < 0.2 then
					return
				end
				hbAccum = 0
				local steal = saeApi.Steal

				if not steal.Carrying then
					if steal.GuessedDrop then
						local ok, result = pcall(steal.HeldByMe)

						if ok and result then
							steal.GuessedDrop = false
							steal.Carrying = true
							steal.HeldSeenAt = os.clock()
						end
					end

					return
				end

				local ok, result = pcall(steal.HeldByMe)
				if not ok or result then
					steal.HeldSeenAt = os.clock()
					return
				end

				if os.clock() - (steal.HeldSeenAt or 0) > 0.8 then
					steal.Carrying = false
					steal.GuessedDrop = true
					steal.LastFinishedAt = os.clock()
					scheduler.Wake()
				end
			end)
			local connection2 = RunService.Heartbeat:Connect(schedulerHeartbeat)

			addCleanup(function()
				pcall(function()
					connection2:Disconnect()
				end)
			end)
		end

		do
			local eggState = tbl.EggState
			local carryChanged = type(eggState) == "table" and eggState.CarryChanged or nil

			if type(carryChanged) == "table" and type(carryChanged.Connect) == "function" then
				local ok, result = pcall(carryChanged.Connect, carryChanged, function(carryData)
					local carrying = type(carryData) == "table" and carryData.IsCarrying == true

					if saeApi.Steal.Carrying and not carrying then
						saeApi.Steal.LastFinishedAt = os.clock()
					end

					saeApi.Steal.GuessedDrop = false

					if carrying then
						saeApi.Steal.HeldSeenAt = os.clock()
					end

					if carrying and type(carryData.Uid) == "string" then
						saeApi.Steal.CarryUid = carryData.Uid
						saeApi.Steal.CarryAreaId = carryData.AreaId
						local mult = tonumber(carryData.SpeedMultiplier)

						if mult and mult > 0 then
							saeApi.SafeCarry.Mult = mult
							saeApi.SafeCarry.Category = carryData.AssetCategory

							if carryData.AssetCategory ~= nil then
								local str3 = tostring(carryData.AssetCategory)
								saeApi.SafeCarry.Seen[str3] = math.min(saeApi.SafeCarry.Seen[str3] or mult, mult)
							end
						end
					end

					saeApi.Steal.Carrying = carrying
					scheduler.Wake()
				end)

				if ok and result then
					addCleanup(function()
						pcall(function()
							result:Disconnect()
						end)
					end)
				end
			end
		end

		pcall(function()
			local reEggWorldFieldEggRedeemVerdict = networking:FindFirstChild("RE/EggWorld/FieldEggRedeemVerdict")
			local reAlertsRaise = networking:FindFirstChild("RE/Alerts/Raise")

			if reEggWorldFieldEggRedeemVerdict and reEggWorldFieldEggRedeemVerdict:IsA("RemoteEvent") then
				local connection2 = reEggWorldFieldEggRedeemVerdict.OnClientEvent:Connect(function()
					saeApi.SafeCarry.LastDelivered = os.clock()
				end)

				addCleanup(function()
					connection2:Disconnect()
				end)
			end

			if reAlertsRaise and reAlertsRaise:IsA("RemoteEvent") then
				local connection2 = reAlertsRaise.OnClientEvent:Connect(function(alertData)
					if type(alertData) == "table" and type(alertData.Text) == "string" and string.find(alertData.Text, "Delivery failed", 1, true) then
						saeApi.SafeCarry.LastFailed = os.clock()
					end
				end)

				addCleanup(function()
					connection2:Disconnect()
				end)
			end
		end)

		do
			local treadmillDist = 10
			local offBeltDelay = 1
			local treadmillCheckInterval = 5

			local invokeTreadmillRemote = CTN_NO_VIRTUALIZE(function(treadmillRemoteName)
				local treadmillRemote = networking:FindFirstChild(treadmillRemoteName)
				if not treadmillRemote or not treadmillRemote:IsA("RemoteFunction") then
					return false, nil, nil
				end
				local ok, result, result2 = pcall(treadmillRemote.InvokeServer, treadmillRemote)
				return ok, result, result2
			end)

			local notGroundedCount = 0
			local flag3 = false

			local handleWearResult = CTN_NO_VIRTUALIZE(function(wearOk, wearResult, wearErr)
				if wearOk and wearResult ~= false then
					notGroundedCount = 0
					flag3 = false
					return true
				end

				if wearOk and tostring(wearErr) == "Already using treadmill" then
					notGroundedCount = 0
					flag3 = false
					return true
				end

				if wearOk and tostring(wearErr) == "Not grounded" and saeApi.Grounded() then
					notGroundedCount += 1

					if notGroundedCount >= 2 then
						notGroundedCount = 0

						if not flag3 then
							flag3 = true
							pcall(saeApi.UndoSwap)
						elseif type(saeApi.RequestRespawn) == "function" then
							flag3 = false
							saeApi.RequestRespawn()
						end
					end
				end

				return false
			end)

			local treadmillToggle = nil
			local stayOnToggle = nil
			local flag4 = false
			local treadmillGen = 0
			local flag5 = false
			local treadmill = saeApi.Treadmill

			local isTreadmillOn = CTN_NO_VIRTUALIZE(function()
				return saeApi.Toggle(treadmillToggle, false)
			end)

			local isMovementBusy = CTN_NO_VIRTUALIZE(function()
				local movement = saeApi.Movement
				local stealPending = saeApi.Steal.Wanted and saeApi.Toggle(autoStealToggle, false)
				return movement.PlaceWanted or movement.ScrambleWanted or movement.MutationWanted or movement.FracturedWanted or movement.Owner ~= nil and movement.Owner ~= "treadmill" or saeApi.Steal.Active or saeApi.Steal.Carrying or stealPending
			end)

			local tryRideTreadmill = CTN_NO_VIRTUALIZE(function()
				local rideGen = treadmillGen
				if isMovementBusy() or not saeApi.ClaimMovement("treadmill") then
					return false
				end

				local function isRideCancelled()
					return rideGen ~= treadmillGen or not isTreadmillOn() or saeApi.Movement.Owner ~= "treadmill" or isMovementBusy()
				end

				if saeApi.BeltHeld() then
					saeApi.ResetBelt()
				end

				local beltPart = saeApi.Belt()
				if not beltPart then
					return false
				end
				local beltTopPos = beltPart.Position + Vector3.new(0, beltPart.Size.Y / 2, 0)

				if saeApi.DistanceTo(beltTopPos + Vector3.new(0, 2, 0)) > treadmillDist then
					if type(saeApi.FlyTo) ~= "function" or not saeApi.FlyTo(beltTopPos, isRideCancelled, "treadmill") then
						return false
					end
				end

				if isRideCancelled() then
					return false
				end
				treadmill.Riding = handleWearResult(invokeTreadmillRemote("RF/Treadmill/AskWearStill"))
				return treadmill.Riding
			end)

			scheduler.Add(function()
				if not isTreadmillOn() then
					if treadmill.Riding and not flag4 then
						flag4 = true

						task.spawn(function()
							pcall(saeApi.ExitBelt)
							flag4 = false
							scheduler.Wake()
						end)
					end

					return false
				end

				if flag4 then
					return false
				end

				if isMovementBusy() then
					if treadmill.Riding and saeApi.Steal.Wanted and saeApi.Toggle(autoStealToggle, false) and saeApi.OnBelt() then
						flag4 = true
						task.spawn(function()
							pcall(saeApi.ExitBelt)
							treadmill.Riding = false
							treadmill.NextTry = 0
							flag4 = false
						end)
					end
					return false
				end

				if treadmill.Riding and saeApi.Toggle(stayOnToggle, true) and saeApi.OnBelt() then
					if os.clock() >= (treadmill.NextCheck or 0) and not saeApi.Flying and saeApi.Grounded() then
						treadmill.NextCheck = os.clock() + treadmillCheckInterval
						flag4 = true

						task.spawn(function()
							local ok, result = pcall(function()
								return handleWearResult(invokeTreadmillRemote("RF/Treadmill/AskWearStill"))
							end)

							treadmill.Riding = ok and result == true

							if not treadmill.Riding then
								treadmill.NextTry = 0
							end

							flag4 = false
							scheduler.Wake()
						end)
					end

					return false
				end

				if os.clock() < (treadmill.NextTry or 0) then
					return false
				end
				treadmill.NextCheck = 0
				treadmill.NextTry = os.clock() + (treadmill.LastFailed and 3 or 4)
				flag4 = true

				task.spawn(function()
					local ok, result = pcall(tryRideTreadmill)
					treadmill.LastFailed = not (ok and result == true)
					saeApi.ReleaseMovement("treadmill")
					flag4 = false
					scheduler.Wake()
				end)

				return false
			end)

			task.spawn(function()
				while not flag5 do
					task.wait(3)

					if not isTreadmillOn() and not isMovementBusy() and not saeApi.Flying and saeApi.OnBelt() and saeApi.Grounded() then
						handleWearResult(invokeTreadmillRemote("RF/Treadmill/AskWearStill"))
					end
				end
			end)

			task.spawn(function()
				local beltTimer = 0

				while not flag5 do
					local waitDt = task.wait(0.25)

					if not isTreadmillOn() or not treadmill.Riding or isMovementBusy() then
						beltTimer = 0
					elseif saeApi.OnBelt() then
						beltTimer = 0
					else
						beltTimer += waitDt

						if beltTimer >= 1.5 then
							treadmill.Riding = false
							treadmill.NextTry = 0
							scheduler.Wake()
							beltTimer = 0
						end
					end
				end
			end)

			task.spawn(function()
				local driftCooldown = 0
				local driftTimer = 0
				local position = nil

				while not flag5 do
					local loopDt = task.wait(0.25)
					driftCooldown = math.max(0, driftCooldown - loopDt)
					local flag6 = treadmill.Riding and isTreadmillOn() and not isMovementBusy()
					local driftRoot = saeApi.Root()
					local character = localPlayer.Character
					character = character and character:FindFirstChildOfClass("Humanoid")

					if flag6 or not (saeApi.Flying or saeApi.Movement.Owner ~= nil or saeApi.Movement.PlaceWanted or character ~= nil and character.MoveDirection.Magnitude > 0.1) or not driftRoot or not saeApi.OnBelt() then
						position = driftRoot and driftRoot.Position
						driftTimer = 0
						position = position or nil
					else
						local vector = Vector3.new(driftRoot.Position.X, 0, driftRoot.Position.Z)
						position = position and (vector - Vector3.new(position.X, 0, position.Z)).Magnitude < 0.5

						if position then
							driftTimer += loopDt
						else
							driftTimer = 0
						end

						position = driftRoot.Position

						if driftTimer >= offBeltDelay and driftCooldown <= 0 then
							pcall(saeApi.ExitBelt)
							driftCooldown = 1.5
							driftTimer = 0
						end
					end
				end
			end)

			addCleanup(function()
				flag5 = true
				treadmill.Riding = false
			end)

			treadmillToggle = autoTreadmillSection:CreateToggle({
				Name = "Auto Treadmill",
				Default = false,
				Callback = function()
					treadmillGen += 1
					saeApi.StopWalking()
					scheduler.Wake()
				end,
			})

			stayOnToggle = autoTreadmillSection:CreateToggle({ Name = "Stay On Treadmill", Default = true })
		end

		do
			local maxHatchPerPass = 4
			local hatchFailCooldown = 10
			local hatchToggle = nil
			local flag3 = false
			local hatchGen = 0
			local hatchFailTimes = {}
			local hatchConfig = { MinRarity = 0, MinIncome = 0, Eggs = {} }

			local invokeHatchRemote = CTN_NO_VIRTUALIZE(function(hatchRemoteName, hatchRemoteArgs)
				local hatchRemote = networking:FindFirstChild(hatchRemoteName)
				if not hatchRemote or not hatchRemote:IsA("RemoteFunction") then
					return false, nil
				end
				return pcall(hatchRemote.InvokeServer, hatchRemote, hatchRemoteArgs)
			end)

			local passesHatchFilter = CTN_NO_VIRTUALIZE(function(filterEgg)
				local flag4 = hatchConfig.MinRarity > 0

				if flag4 then
					local minRarity = hatchConfig.MinRarity
					flag4 = saeApi.EggRarity(filterEgg) < minRarity
				end

				if flag4 then
					return false
				end
				local flag5 = hatchConfig.MinIncome > 0

				if flag5 then
					local minIncome = hatchConfig.MinIncome
					flag5 = saeApi.EggIncome(filterEgg) < minIncome
				end

				if flag5 then
					return false
				end

				if next(hatchConfig.Eggs) ~= nil and hatchConfig.Eggs[tostring(filterEgg.AssetCategory)] ~= true then
					return false
				end
				return true
			end)

			local listReadyEggs = CTN_NO_VIRTUALIZE(function()
				local eggState = tbl.EggState
				if type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
					return {}
				end
				local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
				if not ok or type(result) ~= "table" then
					return {}
				end
				local flag4 = saeApi.Toggle(hatchToggle, false) == true
				local Hatch = saeApi.RiftOn("Hatch") and saeApi.RiftShortfall() or {}
				local readyUids = {}
				local filteredReadyUids = {}

				for k, hatchEgg in pairs(result) do
					local flag5 = type(hatchEgg) == "table" and hatchEgg.Placement ~= nil

					if flag5 then
						flag5 = (hatchFailTimes[k] or 0) <= os.clock()
					end

					if flag5 then
						local ok2, result2 = pcall(eggState.IsReadyToHatch, k)

						if ok2 and result2 == true then
							local str3 = tostring(hatchEgg.AssetCategory)

							if (Hatch[str3] or 0) > 0 then
								Hatch[str3] = Hatch[str3] - 1
								table.insert(readyUids, k)
							elseif flag4 and passesHatchFilter(hatchEgg) then
								table.insert(filteredReadyUids, k)
							end
						end
					end
				end

				for _, extraUid in ipairs(filteredReadyUids) do
					table.insert(readyUids, extraUid)
				end

				return readyUids
			end)

			local isHatchEnabled = CTN_NO_VIRTUALIZE(function()
				return saeApi.Toggle(hatchToggle, false) or saeApi.RiftOn("Hatch")
			end)

			local performHatch = CTN_NO_VIRTUALIZE(function()
				local hatchRunGen = hatchGen
				local readyList = listReadyEggs()
				local hatchedCount = 0

				for _, hatchUid in ipairs(readyList) do
					if not (hatchedCount >= maxHatchPerPass or hatchRunGen ~= hatchGen or not isHatchEnabled()) then
						local AskHatch, hatchResult = invokeHatchRemote("RF/EggWorld/AskHatch", hatchUid)

						if AskHatch and hatchResult ~= false then
							task.wait(0.35)
							invokeHatchRemote("RF/EggWorld/AskFinishHatch", hatchUid)
							hatchedCount += 1
							hatchFailTimes[hatchUid] = nil
						else
							hatchFailTimes[hatchUid] = os.clock() + hatchFailCooldown
						end

						task.wait(0.2)
						continue
					end

					break
				end

				return hatchedCount > 0
			end)

			scheduler.Add(function()
				if not isHatchEnabled() or flag3 then
					return false
				end
				flag3 = true

				task.spawn(function()
					pcall(performHatch)
					flag3 = false
				end)

				return false
			end)

			local hatch = CTN_NO_VIRTUALIZE(function()
				hatchGen += 1
				table.clear(hatchFailTimes)
				scheduler.Wake()
			end)

			hatchToggle = autoHatchEquipSection:CreateToggle({ Name = "Auto Hatch", Default = false, Callback = hatch })

			autoHatchEquipSection:CreateDropdown({
				Name = "Hatch Min Rarity",
				Note = "Hatch eggs of the chosen rarity and every rarity above it",
				Options = minRarityOptions,
				Default = minRarityOptions[1],
				SubOf = hatchToggle,
				Callback = function(hatchRarityArg)
					hatchConfig.MinRarity = rarityNumberByName[hatchRarityArg] or 0
					hatch()
				end,
			})

			local hatchValueUnits = {
				["K/s"] = { Min = 0, Max = 1000, Mult = 1000 },
				["M/s"] = { Min = 0, Max = 1000, Mult = 1000000 },
				["B/s"] = { Min = 0, Max = 100, Mult = 1e9 },
			}

			local hatchMinValueState = { Slider = nil, Value = 0, Unit = "M/s" }

			local setMinHatchValue = CTN_NO_VIRTUALIZE(function(hatchValueArg, hatchUnitArg)
				if hatchValueArg ~= nil then
					hatchMinValueState.Value = math.max(0, math.floor(tonumber(hatchValueArg) or hatchMinValueState.Value))
				end

				if hatchUnitArg ~= nil then
					hatchMinValueState.Unit = tostring(hatchUnitArg)
				end

				hatchConfig.MinIncome = hatchMinValueState.Value * (hatchValueUnits[hatchMinValueState.Unit] or hatchValueUnits["M/s"]).Mult
				hatch()
			end)

			hatchMinValueState.Slider = createValueSlider(autoHatchEquipSection, {
				Name = "Min Hatch Value",
				Note = "Skip eggs worth less than this (0 = off)",
				SubOf = hatchToggle,
				Legacy = "Hatch Min Value",
				SectionName = "Auto Hatch & Equip",
				OnRaw = function(hatchRawValue)
					setMinHatchValue(math.floor(hatchRawValue / 1000), "K/s")
				end,
			})

			local hatchEggOptions = {}
			local hatchDisplayToCat = {}
			local directory = tbl.Assets and tbl.Assets.Directory
			local assetWait = 0

			while (type(directory) ~= "table" or next(directory) == nil) and assetWait < 2 do
				assetWait += task.wait(0.1)

				if type(tbl.Assets) ~= "table" then
					tbl.Assets = safeRequire(function()
						return ReplicatedStorage.Data.Assets
					end)
				end

				directory = tbl.Assets and tbl.Assets.Directory
			end

			local hatchSortedEntries = {}

			if type(directory) == "table" then
				for k, hatchAssetEntry in pairs(directory) do
					local rarity = type(hatchAssetEntry) == "table" and hatchAssetEntry.Rarity or nil
					local flag4 = type(rarity) == "table"

					if flag4 then
						flag4 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					flag4 = flag4 or nil

					if flag4 then
						table.insert(hatchSortedEntries, {
							Category = tostring(k),
							Name = tostring(hatchAssetEntry.DisplayName or k),
							Rarity = flag4,
							RarityName = tostring(rarity.DisplayName or rarity._id or flag4),
						})
					end
				end
			end

			table.sort(hatchSortedEntries, function(hatchEntryA, hatchEntryB)
				if hatchEntryA.Rarity ~= hatchEntryB.Rarity then
					return hatchEntryA.Rarity > hatchEntryB.Rarity
				end
				return hatchEntryA.Name < hatchEntryB.Name
			end)

			for _, hatchSortedEntry in ipairs(hatchSortedEntries) do
				local str3 = string.format("%s [%s]", hatchSortedEntry.Name, hatchSortedEntry.RarityName)

				if hatchDisplayToCat[str3] then
					str3 = string.format("%s [%s] (%s)", hatchSortedEntry.Name, hatchSortedEntry.RarityName, hatchSortedEntry.Category)
				end

				table.insert(hatchEggOptions, str3)
				hatchDisplayToCat[str3] = hatchSortedEntry.Category
			end

			if #hatchEggOptions > 0 then
				fixNoneLabel(autoHatchEquipSection:CreateMultiDropdown({
					Name = "Hatch Specific Eggs",
					Note = "Only hatch these eggs (empty = all)",
					Options = hatchEggOptions,
					Default = {},
					SubOf = hatchToggle,
					Callback = function(hatchSel)
						local eggs = {}

						if type(hatchSel) == "table" then
							for k, hatchSelValue in pairs(hatchSel) do
								k = hatchSelValue == true and type(k) == "string" and k or type(hatchSelValue) == "string" and hatchSelValue or nil

								if k and hatchDisplayToCat[k] then
									eggs[hatchDisplayToCat[k]] = true
								end
							end
						end

						hatchConfig.Eggs = eggs
						hatch()
					end,
				}))
			end

			saeApi.Rift.Restart.Hatch = hatch
		end

		do
			local equipCooldown = 5
			local capCacheTime = 30
			local equipToggle = nil
			local flag3 = false
			local equipGen = 0
			local equippedUids = {}
			local equipNextAt = 0
			local flag4 = true
			local cachedCapacity = nil
			local capCachedAt = -math.huge

			local getEquipCapacity = CTN_NO_VIRTUALIZE(function(saveData)
				local equipBasesModule = safeRequire(function()
					return ReplicatedStorage.Data.Bases
				end)

				if type(equipBasesModule) == "table" and type(equipBasesModule.GetAssetEquipCapacity) == "function" then
					local ok, result = pcall(equipBasesModule.GetAssetEquipCapacity, saveData and tonumber(saveData.BaseUpgradeLevel) or 0)
					if ok and tonumber(result) then
						return math.floor(tonumber(result))
					end
				end

				if cachedCapacity and os.clock() - capCachedAt < capCacheTime then
					return cachedCapacity
				end
				local rfPenRosterAskWearLimit = networking:FindFirstChild("RF/PenRoster/AskWearLimit")

				if rfPenRosterAskWearLimit and rfPenRosterAskWearLimit:IsA("RemoteFunction") then
					local ok, result = pcall(rfPenRosterAskWearLimit.InvokeServer, rfPenRosterAskWearLimit)

					if ok and tonumber(result) then
						local capValue = math.floor(tonumber(result))
						local now = os.clock()
						cachedCapacity = capValue
						capCachedAt = now
						return cachedCapacity
					end
				end

				local cachedCap = cachedCapacity
				local capOut

				if cachedCapacity then
					capOut = cachedCap
				else
					capOut = 0
				end

				return capOut
			end)

			local equipEggIncome = CTN_NO_VIRTUALIZE(function(equipIncomeEgg)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag5 = type(directory) == "table" and directory[tostring(equipIncomeEgg.Category)] or nil
				local earnRate = type(flag5) == "table" and tonumber(flag5.EarningRate) or 0
				local equipScale = tonumber(equipIncomeEgg.Scale) or 0
				if earnRate <= 0 or equipScale <= 0 then
					return 0
				end
				local equipBaseIncome = equipScale > 5 and (equipScale / 5) ^ 1.2 * 19.637875755794113 or equipScale ^ 1.85
				local mutations = tbl.Mutations
				local flag6 = type(mutations) == "table" and type(mutations.EarningsFor) == "function"
				local equipMutationMult = 1

				if flag6 then
					local ok, result = pcall(mutations.EarningsFor, type(equipIncomeEgg.Mutations) == "table" and equipIncomeEgg.Mutations or {})
					ok = ok and type(result) == "number"
					local equipDefaultMult = 1

					if ok then
						equipMutationMult = result
					else
						equipMutationMult = equipDefaultMult
					end
				end

				return earnRate * equipBaseIncome * equipMutationMult
			end)

			local collectInventory = CTN_NO_VIRTUALIZE(function()
				local save3 = tbl.Save
				local result

				if type(save3) == "table" and type(save3.Get) == "function" then
					local ok
					ok, result = pcall(save3.Get)
					result = ok and type(result) == "table" and result or nil
				end

				if not result then
					return nil
				end
				local invEquippedSet = {}
				local invEquippedList = {}
				local pairs = pairs
				local equippedAssets = result.EquippedAssets or {}

				for _, equippedAsset in pairs(equippedAssets) do
					if type(equippedAsset) == "string" then
						invEquippedSet[equippedAsset] = true
						table.insert(invEquippedList, equippedAsset)
					end
				end

				local invItems = {}
				local invPairs = pairs
				local inventory = result.Inventory or {}

				for k, invEntry in invPairs(inventory) do
					if type(invEntry) == "table" and invEntry.InFuse ~= true then
						table.insert(invItems, { Uid = k, Income = equipEggIncome(invEntry), Equipped = invEquippedSet[k] == true })
					end
				end

				table.sort(invItems, function(itemA, itemB)
					if itemA.Income ~= itemB.Income then
						return itemA.Income > itemB.Income
					end
					return tostring(itemA.Uid) < tostring(itemB.Uid)
				end)

				return invItems, invEquippedSet, #invEquippedList, result
			end)

			local selectEquipUids = CTN_NO_VIRTUALIZE(function(equipItems, equipCapacity)
				local equipUidList = {}
				local flag5 = false

				for i, equipItem in ipairs(equipItems) do
					if not (equipCapacity < i) then
						if not equipItem.Equipped then
							table.insert(equipUidList, equipItem.Uid)

							if not equippedUids[equipItem.Uid] then
								flag5 = true
							end
						end

						continue
					end

					break
				end

				return equipUidList, flag5
			end)

			scheduler.Add(function()
				if not saeApi.Toggle(equipToggle, false) then
					return false
				end
				local invItemList, _, _, invSaveResult = collectInventory()

				if invItemList then
					local equipCapValue = getEquipCapacity(invSaveResult)
					local equipUidsOut, equipChanged = selectEquipUids(invItemList, equipCapValue)

					if (equipChanged or flag4) and not flag3 and os.clock() >= equipNextAt then
						for _, equipUid in ipairs(equipUidsOut) do
							equippedUids[equipUid] = true
						end

						flag4 = false
						flag3 = true
						equipNextAt = os.clock() + equipCooldown
						local equipGenerationSnapshot = equipGen

						task.spawn(function()
							local rfHaulFetchWearBestStatus = networking:FindFirstChild("RF/Haul/FetchWearBestStatus")
							local isRemoteFunction = rfHaulFetchWearBestStatus and rfHaulFetchWearBestStatus:IsA("RemoteFunction")
							local flag5 = true

							if isRemoteFunction then
								local ok, result = pcall(rfHaulFetchWearBestStatus.InvokeServer, rfHaulFetchWearBestStatus)
								flag5 = ok and result ~= false and result ~= nil
							end

							local rfHaulWearBest = networking:FindFirstChild("RF/Haul/WearBest")

							if flag5 and equipGenerationSnapshot == equipGen and rfHaulWearBest and rfHaulWearBest:IsA("RemoteFunction") then
								pcall(rfHaulWearBest.InvokeServer, rfHaulWearBest)
							end

							flag3 = false
							scheduler.Wake()
						end)
					end
				end

				return false
			end, 2)

			equipToggle = autoHatchEquipSection:CreateToggle({
				Name = "Auto Equip Best",
				Note = "Equip Best when a better pet appears",
				Default = false,
				Callback = function()
					equipGen += 1
					table.clear(equippedUids)
					equipNextAt = 0
					flag4 = true
					scheduler.Wake()
				end,
			})

			local save3 = tbl.Save

			if type(save3) == "table" and type(save3.FieldSignal) == "function" then
				for _, saveFieldName in ipairs({ "Inventory", "EquippedAssets" }) do
					local ok, result = pcall(save3.FieldSignal, saveFieldName)

					if ok and type(result) == "table" and type(result.Connect) == "function" then
						local ok2, result2 = pcall(result.Connect, result, function()
							flag4 = true
							scheduler.Wake()
						end)

						if ok2 and result2 then
							addCleanup(function()
								pcall(function()
									result2:Disconnect()
								end)
							end)
						end
					end
				end
			end
		end

		local equipRetryDelay = 3
		local sellRuleOptions, maxRarityOptions, maxRarityValueByName, blacklistSpeciesOptions, speciesCategoryByName

		do
			local sellBatchSize = 50
			sellRuleOptions = { "Rarity Only", "Value Only", "Rarity And Value", "Rarity Or Value" }

			local assetItems = safeRequire(function()
				return ReplicatedStorage.Shared.Util.AssetItems
			end)

			maxRarityOptions = {}
			maxRarityValueByName = {}
			blacklistSpeciesOptions = {}
			speciesCategoryByName = {}
			local directory = tbl.Assets and tbl.Assets.Directory
			local rarityNameByNumber = {}
			local speciesRecords = {}

			if type(directory) == "table" then
				for k, assetEntry in pairs(directory) do
					local rarity = type(assetEntry) == "table" and assetEntry.Rarity or nil
					local flag3 = type(rarity) == "table"

					if flag3 then
						flag3 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					flag3 = flag3 or nil

					if flag3 then
						local str3 = tostring(rarity.DisplayName or rarity._id or flag3)
						rarityNameByNumber[flag3] = rarityNameByNumber[flag3] or str3

						table.insert(speciesRecords, {
							Category = tostring(k),
							Name = tostring(assetEntry.DisplayName or k),
							Rarity = flag3,
							RarityName = str3,
						})
					end
				end
			end

			local sortedRarityNumbers = {}

			for k in pairs(rarityNameByNumber) do
				table.insert(sortedRarityNumbers, k)
			end

			table.sort(sortedRarityNumbers)

			for _, rarityNumber in ipairs(sortedRarityNumbers) do
				local str3 = string.format("%d - %s", rarityNumber, rarityNameByNumber[rarityNumber])
				table.insert(maxRarityOptions, str3)
				maxRarityValueByName[str3] = rarityNumber
			end

			table.sort(speciesRecords, function(leftRecord, rightRecord)
				if leftRecord.Rarity ~= rightRecord.Rarity then
					return leftRecord.Rarity < rightRecord.Rarity
				end
				return leftRecord.Name < rightRecord.Name
			end)

			for _, speciesRecord in ipairs(speciesRecords) do
				local str3 = string.format("%s [%s]", speciesRecord.Name, speciesRecord.RarityName)

				if speciesCategoryByName[str3] then
					str3 = string.format("%s [%s] (%s)", speciesRecord.Name, speciesRecord.RarityName, speciesRecord.Category)
				end

				table.insert(blacklistSpeciesOptions, str3)
				speciesCategoryByName[str3] = speciesRecord.Category
			end

			local rarityLabelFor = CTN_NO_VIRTUALIZE(function(targetRarity)
				for _, rarityLabel in ipairs(maxRarityOptions) do
					if maxRarityValueByName[rarityLabel] == targetRarity then
						return rarityLabel
					end
				end

				return maxRarityOptions[1]
			end)

			local autoSellPetToggle = nil
			local autoSellEggToggle = nil
			local petSellPreviewText = nil
			local eggSellPreviewText = nil
			local petSellRule = sellRuleOptions[1]
			local petMaxRarity = 3
			local petValueThreshold = 0
			local flag3 = true
			local petBlacklistSet = {}
			local eggSellRule = sellRuleOptions[1]
			local eggMaxRarity = 3
			local eggValueThreshold = 0
			local flag4 = true
			local eggBlacklistSet = {}
			local flag5 = false
			local sellDispatchCooldownUntil = 0

			local formatMoney = CTN_NO_VIRTUALIZE(function(formatAmount)
				local scaledAmount = tonumber(formatAmount) or 0
				local moneySuffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local suffixIndex = 1

				while math.abs(scaledAmount) >= 1000 and suffixIndex < #moneySuffixes do
					scaledAmount /= 1000
					suffixIndex += 1
				end

				return string.format(suffixIndex == 1 and "$%.0f%s" or "$%.2f%s", scaledAmount, moneySuffixes[suffixIndex])
			end)

			local buildNameSet = CTN_NO_VIRTUALIZE(function(selectedNames, nameToCategory)
				local nameSet = {}

				if type(selectedNames) == "table" then
					for k, entryValue in pairs(selectedNames) do
						k = entryValue == true and type(k) == "string" and k or type(entryValue) == "string" and entryValue or nil

						if k then
							nameSet[nameToCategory and nameToCategory[k] or k] = true
						end
					end
				end

				return nameSet
			end)

			local rarityNumberFor = CTN_NO_VIRTUALIZE(function(categoryName)
				local directory2 = tbl.Assets and tbl.Assets.Directory
				local flag6 = type(directory2) == "table" and directory2[tostring(categoryName)] or nil
				local rarity = type(flag6) == "table" and flag6.Rarity or nil
				local flag7 = type(rarity) == "table"

				if flag7 then
					flag7 = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				return flag7 or math.huge
			end)

			local computeIncome = CTN_NO_VIRTUALIZE(function(itemData)
				local directory2 = tbl.Assets and tbl.Assets.Directory
				local flag6 = type(directory2) == "table" and directory2[tostring(itemData.Category)] or nil
				local earningRate = type(flag6) == "table" and tonumber(flag6.EarningRate) or 0
				local scale = tonumber(itemData.Scale) or 0
				if earningRate <= 0 or scale <= 0 then
					return 0
				end
				local scaleFactor = scale > 5 and (scale / 5) ^ 1.2 * 19.637875755794113 or scale ^ 1.85
				local mutations = tbl.Mutations
				local flag7 = type(mutations) == "table" and type(mutations.EarningsFor) == "function"
				local mutationMultiplier = 1

				if flag7 then
					local ok, result = pcall(mutations.EarningsFor, type(itemData.Mutations) == "table" and itemData.Mutations or {})

					if ok and type(result) == "number" then
						mutationMultiplier = result
					end
				end

				return earningRate * scaleFactor * mutationMultiplier
			end)

			local isNonEmptyTable = CTN_NO_VIRTUALIZE(function(container)
				return type(container) == "table" and next(container) ~= nil
			end)

			local getSaveData = CTN_NO_VIRTUALIZE(function()
				local save3 = tbl.Save
				if type(save3) ~= "table" or type(save3.Get) ~= "function" then
					return nil
				end
				local ok, result = pcall(save3.Get)
				return ok and type(result) == "table" and result or nil
			end)

			local collectPetSellMatches = CTN_NO_VIRTUALIZE(function()
				local saveData = getSaveData()
				local matchedUids = {}
				if not saveData then
					return matchedUids, 0
				end
				local equippedUidSet = {}
				local pairs = pairs
				local equippedAssets = saveData.EquippedAssets or {}

				for _, equippedAsset in pairs(equippedAssets) do
					equippedUidSet[equippedAsset] = true
				end

				local pairsFn = pairs
				local inventory = saveData.Inventory or {}
				local totalValue = 0

				for k, inventoryItem in pairsFn(inventory) do
					local flag6 = type(inventoryItem) == "table" and inventoryItem.InFuse ~= true and inventoryItem.IsFavorite ~= true and not equippedUidSet[k] and not petBlacklistSet[tostring(inventoryItem.Category)]

					if flag6 then
						flag6 = not (flag3 and isNonEmptyTable(inventoryItem.Mutations))
					end

					if flag6 then
						local itemIncome = computeIncome(inventoryItem)
						local flag7 = rarityNumberFor(inventoryItem.Category) <= petMaxRarity
						local flag8 = petValueThreshold > 0 and itemIncome < petValueThreshold

						if petSellRule ~= sellRuleOptions[2] then
							if petSellRule == sellRuleOptions[3] then
								flag8 = flag7 and flag8
							elseif petSellRule == sellRuleOptions[4] then
								flag8 = flag7 or flag8
							else
								flag8 = flag7
							end
						end

						if flag8 then
							table.insert(matchedUids, k)
							local flag9 = type(assetItems) == "table" and type(assetItems.SalePrice) == "function"
							local flag10 = false
							local result = nil

							if flag9 then
								flag10, result = pcall(assetItems.SalePrice, inventoryItem)
							end

							totalValue += flag10 and tonumber(result) or itemIncome * 100
						end
					end
				end

				return matchedUids, totalValue
			end)

			local collectEggSellMatches = CTN_NO_VIRTUALIZE(function()
				local eggMatchUids = {}
				local eggState = tbl.EggState
				if type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
					return eggMatchUids, 0
				end
				local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
				if not ok or type(result) ~= "table" then
					return eggMatchUids, 0
				end
				local character = localPlayer.Character
				character = character and character:FindFirstChildWhichIsA("Tool")
				character = character and character:GetAttribute("UID") or nil
				local eggRecords = tbl.EggRecords
				local eggIterator, eggIterState, eggIterControl = pairs(result)
				local totalEggValue = 0

				for k, eggRecord in eggIterator, eggIterState, eggIterControl do
					local flag6 = type(eggRecord) == "table" and eggRecord.Placement == nil and k ~= character and not eggBlacklistSet[tostring(eggRecord.AssetCategory)]

					if flag6 then
						flag6 = not (flag4 and isNonEmptyTable(eggRecord.Mutations))
					end

					if flag6 then
						local eggIncome = computeIncome({ Category = eggRecord.AssetCategory, Scale = eggRecord.AssetScale, Mutations = eggRecord.Mutations })
						local flag7 = rarityNumberFor(eggRecord.AssetCategory) <= eggMaxRarity
						local flag8 = eggValueThreshold > 0 and eggIncome < eggValueThreshold

						if eggSellRule ~= sellRuleOptions[2] then
							if eggSellRule == sellRuleOptions[3] then
								flag8 = flag7 and flag8
							elseif eggSellRule ~= sellRuleOptions[4] then
								flag8 = flag7
							else
								flag8 = flag7 or flag8
							end
						end

						if flag8 then
							table.insert(eggMatchUids, k)

							if type(eggRecords) == "table" and type(eggRecords.SellPrice) == "function" then
								local ok2, result2 = pcall(eggRecords.SellPrice, eggRecord)
								totalEggValue += ok2 and tonumber(result2) or 0
							end
						end
					end
				end

				return eggMatchUids, totalEggValue
			end)

			local sendSellSelection = CTN_NO_VIRTUALIZE(function(petUids, eggUids)
				local rePetSatchelSellSelection = networking:FindFirstChild("RE/PetSatchel/SellSelection")
				if not rePetSatchelSellSelection or not rePetSatchelSellSelection:IsA("RemoteEvent") then
					return false
				end
				local maxCount = math.max(#petUids, #eggUids)
				local batchStart = 1

				while batchStart <= maxCount do
					local assetBatch = {}
					local eggBatch = {}

					for i = batchStart, batchStart + sellBatchSize - 1 do
						if petUids[i] then
							table.insert(assetBatch, petUids[i])
						end

						if eggUids[i] then
							table.insert(eggBatch, eggUids[i])
						end
					end

					pcall(rePetSatchelSellSelection.FireServer, rePetSatchelSellSelection, { Eggs = eggBatch, Assets = assetBatch })
					batchStart += sellBatchSize

					if batchStart <= maxCount then
						task.wait(0.3)
					end
				end

				return true
			end)

			local dispatchSell = CTN_NO_VIRTUALIZE(function(petUidList, eggUidList)
				local flag6 = flag5

				if not flag5 then
					flag6 = #petUidList == 0 and #eggUidList == 0
				end

				if flag6 then
					return
				end
				flag5 = true
				sellDispatchCooldownUntil = os.clock() + equipRetryDelay

				task.spawn(function()
					pcall(sendSellSelection, petUidList, eggUidList)
					flag5 = false
					scheduler.Wake()
				end)
			end)

			scheduler.Add(function()
				local autoSellPetEnabled = saeApi.Toggle(autoSellPetToggle, false)
				local autoSellEggEnabled = saeApi.Toggle(autoSellEggToggle, false)
				local matchedPetUids, matchedPetValue = collectPetSellMatches()
				local matchedEggUids, matchedEggValue = collectEggSellMatches()

				if petSellPreviewText and type(petSellPreviewText.Set) == "function" then
					pcall(petSellPreviewText.Set, petSellPreviewText, string.format("Pet matches  -  %d pets for %s", #matchedPetUids, formatMoney(matchedPetValue)))
				end

				if eggSellPreviewText and type(eggSellPreviewText.Set) == "function" then
					pcall(eggSellPreviewText.Set, eggSellPreviewText, string.format("Egg matches  -  %d eggs for %s", #matchedEggUids, formatMoney(matchedEggValue)))
				end

				local sellBusySnapshot = flag5
				local flag6

				if flag5 then
					flag6 = sellBusySnapshot
				else
					flag6 = os.clock() < sellDispatchCooldownUntil
				end

				local flag7

				if flag6 then
					flag7 = flag6
				else
					flag7 = not (autoSellPetEnabled or autoSellEggEnabled)
				end

				if flag7 then
					return false
				end
				dispatchSell(autoSellPetEnabled and matchedPetUids or {}, autoSellEggEnabled and matchedEggUids or {})
				return false
			end, 2)

			petSellPreviewText = autoSellSection:CreateText({ Name = "Pet Sell Preview", Text = "Pet matches  -  0 pets" })

			autoSellPetToggle = autoSellSection:CreateToggle({
				Name = "Auto Sell Pet",
				Default = false,
				Callback = function()
					scheduler.Wake()
				end,
			})

			autoSellSection:CreateButton({
				Name = "Sell Pets Now",
				ButtonText = "Sell",
				ConfirmText = "Sold!",
				SubOf = autoSellPetToggle,
				Callback = function()
					dispatchSell(collectPetSellMatches(), {})
				end,
			})

			autoSellSection:CreateDropdown({
				Name = "Sell Pet Rule",
				Note = "Which checks must pass to sell",
				Options = sellRuleOptions,
				Default = sellRuleOptions[1],
				SubOf = autoSellPetToggle,
				Callback = function(selectedRule)
					if table.find(sellRuleOptions, selectedRule) then
						petSellRule = selectedRule
						scheduler.Wake()
					end
				end,
			})

			autoSellSection:CreateDropdown({
				Name = "Pet Max Rarity",
				Note = "Sell pets at or below this rarity",
				Options = maxRarityOptions,
				Default = rarityLabelFor(3),
				SubOf = autoSellPetToggle,
				Callback = function(selectedRarityLabel)
					petMaxRarity = maxRarityValueByName[selectedRarityLabel] or petMaxRarity
					scheduler.Wake()
				end,
			})

			local valueUnitConfig = {
				["K/s"] = { Min = 0, Max = 1000, Mult = 1000 },
				["M/s"] = { Min = 0, Max = 1000, Mult = 1000000 },
				["B/s"] = { Min = 0, Max = 100, Mult = 1e9 },
			}

			local createValueThreshold = CTN_NO_VIRTUALIZE(function(widgetName, widgetNote, parentToggle, valueCallback)
				local currentValue = 0
				local str3 = "M/s"

				local function applyThresholdValue(rawValue, unitLabel)
					if rawValue ~= nil then
						currentValue = math.max(0, math.floor(tonumber(rawValue) or currentValue))
					end

					if unitLabel ~= nil then
						str3 = tostring(unitLabel)
					end

					valueCallback(currentValue * (valueUnitConfig[str3] or valueUnitConfig["M/s"]).Mult)
					scheduler.Wake()
				end

				return (createValueSlider(autoSellSection, {
					Name = widgetName == "Pet Value Threshold" and "Pet Sell Value" or widgetName == "Egg Value Threshold" and "Egg Sell Value" or widgetName,
					Note = widgetNote,
					SubOf = parentToggle,
					Legacy = widgetName,
					SectionName = "Auto Sell",
					OnRaw = function(rawAmount)
						applyThresholdValue(math.floor(rawAmount / 1000), "K/s")
					end,
				}))
			end)

			createValueThreshold("Pet Value Threshold", "Sell pets worth less than this (0 = off)", autoSellPetToggle, function(thresholdValue)
				petValueThreshold = thresholdValue
			end)

			local keepMutatedPetsToggle = nil

			keepMutatedPetsToggle = autoSellSection:CreateToggle({
				Name = "Keep Mutated Pets",
				Note = "Never sell mutated pets",
				Default = true,
				SubOf = autoSellPetToggle,
				Callback = function()
					flag3 = saeApi.Toggle(keepMutatedPetsToggle, true)
					scheduler.Wake()
				end,
			})

			fixNoneLabel(autoSellSection:CreateMultiDropdown({
				Name = "Blacklist Sell Pets",
				Note = "These pets are never sold",
				Options = blacklistSpeciesOptions,
				Default = {},
				SubOf = autoSellPetToggle,
				Callback = function(selectedSpecies)
					petBlacklistSet = buildNameSet(selectedSpecies, speciesCategoryByName)
					scheduler.Wake()
				end,
			}))

			eggSellPreviewText = autoSellSection:CreateText({ Name = "Egg Sell Preview", Text = "Egg matches  -  0 eggs" })

			autoSellEggToggle = autoSellSection:CreateToggle({
				Name = "Auto Sell Egg",
				Note = "Sell bag eggs matching the rules below",
				Default = false,
				Callback = function()
					scheduler.Wake()
				end,
			})

			autoSellSection:CreateButton({
				Name = "Sell Eggs Now",
				Note = "Sell matching eggs once",
				ButtonText = "Sell",
				ConfirmText = "Sold!",
				SubOf = autoSellEggToggle,
				Callback = function()
					local eggMatches = collectEggSellMatches()
					dispatchSell({}, eggMatches)
				end,
			})

			autoSellSection:CreateDropdown({
				Name = "Sell Egg Rule",
				Note = "Which checks must pass to sell",
				Options = sellRuleOptions,
				Default = sellRuleOptions[1],
				SubOf = autoSellEggToggle,
				Callback = function(selectedEggRule)
					if table.find(sellRuleOptions, selectedEggRule) then
						eggSellRule = selectedEggRule
						scheduler.Wake()
					end
				end,
			})

			autoSellSection:CreateDropdown({
				Name = "Egg Max Rarity",
				Note = "Sell eggs at or below this rarity",
				Options = maxRarityOptions,
				Default = rarityLabelFor(3),
				SubOf = autoSellEggToggle,
				Callback = function(selectedEggRarityLabel)
					eggMaxRarity = maxRarityValueByName[selectedEggRarityLabel] or eggMaxRarity
					scheduler.Wake()
				end,
			})

			createValueThreshold("Egg Value Threshold", "Sell eggs worth less than this (0 = off)", autoSellEggToggle, function(eggThresholdValue)
				eggValueThreshold = eggThresholdValue
			end)

			local keepMutatedEggsToggle = nil

			keepMutatedEggsToggle = autoSellSection:CreateToggle({
				Name = "Keep Mutated Eggs",
				Note = "Never sell mutated eggs",
				Default = true,
				SubOf = autoSellEggToggle,
				Callback = function()
					flag4 = saeApi.Toggle(keepMutatedEggsToggle, true)
					scheduler.Wake()
				end,
			})

			fixNoneLabel(autoSellSection:CreateMultiDropdown({
				Name = "Blacklist Sell Eggs",
				Note = "These eggs are never sold",
				Options = blacklistSpeciesOptions,
				Default = {},
				SubOf = autoSellEggToggle,
				Callback = function(selectedEggSpecies)
					eggBlacklistSet = buildNameSet(selectedEggSpecies, speciesCategoryByName)
					scheduler.Wake()
				end,
			}))
		end

		local save3 = tbl.Save

		if type(save3) == "table" and type(save3.FieldSignal) == "function" then
			for _, watchedField in ipairs({ "Inventory", "EggInventory", "EquippedAssets" }) do
				local ok, result = pcall(save3.FieldSignal, watchedField)

				if ok and type(result) == "table" and type(result.Connect) == "function" then
					local ok2, result2 = pcall(result.Connect, result, function()
						scheduler.Wake()
					end)

					if ok2 and result2 then
						addCleanup(function()
							pcall(function()
								result2:Disconnect()
							end)
						end)
					end
				end
			end
		end

		local fuseLoopInterval = 2
		local fuseRetryDelay = 3
		local loadPetBackoff = 20
		local fusePriorityOptions = { "Lowest Rarity First", "Highest Rarity First", "Most Copies First", "Lowest Value First" }
		local fusePetSourceOptions = { "Lowest To Highest", "Highest To Lowest" }
		local fuseRarityOptions = {}
		local fuseRarityValueByName = {}
		local fuseSpeciesOptions = {}
		local fuseSpeciesCategoryByName = {}

		do
			local directory = tbl.Assets and tbl.Assets.Directory
			local fuseRarityNameByNumber = {}
			local fuseSpeciesRecords = {}

			if type(directory) == "table" then
				for k, fuseAssetEntry in pairs(directory) do
					local rarity = type(fuseAssetEntry) == "table" and fuseAssetEntry.Rarity or nil
					local flag3 = type(rarity) == "table"

					if flag3 then
						flag3 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					local entryRarity = flag3 or nil

					if entryRarity then
						local rarityName = tostring(rarity.DisplayName or rarity._id or entryRarity)
						fuseRarityNameByNumber[entryRarity] = fuseRarityNameByNumber[entryRarity] or rarityName
						local insert = table.insert
						local fuseSpeciesEntry = { Category = tostring(k) }
						local tostring = tostring
						k = fuseAssetEntry.DisplayName or k
						fuseSpeciesEntry.Name = tostring(k)
						fuseSpeciesEntry.Rarity = entryRarity
						fuseSpeciesEntry.RarityName = rarityName
						insert(fuseSpeciesRecords, fuseSpeciesEntry)
					end
				end
			end

			local fuseSortedRarities = {}

			for k in pairs(fuseRarityNameByNumber) do
				table.insert(fuseSortedRarities, k)
			end

			table.sort(fuseSortedRarities)

			for _, fuseRarityNumber in ipairs(fuseSortedRarities) do
				local str3 = string.format("%d - %s", fuseRarityNumber, fuseRarityNameByNumber[fuseRarityNumber])
				table.insert(fuseRarityOptions, str3)
				fuseRarityValueByName[str3] = fuseRarityNumber
			end

			table.sort(fuseSpeciesRecords, function(leftSpecies, rightSpecies)
				if leftSpecies.Rarity ~= rightSpecies.Rarity then
					return leftSpecies.Rarity < rightSpecies.Rarity
				end
				return leftSpecies.Name < rightSpecies.Name
			end)

			for _, fuseSpeciesRecord in ipairs(fuseSpeciesRecords) do
				local str3 = string.format("%s [%s]", fuseSpeciesRecord.Name, fuseSpeciesRecord.RarityName)

				if fuseSpeciesCategoryByName[str3] then
					str3 = string.format("%s [%s] (%s)", fuseSpeciesRecord.Name, fuseSpeciesRecord.RarityName, fuseSpeciesRecord.Category)
				end

				table.insert(fuseSpeciesOptions, str3)
				fuseSpeciesCategoryByName[str3] = fuseSpeciesRecord.Category
			end
		end

		do
			local fuseRarityLabelFor = CTN_NO_VIRTUALIZE(function(fuseTargetRarity)
				for _, fuseRarityLabel in ipairs(fuseRarityOptions) do
					if fuseRarityValueByName[fuseRarityLabel] == fuseTargetRarity then
						return fuseRarityLabel
					end
				end

				return fuseRarityOptions[#fuseRarityOptions]
			end)

			local autoFuseToggle = nil
			local fusePreviewText = nil
			local fusePriorityMode = fusePriorityOptions[1]
			local fusePetSource = fusePetSourceOptions[1]
			local fuseMaxRarity = 6
			local fuseSpeciesFilter = {}
			local flag3 = true
			local flag4 = true
			local flag5 = false
			local fuseGeneration = 0
			local fuseCooldownUntil = 0
			local finishAidCooldownUntil = 0
			local loadFailureTimes = {}

			local callRemoteFunction = CTN_NO_VIRTUALIZE(function(remoteName, remoteArg)
				local remoteInstance = networking:FindFirstChild(remoteName)
				if not remoteInstance or not remoteInstance:IsA("RemoteFunction") then
					return false, nil
				end

				if remoteArg == nil then
					return pcall(remoteInstance.InvokeServer, remoteInstance)
				end
				return pcall(remoteInstance.InvokeServer, remoteInstance, remoteArg)
			end)

			local getFuseSaveData = CTN_NO_VIRTUALIZE(function()
				local save4 = tbl.Save
				if type(save4) ~= "table" or type(save4.Get) ~= "function" then
					return nil
				end
				local ok, result = pcall(save4.Get)
				return ok and type(result) == "table" and result or nil
			end)

			local getAssetEntry = CTN_NO_VIRTUALIZE(function(assetCategory)
				local directory = tbl.Assets and tbl.Assets.Directory
				return type(directory) == "table" and directory[tostring(assetCategory)] or nil
			end)

			local getAssetRarity = CTN_NO_VIRTUALIZE(function(rarityCategory)
				local assetEntry2 = getAssetEntry(rarityCategory)
				local rarity = type(assetEntry2) == "table" and assetEntry2.Rarity or nil
				local flag6 = type(rarity) == "table"

				if flag6 then
					flag6 = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				return flag6 or math.huge
			end)

			local getAssetDisplayName = CTN_NO_VIRTUALIZE(function(displayCategory)
				local namedAssetEntry = getAssetEntry(displayCategory)
				return tostring(type(namedAssetEntry) == "table" and namedAssetEntry.DisplayName or displayCategory)
			end)

			local computeFuseIncome = CTN_NO_VIRTUALIZE(function(fuseItem)
				local fuseAssetEntry2 = getAssetEntry(fuseItem.Category)
				local fuseEarningRate = type(fuseAssetEntry2) == "table" and tonumber(fuseAssetEntry2.EarningRate) or 0
				local fuseScale = tonumber(fuseItem.Scale) or 0
				if fuseEarningRate <= 0 or fuseScale <= 0 then
					return 0
				end
				local fuseScaleFactor = fuseScale > 5 and (fuseScale / 5) ^ 1.2 * 19.637875755794113 or fuseScale ^ 1.85
				local mutations = tbl.Mutations
				local flag6 = type(mutations) == "table" and type(mutations.EarningsFor) == "function"
				local fuseMutationMultiplier = 1

				if flag6 then
					local ok
					ok, fuseMutationMultiplier = pcall(mutations.EarningsFor, type(fuseItem.Mutations) == "table" and fuseItem.Mutations or {})
					local flag7 = ok and type(fuseMutationMultiplier) == "number"
					local defaultMutationMultiplier = 1

					if not flag7 then
						fuseMutationMultiplier = defaultMutationMultiplier
					end
				end

				return fuseEarningRate * fuseScaleFactor * fuseMutationMultiplier
			end)

			local hasEntries = CTN_NO_VIRTUALIZE(function(candidateTable)
				return type(candidateTable) == "table" and next(candidateTable) ~= nil
			end)

			local formatFuseMoney = CTN_NO_VIRTUALIZE(function(fuseRawAmount)
				local fuseScaledAmount = tonumber(fuseRawAmount) or 0
				local fuseMoneySuffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local fuseSuffixIndex = 1

				while math.abs(fuseScaledAmount) >= 1000 and fuseSuffixIndex < #fuseMoneySuffixes do
					fuseScaledAmount /= 1000
					fuseSuffixIndex += 1
				end

				return string.format(fuseSuffixIndex == 1 and "$%.0f%s" or "$%.2f%s", fuseScaledAmount, fuseMoneySuffixes[fuseSuffixIndex])
			end)

			local fusePriceFor = CTN_NO_VIRTUALIZE(function(fuseItems)
				local fuseKernel = tbl.FuseKernel
				if type(fuseKernel) ~= "table" or type(fuseKernel.PriceFor) ~= "function" then
					return nil
				end
				local ok, result = pcall(fuseKernel.PriceFor, fuseItems)
				return ok and tonumber(result) or nil
			end)

			local canFusePet = CTN_NO_VIRTUALIZE(function(petUid, petItem, equippedSet)
				local flag6 = type(petItem) == "table" and petItem.IsFavorite ~= true and not equippedSet[petUid] and getAssetRarity(petItem.Category) <= fuseMaxRarity and (next(fuseSpeciesFilter) == nil or fuseSpeciesFilter[tostring(petItem.Category)] == true)
				local flag7

				if flag6 then
					flag7 = not (flag3 and hasEntries(petItem.Mutations))
				else
					flag7 = flag6
				end

				if flag7 then
					flag7 = (loadFailureTimes[petUid] or 0) <= os.clock()
				end

				return flag7
			end)

			local planFuse = CTN_NO_VIRTUALIZE(function(fuseSave)
				local inventory = type(fuseSave.Inventory) == "table" and fuseSave.Inventory or {}
				local fuseEquippedSet = {}
				local pairs = pairs
				local equippedAssets = fuseSave.EquippedAssets or {}

				for _, equippedAsset in pairs(equippedAssets) do
					fuseEquippedSet[equippedAsset] = true
				end

				local fusionSlotUids = {}
				local fusionSlotSet = {}

				for i = 1, 3 do
					local flag6 = type(fuseSave.FusionSlots) == "table" and fuseSave.FusionSlots[i] or nil

					if flag6 ~= nil and type(inventory[flag6]) == "table" then
						table.insert(fusionSlotUids, flag6)
						fusionSlotSet[flag6] = true
					end
				end

				local candidatesByCategory = {}

				for k, fuseInventoryItem in pairs(inventory) do
					if not fusionSlotSet[k] and type(fuseInventoryItem) == "table" and fuseInventoryItem.InFuse ~= true and canFusePet(k, fuseInventoryItem, fuseEquippedSet) then
						local str3 = tostring(fuseInventoryItem.Category)
						candidatesByCategory[str3] = candidatesByCategory[str3] or {}
						table.insert(candidatesByCategory[str3], { Uid = k, Item = fuseInventoryItem, Income = computeFuseIncome(fuseInventoryItem) })
					end
				end

				local function sortFuseCandidates(candidateList)
					table.sort(candidateList, function(leftCandidate, rightCandidate)
						if leftCandidate.Income ~= rightCandidate.Income then
							if fusePetSource == fusePetSourceOptions[2] then
								return leftCandidate.Income > rightCandidate.Income
							end
							return leftCandidate.Income < rightCandidate.Income
						end

						return tostring(leftCandidate.Uid) < tostring(rightCandidate.Uid)
					end)
				end

				if #fusionSlotUids > 0 then
					local str3 = tostring(inventory[fusionSlotUids[1]].Category)
					local flag6 = true

					for _, slotUid in ipairs(fusionSlotUids) do
						local slotItem = inventory[slotUid]

						if tostring(slotItem.Category) ~= str3 or not canFusePet(slotUid, slotItem, fuseEquippedSet) then
							flag6 = false
						end
					end

					local categoryCandidates = candidatesByCategory[str3] or {}

					if flag6 and #fusionSlotUids + #categoryCandidates >= 3 then
						sortFuseCandidates(categoryCandidates)
						local fusePlan = { Category = str3, Load = {}, Items = {} }

						for _, planSlotUid in ipairs(fusionSlotUids) do
							table.insert(fusePlan.Items, inventory[planSlotUid])
						end

						for i = 1, 3 - #fusionSlotUids do
							table.insert(fusePlan.Load, categoryCandidates[i].Uid)
							table.insert(fusePlan.Items, categoryCandidates[i].Item)
						end

						return fusePlan
					end

					if flag4 then
						return { Category = str3, Eject = fusionSlotUids }
					end
					return nil, "Machine holds pets that cannot finish a fuse"
				end

				local bestScore = nil
				local bestCategory = nil

				for k, candidateGroup in pairs(candidatesByCategory) do
					if #candidateGroup >= 3 then
						local groupRarity = getAssetRarity(k)
						local groupIncomeSum = 0

						for _, candidateEntry in ipairs(candidateGroup) do
							groupIncomeSum += candidateEntry.Income
						end

						local scoreArray

						if fusePriorityMode == fusePriorityOptions[2] then
							scoreArray = { -groupRarity, -#candidateGroup }
						elseif fusePriorityMode == fusePriorityOptions[3] then
							scoreArray = { -#candidateGroup, groupRarity }
						elseif fusePriorityMode == fusePriorityOptions[4] then
							scoreArray = { groupIncomeSum / #candidateGroup, groupRarity }
						else
							scoreArray = { groupRarity, -#candidateGroup }
						end

						local flag6 = bestScore == nil or scoreArray[1] < bestScore[1]
						local flag7

						if flag6 then
							flag7 = flag6
						else
							local flag8 = scoreArray[1] == bestScore[1]

							if flag8 then
								local flag9 = scoreArray[2] < bestScore[2]

								if flag9 then
									flag7 = flag9
								else
									flag7 = scoreArray[2] == bestScore[2] and k < bestCategory
								end
							else
								flag7 = flag8
							end
						end

						if flag7 then
							bestScore = scoreArray
							bestCategory = k
						end
					end
				end

				if not bestCategory then
					return nil, "No three matching pets"
				end
				local chosenGroup = candidatesByCategory[bestCategory]
				sortFuseCandidates(chosenGroup)
				local chosenPlan = { Category = bestCategory, Load = {}, Items = {} }

				for i = 1, 3 do
					table.insert(chosenPlan.Load, chosenGroup[i].Uid)
					table.insert(chosenPlan.Items, chosenGroup[i].Item)
				end

				return chosenPlan
			end)

			local runFuseStep = CTN_NO_VIRTUALIZE(function(fuseRunGeneration)
				local fuseRunSave = getFuseSaveData()
				if not fuseRunSave then
					return
				end

				if fuseRunSave.FusionLocked == true then
					if type(fuseRunSave.FusionEggReward) == "table" and os.clock() >= finishAidCooldownUntil then
						finishAidCooldownUntil = os.clock() + fuseRetryDelay
						callRemoteFunction("RF/Fusery/Finishaide")
					end

					return
				end

				local activePlan = planFuse(fuseRunSave)
				if not activePlan then
					return
				end

				if activePlan.Eject then
					for _, ejectUid in ipairs(activePlan.Eject) do
						if fuseRunGeneration ~= fuseGeneration then
							return
						end
						callRemoteFunction("RF/Fusery/EjectPet", ejectUid)
						task.wait(0.35)
					end

					return
				end

				local requiredPrice = fusePriceFor(activePlan.Items)
				local num = tonumber(fuseRunSave.Money)
				if requiredPrice and num and num < requiredPrice then
					return
				end

				for _, loadUid in ipairs(activePlan.Load) do
					if fuseRunGeneration ~= fuseGeneration then
						return
					end
					local LoadPet, loadSuccess = callRemoteFunction("RF/Fusery/LoadPet", loadUid)
					if not LoadPet or loadSuccess == false then
						loadFailureTimes[loadUid] = os.clock() + loadPetBackoff
						return
					end
					task.wait(0.35)
				end

				if fuseRunGeneration ~= fuseGeneration then
					return
				end
				local BeginFuse, beginFuseSuccess = callRemoteFunction("RF/Fusery/BeginFuse")

				if BeginFuse and beginFuseSuccess ~= false then
					finishAidCooldownUntil = os.clock() + fuseRetryDelay
				end
			end)

			local describeFuseStatus = CTN_NO_VIRTUALIZE(function(statusSave)
				if not statusSave then
					return "Fuse status unknown"
				end

				if statusSave.FusionLocked == true then
					return "Machine is fusing, waiting for the egg"
				end
				local statusPlan, planReason = planFuse(statusSave)
				if not statusPlan then
					return planReason or "No three matching pets"
				end

				if statusPlan.Eject then
					return string.format("Would eject %d %s that cannot finish a fuse", #statusPlan.Eject, getAssetDisplayName(statusPlan.Category))
				end
				local statusPrice = fusePriceFor(statusPlan.Items)
				local num = tonumber(statusSave.Money)
				local str3 = statusPrice and num and num < statusPrice and "  (not enough money)" or ""
				return string.format("Next fuse  -  3 %s for %s%s", getAssetDisplayName(statusPlan.Category), statusPrice and formatFuseMoney(statusPrice) or "?", str3)
			end)

			scheduler.Add(function()
				local previewSave = getFuseSaveData()

				if fusePreviewText and type(fusePreviewText.Set) == "function" then
					pcall(fusePreviewText.Set, fusePreviewText, describeFuseStatus(previewSave))
				end

				if not saeApi.Toggle(autoFuseToggle, false) or flag5 or os.clock() < fuseCooldownUntil then
					return false
				end
				flag5 = true
				fuseCooldownUntil = os.clock() + fuseLoopInterval
				local fuseGenerationSnapshot = fuseGeneration

				task.spawn(function()
					pcall(runFuseStep, fuseGenerationSnapshot)
					flag5 = false
					scheduler.Wake()
				end)

				return false
			end, 2)

			fusePreviewText = autoFuseSection:CreateText({ Name = "Fuse Preview", Text = "Fuse status unknown" })

			autoFuseToggle = autoFuseSection:CreateToggle({
				Name = "Auto Fuse Machine",
				Note = "Fuse 3 same pets into an egg, nonstop",
				Default = false,
				Callback = function()
					fuseGeneration += 1
					table.clear(loadFailureTimes)
					fuseCooldownUntil = 0
					scheduler.Wake()
				end,
			})

			autoFuseSection:CreateDropdown({
				Name = "Fuse Priority Mode",
				Options = fusePriorityOptions,
				Default = fusePriorityOptions[1],
				SubOf = autoFuseToggle,
				Callback = function(selectedFusePriority)
					if table.find(fusePriorityOptions, selectedFusePriority) then
						fusePriorityMode = selectedFusePriority
						scheduler.Wake()
					end
				end,
			})

			autoFuseSection:CreateDropdown({
				Name = "Pets To Use",
				Options = fusePetSourceOptions,
				Default = fusePetSourceOptions[1],
				SubOf = autoFuseToggle,
				Callback = function(selectedPetSource)
					if table.find(fusePetSourceOptions, selectedPetSource) then
						fusePetSource = selectedPetSource
						scheduler.Wake()
					end
				end,
			})

			autoFuseSection:CreateDropdown({
				Name = "Max Rarity to Fuse",
				Options = fuseRarityOptions,
				Default = fuseRarityLabelFor(6),
				SubOf = autoFuseToggle,
				Callback = function(selectedFuseRarity)
					fuseMaxRarity = fuseRarityValueByName[selectedFuseRarity] or fuseMaxRarity
					scheduler.Wake()
				end,
			})

			fixNoneLabel(autoFuseSection:CreateMultiDropdown({
				Name = "Specific Species to Fuse",
				Note = "Only fuse these species (empty = all)",
				Options = fuseSpeciesOptions,
				Default = {},
				SubOf = autoFuseToggle,
				Callback = function(selectedFuseSpecies)
					local speciesFilterSet = {}

					if type(selectedFuseSpecies) == "table" then
						for k, speciesEntryValue in pairs(selectedFuseSpecies) do
							k = speciesEntryValue == true and type(k) == "string" and k

							if k then
								speciesEntryValue = k
							else
								speciesEntryValue = type(speciesEntryValue) == "string" and speciesEntryValue
							end

							speciesEntryValue = speciesEntryValue or nil

							if speciesEntryValue and fuseSpeciesCategoryByName[speciesEntryValue] then
								speciesFilterSet[fuseSpeciesCategoryByName[speciesEntryValue]] = true
							end
						end
					end

					fuseSpeciesFilter = speciesFilterSet
					scheduler.Wake()
				end,
			}))

			local skipMutatedPetsToggle = nil

			skipMutatedPetsToggle = autoFuseSection:CreateToggle({
				Name = "Skip Mutated Pets",
				Default = true,
				SubOf = autoFuseToggle,
				Callback = function()
					flag3 = saeApi.Toggle(skipMutatedPetsToggle, true)
					scheduler.Wake()
				end,
			})

			local ejectIncompleteSlotsToggle = nil

			ejectIncompleteSlotsToggle = autoFuseSection:CreateToggle({
				Name = "Eject Incomplete Slots",
				Note = "Take out pets that can't make a set",
				Default = true,
				SubOf = autoFuseToggle,
				Callback = function()
					flag4 = saeApi.Toggle(ejectIncompleteSlotsToggle, true)
					scheduler.Wake()
				end,
			})
		end

		local save4 = tbl.Save

		if type(save4) == "table" and type(save4.FieldSignal) == "function" then
			for _, fuseWatchedField in ipairs({
				"Inventory",
				"EquippedAssets",
				"FusionSlots",
				"FusionLocked",
				"FusionEggReward",
				"Money",
			}) do
				local ok, result = pcall(save4.FieldSignal, fuseWatchedField)

				if ok and type(result) == "table" and type(result.Connect) == "function" then
					local ok2, result2 = pcall(result.Connect, result, function()
						if fuseWatchedField == "Money" then
							local nowWake = os.clock()
							if nowWake - (saeApi.LastFuseMoneyWake or 0) < 1.5 then return end
							saeApi.LastFuseMoneyWake = nowWake
						end
						scheduler.Wake()
					end)

					if ok2 and result2 then
						addCleanup(function()
							pcall(function()
								result2:Disconnect()
							end)
						end)
					end
				end
			end
		end
	end

	do
		local n = 2
		local favoriteWriteLimit = 25
		local favoriteCooldown = 4
		local favoriteRuleOptions = { "Match Any", "Match All" }
		local defaultMutations = { "Golden", "Silver", "Rainbow", "Boss", "Monstrous", "Sakura", "GreatBloom" }
		local str = "Any Mutation"
		local favoriteRarityOptions = { "Off" }
		local favoriteRarityValueByName = {}
		local favoriteSpeciesOptions = {}
		local favoriteSpeciesCategoryByName = {}
		local favoriteMutationOptions = { "Any Mutation" }
		local favoriteMutationIdByName = {}
		local directory = tbl.Assets and tbl.Assets.Directory
		local favoriteRarityNameByNumber = {}
		local favoriteSpeciesRecords = {}

		if type(directory) == "table" then
			for k, favAssetEntry in pairs(directory) do
				local rarity = type(favAssetEntry) == "table" and favAssetEntry.Rarity or nil
				local flag = type(rarity) == "table"

				if flag then
					flag = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				local favEntryRarity = flag or nil

				if favEntryRarity then
					local rarityName = tostring(rarity.DisplayName or rarity._id or favEntryRarity)
					favoriteRarityNameByNumber[favEntryRarity] = favoriteRarityNameByNumber[favEntryRarity] or rarityName
					local insert = table.insert
					local favSpeciesRecord = { Category = tostring(k) }
					local tostring = tostring
					k = favAssetEntry.DisplayName or k
					favSpeciesRecord.Name = tostring(k)
					favSpeciesRecord.Rarity = favEntryRarity
					favSpeciesRecord.RarityName = rarityName
					insert(favoriteSpeciesRecords, favSpeciesRecord)
				end
			end
		end

		local favSortedRarities = {}

		for k in pairs(favoriteRarityNameByNumber) do
			table.insert(favSortedRarities, k)
		end

		table.sort(favSortedRarities)

		for _, favRarityNumber in ipairs(favSortedRarities) do
			local str2 = string.format("%d - %s", favRarityNumber, favoriteRarityNameByNumber[favRarityNumber])
			table.insert(favoriteRarityOptions, str2)
			favoriteRarityValueByName[str2] = favRarityNumber
		end

		table.sort(favoriteSpeciesRecords, function(leftFavSpecies, rightFavSpecies)
			if leftFavSpecies.Rarity ~= rightFavSpecies.Rarity then
				return leftFavSpecies.Rarity < rightFavSpecies.Rarity
			end
			return leftFavSpecies.Name < rightFavSpecies.Name
		end)

		for _, favSpeciesRecord2 in ipairs(favoriteSpeciesRecords) do
			local str2 = string.format("%s [%s]", favSpeciesRecord2.Name, favSpeciesRecord2.RarityName)

			if favoriteSpeciesCategoryByName[str2] then
				str2 = string.format("%s [%s] (%s)", favSpeciesRecord2.Name, favSpeciesRecord2.RarityName, favSpeciesRecord2.Category)
			end

			table.insert(favoriteSpeciesOptions, str2)
			favoriteSpeciesCategoryByName[str2] = favSpeciesRecord2.Category
		end

		local mutationIdList = {}
		local mutations = tbl.Mutations

		if type(mutations) == "table" and type(mutations.IdSet) == "table" then
			for k in pairs(mutations.IdSet) do
				table.insert(mutationIdList, tostring(k))
			end
		end

		if #mutationIdList == 0 then
			mutationIdList = table.clone(defaultMutations)
		end

		table.sort(mutationIdList, function(leftMutation, rightMutation)
			return mutationLabel(leftMutation) < mutationLabel(rightMutation)
		end)

		for _, mutationId in ipairs(mutationIdList) do
			local mutationDisplayName = mutationLabel(mutationId)
			table.insert(favoriteMutationOptions, mutationDisplayName)
			favoriteMutationIdByName[mutationDisplayName] = mutationId
		end

		local autoFavoritePetToggle = nil
		local autoFavoriteEquippedToggle = nil
		local autoUnfavoriteEquippedToggle = nil
		local favoritePreviewText = nil
		local favoriteRuleMode = favoriteRuleOptions[2]
		local favoriteMinRarity = nil
		local flag = false
		local favoriteMutationSet = {}
		local favoriteMinValue = 0
		local alwaysFavoriteSpeciesSet = {}
		local flag2 = false
		local favoriteWriteCooldownUntil = 0
		local favoriteUidCooldowns = {}

		local getFavoriteSaveData = CTN_NO_VIRTUALIZE(function()
			local save = tbl.Save
			if type(save) ~= "table" or type(save.Get) ~= "function" then
				return nil
			end
			local ok, result = pcall(save.Get)
			return ok and type(result) == "table" and result or nil
		end)

		local getFavoriteAssetEntry = CTN_NO_VIRTUALIZE(function(favCategory)
			local directory2 = tbl.Assets and tbl.Assets.Directory
			return type(directory2) == "table" and directory2[tostring(favCategory)] or nil
		end)

		local getFavoriteRarity = CTN_NO_VIRTUALIZE(function(favRarityCategory)
			local favAssetEntry2 = getFavoriteAssetEntry(favRarityCategory)
			local rarity = type(favAssetEntry2) == "table" and favAssetEntry2.Rarity or nil
			local flag3 = type(rarity) == "table"

			if flag3 then
				flag3 = tonumber(rarity.RarityNumber or rarity.Rank)
			end

			return flag3 or 0
		end)

		local computeFavoriteIncome = CTN_NO_VIRTUALIZE(function(favItem)
			local favAssetEntry3 = getFavoriteAssetEntry(favItem.Category)
			local favEarningRate = type(favAssetEntry3) == "table" and tonumber(favAssetEntry3.EarningRate) or 0
			local favScale = tonumber(favItem.Scale) or 0
			if favEarningRate <= 0 or favScale <= 0 then
				return 0
			end
			local favScaleFactor = favScale > 5 and (favScale / 5) ^ 1.2 * 19.637875755794113 or favScale ^ 1.85
			local mutations2 = tbl.Mutations
			local flag3 = type(mutations2) == "table" and type(mutations2.EarningsFor) == "function"
			local favMutationMultiplier = 1

			if flag3 then
				local ok
				ok, favMutationMultiplier = pcall(mutations2.EarningsFor, type(favItem.Mutations) == "table" and favItem.Mutations or {})
				ok = ok and type(favMutationMultiplier) == "number"
				local favDefaultMultiplier = 1

				if not ok then
					favMutationMultiplier = favDefaultMultiplier
				end
			end

			return favEarningRate * favScaleFactor * favMutationMultiplier
		end)

		local buildMutationSet = CTN_NO_VIRTUALIZE(function(mutationItem)
			local mutationSet = {}

			if type(mutationItem.Mutations) == "table" then
				for k, mutation in pairs(mutationItem.Mutations) do
					if type(mutation) == "string" then
						mutationSet[mutation] = true
					elseif mutation == true and type(k) == "string" then
						mutationSet[k] = true
					end
				end
			end

			if type(mutationItem.BaseMutation) == "string" and mutationItem.BaseMutation ~= "" then
				mutationSet[mutationItem.BaseMutation] = true
			end

			return mutationSet
		end)

		local matchesFavoriteRules = CTN_NO_VIRTUALIZE(function(ruleItem)
			if alwaysFavoriteSpeciesSet[tostring(ruleItem.Category)] then
				return true
			end
			local passedChecks = 0
			local totalChecks = 0

			if favoriteMinRarity then
				totalChecks = 1

				if getFavoriteRarity(ruleItem.Category) >= favoriteMinRarity then
					passedChecks = 1
				end
			end

			if flag or next(favoriteMutationSet) ~= nil then
				totalChecks += 1
				local itemMutations = buildMutationSet(ruleItem)

				if flag and next(itemMutations) ~= nil then
					passedChecks += 1
				else
					local flag3 = false

					for k in pairs(itemMutations) do
						if favoriteMutationSet[k] then
							flag3 = true
							break
						end
					end

					if flag3 then
						passedChecks += 1
					end
				end
			end

			if favoriteMinValue > 0 then
				totalChecks += 1

				if favoriteMinValue <= computeFavoriteIncome(ruleItem) then
					passedChecks += 1
				end
			end

			if totalChecks == 0 then
				return false
			end

			if favoriteRuleMode == favoriteRuleOptions[2] then
				return passedChecks == totalChecks
			end
			return passedChecks > 0
		end)

		local isUidCoolingDown = CTN_NO_VIRTUALIZE(function(cooldownUid)
			return (favoriteUidCooldowns[cooldownUid] or 0) > os.clock()
		end)

		local collectFavoriteTargets = CTN_NO_VIRTUALIZE(function(favoriteSave)
			local favoriteUidList = {}
			local favIterator, favIterState, favIterControl = pairs(favoriteSave.Inventory or {})
			local favoriteMatchCount = 0

			for k, favInventoryItem in favIterator, favIterState, favIterControl do
				if type(favInventoryItem) == "table" and matchesFavoriteRules(favInventoryItem) then
					favoriteMatchCount += 1

					if favInventoryItem.IsFavorite ~= true and not isUidCoolingDown(k) then
						table.insert(favoriteUidList, k)
					end
				end
			end

			return favoriteUidList, favoriteMatchCount
		end)

		local collectEquippedTargets = CTN_NO_VIRTUALIZE(function(equippedSave, favoriteMode, unfavoriteMode)
			local equippedUidList = {}
			local inventory = equippedSave.Inventory or {}
			local pairs = pairs
			local equippedAssets = equippedSave.EquippedAssets or {}

			for _, equippedAsset in pairs(equippedAssets) do
				local equippedItem = inventory[equippedAsset]

				if type(equippedItem) == "table" and not isUidCoolingDown(equippedAsset) then
					if favoriteMode then
						if equippedItem.IsFavorite ~= true then
							table.insert(equippedUidList, equippedAsset)
						end
					else
						local flag3 = equippedItem.IsFavorite == true

						if flag3 then
							flag3 = not (unfavoriteMode and matchesFavoriteRules(equippedItem))
						end

						if flag3 then
							table.insert(equippedUidList, equippedAsset)
						end
					end
				end
			end

			return equippedUidList
		end)

		local writeFavorites = CTN_NO_VIRTUALIZE(function(favoriteUids, setFavorite)
			local rePetSatchelWriteFavourite = networking:FindFirstChild("RE/PetSatchel/WriteFavourite")
			if not rePetSatchelWriteFavourite or not rePetSatchelWriteFavourite:IsA("RemoteEvent") then
				return
			end

			for i, favoriteUid in ipairs(favoriteUids) do
				if not (favoriteWriteLimit < i) then
					favoriteUidCooldowns[favoriteUid] = os.clock() + favoriteCooldown
					pcall(rePetSatchelWriteFavourite.FireServer, rePetSatchelWriteFavourite, favoriteUid, setFavorite)
					task.wait(0.12)
					continue
				end

				break
			end
		end)

		local dispatchFavoriteWrite = CTN_NO_VIRTUALIZE(function(targetUids, favoriteValue)
			if flag2 or #targetUids == 0 then
				return false
			end
			flag2 = true
			favoriteWriteCooldownUntil = os.clock() + n

			task.spawn(function()
				pcall(writeFavorites, targetUids, favoriteValue)
				flag2 = false
				scheduler.Wake()
			end)

			return true
		end)

		scheduler.Add(function()
			local favoriteUpdateSave = getFavoriteSaveData()
			if not favoriteUpdateSave then
				return false
			end
			local autoFavoriteEnabled = saeApi.Toggle(autoFavoritePetToggle, false)
			local favoriteTargetUids, favoriteTargetCount = collectFavoriteTargets(favoriteUpdateSave)

			if favoritePreviewText and type(favoritePreviewText.Set) == "function" then
				local pairs = pairs
				local inventory = favoriteUpdateSave.Inventory or {}
				local alreadyFavoritedCount = 0

				for _, scanItem in pairs(inventory) do
					if type(scanItem) == "table" and scanItem.IsFavorite == true then
						alreadyFavoritedCount += 1
					end
				end

				pcall(favoritePreviewText.Set, favoritePreviewText, string.format("Favorite matches  -  %d pets, %d to mark  |  %d favorited", favoriteTargetCount, #favoriteTargetUids, alreadyFavoritedCount))
			end

			local favoriteBusySnapshot = flag2
			local flag3

			if flag2 then
				flag3 = favoriteBusySnapshot
			else
				flag3 = os.clock() < favoriteWriteCooldownUntil
			end

			if flag3 then
				return false
			end

			if autoFavoriteEnabled and dispatchFavoriteWrite(favoriteTargetUids, true) then
				return false
			end

			if saeApi.Toggle(autoFavoriteEquippedToggle, false) then
				if dispatchFavoriteWrite(collectEquippedTargets(favoriteUpdateSave, true, false), true) then
					return false
				end
			elseif saeApi.Toggle(autoUnfavoriteEquippedToggle, false) then
				dispatchFavoriteWrite(collectEquippedTargets(favoriteUpdateSave, false, autoFavoriteEnabled), false)
			end

			return false
		end, 2)

		favoritePreviewText = autoFavoriteSection:CreateText({ Name = "Favorite Preview", Text = "Favorite matches  -  0 pets" })

		autoFavoritePetToggle = autoFavoriteSection:CreateToggle({
			Name = "Auto Favorite Pet",
			Note = "Favorite pets matching the rules below",
			Default = false,
			Callback = function()
				table.clear(favoriteUidCooldowns)
				scheduler.Wake()
			end,
		})

		autoFavoriteSection:CreateButton({
			Name = "Favorite Pets Now",
			Note = "Favorite matching pets once",
			ButtonText = "Favorite",
			ConfirmText = "Done!",
			SubOf = autoFavoritePetToggle,
			Callback = function()
				local favoriteButtonSave = getFavoriteSaveData()

				if favoriteButtonSave then
					dispatchFavoriteWrite(collectFavoriteTargets(favoriteButtonSave), true)
				end
			end,
		})

		autoFavoriteSection:CreateDropdown({
			Name = "Favorite Rule",
			Note = "Pass any check or all checks",
			Options = favoriteRuleOptions,
			Default = favoriteRuleOptions[2],
			SubOf = autoFavoritePetToggle,
			Callback = function(selectedFavoriteRule)
				if table.find(favoriteRuleOptions, selectedFavoriteRule) then
					favoriteRuleMode = selectedFavoriteRule
					scheduler.Wake()
				end
			end,
		})

		autoFavoriteSection:CreateDropdown({
			Name = "Favorite Min Rarity",
			Note = "Favorite pets of the chosen rarity and every rarity above it (Off = skip)",
			Options = favoriteRarityOptions,
			Default = "Off",
			SubOf = autoFavoritePetToggle,
			Callback = function(selectedFavoriteRarity)
				favoriteMinRarity = favoriteRarityValueByName[selectedFavoriteRarity]
				scheduler.Wake()
			end,
		})

		fixNoneLabel(autoFavoriteSection:CreateMultiDropdown({
			Name = "Favorite Mutations",
			Note = "Mutation check (empty = skip)",
			Options = favoriteMutationOptions,
			Default = {},
			SubOf = autoFavoritePetToggle,
			Callback = function(selectedMutations)
				local selectedMutationSet = {}
				local flag3 = false

				if type(selectedMutations) == "table" then
					for k, mutationEntryValue in pairs(selectedMutations) do
						k = mutationEntryValue == true and type(k) == "string" and k

						if k then
							mutationEntryValue = k
						else
							mutationEntryValue = type(mutationEntryValue) == "string" and mutationEntryValue
						end

						local mutationName = mutationEntryValue or nil

						if mutationName == str then
							flag3 = true
						elseif mutationName then
							selectedMutationSet[favoriteMutationIdByName[mutationName] or mutationName] = true
						end
					end
				end

				flag = flag3
				favoriteMutationSet = selectedMutationSet
				scheduler.Wake()
			end,
		}))

		local favoriteValueUnitConfig = {
			["K/s"] = { Min = 0, Max = 1000, Mult = 1000 },
			["M/s"] = { Min = 0, Max = 1000, Mult = 1000000 },
			["B/s"] = { Min = 0, Max = 100, Mult = 1e9 },
		}

		local favoriteCurrentValue = 0
		local str2 = "M/s"

		local applyFavoriteValue = CTN_NO_VIRTUALIZE(function(favRawValue, favUnitLabel)
			if favRawValue ~= nil then
				favoriteCurrentValue = math.max(0, math.floor(tonumber(favRawValue) or favoriteCurrentValue))
			end

			if favUnitLabel ~= nil then
				str2 = tostring(favUnitLabel)
			end

			favoriteMinValue = favoriteCurrentValue * (favoriteValueUnitConfig[str2] or favoriteValueUnitConfig["M/s"]).Mult
			scheduler.Wake()
		end)

		createValueSlider(autoFavoriteSection, {
			Name = "Min Favorite Value",
			Note = "Value check (0 = skip)",
			SubOf = autoFavoritePetToggle,
			Legacy = "Favorite Min Value",
			SectionName = "Auto Favorite",
			OnRaw = function(favRawAmount)
				applyFavoriteValue(math.floor(favRawAmount / 1000), "K/s")
			end,
		})

		fixNoneLabel(autoFavoriteSection:CreateMultiDropdown({
			Name = "Always Favorite Species",
			Note = "Always favorite these species",
			Options = favoriteSpeciesOptions,
			Default = {},
			SubOf = autoFavoritePetToggle,
			Callback = function(selectedAlwaysSpecies)
				local alwaysSpeciesSet = {}

				if type(selectedAlwaysSpecies) == "table" then
					for k, alwaysSpeciesValue in pairs(selectedAlwaysSpecies) do
						k = alwaysSpeciesValue == true and type(k) == "string" and k or type(alwaysSpeciesValue) == "string" and alwaysSpeciesValue
						local alwaysSpeciesName = k or nil

						if alwaysSpeciesName and favoriteSpeciesCategoryByName[alwaysSpeciesName] then
							alwaysSpeciesSet[favoriteSpeciesCategoryByName[alwaysSpeciesName]] = true
						end
					end
				end

				alwaysFavoriteSpeciesSet = alwaysSpeciesSet
				scheduler.Wake()
			end,
		}))

		autoFavoriteEquippedToggle = autoFavoriteSection:CreateToggle({
			Name = "Auto Favorite Equipped",
			Note = "Keep equipped pets favorited",
			Default = false,
			Callback = function()
				scheduler.Wake()
			end,
		})

		autoUnfavoriteEquippedToggle = autoFavoriteSection:CreateToggle({
			Name = "Auto Unfavorite Equipped",
			Note = "Unfavorite equipped pets not in the rules",
			Default = false,
			Callback = function()
				scheduler.Wake()
			end,
		})

		autoFavoriteSection:CreateButton({
			Name = "Favorite Equipped Now",
			Note = "Favorite all equipped pets once",
			ButtonText = "Favorite",
			ConfirmText = "Done!",
			Callback = function()
				local favoriteEquippedSave = getFavoriteSaveData()

				if favoriteEquippedSave then
					dispatchFavoriteWrite(collectEquippedTargets(favoriteEquippedSave, true, false), true)
				end
			end,
		})

		autoFavoriteSection:CreateButton({
			Name = "Unfavorite Equipped Now",
			Note = "Unfavorite all equipped pets once",
			ButtonText = "Unfavorite",
			ConfirmText = "Done!",
			Callback = function()
				local unfavoriteEquippedSave = getFavoriteSaveData()

				if unfavoriteEquippedSave then
					dispatchFavoriteWrite(collectEquippedTargets(unfavoriteEquippedSave, false, false), false)
				end
			end,
		})
	end

	local save = tbl.Save

	if type(save) == "table" and type(save.FieldSignal) == "function" then
		for _, favoriteWatchedField in ipairs({ "Inventory", "EquippedAssets" }) do
			local ok, result = pcall(save.FieldSignal, favoriteWatchedField)

			if ok and type(result) == "table" and type(result.Connect) == "function" then
				local ok2, result2 = pcall(result.Connect, result, function()
					scheduler.Wake()
				end)

				if ok2 and result2 then
					addCleanup(function()
						pcall(function()
							result2:Disconnect()
						end)
					end)
				end
			end
		end
	end




	local characterSection, combatSection

	do
		local playerTab = linkhiveWindow:CreateTab({ Name = "Player", SectionsExpanded = true })
		saeApi.EspSection = playerTab:CreateSection({ Name = "ESP", Expanded = false })
		local movementSection = playerTab:CreateSection({ Name = "Movement", Expanded = true })
		characterSection = playerTab:CreateSection({ Name = "Character", Expanded = true })
		combatSection = playerTab:CreateSection({ Name = "Combat", Expanded = true })
		local createToggle = nil
		local boostSpeed = 350
		local connection = nil
		local flag4 = false

		local getLocalParts = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			character = character and character:FindFirstChildOfClass("Humanoid")
			if humanoidRootPart and character and character.Health > 0 then
				return humanoidRootPart, character
			end
			return nil, nil
		end)

		local stopSpeedBoost = CTN_NO_VIRTUALIZE(function()
			if not flag4 then
				return
			end
			flag4 = false
			local rootPartC, humanoid = getLocalParts()
			if not rootPartC then
				return
			end
			local assemblyLinearVelocity = rootPartC.AssemblyLinearVelocity
			local moveDirection = humanoid.MoveDirection
			local vector = Vector3.new(moveDirection.X, 0, moveDirection.Z)
			local vector2 = vector.Magnitude > 0.001 and vector.Unit * humanoid.WalkSpeed or Vector3.zero

			pcall(function()
				rootPartC.AssemblyLinearVelocity = Vector3.new(vector2.X, assemblyLinearVelocity.Y, vector2.Z)
			end)
		end)

		local function clearSpeedBoost()
			if connection then
				connection:Disconnect()
				connection = nil
			end

			stopSpeedBoost()
			saeApi.Shield("speed", false)
		end

		local function startSpeedBoost()
			if connection then
				return
			end
			saeApi.Shield("speed", true)

			local speedBoostBeat = CTN_NO_VIRTUALIZE(function()
				if saeApi.Steal.Active or saeApi.Flying or saeApi.Driving > 0 or saeApi.Treadmill.Riding then
					flag4 = false
					return
				end
				local rootPartD, humanoid2 = getLocalParts()
				if not rootPartD or humanoid2.Sit or humanoid2.PlatformStand then
					flag4 = false
					return
				end
				local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
				if num and num > workspace:GetServerTimeNow() then
					flag4 = false
					return
				end
				local moveDirection = humanoid2.MoveDirection
				local vector = Vector3.new(moveDirection.X, 0, moveDirection.Z)
				if vector.Magnitude <= 0.001 then
					stopSpeedBoost()
					return
				end
				local boost = boostSpeed

				local sc = saeApi.SafeCarry

				if sc.StopMode or sc.Teleport or saeApi.Steal.Carrying then
					boost = math.min(boost, math.max(saeApi.WalkSpeed(), 16) * sc.Cap(math.huge))
				end
				local boostVelocity = vector.Unit * boost
				local assemblyLinearVelocity = rootPartD.AssemblyLinearVelocity

				pcall(function()
					rootPartD.AssemblyLinearVelocity = Vector3.new(boostVelocity.X, assemblyLinearVelocity.Y, boostVelocity.Z)
				end)

				flag4 = true
			end)
			connection = RunService.Heartbeat:Connect(speedBoostBeat)
		end

		saeApi.SpeedForced = false

		local function updateSpeedBoost()
			if saeApi.Toggle(createToggle, false) or saeApi.SpeedForced then
				startSpeedBoost()
			else
				clearSpeedBoost()
			end
		end

		local flag5 = false
		local flag6 = false
		local flag7 = false

		saeApi.SetSpeedForced = function(forced)
			saeApi.SpeedForced = forced == true
			flag5 = true
			updateSpeedBoost()
		end

		local speedToggleConfig = {
			Name = "Speed Boost",
			Default = false,
			Callback = function()
				if (saeApi.SafeCarry.StopMode or saeApi.SafeCarry.Teleport or saeApi.SafeCarry.InstantSteal) and saeApi.Toggle(createToggle, false) and LinkhiveLib and LinkhiveLib.Banner then
					local fastMethodName = saeApi.SafeCarry.StopMode and "Delivery Stop" or (saeApi.SafeCarry.Teleport and "Instant TP" or "Instant Steal")
					LinkhiveLib.Banner(fastMethodName .. ": max 115%, faster = bug", 5)
				end
				if saeApi.SpeedForced and not saeApi.Toggle(createToggle, false) then
					flag5 = true
					flag7 = true
				end

				updateSpeedBoost()
			end,
		}

		createToggle = movementSection.CreateToggle
		createToggle = createToggle(movementSection, speedToggleConfig)

		local toggleBeat = CTN_NO_VIRTUALIZE(function()
			if flag7 then
				flag7 = false

				if type(v.Notify) == "function" then
					pcall(v.Notify, "Speed Boost", "Speed Boost must stay on while Invisibility is on.", 5)
				end
			end

			if not flag5 then
				return
			end
			flag5 = false
			local flag8

			if saeApi.SpeedForced and not saeApi.Toggle(createToggle, false) then
				flag6 = true
				flag8 = true
			else
				local flag9 = not saeApi.SpeedForced and flag6
				flag8 = nil

				if flag9 then
					flag6 = false
					flag8 = nil

					if saeApi.Toggle(createToggle, false) then
						flag8 = false
					end
				end
			end

			if flag8 ~= nil then
				for _, methodName in ipairs({ "Set", "SetValue" }) do
					local ok, result = pcall(function()
						return createToggle[methodName]
					end)

					if not (ok and type(result) == "function" and pcall(result, createToggle, flag8)) then
					continue
				end
				break
			end
		end
		end)
		local connection2 = RunService.Heartbeat:Connect(toggleBeat)

		addCleanup(function()
			connection2:Disconnect()
		end)

		movementSection:CreateSlider({
			Name = "Boost Speed",
			Min = 20,
			Max = 1000,
			Default = 350,
			Increment = 5,
			Unit = "studs/s",
			Callback = function(sliderValue)
				boostSpeed = math.clamp(tonumber(sliderValue) or 350, 20, 1000)
			end,
		})

		addCleanup(clearSpeedBoost)
		local infiniteJumpToggle = nil
		local connection3 = nil

		local function stopInfiniteJump()
			if connection3 then
				connection3:Disconnect()
				connection3 = nil
			end

			saeApi.Shield("jump", false)
		end

		infiniteJumpToggle = movementSection:CreateToggle({
			Name = "Infinite Jump",
			Default = false,
			Callback = function()
				if not saeApi.Toggle(infiniteJumpToggle, false) then
					stopInfiniteJump()
					return
				end

				if connection3 then
					return
				end
				saeApi.Shield("jump", true)

				connection3 = UserInputService.JumpRequest:Connect(function()
					local character = localPlayer.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")

					if humanoid then
						pcall(function()
							humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
						end)
					end
				end)
			end,
		})

		addCleanup(stopInfiniteJump)
	end

	do
		local invisibilityToggle = nil
		local flag4 = false
		local flag5 = true
		local flag6 = false
		local flag7 = false
		local flag8 = false
		local lastInvisApplied = nil
		local autoRotateHumanoid = nil
		local hipHeight = 999

		local shouldApplyInvis = CTN_NO_VIRTUALIZE(function()
			return flag4 and not saeApi.InvisSuspended and not saeApi.InvisMech
		end)

		local getHumanoid = CTN_NO_VIRTUALIZE(function(character)
			return character and character:FindFirstChildOfClass("Humanoid") or nil
		end)

		local findNetworkingChild = CTN_NO_VIRTUALIZE(function(remoteName)
			return networking:FindFirstChild(remoteName)
		end)

		local isInvisApplied = CTN_NO_VIRTUALIZE(function(character2)
			return character2 ~= nil and character2:GetAttribute("InvisApplied") == true
		end)

		local askTreadmillDoff = CTN_NO_VIRTUALIZE(function()
			local AskDoff = findNetworkingChild("RF/Treadmill/AskDoff")

			if AskDoff and AskDoff:IsA("RemoteFunction") then
				for i = 1, 2 do
					pcall(AskDoff.InvokeServer, AskDoff)
				end
			end
		end)

		local fireRigWipe = CTN_NO_VIRTUALIZE(function(rigArg)
			local AskRigWipe = findNetworkingChild("RE/RigSync/AskRigWipe")

			if AskRigWipe and AskRigWipe:IsA("RemoteEvent") then
				pcall(AskRigWipe.FireServer, AskRigWipe, rigArg)
			end
		end)

		local stashTools = CTN_NO_VIRTUALIZE(function(character3)
			local backpack = localPlayer:FindFirstChildOfClass("Backpack")

			for _, child in ipairs(character3:GetChildren()) do
				if child:IsA("Humanoid") then
					pcall(child.UnequipTools, child)
				end
			end

			if backpack then
				for _, child in ipairs(character3:GetChildren()) do
					if child:IsA("Tool") then
						pcall(function()
							child.Parent = backpack
						end)
					end
				end
			end

			for i = 1, 3 do
				RunService.Heartbeat:Wait()
			end
		end)

		local killCharacter = CTN_NO_VIRTUALIZE(function(character4)
			local humanoid3 = getHumanoid(character4)
			if not character4 or not humanoid3 then
				return false
			end
			stashTools(character4)
			askTreadmillDoff()

			pcall(function()
				humanoid3:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
				humanoid3.BreakJointsOnDeath = true
				humanoid3.RequiresNeck = true
				humanoid3.Health = 0
			end)

			pcall(function()
				humanoid3:ChangeState(Enum.HumanoidStateType.Dead)
			end)

			pcall(function()
				character4:BreakJoints()
			end)

			fireRigWipe(character4)
			return true
		end)

		local setupInvisibilityRig = CTN_NO_VIRTUALIZE(function(parent)
			local humanoid4 = getHumanoid(parent)
			local invisSetupDeadline = os.clock() + 10

			while true do
				if os.clock() < invisSetupDeadline and flag5 and parent.Parent then
					humanoid4 = humanoid4 or getHumanoid(parent)
					if not (humanoid4 and parent:FindFirstChild("HumanoidRootPart") and parent:FindFirstChild("Head")) then
						task.wait()
						continue
					end
				end

				break
			end

			local humanoidRootPart = parent:FindFirstChild("HumanoidRootPart")
			if not shouldApplyInvis() or not humanoid4 or not humanoidRootPart or not parent:FindFirstChild("Head") then
				return false
			end
			task.wait(0.05)
			if not shouldApplyInvis() or parent.Parent == nil then
				return false
			end

			for i = 1, 2 do
				pcall(humanoid4.UnequipTools, humanoid4)
			end

			if type(replicatesignal) == "function" then
				for i = 1, 2 do
					pcall(replicatesignal, humanoid4.ServerBreakJoints)
				end
			end

			local hipHeight2 = humanoid4.HipHeight

			pcall(function()
				humanoid4.HipHeight = hipHeight
			end)

			for _, child in ipairs(parent:GetChildren()) do
				if child:IsA("Accessory") or child:IsA("BasePart") and child ~= humanoidRootPart then
					pcall(function()
						child.Parent = nil
					end)
				end
			end

			task.wait(0.12)

			local function restoreHipHeight()
				pcall(function()
					humanoid4.HipHeight = hipHeight2
				end)

				for _, child in ipairs(parent:GetChildren()) do
					if child:IsA("Humanoid") and child.HipHeight ~= hipHeight2 then
						pcall(function()
							child.HipHeight = hipHeight2
						end)
					end
				end
			end

			if parent.Parent == nil then
				restoreHipHeight()
				return false
			end
			local motor6D = Instance.new("Motor6D")
			motor6D.Name = "RightWrist"
			motor6D.C0 = CFrame.new(1.2, 0, 0)
			motor6D.C1 = CFrame.new()
			motor6D.Part0 = humanoidRootPart
			motor6D.Parent = humanoidRootPart
			local part = Instance.new("Part")
			part.Name = "RightHand"
			part.Size = Vector3.new(0.2, 0.2, 0.2)
			part.Transparency = 1
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.CFrame = humanoidRootPart.CFrame * motor6D.C0
			motor6D.Part1 = part
			part.Parent = parent

			pcall(function()
				humanoidRootPart.CanCollide = false
			end)

			restoreHipHeight()
			parent:SetAttribute("InvisApplied", true)

			task.delay(1, function()
				local LinkhiveToolKeeper = (typeof(getgenv) == "function" and getgenv() or _G).LinkhiveToolKeeper

				if parent.Parent and type(LinkhiveToolKeeper) == "function" then
					pcall(LinkhiveToolKeeper)
				end
			end)

			task.delay(0.2, function()
				if humanoidRootPart.Parent then
					pcall(function()
						humanoidRootPart.CanCollide = true
					end)
				end
			end)

			local connection = parent.ChildAdded:Connect(function(child)
				if child:IsA("Humanoid") then
					task.defer(function()
						if child.HipHeight ~= hipHeight2 then
							pcall(function()
								child.HipHeight = hipHeight2
							end)
						end
					end)
				end
			end)

			local connection2 = nil

			connection2 = parent.AncestryChanged:Connect(function(child, parent2)
				if parent2 == nil then
					connection:Disconnect()
					connection2:Disconnect()
				end
			end)

			return true
		end)

		local isPlayerBusy = CTN_NO_VIRTUALIZE(function()
			local active = saeApi.Steal.Active or saeApi.Steal.Carrying or saeApi.Flying

			if not active then
				active = (saeApi.Driving or 0) > 0
			end

			return active
		end)

		saeApi.RequestRespawn = function()
			flag8 = true
		end

		local runInvisibilityRespawn = CTN_NO_VIRTUALIZE(function()
			flag6 = true
			local respawnFlag = flag8

			while true do
				local flag9 = flag5

				if flag5 then
					flag9 = isPlayerBusy() or not saeApi.ClaimMovement("invisibility")
				end

				if flag9 then
					task.wait(0.2)
					continue
				end
				break
			end

			local character = localPlayer.Character

			if flag5 and character and (respawnFlag or isInvisApplied(character) ~= shouldApplyInvis()) and getHumanoid(character) then
				flag8 = false
				healState.Paused = true
				saeApi.ShieldPaused = true
				pcall(saeApi.UndoSwap)
				task.wait()
				killCharacter(localPlayer.Character)
				local invisCycleDeadline = os.clock() + 60
				local rigWipeInterval = os.clock() + 8

				while flag5 and os.clock() < invisCycleDeadline and localPlayer.Character == character do
					if rigWipeInterval <= os.clock() then
						rigWipeInterval = os.clock() + 8
						fireRigWipe(character)
					end

					task.wait(0.05)
				end

				task.wait(0.1)

				while flag5 and flag7 do
					task.wait(0.05)
				end
			end

			healState.Paused = false
			saeApi.ShieldPaused = false
			saeApi.ReleaseMovement("invisibility")
			flag6 = false
		end)

		local connection = localPlayer.CharacterAdded:Connect(function(character)
			if not shouldApplyInvis() then
				return
			end
			flag7 = true
			saeApi.ShieldPaused = true

			task.spawn(function()
				pcall(setupInvisibilityRig, character)
				flag7 = false

				if not flag6 then
					saeApi.ShieldPaused = false
				end
			end)
		end)

		local thread = task.spawn(function()
			while flag5 do
				local character = localPlayer.Character
				local addedHumanoid = getHumanoid(character)

				if not flag6 and not flag7 and character and addedHumanoid and addedHumanoid.Health > 0 and (flag8 or isInvisApplied(character) ~= shouldApplyInvis()) then
					runInvisibilityRespawn()
				end

				local invisApplied = isInvisApplied(localPlayer.Character)

				if invisApplied ~= lastInvisApplied then
					lastInvisApplied = invisApplied
					saeApi.SetSpeedForced(invisApplied)
				end

				task.wait(0.25)
			end
		end)

		local invisBeat = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			if not character or not isInvisApplied(character) then
				return
			end
			local rightHand = character:FindFirstChild("RightHand")
			local tool = character:FindFirstChildWhichIsA("Tool")
			local handle = tool and tool:FindFirstChild("Handle")
			if not rightHand or not handle or not handle:IsA("BasePart") then
				return
			end
			local cframe = CFrame.new()

			for _, child in ipairs(rightHand:GetChildren()) do
				if child:IsA("JointInstance") and child.Name == "RightGrip" and child.Part1 == handle then
					cframe = child.C0 * child.C1:Inverse()

					if child.Enabled then
						child.Enabled = false
					end
				end
			end

			pcall(function()
				handle.CFrame = rightHand.CFrame * cframe
				handle.AssemblyLinearVelocity = Vector3.zero
				handle.AssemblyAngularVelocity = Vector3.zero
			end)
		end)
		local connection2 = RunService.Heartbeat:Connect(invisBeat)

		addCleanup(function()
			connection2:Disconnect()
		end)

		local invisHandBeat = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			local handHumanoid = getHumanoid(character)
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			if not handHumanoid or not humanoidRootPart or handHumanoid.Health <= 0 then
				return
			end
			local flag9 = isInvisApplied(character) and not saeApi.Steal.Active and not saeApi.Flying

			if flag9 then
				flag9 = (saeApi.Driving or 0) == 0
			end

			if flag9 then
				flag9 = not (saeApi.Treadmill and saeApi.Treadmill.Riding)
			end

			if not (flag9 and not handHumanoid.Sit and not handHumanoid.PlatformStand) then
				if autoRotateHumanoid == handHumanoid then
					autoRotateHumanoid = nil

					pcall(function()
						handHumanoid.AutoRotate = true
					end)
				end

				return
			end

			if handHumanoid.AutoRotate then
				pcall(function()
					handHumanoid.AutoRotate = false
				end)
			end

			autoRotateHumanoid = handHumanoid
			local moveDirection = handHumanoid.MoveDirection
			local vector = Vector3.new(moveDirection.X, 0, moveDirection.Z)

			if vector.Magnitude > 0.01 then
				pcall(function()
					humanoidRootPart.CFrame = CFrame.lookAt(humanoidRootPart.Position, humanoidRootPart.Position + vector.Unit)
				end)
			end
		end)
		local connection3 = RunService.Heartbeat:Connect(invisHandBeat)

		saeApi.InvisibilityHandle = characterSection:CreateToggle({
			Name = "Invisibility",
			Note = "Makes you invisible to other players",
			Default = false,
			Callback = function()
				local str3 = nil

				if type(saeApi.CombatActive) == "function" and saeApi.CombatActive() then
					str3 = "Auto Hit"
				end

				if saeApi.Toggle(invisibilityToggle, false) and str3 then
					flag4 = false
					local invisToggle = invisibilityToggle

					saeApi.UiDefer(function()
						pcall(invisToggle.Set, invisToggle, false, false)
						saeApi.Notify("Invisibility", "Turn off " .. str3 .. " first, both cannot be on at the same time")
					end)

					return
				end

				flag4 = saeApi.Toggle(invisibilityToggle, false) == true

				if shouldApplyInvis() and not isInvisApplied(localPlayer.Character) and saeApi.Movement.Owner == nil then
					saeApi.Movement.Owner = "invisibility"
				end
			end,
		})

		addCleanup(function()
			flag5 = false
			connection:Disconnect()
			connection3:Disconnect()
			pcall(task.cancel, thread)
			healState.Paused = false
			saeApi.ShieldPaused = false
			saeApi.ReleaseMovement("invisibility")
		end)
	end

	do
		local ragdollConstraints = { BallSocketConstraint = true, NoCollisionConstraint = true, HingeConstraint = true }

		local ragdollStates = {
			[Enum.HumanoidStateType.Physics] = true,
			[Enum.HumanoidStateType.Ragdoll] = true,
			[Enum.HumanoidStateType.FallingDown] = true,
		}

		local antiRagdollGrace = 0.5
		local ragdollSpeedBonus = 5
		local maxVerticalSpeed = 0

		local ragdollModule = safeRequire(function()
			return ReplicatedStorage.Shared.Modules.Ragdoll
		end)

		local playerControls = nil

		local getPlayerControls = CTN_NO_VIRTUALIZE(function()
			if playerControls then
				return playerControls
			end

			local ok, result = pcall(function()
				return require(localPlayer:WaitForChild("PlayerScripts", 5):WaitForChild("PlayerModule", 5)):GetControls()
			end)

			if ok then
				playerControls = result
			end

			return playerControls
		end)

		local createToggle = nil
		local flag4 = false
		local connection = nil
		local ragdollSuppressUntil = 0
		local ragdollHooks = {}
		local ragdollCharacterConnections = {}
		local ragdollHumanoidConnections = {}
		local ragdollGeneration = 0
		local ragdollCharacter = nil
		local humanoid = nil

		local disconnectAll = CTN_NO_VIRTUALIZE(function(connections)
			for _, connection5 in ipairs(connections) do
				if connection5.Connected then
					connection5:Disconnect()
				end
			end

			table.clear(connections)
		end)

		local trackCharacterConnection = CTN_JIT(function(connection2)
			ragdollCharacterConnections[#ragdollCharacterConnections + 1] = connection2
		end)

		local trackHumanoidConnection = CTN_NO_VIRTUALIZE(function(connection3)
			ragdollHumanoidConnections[#ragdollHumanoidConnections + 1] = connection3
		end)

		local clampRagdollVelocity = CTN_NO_VIRTUALIZE(function()
			if not ragdollCharacter or not humanoid then
				return
			end
			local humanoidRootPart = ragdollCharacter:FindFirstChild("HumanoidRootPart")
			if not humanoidRootPart then
				return
			end
			local assemblyLinearVelocity = humanoidRootPart.AssemblyLinearVelocity
			local vector = Vector3.new(assemblyLinearVelocity.X, 0, assemblyLinearVelocity.Z)
			local clampedWalkSpeed = humanoid.WalkSpeed + ragdollSpeedBonus
			local y = assemblyLinearVelocity.Y
			local flag5 = false

			if clampedWalkSpeed < vector.Magnitude then
				vector = vector.Unit * clampedWalkSpeed
				flag5 = true
			end

			if y > maxVerticalSpeed then
				y = maxVerticalSpeed
				flag5 = true
			end

			if flag5 then
				pcall(function()
					humanoidRootPart.AssemblyLinearVelocity = Vector3.new(vector.X, y, vector.Z)
				end)
			end
		end)

		local clearClientRagdoll = CTN_NO_VIRTUALIZE(function()
			if type(ragdollModule) ~= "table" then
				return
			end

			if type(ragdollModule.ClearClientRagdoll) == "function" then
				pcall(ragdollModule.ClearClientRagdoll)
			end

			if type(ragdollModule.Unragdoll) == "function" then
				pcall(ragdollModule.Unragdoll, ragdollCharacter)
			end
		end)

		local destroyRagdollJoints = CTN_NO_VIRTUALIZE(function()
			if not ragdollCharacter or not ragdollCharacter.Parent then
				return
			end

			for _, descendant in ipairs(ragdollCharacter:GetDescendants()) do
				if ragdollConstraints[descendant.ClassName] then
					pcall(function()
						descendant:Destroy()
					end)
				end
			end
		end)

		local reenableJoints = CTN_NO_VIRTUALIZE(function()
			if not ragdollCharacter or not ragdollCharacter.Parent then
				return
			end

			for _, descendant in ipairs(ragdollCharacter:GetDescendants()) do
				if descendant:IsA("Motor6D") and not descendant.Enabled then
					pcall(function()
						descendant.Enabled = true
					end)
				elseif descendant:IsA("AnimationConstraint") and not descendant.Enabled then
					pcall(function()
						descendant.Enabled = true
					end)
				end
			end
		end)

		local reenableControls = CTN_NO_VIRTUALIZE(function()
			local controls = getPlayerControls()

			if controls and controls.controlsEnabled == false then
				pcall(function()
					controls:Enable()
				end)
			end
		end)

		local restoreCameraSubject = CTN_NO_VIRTUALIZE(function()
			local currentCamera = workspace.CurrentCamera

			if currentCamera and humanoid and currentCamera.CameraSubject ~= humanoid then
				pcall(function()
					currentCamera.CameraSubject = humanoid
				end)
			end
		end)

		local restoreHumanoidState = CTN_NO_VIRTUALIZE(function()
			if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
				return
			end

			if ragdollStates[humanoid:GetState()] then
				pcall(function()
					humanoid:ChangeState(Enum.HumanoidStateType.Running)
				end)
			end

			if humanoid.PlatformStand then
				humanoid.PlatformStand = false
			end
		end)

		local isRagdolled = CTN_NO_VIRTUALIZE(function()
			if type(ragdollModule) == "table" and type(ragdollModule.IsRagdolled) == "function" then
				local ok, result = pcall(ragdollModule.IsRagdolled, ragdollCharacter)
				if ok and result == true then
					return true
				end
			end

			local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
			return num ~= nil and num > workspace:GetServerTimeNow()
		end)

		local ragdollGraceWindow = 21

		local isAntiGuardActive = CTN_NO_VIRTUALIZE(function()
			if saeApi.AntiGuard.Busy == true then
				return true
			end

			if (tonumber(saeApi.AntiGuard.HitArms) or 0) <= 0 then
				return false
			end
			return os.clock() - (tonumber(saeApi.AntiGuard.HitArmedAt) or 0) <= ragdollGraceWindow
		end)

		local isHumanoidRagdolled = CTN_NO_VIRTUALIZE(function()
			if not humanoid or not humanoid.Parent then
				return false
			end

			if humanoid.PlatformStand then
				return true
			end
			return ragdollStates[humanoid:GetState()] == true
		end)

		local hasRagdollJoints = CTN_NO_VIRTUALIZE(function()
			if not ragdollCharacter or not ragdollCharacter.Parent then
				return false
			end

			for _, child in ipairs(ragdollCharacter:GetChildren()) do
				if ragdollConstraints[child.ClassName] then
					return true
				end

				if child:IsA("BasePart") then
					for _, child2 in ipairs(child:GetChildren()) do
						if ragdollConstraints[child2.ClassName] then
							return true
						end
					end
				end
			end

			return false
		end)

		local runRagdollFixes = CTN_NO_VIRTUALIZE(function()
			clampRagdollVelocity()
			clearClientRagdoll()
			destroyRagdollJoints()
			reenableJoints()
			restoreHumanoidState()
			reenableControls()
			restoreCameraSubject()
		end)

		local inGhostChase = CTN_NO_VIRTUALIZE(function()
			return localPlayer:GetAttribute("GhostDogChase") ~= nil or workspace:FindFirstChild("GhostDogChaseScene") ~= nil
		end)

		local markRagdollPending = CTN_NO_VIRTUALIZE(function()
			if not flag4 or isAntiGuardActive() or inGhostChase() then
				return
			end
			ragdollSuppressUntil = os.clock() + antiRagdollGrace
		end)

		local syncRagdollCharacter = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character

			if character ~= ragdollCharacter then
				if character then
					ragdollHooks.setCharacter(character)
				else
					ragdollGeneration += 1
					disconnectAll(ragdollHumanoidConnections)
					ragdollCharacter = nil
					humanoid = nil
				end

				return
			end

			if not ragdollCharacter then
				return
			end

			if ragdollCharacter:FindFirstChildOfClass("Humanoid") ~= humanoid then
				ragdollHooks.setCharacter(ragdollCharacter)
			end
		end)

		local ragdollHeartbeat = CTN_NO_VIRTUALIZE(function()
			if not flag4 then
				return
			end
			if inGhostChase() then
				ragdollSuppressUntil = 0
				return
			end
			syncRagdollCharacter()
			if not ragdollCharacter or not humanoid or humanoid.Health <= 0 then
				return
			end

			if isAntiGuardActive() then
				ragdollSuppressUntil = 0
				return
			end
			local now = os.clock()

			local scan = saeApi.ArScan
			if not scan or now - scan.At > 0.1 then
				scan = { At = now, Value = hasRagdollJoints() }
				saeApi.ArScan = scan
			end

			if isHumanoidRagdolled() or isRagdolled() or scan.Value then
				ragdollSuppressUntil = now + antiRagdollGrace
			end

			if now <= ragdollSuppressUntil then
				runRagdollFixes()
			end
		end)

		ragdollHooks.setCharacter = CTN_NO_VIRTUALIZE(function(character5)
			ragdollGeneration += 1
			local generation = ragdollGeneration
			disconnectAll(ragdollHumanoidConnections)
			ragdollCharacter = character5
			humanoid = nil
			if not flag4 or not character5 then
				return
			end
			humanoid = character5:FindFirstChildOfClass("Humanoid")
			if not flag4 or ragdollGeneration ~= generation or character5 ~= localPlayer.Character or not humanoid or not humanoid:IsA("Humanoid") then
				return
			end

			trackHumanoidConnection(humanoid.StateChanged:Connect(function(old, new)
				if flag4 and ragdollStates[new] then
					markRagdollPending()
				end
			end))

			trackHumanoidConnection(humanoid:GetPropertyChangedSignal("PlatformStand"):Connect(function()
				if flag4 and humanoid and humanoid.PlatformStand then
					markRagdollPending()
				end
			end))

			trackHumanoidConnection(character5.DescendantAdded:Connect(function(descendant)
				if flag4 and ragdollConstraints[descendant.ClassName] then
					markRagdollPending()
				end
			end))

			trackHumanoidConnection(character5.ChildAdded:Connect(function(child)
				if flag4 and child:IsA("Humanoid") and child ~= humanoid then
					task.defer(syncRagdollCharacter)
				end
			end))

			restoreCameraSubject()

			if isRagdolled() then
				markRagdollPending()
			end
		end)

		local stopAntiRagdoll = CTN_JIT(function()
			flag4 = false
			ragdollGeneration += 1
			ragdollSuppressUntil = 0

			if connection then
				pcall(function()
					connection:Disconnect()
				end)

				connection = nil
			end

			disconnectAll(ragdollHumanoidConnections)
			disconnectAll(ragdollCharacterConnections)
			ragdollCharacter = nil
			humanoid = nil
		end)

		local startAntiRagdoll = CTN_JIT(function()
			stopAntiRagdoll()
			flag4 = true
			getPlayerControls()
			connection = RunService.Heartbeat:Connect(ragdollHeartbeat)

			trackCharacterConnection(localPlayer.CharacterAdded:Connect(function(character)
				if flag4 then
					task.defer(function()
						if flag4 and character == localPlayer.Character then
							ragdollHooks.setCharacter(character)
						end
					end)
				end
			end))

			trackCharacterConnection(localPlayer.CharacterRemoving:Connect(function(character)
				if flag4 and character == ragdollCharacter then
					ragdollGeneration += 1
					ragdollSuppressUntil = 0
					disconnectAll(ragdollHumanoidConnections)
					ragdollCharacter = nil
					humanoid = nil
				end
			end))

			trackCharacterConnection(localPlayer:GetAttributeChangedSignal("RagdollEndTime"):Connect(function()
				if flag4 then
					markRagdollPending()
				end
			end))

			local clientRagdollRemote = type(ragdollModule) == "table" and ragdollModule.ClientRagdollRemote or nil

			if typeof(clientRagdollRemote) == "Instance" and clientRagdollRemote:IsA("RemoteEvent") then
				trackCharacterConnection(clientRagdollRemote.OnClientEvent:Connect(function()
					if flag4 and not isAntiGuardActive() then
						clampRagdollVelocity()
						markRagdollPending()
					end
				end))
			end

			trackCharacterConnection(saeApi.OnHumanoidChanged(function()
				if flag4 and localPlayer.Character then
					ragdollHooks.setCharacter(localPlayer.Character)
				end
			end))

			if localPlayer.Character then
				ragdollHooks.setCharacter(localPlayer.Character)
			end
		end)

		addCleanup(stopAntiRagdoll)

		local antiRagdollToggleConfig = {
			Name = "Anti Ragdoll",
			Default = true,
			Callback = function()
				if saeApi.Toggle(createToggle, false) then
					startAntiRagdoll()
				else
					stopAntiRagdoll()
				end
			end,
		}

		createToggle = characterSection.CreateToggle
		createToggle = createToggle(characterSection, antiRagdollToggleConfig)
	end

	do
		local flag4 = false
		local healConnections = {}

		local function disconnectHealConnections()
			for _, healConnection in ipairs(healConnections) do
				pcall(function()
					healConnection:Disconnect()
				end)
			end

			table.clear(healConnections)
		end

		local healHumanoid = CTN_NO_VIRTUALIZE(function(humanoid7)
			if flag4 and humanoid7.Parent and humanoid7.Health > 0 and humanoid7.Health < humanoid7.MaxHealth then
				pcall(function()
					humanoid7.Health = humanoid7.MaxHealth
				end)
			end
		end)

		local watchHealCharacter = CTN_JIT(function(character6)
			disconnectHealConnections()
			if not flag4 or not character6 then
				return
			end
			local humanoid = character6:FindFirstChildOfClass("Humanoid") or character6:WaitForChild("Humanoid", 5)
			if not flag4 or not humanoid or not humanoid:IsA("Humanoid") or character6 ~= localPlayer.Character then
				return
			end

			table.insert(healConnections, humanoid.HealthChanged:Connect(function()
				healHumanoid(humanoid)
			end))

			local function healLoopBeat()
				healHumanoid(humanoid)
			end
			table.insert(healConnections, RunService.Heartbeat:Connect(healLoopBeat))

			healHumanoid(humanoid)
		end)

		local connection = localPlayer.CharacterAdded:Connect(function(character)
			if flag4 then
				task.defer(watchHealCharacter, character)
			end
		end)

		local healSignal = saeApi.OnHumanoidChanged(function()
			if flag4 and localPlayer.Character then
				watchHealCharacter(localPlayer.Character)
			end
		end)

		addCleanup(function()
			flag4 = false
			connection:Disconnect()
			healSignal:Disconnect()
			disconnectHealConnections()
		end)

		flag4 = true

		if localPlayer.Character then
			task.spawn(watchHealCharacter, localPlayer.Character)
		end
	end

	do
		local antiTrapToggle = nil
		local flag4 = true
		local trapTouchStates = {}
		local trapConnections = {}

		local disableTrapTouch = CTN_JIT(function(part)
			if part:IsA("BasePart") and trapTouchStates[part] == nil then
				trapTouchStates[part] = part.CanTouch

				pcall(function()
					part.CanTouch = false
				end)
			end
		end)

		local handleTrapPart = CTN_JIT(function(trapPart)
			if not flag4 or not trapPart.Parent then
				return
			end
			local name = localPlayer.Name
			if trapPart:GetAttribute("Owner") == name then
				return
			end
			disableTrapTouch(trapPart)

			for _, descendant in ipairs(trapPart:GetDescendants()) do
				disableTrapTouch(descendant)
			end

			table.insert(trapConnections, trapPart.DescendantAdded:Connect(function(descendant)
				if flag4 then
					disableTrapTouch(descendant)
				end
			end))
		end)

		local function scanPlacedTraps()
			for _, trapInstance in ipairs(CollectionService:GetTagged("PlacedTrap")) do
				handleTrapPart(trapInstance)
			end
		end

		local function restoreTrapTouches()
			for k, savedTouch in pairs(trapTouchStates) do
				if k.Parent then
					pcall(function()
						k.CanTouch = savedTouch
					end)
				end
			end

			table.clear(trapTouchStates)
		end

		table.insert(trapConnections, CollectionService:GetInstanceAddedSignal("PlacedTrap"):Connect(function(addedTrap)
			task.defer(handleTrapPart, addedTrap)
		end))

		antiTrapToggle = characterSection:CreateToggle({
			Name = "Anti Trap",
			Note = "Traps from other players cannot catch you",
			Default = true,
			Callback = function()
				flag4 = saeApi.Toggle(antiTrapToggle, true) == true

				if flag4 then
					scanPlacedTraps()
				else
					restoreTrapTouches()
				end
			end,
		})

		scanPlacedTraps()

		addCleanup(function()
			flag4 = false

			for _, trapConnection in ipairs(trapConnections) do
				pcall(function()
					trapConnection:Disconnect()
				end)
			end

			table.clear(trapConnections)
			restoreTrapTouches()
		end)
	end

	do
		local instantPromptsToggle = nil
		local str3 = "CarryAreaEgg"
		local ignoredPromptNames = { ClaimLostPart = true }
		local promptHoldDurations = {}
		local connection = nil
		local connection2 = nil

		local shortenPrompt = CTN_JIT(function(prompt)
			if not prompt:IsA("ProximityPrompt") or ignoredPromptNames[prompt.Name] then
				return
			end

			if promptHoldDurations[prompt] == nil then
				if prompt.HoldDuration <= 0 and prompt.Name ~= str3 then
					return
				end
				promptHoldDurations[prompt] = prompt.HoldDuration
			end

			if prompt.HoldDuration ~= 0 then
				pcall(function()
					prompt.HoldDuration = 0
				end)
			end
		end)

		local findCarryAreaPrompt = CTN_JIT(function(part2)
			if part2.Name ~= "SmartPromptPart" then
				return nil
			end
			local carryAreaEgg = part2:FindFirstChild("CarryAreaEgg")
			return carryAreaEgg and carryAreaEgg:IsA("ProximityPrompt") and carryAreaEgg or nil
		end)

		saeApi.PromptHold = function(prompt2)
			local savedHold = promptHoldDurations[prompt2]
			if type(savedHold) == "number" then
				return savedHold
			end
			return prompt2.HoldDuration
		end

		local startPromptWatcher = CTN_JIT(function()
			if connection then
				return
			end

			connection2 = ProximityPromptService.PromptShown:Connect(function(shownPrompt)
				if saeApi.Toggle(instantPromptsToggle, true) then
					shortenPrompt(shownPrompt)
				end
			end)

			for _, child in ipairs(workspace:GetChildren()) do
				local carryPrompt = findCarryAreaPrompt(child)

				if carryPrompt then
					shortenPrompt(carryPrompt)
				end
			end

			connection = workspace.ChildAdded:Connect(function(child)
				if child.Name ~= "SmartPromptPart" then
					return
				end

				task.defer(function()
					local carryAreaEgg = child:FindFirstChild("CarryAreaEgg") or child:WaitForChild("CarryAreaEgg", 2)

					if carryAreaEgg and carryAreaEgg:IsA("ProximityPrompt") and saeApi.Toggle(instantPromptsToggle, true) then
						shortenPrompt(carryAreaEgg)
					end
				end)
			end)
		end)

		local stopPromptWatcher = CTN_JIT(function()
			for k, holdDuration in pairs(promptHoldDurations) do
				if k and k.Parent then
					pcall(function()
						k.HoldDuration = holdDuration
					end)
				end
			end

			table.clear(promptHoldDurations)

			if connection then
				connection:Disconnect()
				connection = nil
			end

			if connection2 then
				connection2:Disconnect()
				connection2 = nil
			end
		end)

		saeApi.PressStealPrompt = function(position)
			if typeof(fireproximityprompt) ~= "function" or not position then
				return false
			end
			local nearestPrompt = nil
			local huge = math.huge

			for _, child in ipairs(workspace:GetChildren()) do
				local candidatePrompt = findCarryAreaPrompt(child)

				if candidatePrompt and child:IsA("BasePart") then
					local magnitude = (child.Position - position).Magnitude

					if magnitude < huge then
						nearestPrompt = candidatePrompt
						huge = magnitude
					end
				end
			end

			if not nearestPrompt or huge > 14 then
				return false
			end

			if saeApi.Toggle(instantPromptsToggle, true) then
				pcall(function()
					nearestPrompt.HoldDuration = 0
				end)
			end

			local ok = pcall(fireproximityprompt, nearestPrompt)
			if typeof(saeApi) == "table" and type(saeApi.SetStealCoverStatus) == "function" then
				pcall(saeApi.SetStealCoverStatus, "steal")
			end

			if ok and nearestPrompt.HoldDuration > 0 then
				task.wait(nearestPrompt.HoldDuration + 0.1)
			end

			return ok
		end

		scheduler.Add(function()
			if saeApi.Toggle(instantPromptsToggle, true) then
				startPromptWatcher()

				for k in pairs(promptHoldDurations) do
					if not k.Parent then
						promptHoldDurations[k] = nil
					elseif k.HoldDuration ~= 0 then
						pcall(function()
							k.HoldDuration = 0
						end)
					end
				end
			elseif next(promptHoldDurations) ~= nil or connection then
				stopPromptWatcher()
			end

			return false
		end)

		instantPromptsToggle = characterSection:CreateToggle({
			Name = "Instant Prompts",
			Default = true,
			Callback = function()
				scheduler.Wake()
			end,
		})

		addCleanup(stopPromptWatcher)
	end

	saeApi.Combat = {}

	do
		local combat = saeApi.Combat
		local baseBatReach = 15
		local batReachBonus = 2
		local pingCompensation = 0.05
		local sweepBaseTime = 1
		local leadDefault = 0.18
		local sweepAngleFactor = -0.275
		local sweepScale = 0.6
		local hitsWeight = 6
		local swingCooldown = 1.1
		local swingDelay = 0.8
		local maxSwingRange = 2.5
		local batMaxCooldown = 35
		local trackSampleWindow = 0.12
		local wallPadding = 6
		local wallSteps = 6
		local groundOffset = 3
		local sweepThresholds = { 0.12, 0.2, 0.28, 0.36, 0.46, 0.6 }
		local wallNames = { ["WALL LEFT"] = true, ["WALL RIGHT"] = true }

		local combatState = {
			Trigger = nil,
			LastFire = 0,
			Trace = 0,
			EquipAt = 0,
			Walls = {},
			WallsAt = 0,
			WallSide = setmetatable({}, { __mode = "k" }),
			Tracks = setmetatable({}, { __mode = "k" }),
			Stats = {},
			Option = 3,
			Pending = {},
			Holders = {},
			SpawnRagdoll = nil,
		}

		for i = 1, #sweepThresholds do
			combatState.Stats[i] = { Hits = 0, Shots = 0 }
		end

		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude

		pcall(function()
			raycastParams.RespectCanCollide = true
		end)

		local serverTime = CTN_NO_VIRTUALIZE(function()
			return workspace:GetServerTimeNow()
		end)

		local getBatTrigger = CTN_NO_VIRTUALIZE(function()
			local trigger = combatState.Trigger
			if trigger and trigger.Parent then
				return trigger
			end
			local reBatSwingTrigger = networking:FindFirstChild("RE/BatSwing/Trigger")
			combatState.Trigger = reBatSwingTrigger
			return reBatSwingTrigger
		end)

		local ragdollEndTimeOf = CTN_NO_VIRTUALIZE(function(player2)
			return tonumber(player2:GetAttribute("RagdollEndTime")) or 0
		end)

		combat.SetLead = function(leadValue)
			sweepAngleFactor = math.clamp((tonumber(leadValue) or -275) / 1000, -0.4, 0.1)
		end

		combat.SetSweep = function(sweepValue)
			sweepScale = math.clamp((tonumber(sweepValue) or 60) / 100, 0, 2.5)
		end

		combat.Ragdolled = CTN_NO_VIRTUALIZE(function(player3)
			return ragdollEndTimeOf(player3) > serverTime()
		end)

		combat.SelfRagdolled = CTN_NO_VIRTUALIZE(function()
			local ragdollEndTime = ragdollEndTimeOf(localPlayer)
			if ragdollEndTime <= serverTime() then
				return false
			end
			return ragdollEndTime ~= combatState.SpawnRagdoll
		end)

		combat.Humanoid = CTN_NO_VIRTUALIZE(function(character7)
			if not character7 then
				return nil
			end
			local fallbackHumanoid = nil

			for _, child in ipairs(character7:GetChildren()) do
				if child:IsA("Humanoid") then
					if child.Health > 0 then
						return child
					end
					fallbackHumanoid = fallbackHumanoid or child
				end
			end

			return fallbackHumanoid
		end)

		local rangeBonusOf = CTN_NO_VIRTUALIZE(function(tool2)
			local gears = tbl.Gears
			local directory = type(gears) == "table" and gears.Directory or nil
			local flag4 = type(directory) == "table"

			if flag4 then
				flag4 = directory[tostring(tool2:GetAttribute("GearName") or tool2.Name)]
			end

			flag4 = flag4 or nil
			local batControllerData = type(flag4) == "table" and flag4.BatControllerData or nil
			return type(batControllerData) == "table" and tonumber(batControllerData.RangeBonus) or 0
		end)

		combat.Range = CTN_NO_VIRTUALIZE(function(targetTool)
			local dragonEventScale = workspace:GetAttribute("DragonEggEventActive") == true and 2.5 or 1
			return (baseBatReach + batReachBonus + (targetTool and rangeBonusOf(targetTool) or 0)) * dragonEventScale
		end)

		combat.PickBat = CTN_NO_VIRTUALIZE(function(character8)
			local tool = character8:FindFirstChildWhichIsA("Tool")
			if tool and saeApi.IsBatTool(tool) then
				return tool
			end
			local bagIter, bagState, bagControl = ipairs({ character8, localPlayer:FindFirstChildOfClass("Backpack") })
			local bestBonus = -1
			local bestTool = nil

			for _, container in bagIter, bagState, bagControl do
				if container then
					for _, child in ipairs(container:GetChildren()) do
						if saeApi.IsBatTool(child) then
							local toolBonus = rangeBonusOf(child)

							if bestBonus < toolBonus then
								bestBonus = toolBonus
								bestTool = child
							end
						end
					end
				end
			end

			return bestTool
		end)

		local equipTool = CTN_NO_VIRTUALIZE(function(parent, humanoid8, tool3)
			if tool3.Parent == parent then
				return true
			end
			local equipAt = combatState.EquipAt
			if os.clock() - equipAt < 0.2 then
				return false
			end
			combatState.EquipAt = os.clock()

			pcall(function()
				humanoid8:EquipTool(tool3)
			end)

			if tool3.Parent ~= parent then
				pcall(function()
					tool3.Parent = parent
				end)
			end

			return tool3.Parent == parent
		end)

		combat.Parts = CTN_NO_VIRTUALIZE(function(player4)
			player4 = player4 and player4.Character
			local humanoidRootPart = player4 and player4:FindFirstChild("HumanoidRootPart")
			local humanoid = player4 and player4:FindFirstChildOfClass("Humanoid")
			if not humanoidRootPart or not humanoid or humanoid.Health <= 0 then
				return nil, nil
			end
			return player4, humanoidRootPart
		end)

		combat.Hittable = CTN_NO_VIRTUALIZE(function(player5)
			if not player5 or player5 == localPlayer or player5.Parent ~= Players then
				return false
			end
			local character9, rootPartE = combat.Parts(player5)
			if not character9 then
				return false
			end

			if character9:GetAttribute("IsTrapped") == true or player5:GetAttribute("InBossArena") then
				return false
			end
			return not saeApi.InsideBase(rootPartE.Position)
		end)

		local function getGuardWalls()
			local wallsAt = combatState.WallsAt
			if os.clock() < wallsAt then
				return combatState.Walls
			end
			combatState.WallsAt = os.clock() + 5
			local walls = {}
			local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
			world = world and world:FindFirstChild("Build")

			if world then
				for _, child in ipairs(world:GetChildren()) do
					local collisions = child:FindFirstChild("COLLISIONS")
					collisions = collisions and collisions:FindFirstChild("GUARD NO COLLIDE")

					if collisions then
						for _, child2 in ipairs(collisions:GetChildren()) do
							if wallNames[child2.Name] then
								if child2:IsA("BasePart") then
									table.insert(walls, child2)
								end

								for _, descendant in ipairs(child2:GetDescendants()) do
									if descendant:IsA("BasePart") then
										table.insert(walls, descendant)
									end
								end
							end
						end
					end
				end
			end

			combatState.Walls = walls
			return walls
		end

		local sortAxes = CTN_JIT(function(sizeVec)
			if sizeVec.X <= sizeVec.Y and sizeVec.X <= sizeVec.Z then
				return "X", "Y", "Z"
			end

			if sizeVec.Y <= sizeVec.Z then
				return "Y", "X", "Z"
			end
			return "Z", "X", "Y"
		end)

		local dominantAxis = CTN_JIT(function(cFrame)
			local rightAbsY = math.abs(cFrame.RightVector.Y)
			local upAbsY = math.abs(cFrame.UpVector.Y)
			local lookAbsY = math.abs(cFrame.LookVector.Y)
			if rightAbsY >= upAbsY and rightAbsY >= lookAbsY then
				return "X"
			end

			if upAbsY >= lookAbsY then
				return "Y"
			end
			return "Z"
		end)

		local isAxisNearWall = CTN_JIT(function(localPos, halfSize, axisPrimary, axisSecondary)
			if axisPrimary == axisSecondary then
				return true
			end
			local axisLimit = halfSize[axisPrimary] + wallPadding
			return math.abs(localPos[axisPrimary]) <= axisLimit
		end)

		local pushOffWalls = CTN_JIT(function(fromPos, toPos)
			for _, wallPart in ipairs(getGuardWalls()) do
				if wallPart.Parent then
					local cFrame = wallPart.CFrame
					local size = wallPart.Size
					local axisFirst, axisSecond, axisThird = sortAxes(size)
					local domAxis = dominantAxis(cFrame)
					local halfSizeVec = size / 2
					local toLocal = cFrame:PointToObjectSpace(toPos)

					if isAxisNearWall(toLocal, halfSizeVec, axisSecond, domAxis) and isAxisNearWall(toLocal, halfSizeVec, axisThird, domAxis) then
						local fromLocal = cFrame:PointToObjectSpace(fromPos)
						local fromAxisAbs = math.abs(fromLocal[axisFirst])
						local wallSide = combatState.WallSide[wallPart]

						if fromAxisAbs >= halfSizeVec[axisFirst] + wallPadding * 0.5 or wallSide == nil and fromAxisAbs >= halfSizeVec[axisFirst] then
							wallSide = fromLocal[axisFirst] >= 0 and 1 or -1
							combatState.WallSide[wallPart] = wallSide
						elseif wallSide == nil then
							wallSide = fromLocal[axisFirst] >= 0 and 1 or -1
						end

						local wallLimit = halfSizeVec[axisFirst] + wallPadding

						if toLocal[axisFirst] * wallSide < wallLimit then
							local localOffset = { X = toLocal.X, Y = toLocal.Y, Z = toLocal.Z, [axisFirst] = wallSide * wallLimit }
							toPos = cFrame:PointToWorldSpace(Vector3.new(localOffset.X, localOffset.Y, localOffset.Z))
						end
					end
				end
			end

			return toPos
		end)

		combat.KeepOffWalls = function(fromPosition, toPosition)
			local correctedPos = pushOffWalls(fromPosition, toPosition)
			local moveDelta = correctedPos - fromPosition

			if wallPadding < moveDelta.Magnitude then
				local currentPos = fromPosition

				for i = 1, 6 do
					local stepPos = fromPosition + moveDelta * (i / wallSteps)
					local stepResult = pushOffWalls(currentPos, stepPos)
					if (stepResult - stepPos).Magnitude > 0.01 then
						return pushOffWalls(fromPosition, stepResult)
					end
					currentPos = stepResult
				end
			end

			return correctedPos
		end

		combat.ResetWalls = CTN_NO_VIRTUALIZE(function()
			table.clear(combatState.WallSide)
		end)

		local lastGroundScanAt = 0
		local lastGroundCharacter = nil

		local snapToGround = CTN_NO_VIRTUALIZE(function(position2)
			local character = localPlayer.Character

			if os.clock() - lastGroundScanAt > 0.5 or character ~= lastGroundCharacter then
				lastGroundScanAt = os.clock()
				lastGroundCharacter = character
				local filterDescendantsInstances = {}

				for _, player in ipairs(Players:GetPlayers()) do
					if player.Character then
						table.insert(filterDescendantsInstances, player.Character)
					end
				end

				raycastParams.FilterDescendantsInstances = filterDescendantsInstances
			end

			local hit = workspace:Raycast(position2 + Vector3.new(0, 60, 0), Vector3.new(0, -400, 0), raycastParams)
			if hit and position2.Y < hit.Position.Y + groundOffset then
				return Vector3.new(position2.X, hit.Position.Y + groundOffset, position2.Z)
			end
			return position2
		end)

		local updateTrack = CTN_NO_VIRTUALIZE(function(trackKey, trackPart)
			local track = combatState.Tracks[trackKey]

			if not track then
				local newTrack = { Samples = {}, Smooth = nil, Heading = nil }
				combatState.Tracks[trackKey] = newTrack
				track = newTrack
			end

			local now = os.clock()
			local samples = track.Samples
			table.insert(samples, { Time = now, Position = trackPart.Position })

			while #samples > 2 and now - samples[1].Time > trackSampleWindow do
				table.remove(samples, 1)
			end

			local assemblyLinearVelocity = trackPart.AssemblyLinearVelocity
			local oldestSample = samples[1]
			local sampleAge = now - oldestSample.Time
			local trackVelocity

			if sampleAge >= 0.03 then
				trackVelocity = (trackPart.Position - oldestSample.Position) / sampleAge

				if not (trackVelocity.Magnitude <= 1500 and assemblyLinearVelocity.Magnitude <= trackVelocity.Magnitude * 1.4) then
					trackVelocity = assemblyLinearVelocity
				end
			else
				trackVelocity = assemblyLinearVelocity
			end

			local vector = Vector3.new(trackVelocity.X, 0, trackVelocity.Z)
			track.Smooth = track.Smooth and track.Smooth:Lerp(vector, 0.25) or vector
			local smooth = track.Smooth

			if smooth.Magnitude > 1 then
				local heading = track.Heading and track.Heading:Lerp(smooth.Unit, 0.25) or smooth.Unit
				track.Heading = heading.Magnitude > 0.01 and heading.Unit or smooth.Unit
			end

			return trackVelocity, vector, smooth, track
		end)

		local pickBestOption = CTN_NO_VIRTUALIZE(function()
			local totalShots = 0

			for _, stat in ipairs(combatState.Stats) do
				totalShots += stat.Shots
			end

			local option = combatState.Option
			local bestScore = -math.huge

			for i, stat in ipairs(combatState.Stats) do
				local shotsPlusOne = stat.Shots + 1
				local ucbScore = (stat.Hits + 1) / (stat.Shots + 2) + math.sqrt(2 * math.log(totalShots + 2) / shotsPlusOne) * 0.35

				if ucbScore > bestScore then
					bestScore = ucbScore
					option = i
				end
			end

			combatState.Option = option
			return option
		end)

		local resolvePendingHits = CTN_NO_VIRTUALIZE(function()
			local now = os.clock()

			for i = #combatState.Pending, 1, -1 do
				local pendingHit = combatState.Pending[i]
				local statRecord = combatState.Stats[pendingHit.Option]

				if pendingHit.RagdollBefore + 0.01 < ragdollEndTimeOf(pendingHit.Target) then
					statRecord.Hits = statRecord.Hits + 1
					statRecord.Shots = statRecord.Shots + 1
					table.remove(combatState.Pending, i)
				elseif pendingHit.Wait < now - pendingHit.At then
					if (pendingHit.Tool and tonumber(pendingHit.Tool:GetAttribute("CooldownEndTime")) or 0) > pendingHit.CooldownBefore + 0.01 then
						statRecord.Shots = statRecord.Shots + 1
					end

					table.remove(combatState.Pending, i)
				end
			end
		end)

		combat.Plan = CTN_NO_VIRTUALIZE(function(targetPlayer, selfRoot, targetRootPart, skipWallCheck)
			if not targetRootPart then
				_, targetRootPart = combat.Parts(targetPlayer)
			end

			if not targetRootPart or not targetRootPart.Parent then
				return nil
			end
			local networkPing = math.clamp(localPlayer:GetNetworkPing(), 0, 1)
			local leadTime = math.clamp(networkPing + pingCompensation, 0.05, 0.35)
			local estimatedVelocity, planarVelocity, smoothVelocity, trackState = updateTrack(targetPlayer or targetRootPart, targetRootPart)
			local optionIndex = pickBestOption()
			local optionLead = sweepThresholds[optionIndex]
			local position = targetRootPart.Position
			local historicalPosition = position + estimatedVelocity * math.max(0, optionLead + networkPing - leadTime)
			local currentPosition = position + estimatedVelocity * (optionLead + networkPing)
			local magnitude = smoothVelocity.Magnitude
			local heading = trackState.Heading

			if not heading then
				local vector = Vector3.new(selfRoot.Position.X - position.X, 0, selfRoot.Position.Z - position.Z)
				heading = vector.Magnitude > 0.1 and vector.Unit or Vector3.new(0, 0, 1)
			end

			local character = localPlayer.Character
			local batRange = combat.Range(character and combat.PickBat(character) or nil)
			local leadPosition = position + smoothVelocity * (networkPing + optionLead + leadDefault + sweepAngleFactor) + (magnitude > 1 and smoothVelocity.Unit * hitsWeight * sweepScale or Vector3.zero)
			local sweepAmplitude = math.max(5, math.min(batRange * 0.7, 6 + magnitude * 0.07)) * sweepScale
			local now = os.clock()
			local sweepOffset = (math.sin(now * 2 * 3.1415926535897931 / swingCooldown) * 0.5 + 0.5) * sweepAmplitude
			local verticalBob = math.sin(now * 2 * 3.1415926535897931 / swingDelay) * maxSwingRange
			local vector = Vector3.new(-heading.Z, 0, heading.X)

			if vector:Dot(selfRoot.Position - leadPosition) < 0 then
				vector = -vector
			end

			local aimPosition = leadPosition + heading * sweepOffset + vector * (planarVelocity.Magnitude < batMaxCooldown and 3 or 1.5) + Vector3.new(0, verticalBob, 0)
			local position2 = selfRoot.Position

			if not skipWallCheck then
				position2 = combat.KeepOffWalls(selfRoot.Position, snapToGround(Vector3.new(aimPosition.X, aimPosition.Y, position.Z)))
			end

			return {
				Goal = position2,
				Velocity = Vector3.new(smoothVelocity.X, 0, smoothVelocity.Z),
				Face = currentPosition,
				Current = currentPosition,
				Historical = historicalPosition,
				Option = optionIndex,
				Distance = (position - selfRoot.Position).Magnitude,
			}
		end)

		combat.Steer = CTN_NO_VIRTUALIZE(function(steerRootPart, plan, currentSpeed, maxSpeed, deltaTime)
			local clampedDt = math.max(deltaTime, 0.0041666666666666666)
			local velocity = plan.Velocity
			local desiredVelocity = velocity + (plan.Goal - steerRootPart.Position) / math.max(0.12, clampedDt)
			local speedLimit = math.min(currentSpeed + velocity.Magnitude, maxSpeed)

			if desiredVelocity.Magnitude > speedLimit then
				desiredVelocity = desiredVelocity.Unit * speedLimit
			end

			local position = steerRootPart.Position
			local nextPosition = position + desiredVelocity * clampedDt
			local wallAdjustedPosition = combat.KeepOffWalls(position, nextPosition)

			if (wallAdjustedPosition - nextPosition).Magnitude > 0.01 then
				desiredVelocity = (wallAdjustedPosition - position) / clampedDt
			end

			local selfAdjustedPosition = combat.KeepOffWalls(position, position)

			if (selfAdjustedPosition - position).Magnitude > 0.01 then
				desiredVelocity = (selfAdjustedPosition - position) / math.max(0.12, clampedDt)
			end

			local assemblyLinearVelocity = desiredVelocity + Vector3.new(0, workspace.Gravity * clampedDt * 0.5, 0)

			pcall(function()
				local vector = Vector3.new(plan.Face.X - position.X, 0, plan.Face.Z - position.Z)

				if vector.Magnitude > 0.05 then
					steerRootPart.CFrame = CFrame.lookAt(position, position + vector.Unit)
				end

				steerRootPart.AssemblyLinearVelocity = assemblyLinearVelocity
				steerRootPart.AssemblyAngularVelocity = Vector3.zero
			end)
		end)

		combat.TryHit = CTN_NO_VIRTUALIZE(function(hitTarget, hitPlan)
			resolvePendingHits()
			if workspace:GetAttribute("PvPDisabled") == true then
				return "Player hits are off right now"
			end
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			local hitHumanoid = combat.Humanoid(character)
			if not humanoidRootPart or not hitHumanoid or hitHumanoid.Health <= 0 then
				return "Waiting for your character"
			end
			local hitBat = combat.PickBat(character)
			if not hitBat then
				return "No bat found"
			end

			if not equipTool(character, hitHumanoid, hitBat) then
				return "Equipping " .. tostring(hitBat:GetAttribute("GearName") or hitBat.Name)
			end

			if not combat.Hittable(hitTarget) or combat.Ragdolled(hitTarget) then
				return nil
			end
			hitPlan = hitPlan or combat.Plan(hitTarget, humanoidRootPart)
			if not hitPlan then
				return nil
			end
			local hitRange = combat.Range(hitBat) - sweepBaseTime
			local predictedPosition = humanoidRootPart.Position - humanoidRootPart.AssemblyLinearVelocity * leadDefault
			if (hitPlan.Historical - predictedPosition).Magnitude > hitRange and (hitPlan.Current - predictedPosition).Magnitude > hitRange then
				return nil
			end
			local hitRemote = getBatTrigger()
			if not hitRemote then
				return nil
			end
			local clampedPing = math.clamp(localPlayer:GetNetworkPing(), 0, 1)
			local cooldownEndTime = tonumber(hitBat:GetAttribute("CooldownEndTime")) or 0
			if serverTime() < cooldownEndTime - clampedPing * 0.5 then
				return nil
			end
			local lastFire = combatState.LastFire
			if os.clock() - lastFire < math.max(0.12, clampedPing * 1.5) then
				return nil
			end
			combatState.LastFire = os.clock()
			combatState.Trace = combatState.Trace + 1

			table.insert(combatState.Pending, {
				Target = hitTarget,
				Option = hitPlan.Option,
				At = os.clock(),
				Wait = math.max(0.5, clampedPing * 2 + 0.3),
				RagdollBefore = ragdollEndTimeOf(hitTarget),
				CooldownBefore = cooldownEndTime,
				Tool = hitBat,
			})

			local str3 = string.format("%d:%d:%d", localPlayer.UserId, combatState.Trace, math.floor(serverTime() * 1000))

			pcall(function()
				hitRemote:FireServer(hitTarget, str3)
			end)

			return "Hitting " .. hitTarget.DisplayName
		end)

		combat.ReadyBat = CTN_NO_VIRTUALIZE(function()
			local character = localPlayer.Character
			local readyHumanoid = combat.Humanoid(character)
			if not character or not readyHumanoid or readyHumanoid.Health <= 0 then
				return false
			end
			local readyBat = combat.PickBat(character)
			return readyBat ~= nil and equipTool(character, readyHumanoid, readyBat)
		end)

		combat.Swing = function()
			if saeApi.Steal.Active or saeApi.Steal.Carrying then
				return false
			end
			local lastFire = combatState.LastFire
			local flag4 = os.clock() - lastFire < 0.3

			if not flag4 then
				flag4 = os.clock() - (combatState.LastSwing or 0) < 0.15
			end

			if flag4 then
				return false
			end
			local character = localPlayer.Character
			local swingHumanoid = combat.Humanoid(character)
			if not character or not swingHumanoid or swingHumanoid.Health <= 0 then
				return false
			end
			local swingBat = combat.PickBat(character)
			if not swingBat or not equipTool(character, swingHumanoid, swingBat) then
				return false
			end
			combatState.LastSwing = os.clock()

			pcall(function()
				swingBat:Activate()
			end)

			return true
		end

		combat.HolderOf = function(uid)
			local holderModel = workspace:FindFirstChild(uid)
			if not holderModel then
				return nil
			end

			for _, descendant in ipairs(holderModel:GetDescendants()) do
				if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") or descendant:IsA("RigidConstraint") then
					local ok, result, result2 = pcall(function()
						return descendant.Part0, descendant.Part1
					end)

					if ok then
						for _, jointPart in ipairs({ result, result2 }) do
							if typeof(jointPart) == "Instance" and not jointPart:IsDescendantOf(holderModel) then
								local model = jointPart:FindFirstAncestorOfClass("Model")
								local playerFromCharacter = model and (Players:GetPlayerFromCharacter(model) or Players:FindFirstChild(model.Name)) or nil
								if playerFromCharacter and playerFromCharacter ~= localPlayer and playerFromCharacter:IsA("Player") then
									return playerFromCharacter
								end
							end
						end
					end
				end
			end

			return nil
		end

		task.spawn(function()
			while not saeApi.CombatDisposed do
				local holders = {}

				if saeApi.CombatWantsHolders then
					local eggState = tbl.EggState

					if type(eggState) == "table" and type(eggState.ReadFieldEggs) == "function" then
						local ok, result = pcall(eggState.ReadFieldEggs)
						local records = ok and type(result) == "table" and result.Records or nil

						if type(records) == "table" then
							for _, record in pairs(records) do
								if type(record) == "table" and record.State == "Carried" and type(record.Uid) == "string" then
									local holderPlayer = combat.HolderOf(record.Uid)

									if holderPlayer then
										holders[holderPlayer] = true
									end
								end
							end
						end
					end
				end

				combatState.Holders = holders
				task.wait(0.3)
			end
		end)

		combat.IsHolder = CTN_NO_VIRTUALIZE(function(queriedPlayer)
			return combatState.Holders[queriedPlayer] == true
		end)

		local newLifeCallbacks = {}

		combat.OnNewLife = function(lifeCallback)
			table.insert(newLifeCallbacks, lifeCallback)
		end

		local function resetCombatState()
			table.clear(combatState.Pending)
			combatState.LastFire = 0
			combatState.LastSwing = 0
			combatState.EquipAt = 0
			table.clear(combatState.Tracks)
			table.clear(combatState.WallSide)
			combatState.SpawnRagdoll = ragdollEndTimeOf(localPlayer)

			for _, resetCallback in ipairs(newLifeCallbacks) do
				pcall(resetCallback)
			end
		end

		local characterAdded = localPlayer.CharacterAdded
		local connect = characterAdded.Connect
		local lifeConnections = { localPlayer.CharacterRemoving:Connect(resetCombatState), connect(characterAdded, resetCombatState) }

		addCleanup(function()
			saeApi.CombatDisposed = true

			for _, lifeConnection in ipairs(lifeConnections) do
				pcall(function()
					lifeConnection:Disconnect()
				end)
			end
		end)
	end

	do
		local combat = saeApi.Combat
		local targetModes = { "Nearest", "Egg Holders", "Specific Player" }
		local switchMargin = 0.7
		local str3 = "No other players"

		local combatUi = {
			Handles = {},
			AuraHandle = nil,
			Row = nil,
			Picker = nil,
			TargetMode = targetModes[1],
			Picked = nil,
			LabelToName = {},
			Speed = 400,
			MaxSpeed = 750,
			Target = nil,
			Plan = nil,
			Moving = false,
			Status = "Idle",
			Shown = nil,
			NamesDirty = true,
		}

		local getSelectedTargetMode = CTN_NO_VIRTUALIZE(function()
			for i, modeName in ipairs(targetModes) do
				if saeApi.Toggle(combatUi.Handles[i], false) then
					return modeName
				end
			end

			return nil
		end)

		local isAuraEnabled = CTN_NO_VIRTUALIZE(function()
			return saeApi.Toggle(combatUi.AuraHandle, false) == true
		end)

		saeApi.CombatActive = function()
			return getSelectedTargetMode() ~= nil or isAuraEnabled()
		end

		local shouldTargetPlayer = CTN_NO_VIRTUALIZE(function(candidatePlayer)
			if not combat.Hittable(candidatePlayer) then
				return false
			end

			if combatUi.TargetMode == targetModes[2] then
				return combat.IsHolder(candidatePlayer)
			end

			if combatUi.TargetMode == targetModes[3] then
				return combatUi.Picked ~= nil and candidatePlayer.Name == combatUi.Picked
			end
			return true
		end)

		local findChaseTarget = CTN_NO_VIRTUALIZE(function(auraOrigin)
			local target = combatUi.Target
			local magnitude

			if target and shouldTargetPlayer(target) then
				local _, chaseTargetRoot = combat.Parts(target)
				magnitude = (chaseTargetRoot.Position - auraOrigin).Magnitude
			else
				magnitude = math.huge
				target = nil
			end

			local huge = math.huge
			local bestPlayer = nil

			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= target and shouldTargetPlayer(player) and not combat.Ragdolled(player) then
					local _, playerRoot = combat.Parts(player)
					local magnitude2 = (playerRoot.Position - auraOrigin).Magnitude

					if magnitude2 < huge then
						huge = magnitude2
						bestPlayer = player
					end
				end
			end

			if target then
				if bestPlayer and not combat.Ragdolled(target) and huge < magnitude * switchMargin then
					return bestPlayer
				end
				return target
			end

			return bestPlayer
		end)

		local findNearestPlayer = CTN_NO_VIRTUALIZE(function(searchOrigin, maxDistance)
			local nearestPlayer = nil

			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= localPlayer then
					local character = player.Character
					character = character and character:FindFirstChild("HumanoidRootPart")

					if character then
						local magnitude = (character.Position - searchOrigin).Magnitude

						if magnitude < maxDistance and combat.Hittable(player) and not combat.Ragdolled(player) then
							maxDistance = magnitude
							nearestPlayer = player
						end
					end
				end
			end

			return nearestPlayer, maxDistance
		end)

		local stopChasing = CTN_NO_VIRTUALIZE(function()
			combatUi.Plan = nil

			if combatUi.Moving then
				combatUi.Moving = false
				saeApi.EndFlight()
				saeApi.GodMode(false)
				saeApi.Shield("combat", false)
				combat.ResetWalls()
			end

			saeApi.ReleaseMovement("combat")
		end)

		combat.OnNewLife(function()
			combatUi.AuraVictim = nil
			combatUi.Target = nil
			combatUi.Plan = nil
			pcall(stopChasing)
		end)

		local isMovementBlocked = CTN_NO_VIRTUALIZE(function()
			local movement = saeApi.Movement
			return saeApi.Steal.Active or saeApi.Steal.Carrying or saeApi.Steal.Wanted and saeApi.Toggle(autoStealToggle, false) or movement.Owner ~= nil and movement.Owner ~= "combat" and movement.Owner ~= "treadmill"
		end)

		local doAuraAttack = CTN_NO_VIRTUALIZE(function(auraSelfRoot)
			local character = localPlayer.Character
			local auraRange = combat.Range(character and combat.PickBat(character) or nil) + 6
			local auraVictim, auraVictimDistance = findNearestPlayer(auraSelfRoot.Position, auraRange + 24)

			if not auraVictim or auraVictimDistance > auraRange then
				combatUi.AuraVictim = nil

				if auraVictim then
					combat.ReadyBat()
				end

				combatUi.Status = "Aura ready, nobody in reach"
				return
			end

			combatUi.AuraVictim = auraVictim
			combatUi.Status = combat.TryHit(auraVictim, combat.Plan(auraVictim, auraSelfRoot, nil, true)) or "Aura on " .. auraVictim.DisplayName
		end)

		local updateCombat = CTN_NO_VIRTUALIZE(function()
			local activeMode = getSelectedTargetMode()

			if activeMode and activeMode ~= combatUi.TargetMode then
				combatUi.TargetMode = activeMode
				combatUi.Target = nil
			end

			saeApi.CombatWantsHolders = activeMode == targetModes[2]
			local auraActive = isAuraEnabled()
			local flag4 = not activeMode

			if flag4 then
				if combatUi.Target or combatUi.Moving then
					combatUi.Target = nil
					stopChasing()
				end
			end

			if flag4 and not auraActive then
				combatUi.Status = "Idle"
				return
			end
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			local combatHumanoid = combat.Humanoid(character)

			if not humanoidRootPart or not combatHumanoid or combatHumanoid.Health <= 0 then
				combatUi.Target = nil
				stopChasing()
				combatUi.Status = "Waiting for your character"
				return
			end

			if flag4 then
				doAuraAttack(humanoidRootPart)
				return
			end
			local chaseTarget = findChaseTarget(humanoidRootPart.Position)
			combatUi.Target = chaseTarget

			if not chaseTarget then
				stopChasing()
				if auraActive then
					doAuraAttack(humanoidRootPart)
					return
				end
				combatUi.Status = activeMode == targetModes[2] and "Waiting for someone to hold an egg" or activeMode == targetModes[3] and "Picked player is not reachable" or "No player to hit"
				return
			end

			local plan = combat.Plan(chaseTarget, humanoidRootPart)
			local flag5 = activeMode ~= targetModes[2]

			if not isMovementBlocked() and (flag5 or not combat.SelfRagdolled()) and saeApi.ClaimMovement("combat") and not saeApi.AntiGuard.Busy then
				if not combatUi.Moving then
					combatUi.Moving = true
					saeApi.Shield("combat", true)
					saeApi.GodMode(true)
					saeApi.BeginFlight()
				end

				saeApi.GodTick()
				combatUi.Plan = plan
			else
				if combatUi.Moving then
					stopChasing()
				end

				combatUi.Plan = nil
			end

			local hitStatus = combat.TryHit(chaseTarget, plan, flag5)
			plan = plan and math.floor(plan.Distance + 0.5) or 0

			if hitStatus then
				combatUi.Status = hitStatus .. string.format("  %d studs", plan)
			elseif isMovementBlocked() then
				combatUi.Status = string.format("Waiting for Auto Steal, near %s", chaseTarget.DisplayName)
			else
				combatUi.Status = string.format("Chasing %s  %d studs", chaseTarget.DisplayName, plan)
			end
		end)

		local buildPlayerOptions = CTN_NO_VIRTUALIZE(function()
			local playerList = {}

			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= localPlayer then
					table.insert(playerList, player)
				end
			end

			table.sort(playerList, function(playerA, playerB)
				return string.lower(playerA.DisplayName) < string.lower(playerB.DisplayName)
			end)

			local nameCounts = {}

			for _, sortedPlayer in ipairs(playerList) do
				nameCounts[sortedPlayer.DisplayName] = (nameCounts[sortedPlayer.DisplayName] or 0) + 1
			end

			local optionLabels = {}
			local labelToName = {}

			for _, playerEntry in ipairs(playerList) do
				local displayName = playerEntry.DisplayName

				if nameCounts[displayName] > 1 then
					displayName = string.format("%s (@%s)", playerEntry.DisplayName, playerEntry.Name)
				end

				table.insert(optionLabels, displayName)
				labelToName[displayName] = playerEntry.Name
			end

			if #optionLabels == 0 then
				optionLabels[1] = str3
			end

			return optionLabels, labelToName
		end)

		local labelForPlayer = CTN_NO_VIRTUALIZE(function(playerName)
			for k, mappedName in pairs(combatUi.LabelToName) do
				if mappedName == playerName then
					return k
				end
			end

			return nil
		end)

		local combatSteerBeat = CTN_NO_VIRTUALIZE(function(deltaTime)
			local plan = combatUi.Plan
			if not plan or not combatUi.Moving then
				return
			end
			local simRootPart = saeApi.Root()

			if simRootPart then
				combat.Steer(simRootPart, plan, combatUi.Speed, math.max(combatUi.Speed, combatUi.MaxSpeed), deltaTime)
			end
		end)
		local connection = RunService.PreSimulation:Connect(combatSteerBeat)

		local uiUpdateInterval = 0.05
		local nextUiUpdate = 0

		local combatIdleUntil = 0
		local combatAuraBeat = CTN_NO_VIRTUALIZE(function()
			local now = os.clock()
			if now < combatIdleUntil then
				return
			end
			local flag4 = getSelectedTargetMode() ~= nil
			local auraEnabled = isAuraEnabled()

			if not auraEnabled then
				combatUi.AuraVictim = nil
				if not flag4 then
					combatIdleUntil = now + 0.2
				end
			end

			if flag4 or not auraEnabled or now >= nextUiUpdate then
				if auraEnabled and not flag4 then
					nextUiUpdate = now + uiUpdateInterval
				end

				if not pcall(updateCombat) then
					combatUi.Status = "Retrying"
				end
			end

			if flag4 or auraEnabled and combatUi.AuraVictim ~= nil then
				pcall(combat.Swing)
			end

			local row = combatUi.Row

			if row and combatUi.Shown ~= combatUi.Status and type(row.Set) == "function" then
				combatUi.Shown = combatUi.Status
				pcall(row.Set, row, combatUi.Status)
			end

			local picker = combatUi.Picker

			if combatUi.NamesDirty and picker and type(picker.SetOptions) == "function" then
				combatUi.NamesDirty = false
				local playerLabels, labelLookup = buildPlayerOptions()
				combatUi.LabelToName = labelLookup
				pcall(picker.SetOptions, picker, playerLabels, combatUi.Picked and labelForPlayer(combatUi.Picked) or playerLabels[1], false)
			end
		end)
		local connection2 = RunService.Heartbeat:Connect(combatAuraBeat)

		local connection3 = Players.PlayerAdded:Connect(function()
			combatUi.NamesDirty = true
		end)

		local connection4 = Players.PlayerRemoving:Connect(function(player)
			combatUi.NamesDirty = true

			if combatUi.Target == player then
				combatUi.Target = nil
			end
		end)

		addCleanup(function()
			for _, activeConnection in ipairs({ connection, connection2, connection3, connection4 }) do
				pcall(function()
					activeConnection:Disconnect()
				end)
			end

			combatUi.Target = nil
			stopChasing()
		end)

		local checkExclusiveToggle = CTN_JIT(function(toggleWidget, toggleName)
			if saeApi.Toggle(toggleWidget, false) and saeApi.Toggle(saeApi.InvisibilityHandle, false) then
				saeApi.UiDefer(function()
					pcall(toggleWidget.Set, toggleWidget, false, false)
					saeApi.Notify(toggleName, "Turn off Invisibility first, both cannot be on at the same time")
				end)

				return true
			end

			return false
		end)

		combatUi.Row = combatSection:CreateText({ Name = "Hit Status", Text = "Idle" })
		local targetGroup = linkhiveWindow:CreateExclusiveGroup({ Name = "Linkhive Combat Targets", MaxActive = 1 })

		for i, toggleLabel in ipairs({ "Auto Hit Nearest Player", "Auto Hit Egg Holders", "Auto Hit Specific Player" }) do
			local modeToggle = nil

			modeToggle = combatSection:CreateToggle({
				Name = toggleLabel,
				Default = false,
				Callback = function()
					checkExclusiveToggle(modeToggle, toggleLabel)
				end,
			})

			pcall(modeToggle.JoinExclusiveGroup, modeToggle, targetGroup)
			combatUi.Handles[i] = modeToggle
		end

		local dropdownLabels, dropdownLookup = buildPlayerOptions()
		combatUi.LabelToName = dropdownLookup

		combatUi.Picker = combatSection:CreateDropdown({
			Name = "Hit Player",
			Options = dropdownLabels,
			Default = dropdownLabels[1],
			SubOf = combatUi.Handles[3],
			Callback = function(selectedLabel)
				combatUi.Picked = combatUi.LabelToName[tostring(selectedLabel)]
				combatUi.Target = nil
			end,
		})

		combatUi.AuraHandle = combatSection:CreateToggle({
			Name = "Hit Aura",
			Default = false,
			Callback = function()
				checkExclusiveToggle(combatUi.AuraHandle, "Hit Aura")
			end,
		})

		pcall(combatUi.AuraHandle.JoinExclusiveGroup, combatUi.AuraHandle, targetGroup)
		local chaseSettingsLabel = combatSection:CreateLabel({ Name = "Chase Settings", Text = "Chase Settings" })

		combatSection:CreateSlider({
			Name = "Hit Tween Speed",
			SubOf = chaseSettingsLabel,
			Min = 100,
			Max = 1000,
			Default = 400,
			Increment = 10,
			Unit = "studs/s",
			Callback = function(speedValue)
				combatUi.Speed = math.clamp(tonumber(speedValue) or 400, 100, 1000)
			end,
		})

		combatSection:CreateSlider({
			Name = "Hit Max Speed",
			SubOf = chaseSettingsLabel,
			Min = 100,
			Max = 1000,
			Default = 750,
			Increment = 10,
			Unit = "studs/s",
			Callback = function(maxSpeedValue)
				combatUi.MaxSpeed = math.clamp(tonumber(maxSpeedValue) or 750, 100, 1000)
			end,
		})

		combatSection:CreateSlider({
			Name = "Hit Lead",
			SubOf = chaseSettingsLabel,
			Note = "Stand further ahead of the target (+) or closer to them (-)",
			Min = -400,
			Max = 100,
			Default = -275,
			Increment = 1,
			Callback = function(leadValue)
				combat.SetLead(leadValue)
			end,
		})

		combatSection:CreateSlider({
			Name = "Hit Sweep",
			SubOf = chaseSettingsLabel,
			Note = "How far you move back and forth in front of the target",
			Min = 0,
			Max = 250,
			Default = 60,
			Increment = 1,
			Unit = "%",
			Callback = function(sweepValue)
				combat.SetSweep(sweepValue)
			end,
		})

		local quickBarPriority = 2
		local quickBarButton = nil

		local function getQuickPinStates()
			local getState = linkhiveWindow.GetState
			return linkhiveWindow:GetState("Quick Pinned Features"), getState(linkhiveWindow, "Quick Pin Groups")
		end

		local function getQuickPaths()
			local quickPaths = {}

			for _, hitHandle in ipairs({ combatUi.Handles[1], combatUi.Handles[2], combatUi.AuraHandle }) do
				local ok, result = pcall(function()
					return hitHandle:GetQuickPath()
				end)

				if ok and type(result) == "string" then
					table.insert(quickPaths, result)
				end
			end

			return quickPaths
		end

		local areHitsPinned = CTN_JIT(function()
			local pinnedFeaturesState, pinGroupsState = getQuickPinStates()
			if not pinnedFeaturesState or not pinGroupsState then
				return false
			end
			local pinnedPaths = pinnedFeaturesState:Get()
			local pinGroupsMap = pinGroupsState:Get()
			if type(pinnedPaths) ~= "table" or type(pinGroupsMap) ~= "table" then
				return false
			end
			local quickPathList = getQuickPaths()
			if #quickPathList == 0 then
				return false
			end

			for _, quickPathEntry in ipairs(quickPathList) do
				if not table.find(pinnedPaths, quickPathEntry) or tonumber(pinGroupsMap[quickPathEntry]) ~= quickBarPriority then
					return false
				end
			end

			return true
		end)

		local function refreshQuickBarButton()
			if quickBarButton and type(quickBarButton.SetActionText) == "function" then
				pcall(quickBarButton.SetActionText, quickBarButton, areHitsPinned() and "Remove" or "Add")
			end
		end

		local toggleHitsOnQuickBar = CTN_JIT(function()
			local pinnedFeaturesSnapshot, pinGroupsSnapshot = getQuickPinStates()
			if not pinnedFeaturesSnapshot or not pinGroupsSnapshot then
				saeApi.Notify("Quick Bar", "The Quick Bar is not ready yet, try again in a moment")
				return
			end
			local isPinned = areHitsPinned()
			local workingPinnedPaths = {}
			local workingPinGroups = {}
			local currentPinnedPaths = pinnedFeaturesSnapshot:Get()

			if type(currentPinnedPaths) == "table" then
				for i, pinnedPathEntry in ipairs(currentPinnedPaths) do
					workingPinnedPaths[i] = pinnedPathEntry
				end
			end

			local currentPinGroups = pinGroupsSnapshot:Get()

			if type(currentPinGroups) == "table" then
				for k, groupKey in pairs(currentPinGroups) do
					workingPinGroups[k] = groupKey
				end
			end

			for _, pathToPin in ipairs(getQuickPaths()) do
				local existingIndex = table.find(workingPinnedPaths, pathToPin)

				if isPinned then
					if existingIndex then
						table.remove(workingPinnedPaths, existingIndex)
					end

					workingPinGroups[pathToPin] = nil
				else
					workingPinGroups[pathToPin] = quickBarPriority

					if not existingIndex then
						table.insert(workingPinnedPaths, pathToPin)
					end
				end
			end

			pinGroupsSnapshot:Set(workingPinGroups)
			pinnedFeaturesSnapshot:Set(workingPinnedPaths)
			refreshQuickBarButton()
			saeApi.Notify("Quick Bar", isPinned and "Removed the hit toggles from Quick Bar 2" or "Added the hit toggles to Quick Bar 2")
		end)

		quickBarButton = combatSection:CreateButton({
			Name = "Add/Remove Hits On Quick Bar 2",
			Note = "Pin or unpin the hit toggles on Quick Bar 2",
			ButtonText = "Add",
			ConfirmText = "Done!",
			Callback = function()
				saeApi.UiDefer(toggleHitsOnQuickBar)
			end,
		})

		task.delay(3, function()
			saeApi.UiDefer(refreshQuickBarButton)
		end)
	end

	espSection = saeApi.EspSection

	local loadFont = CTN_JIT(function(fontPath, fontWeight)
		local ok, result = pcall(Font.new, fontPath, fontWeight, Enum.FontStyle.Normal)
		return ok and result or nil
	end)

	espModule = {
		MainFont = loadFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.ExtraBold),
		StatusFont = loadFont("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular),
		ReadToggle = function(handle, default)
			if type(handle) ~= "table" or type(handle.Get) ~= "function" then
				return default
			end
			local ok, value = pcall(handle.Get, handle)
			if ok and type(value) == "boolean" then
				return value
			end
			return default
		end,
		Sequence = function(keypointSpecs)
			local colorKeypoints = table.create(#keypointSpecs)

			for i, keypointSpec in ipairs(keypointSpecs) do
				colorKeypoints[i] = ColorSequenceKeypoint.new(keypointSpec[1], keypointSpec[2])
			end

			return ColorSequence.new(colorKeypoints)
		end,
	}

	color = Color3.fromRGB
	sequence = espModule.Sequence
	palettes = {}

	do
		local gold = {}
		local goldTextStops = {}
		local goldTextStop1 = { 0, color(255, 231, 158) }
		local goldTextStop2 = { 0.4, color(255, 196, 66) }
		local goldTextStop3 = { 1, color(214, 142, 12) }
		goldTextStops[1] = goldTextStop1
		goldTextStops[2] = goldTextStop2
		goldTextStops[3] = goldTextStop3
		gold.Text = sequence(goldTextStops)
		local goldStrokeStops = {}
		local goldStrokeStop1 = { 0, color(122, 76, 0) }
		local goldStrokeStop2 = { 0.55, color(62, 38, 0) }
		local goldStrokeStop3 = { 1, color(20, 12, 0) }
		goldStrokeStops[1] = goldStrokeStop1
		goldStrokeStops[2] = goldStrokeStop2
		goldStrokeStops[3] = goldStrokeStop3
		gold.Stroke = sequence(goldStrokeStops)
		gold.Outline = color(255, 232, 152)
		palettes.Gold = gold
	end

	do
		local orange = {}
		local orangeTextStops = {}
		local orangeTextStop1 = { 0, color(255, 198, 132) }
		local orangeTextStop2 = { 0.4, color(255, 146, 40) }
		local orangeTextStop3 = { 1, color(206, 92, 0) }
		orangeTextStops[1] = orangeTextStop1
		orangeTextStops[2] = orangeTextStop2
		orangeTextStops[3] = orangeTextStop3
		orange.Text = sequence(orangeTextStops)
		local orangeStrokeStops = {}
		local orangeStrokeStop1 = { 0, color(112, 54, 0) }
		local orangeStrokeStop2 = { 0.55, color(56, 27, 0) }
		local orangeStrokeStop3 = { 1, color(18, 8, 0) }
		orangeStrokeStops[1] = orangeStrokeStop1
		orangeStrokeStops[2] = orangeStrokeStop2
		orangeStrokeStops[3] = orangeStrokeStop3
		orange.Stroke = sequence(orangeStrokeStops)
		orange.Outline = color(255, 194, 112)
		palettes.Orange = orange
	end

	do
		local red = {}
		local redTextStops = {}
		local redTextStop1 = { 0, color(255, 105, 105) }
		local redTextStop2 = { 0.4, color(255, 28, 40) }
		local redTextStop3 = { 1, color(184, 0, 18) }
		redTextStops[1] = redTextStop1
		redTextStops[2] = redTextStop2
		redTextStops[3] = redTextStop3
		red.Text = sequence(redTextStops)
		local redStrokeStops = {}
		local redStrokeStop1 = { 0, color(124, 0, 15) }
		local redStrokeStop2 = { 0.55, color(61, 0, 9) }
		local redStrokeStop3 = { 1, color(18, 0, 3) }
		redStrokeStops[1] = redStrokeStop1
		redStrokeStops[2] = redStrokeStop2
		redStrokeStops[3] = redStrokeStop3
		red.Stroke = sequence(redStrokeStops)
		red.Outline = color(255, 128, 138)
		palettes.Red = red
	end
end

do
	local espCtx = {
		espModule = espModule,
		espSection = espSection,
		color = color,
		sequence = sequence,
		palettes = palettes,
		generateRandomId = generateRandomId,
		tbl = tbl,
		localPlayer = localPlayer,
		addCleanup = addCleanup,
		saeApi = saeApi,
		fixNoneLabel = fixNoneLabel,
		uiParent = uiParent,
		networking = networking,
		mutationLabel = mutationLabel,
		createValueSlider = createValueSlider,
		Players = Players,
		RunService = RunService,
		ReplicatedStorage = ReplicatedStorage,
	}
	lib.espCtx = espCtx
	local ESP = lib.LoadUI("ESP", espCtx) or {}
	lib.ESP = ESP

	local stealPanelCtx = {
		ui = lib.UI, gui = lib.Gui, services = lib.uiCtx and lib.uiCtx.services,
		store = lib.UIConfig.store, setStored = lib.UIConfig.setStored, pathKey = lib.UIConfig.pathKey,
		LinkhiveLib = LinkhiveLib, addCleanup = addCleanup, autoStealToggle = autoStealToggle,
		stealPanelToggle = saeApi.StealPanelToggle,
		espModule = espModule, generateRandomId = generateRandomId, linkhiveWindow = linkhiveWindow,
		localPlayer = localPlayer, networking = networking, saeApi = saeApi,
		stealPriority = stealPriority, stealPriorityOptions = stealPriorityOptions, tbl = tbl,
	}
	lib.stealPanelCtx = stealPanelCtx
	local StealPanel = lib.LoadUI("StealPanel", stealPanelCtx) or {}
	lib.StealPanel = StealPanel

end

local notify, TweenService, GuiService, StarterGui, antiGuard, antiGuardTheme, LinkhiveAntiGuard

do

	local progressionSection = linkhiveWindow:CreateTab({ Name = "Progress", SectionsExpanded = true }):CreateSection({ Name = "Auto Progression", Expanded = true })

	do
		local remoteCache = {}
		local progressApi

		progressApi = {
			Remote = function(remoteName)
				local cachedRemote = remoteCache[remoteName]
				if cachedRemote ~= nil then
					return cachedRemote or nil
				end
				local remote = networking:FindFirstChild(remoteName)
				remoteCache[remoteName] = remote or false
				return remote
			end,
			Invoke = function(remoteName, ...)
				local remoteFunction = progressApi.Remote(remoteName)
				if not remoteFunction or not remoteFunction:IsA("RemoteFunction") then
					return false, nil
				end
				local ok, result = pcall(remoteFunction.InvokeServer, remoteFunction, ...)
				return ok, result
			end,
			Fire = function(eventName, ...)
				local remoteEvent = progressApi.Remote(eventName)
				if not remoteEvent or not remoteEvent:IsA("RemoteEvent") then
					return false
				end
				return pcall(remoteEvent.FireServer, remoteEvent, ...)
			end,
		}

		local saveData = CTN_JIT(function()
			local save = tbl.Save
			if type(save) ~= "table" or type(save.Get) ~= "function" then
				return nil
			end
			local ok, result = pcall(save.Get)
			return ok and type(result) == "table" and result or nil
		end)

		progressApi.SaveData = saveData
		local moneyFieldNames = { "Money", "Cash", "Coins", "Currency", "Balance" }

		progressApi.Money = function()
			local savedMoneyData = saveData()

			if savedMoneyData then
				for _, moneyFieldName in ipairs(moneyFieldNames) do
					local num = tonumber(savedMoneyData[moneyFieldName])
					if num then
						return num
					end
				end
			end

			local leaderstats = localPlayer:FindFirstChild("leaderstats")

			if leaderstats then
				for _, statFieldName in ipairs(moneyFieldNames) do
					local statInstance = leaderstats:FindFirstChild(statFieldName)
					if statInstance and tonumber(statInstance.Value) then
						return tonumber(statInstance.Value)
					end
				end
			end

			return nil
		end

		progressApi.AddWorker = scheduler.Add
		progressApi.Backoff = scheduler.Backoff

		local watchedFieldNames = {
			"Money",
			"BaseUpgradeLevel",
			"TreadmillUpgradeLevel",
			"TrailInventory",
			"PendingOfflineMoney",
		}

		local save = tbl.Save

		if type(save) == "table" and type(save.FieldSignal) == "function" then
			for _, watchedFieldName in ipairs(watchedFieldNames) do
				local ok, result = pcall(save.FieldSignal, watchedFieldName)

				if ok and type(result) == "table" and type(result.Connect) == "function" then
					local ok2, result2 = pcall(result.Connect, result, function()
						local nowWake = os.clock()
						if nowWake - (saeApi.LastFieldWake or 0) < 1.5 then return end
						saeApi.LastFieldWake = nowWake
						scheduler.Wake()
					end)

					if ok2 and result2 then
						addCleanup(function()
							pcall(function()
								result2:Disconnect()
							end)
						end)
					end
				end
			end
		end

		local autoBuyTrailToggle = nil
		local trailList = nil
		local attemptedTrailIds = {}

		local buildTrailList = CTN_JIT(function()
			local trailsData = safeRequire(function()
				return ReplicatedStorage.Data.Trails
			end)

			local directory = type(trailsData) == "table" and trailsData.Directory or nil
			if type(directory) ~= "table" then
				return {}
			end
			local trailRecords = {}

			for k, trailEntry in pairs(directory) do
				if type(trailEntry) == "table" then
					table.insert(trailRecords, { Id = tostring(trailEntry._id or k), Price = tonumber(trailEntry.Price) or math.huge })
				end
			end

			table.sort(trailRecords, function(entryA, entryB)
				return entryA.Price < entryB.Price
			end)

			return trailRecords
		end)

		local autoBuyTrailWorker = CTN_JIT(function(backoffArg)
			if not espModule.ReadToggle(autoBuyTrailToggle, false) then
				return false
			end
			trailList = trailList or buildTrailList()
			local trailSaveData = progressApi.SaveData()
			if not trailSaveData or #trailList == 0 then
				return false
			end
			local trailInventory = type(trailSaveData.TrailInventory) == "table" and trailSaveData.TrailInventory or {}
			local trailMoney = tonumber(trailSaveData.Money) or 0

			for _, trail in ipairs(trailList) do
				if trailInventory[trail.Id] ~= true and not attemptedTrailIds[trail.Id] and trail.Price <= trailMoney then
					local AskPurchase, purchaseResult = progressApi.Invoke("RF/Trailwear/AskPurchase", trail.Id)
					if AskPurchase and purchaseResult ~= false then
						return true
					end
					attemptedTrailIds[trail.Id] = true
					progressApi.Backoff(backoffArg)
					return false
				end
			end

			return false
		end)

		autoBuyTrailToggle = progressionSection:CreateToggle({
			Name = "Auto Buy Trail",
			Note = "Automatically buy available trails when affordable",
			Default = false,
			Callback = function()
				table.clear(attemptedTrailIds)
				trailList = nil
			end,
		})

		progressApi.AddWorker(autoBuyTrailWorker)
		local autoUpgradeBaseToggle = nil

		local autoUpgradeBaseWorker = CTN_JIT(function()
			if not espModule.ReadToggle(autoUpgradeBaseToggle, false) then
				return false
			end
			local baseSaveData = progressApi.SaveData()
			if not baseSaveData then
				return false
			end

			local basesData = safeRequire(function()
				return ReplicatedStorage.Data.Bases
			end)

			local bases = type(basesData) == "table" and basesData.BASES or nil
			if type(bases) ~= "table" then
				return false
			end
			local baseLevel = tonumber(baseSaveData.BaseUpgradeLevel) or 0
			local ok = nil

			if type(basesData.GetMaxBaseLevel) == "function" then
				local result
				ok, result = pcall(basesData.GetMaxBaseLevel)
				ok = ok and tonumber(result) or nil
			end

			if ok and baseLevel >= ok then
				return false
			end
			local nextBase = bases[baseLevel + 1]
			local num = type(nextBase) == "table" and tonumber(nextBase.Cost) or nil

			if num then
				num = (tonumber(baseSaveData.Money) or 0) >= num
			end

			if num then
				return progressApi.Fire("RE/Homestead/AskBaseTierRaise")
			end
			return false
		end)

		autoUpgradeBaseToggle = progressionSection:CreateToggle({
			Name = "Auto Upgrade Base",
			Note = "Automatically upgrade base when money is available",
			Default = false,
		})

		progressApi.AddWorker(autoUpgradeBaseWorker)
		local autoUpgradeTreadmillToggle = nil

		local autoUpgradeTreadmillWorker = CTN_JIT(function()
			if not espModule.ReadToggle(autoUpgradeTreadmillToggle, false) then
				return false
			end
			local treadmillSaveData = progressApi.SaveData()
			if not treadmillSaveData then
				return false
			end

			local treadmillsData = safeRequire(function()
				return ReplicatedStorage.Data.Treadmills
			end)

			if type(treadmillsData) ~= "table" or type(treadmillsData.GetByUpgradeLevel) ~= "function" then
				return false
			end
			local ok, result = pcall(treadmillsData.GetByUpgradeLevel, (tonumber(treadmillSaveData.TreadmillUpgradeLevel) or 0) + 1)
			if not ok or type(result) ~= "table" then
				return false
			end
			local id2 = result._id
			local huge = tonumber(result.Price) or math.huge
			local flag4 = type(id2) == "string"

			if flag4 then
				flag4 = (tonumber(treadmillSaveData.Money) or 0) >= huge
			end

			if flag4 then
				local AskTierRaise, tierRaiseResult = progressApi.Invoke("RF/Treadmill/AskTierRaise", id2)
				return AskTierRaise and tierRaiseResult ~= false
			end
			return false
		end)

		autoUpgradeTreadmillToggle = progressionSection:CreateToggle({
			Name = "Auto Upgrade Treadmill",
			Note = "Automatically upgrade treadmill when money is available",
			Default = false,
		})

		progressApi.AddWorker(autoUpgradeTreadmillWorker)
		local claimInterval = 15
		local autoClaimToggle = nil
		local claimElapsed = 15
		local now = os.clock()

		local autoClaimWorker = CTN_JIT(function()
			if not espModule.ReadToggle(autoClaimToggle, false) then
				return false
			end
			local now2 = os.clock()
			claimElapsed += now2 - now
			now = now2
			local num = progressApi.SaveData()
			num = num and tonumber(num.PendingOfflineMoney) or nil

			if num == nil then
				local PendingCheck, pendingCheckResult = progressApi.Invoke("RF/AwayEarnings/PendingCheck")
				num = PendingCheck and pendingCheckResult ~= false and pendingCheckResult ~= nil and 1 or 0
			end

			local flag4 = false

			if num > 0 then
				local collectResult
				flag4, collectResult = progressApi.Invoke("RF/AwayEarnings/AskCollect")
				flag4 = flag4 and collectResult ~= false
			end

			if claimInterval <= claimElapsed then
				claimElapsed = 0
				local AskRedeemAll, redeemAllResult = progressApi.Invoke("RF/Codex/AskRedeemAll")
				flag4 = flag4 or AskRedeemAll and redeemAllResult ~= false
				progressApi.Invoke("RF/Codex/AskRedeemLimitedEgg")
			end

			return flag4
		end)

		autoClaimToggle = progressionSection:CreateToggle({
			Name = "Auto Claim",
			Note = "Claim offline money & index rewards",
			Default = false,
			Callback = function()
				claimElapsed = claimInterval
			end,
		})

		progressApi.AddWorker(autoClaimWorker)
	end

	saeApi.IndexClaimHandle = progressionSection:CreateToggle({
		Name = "Auto Claim Index",
		Note = "Claim index rewards as soon as they unlock",
		Default = false,
		Callback = function()
			if type(saeApi.IndexClaimRestart) == "function" then
				saeApi.IndexClaimRestart()
			end
		end,
	})

	notify = function(notifyTitle, notifyText)
		if type(v.Notify) == "function" then
			pcall(v.Notify, notifyTitle, notifyText, 5)
		end
	end

	local serverTab = linkhiveWindow:CreateTab({ Name = "Server", SectionsExpanded = true })
	saeApi.ServerTab = serverTab
	local serverSection = serverTab:CreateSection({ Name = "Server", Expanded = true })
	local TeleportService = game:GetService("TeleportService")
	local HttpService = game:GetService("HttpService")
	local GuiService2 = game:GetService("GuiService")

	do
		local getQueueOnTeleport = CTN_JIT(function()
			if false then
				return queue_on_teleport
			end

			if type(queueonteleport) == "function" then
				return queueonteleport
			end

			if type(syn) == "table" and type(syn.queue_on_teleport) == "function" then
				return syn.queue_on_teleport
			end

			if type(fluxus) == "table" and type(fluxus.queue_on_teleport) == "function" then
				return fluxus.queue_on_teleport
			end
			return nil
		end)

		local setAutoLoadEnabled = CTN_JIT(function(autoLoadEnabled)
			pcall(function()
				TeleportService:SetTeleportSetting("__LinkhiveAutoLoadScriptEnabled", autoLoadEnabled)
			end)

			if not autoLoadEnabled then
				return true
			end
			local queueOnTeleport = getQueueOnTeleport()
			if not queueOnTeleport then
				return false
			end

			return true
		end)

		local autoLoadToggle = nil

		local applyAutoLoadToggle = CTN_JIT(function()
			if autoLoadToggle and saeApi.Toggle(autoLoadToggle, false) then
				setAutoLoadEnabled(true)
			end
		end)

		autoLoadToggle = nil

		local str = "Least Players"
		local teleportTimeout = 10
		local teleportDeadline = 0
		local currentJobId = nil
		local visitedJobs = {}
		local flag4 = false
		local hopAttempt = 0
		local flag5 = false
		local serverListCache = nil
		local str2 = ""
		local serverListCachedAt = 0
		local serverListCacheTtl = 60

		local markJobVisited = CTN_JIT(function(visitedJobId)
			teleportDeadline = 0
			currentJobId = nil

			if visitedJobId then
				visitedJobs[visitedJobId] = true
			end
		end)

		pcall(function()
			TeleportService.TeleportInitFailed:Connect(function(initFailedPlayer, teleportResult, teleportError)
				if not currentJobId then
					return
				end
				markJobVisited(currentJobId)
				flag5 = true

				if not flag4 then
					notify("Server Hop Failed", tostring(teleportError ~= "" and teleportError or teleportResult))
				end
			end)
		end)

		local fetchServerList = CTN_JIT(function(sortMode)
			local str3 = tostring(game.JobId or "")
			local serverList = {}
			local flag6 = sortMode == "Random"
			local str4 = sortMode == "Least Players" and "Asc" or "Desc"
			local maxPages = flag6 and 3 or 6
			local nextPageCursor = nil

			for i = 1, maxPages do
				local str5 = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&excludeFullGames=true&limit=100", game.PlaceId, str4)

				if nextPageCursor and nextPageCursor ~= "" then
					str5 ..= "&cursor=" .. HttpService:UrlEncode(nextPageCursor)
				end

				local ok, result = pcall(function()
					return HttpService:JSONDecode(game:HttpGet(str5))
				end)

				if not ok or type(result) ~= "table" then
					return serverList, false
				end
				local ipairs = ipairs
				local data = result.data or {}

				for _, serverEntry in ipairs(data) do
					local str6 = tostring(serverEntry.id or "")
					local huge = tonumber(serverEntry.playing) or math.huge
					local maxPlayers = tonumber(serverEntry.maxPlayers) or 0

					if str6 ~= "" and str6 ~= str3 and huge < maxPlayers then
						serverList[#serverList + 1] = { Id = str6, Playing = huge, Room = maxPlayers - huge }
					end
				end

				if #serverList > 0 and not flag6 then
					break
				end
				nextPageCursor = result.nextPageCursor
				if not nextPageCursor or nextPageCursor == "" then
					break
				end
			end

			return serverList, true
		end)

		local serverHop = CTN_JIT(function(hopMode)
			local hopServers

			if serverListCache and str2 == hopMode and os.clock() - serverListCachedAt < serverListCacheTtl then
				hopServers = serverListCache
			else
				local fetchOk
				hopServers, fetchOk = fetchServerList(hopMode)
				if not fetchOk then
					return "fetch"
				end
				serverListCache = hopServers
				str2 = hopMode
				serverListCachedAt = os.clock()
			end

			local function filterServersByRoom(minRoom)
				local eligibleServers = {}

				for _, candidateServer in ipairs(hopServers) do
					if not visitedJobs[candidateServer.Id] and candidateServer.Room >= minRoom then
						eligibleServers[#eligibleServers + 1] = candidateServer
					end
				end

				return eligibleServers
			end

			local candidates = filterServersByRoom(2)

			if #candidates == 0 then
				candidates = filterServersByRoom(1)
			end

			if #candidates == 0 and next(visitedJobs) ~= nil then
				table.clear(visitedJobs)
				candidates = filterServersByRoom(1)
			end

			if #candidates == 0 then
				markJobVisited(nil)
				serverListCache = nil
				return "empty"
			end

			local id2

			if hopMode == "Random" then
				id2 = candidates[math.random(1, #candidates)].Id
			else
				table.sort(candidates, function(serverA, serverB)
					if hopMode == "Least Players" then
						return serverA.Playing < serverB.Playing
					end
					return serverA.Playing > serverB.Playing
				end)

				id2 = candidates[1].Id
			end

			flag5 = false
			currentJobId = id2
			teleportDeadline = os.clock() + teleportTimeout
			pcall(applyAutoLoadToggle)

			if not pcall(function()
				TeleportService:TeleportToPlaceInstance(game.PlaceId, id2, localPlayer)
			end) then
				markJobVisited(id2)
				return "failed"
			end

			local hopWaitDeadline = os.clock() + teleportTimeout

			while os.clock() < hopWaitDeadline do
				if flag5 then
					return "denied"
				end
				task.wait(0.25)
			end

			return "waiting"
		end)

		saeApi.ServerHop = serverHop
		saeApi.ServerHopMode = function() return str end
		saeApi.ServerHopReset = function()
			serverListCache = nil
			table.clear(visitedJobs)
		end

		serverSection:CreateDropdown({
			Name = "Server Hop Mode",
			Options = { "Most Players", "Random", "Least Players" },
			Default = "Least Players",
			Callback = function(hopModeValue)
				str = tostring(hopModeValue or "Least Players")
			end,
		})

		serverSection:CreateButton({
			Name = "Server Hop",
			ButtonText = "Hop",
			Callback = function()
				hopAttempt += 1
				local attemptSnapshot = hopAttempt

				task.spawn(function()
					flag4 = true
					local tryCount = 0

					while attemptSnapshot == hopAttempt do
						tryCount += 1
						local hopStatus = serverHop(str)

						if not (hopStatus == "waiting" or attemptSnapshot ~= hopAttempt) then
							if hopStatus == "empty" then
								serverListCache = nil
								table.clear(visitedJobs)
							end

							if tryCount % 10 == 0 then
								notify("Server Hop", string.format("Every server was full so far, %d tries.", tryCount))
							end

							task.wait(hopStatus == "fetch" and 1 or 0.1)
							continue
						end

						break
					end

					if attemptSnapshot == hopAttempt then
						flag4 = false
					end
				end)
			end,
		})
	end

	do
		local rejoinCooldown = 8
		local rejoinDeadline = 0
		local str = ""
		local jobIdInput = nil

		local isTeleportBusy = CTN_JIT(function()
			return os.clock() < rejoinDeadline
		end)

		local setTeleportBusy = CTN_JIT(function(busy)
			rejoinDeadline = busy and os.clock() + rejoinCooldown or 0
		end)

		local normalizeJobId = CTN_JIT(function(rawJobId)
			local match = tostring(rawJobId or ""):match("^%s*(.-)%s*$")
			return match:match("%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x") or match
		end)

		local readJobId = CTN_JIT(function()
			local inputValue = str
			local result = str

			if jobIdInput then
				local ok

				ok, result = pcall(function()
					local controller = jobIdInput._controller
					return controller and controller.GetValue and controller.GetValue()
				end)

				if not (ok and type(result) == "string" and result ~= "") then
					local exitTo = nil

					for _, methodName in ipairs({ "Get", "GetValue", "GetText" }) do
						local ok2, result2 = pcall(function()
							return jobIdInput[methodName]
						end)

						if ok2 and type(result2) == "function" then
							local ok3
							ok3, result = pcall(result2, jobIdInput)
							if ok3 and type(result) == "string" and result ~= "" then
								exitTo = 1
								break
							end
						end
					end

					if exitTo ~= 1 then
						result = inputValue
					end
				end
			end

			local normalizedJobId = normalizeJobId(result)

			if normalizedJobId == "" then
				local ok, result2 = pcall(function()
					local clipboardGetter = getclipboard or readclipboard or getrbxclipboard
					return type(clipboardGetter) == "function" and clipboardGetter() or nil
				end)

				if ok and type(result2) == "string" then
					normalizedJobId = normalizeJobId(result2)
				end
			end

			return normalizedJobId
		end)

		local writeJobIdInput = CTN_JIT(function(jobIdToWrite)
			if not jobIdInput then
				return
			end

			pcall(function()
				local controller = jobIdInput._controller

				if controller and controller.SetValue then
					controller.SetValue(jobIdToWrite, false)
				end
			end)

			str = normalizeJobId(jobIdToWrite)
		end)

		local rejoinServer = CTN_JIT(function(rejoinFailTitle)
			setTeleportBusy(true)
			pcall(AutoLoadBeforeTeleport)

			if not pcall(function()
				if game.JobId ~= "" then
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, localPlayer)
				else
					TeleportService:Teleport(game.PlaceId, localPlayer)
				end
			end) then
				setTeleportBusy(false)
				notify(rejoinFailTitle, "Roblox could not rejoin the server.")
			end
		end)

		pcall(function()
			TeleportService.TeleportInitFailed:Connect(function(rejoinFailedPlayer, rejoinTeleportResult, rejoinErrorMessage)
				if not isTeleportBusy() then
					return
				end
				setTeleportBusy(false)
				notify("Teleport Failed", tostring(rejoinErrorMessage ~= "" and rejoinErrorMessage or rejoinTeleportResult))
			end)
		end)

		jobIdInput = serverSection:CreateInput({
			Name = "Job ID",
			Placeholder = "Paste a server Job ID...",
			Default = "",
			MaxLength = 100,
			Callback = function(jobIdText)
				str = normalizeJobId(jobIdText)
			end,
		})

		if jobIdInput then
			jobIdInput._configIgnored = true

			if jobIdInput.State and not jobIdInput.State._registered then
				jobIdInput.State._configIgnored = true
			end
		end

		serverSection:CreateButton({
			Name = "Join Job ID",
			ButtonText = "Join",
			Callback = function()
				if isTeleportBusy() then
					notify("Join Job ID Failed", "A teleport is already running, try again shortly.")
					return
				end
				local joinJobId = readJobId()
				if joinJobId == "" then
					notify("Join Job ID Failed", "Paste a valid Job ID first.")
					return
				end
				setTeleportBusy(true)
				pcall(AutoLoadBeforeTeleport)

				if not pcall(function()
					TeleportService:TeleportToPlaceInstance(game.PlaceId, joinJobId, localPlayer)
				end) then
					setTeleportBusy(false)
					notify("Join Job ID Failed", "Roblox could not join that server.")
				end
			end,
		})

		serverSection:CreateButton({
			Name = "Copy Current Job ID",
			ButtonText = "Copy",
			Callback = function()
				local str2 = tostring(game.JobId or "")
				writeJobIdInput(str2)
				local clipboardSetter = setclipboard or toclipboard
				notify((type(clipboardSetter) == "function" and pcall(clipboardSetter, str2) or false) and "Job ID Copied" or "Job ID Shown", str2)
			end,
		})

		serverSection:CreateButton({
			Name = "Rejoin Server",
			ButtonText = "Rejoin",
			Callback = function()
				if isTeleportBusy() then
					notify("Rejoin Failed", "A teleport is already running, try again shortly.")
					return
				end
				rejoinServer("Rejoin Failed")
			end,
		})

		local rejoinState = { Option = nil, Fired = false, TeleportingAt = 0 }

		local isErrorPromptVisible = CTN_JIT(function()
			local robloxPromptGui = CoreGui:FindFirstChild("RobloxPromptGui")
			robloxPromptGui = robloxPromptGui and robloxPromptGui:FindFirstChild("promptOverlay")
			return robloxPromptGui ~= nil and robloxPromptGui:FindFirstChild("ErrorPrompt") ~= nil
		end)

		pcall(function()
			local connection = localPlayer.OnTeleport:Connect(function(teleportState)
				if teleportState == Enum.TeleportState.Failed then
					rejoinState.TeleportingAt = 0
				else
					rejoinState.TeleportingAt = os.clock()
				end
			end)

			addCleanup(function()
				pcall(function()
					connection:Disconnect()
				end)
			end)
		end)

		rejoinState.Option = serverSection:CreateToggle({ Name = "Auto Rejoin When Disconnect", Default = true })

		local handleDisconnectRejoin = CTN_JIT(function(disconnectMessage)
			if rejoinState.Fired or rejoinState.Option == nil or not saeApi.Toggle(rejoinState.Option, false) or isTeleportBusy() then
				return
			end
			local flag4 = rejoinState.TeleportingAt > 0

			if flag4 then
				local teleportingAt = rejoinState.TeleportingAt
				flag4 = os.clock() - teleportingAt < 60
			end

			if flag4 then
				return
			end
			local lowerMessage = string.lower(tostring(disconnectMessage or ""))
			if lowerMessage == "" or string.find(lowerMessage, "teleport", 1, true) then
				return
			end
			local errorCode = nil

			pcall(function()
				errorCode = GuiService2:GetErrorCode()
			end)

			if errorCode == Enum.ConnectionError.DisconnectDuplicatePlayer or string.find(lowerMessage, "banned", 1, true) or string.find(lowerMessage, "same account", 1, true) then
				return
			end
			rejoinState.Fired = true
			local placeId = game.PlaceId
			local str2 = tostring(game.JobId or "")
			local flag5 = string.find(lowerMessage, "shut", 1, true) ~= nil or string.find(lowerMessage, "no longer", 1, true) ~= nil or string.find(lowerMessage, "closed", 1, true) ~= nil
			pcall(AutoLoadBeforeTeleport)
			notify("Auto Rejoin", flag5 and "Server closed, joining another one." or "Disconnected, rejoining now.")

			task.spawn(function()
				local rejoinAttempt = 0

				while true do
					rejoinAttempt += 1
					local flag6 = not flag5 and str2 ~= "" and rejoinAttempt <= 2

					pcall(function()
						if flag6 then
							TeleportService:TeleportToPlaceInstance(placeId, str2, localPlayer)
						else
							TeleportService:Teleport(placeId, localPlayer)
						end
					end)

					task.wait(flag6 and 4 or 5)
				end
			end)
		end)

		pcall(function()
			local connection = GuiService2.ErrorMessageChanged:Connect(function(errorMessage)
				task.wait(0.3)

				if isErrorPromptVisible() then
					handleDisconnectRejoin(errorMessage)
				end
			end)

			addCleanup(function()
				pcall(function()
					connection:Disconnect()
				end)
			end)
		end)

		task.spawn(function()
			local robloxPromptGui = CoreGui:WaitForChild("RobloxPromptGui", 30)
			robloxPromptGui = robloxPromptGui and robloxPromptGui:WaitForChild("promptOverlay", 30)
			if not robloxPromptGui then
				return
			end

			local connection = robloxPromptGui.ChildAdded:Connect(function(child)
				if child.Name ~= "ErrorPrompt" then
					return
				end
				task.wait(0.2)
				local str2 = ""

				for _, descendant in ipairs(child:GetDescendants()) do
					if descendant:IsA("TextLabel") and descendant.Name == "ErrorMessage" then
						str2 = descendant.Text
					end
				end

				if str2 == "" then
					pcall(function()
						str2 = GuiService2:GetErrorMessage()
					end)
				end

				handleDisconnectRejoin(str2 ~= "" and str2 or "disconnected")
			end)

			addCleanup(function()
				pcall(function()
					connection:Disconnect()
				end)
			end)
		end)
	end

	local webhookTab = linkhiveWindow:CreateTab({ Name = "Webhook", SectionsExpanded = true })
	lib.tabHandles["Webhook"] = webhookTab

	local miscTab = linkhiveWindow:CreateTab({ Name = "Misc", SectionsExpanded = true })
	local performanceSection = miscTab:CreateSection({ Name = "Performance", Expanded = true })
	local interfaceSection = miscTab:CreateSection({ Name = "Interface", Expanded = true })
	interfaceSection:CreateToggle({
		Name = "Notifications",
		Note = "Show the notification cards and banners; off hides every one of them",
		Default = true,
		Callback = function(on)
			LinkhiveLib.NotifyOn = on == true
		end,
	})
	local themeBase = "Linkhive"
	local colorOverrides = {}
	local colorPending = false
	local applyColors = CTN_NO_VIRTUALIZE(function()
		if colorPending then return end
		colorPending = true
		task.delay(0.12, function()
			colorPending = false
			if not lib.Airflow then return end
			local theme = themeBase
			if next(colorOverrides) then
				theme = { Base = themeBase }
				for k, v in pairs(colorOverrides) do theme[k] = v end
			end
			pcall(function() lib.Airflow:SetTheme(theme) end)
		end)
	end)
	interfaceSection:CreateDropdown({
		Name = "Theme",
		Note = "Linkhive = the original yellow with a living dark-gold outline and text (default); Yslem = black with gold; Premium = black with electric yellow. Your custom colors stay on top of it. The floating panels follow after a relaunch",
		Options = {"Linkhive", "Yslem", "Premium"},
		Default = "Linkhive",
		Callback = function(themeName)
			if type(themeName) == "string" then
				themeBase = themeName
				applyColors()
			end
		end,
	})
	local colorSection = miscTab:CreateSection({ Name = "Colors", Expanded = false })
	local colorPickers = {}
	local colorKeys = {
		{ "Accent", "Accent", "Highlights, toggles, sliders and primary buttons" },
		{ "AccentDark", "Text On Accent", "Text and icons drawn on the accent colour" },
		{ "Background", "Background", "Window fill" },
		{ "Surface", "Surface", "Chips, text boxes and dropdown rows" },
		{ "Surface2", "Cards", "Element cards and the selected tab" },
		{ "Surface3", "Tracks", "Toggle pill when off and slider tracks" },
		{ "Stroke", "Outline", "Outlines at rest" },
		{ "StrokeHover", "Outline Hover", "Outlines on hover and focus" },
		{ "Text", "Text", "Primary text" },
		{ "Muted", "Muted Text", "Secondary text and notes" },
	}
	for _, entry in ipairs(colorKeys) do
		local themeKey = entry[1]
		local current = lib.Airflow and lib.Airflow.Theme and lib.Airflow.Theme[themeKey]
		colorPickers[themeKey] = colorSection:CreateColorPicker({
			Name = entry[2],
			Note = entry[3],
			Default = typeof(current) == "Color3" and current or Color3.new(1, 1, 1),
			Callback = function(c)
				colorOverrides[themeKey] = c
				applyColors()
			end,
		})
	end
	colorSection:CreateButton({
		Name = "Reset Colors",
		Note = "Drop every custom colour and go back to the selected theme",
		Callback = function()
			table.clear(colorOverrides)
			applyColors()
			task.delay(0.2, function()
				local theme = lib.Airflow and lib.Airflow.Theme
				for themeKey, picker in pairs(colorPickers) do
					if theme and typeof(theme[themeKey]) == "Color3" then picker:Set(theme[themeKey], false) end
					lib.UIConfig.setStored(lib.UIConfig.pathKey(colorSection, picker.Name), nil)
				end
			end)
		end,
	})
	interfaceSection:CreateToggle({
		Name = "Open On Launch",
		Note = "Open the window when the script starts (the pill stays available)",
		Default = true,
	})

	do
		local rarityGlyph = CTN_NO_VIRTUALIZE(function(rank)
			if (tonumber(rank) or 0) >= 12 then return "◆" end
			if (tonumber(rank) or 0) >= 8 then return "●" end
			return "•"
		end)
		local fieldSummary = CTN_NO_VIRTUALIZE(function()
			local rows = {}
			local records = saeApi.FieldRecords and saeApi.FieldRecords() or nil
			if records then
				for _, rec in pairs(records) do
					if type(rec) == "table" and rec.State ~= "Claimed" then
						local name, rank, rarity = saeApi.DescribeEgg(rec.AssetCategory)
						rows[#rows + 1] = { Name = name, Rank = rank, Rarity = rarity }
					end
				end
			end
			table.sort(rows, function(a, b)
				if a.Rank ~= b.Rank then return a.Rank > b.Rank end
				return a.Name < b.Name
			end)
			local lines = { "TOP EGGS" }
			for i = 1, math.min(#rows, 5) do
				lines[#lines + 1] = string.format("%s %d. %s  [%s]", rarityGlyph(rows[i].Rank), i, rows[i].Name, rows[i].Rarity)
			end
			if #rows == 0 then lines[#lines + 1] = "no egg on the field" end
			lines[#lines + 1] = ""
			lines[#lines + 1] = "STEAL HISTORY"
			local history = saeApi.StealHistory or {}
			for i = #history, math.max(1, #history - 5), -1 do
				local h = history[i]
				lines[#lines + 1] = string.format("%s %s  [%s]", h.Ok and "+" or "-", h.Name, h.Rarity)
			end
			if #history == 0 then lines[#lines + 1] = "nothing yet" end
			return table.concat(lines, "\n")
		end)
		local sessionText = interfaceSection:CreateText({ Name = "Farm Session", Text = "Waiting for the first steal" })
		local sessionBar = interfaceSection:CreateProgress({
			Name = "Steal Success",
			Desc = "Delivered out of the steals of this session",
			Value = 0,
			Format = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end,
		})
		local sessionAlive = true
		addCleanup(function() sessionAlive = false end)
		task.spawn(function()
			while sessionAlive do
				local win = lib.mainWindow and lib.mainWindow.af
				local open = win ~= nil and win.Open == true
				if open then
					local history = saeApi.StealHistory or {}
					local delivered = 0
					for _, entry in ipairs(history) do
						if entry.Ok then delivered += 1 end
					end
					sessionBar:Set(#history > 0 and delivered / #history or 0)
					sessionText:Set(string.format("Delivered %d of %d steals\n%s", delivered, #history, fieldSummary()))
				end
				task.wait(open and 1 or 2)
			end
		end)
	end

	local animToggle
	animToggle = performanceSection:CreateToggle({
		Name = "UI Optimizer",
		Note = "Removes every interface animation and effect (strokes, gradients, glows, pop-ups)",
		Default = false,
		Callback = function(optimizerState)
			if type(optimizerState) ~= "boolean" then
				optimizerState = saeApi.Toggle(animToggle, true)
			end
			LinkhiveLib.SetNoAnim(optimizerState == true)
		end,
	})

	performanceSection:CreateToggle({
		Name = "Disable 3D Render",
		Note = "Stops drawing the 3D world to save the GPU; the interface keeps working",
		Default = false,
		NoRestore = true,
		Callback = function(on)
			pcall(function() RunService:Set3dRenderingEnabled(on ~= true) end)
		end,
	})
	addCleanup(function()
		pcall(function() RunService:Set3dRenderingEnabled(true) end)
	end)

	local soundToggle
	soundToggle = performanceSection:CreateToggle({
		Name = "Interface Sounds",
		Note = "Soft click and open/close sounds",
		Default = true,
		Callback = function(soundState)
			if type(soundState) ~= "boolean" then
				soundState = saeApi.Toggle(soundToggle, true)
			end
			LinkhiveLib.SoundOn = soundState == true
		end,
	})

	do
		local Lighting = game:GetService("Lighting")
		local optimizerYieldInterval = 0.003
		local flag5 = false
		local optimizerGeneration = 0
		local thread = nil
		local optimizerConnections = {}
		local revertRecords = {}
		local obj = setmetatable({}, { __mode = "k" })
		local pendingDescendants = {}
		local connection = nil

		local recordPropertyChange = CTN_JIT(function(propertyGetter, propertySetter, propertyTarget)
			local ok, result = pcall(propertyGetter)
			if not ok then
				return
			end
			revertRecords[#revertRecords + 1] = { Setter = propertySetter, Value = result }
			pcall(propertySetter, propertyTarget)
		end)

		local readProperty = CTN_NO_VIRTUALIZE(function(targetInstance, propertyName)
			return targetInstance[propertyName]
		end)

		local writeProperty = CTN_NO_VIRTUALIZE(function(targetInstance, propertyName, propertyValue)
			targetInstance[propertyName] = propertyValue
		end)

		local setInstanceProperty = CTN_NO_VIRTUALIZE(function(targetInstance, propertyName, propertyValue)
			local ok, current = pcall(readProperty, targetInstance, propertyName)
			if not ok or current == propertyValue then
				return
			end

			local instanceProps = obj[targetInstance]
			if not instanceProps then
				instanceProps = {}
				obj[targetInstance] = instanceProps
			end
			if instanceProps[propertyName] == nil then
				instanceProps[propertyName] = { Value = current }
			end

			pcall(writeProperty, targetInstance, propertyName, propertyValue)
		end)

		local stripEffects = CTN_NO_VIRTUALIZE(function(effectInstance)
			if not flag5 or not effectInstance.Parent then
				return
			end

			if effectInstance:IsA("ParticleEmitter") then
				setInstanceProperty(effectInstance, "Enabled", false)
				setInstanceProperty(effectInstance, "Rate", 0)
			elseif effectInstance:IsA("Trail") or effectInstance:IsA("Beam") then
				setInstanceProperty(effectInstance, "Enabled", false)
			elseif effectInstance:IsA("PointLight") or effectInstance:IsA("SpotLight") or effectInstance:IsA("SurfaceLight") then
				setInstanceProperty(effectInstance, "Enabled", false)
				setInstanceProperty(effectInstance, "Brightness", 0)
			elseif effectInstance:IsA("Fire") or effectInstance:IsA("Smoke") or effectInstance:IsA("Sparkles") then
				setInstanceProperty(effectInstance, "Enabled", false)
			elseif effectInstance:IsA("Explosion") then
				setInstanceProperty(effectInstance, "Visible", false)
			elseif effectInstance:IsA("SpecialMesh") then
				setInstanceProperty(effectInstance, "TextureId", "")
			elseif effectInstance:IsA("Decal") or effectInstance:IsA("Texture") then
				if not (effectInstance.Name == "face" and effectInstance.Parent and effectInstance.Parent.Name == "Head") then
					setInstanceProperty(effectInstance, "Transparency", 1)
				end
			elseif effectInstance:IsA("MeshPart") then
				setInstanceProperty(effectInstance, "RenderFidelity", Enum.RenderFidelity.Performance)
				setInstanceProperty(effectInstance, "TextureID", "")
				setInstanceProperty(effectInstance, "CastShadow", false)
				setInstanceProperty(effectInstance, "Reflectance", 0)
				setInstanceProperty(effectInstance, "Material", Enum.Material.SmoothPlastic)
			elseif effectInstance:IsA("PartOperation") then
				return
			elseif effectInstance:IsA("BasePart") then
				setInstanceProperty(effectInstance, "CastShadow", false)
				setInstanceProperty(effectInstance, "Reflectance", 0)
				setInstanceProperty(effectInstance, "Material", Enum.Material.SmoothPlastic)
			elseif effectInstance:IsA("PostEffect") then
				setInstanceProperty(effectInstance, "Enabled", false)
			elseif effectInstance:IsA("Clouds") then
				setInstanceProperty(effectInstance, "Cover", 0)
				setInstanceProperty(effectInstance, "Density", 0)
			elseif effectInstance:IsA("Atmosphere") then
				setInstanceProperty(effectInstance, "Density", 0)
				setInstanceProperty(effectInstance, "Haze", 0)
				setInstanceProperty(effectInstance, "Glare", 0)
			end
		end)

		local disconnectOptimizer = CTN_JIT(function()
			for _, optimizerConnection in ipairs(optimizerConnections) do
				if optimizerConnection.Connected then
					optimizerConnection:Disconnect()
				end
			end

			table.clear(optimizerConnections)

			if connection then
				pcall(function()
					connection:Disconnect()
				end)

				connection = nil
			end
		end)

		local applyLowQuality = CTN_JIT(function()
			local rendering = settings().Rendering
			local terrain = workspace.Terrain

			local function applyQualitySetting(qualityObject, qualityProperty, qualityValue)
				recordPropertyChange(function()
					return qualityObject[qualityProperty]
				end, function(appliedValue)
					qualityObject[qualityProperty] = appliedValue
				end, qualityValue)
			end

			applyQualitySetting(rendering, "QualityLevel", Enum.QualityLevel.Level01)
			applyQualitySetting(rendering, "MeshPartDetailLevel", Enum.MeshPartDetailLevel.Level01)
			applyQualitySetting(rendering, "EditQualityLevel", Enum.QualityLevel.Level01)

			local ok, result = pcall(function()
				return UserSettings():GetService("UserGameSettings")
			end)

			if ok and result then
				applyQualitySetting(result, "SavedQualityLevel", Enum.SavedQualitySetting.QualityLevel1)
			end

			applyQualitySetting(Lighting, "GlobalShadows", false)
			applyQualitySetting(Lighting, "ShadowSoftness", 0)
			applyQualitySetting(Lighting, "FogEnd", 9e9)
			applyQualitySetting(Lighting, "Technology", Enum.Technology.Legacy)
			applyQualitySetting(Lighting, "EnvironmentDiffuseScale", 0)
			applyQualitySetting(Lighting, "EnvironmentSpecularScale", 0)
			applyQualitySetting(terrain, "Decoration", false)
			applyQualitySetting(terrain, "WaterWaveSize", 0)
			applyQualitySetting(terrain, "WaterWaveSpeed", 0)
			applyQualitySetting(terrain, "WaterReflectance", 0)
			applyQualitySetting(terrain, "WaterTransparency", 1)
		end)

		local stripDescendants = CTN_NO_VIRTUALIZE(function(stripRoot, stripGeneration)
			local now = os.clock()

			for _, descendant in ipairs(stripRoot:GetDescendants()) do
				if not flag5 or optimizerGeneration ~= stripGeneration then
					return false
				end
				stripEffects(descendant)

				if os.clock() - now > optimizerYieldInterval then
					RunService.Heartbeat:Wait()
					now = os.clock()
				end
			end

			return true
		end)

		local drainPendingDescendants = CTN_NO_VIRTUALIZE(function()
			if not flag5 or #pendingDescendants == 0 then
				return
			end
			local now = os.clock()

			while #pendingDescendants > 0 do
				local pendingDescendant = table.remove(pendingDescendants)
				stripEffects(pendingDescendant)
				if not (os.clock() - now > optimizerYieldInterval) then
					continue
				end
				break
			end
		end)

		local restoreProperties = CTN_NO_VIRTUALIZE(function()
			local now = os.clock()

			for k, instancePropMap in pairs(obj) do
				if k.Parent then
					for k2, propRecord in pairs(instancePropMap) do
						pcall(writeProperty, k, k2, propRecord.Value)
					end
				end

				obj[k] = nil

				if optimizerYieldInterval < os.clock() - now then
					RunService.Heartbeat:Wait()
					now = os.clock()
				end
			end
		end)

		local disableOptimizer = CTN_JIT(function()
			if not flag5 then
				return
			end
			flag5 = false
			optimizerGeneration += 1
			disconnectOptimizer()
			table.clear(pendingDescendants)

			if thread then
				pcall(task.cancel, thread)
				thread = nil
			end

			restoreProperties()

			for i = #revertRecords, 1, -1 do
				local revertRecord = revertRecords[i]
				pcall(revertRecord.Setter, revertRecord.Value)
			end

			table.clear(revertRecords)
		end)

		local enableOptimizer = CTN_JIT(function()
			if flag5 then
				return
			end
			flag5 = true
			optimizerGeneration += 1
			local generationSnapshot = optimizerGeneration
			applyLowQuality()

			local function watchDescendantAdded(watchedRoot)
				optimizerConnections[#optimizerConnections + 1] = watchedRoot.DescendantAdded:Connect(function(descendant)
					if flag5 and optimizerGeneration == generationSnapshot then
						pendingDescendants[#pendingDescendants + 1] = descendant
					end
				end)
			end

			watchDescendantAdded(workspace)
			watchDescendantAdded(Lighting)

			local function optimizerDrainBeat()
				if flag5 and optimizerGeneration == generationSnapshot then
					drainPendingDescendants()
				end
			end
			connection = RunService.Heartbeat:Connect(optimizerDrainBeat)

			thread = task.spawn(function()
				if stripDescendants(workspace, generationSnapshot) then
					stripDescendants(Lighting, generationSnapshot)
				end
			end)
		end)

		addCleanup(disableOptimizer)

		performanceSection:CreateToggle({
			Name = "Optimizer",
			Note = "Strip shadows, textures and effects for the highest FPS",
			Default = false,
			Callback = function(optimizerToggleState)
				if optimizerToggleState then
					enableOptimizer()
				else
					task.spawn(disableOptimizer)
				end
			end,
		})
	end

	do
		local badgeGenv = typeof(getgenv) == "function" and getgenv() or _G
		if badgeGenv.LinkhivePanelBadge then
			pcall(function() badgeGenv.LinkhivePanelBadge:Destroy() end)
			badgeGenv.LinkhivePanelBadge = nil
		end
		local badgeTween = game:GetService("TweenService")
		local hexColor = Color3.fromHex
		local B_ACCENT, B_LIGHT, B_BG, B_TEXT
		if LinkhiveLib.DarkPanels then
			B_ACCENT, B_LIGHT, B_BG, B_TEXT = hexColor("#FFC700"), hexColor("#FFF1A8"), hexColor("#0A0A0C"), Color3.fromRGB(255, 255, 255)
		else
			B_ACCENT, B_LIGHT, B_BG, B_TEXT = hexColor("#5C4200"), hexColor("#A67B00"), hexColor("#FFC700"), Color3.fromRGB(255, 255, 255)
		end
		local badgeParent
		pcall(function() badgeParent = typeof(gethui) == "function" and gethui() or nil end)
		badgeParent = badgeParent or game:GetService("CoreGui")
		local badgeGui = Instance.new("ScreenGui")
		badgeGui.Name = "LinkhivePanelBadge"
		badgeGui.ResetOnSpawn = false
		badgeGui.IgnoreGuiInset = true
		badgeGui.DisplayOrder = 30
		badgeGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		pcall(function() badgeGui.Parent = badgeParent end)
		if not badgeGui.Parent then badgeGui.Parent = localPlayer:WaitForChild("PlayerGui") end
		badgeGenv.LinkhivePanelBadge = badgeGui

		local bTween = CTN_NO_VIRTUALIZE(function(inst, seconds, props, style)
			local ok, tween = pcall(function()
				return badgeTween:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
			end)
			if ok and tween then tween:Play() end
		end)
		local bBands = CTN_NO_VIRTUALIZE(function(c1, c2)
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, c1), ColorSequenceKeypoint.new(0.25, c2), ColorSequenceKeypoint.new(0.5, c1),
				ColorSequenceKeypoint.new(0.75, c2), ColorSequenceKeypoint.new(1, c1),
			})
		end)

		local panelBadge = Instance.new("TextButton")
		panelBadge.Name = "PanelBadge"
		panelBadge.AnchorPoint = Vector2.new(1, 0.5)
		panelBadge.Size = UDim2.fromOffset(104, 38)
		panelBadge.Position = UDim2.new(1, -10, 0.5, 0)
		panelBadge.BackgroundColor3 = B_BG
		panelBadge.BackgroundTransparency = 1
		panelBadge.BorderSizePixel = 0
		panelBadge.AutoButtonColor = false
		panelBadge.Text = ""
		panelBadge.Visible = false
		panelBadge.Parent = badgeGui
		local badgeCorner = Instance.new("UICorner"); badgeCorner.CornerRadius = UDim.new(0, 19); badgeCorner.Parent = panelBadge
		local badgeStroke = Instance.new("UIStroke"); badgeStroke.Thickness = 2; badgeStroke.Color = B_TEXT; badgeStroke.Transparency = 1; badgeStroke.Parent = panelBadge
		local strokeGradient = Instance.new("UIGradient"); strokeGradient.Color = bBands(B_ACCENT, B_LIGHT); strokeGradient.Parent = badgeStroke
		local badgeScale = Instance.new("UIScale"); badgeScale.Scale = 0.6; badgeScale.Parent = panelBadge
		local badgeDot = Instance.new("Frame")
		badgeDot.Position = UDim2.fromOffset(15, 14)
		badgeDot.Size = UDim2.fromOffset(10, 10)
		badgeDot.BackgroundColor3 = B_ACCENT
		badgeDot.BackgroundTransparency = 1
		badgeDot.BorderSizePixel = 0
		badgeDot.Parent = panelBadge
		local dotCorner = Instance.new("UICorner"); dotCorner.CornerRadius = UDim.new(1, 0); dotCorner.Parent = badgeDot
		local badgeLabel = Instance.new("TextLabel")
		badgeLabel.BackgroundTransparency = 1
		badgeLabel.Position = UDim2.fromOffset(32, 0)
		badgeLabel.Size = UDim2.new(1, -44, 1, 0)
		badgeLabel.Font = Enum.Font.GothamBold
		badgeLabel.TextSize = 15
		badgeLabel.TextColor3 = B_TEXT
		badgeLabel.TextTransparency = 1
		badgeLabel.TextXAlignment = Enum.TextXAlignment.Left
		badgeLabel.Text = "Panel"
		badgeLabel.Parent = panelBadge
		local labelGradient = Instance.new("UIGradient"); labelGradient.Color = bBands(B_ACCENT, B_LIGHT); labelGradient.Parent = badgeLabel

		local badgeShown = false
		local dotScale = Instance.new("UIScale"); dotScale.Parent = badgeDot
		local dotPulse
		local showBadge = CTN_NO_VIRTUALIZE(function(on)
			if badgeShown == on then return end
			badgeShown = on
			if dotPulse then pcall(function() dotPulse:Cancel() end); dotPulse = nil end
			dotScale.Scale = 1
			if on then
				if not LinkhiveLib.NoAnim then
					dotPulse = TweenService:Create(dotScale, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.4 })
					dotPulse:Play()
				end
				panelBadge.Visible = true
				bTween(badgeScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
				bTween(panelBadge, 0.25, { BackgroundTransparency = 0.08 })
				bTween(badgeStroke, 0.25, { Transparency = 0 })
				bTween(badgeDot, 0.25, { BackgroundTransparency = 0 })
				bTween(badgeLabel, 0.25, { TextTransparency = 0 })
			else
				bTween(badgeScale, 0.2, { Scale = 0.7 })
				bTween(panelBadge, 0.2, { BackgroundTransparency = 1 })
				bTween(badgeStroke, 0.2, { Transparency = 1 })
				bTween(badgeDot, 0.2, { BackgroundTransparency = 1 })
				bTween(badgeLabel, 0.2, { TextTransparency = 1 })
				task.spawn(function()
					task.wait(0.24)
					if not badgeShown then panelBadge.Visible = false end
				end)
			end
		end)
		panelBadge.MouseEnter:Connect(function() if badgeShown then bTween(badgeScale, 0.15, { Scale = 1.07 }) end end)
		panelBadge.MouseLeave:Connect(function() if badgeShown then bTween(badgeScale, 0.15, { Scale = 1 }) end end)
		panelBadge.MouseButton1Down:Connect(function() bTween(badgeScale, 0.07, { Scale = 0.93 }) end)
		panelBadge.MouseButton1Up:Connect(function() if badgeShown then bTween(badgeScale, 0.18, { Scale = 1.07 }, Enum.EasingStyle.Back) end end)

		local panelFrame
		local searchTries = 0
		local lastSearch = 0
		local findPanelFrame = CTN_NO_VIRTUALIZE(function()
			if panelFrame and panelFrame.Parent then return panelFrame end
			panelFrame = nil
			if searchTries >= 25 or os.clock() - lastSearch < 2 then return nil end
			lastSearch = os.clock()
			searchTries += 1
			local roots = {}
			pcall(function() if typeof(gethui) == "function" then roots[#roots + 1] = gethui() end end)
			pcall(function() roots[#roots + 1] = game:GetService("CoreGui") end)
			pcall(function() roots[#roots + 1] = localPlayer:FindFirstChild("PlayerGui") end)
			for _, root in ipairs(roots) do
				local ok, found = pcall(function() return root:FindFirstChild("LinkhiveSteal", true) end)
				if ok and found and found:IsA("GuiObject") then
					panelFrame = found
					return found
				end
			end
			return nil
		end)
		local lastChange = os.clock()
		local closedPolls = 0
		task.spawn(function()
			task.wait(1)
			local handle = saeApi.StealPanelToggle
			if handle and handle.Subscribe then
				pcall(function() handle:Subscribe(function() lastChange = os.clock() end) end)
			end
		end)
		local remotePanelClosed = CTN_NO_VIRTUALIZE(function()
			local frame = findPanelFrame()
			if not frame then return false end
			local screen = frame:FindFirstAncestorWhichIsA("ScreenGui")
			local closed = (screen ~= nil and screen.Enabled == false) or frame.Visible == false
			if not closed or os.clock() - lastChange < 3 then
				closedPolls = 0
				return false
			end
			closedPolls += 1
			return closedPolls >= 2
		end)
		local panelIsClosed = CTN_NO_VIRTUALIZE(function()
			local handle = saeApi.StealPanelToggle
			if handle == nil or not handle.Get then return false end
			if handle.Get() == false then return true end
			if remotePanelClosed() then
				pcall(handle.Set, handle, false, false)
				return true
			end
			return false
		end)
		panelBadge.MouseButton1Click:Connect(function()
			lastChange = os.clock()
			local handle = saeApi.StealPanelToggle
			if handle and handle.Set and handle.Get() == false then
				pcall(handle.Set, handle, true)
			elseif saeApi.OpenStealPanel then
				pcall(saeApi.OpenStealPanel, true)
			end
		end)

		local badgeAlive = true
		task.spawn(function()
			while badgeAlive do
				if badgeShown then
					local rot = (os.clock() * 72) % 360
					strokeGradient.Rotation = 45 + rot
					labelGradient.Rotation = rot
				end
				task.wait(badgeShown and 0.05 or 0.5)
			end
		end)
		task.spawn(function()
			while badgeAlive do
				pcall(function() showBadge(panelIsClosed()) end)
				task.wait(0.4)
			end
		end)
		addCleanup(function()
			badgeAlive = false
			pcall(function() badgeGui:Destroy() end)
			badgeGenv.LinkhivePanelBadge = nil
		end)
	end
	do
		local Stats = game:GetService("Stats")
		local overlayBaseWidth = 132
		local overlayScaleFactor = 0.085
		local overlayRefreshInterval = 0.2
		local pingSmoothing = 8
		local overlayPositionState = linkhiveWindow:CreateState({ Name = "FPS and Ping Position", Default = {} })

		local getOverlayPosition = CTN_JIT(function()
			local savedPosition = overlayPositionState:Get()
			if type(savedPosition) == "table" and type(savedPosition.XOffset) == "number" and type(savedPosition.YOffset) == "number" then
				return UDim2.new(tonumber(savedPosition.XScale) or 0, savedPosition.XOffset, tonumber(savedPosition.YScale) or 0, savedPosition.YOffset)
			end
			return UDim2.new(0, 16, 0, 16)
		end)

		local saveOverlayPosition = CTN_JIT(function(overlayPosition)
			overlayPositionState:Set({ XScale = overlayPosition.X.Scale, XOffset = overlayPosition.X.Offset, YScale = overlayPosition.Y.Scale, YOffset = overlayPosition.Y.Offset })
		end)

		local color4 = Color3.fromRGB(53, 217, 139)
		local color5 = Color3.fromRGB(255, 176, 32)
		local color6 = Color3.fromRGB(255, 93, 104)
		local color7 = Color3.fromRGB(167, 180, 198)
		local flag5 = false
		local overlayConnections = {}
		local screenGui = nil
		local frame = nil
		local uiScale = nil
		local fpsLabel = nil
		local pingLabel = nil
		local userSizeScale = 1
		local smoothedFps = 0
		local nextFpsUpdate = 0
		local lastFpsText = nil
		local lastPingText = nil
		local font = nil

		pcall(function()
			font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.ExtraBold, Enum.FontStyle.Normal)
		end)

		local fpsColor = CTN_NO_VIRTUALIZE(function(fpsValue)
			if fpsValue >= 100 then
				return color4
			end

			if fpsValue >= 50 then
				return color5
			end
			return color6
		end)

		local pingColor = CTN_NO_VIRTUALIZE(function(pingValue)
			if pingValue <= 90 then
				return color4
			end

			if pingValue <= 180 then
				return color5
			end
			return color6
		end)

		local updateOverlayScale = CTN_JIT(function()
			if not uiScale then
				return
			end
			local currentCamera = workspace.CurrentCamera
			local viewportSize = currentCamera and currentCamera.ViewportSize or Vector2.new(1280, 720)

			if viewportSize.X < 1 then
				viewportSize = Vector2.new(1280, 720)
			end

			uiScale.Scale = math.clamp(viewportSize.X * overlayScaleFactor / overlayBaseWidth, 0.7, 1.4) * userSizeScale
		end)

		local destroyOverlay = CTN_JIT(function()
			for _, overlayConnection in ipairs(overlayConnections) do
				pcall(function()
					overlayConnection:Disconnect()
				end)
			end

			table.clear(overlayConnections)

			if screenGui then
				pcall(function()
					screenGui:Destroy()
				end)
			end

			screenGui = nil
			frame = nil
			uiScale = nil
			fpsLabel = nil
			pingLabel = nil
			lastFpsText = nil
			lastPingText = nil
			smoothedFps = 0
		end)

		local createTextLabel = CTN_JIT(function(parent, labelXOffset, labelWidth, textColor3)
			local textLabel = Instance.new("TextLabel")
			textLabel.Name = generateRandomId()
			textLabel.BackgroundTransparency = 1
			textLabel.Position = UDim2.fromOffset(labelXOffset, 9)
			textLabel.Size = UDim2.fromOffset(labelWidth, 16)
			textLabel.Text = ""
			textLabel.TextColor3 = textColor3
			textLabel.TextScaled = true
			textLabel.TextXAlignment = Enum.TextXAlignment.Left

			if font then
				textLabel.FontFace = font
			else
				textLabel.Font = Enum.Font.GothamBold
			end

			textLabel.Parent = parent
			return textLabel
		end)

		local createOverlay = CTN_JIT(function()
			destroyOverlay()
			screenGui = Instance.new("ScreenGui")
			screenGui.Name = generateRandomId()
			screenGui.Archivable = false
			screenGui.DisplayOrder = 58
			screenGui.IgnoreGuiInset = true
			screenGui.ResetOnSpawn = false
			screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			frame = Instance.new("Frame")
			frame.Name = generateRandomId()
			frame.Active = true
			frame.BackgroundColor3 = Color3.fromRGB(9, 14, 22)
			frame.BackgroundTransparency = 0.12
			frame.BorderSizePixel = 0
			frame.Position = getOverlayPosition()
			frame.Size = UDim2.fromOffset(132, 34)
			frame.Parent = screenGui
			local uiCorner = Instance.new("UICorner")
			uiCorner.Name = generateRandomId()
			uiCorner.CornerRadius = UDim.new(0, 12)
			uiCorner.Parent = frame
			local uiStroke = Instance.new("UIStroke")
			uiStroke.Name = generateRandomId()
			uiStroke.Color = Color3.fromRGB(232, 190, 23)
			uiStroke.Thickness = 1
			uiStroke.Transparency = 0.45
			uiStroke.Parent = frame
			uiScale = Instance.new("UIScale")
			uiScale.Name = generateRandomId()
			uiScale.Parent = frame
			updateOverlayScale()
			fpsLabel = createTextLabel(frame, 12, 34, color4)
			createTextLabel(frame, 48, 22, color7).Text = "FPS"
			local frame2 = Instance.new("Frame")
			frame2.Name = generateRandomId()
			frame2.AnchorPoint = Vector2.new(0.5, 0.5)
			frame2.BackgroundColor3 = Color3.fromRGB(32, 43, 58)
			frame2.BackgroundTransparency = 0
			frame2.BorderSizePixel = 0
			frame2.Position = UDim2.new(0, 74, 0.5, 0)
			frame2.Size = UDim2.fromOffset(1, 14)
			frame2.Parent = frame
			pingLabel = createTextLabel(frame, 82, 30, color4)
			createTextLabel(frame, 113, 14, color7).Text = "ms"
			screenGui.Parent = uiParent
			local currentCamera = workspace.CurrentCamera

			if currentCamera then
				overlayConnections[#overlayConnections + 1] = currentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateOverlayScale)
			end

			local flag6 = false
			local activeTouch = nil
			local vector2 = Vector2.zero
			local position = nil

			overlayConnections[#overlayConnections + 1] = frame.InputBegan:Connect(function(input)
				if flag6 or input.UserInputState ~= Enum.UserInputState.Begin then
					return
				end
				local flag7 = input.UserInputType == Enum.UserInputType.Touch
				if not (input.UserInputType == Enum.UserInputType.MouseButton1) and not flag7 then
					return
				end
				flag6 = true
				activeTouch = flag7 and input or nil
				vector2 = Vector2.new(input.Position.X, input.Position.Y)
				position = frame.Position
			end)

			overlayConnections[#overlayConnections + 1] = UserInputService.InputChanged:Connect(function(input)
				if not flag6 or not frame or not position then
					return
				end

				if not (activeTouch and input == activeTouch or not activeTouch and input.UserInputType == Enum.UserInputType.MouseMovement) then
					return
				end
				local dragDelta = Vector2.new(input.Position.X, input.Position.Y) - vector2
				frame.Position = UDim2.new(position.X.Scale, position.X.Offset + dragDelta.X, position.Y.Scale, position.Y.Offset + dragDelta.Y)
			end)

			overlayConnections[#overlayConnections + 1] = UserInputService.InputEnded:Connect(function(input)
				if not flag6 then
					return
				end

				if activeTouch and input == activeTouch or not activeTouch and input.UserInputType == Enum.UserInputType.MouseButton1 then
					flag6 = false
					activeTouch = nil
					position = nil

					if frame then
						saveOverlayPosition(frame.Position)
					end
				end
			end)

			local lastFpsColor, lastPingColor
			local function easeColor(label, color)
				if LinkhiveLib.NoAnim then
					label.TextColor3 = color
				else
					TweenService:Create(label, TweenInfo.new(0.3), { TextColor3 = color }):Play()
				end
			end
			local updateFpsOverlay = function(deltaTime)
				if not flag5 or not fpsLabel then
					return
				end
				local frameTime = math.clamp(deltaTime, 0.001, 1)
				local instantFps = 1 / frameTime

				if smoothedFps <= 0 then
					smoothedFps = instantFps
				else
					smoothedFps += (instantFps - smoothedFps) * (1 - math.exp(-frameTime * pingSmoothing))
				end

				local now = os.clock()
				if now < nextFpsUpdate then
					return
				end
				nextFpsUpdate = now + overlayRefreshInterval
				local displayFps = math.floor(smoothedFps + 0.5)
				local text = tostring(displayFps)

				if text ~= lastFpsText then
					lastFpsText = text
					fpsLabel.Text = text
					local c = fpsColor(displayFps)
					if c ~= lastFpsColor then
						lastFpsColor = c
						easeColor(fpsLabel, c)
					end
				end

				local rawPing = 0

				pcall(function()
					rawPing = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
				end)

				local displayPing = math.floor(rawPing + 0.5)
				local text2 = tostring(displayPing)

				if text2 ~= lastPingText then
					lastPingText = text2
					pingLabel.Text = text2
					local c = pingColor(displayPing)
					if c ~= lastPingColor then
						lastPingColor = c
						easeColor(pingLabel, c)
					end
				end
			end

			overlayConnections[#overlayConnections + 1] = RunService.RenderStepped:Connect(updateFpsOverlay)
		end)

		performanceSection:CreateSlider({
			Name = "FPS and Ping Size",
			Min = 60,
			Max = 160,
			Default = 100,
			AllowDecimals = false,
			Increment = 1,
			Unit = "%",
			SubOf = performanceSection:CreateToggle({
				Name = "FPS and Ping",
				Default = false,
				Callback = function(fpsPingToggleState)
					flag5 = fpsPingToggleState == true

					if flag5 then
						createOverlay()
					else
						destroyOverlay()
					end
				end,
			}),
			Callback = function(sizePercent)
				userSizeScale = math.clamp((tonumber(sizePercent) or 100) / 100, 0.6, 1.6)
				updateOverlayScale()
			end,
		})

		performanceSection:CreateSlider({
			Name = "Set FPS Cap",
			Min = 0,
			Max = 240,
			Default = 60,
			AllowDecimals = false,
			Increment = 5,
			Callback = function(cap)
				saeApi.UserFpsCap = tonumber(cap) or 60
				if typeof(setfpscap) == "function" and not (saeApi.CarryCap and saeApi.CarryCap.Active) and not saeApi.FpsDipOn then
					pcall(setfpscap, tonumber(cap) or 60)
				end
			end,
		})

		saeApi.StealTuningSection:CreateToggle({
			Name = "FPS Dip on Instant TP trips",
			Default = true,
			Callback = function(on)
				saeApi.SafeCarry.TpFpsCap = on == true
			end,
		})
		saeApi.StealTuningSection:CreateSlider({
			Name = "FPS Dip High",
			Min = 30,
			Max = 240,
			Default = 50,
			AllowDecimals = false,
			Increment = 5,
			Callback = function(v)
				saeApi.SafeCarry.DipHigh = tonumber(v) or 50
			end,
		})
		saeApi.StealTuningSection:CreateSlider({
			Name = "FPS Dip Low",
			Min = 5,
			Max = 120,
			Default = 40,
			AllowDecimals = false,
			Increment = 5,
			Callback = function(v)
				saeApi.SafeCarry.DipLow = tonumber(v) or 40
			end,
		})

		addCleanup(destroyOverlay)
	end

	do
		local utilitySection = miscTab:CreateSection({ Name = "Utility", Expanded = true })
		local antiAfkState = { Enabled = true, Alive = true, Silenced = {} }

		local getIdledConnections = CTN_JIT(function()
			if type(getconnections) ~= "function" then
				return {}
			end
			local ok, result = pcall(getconnections, localPlayer.Idled)
			return ok and type(result) == "table" and result or {}
		end)

		local silenceIdled = CTN_JIT(function()
			for _, idledConnection in ipairs(getIdledConnections()) do
				if pcall(function()
					idledConnection:Disable()
				end) then
					antiAfkState.Silenced[#antiAfkState.Silenced + 1] = idledConnection
				end
			end
		end)

		local restoreIdled = CTN_JIT(function()
			local silenced = antiAfkState.Silenced

			if #silenced == 0 then
				silenced = getIdledConnections()
			end

			for _, silencedConnection in ipairs(silenced) do
				pcall(function()
					silencedConnection:Enable()
				end)
			end

			table.clear(antiAfkState.Silenced)
		end)

		local obj = setmetatable({}, { __index = function()
			return function()
			end
		end })

		local patchedUpvalues = {}

		local findAntiAfkClosures = CTN_NO_VIRTUALIZE(function()
			local antiAfkRecords = {}
			if type(getgc) ~= "function" or type(debug) ~= "table" or type(debug.getupvalues) ~= "function" then
				return antiAfkRecords
			end
			local ok, result = pcall(getgc, false)
			if not ok or type(result) ~= "table" then
				return antiAfkRecords
			end

			for gcIndex, antiAfkFunction in ipairs(result) do
				if gcIndex % 1500 == 0 then task.wait() end
				if type(antiAfkFunction) == "function" and islclosure(antiAfkFunction) then
					local ok2, result2 = pcall(debug.info, antiAfkFunction, "s")

					if ok2 and type(result2) == "string" and string.find(result2, "AntiAFK", 1, true) then
						local ok3, result3 = pcall(debug.getupvalues, antiAfkFunction)

						if ok3 and type(result3) == "table" then
							for k, antiAfkUpvalue in pairs(result3) do
								if typeof(antiAfkUpvalue) == "Instance" and antiAfkUpvalue.ClassName == "TeleportService" then
									antiAfkRecords[#antiAfkRecords + 1] = { Fn = antiAfkFunction, Index = k, Original = antiAfkUpvalue }
								end
							end
						end
					end
				end
			end

			return antiAfkRecords
		end)

		local function patchTeleportUpvalues()
			for _, antiAfkRecord in ipairs(findAntiAfkClosures()) do
				local ok, result = pcall(debug.getupvalue, antiAfkRecord.Fn, antiAfkRecord.Index)

				if ok and typeof(result) == "Instance" then
					if pcall(debug.setupvalue, antiAfkRecord.Fn, antiAfkRecord.Index, obj) then
						patchedUpvalues[#patchedUpvalues + 1] = antiAfkRecord
					end
				end
			end
		end

		local function restoreTeleportUpvalues()
			for _, patchedRecord in ipairs(patchedUpvalues) do
				pcall(debug.setupvalue, patchedRecord.Fn, patchedRecord.Index, patchedRecord.Original)
			end

			table.clear(patchedUpvalues)
		end

		local function applyAntiAfk()
			silenceIdled()

			if #patchedUpvalues == 0 and os.clock() - (antiAfkState.ScanAt or -1e9) > 600 then
				antiAfkState.ScanAt = os.clock()
				patchTeleportUpvalues()
			end
		end

		local connection = localPlayer.CharacterAdded:Connect(function()
			task.delay(1, function()
				if antiAfkState.Alive and antiAfkState.Enabled then
					table.clear(antiAfkState.Silenced)
					pcall(applyAntiAfk)
				end
			end)
		end)

		addCleanup(function()
			pcall(function()
				connection:Disconnect()
			end)
		end)

		addCleanup(function()
			antiAfkState.Alive = false
			restoreIdled()
			restoreTeleportUpvalues()
		end)

		task.spawn(function()
			while antiAfkState.Alive do
				if antiAfkState.Enabled then
					applyAntiAfk()
				end

				task.wait(600)
			end
		end)

		utilitySection:CreateToggle({
			Name = "Anti AFK",
			Default = true,
			Callback = function(antiAfkToggleState)
				antiAfkState.Enabled = antiAfkToggleState ~= false

				if antiAfkState.Enabled then
					applyAntiAfk()
				else
					restoreIdled()
					restoreTeleportUpvalues()
				end
			end,
		})
	end

	TweenService = game:GetService("TweenService")
	GuiService = game:GetService("GuiService")
	StarterGui = game:GetService("StarterGui")
	antiGuard = saeApi.AntiGuard

	antiGuardTheme = {
		Target = "line",
		LineOffset = 8,
		Height = 45,
		OffsetX = -90,
		OffsetZ = -35,
		Jitter = 0,
		Point = false,
		Disguise = true,
		Limp = true,
		Facing = "Zero",
		Freeze = false,
		StartAt = 0,
		Steps = {
			{ At = 0.1, To = "home" },
			{ At = 0.33, To = "home" },
			{ At = 0.56, To = "home" },
			{ At = 0.75, To = "start" },
		},
		ReleaseAt = 0.8,
		WeldScanGap = 0.03,
		BusyLimit = 2.5,
	}

	local buildAntiGuardProfile = CTN_JIT(function(stepCount, startAt, stepGap, startStepAt, releaseAt, busyLimit)
		local stepList = {}

		for i = 1, stepCount do
			stepList[#stepList + 1] = { At = startAt + stepGap * (i - 1), To = "home" }
		end

		stepList[#stepList + 1] = { At = startStepAt, To = "start" }

		return {
			Target = "home",
			LineOffset = 8,
			Height = 0,
			OffsetX = 0,
			OffsetZ = 0,
			Jitter = 0,
			Point = false,
			Disguise = true,
			Limp = false,
			Facing = "Zero",
			Freeze = true,
			StartAt = 0,
			StartRandom = 0,
			HopRandom = 0.085,
			HoldRandom = 0.395,
			Steps = stepList,
			ReleaseAt = releaseAt,
			WeldScanGap = 0.03,
			BusyLimit = busyLimit,
		}
	end)

	LinkhiveAntiGuard = { LightDark = antiGuardTheme, Default = buildAntiGuardProfile(25, 0, 0.05, 1.27, 1.52, 2.5) }
end

pcall(function()
	getgenv().LinkhiveAntiGuard = LinkhiveAntiGuard
end)

local colorPalette

colorPalette = {
	Card = Color3.fromRGB(255, 199, 0),
	CardTop = Color3.fromRGB(255, 216, 80),
	Stroke = Color3.fromRGB(199, 148, 0),
	Text = Color3.fromRGB(43, 31, 0),
	AccentA = Color3.fromRGB(92, 66, 0),
	AccentB = Color3.fromRGB(58, 42, 0),
	Good = Color3.fromRGB(30, 122, 60),
	Work = Color3.fromRGB(92, 66, 0),
	Bad = Color3.fromRGB(179, 38, 30),
	Off = Color3.fromRGB(242, 185, 0),
}

local worldPartPaths

worldPartPaths = {
	{ Path = { "GearGiver_Slap", "Podium" }, Offset = Vector3.new(-16.415, 21.072, -6.106) },
	{
		Path = { "World", "Machines", "RiftMachine", "Rift", "Meshes/VoidPortal_Cube.003" },
		Offset = Vector3.new(-26.776, 1.75, 18.665),
	},
	{
		Path = { "__OBJECTS", "Machines", "RiftMachine", "Rift", "Meshes/VoidPortal_Cube.003" },
		Offset = Vector3.new(-26.776, 1.75, 18.665),
	},
}

local panelHeight = 52
local flag4 = true
local guardConnections = {}
local carryState

carryState = {
	AreaId = nil,
	SignalCarrying = false,
	WeldCarrying = false,
	Carrying = false,
	Active = false,
	Disguise = nil,
	FlashRequest = nil,
	FlashUntil = 0,
}

local randomName

randomName = CTN_NO_VIRTUALIZE(function()
	local nameChars = {}

	for i = 1, math.random(10, 16) do
		nameChars[i] = string.char(math.random(97, 122))
	end

	return table.concat(nameChars)
end)

local hui = nil

pcall(function()
	hui = gethui()
end)

hui = hui or CoreGui
local antiGuardUiCtx = {
	randomName = randomName,
	hui = hui,
	colorPalette = colorPalette,
	antiGuard = antiGuard,
	guardConnections = guardConnections,
	panelHeight = panelHeight,
	carryState = carryState,
	LinkhiveLib = LinkhiveLib,
	localPlayer = localPlayer,
	isGuardArmed = function()
		return flag4
	end,
	services = {
		RunService = RunService,
		TweenService = TweenService,
		GuiService = GuiService,
		StarterGui = StarterGui,
		CoreGui = CoreGui,
		UserInputService = UserInputService,
	},
}

local AntiGuardUI = lib.LoadUI("AntiGuard", antiGuardUiCtx) or {}
lib.AntiGuardUI = AntiGuardUI

local setFlashRequest = AntiGuardUI.SetFlash or function() end
local ScreenGui = AntiGuardUI.ScreenGui or Instance.new("ScreenGui")
pcall(function() ScreenGui.DisplayOrder = 100 end)
local findCarriedModel

findCarriedModel = CTN_NO_VIRTUALIZE(function()
	local rootPart = saeApi.Root()
	if not rootPart then
		return nil
	end

	local rootPosition = rootPart.Position
	for _, child in ipairs(workspace:GetChildren()) do
		local hitbox = child:IsA("Model") and child:FindFirstChild("Hitbox") or nil
		if hitbox and not (hitbox:IsA("BasePart") and (hitbox.Position - rootPosition).Magnitude > 120) then
			for _, descendant in ipairs(child:GetDescendants()) do
				if descendant:IsA("JointInstance") or descendant:IsA("WeldConstraint") or descendant:IsA("RigidConstraint") then
					local ok, result, result2 = pcall(function()
						return descendant.Part0, descendant.Part1
					end)

					if ok and (result == rootPart or result2 == rootPart) then
						return child
					end
				end
			end
		end
	end

	return nil
end)

local disguiseHooks = {}

do
	local cloneModel = CTN_NO_VIRTUALIZE(function(modelToClone, parent)
		local archivableMap = {}

		for _, descendant in ipairs(modelToClone:GetDescendants()) do
			archivableMap[descendant] = descendant.Archivable

			pcall(function()
				descendant.Archivable = true
			end)
		end

		local archivable = modelToClone.Archivable
		modelToClone.Archivable = true

		local ok, result = pcall(function()
			return modelToClone:Clone()
		end)

		modelToClone.Archivable = archivable

		for k, archivableValue in pairs(archivableMap) do
			pcall(function()
				k.Archivable = archivableValue
			end)
		end

		if not ok or not result then
			return nil
		end
		result.Name = randomName()

		for _, descendant in ipairs(result:GetDescendants()) do
			if descendant:IsA("LuaSourceContainer") or descendant:IsA("Sound") or descendant:IsA("ForceField") or descendant:IsA("JointInstance") or descendant:IsA("Constraint") or descendant:IsA("WeldConstraint") or descendant:IsA("BodyMover") or descendant:IsA("ProximityPrompt") or descendant:IsA("BillboardGui") then
				pcall(function()
					descendant:Destroy()
				end)
			elseif descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanQuery = false
				descendant.CanTouch = false
			elseif descendant:IsA("Humanoid") then
				descendant.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				descendant.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			end
		end

		result.Parent = parent
		return result
	end)

	local semiLookCFrame = CTN_NO_VIRTUALIZE(function(look)
		return CFrame.new(look.Focus) * CFrame.fromEulerAnglesYXZ(look.Pitch, look.Yaw, 0) * CFrame.new(0, 0, look.Dist)
	end)

	local applyDisguise = CTN_NO_VIRTUALIZE(function(disguiseCharacter, disguiseOffset, force, cameraCFrame)
		local currentCamera = workspace.CurrentCamera
		if not disguiseCharacter or not currentCamera or carryState.Disguise or not (force or saeApi.SafeCarry.Teleport) then
			return
		end
		disguiseOffset = disguiseOffset or Vector3.zero
		local disguise = { Camera = currentCamera, CameraType = currentCamera.CameraType, CameraCFrame = cameraCFrame or currentCamera.CFrame, Copies = {}, Hidden = {} }
		carryState.Disguise = disguise
		task.delay(force and 120 or 14, function()
			if carryState.Disguise == disguise then
				disguiseHooks.release()
			end
		end)
		local disguiseModels = { disguiseCharacter }
		local ok, result = pcall(findCarriedModel)

		if ok and result then
			disguiseModels[#disguiseModels + 1] = result
		end

		for _, disguiseModel in ipairs(disguiseModels) do
			for _, descendant in ipairs(disguiseModel:GetDescendants()) do
				if descendant:IsA("BasePart") or descendant:IsA("Decal") or descendant:IsA("Texture") then
					disguise.Hidden[#disguise.Hidden + 1] = descendant
				end
			end
		end

		local hiddenSet = {}
		for _, hiddenEntry in ipairs(disguise.Hidden) do
			hiddenSet[hiddenEntry] = true
		end
		local lastScan = os.clock()

		local extraSet = {}
		disguise.Extras = {}
		local function scanExtras()
			if not force then
				return
			end
			for _, descendant in ipairs(disguiseCharacter:GetDescendants()) do
				if not extraSet[descendant] and (descendant:IsA("BillboardGui") or descendant:IsA("SurfaceGui") or descendant:IsA("ParticleEmitter") or descendant:IsA("Trail") or descendant:IsA("Beam")
					or descendant:IsA("Highlight") or descendant:IsA("Fire") or descendant:IsA("Smoke") or descendant:IsA("Sparkles") or descendant:IsA("Light")) then
					extraSet[descendant] = true
					local okEnabled, enabledValue = pcall(function()
						return descendant.Enabled
					end)
					disguise.Extras[#disguise.Extras + 1] = { Inst = descendant, Prev = okEnabled and enabledValue or false }
				end
			end
		end
		pcall(scanExtras)

		local function disguiseTick()
			if os.clock() - lastScan > 0.25 then
				lastScan = os.clock()
				if disguise.Semi then
					disguiseHooks.semiHide(true)
				end
				pcall(function()
					for _, descendant in ipairs(disguiseCharacter:GetDescendants()) do
						if not hiddenSet[descendant] and (descendant:IsA("BasePart") or descendant:IsA("Decal") or descendant:IsA("Texture")) then
							hiddenSet[descendant] = true
							disguise.Hidden[#disguise.Hidden + 1] = descendant
						end
					end
					for _, copy in ipairs(disguise.Copies) do
						if disguise.Follow then
							if copy.Parent ~= nil then
								copy.Parent = nil
							end
						elseif copy.Parent ~= currentCamera then
							copy.Parent = currentCamera
						end
					end
					scanExtras()
				end)
			end
			for _, hiddenPart in ipairs(disguise.Hidden) do
				pcall(function()
					hiddenPart.LocalTransparencyModifier = disguise.Follow and 0 or 1
				end)
			end
			for _, extra in ipairs(disguise.Extras) do
				pcall(function()
					if extra.Inst.Enabled then
						extra.Inst.Enabled = false
					end
				end)
			end

			pcall(function()
				local liveCamera = workspace.CurrentCamera
				if liveCamera and liveCamera ~= currentCamera then
					currentCamera = liveCamera
					disguise.Camera = liveCamera
				end
				if disguise.Follow then
					local followHumanoid = disguiseCharacter:FindFirstChildOfClass("Humanoid")
					if followHumanoid and currentCamera.CameraSubject ~= followHumanoid then
						currentCamera.CameraSubject = followHumanoid
					end
					if currentCamera.CameraType ~= Enum.CameraType.Custom then
						currentCamera.CameraType = Enum.CameraType.Custom
					end
				else
					if currentCamera.CameraType ~= Enum.CameraType.Scriptable then
						currentCamera.CameraType = Enum.CameraType.Scriptable
					end

					currentCamera.CFrame = disguise.Look and semiLookCFrame(disguise.Look) or disguise.CameraCFrame
				end
			end)
		end

		disguiseTick()
		disguise.BindName = randomName()

		if not pcall(function()
			RunService:BindToRenderStep(disguise.BindName, Enum.RenderPriority.Last.Value + 1, disguiseTick)
		end) then
			disguise.BindName = nil
			disguise.Link = RunService.RenderStepped:Connect(disguiseTick)
		end

		disguise.Beat = RunService.Heartbeat:Connect(disguiseTick)

		for _, copiedModel in ipairs(disguiseModels) do
			local ok2, result2 = pcall(cloneModel, copiedModel, currentCamera)

			if ok2 and result2 then
				if disguiseOffset.Magnitude > 0.01 then
					for _, descendant in ipairs(result2:GetDescendants()) do
						if descendant:IsA("BasePart") then
							pcall(function()
								descendant.CFrame = descendant.CFrame + disguiseOffset
							end)
						end
					end
				end

				disguise.Copies[#disguise.Copies + 1] = result2
			end
		end
	end)

	local semiPromptSaved = nil
	disguiseHooks.semiHide = CTN_NO_VIRTUALIZE(function(hide)
		pcall(function()
			local service = game:GetService("ProximityPromptService")
			if hide then
				semiPromptSaved = semiPromptSaved or { guis = {}, max = nil }
				if semiPromptSaved.max == nil then
					local okMax, current = pcall(function()
						return service.MaxPromptsVisible
					end)
					if okMax then
						semiPromptSaved.max = current
					end
				end
				pcall(function()
					service.MaxPromptsVisible = 0
				end)
				local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
				if playerGui then
					for _, promptGui in ipairs(playerGui:GetChildren()) do
						local guiName = string.lower(promptGui.Name)
						if promptGui:IsA("ScreenGui") and promptGui.Enabled and not string.find(guiName, "linkhive", 1, true)
							and (string.find(guiName, "prompt", 1, true) or string.find(guiName, "interact", 1, true)) then
							promptGui.Enabled = false
							semiPromptSaved.guis[#semiPromptSaved.guis + 1] = promptGui
						end
					end
				end
			elseif semiPromptSaved then
				local saved = semiPromptSaved
				semiPromptSaved = nil
				for _, promptGui in ipairs(saved.guis) do
					pcall(function()
						promptGui.Enabled = true
					end)
				end
				if saved.max ~= nil then
					pcall(function()
						service.MaxPromptsVisible = saved.max
					end)
				end
			end
		end)
	end)

	local semiSinkName = nil
	local semiTouchSaved = nil
	local semiSink = CTN_NO_VIRTUALIZE(function(on)
		pcall(function()
			local cas = game:GetService("ContextActionService")
			if on then
				if semiSinkName then
					return
				end
				semiSinkName = "LHFreeze" .. tostring(math.random(100000, 999999))
				cas:BindActionAtPriority(semiSinkName, function()
					return Enum.ContextActionResult.Sink
				end, false, 3000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down,
					Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Space, Enum.KeyCode.Thumbstick1, Enum.KeyCode.ButtonA)
			elseif semiSinkName then
				local name = semiSinkName
				semiSinkName = nil
				cas:UnbindAction(name)
			end
		end)
		pcall(function()
			local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
			local touch = playerGui and playerGui:FindFirstChild("TouchGui")
			if on then
				if touch and touch:IsA("ScreenGui") and not semiTouchSaved then
					semiTouchSaved = { Gui = touch, Enabled = touch.Enabled }
					touch.Enabled = false
				end
			elseif semiTouchSaved then
				local saved = semiTouchSaved
				semiTouchSaved = nil
				saved.Gui.Enabled = saved.Enabled
			end
		end)
	end)

	local semiControls = CTN_NO_VIRTUALIZE(function(on)
		disguiseHooks.semiHide(not on)
		semiSink(not on)
		pcall(function()
			local scripts = localPlayer:FindFirstChild("PlayerScripts")
			local module = scripts and scripts:FindFirstChild("PlayerModule")
			if module then
				local controls = require(module):GetControls()
				if on then
					controls:Enable()
				else
					controls:Disable()
				end
			end
		end)
	end)

	LinkhiveLib.ReleaseCamera = function()
		disguiseHooks.release()
	end

	LinkhiveLib.ReleaseBackHome = function(home)
		local frozen = carryState.Disguise
		if not frozen then
			return
		end
		if typeof(home) ~= "Vector3" then
			disguiseHooks.release()
			return
		end
		task.spawn(CTN_NO_VIRTUALIZE(function()
			local started = os.clock()
			while os.clock() - started < 7 and carryState.Disguise == frozen do
				local root = saeApi.Root()
				if not root or root.Position.Y < 5000 then
					break
				end
				RunService.Heartbeat:Wait()
			end
			for _ = 1, 10 do
				if carryState.Disguise ~= frozen then
					return
				end
				local root = saeApi.Root()
				if root then
					pcall(function()
						root.CFrame = CFrame.new(home) * root.CFrame.Rotation
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
					end)
				end
				RunService.Heartbeat:Wait()
			end
			if carryState.Disguise == frozen then
				disguiseHooks.release()
			end
		end))
	end

	local semiLookStart = CTN_NO_VIRTUALIZE(function(disguise, character, offset, cameraCFrame)
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not cameraCFrame then
			return
		end
		local focus = root.Position + (offset or Vector3.zero)
		local pitch, yaw = cameraCFrame:ToEulerAnglesYXZ()
		local look = { Focus = focus, Yaw = yaw, Pitch = pitch, Dist = math.clamp((cameraCFrame.Position - focus).Magnitude, 5, 60) }
		local input = game:GetService("UserInputService")
		local pinchBase = look.Dist
		local function turn(delta)
			look.Yaw -= delta.X * 0.005
			look.Pitch = math.clamp(look.Pitch - delta.Y * 0.005, -1.4, 1.4)
		end
		disguise.Look = look
		disguise.LookConns = {
			input.InputBegan:Connect(function(event)
				if event.UserInputType == Enum.UserInputType.MouseButton2 then
					look.Dragging = true
					input.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
				end
			end),
			input.InputEnded:Connect(function(event)
				if event.UserInputType == Enum.UserInputType.MouseButton2 and look.Dragging then
					look.Dragging = false
					input.MouseBehavior = Enum.MouseBehavior.Default
				end
			end),
			input.InputChanged:Connect(function(event, processed)
				local kind = event.UserInputType
				if kind == Enum.UserInputType.MouseMovement and look.Dragging then
					turn(event.Delta)
				elseif kind == Enum.UserInputType.Touch and not processed then
					turn(event.Delta)
				elseif kind == Enum.UserInputType.MouseWheel then
					look.Dist = math.clamp(look.Dist - event.Position.Z * 3, 5, 60)
				end
			end),
			input.TouchPinch:Connect(function(_, scale, _, pinchState)
				if pinchState == Enum.UserInputState.Begin then
					pinchBase = look.Dist
				end
				look.Dist = math.clamp(pinchBase / math.max(scale, 0.1), 5, 60)
			end),
		}
	end)

	LinkhiveLib.FreezeView = function(character, offset, cameraCFrame)
		local had = carryState.Disguise ~= nil
		applyDisguise(character, offset or Vector3.zero, true, cameraCFrame)
		if not had and carryState.Disguise then
			carryState.Disguise.Semi = true
			semiControls(false)
			pcall(semiLookStart, carryState.Disguise, character, offset, cameraCFrame)
		end
		return not had and carryState.Disguise ~= nil
	end

	LinkhiveLib.IsSemiFrozen = CTN_NO_VIRTUALIZE(function()
		return carryState.Disguise ~= nil and carryState.Disguise.Semi == true
	end)

	LinkhiveLib.CameraFollow = CTN_NO_VIRTUALIZE(function(on)
		local disguise = carryState.Disguise
		if disguise then
			disguise.Follow = on == true
		end
	end)

	disguiseHooks.release = CTN_NO_VIRTUALIZE(function()
		local disguise = carryState.Disguise
		if not disguise then
			return
		end
		carryState.Disguise = nil

		if disguise.Semi then
			semiControls(true)
		end

		if disguise.BindName then
			pcall(function()
				RunService:UnbindFromRenderStep(disguise.BindName)
			end)
		end

		if disguise.Link then
			pcall(function()
				disguise.Link:Disconnect()
			end)
		end

		if disguise.Beat then
			pcall(function()
				disguise.Beat:Disconnect()
			end)
		end

		if disguise.LookConns then
			for _, lookConn in ipairs(disguise.LookConns) do
				pcall(function()
					lookConn:Disconnect()
				end)
			end
			if disguise.Look and disguise.Look.Dragging then
				pcall(function()
					game:GetService("UserInputService").MouseBehavior = Enum.MouseBehavior.Default
				end)
			end
		end

		for _, restoreHiddenPart in ipairs(disguise.Hidden) do
			pcall(function()
				restoreHiddenPart.LocalTransparencyModifier = 0
			end)
		end

		for _, extra in ipairs(disguise.Extras or {}) do
			pcall(function()
				extra.Inst.Enabled = extra.Prev
			end)
		end

		pcall(function()
			disguise.Camera.CameraType = disguise.CameraType
		end)

		for _, copy in ipairs(disguise.Copies) do
			pcall(function()
				copy:Destroy()
			end)
		end
	end)

	local findWorldOffset = CTN_NO_VIRTUALIZE(function()
		for _, pathEntry in ipairs(worldPartPaths) do
			local pathNode = workspace

			for _, pathSegment in ipairs(pathEntry.Path) do
				pathNode = pathNode and pathNode:FindFirstChild(pathSegment) or nil
			end

			if pathNode and pathNode:IsA("BasePart") then
				return pathNode.CFrame:PointToWorldSpace(pathEntry.Offset)
			end
		end

		return Vector3.new(528.7, 70.57, -364.11)
	end)

	local moveCharacter = CTN_NO_VIRTUALIZE(function(character, movedRootPart, movePosition, moveRotation, freezeFlag)
		local cFrame = CFrame.new(movePosition) * moveRotation

		pcall(function()
			character:PivotTo(cFrame)
		end)

		if (movedRootPart.Position - movePosition).Magnitude > 3 then
			pcall(function()
				movedRootPart.CFrame = cFrame
			end)
		end

		if freezeFlag == false then
			return
		end

		for _, descendant in ipairs(character:GetDescendants()) do
			if descendant:IsA("BasePart") then
				pcall(function()
					descendant.AssemblyLinearVelocity = Vector3.zero
					descendant.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end
	end)

	local resolveAreaId = CTN_NO_VIRTUALIZE(function()
		local areaId = carryState.AreaId

		if type(areaId) ~= "string" or areaId == "" then
			areaId = type(saeApi.Steal) == "table" and saeApi.Steal.CarryAreaId or nil
		end

		if type(areaId) ~= "string" or areaId == "" then
			local attribute = localPlayer:GetAttribute("AreaId")
			areaId = type(attribute) == "string" and attribute or nil
		end

		return areaId
	end)

	local profileMap = { lightdark = "LightDark" }

	local areaToProfile = CTN_NO_VIRTUALIZE(function(areaId)
		if type(areaId) ~= "string" then
			return "Default"
		end
		local lower = string.lower
		local lettersOnly = string.gsub(areaId, "[^%a]", "")
		return profileMap[lower(lettersOnly)] or "Default"
	end)

	antiGuard.ProfileName = function()
		return areaToProfile(resolveAreaId())
	end

	local getActiveProfile = CTN_NO_VIRTUALIZE(function()
		local ok, result = pcall(function()
			return getgenv().LinkhiveAntiGuard
		end)

		if ok and type(result) == "table" then
			if type(result.Steps) == "table" then
				return result
			end
			local default = result[areaToProfile(resolveAreaId())] or result.Default
			if type(default) == "table" then
				return default
			end
		end

		return LinkhiveAntiGuard[areaToProfile(resolveAreaId())] or antiGuardTheme
	end)

	local buildGuardOptions = CTN_NO_VIRTUALIZE(function()
		local activeProfile = getActiveProfile()
		local options = antiGuard.Options

		if saeApi.SafeCarry.LineDrop then
			options = { Destination = "Next To Line", Stay = true, LineOffset = 14 }
		end
		if type(options) ~= "table" or options.Destination == "Safe Zone" and not options.Stay then
			return activeProfile
		end
		local optionsCopy = {}

		for k, profileValue in pairs(activeProfile) do
			optionsCopy[k] = profileValue
		end

		if options.Destination == "Next To Line" then
			optionsCopy.Target = "edge"
			optionsCopy.LineOffset = options.LineOffset or 6
			optionsCopy.Height = 0
			optionsCopy.OffsetX = 0
			optionsCopy.OffsetZ = 0
		elseif options.Destination == "Saved Spot" and typeof(options.Spot) == "Vector3" then
			optionsCopy.Target = "point"
			optionsCopy.Point = options.Spot
			optionsCopy.Height = 0
			optionsCopy.OffsetX = 0
			optionsCopy.OffsetZ = 0
		end

		if options.Stay and type(activeProfile.Steps) == "table" then
			local steps = {}

			for _, step in ipairs(activeProfile.Steps) do
				if type(step) == "table" and step.To ~= "start" then
					steps[#steps + 1] = step
				end
			end

			optionsCopy.Steps = steps
		end

		if saeApi.SafeCarry.Teleport and type(optionsCopy.Steps) == "table" then
			local fast = {}
			local lastAt = 0

			for i, step in ipairs(optionsCopy.Steps) do
				local at = (tonumber(step.At) or 0) * 0.5
				lastAt = math.max(lastAt, at)
				fast[i] = { At = at, To = step.To, Glide = step.Glide }
			end

			optionsCopy.Steps = fast
			optionsCopy.ReleaseAt = lastAt + 0.1
			optionsCopy.HopRandom = math.min(tonumber(optionsCopy.HopRandom) or 0, 0.02)
			optionsCopy.HoldRandom = math.min(tonumber(optionsCopy.HoldRandom) or 0, 0.05)
		end

		return optionsCopy
	end)

	local computeLinePoint = CTN_NO_VIRTUALIZE(function(lineOptions, lineCurrentPosition)
		local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
		world = world and world:FindFirstChild("Areas")
		world = world and world:FindFirstChild("SeparationLine")

		if world and world:IsA("BasePart") then
			local cFrame = world.CFrame
			local lineCross = (Vector3.new(0, 1, 0)):Cross(world.Size.X >= world.Size.Z and cFrame.RightVector or cFrame.LookVector)
			local vector = Vector3.new(lineCross.X, 0, lineCross.Z)

			if vector.Magnitude > 0.001 then
				local unit = vector.Unit
				local linePoint = cFrame.Position + ((lineCurrentPosition - cFrame.Position):Dot(unit) >= 0 and -unit or unit) * (tonumber(lineOptions.LineOffset) or 8)
				return Vector3.new(linePoint.X, lineCurrentPosition.Y + 0.5, linePoint.Z)
			end
		end

		return nil
	end)

	local resolveTargetPoint = CTN_NO_VIRTUALIZE(function(targetOptions, targetCurrentPosition)
		local str = tostring(targetOptions.Target or "home")
		if str == "sky" then
			return targetCurrentPosition
		end

		if str == "point" then
			if typeof(targetOptions.Point) == "Vector3" then
				return targetOptions.Point
			end
			return targetCurrentPosition
		end

		if str == "line" then
			local resolvedLinePoint = computeLinePoint(targetOptions, targetCurrentPosition)
			if resolvedLinePoint then
				return resolvedLinePoint
			end
		end

		if str == "edge" then
			local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
			world = world and world:FindFirstChild("Areas")
			world = world and world:FindFirstChild("SeparationLine")

			if world and world:IsA("BasePart") then
				local cFrame = world.CFrame
				local rightVector = world.Size.X >= world.Size.Z and cFrame.RightVector or cFrame.LookVector
				local vector = Vector3.new(rightVector.X, 0, rightVector.Z)
				local edgeCross = (Vector3.new(0, 1, 0)):Cross(vector)
				local vector2 = Vector3.new(edgeCross.X, 0, edgeCross.Z)

				if vector2.Magnitude > 0.001 and vector.Magnitude > 0.001 then
					local unit = vector.Unit
					local unit2 = vector2.Unit
					local edgeToCurrent = targetCurrentPosition - cFrame.Position
					local edgeHalfNeg = -world.Size.Magnitude / 2
					local edgeHalfPos = world.Size.Magnitude / 2
					local edgePoint = cFrame.Position + unit * math.clamp(edgeToCurrent:Dot(unit), edgeHalfNeg, edgeHalfPos) + (edgeToCurrent:Dot(unit2) >= 0 and unit2 or -unit2) * (tonumber(targetOptions.LineOffset) or 6)
					local worldOffset = findWorldOffset()
					return Vector3.new(edgePoint.X, (worldOffset and worldOffset.Y or targetCurrentPosition.Y) + 3, edgePoint.Z)
				end
			end
		end

		return findWorldOffset()
	end)

	local applyTargetOffset = CTN_NO_VIRTUALIZE(function(offsetOptions, offsetCurrentPosition)
		return resolveTargetPoint(offsetOptions, offsetCurrentPosition) + Vector3.new(tonumber(offsetOptions.OffsetX) or 0, tonumber(offsetOptions.Height) or 0, tonumber(offsetOptions.OffsetZ) or 0)
	end)

	local clearBusy = CTN_NO_VIRTUALIZE(function()
		carryState.Active = false
		antiGuard.Busy = false
	end)

	local randomJitter = CTN_NO_VIRTUALIZE(function(jitterRange)
		local jitterMagnitude = math.max(tonumber(jitterRange) or 0, 0)
		if jitterMagnitude <= 0 then
			return 0
		end
		return (math.random() * 2 - 1) * jitterMagnitude
	end)

	local computeRandomizedSteps = CTN_NO_VIRTUALIZE(function(stepOptions)
		local steps = type(stepOptions.Steps) == "table" and stepOptions.Steps or {}
		local stepsReleaseAt = tonumber(stepOptions.ReleaseAt) or 0
		local stepsStartAt = math.max(tonumber(stepOptions.StartAt) or 0, 0)
		local stepsStartRandom = math.max(tonumber(stepOptions.StartRandom) or 0, 0)
		local stepsHopRandom = math.max(tonumber(stepOptions.HopRandom) or 0, 0)
		local stepsHoldRandom = math.max(tonumber(stepOptions.HoldRandom) or 0, 0)
		if stepsStartRandom <= 0 and stepsHopRandom <= 0 and stepsHoldRandom <= 0 then
			return steps, stepsReleaseAt, stepsStartAt
		end
		local stepsStartTime = math.max(stepsStartAt + randomJitter(stepsStartRandom), 0)
		local randomSteps = {}
		local prevStepAt = 0
		local accumulatedTime = 0

		for i, step in ipairs(steps) do
			if type(step) == "table" then
				local currentStepAt = math.max(tonumber(step.At) or 0, 0)
				accumulatedTime = math.max(accumulatedTime + math.max(currentStepAt - prevStepAt, 0) + randomJitter(step.To == "start" and stepsHoldRandom or stepsHopRandom), stepsStartTime)
				randomSteps[i] = { At = accumulatedTime, To = step.To, Glide = step.Glide }
				prevStepAt = currentStepAt
				continue
			end

			break
		end

		return randomSteps, accumulatedTime + math.max(stepsReleaseAt - prevStepAt, 0), stepsStartTime
	end)

	local runCarry = CTN_NO_VIRTUALIZE(function(carryStartClock)
		local character = localPlayer.Character
		local carryRootPart = saeApi.Root()
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if not carryRootPart or not humanoid or humanoid.Health <= 0 then
			clearBusy()
			setFlashRequest(colorPalette.Bad, 1.6)
			return
		end

		local function isCarryValid()
			return flag4 and carryRootPart.Parent ~= nil and humanoid.Parent ~= nil and humanoid.Health > 0
		end

		local platformStand = humanoid.PlatformStand
		local cFrame = carryRootPart.CFrame
		local position = cFrame.Position
		local carryOptions = buildGuardOptions()
		local carrySteps, carryHoldTime, carryStartTime = computeRandomizedSteps(carryOptions)
		local flag5 = carryOptions.Freeze ~= false
		local str = tostring(carryOptions.Facing or "Keep")
		local carryJitter = math.max(tonumber(carryOptions.Jitter) or 0, 0)
		local cframe = str == "Zero" and CFrame.new() or cFrame.Rotation

		local function getFacingCFrame()
			if str == "Spin" then
				return CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
			end
			return cframe
		end

		local function jitterPosition(jitteredPosition)
			if carryJitter <= 0 then
				return jitteredPosition
			end
			return jitteredPosition + Vector3.new((math.random() * 2 - 1) * carryJitter, 0, (math.random() * 2 - 1) * carryJitter)
		end

		local carryTargetPosition = applyTargetOffset(carryOptions, position)

		local function waitWhileValid(waitDuration)
			while isCarryValid() and os.clock() - carryStartClock < waitDuration do
				RunService.Heartbeat:Wait()

				if flag5 then
					pcall(zeroPartVelocity, carryRootPart)
				end
			end

			return isCarryValid()
		end

		local function moveToTarget(targetPosition, targetRotation)
			moveCharacter(character, carryRootPart, targetPosition, targetRotation, flag5)
			RunService.PreSimulation:Wait()

			if isCarryValid() and (carryRootPart.Position - targetPosition).Magnitude > 3 then
				moveCharacter(character, carryRootPart, targetPosition, targetRotation, flag5)
			end
		end

		pcall(function()
			humanoid.BreakJointsOnDeath = false
		end)

		if carryOptions.Disguise ~= false then
			pcall(applyDisguise, character, Vector3.zero)
		end

		setFlashRequest(colorPalette.Work)

		if waitWhileValid(carryStartTime) and carryOptions.Limp ~= false then
			humanoid.PlatformStand = true
		end

		local currentPosition = position

		for _, carryStep in ipairs(carrySteps) do
			local flag6 = type(carryStep) ~= "table"

			if not flag6 then
				flag6 = not waitWhileValid(tonumber(carryStep.At) or 0)
			end

			if not flag6 then
				local flag7 = carryStep.To == "start" and position or jitterPosition(carryTargetPosition)
				local facingCFrame = getFacingCFrame()

				if type(carryStep.Glide) == "table" and #carryStep.Glide > 0 then
					for _, glideValue in ipairs(carryStep.Glide) do
						if isCarryValid() then
							local clamp = math.clamp
							local glideAlpha = tonumber(glideValue) or 1
							local moveFunction = moveCharacter
							local clampedGlideAlpha = clamp(glideAlpha, 0, 1)
							moveFunction(character, carryRootPart, currentPosition:Lerp(flag7, clampedGlideAlpha), facingCFrame, flag5)
							RunService.Heartbeat:Wait()
							continue
						end

						break
					end

					currentPosition = flag7
				else
					moveToTarget(flag7, facingCFrame)
					currentPosition = flag7
				end

				continue
			end

			break
		end

		waitWhileValid(carryHoldTime)

		pcall(function()
			humanoid.PlatformStand = platformStand
		end)

		disguiseHooks.release()
		clearBusy()

		if isCarryValid() and carryState.Carrying then
			setFlashRequest(colorPalette.Good, 1.6)
		else
			setFlashRequest(colorPalette.Bad, 1.6)
		end
	end)

	local safeRunCarry = CTN_NO_VIRTUALIZE(function(safeCarryStartClock)
		if not pcall(runCarry, safeCarryStartClock) then
			pcall(function()
				local character = localPlayer.Character
				character = character and character:FindFirstChildOfClass("Humanoid")

				if character then
					character.PlatformStand = false
				end
			end)

			disguiseHooks.release()
			clearBusy()
			setFlashRequest(colorPalette.Bad, 1.6)
		end
	end)

	local hitArmCooldown = 25

	local isHitArmed = CTN_NO_VIRTUALIZE(function()
		if antiGuard.HitArms <= 0 then
			return false
		end

		if hitArmCooldown < os.clock() - (antiGuard.HitArmedAt or 0) then
			antiGuard.HitArms = 0
			return false
		end
		return true
	end)

	local evaluateCarry = CTN_NO_VIRTUALIZE(function()
		local carrying = carryState.Carrying
		carryState.Carrying = carryState.SignalCarrying or carryState.WeldCarrying
		local enabled = carryState.Carrying and not carrying and flag4  and antiGuard.Enabled
		local flag5

		if enabled then
			flag5 = not (saeApi.SafeCarry.StopMode or saeApi.SafeCarry.Teleport)
		else
			flag5 = enabled
		end

		if flag5 and not carryState.Active and not isHitArmed() then
			carryState.Active = true
			antiGuard.Busy = true
			antiGuard.BusySince = os.clock()
			task.spawn(safeRunCarry, os.clock())
		end
	end)

	antiGuard.Fire = function()
		if flag4 and antiGuard.Enabled and not saeApi.SafeCarry.Teleport and not carryState.Active and not isHitArmed() then
			carryState.Active = true
			antiGuard.Busy = true
			antiGuard.BusySince = os.clock()
			task.spawn(safeRunCarry, os.clock())
			return true
		end
		return false
	end

	local eggState = tbl.EggState
	local carryChanged = type(eggState) == "table" and eggState.CarryChanged or nil

	if type(carryChanged) == "table" and type(carryChanged.Connect) == "function" then
		local ok, result = pcall(carryChanged.Connect, carryChanged, function(carryInfo)
			local signalCarrying = type(carryInfo) == "table" and carryInfo.IsCarrying == true

			if signalCarrying and carryInfo.GuardDisabled == true then
				signalCarrying = false
			end

			if signalCarrying and type(carryInfo.AreaId) == "string" then
				carryState.AreaId = carryInfo.AreaId
			end

			if not signalCarrying then
				carryState.AreaId = nil
			end

			carryState.SignalCarrying = signalCarrying
			evaluateCarry()
		end)

		if ok and result then
			guardConnections[#guardConnections + 1] = result
		end
	end

	local weldScanTimer = 0

	local guardOptionsCache = nil
	local guardOptionsCacheT = 0
	local cachedGuardOptions = CTN_NO_VIRTUALIZE(function()
		local now = os.clock()
		if guardOptionsCache and now - guardOptionsCacheT < 1 then
			return guardOptionsCache
		end
		guardOptionsCache = buildGuardOptions()
		guardOptionsCacheT = now
		return guardOptionsCache
	end)

	local guardBeat = CTN_NO_VIRTUALIZE(function(deltaTime)
		local busy = antiGuard.Busy or carryState.Active
		local flag5

		if busy then
			local busySince = antiGuard.BusySince
			local opts = cachedGuardOptions()
			flag5 = os.clock() - busySince > math.max(tonumber(opts and opts.BusyLimit) or antiGuardTheme.BusyLimit, (tonumber(opts and opts.ReleaseAt) or 0) + 1)
		else
			flag5 = busy
		end

		if flag5 then
			disguiseHooks.release()
			local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoid.PlatformStand then
				humanoid.PlatformStand = false
			end

			clearBusy()
		end

		isHitArmed()
		weldScanTimer += deltaTime
		if weldScanTimer < ((busy or carryState.WeldCarrying) and antiGuardTheme.WeldScanGap or math.max(antiGuardTheme.WeldScanGap, 0.15)) then
			return
		end
		weldScanTimer = 0
		local weldCarrying = findCarriedModel() ~= nil

		if weldCarrying ~= carryState.WeldCarrying then
			carryState.WeldCarrying = weldCarrying
			evaluateCarry()
		end
	end)
	guardConnections[#guardConnections + 1] = RunService.Heartbeat:Connect(guardBeat)

	addCleanup(function()
		flag4 = false

		for _, cleanupConnection in ipairs(guardConnections) do
			pcall(function()
				cleanupConnection:Disconnect()
			end)
		end

		table.clear(guardConnections)
		disguiseHooks.release()
		clearBusy()
		antiGuard.Render = nil
		antiGuard.ShowPanel = nil

		pcall(function()
			ScreenGui:Destroy()
		end)
	end)
do
	local HttpService = game:GetService("HttpService")

	local DEV_AVATAR = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	local AFKAR_AVATAR = "rbxassetid://77873955243924"

	local eggDirectory = CTN_JIT(function()
		local assets = tbl and tbl.Assets
		local directory = assets and assets.Directory
		if type(directory) ~= "table" then return nil end
		return directory
	end)

	local countKeys = CTN_JIT(function(value)
		local total = 0
		if type(value) == "table" then
			for _ in pairs(value) do total += 1 end
		end
		return total
	end)

	local rarityChoices = CTN_JIT(function()
		local numbers, names = {}, {}
		local directory = eggDirectory()

		if directory then
			for _, entry in pairs(directory) do
				local rarity = type(entry) == "table" and entry.Rarity or nil
				local number, name
				if type(rarity) == "table" then
					number = tonumber(rarity.RarityNumber or rarity.Rank)
					name = rarity.DisplayName or rarity._id
				elseif type(rarity) == "number" then
					number = rarity
				elseif type(rarity) == "string" then
					name = rarity
				end
				if number and number > 0 then
					numbers[number] = true
					if names[number] == nil and type(name) == "string" and name ~= "" then
						names[number] = name
					end
				end
			end
		end

		local sorted = {}
		for number in pairs(numbers) do sorted[#sorted + 1] = number end
		table.sort(sorted)

		if #sorted == 0 then
			for index, fallback in ipairs({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Cosmic", "Secret", "Eternal", "Divine" }) do
				sorted[index] = index
				names[index] = fallback
			end
		end

		local options = { "Any" }
		local numberByName = { Any = 0 }
		for _, number in ipairs(sorted) do
			local label = names[number] or ("Rarity " .. tostring(number))
			options[#options + 1] = label
			numberByName[label] = number
		end
		return options, numberByName
	end)

	local RARE_OPTIONS, RARE_NUMBER_BY_NAME = rarityChoices()

	local describeEgg = CTN_JIT(function(assetId)
		local rarityNumber, rarityName = 0, "Unknown"
		local directory = eggDirectory()
		local entry = directory and directory[tostring(assetId)] or nil

		if type(entry) == "table" then
			local rarity = entry.Rarity
			if type(rarity) == "table" then
				rarityNumber = tonumber(rarity.RarityNumber or rarity.Rank) or 0
				rarityName = tostring(rarity.DisplayName or rarity._id or rarityNumber)
			elseif type(rarity) == "number" then
				rarityNumber = rarity
			elseif type(rarity) == "string" then
				rarityName = rarity
			end
			if rarityNumber == 0 then
				rarityNumber = tonumber(RARE_NUMBER_BY_NAME[rarityName]) or 0
			end
			return tostring(entry.DisplayName or assetId or "Unknown egg"), rarityNumber, rarityName
		end
		return tostring(assetId or "Unknown egg"), rarityNumber, rarityName
	end)

	local fieldRecords = CTN_JIT(function()
		local eggState = tbl and tbl.EggState
		if type(eggState) ~= "table" or type(eggState.ReadFieldEggs) ~= "function" then
			return nil
		end
		local ok, result = pcall(eggState.ReadFieldEggs)
		if not ok or type(result) ~= "table" or type(result.Records) ~= "table" then
			return nil
		end
		return result.Records
	end)

	saeApi.FieldRecords = fieldRecords
	saeApi.DescribeEgg = describeEgg

	do
		local finder = saeApi.ServerTab:CreateSection({ Name = "Egg Finder", Expanded = true })
		local hopModes = { "Until An Egg Matches", "Steal Then Hop", "After A Rare Spawns" }
		local finderMode, finderDelay, finderMinRank, finderRareRank = hopModes[2], 5, 0, 0
		local finderGen = 0
		local finderStatus = finder:CreateText({ Name = "Finder Status", Text = "Idle" })
		local finderSay = CTN_JIT(function(text)
			finderStatus:Set(text)
		end)
		local fieldCounts = CTN_JIT(function()
			local total, matching, rare = 0, 0, 0
			local records = fieldRecords()
			if records then
				for _, rec in pairs(records) do
					if type(rec) == "table" and rec.State ~= "Claimed" then
						total = total + 1
						local _, rank = describeEgg(rec.AssetCategory)
						if rank >= finderMinRank then matching = matching + 1 end
						if finderRareRank > 0 and rank >= finderRareRank then rare = rare + 1 end
					end
				end
			end
			return total, matching, rare
		end)
		local rarityOptions = { "Any" }
		for _, label in ipairs(RARE_OPTIONS) do
			if label ~= "Any" then rarityOptions[#rarityOptions + 1] = label end
		end
		finder:CreateToggle({
			Name = "Auto Hop",
			Note = "Joins a new server when there is nothing to steal here; the script has to start again in the new server (auto execute)",
			Default = false,
			NoRestore = true,
			Callback = function(on)
				finderGen = finderGen + 1
				if on ~= true then
					finderSay("Idle")
					return
				end
				local g = finderGen
				task.spawn(function()
					local joined = os.clock()
					local seenRare = false
					local steal = saeApi.Steal or {}
					local finished0 = tonumber(steal.LastFinishedAt) or 0
					finderSay("Waiting " .. finderDelay .. " s before the first look")
					local waited = 0
					while finderGen == g and waited < finderDelay do
						task.wait(0.25)
						waited = waited + 0.25
					end
					while finderGen == g do
						task.wait(1)
						local total, matching, rare = fieldCounts()
						local carrying = saeApi.Steal and saeApi.Steal.Carrying == true
						local stayed = os.clock() - joined
						local hop, why = false, ""
						if carrying then
							finderSay("Carrying an egg, staying")
						elseif finderMode == "Until An Egg Matches" then
							if matching == 0 and stayed > 12 then
								hop, why = true, "no egg matches here"
							else
								finderSay(string.format("%d egg(s) match, %d on the field", matching, total))
							end
						elseif finderMode == "Steal Then Hop" then
							local finished = tonumber(saeApi.Steal and saeApi.Steal.LastFinishedAt) or 0
							if matching == 0 and (finished ~= finished0 or stayed > 20) then
								hop, why = true, "nothing left to steal"
							else
								finderSay(string.format("%d egg(s) match, waiting for the steal", matching))
							end
						else
							if rare > 0 then seenRare = true end
							if (seenRare and rare == 0) or stayed > 1800 then
								hop, why = true, seenRare and "the rare egg is gone" or "waited long enough"
							else
								finderSay(seenRare and "A rare egg is here, staying" or "Waiting for a rare egg to spawn")
							end
						end
						if hop then
							finderSay("Hopping: " .. why)
							local tries = 0
							while finderGen == g and tries < 40 do
								tries = tries + 1
								local status = saeApi.ServerHop(saeApi.ServerHopMode())
								if status == "waiting" then return end
								if status == "empty" then saeApi.ServerHopReset() end
								task.wait(status == "fetch" and 1 or 0.3)
							end
							if finderGen == g then finderSay("Could not find a server to join") end
							return
						end
					end
				end)
			end,
		})
		finder:CreateDropdown({
			Name = "Hop Mode",
			Note = "Until An Egg Matches: hop when no egg here matches; Steal Then Hop: hop when the steal is done; After A Rare Spawns: stay until a rare egg appeared and was taken",
			Options = hopModes,
			Default = hopModes[2],
			Callback = function(v) finderMode = tostring(v or hopModes[2]) end,
		})
		finder:CreateDropdown({
			Name = "Hop Min Rarity",
			Note = "An egg counts as a match from this rarity up",
			Options = rarityOptions,
			Default = "Any",
			Callback = function(v) finderMinRank = tonumber(RARE_NUMBER_BY_NAME[tostring(v)]) or 0 end,
		})
		finder:CreateDropdown({
			Name = "Rarity To Wait For",
			Note = "For After A Rare Spawns: this rarity or higher",
			Options = RARE_OPTIONS,
			Default = RARE_OPTIONS[math.max(2, #RARE_OPTIONS - 3)] or RARE_OPTIONS[#RARE_OPTIONS] or "Any",
			Callback = function(v) finderRareRank = tonumber(RARE_NUMBER_BY_NAME[tostring(v)]) or 0 end,
		})
		finder:CreateSlider({
			Name = "First Hop Delay",
			Note = "Wait after the script loads before the first look",
			Min = 3,
			Max = 10,
			Default = 5,
			AllowDecimals = false,
			Increment = 1,
			Unit = " s",
			Callback = function(v) finderDelay = math.clamp(tonumber(v) or 5, 3, 10) end,
		})
	end

	local ownedEggCount = CTN_JIT(function()
		local save = tbl and tbl.Save
		if type(save) ~= "table" or type(save.Get) ~= "function" then return nil end
		local ok, data = pcall(save.Get)
		if not ok or type(data) ~= "table" then return nil end
		return countKeys(data.Inventory)
	end)

	local formatClock = CTN_JIT(function(seconds)
		seconds = math.max(0, math.floor(tonumber(seconds) or 0))
		local hours = math.floor(seconds / 3600)
		local minutes = math.floor((seconds % 3600) / 60)
		if hours > 0 then return string.format("%dh %02dm", hours, minutes) end
		if minutes > 0 then return string.format("%dm %02ds", minutes, seconds % 60) end
		return string.format("%ds", seconds)
	end)

	local formatBreakdown = CTN_JIT(function(counts, limit)
		local rows = {}
		for label, amount in pairs(counts) do
			rows[#rows + 1] = { Label = tostring(label), Amount = amount }
		end
		table.sort(rows, function(left, right)
			if left.Amount ~= right.Amount then return left.Amount > right.Amount end
			return left.Label < right.Label
		end)
		if #rows == 0 then return "none" end
		local parts = {}
		for index = 1, math.min(#rows, limit) do
			parts[#parts + 1] = string.format("%s (%d)", rows[index].Label, rows[index].Amount)
		end
		if #rows > limit then parts[#parts + 1] = string.format("+%d more", #rows - limit) end
		return table.concat(parts, ", ")
	end)

	local greetingForHour = CTN_JIT(function(hour)
		if hour < 5 then return "Still awake" end
		if hour < 12 then return "Good morning" end
		if hour < 18 then return "Good afternoon" end
		return "Good evening"
	end)

	do
		local homeTab = lib.homeTab
		if homeTab then
			local welcomeSection = homeTab:CreateSection({ Name = "Welcome", Expanded = true })
			local helloText = welcomeSection:CreateText({ Name = "Hello", Text = "Loading your profile" })
			local accountText = welcomeSection:CreateText({ Name = "Account", Text = " " })
			local sessionText = welcomeSection:CreateText({ Name = "Session", Text = " " })

			local statsSection = homeTab:CreateSection({ Name = "Live Egg Stats", Expanded = true })
			local fieldText = statsSection:CreateText({ Name = "On the field", Text = "Reading the live egg state" })
			local rarityText = statsSection:CreateText({ Name = "Rarities on the field", Text = " " })
			local areaText = statsSection:CreateText({ Name = "Areas holding eggs", Text = " " })
			local bestText = statsSection:CreateText({ Name = "Rarest right now", Text = " " })

			local lastRefresh = 0

			local refreshHome = CTN_JIT(function(force)
				local now = os.clock()
				if force ~= true and now - lastRefresh < 2 then return end
				lastRefresh = now

				local rawName = localPlayer and (localPlayer.DisplayName or localPlayer.Name) or nil
				local displayName = type(rawName) == "string" and rawName or "friend"
				local hour = tonumber(os.date("%H")) or 12
				helloText:Set(string.format("%s, %s. Welcome back to Linkhive.", greetingForHour(hour), displayName))

				local directory = eggDirectory()
				local knownEggs = directory and countKeys(directory) or nil
				local owned = ownedEggCount()
				accountText:Set(string.format(
					"Egg types in the game: %s      Eggs you own: %s",
					knownEggs and tostring(knownEggs) or "unknown",
					owned and tostring(owned) or "unknown"
				))

				sessionText:Set(string.format(
					"Players in this server: %d      Frame rate: %s      Server uptime: %s",
					#Players:GetPlayers(),
					lib.Fps and (tostring(lib.Fps) .. " fps") or "measuring",
					formatClock(workspace.DistributedGameTime)
				))

				local records = fieldRecords()
				if not records then
					fieldText:Set("The live egg state is not readable right now. Join a round and refresh.")
					rarityText:Set(" ")
					areaText:Set(" ")
					bestText:Set(" ")
					return
				end

				local total, unique = 0, {}
				local areaCounts, rarityCounts = {}, {}
				local bestNumber, bestName = -1, nil

				for _, record in pairs(records) do
					if type(record) == "table" then
						total += 1
						local category = record.AssetCategory or record.AssetId or record.Uid
						local name, rarityNumber, rarityName = describeEgg(category)
						if type(record.Rarity) == "number" then rarityNumber = record.Rarity end
						if rarityNumber == 0 and type(record.RarityName) == "string" then rarityName = record.RarityName end
						unique[tostring(category)] = true
						local area = tostring(record.AreaId or record.Area or "Unknown")
						areaCounts[area] = (areaCounts[area] or 0) + 1
						rarityCounts[rarityName] = (rarityCounts[rarityName] or 0) + 1
						if rarityNumber > bestNumber then
							bestNumber = rarityNumber
							bestName = name .. " (" .. rarityName .. ")"
						end
					end
				end

				fieldText:Set(string.format("%d eggs on the field, spread over %d egg type%s.",
					total, countKeys(unique), countKeys(unique) == 1 and "" or "s"))
				rarityText:Set(formatBreakdown(rarityCounts, 5))
				areaText:Set(formatBreakdown(areaCounts, 8))
				bestText:Set(bestName and ("Rarest on the field: " .. bestName) or "No eggs found yet")
			end)

			statsSection:CreateButton({
				Name = "Refresh stats",
				Note = "Re-read the field egg state right now",
				Icon = "refresh-cw",
				Callback = function() refreshHome(true) end,
			})

			refreshHome(true)

			scheduler.Add(function()
				refreshHome(false)
				return false
			end)
		end
	end

	do
		local halloweenTab = lib.eventsTab
		if halloweenTab then
			local okHalloween, errHalloween = pcall(function()
				local function HalloweenCore(env)
					local K = { Delivered = 0, alive = true, Fleeing = false, Status = "", StatusLine = "", Eggs = {}, S = {}, env = env }
					local S = K.S
					K.Wars = { Cooldowns = {}, Shot = 0, At = 0 }
					local realTask = task
					local jit = CTN_JIT(function(base, amp)
						amp = amp or base * 0.15
						return math.max(0, base + (math.random() - 0.5) * 2 * amp)
					end)
					local task = setmetatable({ wait = function(t)
						if type(t) ~= "number" then return realTask.wait() end
						return realTask.wait((env.jitter or jit)(t, t * 0.15))
					end }, { __index = realTask })
					S.SpeedPct = 110
					S.Hitbox = 3
					S.Standoff = 6
					S.Priority = "Highest Value"
					S.MinPrice = 0
					S.MinRarity = 0
					S.TargetRarities = {}
					S.TargetCategories = {}
					S.GoMethod = "Run"
					S.CarryMethod = "Drop"
					S.MaxCarry = 2500
					S.Monster = "Nearest"
					S.PortalFallback = true
					S.FlyHeight = 30
					S.HuntHeight = 6
					S.RareChase = true
					S.RareMin = 10000000
					S.RoundEvery = 120
					S.TrainStay = 90
					S.GhostTarget = "Strongest"
					S.WarsTarget = "Enemies And Base"
					S.StarMode = "Hold"

					local Players = game:GetService("Players")
					local RunService = game:GetService("RunService")
					local TweenService = game:GetService("TweenService")
					local ReplicatedStorage = game:GetService("ReplicatedStorage")
					local lp = Players.LocalPlayer
					local PG = lp:WaitForChild("PlayerGui")
					local networking = env.networking
					if env.onCleanup then pcall(env.onCleanup, function() K.stop() end) end

					local chain = CTN_NO_VIRTUALIZE(function(inst, ...)
						for _, n in ipairs({ ... }) do
							if not inst then return nil end
							inst = inst:FindFirstChild(n)
						end
						return inst
					end)
					local root = CTN_NO_VIRTUALIZE(function()
						local c = lp.Character
						local r = c and c:FindFirstChild("HumanoidRootPart")
						return r and r:IsDescendantOf(workspace) and r or nil
					end)
					local hum = CTN_NO_VIRTUALIZE(function()
						local c = lp.Character
						return c and c:FindFirstChildOfClass("Humanoid")
					end)
					local inDim = CTN_NO_VIRTUALIZE(function() return lp:GetAttribute("InHalloweenDimension") == true end)
					K.Trace = {}
					local say = CTN_NO_VIRTUALIZE(function(text, banner)
						K.Status = tostring(text)
						local tr = K.Trace
						if tr[#tr] == nil or string.sub(tr[#tr], 9) ~= K.Status then
							tr[#tr + 1] = string.format("%7.1f %s", os.clock() % 100000, K.Status)
							if #tr > 80 then table.remove(tr, 1) end
						end
						if banner and env.banner then pcall(env.banner, tostring(text)) end
					end)
					local isShown = CTN_NO_VIRTUALIZE(function(g)
						if not g or not g:IsA("GuiObject") or not g.Visible then return false end
						local sg = g:FindFirstAncestorWhichIsA("ScreenGui")
						return not sg or sg.Enabled
					end)
					local shownDeep = CTN_JIT(function(g)
						if not g or not g:IsA("GuiObject") then return false end
						local cur = g
						while cur and cur:IsA("GuiObject") do
							if not cur.Visible then return false end
							cur = cur.Parent
						end
						if cur then
							local okE, en = pcall(function() return cur.Enabled end)
							if okE and en == false then return false end
						end
						if (g:IsA("TextLabel") or g:IsA("TextButton")) and (g.TextTransparency or 0) >= 0.99 then return false end
						return true
					end)
					local posOf; posOf = CTN_NO_VIRTUALIZE(function(inst)
						if not inst then return nil end
						if inst:IsA("BasePart") then return inst.Position end
						if inst:IsA("Attachment") then return inst.WorldPosition end
						if inst:IsA("Model") then
							local ok, cf = pcall(inst.GetPivot, inst)
							if ok then return cf.Position end
						end
						if inst.Parent then return posOf(inst.Parent) end
						return nil
					end)
					local numberOf = CTN_NO_VIRTUALIZE(function(text)
						local s = string.gsub(tostring(text or ""), ",", "")
						return tonumber(string.match(s, "^%s*([%d%.]+)"))
					end)
					local fmt = CTN_NO_VIRTUALIZE(function(n)
						n = tonumber(n)
						if not n then return "?" end
						local units = { "", "K", "M", "B", "T", "Qa", "Qi" }
						local i = 1
						while n >= 1000 and i < #units do n = n / 1000; i += 1 end
						if i == 1 then return string.format("%.0f", n) end
						return string.format("%.2f%s", n, units[i])
					end)
					K.fmt = fmt
					local waitShield = CTN_NO_VIRTUALIZE(function(t)
						local since = os.clock()
						while env.swapped and not env.swapped() and os.clock() - since < t do RunService.Heartbeat:Wait() end
					end)

					local walkSpeed = CTN_NO_VIRTUALIZE(function()
						if env.walkSpeed then
							local ok, v = pcall(env.walkSpeed)
							if ok and tonumber(v) and v > 0 then return v end
						end
						local h = hum()
						local base = h and h.WalkSpeed or 16
						local ok, v = pcall(function()
							local ls = lp:FindFirstChild("leaderstats")
							ls = ls and ls:FindFirstChild("Speed")
							local TU = require(ReplicatedStorage.Shared.Util.TreadmillUtil)
							return ls and TU.SpeedPowerToWalkSpeed(ls.Value) or nil
						end)
						if ok and tonumber(v) and v > 0 then base = math.min(base, v) end
						return base
					end)
					local flySpeed = CTN_NO_VIRTUALIZE(function()
						local w = walkSpeed()
						return math.min(w * (tonumber(S.SpeedPct) or 110) / 100, w * 1.15)
					end)
					K.flySpeed = flySpeed

					local restoreControl = CTN_NO_VIRTUALIZE(function()
						local r, h = root(), hum()
						if r then
							r.AssemblyLinearVelocity = Vector3.zero
							r.AssemblyAngularVelocity = Vector3.zero
						end
						if h then
							pcall(function()
								h.PlatformStand = false
								h:Move(Vector3.zero)
								local st = h:GetState()
								if st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
									h:ChangeState(Enum.HumanoidStateType.GettingUp)
								end
							end)
						end
					end)
					local forceFly = false
					local tweenSolid = {}
					local tweenNoclip = CTN_NO_VIRTUALIZE(function(on)
						if on then
							local c = lp.Character
							if not c then return end
							for _, d in ipairs(c:GetDescendants()) do
								if d:IsA("BasePart") and d.CanCollide then tweenSolid[d] = true; d.CanCollide = false end
							end
						else
							for part in pairs(tweenSolid) do
								pcall(function() part.CanCollide = true end)
								tweenSolid[part] = nil
							end
						end
					end)
					local tweenTo = CTN_NO_VIRTUALIZE(function(pos, speed, alive)
						local r = root()
						if not r then return false end
						local dist = (pos - r.Position).Magnitude
						if dist < 1 then return true end
						local tw = TweenService:Create(r, TweenInfo.new(dist / speed, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
						local done = false
						local conn = tw.Completed:Connect(function() done = true end)
						tweenNoclip(true)
						tw:Play()
						while not done and K.alive and alive() do
							tweenNoclip(true)
							RunService.Heartbeat:Wait()
						end
						if not done then tw:Cancel() end
						conn:Disconnect()
						tweenNoclip(false)
						restoreControl()
						return done
					end)
					K.tweenTo = tweenTo
					local walking = CTN_NO_VIRTUALIZE(function()
						return (S.GoMethod == "Run" or (S.GoMethod == "Hop" and not inDim())) and not forceFly and type(env.walkTo) == "function"
					end)
					local steerTo = CTN_NO_VIRTUALIZE(function(r, pos, gain, scale)
						if walking() then
							local flat = Vector3.new(pos.X - r.Position.X, 0, pos.Z - r.Position.Z).Magnitude
							local h = hum()
							if h then pcall(h.MoveTo, h, K.backingOff() and r.Position or pos) end
							return flat
						end
						local d = pos - r.Position
						local dist = d.Magnitude
						if dist < 0.4 or K.backingOff() then
							r.AssemblyLinearVelocity = Vector3.zero
							return dist
						end
						local sp = math.min(flySpeed() * (scale or 1), dist * (gain or 8)) * (1 - math.random() * 0.05)
						r.AssemblyLinearVelocity = d.Unit * sp
						return dist
					end)
					local flyTo = CTN_NO_VIRTUALIZE(function(pos, reach, alive, timeout)
						local t0 = os.clock()
						local ok = false
						if walking() then
							while K.alive and alive() and os.clock() - t0 < (timeout or 60) do
								local r = root()
								if not r then break end
								if steerTo(r, pos) <= reach then ok = true break end
								RunService.Heartbeat:Wait()
							end
							return ok
						end
						while K.alive and alive() and os.clock() - t0 < (timeout or 60) do
							local r = root()
							if not r then break end
							if (pos - r.Position).Magnitude <= reach then ok = true break end
							if K.backingOff() then
								r.AssemblyLinearVelocity = Vector3.zero
								t0 = t0 + RunService.Heartbeat:Wait()
							else
								steerTo(r, pos, nil, math.min(1, 0.35 + (os.clock() - t0) / 0.4 * 0.65))
								RunService.Heartbeat:Wait()
							end
						end
						local r = root()
						if r then r.AssemblyLinearVelocity = Vector3.zero end
						return ok
					end)
					local flyPathRaw = CTN_NO_VIRTUALIZE(function(pos, reach, alive, timeout)
						alive = alive or function() return true end
						local r = root()
						if not r then return false end
						local flat = Vector3.new(pos.X - r.Position.X, 0, pos.Z - r.Position.Z).Magnitude
						local ok
						if flat > (tonumber(S.ClimbFlat) or 12) then
							local cruise = math.max(r.Position.Y, pos.Y) + (tonumber(S.FlyHeight) or 90)
							flyTo(Vector3.new(r.Position.X, cruise, r.Position.Z), 3, alive, 20)
							r = root()
							if not r then return false end
							flyTo(Vector3.new(pos.X, cruise, pos.Z), 6, alive, timeout or 90)
						end
						ok = flyTo(pos, reach, alive, 30)
						restoreControl()
						return ok
					end)
					local flyPath = CTN_NO_VIRTUALIZE(function(pos, reach, alive, timeout)
						alive = alive or function() return true end
						if S.GoMethod == "Hop" and not forceFly and inDim() and type(env.hop) == "function" then
							local t0 = os.clock()
							while K.alive and alive() and os.clock() - t0 < (timeout or 90) do
								if K.backingOff() then
									RunService.Heartbeat:Wait()
								else
									local ok, res = pcall(env.hop, pos, reach, function() return not (K.alive and alive()) or K.backingOff() end)
									if ok and res then return true end
									if not ok or not K.backingOff() then break end
								end
							end
							if not (K.alive and alive()) then return false end
							forceFly = true
							local ran, res = pcall(flyPathRaw, pos, reach, alive, timeout)
							forceFly = false
							return ran and res
						end
						if not walking() then return flyPathRaw(pos, reach, alive, timeout) end
						local t0 = os.clock()
						while alive() and os.clock() - t0 < (timeout or 90) do
							local r = root()
							if not r then return false end
							local before = (pos - r.Position).Magnitude
							if env.walkTo(pos, reach + 3, 10, function() return not alive() end) then return true end
							r = root()
							if not r then return false end
							if (pos - r.Position).Magnitude > before - 8 then break end
						end
						if not alive() then return false end
						forceFly = true
						local ran, res = pcall(flyPathRaw, pos, reach, alive, timeout)
						forceFly = false
						return ran and res
					end)
					K.flyPath = flyPath
					local approach = CTN_NO_VIRTUALIZE(function(pos, reach, alive) return flyPath(pos, reach, alive) end)

					local portalPart = CTN_JIT(function(model)
						if not model then return nil end
						local hit = model:FindFirstChild("Hitbox", true)
						if hit and hit:IsA("BasePart") then return hit end
						local portal = model:FindFirstChild("Portal") or model
						local best, bestVol
						for _, d in ipairs(portal:GetDescendants()) do
							if d:IsA("BasePart") and not d.CanCollide and (d.Transparency or 0) >= 0.5 then
								local v = d.Size.X * d.Size.Y * d.Size.Z
								if not bestVol or v > bestVol then best, bestVol = d, v end
							end
						end
						return best
					end)
					local entryPortal = CTN_JIT(function() return portalPart(chain(workspace, "World", "HalloweenDimensionPortal")) end)
					local homePortal = CTN_JIT(function()
						local d = workspace:FindFirstChild("HalloweenDimension")
						local home = chain(d, "ZonesAssets", "Spawn", "Safezone", "Spawn Structures", "PortalHome") or (d and d:FindFirstChild("PortalHome", true))
						local plane = home and home:FindFirstChild("Portal")
						if plane and plane:IsA("BasePart") then return plane end
						return portalPart(home) or portalPart(chain(d, "BossPortal"))
					end)
					local crossPortal = CTN_NO_VIRTUALIZE(function(part, wantIn, cancel, how)
						local function live() return K.alive and not (cancel and cancel()) end
						local function fail(why)
							K.CrossWhy = why
							warn("[Linkhive] Halloween portal: " .. why)
							return false
						end
						local r = root()
						if not r or not part then return fail(r and "portal part missing" or "no character root") end
						if inDim() == wantIn then return true end
						local reachLimit = (how == "tween" or (S.GoMethod == "Hop" and inDim() and type(env.hop) == "function")) and 8000 or 1500
						local away = (r.Position - part.Position).Magnitude
						if away > reachLimit then return fail(string.format("portal is %d studs away (limit %d for this Go Method)", away, reachLimit)) end
						waitShield(5)
						local size = part.Size
						local axis = Vector3.new(1, 0, 0)
						if size.Y <= size.X and size.Y <= size.Z then axis = Vector3.new(0, 1, 0)
						elseif size.Z <= size.X and size.Z <= size.Y then axis = Vector3.new(0, 0, 1) end
						axis = part.CFrame:VectorToWorldSpace(axis)
						local side = (r.Position - part.Position):Dot(axis) >= 0 and 1 or -1
						local ok = false
						for attempt = 1, 3 do
							local c = part.Position
							local sideAlive = function() return live() and inDim() ~= wantIn end
							local reachedSide
							if how == "tween" then
								reachedSide = tweenTo(c + axis * side * 9, walkSpeed() * (inDim() and 2.8 or 1.15), sideAlive)
							else
								reachedSide = flyPath(c + axis * side * 9, 3, sideAlive)
							end
							if not reachedSide then
								K.CrossWhy = not live() and "cancelled" or K.backingOff() and "server rewound us 3 times, holding still" or "could not reach the portal side"
								warn(string.format("[Linkhive] Halloween portal: %s (%d studs left, attempt %d, carrying=%s)", K.CrossWhy, (part.Position - (root() or r).Position).Magnitude, attempt, tostring(lp:GetAttribute("HalloweenCarrying") == true)))
								break
							end
							if how == "tween" then
								tweenTo(c - axis * side * 9, 70, sideAlive)
							else
								flyTo(c - axis * side * 9, 2, sideAlive, 8)
							end
							local t0 = os.clock()
							while live() and os.clock() - t0 < 3 and inDim() ~= wantIn do RunService.Heartbeat:Wait() end
							restoreControl()
							ok = inDim() == wantIn
							if ok then break end
							side = -side
						end
						ok = inDim() == wantIn
						if not ok and S.PortalFallback and how ~= "tween" then
							local start = root() and root().CFrame
							local offsets = { 0, -2.5, 2.5, 0 }
							local t0 = os.clock()
							local jumped = false
							while live() and os.clock() - t0 < 6 and inDim() ~= wantIn do
								r = root()
								if not r then break end
								if os.clock() - t0 < 2.5 then
									local k = 1 + math.floor((os.clock() - t0) / 0.15) % #offsets
									r.CFrame = CFrame.new(part.Position + axis * offsets[k])
									r.AssemblyLinearVelocity = Vector3.zero
									if not jumped and os.clock() - t0 > 0.6 then
										jumped = true
										local h = hum()
										if h then pcall(h.ChangeState, h, Enum.HumanoidStateType.Jumping) end
									end
								end
								RunService.Heartbeat:Wait()
							end
							ok = inDim() == wantIn
							if not ok and start and root() then root().CFrame = start end
							restoreControl()
						end
						if not ok and live() then
							fail((K.CrossWhy or "the server did not take us through") .. string.format(" | carrying=%s seized=%s", tostring(lp:GetAttribute("HalloweenCarrying") == true), tostring(lp:GetAttribute("HalloweenSeized"))))
						end
						return ok
					end)
					function K.enter(cancel, how)
						if inDim() then say("Already in the dimension", true) return true end
						local p = entryPortal()
						if not p then say("Portal not found (World.HalloweenDimensionPortal)", true) return false end
						say("Flying into the portal...")
						K.CrossWhy = nil
						local ok = crossPortal(p, true, cancel, how)
						say(ok and "In the Corrupted Realm" or ("The portal did not take: " .. tostring(K.CrossWhy)), true)
						return ok
					end
					function K.leave(cancel, how)
						if not inDim() then say("Not in the dimension", true) return true end
						local p = homePortal()
						if not p then say("Home portal not found", true) return false end
						say("Flying to the home portal...")
						K.CrossWhy = nil
						local ok = crossPortal(p, false, cancel, how)
						say(ok and "Back in the world" or ("Leaving failed: " .. tostring(K.CrossWhy)), true)
						return ok
					end

					K.MONSTERS = { "Nearest", "Soul Phantom", "Pumpkin Golem", "Scarecrow", "Hollow Bat", "Chest Mimic", "Candy Corn" }
					local BAT_FORCE = {
						["Bat"] = 35, ["Forest Bat"] = 35, ["Lake Bat"] = 38.5, ["Desert Bat"] = 42.35, ["Jungle Bat"] = 46.59, ["Snow Bat"] = 51.24,
						["Volcano Bat"] = 56.37, ["Abyss Ocean Bat"] = 62, ["Prehistoric Bat"] = 68.21, ["Cosmic Bat"] = 75.03, ["Katana"] = 82.53,
						["Racing Bat"] = 82.53, ["Scramble Sword"] = 82.53, ["Titan Axe"] = 90.78, ["Light Dark Staff"] = 99.86, ["EnchantedHammer"] = 99.86,
					}
					local monsterList = CTN_NO_VIRTUALIZE(function(filter)
						local out = {}
						local folder = chain(workspace, "HalloweenDimension", "Monsters")
						if not folder then return out end
						for _, m in ipairs(folder:GetChildren()) do
							local hrp = m:FindFirstChild("HumanoidRootPart")
							if hrp and hrp:IsA("BasePart") and (filter == "Nearest" or m.Name == filter) then
								local dead = false
								local mh = m:FindFirstChildOfClass("Humanoid")
								if mh and mh.Health <= 0 then dead = true end
								local hp = chain(hrp, "MonsterBillboard", "Health", "TextLabel")
								if hp and hp:IsA("TextLabel") and numberOf(hp.Text) == 0 then dead = true end
								if not dead then out[#out + 1] = { model = m, root = hrp, name = m.Name } end
							end
						end
						return out
					end)
					local nearest = CTN_NO_VIRTUALIZE(function(list)
						local r = root()
						if not r then return nil end
						local best, bd
						for _, m in ipairs(list) do
							local d = (m.root.Position - r.Position).Magnitude
							if not bd or d < bd then best, bd = m, d end
						end
						return best, bd
					end)
					local findBat = CTN_NO_VIRTUALIZE(function()
						local c, bp = lp.Character, lp:FindFirstChildOfClass("Backpack")
						local best, bestF
						local function consider(t)
							if t:IsA("Tool") and (t:GetAttribute("IsBat") == true or BAT_FORCE[t.Name]) then
								local f = BAT_FORCE[t.Name] or 0
								if not bestF or f > bestF then best, bestF = t, f end
							end
						end
						if c then for _, t in ipairs(c:GetChildren()) do consider(t) end end
						if bp then for _, t in ipairs(bp:GetChildren()) do consider(t) end end
						return best
					end)
					local equip = CTN_NO_VIRTUALIZE(function(tool)
						local c, h = lp.Character, hum()
						if not tool or not c or not h then return false end
						if tool.Parent == c then return true end
						pcall(h.EquipTool, h, tool)
						local t0 = os.clock()
						while tool.Parent ~= c and os.clock() - t0 < 1.2 do task.wait(0.05) end
						return tool.Parent == c
					end)
					local grown = {}
					local growHitbox = CTN_NO_VIRTUALIZE(function(part)
						if not part or grown[part] or (tonumber(S.Hitbox) or 1) <= 1 then return end
						grown[part] = { size = part.Size, collide = part.CanCollide }
						pcall(function()
							part.Size = part.Size * S.Hitbox
							part.CanCollide = false
						end)
					end)
					local restoreHitboxes = CTN_NO_VIRTUALIZE(function()
						for part, orig in pairs(grown) do
							pcall(function()
								part.Size = orig.size
								part.CanCollide = orig.collide
							end)
							grown[part] = nil
						end
					end)
					K.restoreHitboxes = restoreHitboxes

					local data = env.data
					if not data then
						data = {}
						pcall(function() data.EggState = require(ReplicatedStorage.Client.EggState) end)
						pcall(function() data.Assets = require(ReplicatedStorage.Data.Assets) end)
						pcall(function() data.Mutations = require(ReplicatedStorage.Shared.Modules.Mutations) end)
					end
					local carryFlag = false
					if type(data.EggState) == "table" and type(data.EggState.CarryChanged) == "table" and type(data.EggState.CarryChanged.Connect) == "function" then
						pcall(function()
							local c = data.EggState.CarryChanged:Connect(function(arg) carryFlag = type(arg) == "table" and arg.IsCarrying == true end)
							if env.onCleanup then env.onCleanup(function() pcall(c.Disconnect, c) end) end
						end)
					end
					local carrying = CTN_NO_VIRTUALIZE(function()
						if lp:GetAttribute("HalloweenCarrying") == true then return true end
						if env.carrying then
							local ok, v = pcall(env.carrying)
							if ok then return v == true end
						end
						return carryFlag
					end)
					local eggInfo = CTN_JIT(function(record)
						local dir = type(data.Assets) == "table" and data.Assets.Directory
						local info = type(dir) == "table" and dir[tostring(record.AssetCategory)] or nil
						local rate = type(info) == "table" and tonumber(info.EarningRate) or nil
						if not rate then return nil end
						local rarity = type(info.Rarity) == "table" and info.Rarity or {}
						local scale = tonumber(record.AssetScale) or 1
						local factor = scale > 5 and (scale / 5) ^ 1.2 * 19.637875755794113 or scale ^ 1.85
						local mut, weight = 1, 0
						if type(data.Mutations) == "table" and type(data.Mutations.EarningsFor) == "function" then
							local ok, v = pcall(data.Mutations.EarningsFor, type(record.Mutations) == "table" and record.Mutations or {})
							if ok and type(v) == "number" then mut = v end
						end
						if type(data.EggRecords) == "table" and type(data.EggRecords.WeightKgForScale) == "function" then
							local ok, v = pcall(data.EggRecords.WeightKgForScale, record.AssetCategory, scale)
							if ok and type(v) == "number" then weight = v end
						end
						return {
							value = rate * factor * mut,
							name = tostring(info.DisplayName or record.AssetCategory),
							category = tostring(record.AssetCategory),
							rarity = tonumber(rarity.RarityNumber or rarity.Rank) or 0,
							rarityName = tostring(rarity.DisplayName or rarity._id or rarity.Name or "Unknown"),
							mutation = mut,
							weight = weight,
						}
					end)
					local function eggWanted(entry)
						local picky = next(S.TargetRarities) ~= nil or next(S.TargetCategories) ~= nil or (tonumber(S.MinRarity) or 0) > 0
						if entry.value == nil then return not picky end
						if entry.value < (tonumber(S.MinPrice) or 0) then return false end
						if entry.rarity < (tonumber(S.MinRarity) or 0) then return false end
						if next(S.TargetRarities) ~= nil and not S.TargetRarities[entry.rarityName] then return false end
						if next(S.TargetCategories) ~= nil and not S.TargetCategories[entry.category] then return false end
						return true
					end
					local PRIORITY_KEY = { ["Best Rarity"] = "rarity", ["Biggest Weight"] = "weight", ["Best Mutation"] = "mutation", ["Highest Value"] = "value" }
					local promptCache, promptAt = {}, -10
					local function stealPrompts()
						if os.clock() - promptAt < 2 then
							local ok = true
							for _, pr in ipairs(promptCache) do
								if not pr.Parent or not pr.Enabled then ok = false break end
							end
							if ok then return promptCache end
						end
						local out = {}
						for _, part in ipairs(workspace:GetChildren()) do
							if part.Name == "SmartPromptPart" then
								local pr = part:FindFirstChild("CarryHalloweenEgg")
								if pr and pr.Enabled then out[#out + 1] = pr end
							end
						end
						promptCache, promptAt = out, os.clock()
						return out
					end
					local listAt = -10
					function K.eggList(force)
						if not force and not K.listDirty and os.clock() - listAt < 0.6 then return K.Eggs end
						listAt, K.listDirty = os.clock(), false
						local models = game:GetService("CollectionService"):GetTagged("HalloweenWorldEgg")
						local r = root()
						local list = {}
						local carryLimit = tonumber(S.MaxCarry) or 0
						local home = carryLimit > 0 and K.safePoint and K.safePoint() or nil
						for _, pr in ipairs(stealPrompts()) do
							local pos = posOf(pr.Parent)
							if pos then
								local entry = { prompt = pr, pos = pos, name = "Halloween Egg", dist = r and (pos - r.Position).Magnitude or 0 }
								local model, md
								for _, m in ipairs(models) do
									local d = (m:GetPivot().Position - pos).Magnitude
									if d < 8 and (not md or d < md) then model, md = m, d end
								end
								local source = model and model:GetAttribute("PreparedSourceName")
								local info = type(source) == "string" and eggInfo({ AssetCategory = source }) or nil
								if info then
									for k, v in pairs(info) do entry[k] = v end
								end
								local close = not home or Vector3.new(pos.X - home.X, 0, pos.Z - home.Z).Magnitude <= carryLimit
								if close and eggWanted(entry) then list[#list + 1] = entry end
							end
						end
						local key = PRIORITY_KEY[S.Priority]
						table.sort(list, function(a, b)
							if S.Priority == "Lowest Value" then
								local av, bv = a.value or math.huge, b.value or math.huge
								if av ~= bv then return av < bv end
							elseif key then
								local av, bv = a[key] or -1, b[key] or -1
								if av ~= bv then return av > bv end
							end
							if (a.rarity or -1) ~= (b.rarity or -1) then return (a.rarity or -1) > (b.rarity or -1) end
							return a.dist < b.dist
						end)
						K.Eggs = list
						return list
					end
					local defaultDeliver = CTN_NO_VIRTUALIZE(function(cancel)
						local plots = workspace:FindFirstChild("Plots")
						local mine
						if plots then
							for _, p in ipairs(plots:GetChildren()) do
								local nm = chain(p, "PlotSign", "PlayerPlotSign", "Frame", "PlayerName")
								if nm and nm:IsA("TextLabel") and (nm.Text == lp.Name or nm.Text == lp.DisplayName) then mine = p break end
							end
						end
						local pos = posOf(mine)
						if not pos then return false end
						flyPath(pos + Vector3.new(0, 6, 0), 12, function() return not cancel() end)
						local t0 = os.clock()
						while K.alive and not cancel() and carrying() and os.clock() - t0 < 8 do task.wait(0.2) end
						return not carrying()
					end)
					local deliver = CTN_NO_VIRTUALIZE(function(cancel)
						local fn = env.deliver or defaultDeliver
						local ok, res = pcall(fn, cancel)
						if ok and res then return true end
						if fn ~= defaultDeliver and carrying() and not cancel() then
							local ok2, res2 = pcall(defaultDeliver, cancel)
							return ok2 and res2
						end
						return false
					end)

					local FILTER = { "Halloween", "Ghost", "Train", "IslandWars", "Soul", "Bloomery", "Butterflies", "Pumpkin", "ShootingStar", "Manor", "Echo", "LiveEvents" }
					K.Log = {}
					local ser; ser = CTN_NO_VIRTUALIZE(function(v, d)
						d = d or 0
						local t = typeof(v)
						if t == "string" then return string.format("%q", string.sub(v, 1, 80)) end
						if t == "number" or t == "boolean" or t == "nil" then return tostring(v) end
						if t == "Instance" then
							local ok, n = pcall(v.GetFullName, v)
							return "<" .. v.ClassName .. " " .. (ok and n or v.Name) .. ">"
						end
						if t == "table" then
							if d >= 3 then return "{...}" end
							local parts, n = {}, 0
							for k, x in pairs(v) do
								n += 1
								if n > 12 then parts[#parts + 1] = "..."; break end
								parts[#parts + 1] = "[" .. ser(k, d + 1) .. "]=" .. ser(x, d + 1)
							end
							return "{" .. table.concat(parts, ", ") .. "}"
						end
						return t .. ":" .. tostring(v)
					end)
					local matchesFilter = CTN_JIT(function(name)
						for _, f in ipairs(FILTER) do
							if string.find(name, f, 1, true) then return true end
						end
						return false
					end)
					local matchesFilter = CTN_JIT(function(name)
						for _, f in ipairs(FILTER) do
							if string.find(name, f, 1, true) then return true end
						end
						return false
					end)
					local listen = { On = false, Conns = {}, Seen = {} }
					local guard = { hits = {}, coolUntil = 0 }
					K.guard = guard
					function K.backingOff() return os.clock() < guard.coolUntil end
					local noteRewind = CTN_JIT(function()
						local now = os.clock()
						guard.hits[#guard.hits + 1] = now
						while #guard.hits > 0 and now - guard.hits[1] > 10 do table.remove(guard.hits, 1) end
						if #guard.hits >= 3 then
							guard.hits = {}
							guard.coolUntil = now + 12
							K.Rewinds = (K.Rewinds or 0) + 1
							say("The server rewound you 3 times: holding still for 12 s", true)
						end
					end)
					local hasRelocate; hasRelocate = CTN_JIT(function(v, d)
						d = d or 0
						if v == "Relocate" or (type(v) == "string" and v:find('"Action":"Relocate"', 1, true)) then return true end
						if d < 3 and type(v) == "table" then
							if v.Action == "Relocate" then return true end
							for _, x in pairs(v) do if hasRelocate(x, d + 1) then return true end end
						end
						return false
					end)
					local firstPos; firstPos = CTN_JIT(function(v, d)
						d = d or 0
						if d > 3 then return nil end
						local t = typeof(v)
						if t == "Vector3" then return v end
						if t == "CFrame" then return v.Position end
						if t == "Instance" then return posOf(v) end
						if t == "table" then
							for _, x in pairs(v) do
								local p = firstPos(x, d + 1)
								if p then return p end
							end
						end
						return nil
					end)
					local incoming = CTN_JIT(function(name, ...)
						local pack = table.pack(...)
						listen.Seen[name] = (listen.Seen[name] or 0) + 1
						if listen.Seen[name] <= 4 and #K.Log < 150 then
							local args = {}
							for i = 1, pack.n do args[i] = ser(pack[i]) end
							K.Log[#K.Log + 1] = string.format("[%6.1f] SERVER->CLIENT %s (%s)", os.clock() % 100000, name, table.concat(args, ", "))
						end
						if string.find(name, "PumpkinBoss/Drops", 1, true) then
							local list = {}
							local function scan(v, d)
								if d > 4 or #list >= 40 then return end
								local t = typeof(v)
								if t == "Vector3" then list[#list + 1] = v
								elseif t == "CFrame" then list[#list + 1] = v.Position
								elseif t == "Instance" then
									local p = posOf(v)
									if p then list[#list + 1] = p end
								elseif t == "table" then
									for _, x in pairs(v) do scan(x, d + 1) end
								end
							end
							scan(pack, 0)
							K.PumpkinDrops = #list > 0 and { list = list, at = os.clock() } or nil
						elseif string.find(name, "PumpkinBoss/RemoveDrops", 1, true) then
							K.PumpkinDrops = nil
						end
						if name == "RE/TrainEvent/Ghosts" and type(pack[1]) == "table" then
							local list = {}
							if pack[1].Closed ~= true and type(pack[1].Ghosts) == "table" then
								for _, gh in pairs(pack[1].Ghosts) do
									if type(gh) == "table" and typeof(gh.Frame) == "CFrame" then list[#list + 1] = { id = gh.Id, pos = gh.Frame.Position, tier = gh.Tier } end
								end
							end
							K.Ghosts = { list = list, at = os.clock() }
						elseif name == "RE/TrainEvent/State" and type(pack[1]) == "table" then
							local st = pack[1]
							local shop = type(st.SoulShop) == "table" and st.SoulShop or {}
							K.TrainState = { phase = st.Phase, returnAt = tonumber(st.ReturnAt), souls = tonumber(shop.Souls), cost = tonumber(shop.Cost), canTrade = shop.CanTrade == true, at = os.clock() }
						end
						do
							local iw = K.Wars
							if name == "RE/IslandWars/State" and type(pack[1]) == "table" then
								iw.Snap, iw.At = pack[1], os.clock()
							elseif name == "RE/IslandWars/Moment" then
								local kind, a, b = pack[1], pack[2], pack[3]
								if kind == "Cooldown" and type(a) == "string" then iw.Cooldowns[a] = tonumber(b) or 0
								elseif kind == "SuddenDeath" or kind == "EarlySuddenDeath" or (kind == "Warning" and tonumber(a) and tonumber(a) <= 15) then iw.Sudden = true
								elseif kind == "CollapseWarn" and type(a) == "table" then iw.Collapse, iw.CollapseAt = a, os.clock()
								elseif kind == "Win" or kind == "Outro" then iw.Sudden = false end
							elseif name == "RE/LiveEvents/Began" and pack[1] == "CursedIslandWars" then
								iw.Sudden, iw.Collapse, iw.Fetch = false, nil, true
							elseif name == "RE/LiveEvents/Ended" and pack[1] == "CursedIslandWars" then
								iw.Snap, iw.Sudden, iw.Collapse = nil, false, nil
							end
						end
						do
							local sp = K.StarPayload
							if name == "RE/ShootingStar/Fall" and type(pack[1]) == "table" and pack[1].Id ~= nil then
								if not (sp and sp.Id == pack[1].Id) then K.StarSlips = 0 end
								K.StarPayload = pack[1]
							elseif name == "RE/ShootingStar/Wander" and sp and sp.Id == pack[1] and type(pack[2]) == "table" then
								sp.Leg, sp.Noticed = pack[2], pack[3] == true
							elseif name == "RE/ShootingStar/Slipped" and sp and sp.Id == pack[1] then
								K.StarSlips, K.StarHoldReset = (K.StarSlips or 0) + 1, true
							elseif name == "RE/ShootingStar/Claimed" and sp and sp.Id == pack[1] then
								K.StarCaught, K.StarPayload = (K.StarCaught or 0) + 1, nil
							elseif name == "RE/ShootingStar/Expired" and sp and sp.Id == pack[1] then
								K.StarPayload = nil
							elseif name == "RE/GhostBoss/Defeated" and type(pack[1]) == "table" and env.notify then
								pcall(env.notify, "Ghouler", "+" .. tostring(pack[1].Souls or 0) .. " Souls")
							end
						end
						if string.find(name, "ShootingStar", 1, true) then
							if string.find(name, "Expired", 1, true) or string.find(name, "Claimed", 1, true) then
								K.StarPos = nil
							elseif string.find(name, "Fall", 1, true) or string.find(name, "Wander", 1, true) or string.find(name, "Slipped", 1, true) then
								local p = firstPos(pack)
								if p then K.StarPos, K.StarAt = p, os.clock() end
							end
						end
					end)
					function K.startListen()
						if listen.On then return end
						listen.On = true
						local ok, kids = pcall(function() return networking:GetChildren() end)
						if not ok or type(kids) ~= "table" then return end
						for _, r in ipairs(kids) do
							if r:IsA("RemoteEvent") and string.sub(r.Name, 1, 3) == "RE/" and matchesFilter(r.Name) then
								local name = r.Name
								local okc, conn = pcall(function() return r.OnClientEvent:Connect(function(...) pcall(incoming, name, ...) end) end)
								if okc and conn then listen.Conns[#listen.Conns + 1] = conn end
							elseif r:IsA("RemoteEvent") and r.Name == "RE/RigSync/CorrectionBegan" then
								local okc, conn = pcall(function() return r.OnClientEvent:Connect(function() pcall(noteRewind) end) end)
								if okc and conn then listen.Conns[#listen.Conns + 1] = conn end
							elseif r:IsA("RemoteEvent") and r.Name == "RE/RigSync/Refresh" then
								local okc, conn = pcall(function() return r.OnClientEvent:Connect(function(...) if hasRelocate({ ... }) then pcall(noteRewind) end end) end)
								if okc and conn then listen.Conns[#listen.Conns + 1] = conn end
							end
						end
					end

					local lastPrompt, recentPrompt = 0, {}
					local usePrompt = CTN_NO_VIRTUALIZE(function(pr)
						if typeof(fireproximityprompt) ~= "function" or not pr or pr.Enabled == false then return false end
						if recentPrompt[pr] and os.clock() - recentPrompt[pr] < 3 then return false end
						local r, pos = root(), posOf(pr.Parent)
						if r and pos and (pos - r.Position).Magnitude > (tonumber(pr.MaxActivationDistance) or 10) + 3 then return false end
						local gap = os.clock() - lastPrompt
						if gap < 0.4 then task.wait(0.4 - gap + math.random() * 0.2) end
						task.wait(0.15 + math.random() * 0.35)
						local hold = math.clamp(tonumber(pr.HoldDuration) or 0, 0, 3)
						if hold > 0 then task.wait(hold * (1.02 + math.random() * 0.12)) end
						lastPrompt, recentPrompt[pr] = os.clock(), os.clock()
						return (pcall(fireproximityprompt, pr))
					end)
					K.usePrompt = usePrompt
					function K.goPrompt(getPrompt, label, needDim, maxDist, cancel)
						local pr = getPrompt()
						if needDim and not inDim() then say("Enter the dimension first", true) return false end
						if not pr then say(label .. " not found right now", true) return false end
						local pos = posOf(pr.Parent)
						local r = root()
						if not pos or not r then say(label .. ": no position", true) return false end
						local d = (pos - r.Position).Magnitude
						if d > (maxDist or 1500) then say(label .. " is " .. math.floor(d) .. " studs away (too far)", true) return false end
						say("Flying to " .. label)
						local reach = math.max(3, math.min(pr.MaxActivationDistance or 10, 12) - 2)
						if flyPath(pos, reach, function() return pr.Parent ~= nil and not (cancel and cancel()) end) then
							if not usePrompt(pr) then
								say(label .. ": the prompt could not be used (" .. (pr.Enabled == false and "disabled right now" or "out of range or just used") .. ")", true)
								return false
							end
							say(label .. ": done", true)
							return true
						end
						say(label .. ": could not reach it", true)
						return false
					end
					function K.openShop(cancel) return K.goPrompt(function() return chain(workspace, "HalloweenDimension", "EggShop", "Plinth", "EggShopPrompt") end, "the event shop", true, nil, cancel) end
					function K.openHalloweenEgg(cancel) return K.goPrompt(function() return chain(workspace, "HalloweenEggHolders", "PromptPoint", "HalloweenEggPrompt") end, "the Halloween egg", false, nil, cancel) end
					function K.talkEcho(cancel, maxDist) return K.goPrompt(function() return chain(workspace, "GhostDog", "RootPart", "PromptPoint", "ProximityPrompt") end, "Echo", false, maxDist, cancel) end
					function K.talkStarHandler(cancel) return K.goPrompt(function() return chain(workspace, "World", "Build", "StarHandler", "RootPart", "InteractionPoint", "StarHandlerPrompt") end, "the Star Handler", false, nil, cancel) end
					function K.goSpawn()
						local pos = posOf(chain(workspace, "HalloweenDimension", "Spawns", "Spawn"))
						if not inDim() or not pos then say("Enter the dimension first", true) return false end
						return flyPath(pos + Vector3.new(0, 3, 0), 6, function() return K.alive end)
					end
					function K.goStar()
						local pos, at = K.StarPos, K.StarAt
						if not pos or (os.clock() - (at or 0)) > 300 then say("No shooting star position known (Event Alerts must be ON when it falls)", true) return false end
						local r = root()
						if r and (pos - r.Position).Magnitude > 3000 then say("The star is too far", true) return false end
						say("Flying to the shooting star")
						return flyPath(pos + Vector3.new(0, 2, 0), 8, function() return K.alive end)
					end

					local gen = { kill = 0, steal = 0, pilot = 0, echo = 0, fish = 0, clicks = 0, star = 0, pumpkin = 0, round = 0, openEgg = 0, board = 0, boardP = 0, ticket = 0, full = 0, pumpkinReturn = 0, buy = 0, souls = 0, ghoul = 0, chase = 0, wars = 0 }
					local actQ = {}
					function K.inFishScene()
						return lp:GetAttribute("InGhostFishScene") == true or shownDeep(chain(PG, "GhostDogQuestUI", "Chase"))
					end
					function K.onTrain() return K.inFishScene() or shownDeep(chain(PG, "TrainEventJourney", "Frame")) end
					function K.inTown() return lp:GetAttribute("TrainEventPhase") == "Town" end
					function K.act(cancel, fn, town)
						if not town and K.inTown() then task.wait(1) return nil end
						local token = {}
						actQ[#actQ + 1] = token
						while K.alive and not cancel() and (actQ[1] ~= token or K.onTrain()) do task.wait(0.05 + math.random() * 0.05) end
						local ran, ok, res = false, true, nil
						if K.alive and not cancel() and actQ[1] == token and (town or not K.inTown()) then
							ran = true
							ok, res = pcall(fn)
						end
						local i = table.find(actQ, token)
						if i then table.remove(actQ, i) end
						if ran and not ok then say("Halloween: " .. tostring(res)) end
						return ran and ok and res or nil
					end
					function K.setKill(on)
						gen.kill += 1
						if on ~= true then restoreHitboxes() return end
						local g = gen.kill
						task.spawn(function()
							local lastSwing, swingGap = 0, 0.76
							while K.alive and g == gen.kill do
								task.wait(0.1)
								if not inDim() or K.Fleeing then
									if not inDim() then say("Auto Kill: enter the dimension first") end
									task.wait(0.8)
								else K.act(function() return not (K.alive and g == gen.kill) end, CTN_NO_VIRTUALIZE(function()
									local m = nearest(monsterList(S.Monster))
									local bat = findBat()
									if not bat then
										say("Auto Kill: no bat in the backpack")
										task.wait(1.5)
									elseif m and equip(bat) then
										say("Hunting " .. m.name)
										growHitbox(m.root)
										growHitbox(bat:FindFirstChild("Handle"))
										local function alive() return g == gen.kill and inDim() and m.root.Parent ~= nil and not K.Fleeing end
										flyPath(m.root.Position + Vector3.new(0, S.HuntHeight or 6, 0), (S.Standoff or 6) + 2, alive)
										local r0 = root()
										local away = r0 and Vector3.new(r0.Position.X - m.root.Position.X, 0, r0.Position.Z - m.root.Position.Z) or Vector3.new(1, 0, 0)
										away = away.Magnitude > 1 and away.Unit or Vector3.new(1, 0, 0)
										while alive() and root() do
											local r = root()
											local mp = m.root.Position
											steerTo(r, mp + away * (S.Standoff or 6) + Vector3.new(0, S.HuntHeight or 6, 0), 10)
											if (mp - r.Position).Magnitude <= (S.Standoff or 6) + 5 and os.clock() - lastSwing >= swingGap and bat:GetAttribute("CooldownActive") ~= true then
												lastSwing = os.clock()
												swingGap = 0.76 + math.random() * 0.22
												r.CFrame = CFrame.lookAt(r.Position, Vector3.new(mp.X, r.Position.Y, mp.Z))
												pcall(bat.Activate, bat)
											end
											local hp = chain(m.root, "MonsterBillboard", "Health", "TextLabel")
											if hp and hp:IsA("TextLabel") and numberOf(hp.Text) == 0 then break end
											RunService.Heartbeat:Wait()
										end
										restoreHitboxes()
										restoreControl()
									else
										say("Auto Kill: no monster found")
										task.wait(1)
									end
								end)) end
							end
							restoreHitboxes()
							restoreControl()
						end)
					end
					local safePoint = CTN_NO_VIRTUALIZE(function()
						local zone = chain(workspace, "HalloweenDimension", "Zones", "SafeZone")
						local entry = posOf(chain(workspace, "HalloweenDimension", "Spawns", "EntryCircle"))
						if not entry or not zone or not zone:IsA("BasePart") then return entry end
						return Vector3.new(entry.X, entry.Y, zone.Position.Z + zone.Size.Z / 2 - 14)
					end)
					K.safePoint = safePoint
					K.deliverInDim = CTN_NO_VIRTUALIZE(function(cancel)
						local function counts() return { lp:GetAttribute("HalloweenDelivered") or 0, lp:GetAttribute("HalloweenLost") or 0, lp:GetAttribute("HalloweenSeized") or 0, lp:GetAttribute("HalloweenDropped") or 0, lp:GetAttribute("HalloweenKnocked") or 0 } end
						local before = counts()
						local spot = safePoint()
						local function why(text)
							say("Delivery failed: " .. text, true)
							warn("[Linkhive] Halloween delivery failed: " .. text)
							return false
						end
						if not spot then return why("safe zone position not found") end
						say(K.Chased and "Chased with an egg: straight to the safe zone" or "Carrying an egg: heading to the safe zone")
						local t0 = os.clock()
						local function alive() return K.alive and not cancel() and inDim() and carrying() end
						local ranPath, reached
						if S.CarryMethod ~= "Walk" then
							local ghosts = chain(workspace, "HalloweenDimension", "Ghosts")
							local mul = tonumber(S.CarryMul) or 2.8
							local full, hold = tonumber(S.GhostGapFull) or 350, tonumber(S.GhostGapHold) or 480
							if S.CarryMethod == "Drop" and type(env.hop) == "function" then
								local zone = chain(workspace, "HalloweenDimension", "Zones", "SafeZone")
								local door = zone and zone:IsA("BasePart") and Vector3.new(spot.X, spot.Y, zone.Position.Z + zone.Size.Z / 2 + 130) or nil
								local stepCap = tonumber(S.CarryHopStep) or 110
								local function nearestPrompt(limit)
									local rr, best, bd = root(), nil, nil
									if not rr then return nil end
									for _, part in ipairs(workspace:GetChildren()) do
										local pr = part.Name == "SmartPromptPart" and part:FindFirstChild("CarryHalloweenEgg")
										if pr and pr.Enabled then
											local d = (part.Position - rr.Position).Magnitude
											if d < limit and (not bd or d < bd) then best, bd = pr, d end
										end
									end
									return best, bd
								end
								local function repick(pr)
									local since = os.clock()
									while K.alive and not cancel() and os.clock() - since < 2.5 and lp:GetAttribute("HalloweenCarrying") ~= true do
										pcall(fireproximityprompt, pr)
										task.wait(0.12)
									end
									return lp:GetAttribute("HalloweenCarrying") == true
								end
								local function zoneAt(p)
									local zones = chain(workspace, "HalloweenDimension", "Zones")
									if not (zones and p) then return nil end
									for _, z in ipairs(zones:GetChildren()) do
										if z:IsA("BasePart") then
											local lp = z.CFrame:PointToObjectSpace(p)
											if math.abs(lp.X) <= z.Size.X / 2 and math.abs(lp.Z) <= z.Size.Z / 2 then return z end
										end
									end
									return nil
								end
								local r0 = root()
								local doorZone = zoneAt(door)
								local sameArea = doorZone ~= nil and zoneAt(K.PickPos or (r0 and r0.Position)) == doorZone
								if sameArea then say("The nest is in the safe zone's area: carrying straight in, no drop") end
								if door and r0 and not sameArea and Vector3.new(door.X - r0.Position.X, 0, door.Z - r0.Position.Z).Magnitude > 160 then
									local picked = false
									for attempt = 1, 3 do
										pcall(env.hop, door, 8, function() return not alive() end, stepCap)
										local settle = os.clock()
										while alive() and os.clock() - settle < 0.7 do RunService.Heartbeat:Wait() end
										if not alive() then break end
										pcall(function() return require(ReplicatedStorage.Shared.Remotes).HalloweenDimension.AskDropEgg:InvokeServer("PlayerRequest") end)
										task.wait(0.25)
										local here = nearestPrompt(25)
										if here and repick(here) then picked = true break end
										local behind = nearestPrompt(1200)
										if not behind then break end
										warn(string.format("[Linkhive] Halloween delivery: the egg was left behind (%d studs), going back for it (attempt %d)", (behind.Parent.Position - root().Position).Magnitude, attempt))
										pcall(env.hop, behind.Parent.Position + Vector3.new(0, 3, 0), 6, function() return not (K.alive and not cancel()) end, stepCap)
										if not repick(behind) then break end
									end
									if not picked then
										if lp:GetAttribute("HalloweenCarrying") ~= true and not cancel() then
											return why("the egg could not be carried to the safe zone door (it was left behind by the hops)")
										end
									end
								end
							end
							ranPath, reached = pcall(function()
								local lastAt, lastPos = os.clock(), root() and root().Position
								local cruiseY = (lastPos and lastPos.Y or spot.Y) + 10
								local solid = {}
								K.CarrySolid = solid
								local function noclip()
									local c = lp.Character
									if not c then return end
									for _, d in ipairs(c:GetDescendants()) do
										if d:IsA("BasePart") and d.CanCollide then solid[d] = true; d.CanCollide = false end
									end
								end
								noclip()
								while alive() do
									local r, h = root(), hum()
									if not r then return false end
									local flat = Vector3.new(spot.X - r.Position.X, 0, spot.Z - r.Position.Z)
									if flat.Magnitude <= 6 then return true end
									if os.clock() - t0 > 90 then return false end
									local gap
									if ghosts then
										for _, g in ipairs(ghosts:GetChildren()) do
											if g:GetAttribute("GhostTarget") == lp.UserId then
												local p = g:GetPivot().Position
												gap = Vector3.new(p.X - r.Position.X, 0, p.Z - r.Position.Z).Magnitude
												break
											end
										end
									end
									local scale = gap and math.clamp((hold - gap) / (hold - full), 0.1, 1) or 1
									local speed = math.min(walkSpeed() * mul * scale, flat.Magnitude * 8)
									local v = flat.Unit * speed
									r.AssemblyLinearVelocity = Vector3.new(v.X, math.clamp((cruiseY - r.Position.Y) * 8, -80, 80), v.Z)
									noclip()
									if os.clock() - lastAt > 0.5 then
										if lastPos and h and (r.Position - lastPos).Magnitude < 8 then h.Jump = true end
										lastAt, lastPos = os.clock(), r.Position
									end
									RunService.Heartbeat:Wait()
								end
								return false
							end)
							for part in pairs(K.CarrySolid or {}) do pcall(function() part.CanCollide = true end) end
							K.CarrySolid = nil
							restoreControl()
						else
							ranPath, reached = pcall(function()
								local lastAt, lastPos = os.clock(), root() and root().Position
								while alive() do
									local r, h = root(), hum()
									if not r or not h then return false end
									local flat = Vector3.new(spot.X - r.Position.X, 0, spot.Z - r.Position.Z).Magnitude
									if flat <= 6 then return true end
									if os.clock() - t0 > 60 then return false end
									h:MoveTo(spot)
									if os.clock() - lastAt > 1 then
										if lastPos and (r.Position - lastPos).Magnitude < 3 then h.Jump = true end
										lastAt, lastPos = os.clock(), r.Position
									end
									RunService.Heartbeat:Wait()
								end
								return false
							end)
						end
						if not ranPath then return why("movement error: " .. tostring(reached)) end
						local wait0 = os.clock()
						while not cancel() and carrying() and os.clock() - wait0 < 3 do RunService.Heartbeat:Wait() end
						local now = counts()
						local late = os.clock()
						while now[1] <= before[1] and not cancel() and os.clock() - late < 1 do
							task.wait(0.1)
							now = counts()
						end
						if now[1] > before[1] then
							say(string.format("Delivered the egg (%.1fs)", os.clock() - t0), true)
							return true
						end
						if cancel() then return false end
						local names = { "delivered", "lost", "taken back by a ghost", "dropped by a ghost", "knocked away" }
						for i = 2, 5 do
							if now[i] > before[i] then return why("the egg was " .. names[i] .. " on the way") end
						end
						if not carrying() then return why("the egg is gone and the game did not say why") end
						return why(reached and "reached the spot but the game did not credit the delivery" or ("could not reach the safe zone" .. (K.backingOff() and " (server rewound us, holding still)" or "")))
					end)
					function K.setSteal(on)
						gen.steal += 1
						K.stealOn = on == true
						K.TargetRare = false
						if on ~= true then return end
						local g = gen.steal
						task.spawn(function()
							local cancel = CTN_NO_VIRTUALIZE(function() return g ~= gen.steal or not K.alive end)
							local bringHome = CTN_NO_VIRTUALIZE(function()
								K.Fleeing = false
								if inDim() then
									if K.deliverInDim(cancel) then K.Delivered += 1 end
									K.PickPos = nil
									return
								end
								say("Delivering the egg")
								deliver(cancel)
								if not carrying() then K.Delivered += 1 end
							end)
							while K.alive and g == gen.steal do
								task.wait(0.1 + math.random() * 0.1)
								if K.Fleeing then
									task.wait(0.8)
								else K.act(cancel, CTN_NO_VIRTUALIZE(function()
								if carrying() then
									bringHome()
								elseif not inDim() then
									say("Auto Steal: entering the dimension")
									K.enter(cancel, "tween")
									task.wait(1.5)
								else
									local list = K.eggList()
									local target = list[1]
									if K.Pinned then
										for _, e in ipairs(list) do
											if e.prompt == K.Pinned then target = e break end
										end
										if not target or target.prompt ~= K.Pinned then K.Pinned = nil end
									end
									K.TargetRare = target ~= nil and S.RareChase == true and target.value ~= nil and target.value >= (tonumber(S.RareMin) or 0)
									if not target then
										say("Auto Steal: no pickable egg right now")
										task.wait(1)
									else
										say("Going for " .. target.name .. (target.value and (" (" .. fmt(target.value) .. ")") or ""))
										K.PickPos = target.pos
										local pr = target.prompt
										local reach = math.max(3, math.min(pr.MaxActivationDistance or 10, 10) - 2)
										if approach(target.pos, reach, function() return not cancel() and inDim() and pr.Parent ~= nil and not K.Fleeing end) then
											for _ = 1, 3 do
												if cancel() or carrying() then break end
												if typeof(fireproximityprompt) == "function" then pcall(fireproximityprompt, pr) end
												local t0 = os.clock()
												while not carrying() and not cancel() and os.clock() - t0 < 0.8 do RunService.Heartbeat:Wait() end
											end
											if carrying() and not cancel() then bringHome() end
										end
									end
								end
								end))
								end
							end
						end)
					end
					local function candy()
						local l = chain(PG, "HalloweenDimensionEggUI", "Main", "CurrencyHolder", "QuantityLabel")
						return l and l:IsA("TextLabel") and numberOf(l.Text) or nil
					end
					K.candy = candy
					local sleepFor = CTN_JIT(function(sec, ok)
						local t0 = os.clock()
						while os.clock() - t0 < sec and ok() do task.wait(0.1) end
						return ok()
					end)

					local function questState()
						local gui = PG:FindFirstChild("GhostDogQuestUI")
						if not gui then return nil end
						local obj = chain(gui, "Objective", "Text")
						if shownDeep(obj) then return obj.Text end
						for _, d in ipairs(gui:GetDescendants()) do
							if d:IsA("TextLabel") and shownDeep(d) then
								local t = string.lower(d.Text)
								if string.find(t, "lost things", 1, true) or string.find(t, "follow echo", 1, true) then return d.Text end
							end
						end
						return nil
					end
					K.questState = questState
					local lastClose = -10
					local function closeEchoDialog()
						if os.clock() - lastClose < 3 then return false end
						local frame = chain(PG, "DogsMemoriesFrame", "Frame")
						if not shownDeep(frame) then return false end
						local b = chain(frame, "Close")
						if b and b:IsA("GuiButton") and typeof(firesignal) == "function" then
							lastClose = os.clock()
							pcall(firesignal, b.MouseButton1Click)
							pcall(firesignal, b.Activated)
							say("Echo: closed the memories window")
							return true
						end
						return false
					end

					local QUEST_BUTTONS = {
						{ "HUD", "GameHUD", "TrainNotification", "TrainStationAction" },
						{ "HUD", "TradmilHud", "TrainNotification", "TrainStationAction" },
						{ "TrainEventJourney", "Frame", "Station" },
						{ "GhostDogQuestOverlay", "Ticket", "Catch" },
						{ "DogsMemoriesFrame", "Frame", "Main", "TradeUp", "TradeButton" },
					}
					local TRAIN_BUTTONS = {
						{ "HUD", "GameHUD", "TrainNotification", "TrainStationAction" },
						{ "HUD", "TradmilHud", "TrainNotification", "TrainStationAction" },
					}
					local TICKET_BUTTONS = {
						{ "GhostDogQuestOverlay", "Ticket", "Catch" },
					}
					local clickLoop = CTN_JIT(function(key, list, on)
						gen[key] += 1
						if on ~= true then return end
						local g = gen[key]
						task.spawn(function()
							local lastClick = {}
							if typeof(firesignal) ~= "function" then
								say(key .. ": firesignal is not available, the game's button cannot be pressed")
								return
							end
							while K.alive and g == gen[key] do
								for i, path in ipairs(list) do
									local b = chain(PG, table.unpack(path))
									if b and b:IsA("GuiButton") and shownDeep(b) and (not b.AbsoluteSize or b.AbsoluteSize.X > 0) and os.clock() - (lastClick[i] or -10) >= 2 then
										lastClick[i] = os.clock()
										if typeof(firesignal) == "function" then
											pcall(firesignal, b.MouseButton1Click)
											pcall(firesignal, b.Activated)
											say("Clicked " .. path[#path])
										end
									end
								end
								task.wait(0.5)
							end
						end)
					end)
					function K.setClicks(on) clickLoop("clicks", QUEST_BUTTONS, on) end
					local function boardingPrompt()
						local list = {
							chain(workspace, "TrainBoardingPromptAnchor", "TrainBoardingMoving"),
							chain(workspace, "HalloweenDimension", "TrainStation", "TrainBoardingMarkers", "Anchor", "BoardingPrompt", "TrainBoard"),
						}
						for _, pr in ipairs(list) do
							if pr and pr:IsA("ProximityPrompt") and pr.Enabled then return pr end
						end
						return nil
					end
					local inDimTree = CTN_JIT(function(inst)
						local node = inst
						while node do
							if node.Name == "HalloweenDimension" then return true end
							node = node.Parent
						end
						return false
					end)
					local function trainReturnPrompt()
						local list = {
							chain(workspace, "TrainReturnPromptAnchor", "TrainReturn"),
							chain(workspace, "TrainEventAssets", "Map", "EventMarkers", "TownBounds", "ReturnExit", "TrainReturn"),
						}
						for _, pr in ipairs(list) do
							if pr and pr:IsA("ProximityPrompt") and pr.Enabled then return pr end
						end
						return list[1] and list[1]:IsA("ProximityPrompt") and list[1] or nil
					end
					local function vacuumPrompt()
						local p = chain(workspace, "TrainEventRuntime", "GhostVacuum", "Handle", "VacuumPickup", "GhostVacuumPickup")
						return p and p:IsA("ProximityPrompt") and p or nil
					end
					local function vacuumTool()
						local found
						pcall(function()
							for _, holder in ipairs({ lp.Character, lp.Backpack }) do
								if holder then
									for _, t in ipairs(holder:GetChildren()) do
										if t:IsA("Tool") and (string.find(string.lower(t.Name), "vacuum", 1, true) or t:GetAttribute("GhostVacuum") == true or t:GetAttribute("GhostBossVacuum") ~= nil) then found = t return end
									end
								end
							end
						end)
						return found
					end
					local huntGhost = CTN_NO_VIRTUALIZE(function(tool, cancel)
						local cam = workspace.CurrentCamera
						local function visuals()
							local folder, r = workspace:FindFirstChild("TrainGhostVisuals"), root()
							if not (folder and r) then return nil end
							local best, bestScore
							for _, m in ipairs(folder:GetChildren()) do
								local p = m:GetAttribute("TrainGhost") and posOf(m)
								if p then
									local d = (p - r.Position).Magnitude
									local tier = string.find(m.Name, "Vengeful", 1, true) and 3 or string.find(m.Name, "Haunted", 1, true) and 2 or 1
									local score = S.GhostTarget == "Closest" and -d or tier * 100000 - d
									if not bestScore or score > bestScore then
										best, bestScore = { pos = p, tier = m.Name, progress = math.clamp(tonumber(m:GetAttribute("ServerCaptureProgress")) or 0, 0, 1) }, score
									end
								end
							end
							return best
						end
						local function standoff(t) return (t.progress or 0) >= 0.75 and 7 or (t.progress or 0) >= 0.5 and 10 or 15 end
						local function nearest()
							local v = visuals()
							if v then return v end
							local gh, r = K.Ghosts, root()
							if not (gh and r and os.clock() - gh.at < 3) then return nil end
							local best, bestD
							for _, x in ipairs(gh.list) do
								local d = (x.pos - r.Position).Magnitude
								if not bestD or d < bestD then best, bestD = x, d end
							end
							return best
						end
						local target = nearest()
						if not target then return end
						say("Town: " .. tostring(target.tier or "ghost") .. " - closing in")
						flyPath(target.pos + Vector3.new(0, 3, 0), standoff(target), function() return not cancel() and K.inTown() end)
						local tEnd, activated = os.clock() + 6 + math.random() * 2, false
						while not cancel() and K.inTown() and os.clock() < tEnd and tool.Parent == lp.Character do
							target = nearest()
							local r = root()
							if not (target and r) then break end
							local d = (target.pos - r.Position).Magnitude
							if d > standoff(target) + 7 then steerTo(r, target.pos + Vector3.new(0, 3, 0), 8, 1 - 0.9 * (target.progress or 0)) else r.AssemblyLinearVelocity = Vector3.zero end
							if cam then pcall(function() cam.CFrame = CFrame.lookAt(cam.CFrame.Position, target.pos) end) end
							if not activated and d <= standoff(target) + 9 then
								activated = true
								task.wait(0.15 + math.random() * 0.25)
								pcall(tool.Activate, tool)
								say("Town: vacuum on " .. tostring(target.tier or "ghost"))
							end
							RunService.RenderStepped:Wait()
						end
						restoreControl()
						local h = hum()
						if h then pcall(function() h:UnequipTools() end) end
						task.wait(0.4 + math.random() * 0.4)
					end)
					function K.setBoard(on)
						clickLoop("board", TRAIN_BUTTONS, on)
						gen.boardP += 1
						if on ~= true then return end
						local g = gen.boardP
						task.spawn(function()
							local arrived
							while K.alive and g == gen.boardP do
								task.wait(1.5 + math.random())
								local function cancel() return not (K.alive and g == gen.boardP) end
								local ret = trainReturnPrompt()
								local r = root()
								local rp = ret and posOf(ret.Parent)
								if not (rp and r and (rp - r.Position).Magnitude < 900) or K.onTrain() then
									arrived = nil
								else
									arrived = arrived or os.clock()
									if ret.Enabled and os.clock() - arrived >= (tonumber(S.TrainStay) or 90) then
										say("Board: staying time is over, using Return to Halloween")
										K.act(cancel, function()
											K.goPrompt(trainReturnPrompt, "Return to Halloween", false, 900, cancel)
										end, true)
										arrived = nil
									end
								end
							end
						end)
						task.spawn(function()
							local lastVac, lastSay = -100, {}
							local function tip(key, text)
								if os.clock() - (lastSay[key] or -100) > 25 then lastSay[key] = os.clock() say(text) end
							end
							while K.alive and g == gen.boardP do
								task.wait(0.4 + math.random() * 0.3)
								local function cancel() return not (K.alive and g == gen.boardP) end
								if K.inTown() and not K.onTrain() and not K.Fleeing then
									local tool = vacuumTool()
									if not tool then
										local pr = vacuumPrompt()
										if pr and pr.Enabled and os.clock() - lastVac > 6 then
											lastVac = os.clock()
											K.act(cancel, function() K.goPrompt(vacuumPrompt, "the Ghost Vacuum", false, 900, cancel) end, true)
										else
											tip("vac", "Town: waiting for the Ghost Vacuum prompt to be enabled")
										end
									else
										local h = hum()
										if h and tool.Parent ~= lp.Character then pcall(function() h:EquipTool(tool) end) task.wait(0.3 + math.random() * 0.3) end
										local gh = K.Ghosts
										if gh and #gh.list > 0 and os.clock() - gh.at < 3 and tool.Parent == lp.Character then
											K.act(cancel, function() huntGhost(tool, cancel) end, true)
										else
											tip("ghost", "Town: no ghost around right now")
										end
									end
								end
							end
						end)
						task.spawn(function()
							local lastTry, lastSay = -100, -100
							while K.alive and g == gen.boardP do
								task.wait(1 + math.random() * 0.5)
								local function cancel() return not (K.alive and g == gen.boardP) end
								local pr = boardingPrompt()
								local riding = shownDeep(chain(PG, "TrainEventJourney", "Frame"))
								if pr and not riding and not K.Fleeing and os.clock() - lastTry > 6 then
									lastTry = os.clock()
									K.act(cancel, function()
										local target = boardingPrompt()
										if not target then return end
										if inDimTree(target) and not inDim() then
											say("Board: the station is in the Halloween dimension, going in")
											if not K.enter(cancel, "tween") then return end
										end
										K.goPrompt(function() return boardingPrompt() end, "the Phantom Express", false, 6000, cancel)
									end)
								elseif not pr and os.clock() - lastSay > 30 then
									lastSay = os.clock()
									if shownDeep(chain(PG, "HUD", "GameHUD", "TrainNotification")) or shownDeep(chain(PG, "HUD", "TradmilHud", "TrainNotification")) then
										say("Board: the arrival banner is up but no enabled boarding prompt is loaded here (the station streams in when you are close)")
									end
								end
							end
						end)
					end
					function K.setTicket(on) K.setEcho(on); clickLoop("ticket", TICKET_BUTTONS, on) end
					local QUEST_FARMS = {
						["Phantom Board"] = function(on) K.setBoard(on) end,
						["Shooting Star"] = function(on) K.setStar(on) end,
						["Quest Helpers"] = function(on) K.setHelpers(on) end,
					}
					K.QUEST_FARMS = { "Phantom Board", "Shooting Star", "Quest Helpers" }
					function K.setQuest(on, picked)
						on = on == true
						K.setTicket(on)
						local names = { "Echo quest" }
						for name, farm in pairs(QUEST_FARMS) do
							local run = on and type(picked) == "table" and picked[name] == true
							farm(run)
							if run then names[#names + 1] = name end
						end
						if on then say("Auto Echo Quest: " .. table.concat(names, ", ")) end
					end
					function K.setFull(on)
						gen.full += 1
						if on ~= true then return end
						local g = gen.full
						task.spawn(function()
							local was = false
							while K.alive and g == gen.full do
								task.wait(2)
								local l = chain(PG, "BackpackGui", "Backpack", "Main", "Inventory", "Capacity")
								local txt = l and (l:IsA("TextLabel") or l:IsA("TextButton")) and string.gsub(l.Text, ",", "") or nil
								local a, b
								if txt then a, b = string.match(txt, "(%d+)%s*/%s*(%d+)") end
								local full = a ~= nil and tonumber(b) > 0 and tonumber(a) >= tonumber(b)
								if full and not was and env.notify then pcall(env.notify, "Halloween", "Backpack full (" .. tostring(l.Text) .. ")") end
								was = full
							end
						end)
					end

					local firePromptsNear = CTN_NO_VIRTUALIZE(function(pos, radius)
						local fired = 0
						if typeof(fireproximityprompt) ~= "function" or type(workspace.GetPartBoundsInRadius) ~= "function" then return 0 end
						local ok, parts = pcall(workspace.GetPartBoundsInRadius, workspace, pos, radius)
						if not ok or type(parts) ~= "table" then return 0 end
						local seen, list = {}, {}
						for _, part in ipairs(parts) do
							local pr = part:FindFirstChildWhichIsA("ProximityPrompt", true)
							if pr and pr.Enabled and not seen[pr] then
								seen[pr] = true
								list[#list + 1] = pr
							end
						end
						local r = root()
						if r then
							table.sort(list, function(a, b)
								local pa, pb = posOf(a.Parent), posOf(b.Parent)
								return (pa and (pa - r.Position).Magnitude or 1e9) < (pb and (pb - r.Position).Magnitude or 1e9)
							end)
						end
						for i = 1, math.min(#list, 3) do
							if usePrompt(list[i]) then fired += 1 end
						end
						return fired
					end)
					K.firePromptsNear = firePromptsNear

					local starReach = CTN_NO_VIRTUALIZE(function()
						local reach = 18
						pcall(function()
							local m = chain(ReplicatedStorage, "Shared", "Flags", "ShootingStarFlags")
							local t = m and require(m)
							local v = t and t.CatchReachStuds and t.CatchReachStuds.Value
							if tonumber(v) then reach = tonumber(v) end
						end)
						return math.clamp(reach - 5, 5, 14)
					end)
					function K.setStar(on)
						gen.star += 1
						if on ~= true then return end
						local g = gen.star
						task.spawn(function()
							local doneAt, askAt = -1, 0
							if S.StarMode ~= "Bat" then K.askStar() end
							while K.alive and g == gen.star do
								task.wait(0.5)
								local pos, at = K.StarPos, K.StarAt
								local pl = K.StarPayload
								if S.StarMode ~= "Bat" and not pl and os.clock() >= askAt then
									askAt = os.clock() + 20
									K.askStar()
									pl = K.StarPayload
								end
								if S.StarMode ~= "Bat" and pl and pl.Id ~= nil and networking:FindFirstChild("RE/ShootingStar/Hold") and not K.Fleeing then
									K.act(function() return not (K.alive and g == gen.star) end, function()
										K.holdStar(pl, function() return K.alive and g == gen.star end)
									end)
									task.wait(1)
								elseif pos and at and at ~= doneAt and os.clock() - at < 300 and not K.Fleeing then K.act(function() return not (K.alive and g == gen.star) end, CTN_NO_VIRTUALIZE(function()
									say("Auto Star: flying to the shooting star")
									if flyPath(pos + Vector3.new(0, 2, 0), 6, function() return K.alive and g == gen.star and K.StarPos ~= nil end) then
										local n = firePromptsNear(pos, 20)
										say("Auto Star: used " .. n .. " prompt(s), now hitting it")
										local bat = findBat()
										if bat and equip(bat) then
											task.wait(0.3 + math.random() * 0.5)
											local reach = starReach()
											local tEnd, lastSw, swGap = os.clock() + 45, -1, 0.82
											while K.alive and g == gen.star and K.StarPos ~= nil and os.clock() < tEnd do
												local sp, r = K.StarPos, root()
												if sp and r then
													if (sp - r.Position).Magnitude > reach then
														steerTo(r, sp + Vector3.new(0, 2, 0), 8)
													else
														r.AssemblyLinearVelocity = Vector3.zero
														if os.clock() - lastSw >= swGap and bat:GetAttribute("CooldownActive") ~= true then
															lastSw = os.clock()
															swGap = 0.82 + math.random() * 0.25
															r.CFrame = CFrame.lookAt(r.Position, Vector3.new(sp.X, r.Position.Y, sp.Z))
															pcall(bat.Activate, bat)
														end
													end
												end
												local prog = chain(PG, "ShootingStarUI", "Objective", "BarHolder", "Progress")
												if prog and prog:IsA("TextLabel") and string.find(prog.Text, "3/3", 1, true) then break end
												RunService.Heartbeat:Wait()
											end
											restoreControl()
										end
										doneAt = at
									end
								end)) end
							end
						end)
					end

					local depositCache = { at = -100, pr = nil }
					local findDeposit = CTN_NO_VIRTUALIZE(function()
						if os.clock() - depositCache.at < 20 then return depositCache.pr end
						depositCache.at, depositCache.pr = os.clock(), nil
						local dim = workspace:FindFirstChild("HalloweenDimension")
						if not dim then return nil end
						local n = 0
						for _, d in ipairs(dim:GetDescendants()) do
							n += 1
							if n % 3000 == 0 then task.wait() end
							if d:IsA("ProximityPrompt") and d.Enabled then
								local t = string.lower(tostring(d.ActionText) .. " " .. tostring(d.ObjectText))
								if (string.find(t, "deposit", 1, true) or string.find(t, "return", 1, true) or string.find(t, "altar", 1, true) or string.find(t, "pumpkin", 1, true))
									and not string.find(t, "egg", 1, true) then
									depositCache.pr = d
									break
								end
							end
						end
						return depositCache.pr
					end)
					function K.setPumpkin(on)
						gen.pumpkin += 1
						if on ~= true then return end
						local g = gen.pumpkin
						task.spawn(function()
							local collected = 0
							local tried, scanAt, found, lastWait = {}, -10, {}, os.clock()
							local function pumpkinPrompt()
								if os.clock() - scanAt >= 4 then
									scanAt, found = os.clock(), {}
									local dim = workspace:FindFirstChild("HalloweenDimension")
									local listed = {}
									local runaway = dim and dim:FindFirstChild("RunawayPumpkins")
									if runaway then
										for _, d in ipairs(runaway:GetDescendants()) do
											if d:IsA("ProximityPrompt") and d.Enabled then found[#found + 1] = d; listed[d] = true end
										end
									end
									if dim then
										for _, d in ipairs(dim:GetDescendants()) do
											if d:IsA("ProximityPrompt") and d.Enabled and not listed[d] then
												local par = d.Parent
												local label = string.lower((d.ObjectText or "") .. " " .. (d.ActionText or "") .. " " .. (par and par.Name or "") .. " " .. (par and par.Parent and par.Parent.Name or ""))
												if string.find(label, "pumpkin", 1, true) and not (string.find(label, "deposit", 1, true) or string.find(label, "return", 1, true)
													or string.find(label, "altar", 1, true) or string.find(label, "egg", 1, true)) then
													found[#found + 1] = d
												end
											end
										end
									end
								end
								local r, best, bestD = root(), nil, nil
								for _, pr in ipairs(found) do
									local pos = pr.Parent and pr.Parent.Parent and posOf(pr.Parent)
									if pos and (tried[pr] or 0) < 5 then
										local dist = r and (pos - r.Position).Magnitude or 0
										if not bestD or dist < bestD then best, bestD = pr, dist end
									end
								end
								return best
							end
							while K.alive and g == gen.pumpkin do
								task.wait(0.4)
								local d = K.PumpkinDrops
								local fbPr = (not (d and #d.list > 0)) and inDim() and not K.Fleeing and pumpkinPrompt() or nil
								if K.Fleeing then
								elseif (d and #d.list > 0 and os.clock() - d.at < 90 and inDim()) or fbPr or (collected > 0 and inDim() and not (d and #d.list > 0)) then K.act(function() return not (K.alive and g == gen.pumpkin) end, function()
								d = K.PumpkinDrops
								fbPr = (not (d and #d.list > 0)) and inDim() and not K.Fleeing and pumpkinPrompt() or nil
								if fbPr then
									tried[fbPr] = (tried[fbPr] or 0) + 1
									local runawayPumpkin = fbPr.Name == "CatchPrompt"
									say("Auto Pumpkin: " .. (runawayPumpkin and "catching " or "picking up ") .. (fbPr.ObjectText ~= "" and fbPr.ObjectText or fbPr.Parent.Name))
									local alive = function() return K.alive and g == gen.pumpkin and inDim() end
									for _ = 1, 6 do
										if not (alive() and fbPr.Parent and fbPr.Enabled) then break end
										local at = posOf(fbPr.Parent)
										if not at then break end
										flyPath(at + Vector3.new(0, 1.5, 0), 2.5, alive)
										local r, now = root(), posOf(fbPr.Parent)
										if r and now and (now - r.Position).Magnitude <= (tonumber(fbPr.MaxActivationDistance) or 10) + 2 and usePrompt(fbPr) then
											if runawayPumpkin then K.Caught = (K.Caught or 0) + 1 else collected += 1 end
											break
										end
									end
								elseif d and #d.list > 0 and os.clock() - d.at < 90 and inDim() and not K.Fleeing then
									local r = root()
									local bi, bd
									for i, p in ipairs(d.list) do
										local dist = r and (p - r.Position).Magnitude or 0
										if not bd or dist < bd then bi, bd = i, dist end
									end
									local p = table.remove(d.list, bi)
									say("Auto Pumpkin: " .. #d.list .. " drop(s) left")
									if flyPath(p + Vector3.new(0, 1.5, 0), 2.5, function() return K.alive and g == gen.pumpkin and inDim() end) then
										firePromptsNear(p, 10)
										collected += 1
									end
								elseif collected > 0 and inDim() and not K.Fleeing and not (d and #d.list > 0) then
									local ok = K.goPrompt(findDeposit, "the pumpkin altar", true, nil, function() return not (K.alive and g == gen.pumpkin) end)
									say(ok and ("Auto Pumpkin: handed in " .. collected .. " pumpkin(s)") or "Auto Pumpkin: could not find the altar prompt (hand them in yourself)")
									collected = 0
								end
								end) end
								if os.clock() - lastWait > 25 then
									lastWait = os.clock()
									if not (d and #d.list > 0) and not fbPr and collected == 0 then
										say("Auto Pumpkin: nothing to pick up" .. (inDim() and "" or " (pumpkins are only followed inside the Halloween dimension)")
											.. (shownDeep(chain(PG, "ReturnPumpkinsHUDTimer")) and " - the Return Pumpkins event is on screen" or ""))
									end
								end
							end
						end)
					end

					local function pumpkinEventOn()
						if workspace:GetAttribute("HalloweenWorldEvent") ~= "PumpkinMoon" then return false end
						local ends = tonumber(workspace:GetAttribute("HalloweenWorldEventEndsAt"))
						return ends == nil or ends > workspace:GetServerTimeNow()
					end
					local pumpkinCarried = CTN_NO_VIRTUALIZE(function() return lp:GetAttribute("HalloweenPumpkinCarrying") == true end)
					local function nearestRunaway()
						local folder = chain(workspace, "HalloweenDimension", "RunawayPumpkins")
						local r = root()
						if not folder or not r then return nil end
						local best, bestDist
						for _, d in ipairs(folder:GetDescendants()) do
							if d:IsA("ProximityPrompt") and d.Enabled then
								local pos = posOf(d.Parent)
								local dist = pos and (pos - r.Position).Magnitude
								if dist and (not bestDist or dist < bestDist) then best, bestDist = d, dist end
							end
						end
						return best
					end
					function K.setPumpkinReturn(on)
						gen.pumpkinReturn += 1
						if on ~= true then return end
						local g = gen.pumpkinReturn
						local stopped = CTN_NO_VIRTUALIZE(function() return not (K.alive and g == gen.pumpkinReturn) end)
						local chase = CTN_NO_VIRTUALIZE(function(pr)
							local function alive() return not stopped() and inDim() and pr.Parent ~= nil and pr.Enabled and not K.Fleeing and not pumpkinCarried() end
							local reach = math.max(3, math.min(tonumber(pr.MaxActivationDistance) or 10, 12) - 2)
							local t0, fireAt = os.clock(), nil
							local start = S.GoMethod == "Hop" and posOf(pr.Parent)
							if start then flyPath(start + Vector3.new(0, 1.5, 0), reach, alive, 10) end
							while alive() and os.clock() - t0 < 25 do
								local r, pos = root(), posOf(pr.Parent)
								if not r or not pos then break end
								if steerTo(r, pos + Vector3.new(0, 1.5, 0), 10) <= reach then
									fireAt = fireAt or os.clock() + math.clamp(tonumber(pr.HoldDuration) or 0, 0, 3) * (1.05 + math.random() * 0.1) + 0.15 + math.random() * 0.3
									if os.clock() >= fireAt then
										pcall(fireproximityprompt, pr)
										task.wait(0.6)
										if pumpkinCarried() then break end
										fireAt = nil
									end
								else
									fireAt = nil
								end
								RunService.Heartbeat:Wait()
							end
							restoreControl()
							return pumpkinCarried()
						end)
						task.spawn(function()
							while not stopped() do
								task.wait(0.4)
								if K.Fleeing or not pumpkinEventOn() or typeof(fireproximityprompt) ~= "function" then
									task.wait(1)
								elseif not inDim() then
									if not carrying() then
										say("Auto Return Pumpkin: the event is on, entering the dimension")
										K.act(stopped, function() K.enter(stopped) end)
									end
									task.wait(2)
								else K.act(stopped, function()
									if pumpkinCarried() then
										local dep = chain(workspace, "HalloweenDimension", "Altar", "PumpkinDeposit")
										if not dep or not dep:IsA("BasePart") then say("Auto Return Pumpkin: deposit area not found") task.wait(2) return end
										say("Auto Return Pumpkin: carrying a pumpkin to the deposit area")
										flyPath(dep.Position, 4, function() return not stopped() and inDim() and pumpkinCarried() and not K.Fleeing end)
										local t0 = os.clock()
										while not stopped() and pumpkinCarried() and os.clock() - t0 < 6 do task.wait(0.2) end
										if pumpkinCarried() then
											say("Auto Return Pumpkin: the deposit did not register")
										else
											K.Returned = (K.Returned or 0) + 1
											say("Auto Return Pumpkin: returned " .. K.Returned)
										end
										restoreControl()
										return
									end
									local pr = nearestRunaway()
									if not pr then say("Auto Return Pumpkin: waiting for a walking pumpkin") task.wait(0.8) return end
									say("Auto Return Pumpkin: chasing a pumpkin")
									chase(pr)
								end) end
							end
						end)
					end

					function K.setRound(on)
						gen.round += 1
						if on ~= true then return end
						local g = gen.round
						task.spawn(function()
							local nextAt = 0
							while K.alive and g == gen.round do
								task.wait(0.5)
								if os.clock() >= nextAt and not K.Fleeing and not K.inTown() then
									nextAt = os.clock() + (tonumber(S.RoundEvery) or 120)
									local stopped = function() return not (K.alive and g == gen.round) end
									if inDim() then
										if not questState() and chain(workspace, "GhostDog") then K.talkEcho(stopped) end
									else
										K.talkStarHandler(stopped)
									end
								end
							end
						end)
					end
					function K.setOpenEgg(on)
						gen.openEgg += 1
						if on ~= true then return end
						local g = gen.openEgg
						task.spawn(function()
							while K.alive and g == gen.openEgg do
								if not inDim() and not K.Fleeing and not carrying() then
									local function stopped() return not (K.alive and g == gen.openEgg) end
									K.act(stopped, function() K.openHalloweenEgg(stopped) end)
								end
								sleepFor(8, function() return K.alive and g == gen.openEgg end)
							end
						end)
					end
					function K.goBossPortal()
						local pos = posOf(chain(workspace, "HalloweenDimension", "BossPortal"))
						if not inDim() or not pos then say("Enter the dimension first", true) return false end
						return flyPath(pos + Vector3.new(0, 3, 0), 6, function() return K.alive end)
					end
					function K.openSoulShop(cancel)
						return K.goPrompt(function()
							local assets = workspace:FindFirstChild("TrainEventAssets")
							if not assets then return nil end
							local best
							for _, name in ipairs({ "ShopPrompt", "ProximityPrompt" }) do
								local holder = assets:FindFirstChild(name, true)
								local pr = holder and (holder:IsA("ProximityPrompt") and holder or holder:FindFirstChildOfClass("ProximityPrompt"))
								if pr and (pr.ActionText == "Trade Souls" or pr:GetAttribute("TrainEventAction") == "OpenSoulShop" or holder:GetAttribute("TrainEventAction") == "OpenSoulShop") then
									if pr.Enabled then return pr end
									best = best or pr
								end
							end
							return best
						end, "the Soul shop", false, nil, cancel)
					end

					K.Calls = {}
					local saveData = CTN_JIT(function()
						if not env.save then return nil end
						local ok, d = pcall(env.save)
						return ok and type(d) == "table" and d or nil
					end)
					K.saveData = saveData
					local logCall = CTN_NO_VIRTUALIZE(function(kind, name, pack, ok, a, b)
						local args = {}
						for i = 1, pack.n do args[i] = ser(pack[i]) end
						local c = K.Calls
						c[#c + 1] = string.format("%7.1f %s %s(%s) -> %s %s %s", os.clock() % 100000, kind, name, table.concat(args, ", "), tostring(ok), ser(a), ser(b))
						if #c > 40 then table.remove(c, 1) end
					end)
					local invoke = CTN_NO_VIRTUALIZE(function(name, ...)
						local r = networking and networking:FindFirstChild(name)
						if not (r and r:IsA("RemoteFunction")) then return false, nil, "missing " .. name end
						local pack = table.pack(...)
						local ok, a, b = pcall(r.InvokeServer, r, ...)
						logCall("RF", name, pack, ok, a, b)
						return ok, a, b
					end)
					local fireRemote = CTN_NO_VIRTUALIZE(function(name, ...)
						local r = networking and networking:FindFirstChild(name)
						if not (r and r:IsA("RemoteEvent")) then return false end
						local pack = table.pack(...)
						local ok = pcall(function() r:FireServer(table.unpack(pack, 1, pack.n)) end)
						logCall("RE", name, pack, ok)
						return ok
					end)
					K.invoke, K.fireRemote = invoke, fireRemote

					function K.setBuy(on)
						gen.buy += 1
						if on ~= true then return end
						local g = gen.buy
						K.Bought = K.Bought or 0
						task.spawn(function()
							local nextAt = 0
							while K.alive and g == gen.buy do
								task.wait(1)
								if os.clock() >= nextAt and not K.Fleeing then
									nextAt = os.clock() + 5
									local okp, price = pcall(function() return require(ReplicatedStorage.Data.HalloweenDimensionEgg).Price end)
									price = okp and tonumber(price) or 2250
									local data = saveData()
									local have = tonumber(data and data.HalloweenTokens) or candy() or 0
									if have < price then
										say(string.format("Egg shop: %s of %s candy corn", fmt(have), fmt(price)))
									else
										local ok, res, info = invoke("RF/HalloweenDimension/AskBuyEgg")
										if ok and res == true then
											K.Bought += 1
											say("Egg shop: bought a Halloween Dimension egg (" .. K.Bought .. ")")
											if env.notify then pcall(env.notify, "Halloween", "Bought a Halloween Dimension egg") end
										else
											nextAt = os.clock() + 30
											say("Egg shop: refused (" .. tostring(info or res or "no answer") .. ")")
										end
									end
								end
							end
						end)
					end

					function K.tradeSouls(cancel)
						local traded = 0
						for _ = 1, 200 do
							if cancel and cancel() then break end
							local st = K.TrainState
							if not (st and st.canTrade == true and (st.souls or 0) >= (st.cost or math.huge)) then break end
							local ok, res, info = invoke("RF/TrainEvent/Action", "TradeSouls", st.cost)
							if not (ok and res) then
								say("Souls: the shop refused (" .. tostring(info or res or "no answer") .. ")")
								break
							end
							traded += 1
							local shop = type(info) == "table" and (info.SoulShop or (info.Souls ~= nil and info)) or nil
							if type(shop) == "table" and shop.Souls ~= nil then
								st.souls, st.cost, st.canTrade = tonumber(shop.Souls) or st.souls, tonumber(shop.Cost) or st.cost, shop.CanTrade == true
							else
								st.souls = (st.souls or 0) - (st.cost or 0)
							end
							task.wait(0.3 + math.random() * 0.2)
						end
						if traded > 0 then
							K.Traded = (K.Traded or 0) + traded
							say("Souls: traded " .. traded .. " time(s)")
						end
						return traded
					end
					function K.setSouls(on)
						gen.souls += 1
						if on ~= true then return end
						local g = gen.souls
						task.spawn(function()
							local function cancel() return not (K.alive and g == gen.souls) end
							local lastShop = -100
							while not cancel() do
								task.wait(2 + math.random())
								local st = K.TrainState
								if K.inTown() and not K.onTrain() and st and st.canTrade == true and (st.souls or 0) >= (st.cost or math.huge) and os.clock() - lastShop > 20 then
									lastShop = os.clock()
									K.act(cancel, function()
										say("Souls: going to the Soul shop")
										K.openSoulShop(cancel)
										invoke("RF/TrainEvent/Action", "OpenSoulShop")
										K.tradeSouls(cancel)
									end, true)
								end
							end
						end)
					end

					local bossState = CTN_NO_VIRTUALIZE(function()
						local s = ReplicatedStorage:FindFirstChild("GhostBossState")
						if not s then return nil end
						local phase = s:GetAttribute("Phase")
						if s:GetAttribute("BossId") ~= "" and (phase == "Alive" or phase == "Spawning") and s:GetAttribute("Realm") == "Town" then return s end
						return nil
					end)
					function K.setGhouler(on)
						gen.ghoul += 1
						if on ~= true then return end
						local g = gen.ghoul
						task.spawn(function()
							local cancel = CTN_NO_VIRTUALIZE(function() return not (K.alive and g == gen.ghoul) end)
							local lastTip = -100
							while not cancel() do
								task.wait(0.5 + math.random() * 0.3)
								local boss = bossState()
								if K.inTown() and boss and not K.onTrain() and not K.Fleeing then
									local tool = vacuumTool()
									if not tool then
										if os.clock() - lastTip > 25 then lastTip = os.clock() say("Ghouler: take the Ghost Vacuum first (Auto Quest > Phantom Board does it)") end
									else
										K.act(cancel, CTN_NO_VIRTUALIZE(function()
											local h = hum()
											if h and tool.Parent ~= lp.Character then pcall(function() h:EquipTool(tool) end) task.wait(0.3 + math.random() * 0.3) end
											say("Ghouler: sucking the boss")
											local tEnd, lastSuck = os.clock() + 25, 0
											while not cancel() and K.inTown() and bossState() == boss and os.clock() < tEnd do
												local ground, r = boss:GetAttribute("Ground"), root()
												if typeof(ground) ~= "Vector3" or not r then break end
												local vel = boss:GetAttribute("Velocity")
												local movedAt = tonumber(boss:GetAttribute("MovedAt")) or workspace:GetServerTimeNow()
												if typeof(vel) == "Vector3" then ground = ground + vel * math.clamp(workspace:GetServerTimeNow() - movedAt, 0, 0.3) end
												local away = Vector3.new(r.Position.X - ground.X, 0, r.Position.Z - ground.Z)
												local want = ground + (away.Magnitude > 0.5 and away.Unit or Vector3.new(1, 0, 0)) * 42 + Vector3.new(0, 3, 0)
												steerTo(r, want, 6, 0.6)
												r.CFrame = CFrame.lookAt(r.Position, Vector3.new(ground.X, r.Position.Y, ground.Z))
												if os.clock() - lastSuck >= 0.25 then
													lastSuck = os.clock()
													local dir = ground + Vector3.new(0, 8, 0) - r.Position
													fireRemote("RE/GhostBoss/Suction", true, dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1))
												end
												RunService.Heartbeat:Wait()
											end
											fireRemote("RE/GhostBoss/Suction", false)
											restoreControl()
										end), true)
									end
								end
							end
						end)
					end

					local questMarker = CTN_NO_VIRTUALIZE(function(name)
						local m = chain(workspace, "HalloweenDimension", "GhostDogQuest", "Markers", name)
						return m and m:IsA("BasePart") and m or nil
					end)
					local flagOf = CTN_NO_VIRTUALIZE(function(module, name)
						local ok, v = pcall(function() return require(ReplicatedStorage.Shared.Flags[module])[name]:Get() end)
						return ok and v or nil
					end)
					local hasRod = CTN_NO_VIRTUALIZE(function()
						for _, holder in ipairs({ lp.Character, lp.Backpack }) do
							if holder then
								for _, t in ipairs(holder:GetChildren()) do
									if t:IsA("Tool") and t:GetAttribute("GhostDogRod") == true then return t end
								end
							end
						end
						return nil
					end)
					local questStage = CTN_JIT(function()
						local d = saveData()
						local q = d and d.GhostDogQuest
						return type(q) == "table" and tonumber(q.Stage) or nil
					end)
					K.questChase = CTN_NO_VIRTUALIZE(function(seed, seconds, live)
						local okm, data = pcall(function() return require(ReplicatedStorage.Data.GhostDogQuest) end)
						local function frame(d)
							local ok, cf = pcall(data.ChaseFrame, seed, d)
							return ok and typeof(cf) == "CFrame" and cf or nil
						end
						if not (okm and type(data) == "table" and frame(0)) then return false end
						K.Chasing = true
						say("Echo: underwater chase")
						local tilt = CFrame.Angles(-1.2566, 0, 0)
						local ok, claimed = pcall(function()
							local t0 = os.clock()
							while live() and os.clock() - t0 < 8 do
								local r, f0 = root(), frame(0)
								if r and f0 and (r.Position - f0.Position).Magnitude < 40 then break end
								task.wait(0.1)
							end
							local h = hum()
							if h then h.PlatformStand = true end
							local tHold = os.clock() + 4
							while live() and os.clock() < tHold do
								local r, f0 = root(), frame(0)
								if r and f0 then r.CFrame = f0 * tilt end
								RunService.Heartbeat:Wait()
							end
							local speed = tonumber(flagOf("GhostDogQuestFlags", "ChaseSpeed")) or 58
							local total, tStart = seconds * speed, os.clock()
							while live() and lp:GetAttribute("GhostDogChase") ~= nil do
								local d = math.min((os.clock() - tStart) * speed, total)
								local r, f = root(), frame(d)
								if r and f then
									r.CFrame = f * tilt
									r.AssemblyLinearVelocity = Vector3.zero
								end
								if d >= total then break end
								RunService.Heartbeat:Wait()
							end
							local got = false
							for i = 1, 8 do
								if not live() then break end
								local okc, res = invoke("RF/GhostDogQuest/Claim")
								if okc and res == true then got = true break end
								if i == 4 then
									local t1 = os.clock() + 5
									while live() and os.clock() < t1 do
										local r, f = root(), frame(total)
										if r and f then r.CFrame = f * tilt end
										RunService.Heartbeat:Wait()
									end
								else
									task.wait(0.7)
								end
							end
							if live() then task.wait(got and 3 or 0.5) end
							for _ = 1, 3 do
								if not live() then break end
								local oks, res = invoke("RF/GhostDogQuest/Surface")
								if oks and res == true then break end
								task.wait(0.5)
							end
							local t2 = os.clock() + 6
							while live() and os.clock() < t2 do
								local r, spot = root(), questMarker("ReturnSpot")
								if not spot or (r and (r.Position - spot.Position).Magnitude < 25) then break end
								task.wait(0.2)
							end
							return got
						end)
						local h = hum()
						if h then h.PlatformStand = false end
						invoke("RF/GhostDogQuest/Abort")
						K.Chasing = false
						restoreControl()
						if not ok then say("Echo: chase error " .. tostring(claimed)) end
						return ok and claimed == true
					end)
					K.castQuest = CTN_NO_VIRTUALIZE(function(live)
						local spot, target = questMarker("CastSpot"), questMarker("CastTarget")
						if not (spot and target) then say("Echo: the cast markers are not loaded here") return false end
						if not flyPath(spot.Position + Vector3.new(0, 3, 0), 4, live) then return false end
						local rod = hasRod()
						local h = hum()
						if rod and h and rod.Parent ~= lp.Character then pcall(function() h:EquipTool(rod) end) task.wait(0.4) end
						local charge = tonumber(flagOf("FishingFlags", "ChargeSeconds")) or 1.2
						fireRemote("RE/Fishing/Hold")
						local t0 = os.clock()
						while live() and os.clock() - t0 < charge do RunService.Heartbeat:Wait() end
						if not live() then fireRemote("RE/Fishing/Cancel") return false end
						local okc, cast = invoke("RF/Fishing/Cast", charge, target.Position)
						if not (okc and type(cast) == "table") then say("Echo: the cast was refused") return false end
						if cast.Mode ~= "Quest" then
							if cast.Id then fireRemote("RE/Fishing/Cancel", cast.Id) end
							say("Echo: this cast is not the quest cast")
							return false
						end
						task.wait((tonumber(cast.Wait) or 3) + 0.45)
						local okq, seed = invoke("RF/GhostDogQuest/Cast", cast.Id)
						if not (okq and type(seed) == "number") then
							invoke("RF/GhostDogQuest/Abort")
							say("Echo: the quest cast gave no chase")
							return false
						end
						local until1 = os.clock() + 3.5
						while live() and os.clock() < until1 do task.wait(0.1) end
						if not live() then invoke("RF/GhostDogQuest/Abort") return false end
						invoke("RF/GhostDogQuest/Dive")
						return K.questChase(seed, tonumber(flagOf("GhostDogQuestFlags", "ChaseSeconds")) or 50, live)
					end)
					function K.setChase(on)
						gen.chase += 1
						if on ~= true then return end
						local g = gen.chase
						task.spawn(function()
							local function live() return K.alive and g == gen.chase end
							local lastTry = -100
							while live() do
								task.wait(2 + math.random())
								if inDim() and not K.Fleeing and not K.inTown() and questStage() == 3 and hasRod() and os.clock() - lastTry > 20 then
									lastTry = os.clock()
									K.act(function() return not live() end, function()
										say("Echo: stage 3, casting at the ripples")
										K.castQuest(live)
									end)
								end
							end
						end)
					end

					local starPosition = CTN_NO_VIRTUALIZE(function(p)
						local c = workspace:FindFirstChild("ShootingStarClient")
						local b = c and c:FindFirstChild("Buddy")
						local rp = b and (b:FindFirstChild("RootPart") or b.PrimaryPart)
						if rp and rp:IsA("BasePart") then return rp.Position, nil end
						local now, leg = workspace:GetServerTimeNow(), p.Leg
						if type(leg) == "table" and typeof(leg.From) == "Vector3" and typeof(leg.To) == "Vector3" then
							local t0 = tonumber(leg.StartAt) or now
							local dur = (tonumber(leg.ArriveAt) or t0) - t0
							local f = dur > 0 and math.clamp((now - t0) / dur, 0, 1) or 1
							local d = leg.To - leg.From
							return leg.From:Lerp(leg.To, f), (f < 1 and d.Magnitude > 0.5) and Vector3.new(d.X, 0, d.Z).Unit or nil
						end
						local L = p.Landing
						if typeof(L) == "CFrame" then return L.Position, nil end
						return typeof(L) == "Vector3" and L or nil, nil
					end)
					function K.askStar()
						local ok, res = invoke("RF/ShootingStar/AskState")
						if ok and type(res) == "table" and res.Id ~= nil then
							if not (K.StarPayload and K.StarPayload.Id == res.Id) then K.StarSlips = 0 end
							K.StarPayload = res
						end
					end
					K.holdStar = CTN_NO_VIRTUALIZE(function(p, live)
						local id = p.Id
						local function ok() return live() and K.StarPayload == p end
						local pos = starPosition(p)
						if not pos then return false end
						say("Star: flying to the shooting star")
						if not flyPath(pos + Vector3.new(0, 3, 3), 8, ok) then return false end
						local ping = 0.1
						pcall(function() ping = lp:GetNetworkPing() end)
						local t0 = os.clock()
						while ok() and os.clock() - t0 < 0.5 + math.clamp(ping, 0, 1) * 2 do task.wait(0.05) end
						local holdAt, caughtAt, tries = nil, nil, 0
						while ok() do
							if (tonumber(p.ExpiresAt) or math.huge) <= workspace:GetServerTimeNow() then break end
							local sp, dir = starPosition(p)
							local r = root()
							if not (sp and r) then break end
							if Vector3.new(sp.X - r.Position.X, 0, sp.Z - r.Position.Z).Magnitude > 60 then break end
							steerTo(r, sp + Vector3.new(0, 3, 0) + (dir and dir * 2 or Vector3.new(0, 0, 3)), 8)
							if K.StarHoldReset then K.StarHoldReset = false holdAt, caughtAt = nil, nil end
							if not holdAt then
								holdAt = os.clock()
								fireRemote("RE/ShootingStar/Hold", id, true)
								say("Star: holding the star" .. ((K.StarSlips or 0) > 0 and (" (slipped " .. K.StarSlips .. ")") or ""))
							elseif not caughtAt then
								if os.clock() - holdAt >= (tonumber(p.HoldSeconds) or 1.6) + 0.3 then
									caughtAt, tries = os.clock(), tries + 1
									fireRemote("RE/ShootingStar/Catch", id)
									say("Star: catching the star (try " .. tries .. ")")
								end
							elseif os.clock() - caughtAt >= 2 then
								holdAt, caughtAt = nil, nil
								fireRemote("RE/ShootingStar/Hold", id, false)
								if tries % 3 == 0 then K.askStar() end
							end
							RunService.Heartbeat:Wait()
						end
						if K.StarPayload == p then fireRemote("RE/ShootingStar/Hold", id, false) end
						restoreControl()
						return true
					end)


					local WARS_ACTIVE = { Prep = true, Match = true, SuddenDeath = true }
					local WARS_FETCH = { Intro = true, Reveal = true, Prep = true, Match = true, SuddenDeath = true, Win = true, Outro = true }
					local warsMe = CTN_JIT(function()
						local snap = K.Wars.Snap
						for _, e in ipairs(snap and type(snap.Entries) == "table" and snap.Entries or {}) do
							if type(e) == "table" and e.UserId == lp.UserId then return e end
						end
						return nil
					end)
					local toolNamed = CTN_JIT(function(name)
						for _, holder in ipairs({ lp.Character, lp.Backpack }) do
							if holder then
								for _, t in ipairs(holder:GetChildren()) do
									if t:IsA("Tool") and t.Name == name then return t end
								end
							end
						end
						return nil
					end)
					local warsFetch = CTN_JIT(function()
						local ok, snap = invoke("RF/IslandWars/Fetch")
						if ok and type(snap) == "table" then K.Wars.Snap, K.Wars.At = snap, os.clock() end
					end)
					function K.setWars(on)
						gen.wars += 1
						if on ~= true then return end
						local g = gen.wars
						local iw = K.Wars
						task.spawn(function()
							local function live() return K.alive and g == gen.wars end
							local fetchAt = 0
							while live() do
								task.wait(0.5 + math.random() * 0.3)
								local snap, me = iw.Snap, warsMe()
								if iw.Fetch or (snap and WARS_FETCH[snap.Phase] and os.clock() - fetchAt >= 5) then
									iw.Fetch, fetchAt = false, os.clock()
									warsFetch()
									snap, me = iw.Snap, warsMe()
								end
								if not snap or os.clock() - iw.At > 30 then
									say("Island Wars: waiting for Cursed Island Wars")
								elseif not me then
									say("Island Wars: watching, you are not on a team")
								else
									say(string.format("Island Wars: %s | Team %s | %s", tostring(snap.Phase), tostring(me.Team), tostring(me.State)))
									if WARS_ACTIVE[snap.Phase] and me.State == "Alive" and not K.Fleeing then
										K.act(function() return not live() end, function()
											while live() do
												snap, me = iw.Snap, warsMe()
												local r = root()
												if not (snap and me and r and WARS_ACTIVE[snap.Phase] and me.State == "Alive" and os.clock() - iw.At < 30) then break end
												local enemy = me.Team == "Red" and "Blue" or "Red"
												local now = workspace:GetServerTimeNow()
												local centre = snap.Island and snap.Island:FindFirstChild("Centre")
												local top = centre and posOf(centre:FindFirstChild("Top"))
												local collapsing = false
												if iw.Collapse and os.clock() - (iw.CollapseAt or 0) < 8 then
													local rp = RaycastParams.new()
													rp.FilterType = Enum.RaycastFilterType.Include
													rp.FilterDescendantsInstances = iw.Collapse
													collapsing = workspace:Raycast(r.Position, Vector3.new(0, -14, 0), rp) ~= nil
												end
												if top and (iw.Sudden or snap.Phase == "SuddenDeath" or collapsing) and (top - r.Position).Magnitude > 18 then
													say("Island Wars: moving to the centre of the island")
													local d = top - r.Position
													r.AssemblyLinearVelocity = d.Unit * math.max(walkSpeed(), 30) + Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
												end
												local reach, target, targetRoot = S.WarsTarget == "Walls And Crystal" and 0 or 25, nil, nil
												for _, e in ipairs(type(snap.Entries) == "table" and snap.Entries or {}) do
													local er = type(e) == "table" and e.Team == enemy and e.State == "Alive" and typeof(e.Model) == "Instance" and e.Model:FindFirstChild("HumanoidRootPart")
													local dist = er and (er.Position - r.Position).Magnitude
													if dist and dist < reach then reach, targetRoot = dist, er end
												end
												if snap.Phase ~= "Prep" then
													local bat, launcher = toolNamed("Bat"), toolNamed("PumpkinLauncher")
													if targetRoot and reach <= 10 and bat and now >= (iw.Cooldowns.Bat or 0) then
														say("Island Wars: hitting an enemy")
														equip(bat)
														r.CFrame = CFrame.lookAt(r.Position, Vector3.new(targetRoot.Position.X, r.Position.Y, targetRoot.Position.Z))
														fireRemote("RE/IslandWars/Use", "Swing", targetRoot)
														iw.Cooldowns.Bat = math.max(iw.Cooldowns.Bat or 0, now + 0.75)
													elseif launcher and now >= (iw.Cooldowns.PumpkinLauncher or 0) then
														local barrier = type(snap.Barriers) == "table" and snap.Barriers[enemy]
														local crystal = type(snap.Crystals) == "table" and snap.Crystals[enemy]
														local aim
														if targetRoot then
															aim = targetRoot.Position + targetRoot.AssemblyLinearVelocity * (reach / 110)
														elseif barrier and (tonumber(barrier.Health) or 0) > 0 and typeof(barrier.Model) == "Instance" then
															aim = posOf(barrier.Model:FindFirstChild("Hitbox") or barrier.Model)
														elseif crystal and (tonumber(crystal.Health) or 0) > 0 and typeof(crystal.Model) == "Instance" then
															aim = posOf(crystal.Model:FindFirstChild("Pivot", true) or crystal.Model)
														end
														if aim then
															say(targetRoot and "Island Wars: shooting an enemy" or "Island Wars: shooting the enemy base")
															equip(launcher)
															r.CFrame = CFrame.lookAt(r.Position, Vector3.new(aim.X, r.Position.Y, aim.Z))
															local handle = launcher:FindFirstChild("Handle")
															local muzzle = handle and handle:FindFirstChild("Muzzle")
															local from = muzzle and muzzle:IsA("Attachment") and muzzle.WorldPosition or r.Position + Vector3.new(0, 1.5, 0)
															if (aim - from).Magnitude > 1 then
																iw.Shot += 1
																fireRemote("RE/IslandWars/Use", "Launch", iw.Shot, from, (aim - from).Unit)
																iw.Cooldowns.PumpkinLauncher = math.max(iw.Cooldowns.PumpkinLauncher or 0, now + 1.25)
															end
														end
													end
												end
												task.wait(0.1)
											end
										end)
									end
								end
							end
						end)
					end

					function K.setPilot(on)
						gen.pilot += 1
						if on ~= true then
							K.setSteal(false); K.setKill(false)
							return
						end
						local g = gen.pilot
						task.spawn(function()
							local function live() return K.alive and g == gen.pilot end
							while live() do
								local d0 = K.Delivered
								K.setKill(false)
								K.setSteal(true)
								say("Autopilot: stealing eggs")
								local t0, idle = os.clock(), nil
								while live() and K.Delivered == d0 and os.clock() - t0 < 150 do
									task.wait(0.5)
									if inDim() and not carrying() and #stealPrompts() == 0 then
										idle = idle or os.clock()
										if os.clock() - idle > 8 then break end
									else
										idle = nil
									end
								end
								while live() and carrying() do task.wait(0.4) end
								if not live() then break end
								K.setSteal(false)
								say("Autopilot: hunting monsters")
								if not inDim() then K.enter(function() return not live() end) end
								K.setKill(true)
								local t1, none = os.clock(), nil
								while live() and os.clock() - t1 < 60 do
									task.wait(0.5)
									if inDim() and #monsterList(S.Monster) == 0 then
										none = none or os.clock()
										if os.clock() - none > 5 then break end
									else
										none = nil
									end
								end
								K.setKill(false)
							end
						end)
					end


					local gui = CTN_NO_VIRTUALIZE(function(name) return chain(PG, name) end)
					local textOf = CTN_JIT(function(path)
						local l = chain(PG, table.unpack(path))
						return l and l:IsA("TextLabel") and l.Text or nil
					end)

					local echoArtifacts = CTN_NO_VIRTUALIZE(function()
						local list = {}
						pcall(function()
							local m = chain(ReplicatedStorage, "Data", "GhostDogQuest")
							local d = m and require(m)
							if type(d) == "table" and type(d.Artifacts) == "table" then
								for _, a in ipairs(d.Artifacts) do
									list[#list + 1] = { id = tostring(a.Id), marker = tostring(a.Marker or ("Artifact_" .. tostring(a.Id))), model = tostring(a.Model or ""), name = tostring(a.DisplayName or a.Id), hint = tostring(a.Hint or "") }
								end
							end
						end)
						if #list == 0 then
							for _, id in ipairs({ "Collar", "Bone", "Toy", "Photo" }) do list[#list + 1] = { id = id, marker = "Artifact_" .. id, model = "", name = id, hint = "" } end
						end
						return list
					end)
					K.echoArtifacts = echoArtifacts

					local function echoStage()
						local ok, stage = pcall(function()
							local data = require(ReplicatedStorage.Shared.Save).Peek()
							return data and data.GhostDogQuest and data.GhostDogQuest.Stage
						end)
						return ok and tonumber(stage) or nil
					end

					local function chasing()
						return lp:GetAttribute("GhostDogChase") ~= nil or workspace:FindFirstChild("GhostDogChaseScene") ~= nil
					end

					function K.dodgeChase(live)
						local vim = game:GetService("VirtualInputManager")
						local okData, data = pcall(function() return require(ReplicatedStorage.Data.GhostDogQuest) end)
						local cfg = okData and type(data) == "table" and data.Chase
						if not cfg then say("Echo: chase data is not readable, dodge it by hand (A / D)", true) return end
						local held
						local hold = CTN_NO_VIRTUALIZE(function(key)
							if key == held then return end
							if held then pcall(vim.SendKeyEvent, vim, false, held, false, game) end
							held = key
							if key then pcall(vim.SendKeyEvent, vim, true, key, false, game) end
						end)
						local along = CTN_NO_VIRTUALIZE(function(p)
							local th = math.atan2(p.Z - cfg.Center.Z, p.X - cfg.Center.X)
							return ((th - cfg.StartAngle + math.pi) % (2 * math.pi) - math.pi) * cfg.Radius
						end)
						local lateral = CTN_NO_VIRTUALIZE(function(p, d) return data.ChaseFrame(0, d):PointToObjectSpace(p).X end)
						say("Echo: chase started, dodging the sea mines")
						local ok, err = pcall(CTN_NO_VIRTUALIZE(function()
							local mines, scanAt, gone = {}, 0, 0
							local px, pt, vel, aim = nil, os.clock(), 0, 0
							while live() do
								local scene = workspace:FindFirstChild("GhostDogChaseScene")
								local r = root()
								if not scene and lp:GetAttribute("GhostDogChase") == nil then
									gone += 1
									if gone > 40 then break end
								else
									gone = 0
								end
								if scene and r then
									local now = os.clock()
									if now - scanAt > 0.15 then
										scanAt, mines = now, {}
										for _, m in ipairs(scene:GetDescendants()) do
											if m.Name == "SeaMine" and m:IsA("Model") then mines[#mines + 1] = m end
										end
									end
									local dp = along(r.Position)
									local x = lateral(r.Position, dp)
									local dt = now - pt
									if px and dt > 0 then vel += ((x - px) / dt - vel) * math.min(dt * 20, 1) end
									px, pt = x, now
									local threats = {}
									for _, m in ipairs(mines) do
										if m.Parent then
											local p = m:GetPivot().Position
											local dm = along(p)
											local gap = dm - dp
											if gap > -3 and gap < 40 then threats[#threats + 1] = lateral(p, dm) end
										end
									end
									local function clearance(c)
										local best = 9
										for _, t in ipairs(threats) do best = math.min(best, math.abs(t - c)) end
										return best
									end
									if clearance(aim) < 6.5 then
										local pick, top
										for c = -11, 11 do
											local cl = clearance(c)
											local score = (cl >= 6.5 and 100 or cl) - math.abs(c - x) * 0.05
											if not top or score > top then pick, top = c, score end
										end
										aim = pick
									end
									local rest = x + vel / 16
									hold(rest < aim - 1 and Enum.KeyCode.D or rest > aim + 1 and Enum.KeyCode.A or nil)
								end
								RunService.Heartbeat:Wait()
							end
						end))
						hold(nil)
						if not ok then say("Echo: chase steering failed - " .. tostring(err), true) end
					end

					function K.castAtSpot(live, shift, perfect)
						local UIS = game:GetService("UserInputService")
						local okMods, Fishing, Flags = pcall(function()
							return require(ReplicatedStorage.Shared.Util.Fishing), require(ReplicatedStorage.Shared.Flags.FishingFlags)
						end)
						local r, cam = root(), workspace.CurrentCamera
						local target = okMods and Fishing.QuestPoint("CastTarget")
						local rod = okMods and Fishing.EquippedRod(lp.Character)
						if not (target and r and cam and rod) then return false end
						local flat = Vector3.new(target.X - r.Position.X, 0, target.Z - r.Position.Z).Magnitude
						local minD, maxD = Flags.MinCastDistance:Get(), Flags.MaxCastDistance:Get()
						local charge
						if perfect then
							charge = (Flags.PerfectMin:Get() + Flags.PerfectMax:Get()) / 2
						else
							charge = math.clamp((flat + (shift or 0) - minD) / math.max(maxD - minD, 1), 0, 1)
						end
						local want = minD + (maxD - minD) * charge
						if math.abs(want - flat) > Flags.QuestRadius:Get() - 2 then
							say("Cast: the ripples are " .. math.floor(flat) .. " studs away, too far or too close for this cast")
							return false
						end
						local holdFor = Flags.ChargeSeconds:Get() * charge ^ (1 / 1.4)
						local mouse = UIS:GetMouseLocation()
						local dcam = cam.CFrame:VectorToObjectSpace(cam:ViewportPointToRay(mouse.X, mouse.Y).Direction)
						local eye = r.Position + Vector3.new(0, 7, 0)
						local rot = CFrame.lookAt(Vector3.zero, (target - eye).Unit) * CFrame.lookAt(Vector3.zero, dcam):Inverse()
						local savedType = cam.CameraType
						r.CFrame = CFrame.lookAt(r.Position, Vector3.new(target.X, r.Position.Y, target.Z))
						cam.CameraType = Enum.CameraType.Scriptable
						RunService:BindToRenderStep("LHEchoCast", Enum.RenderPriority.Camera.Value + 2, CTN_NO_VIRTUALIZE(function()
							cam.CFrame = CFrame.new(eye) * rot
						end))
						say(string.format("Cast: %.0f studs, hold %.2fs%s", want, holdFor, perfect and " (perfect)" or ""))
						local started = false
						pcall(function()
							pcall(rod.Activate, rod)
							realTask.wait(0.2)
							started = shownDeep(chain(PG, "FishingUI", "Charge")) == true
							realTask.wait(math.max(holdFor - 0.2, 0))
							pcall(rod.Deactivate, rod)
							realTask.wait(0.4)
						end)
						RunService:UnbindFromRenderStep("LHEchoCast")
						cam.CameraType = savedType
						return started
					end

					function K.setFish(on)
						gen.fish += 1
						if on ~= true then return end
						local g = gen.fish
						task.spawn(function()
							local function live() return K.alive and g == gen.fish end
							local okMods, Fishing = pcall(function() return require(ReplicatedStorage.Shared.Util.Fishing) end)
							local lastEnter, lastWarn = -100, -100
							local function reeling() return shownDeep(chain(PG, "FishingUI", "Reel")) end
							local function cycle()
								local rod = okMods and Fishing.EquippedRod(lp.Character)
								if not rod then
									local h = hum()
									for _, t in ipairs(lp.Backpack:GetChildren()) do
										if okMods and Fishing.IsRod(t) then rod = t break end
									end
									if not rod then
										if os.clock() - lastWarn > 30 then
											lastWarn = os.clock()
											say("Auto Fish: no Haunted Rod in the backpack - finish Echo's quest first (Auto Echo Quest)", true)
										end
										sleepFor(3, live)
										return
									end
									if h then pcall(h.EquipTool, h, rod) end
									sleepFor(0.6, live)
									return
								end
								local spot = Fishing.QuestPoint("CastSpot")
								local r = root()
								if not (spot and r) then say("Auto Fish: the fishing spot is not loaded yet") sleepFor(2, live) return end
								if Vector3.new(spot.X - r.Position.X, 0, spot.Z - r.Position.Z).Magnitude > 6 then
									say("Auto Fish: going to the fishing spot")
									flyPath(spot + Vector3.new(0, 3, 0), 3, live)
									sleepFor(0.5, live)
									return
								end
								if not K.castAtSpot(live, 0, true) then sleepFor(2.5, live) return end
								local t0 = os.clock()
								while live() and os.clock() - t0 < 30 do
									if chasing() then K.dodgeChase(live) return end
									if reeling() then
										say("Auto Fish: reeling")
										while live() and reeling() do
											pcall(rod.Activate, rod)
											realTask.wait(0.07 + math.random() * 0.05)
										end
										sleepFor(1.5, live)
										return
									end
									task.wait(0.15)
								end
							end
							while live() do
								task.wait(0.6)
								if K.Fleeing then
									task.wait(1)
								elseif chasing() then
									K.dodgeChase(live)
								elseif K.inFishScene() then
									task.wait(1)
								elseif not inDim() then
									if os.clock() - lastEnter > 25 then
										lastEnter = os.clock()
										say("Auto Fish: fishing only works inside the Corrupted Realm - entering")
										K.act(function() return not live() end, function() K.enter(function() return not live() end) end)
									end
									task.wait(1)
								else
									K.act(function() return not live() end, cycle)
									sleepFor(0.8 + math.random() * 1.6, live)
								end
							end
						end)
					end

					function K.setEcho(on)
						gen.echo += 1
						if on ~= true then return end
						local g = gen.echo
						task.spawn(function()
							local function live() return K.alive and g == gen.echo end
							local arts = echoArtifacts()
							local tries, lastTalk, cache, lastWhere = {}, -100, {}, -100
							local function slotDone(i)
								local slot = chain(PG, "GhostDogQuestUI", "Memories", "Slots", "Slot" .. i)
								if not slot then return false end
								return shownDeep(slot:FindFirstChild("Check")) and not shownDeep(slot:FindFirstChild("Unknown"))
							end
							local function lookup(a)
								local c = cache[a.id]
								if c and c.inst and c.inst.Parent then return c.inst end
								if c and os.clock() - c.at < 3 then return nil end
								c = { at = os.clock() }
								cache[a.id] = c
								c.inst = workspace:FindFirstChild(a.marker, true) or (a.model ~= "" and workspace:FindFirstChild(a.model, true)) or nil
								return c.inst
							end
							local function questOffered()
								local q = chain(workspace, "GhostDog", "QuestMarker")
								if not q then return nil end
								local okE, en = pcall(function() return q.Enabled end)
								if okE and type(en) == "boolean" then return en end
								return true
							end
							local lastEnter, lastCastTip, lastRod, castTry = -100, -100, -100, 0
							while live() do
								task.wait(0.6)
								if K.Fleeing then
									task.wait(1)
								elseif chasing() then
									K.dodgeChase(live)
								elseif K.inFishScene() then
									say("Echo: chase in progress, hands off")
									task.wait(1)
								elseif not inDim() then
									if os.clock() - lastEnter > 25 then
										lastEnter = os.clock()
										say("Echo: Echo and his pillars only exist inside the Corrupted Realm - entering")
										K.act(function() return not live() end, function() K.enter(function() return not live() end) end)
									end
									task.wait(1)
								else K.act(function() return not live() end, function()
									local objective = questState()
									local stage = echoStage()
									local active = objective ~= nil or stage == 3
									if closeEchoDialog() then sleepFor(0.5, live) end
									local count = textOf({ "GhostDogQuestUI", "Memories", "Header", "Count" })
									local objLow = objective and string.lower(objective) or ""
									local objCount = objective and string.match(objective, "%((%d+%s*/%s*%d+)%)") or nil
									if objCount then count = objCount end
									local artifactStage = active and (string.find(objLow, "lost things", 1, true) ~= nil or string.find(objLow, "memor", 1, true) ~= nil or string.find(objLow, "find", 1, true) ~= nil)
									local did = false
									if shownDeep(chain(PG, "GhostDogQuestOverlay", "Ticket")) then
										say("Echo: the Phantom Express ticket is unlocked")
										did = true
										sleepFor(1, live)
									end
									if K.inFishScene() then
										say("Echo: chase in progress, hands off")
										did = true
										sleepFor(0.5, live)
									end
									local pillar = workspace:FindFirstChild("GhostDogPillar")
									if pillar and not did and (artifactStage or not active) then
										local r0 = root()
										local bestPr, bestD, bestI
										for i, a in ipairs(arts) do
											if not slotDone(i) then
												for _, pr in ipairs(pillar:GetDescendants()) do
													if pr:IsA("ProximityPrompt") and pr.Enabled and pr.ObjectText == a.name and (tries[pr] or 0) < 4 then
														local pp = posOf(pr.Parent)
														local d = pp and r0 and (pp - r0.Position).Magnitude or 0
														if pp and (not bestD or d < bestD) then bestPr, bestD, bestI = pr, d, i end
													end
												end
											end
										end
										if bestPr then
											tries[bestPr] = (tries[bestPr] or 0) + 1
											say("Echo: picking up " .. arts[bestI].name .. " on the pillar")
											if flyPath(posOf(bestPr.Parent) + Vector3.new(0, 2, 0), 3, live) then
												sleepFor(0.4 + math.random() * 0.7, live)
												usePrompt(bestPr)
												sleepFor(1, live)
											end
											did = true
										end
									end
									if not did and artifactStage then
										local r0 = root()
										local best, bestD, bestI
										for i, a in ipairs(arts) do
											local m = (not slotDone(i)) and lookup(a) or nil
											if m and m.Parent and (tries[m] or 0) < 4 then
												local mp = posOf(m)
												if mp then
													local d = r0 and (mp - r0.Position).Magnitude or 0
													if not bestD or d < bestD then best, bestD, bestI = m, d, i end
												end
											end
										end
										if best then
											local a, m = arts[bestI], best
											tries[m] = (tries[m] or 0) + 1
											if tries[m] > 1 then sleepFor(3 + math.random() * 5, live) end
											local pos = posOf(m)
											if pos then
												say("Echo: " .. a.name .. (a.hint ~= "" and (" - " .. a.hint) or "") .. (count and (" [" .. count .. "]") or ""))
												if flyPath(pos + Vector3.new(0, 2, 0), 3, live) then
													sleepFor(0.4 + math.random() * 0.7, live)
													local pr = m:FindFirstChildWhichIsA("ProximityPrompt", true) or (m.Parent and m.Parent:FindFirstChildWhichIsA("ProximityPrompt")) or nil
													if pr then usePrompt(pr) else firePromptsNear(pos, 5) end
													sleepFor(1.2 + math.random() * 1.6, live)
												end
												did = true
											end
										end
									end
									local found, total = nil, nil
									if count then
										local a, b = string.match(count, "(%d+)%s*/%s*(%d+)")
										found, total = tonumber(a), tonumber(b)
									end
									local allFound = found ~= nil and total ~= nil and found >= total
									if not did and artifactStage and not allFound and os.clock() - lastWhere > 20 then
										lastWhere = os.clock()
										local miss = {}
										for i, a in ipairs(arts) do
											if not slotDone(i) then miss[#miss + 1] = a.name .. (a.hint ~= "" and (" (" .. a.hint .. ")") or "") end
										end
										say("Echo: not in the world here yet: " .. table.concat(miss, "; ") .. " - they appear on the GhostDogPillar once Echo has given the quest (talk to him)")
									end
									local lowObj = objLow
									if not did and stage == 2 and os.clock() - lastTalk > 15 then
										lastTalk = os.clock()
										K.goPrompt(function() return chain(workspace, "GhostFisherman", "HumanoidRootPart", "PromptPoint", "ProximityPrompt") end, "the Ghost Fisherman", false, 4000, function() return not live() end)
										did = true
									end
									if not did and active and stage ~= 2 and (allFound or stage == 3 or string.find(lowObj, "fish", 1, true) or string.find(lowObj, "cast", 1, true) or string.find(lowObj, "ripple", 1, true)) then
										local spot = workspace:FindFirstChild("GhostDogCastSpot")
										local fh = spot and spot:FindFirstChild("FishHere", true)
										local spos = fh and posOf(fh)
										if spos then
											local r = root()
											if r and (spos - r.Position).Magnitude > 14 then
												say("Echo: flying to FISH HERE")
												flyPath(spos + Vector3.new(0, 3, 0), 8, live)
											else
												local rod
												local okR = pcall(function()
													for _, t in ipairs(lp.Backpack:GetChildren()) do
														if t:IsA("Tool") and string.find(string.lower(t.Name), "rod", 1, true) then rod = t break end
													end
												end)
												local h = hum()
												if okR and rod and h then pcall(function() h:EquipTool(rod) end) end
												local holding = lp.Character and lp.Character:FindFirstChildWhichIsA("Tool")
												if okR and not rod and not (holding and string.find(string.lower(holding.Name), "rod", 1, true)) and os.clock() - lastRod > 45 then
													lastRod = os.clock()
													say("Echo: no fishing rod in the backpack - asking the Ghost Fisherman")
													K.goPrompt(function() return chain(workspace, "GhostFisherman", "HumanoidRootPart", "PromptPoint", "ProximityPrompt") end, "the Ghost Fisherman", false, 900, live)
												end
												sleepFor(0.5, live)
												local casts = { 0, 3, -3, 6, -6 }
												castTry += 1
												if K.castAtSpot(live, casts[(castTry - 1) % #casts + 1]) then
													local t0 = os.clock()
													while live() and not chasing() and os.clock() - t0 < 30 do task.wait(0.2) end
													if chasing() then K.dodgeChase(live) end
												elseif os.clock() - lastCastTip > 60 then
													lastCastTip = os.clock()
													say("Echo: cannot cast here - is the Haunted Rod equipped and the ripples in range?", true)
												end
											end
											did = true
										end
									end
									if not did and active and string.find(objLow, "bring", 1, true) and os.clock() - lastTalk > 15 then
										lastTalk = os.clock()
										K.talkEcho(function() return not live() end, 4000)
										did = true
									end
									if not did and active and objective and string.find(string.lower(objective), "follow", 1, true) then
										local echo = chain(workspace, "GhostDog", "RootPart") or chain(workspace, "GhostDog")
										local epos = posOf(echo)
										local r = root()
										if epos and r and (epos - r.Position).Magnitude > 7 then
											say("Echo: " .. objective)
											flyTo(epos + Vector3.new(0, 2, 0), 5, live, 4)
											restoreControl()
										end
										did = true
									end
									if not did and not active and os.clock() - lastTalk > 30 and questOffered() ~= false then
										lastTalk = os.clock()
										say("Echo: starting the quest")
										K.talkEcho(function() return not live() end)
									elseif not did and active then
										say("Echo: objective \"" .. tostring(objective) .. "\" " .. (count and ("[" .. count .. "] ") or "") .. "- nothing to do for this step yet")
									end
								end) end
							end
						end)
					end

					function K.talkGhostHunter(cancel)
						return K.goPrompt(function()
							local ok, list = pcall(function() return game:GetService("CollectionService"):GetTagged("HalloweenGhostHunterNpc") end)
							local npc = ok and list and list[1]
							return npc and npc:FindFirstChildWhichIsA("ProximityPrompt", true)
						end, "the Ghost Hunter", false, nil, cancel)
					end

					K.scanQuest = CTN_NO_VIRTUALIZE(function()
						local out = {}
						local function add(s) out[#out + 1] = s end
						local r = root()
						add(string.format("inDim=%s pos=%s", tostring(inDim()), r and string.format("%.0f,%.0f,%.0f", r.Position.X, r.Position.Y, r.Position.Z) or "?"))
						for _, a in ipairs(echoArtifacts()) do
							local m = workspace:FindFirstChild(a.marker, true)
							local p = m and posOf(m)
							add(string.format("ARTIFACT %s | %s | hint=%s | marker=%s", a.id, a.name, a.hint, p and string.format("%.0f,%.0f,%.0f", p.X, p.Y, p.Z) or "not in the world"))
						end
						for _, n in ipairs({ "GhostDog", "GhostDogCastSpot", "GhostFisherman", "FishingSpotRipples", "GhostDogCastRipples" }) do
							local p = posOf(workspace:FindFirstChild(n))
							add("WORLD " .. n .. " " .. (p and string.format("%.0f,%.0f,%.0f", p.X, p.Y, p.Z) or "-"))
						end
						for _, n in ipairs({ "GhostDogQuestUI", "GhostDogQuestOverlay", "DogsMemoriesFrame", "FishingUI", "ShootingStarUI", "TrainEventJourney", "PetWheel", "CursedIslandWarsUI", "ReturnPumpkinsHUDTimer", "HalloweenDimensionUI" }) do
							local sg = gui(n)
							if sg and sg:IsA("ScreenGui") and sg.Enabled then
								add("GUI " .. n)
								local count = 0
								for _, d in ipairs(sg:GetDescendants()) do
									if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and isShown(d) then
										count += 1
										if count <= 40 then add("  " .. d.Name .. " (" .. (d.Parent and d.Parent.Name or "") .. ") = " .. d.Text) end
									end
								end
							end
						end
						if r and type(workspace.GetPartBoundsInRadius) == "function" then
							local ok, parts = pcall(workspace.GetPartBoundsInRadius, workspace, r.Position, 60)
							if ok and type(parts) == "table" then
								local seen, n = {}, 0
								for _, part in ipairs(parts) do
									local pr = part:FindFirstChildWhichIsA("ProximityPrompt", true)
									if pr and not seen[pr] and n < 25 then
										seen[pr] = true
										n += 1
										add("PROMPT " .. pr.Name .. " @" .. part.Name .. " | " .. tostring(pr.ActionText) .. " / " .. tostring(pr.ObjectText))
									end
								end
							end
						end
						add("STREAMING " .. tostring(workspace.StreamingEnabled))
						local okE, ep = pcall(function() return chain(workspace, "GhostDog", "RootPart", "PromptPoint", "ProximityPrompt") end)
						if okE and ep then
							add(string.format("ECHO PROMPT enabled=%s maxDist=%s hold=%s action=%s", tostring(ep.Enabled), tostring(ep.MaxActivationDistance), tostring(ep.HoldDuration), tostring(ep.ActionText)))
						else
							add("ECHO PROMPT not found (Echo is not in the world right now)")
						end
						local dog = workspace:FindFirstChild("GhostDog")
						if dog then
							local names = {}
							for _, c in ipairs(dog:GetChildren()) do names[#names + 1] = c.ClassName .. ":" .. c.Name end
							add("GHOSTDOG children " .. table.concat(names, ", "))
						end
						local attrs = {}
						for k, v in pairs(lp:GetAttributes()) do
							local low = string.lower(tostring(k))
							if string.find(low, "ghost", 1, true) or string.find(low, "echo", 1, true) or string.find(low, "quest", 1, true) or string.find(low, "dog", 1, true) or string.find(low, "fish", 1, true) then
								attrs[#attrs + 1] = tostring(k) .. "=" .. tostring(v)
							end
						end
						add("PLAYER ATTRS " .. (#attrs > 0 and table.concat(attrs, ", ") or "none"))
						local hits, n = 0, 0
						for _, d in ipairs(workspace:GetDescendants()) do
							n += 1
							if n % 4000 == 0 then task.wait() end
							local low = string.lower(d.Name)
							if hits < 40 and (string.find(low, "artifact", 1, true) or string.find(low, "_studs", 1, true) or string.find(low, "echo", 1, true)) then
								hits += 1
								local p = posOf(d)
								add(string.format("FOUND %s %s @%s", d.ClassName, d:GetFullName(), p and string.format("%.0f,%.0f,%.0f", p.X, p.Y, p.Z) or "-"))
							end
						end
						if hits == 0 then add("FOUND nothing named artifact / _studs / echo in the loaded world") end
						for _, t in ipairs(K.Trace) do add("TRACE " .. t) end
						for _, t in ipairs(K.Calls or {}) do add("CALL " .. t) end
						add(string.format("COUNTS bought=%s traded=%s starCaught=%s starSlips=%s", tostring(K.Bought or 0), tostring(K.Traded or 0), tostring(K.StarCaught or 0), tostring(K.StarSlips or 0)))
						for i = math.max(1, #K.Log - 15), #K.Log do add("LOG " .. K.Log[i]) end
						return table.concat(out, "\n")
					end)
					function K.copyScan()
						local ok = env.copy and env.copy(K.scanQuest())
						say(ok and "Quest state copied" or "Clipboard unavailable", true)
						return ok
					end

					function K.setHelpers(on)
						K.setClicks(on); K.setRound(on); K.setOpenEgg(on)
					end
					function K.setQuests(on)
						K.setEcho(on); K.setStar(on); K.setPumpkin(on); K.setHelpers(on)
					end

					K.escapeOn, K.alertsOn, K.espOn = false, true, false
					local marks = {}
					local function mark(inst, color)
						if not inst or marks[inst] then return end
						local h = Instance.new("Highlight")
						h.Name = env.partName and env.partName() or h.Name
						h.FillColor = color; h.OutlineColor = color; h.FillTransparency = 0.6
						h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						h.Parent = inst
						marks[inst] = h
					end
					local function clearMarks()
						for inst, h in pairs(marks) do pcall(h.Destroy, h); marks[inst] = nil end
					end
					local fleeing = false
					K.Chased = false
					task.spawn(function()
						local seen = {}
						local function edge(key, cond, text)
							if cond and not seen[key] then
								seen[key] = true
								if K.alertsOn and env.notify then pcall(env.notify, "Halloween", text) end
							elseif not cond then
								seen[key] = false
							end
						end
						local lastPortal
						while K.alive do
							pcall(function()
								local statusLabel = chain(workspace, "World", "HalloweenDimensionPortal", "Hitbox", "Sign", "Status")
								local portalState = statusLabel and statusLabel:IsA("TextLabel") and statusLabel.Text or "?"
								local souls = chain(PG, "HUD", "GameHUD", "BottomLeft", "Souls", "Row", "Value")
								local mons = inDim() and #monsterList("Nearest") or 0
								local list = inDim() and K.eggList() or {}
								K.Eggs = list
								local gate = chain(workspace, "HalloweenDimension", "CastleGate", "Hitbox", "Sign", "Title")
								K.StatusLine = string.format("%s | portal %s | Candy Corn %s | Souls %s | monsters %d | eggs %d%s%s",
									inDim() and "IN the Corrupted Realm" or "in the world", portalState,
									tostring(candy() or "?"), souls and souls:IsA("TextLabel") and souls.Text or "?", mons, #list,
									(gate and gate:IsA("TextLabel") and (" | gate: " .. gate.Text) or ""), K.StarPos and " | star known" or "")
								local gh = chain(PG, "HUD", "GameHUD")
								edge("train", isShown(chain(gh, "TrainNotification")), "The Phantom Express has arrived! Boarding is open.")
								edge("moon", isShown(chain(gh, "WorldEventNotification")), "World event: Blood Moon in the Corrupted Realm.")
								edge("star", isShown(chain(PG, "ShootingStarUI", "Caption")), "A shooting star has fallen! Catch it for a free Star." .. (K.StarPos and " (Go To Shooting Star)" or ""))
								edge("trainOpen", workspace:GetAttribute("LiveEventFlag_TrainEventOpen") ~= nil and workspace:GetAttribute("LiveEventFlag_TrainEventOpen") ~= false, "Train event is open (Phantom Express).")
								edge("starHandler", workspace:GetAttribute("LiveEventFlag_StarHandlerOpen") == true, "The Star Handler is open.")
								edge("halloweenOn", workspace:GetAttribute("LiveEventFlag_HalloweenDimensionContentEnabled") == true, "Halloween Dimension content is enabled.")
								local chased = isShown(chain(PG, "HalloweenDimensionUI", "Chase"))
								edge("chase", chased, "RUN! Something is chasing you in the Corrupted Realm.")
								if lastPortal and lastPortal ~= portalState and K.alertsOn and env.notify then pcall(env.notify, "Halloween", "Portal: " .. portalState) end
								lastPortal = portalState
								K.Chased = chased and inDim()
								K.Fleeing = (K.escapeOn or K.stealOn == true) and K.Chased and not carrying() and not K.TargetRare
								if K.Fleeing and not fleeing then
									fleeing = true
									task.spawn(CTN_NO_VIRTUALIZE(function()
										local pos = posOf(chain(workspace, "HalloweenDimension", "Spawns", "Spawn"))
										if pos then
											local mid = pos + Vector3.new(0, 3, 0)
											flyPath(mid, 2.5, function() return K.Fleeing and not carrying() end, 25)
											local t0 = os.clock()
											while K.alive and K.Chased and not carrying() and os.clock() - t0 < 25 do
												local r = root()
												if not r then break end
												steerTo(r, mid, 10)
												RunService.Heartbeat:Wait()
											end
										end
										restoreControl()
										fleeing = false
									end))
								end
								if K.espOn and inDim() then
									for _, m in ipairs(monsterList("Nearest")) do mark(m.model, Color3.fromRGB(255, 140, 30)) end
									for _, pr in ipairs(stealPrompts()) do
										mark(pr:FindFirstAncestorWhichIsA("Model") or pr.Parent, Color3.fromRGB(170, 80, 255))
									end
									for inst, h in pairs(marks) do
										if not inst.Parent then pcall(h.Destroy, h); marks[inst] = nil end
									end
								elseif next(marks) then
									clearMarks()
								end
								if env.onTick then env.onTick(K) end
							end)
							task.wait(K.Fleeing and 0.4 or 1)
						end
						clearMarks()
					end)

					K.Active = {}
					for _, name in ipairs({ "setKill", "setSteal", "setClicks", "setBoard", "setTicket", "setStar", "setPumpkin", "setPumpkinReturn", "setRound", "setOpenEgg", "setPilot", "setEcho", "setFull" }) do
						local fn = K[name]
						if fn then
							K[name] = function(on, ...)
								K.Active[string.sub(name, 4)] = on == true or nil
								return fn(on, ...)
							end
						end
					end
					local hubReport = CTN_JIT(function()
						local out = {}
						local on = {}
						for name in pairs(K.Active) do on[#on + 1] = name end
						table.sort(on)
						local r = root()
						out[#out + 1] = string.format("HUB|state|alive=%s|inDim=%s|active=%s|escape=%s|fleeing=%s|chased=%s|carrying=%s|rewinds=%s|pos=%s", tostring(K.alive), tostring(inDim()),
							#on > 0 and table.concat(on, ",") or "none", tostring(K.escapeOn == true), tostring(K.Fleeing == true), tostring(K.Chased == true), tostring(carrying()),
							tostring(K.Rewinds or 0), r and string.format("%.0f,%.0f,%.0f", r.Position.X, r.Position.Y, r.Position.Z) or "-")
						out[#out + 1] = "HUB|status|" .. tostring(K.Status)
						out[#out + 1] = "HUB|statusline|" .. tostring(K.StatusLine)
						local lastBy, nowT = {}, os.clock() % 100000
						for _, t in ipairs(K.Trace) do
							out[#out + 1] = "HUB|trace|" .. t
							local ts, txt = string.match(t, "^%s*([%d%.]+) (.*)$")
							if txt then lastBy[string.match(txt, "^([^:]+):") or "other"] = { ts = tonumber(ts) or 0, txt = txt } end
						end
						local keys = {}
						for key in pairs(lastBy) do keys[#keys + 1] = key end
						table.sort(keys)
						for _, key in ipairs(keys) do
							out[#out + 1] = string.format("HUB|auto|%s|age=%.0f|%s", key, (nowT - lastBy[key].ts) % 100000, lastBy[key].txt)
						end
						for i = math.max(1, #K.Log - 20), #K.Log do out[#out + 1] = "HUB|log|" .. tostring(K.Log[i]) end
						return out
					end)
					pcall(function() getgenv().YslemHubReport = hubReport end)
					function K.stop()
						if not K.alive then return end
						K.alive = false
						pcall(function() if getgenv().YslemHubReport == hubReport then getgenv().YslemHubReport = nil end end)
						gen.kill += 1; gen.steal += 1; gen.pilot += 1; gen.echo += 1; gen.fish += 1; gen.clicks += 1; gen.star += 1; gen.pumpkin += 1; gen.round += 1; gen.openEgg += 1; gen.board += 1; gen.ticket += 1; gen.full += 1; gen.pumpkinReturn += 1; gen.buy += 1; gen.souls += 1; gen.ghoul += 1; gen.chase += 1; gen.wars += 1
						restoreHitboxes()
						restoreControl()
						for _, c in ipairs(listen.Conns) do pcall(c.Disconnect, c) end
						clearMarks()
					end
					pcall(K.startListen)
					return K
				end
				local K = HalloweenCore({
					networking = networking,
					ncc = LinkhiveAD and LinkhiveAD.ncc,
					walkSpeed = function() return saeApi.WalkSpeed() end,
					carrying = function() return saeApi.Steal ~= nil and saeApi.Steal.Carrying == true end,
					deliver = function(cancel)
						local uid = saeApi.Steal.CarryUid
						local sc = saeApi.SafeCarry
						local engine = saeApi.InstantEngine
						if (sc.Teleport or sc.InstantSteal) and type(uid) == "string" and engine and type(engine.deliver) == "function" and not saeApi.AntiGuard.Enabled then
							return engine.deliver(uid, cancel)
						end
						if type(sc.DeliverCarried) == "function" then
							return sc.DeliverCarried(cancel)
						end
						return false
					end,
					swapped = CTN_NO_VIRTUALIZE(function() return saeApi.Swapped() end),
					banner = function(t) LinkhiveLib.Banner(t, 4) end,
					notify = function(title, t) LinkhiveLib.Banner(title .. ": " .. t, 6) end,
					copy = function(t) local fn = setclipboard or toclipboard if fn then fn(t) return true end return false end,
					onCleanup = function(fn) addCleanup(fn) end,
					save = function() return tbl.Save.Get() end,
					data = { EggState = tbl.EggState, Assets = tbl.Assets, Mutations = tbl.Mutations, EggRecords = tbl.EggRecords },
					walkTo = CTN_NO_VIRTUALIZE(function(pos, reach, timeout, cancel) return saeApi.WalkTo(pos, reach, timeout, cancel) end),
					hop = function(pos, reach, cancel, stepCap)
						local engine = saeApi.InstantEngine
						return engine ~= nil and type(engine.hop) == "function" and engine.hop(pos, reach, cancel, stepCap)
					end,
				})
				local S = K.S
				local sec = halloweenTab:CreateSection({ Name = "Halloween Steal", Expanded = true })
				local farmSec = halloweenTab:CreateSection({ Name = "Halloween Farming", Expanded = true })
				local questSec = halloweenTab:CreateSection({ Name = "Echo Quest & Phantom Express", Expanded = false })
				local travelSec = halloweenTab:CreateSection({ Name = "Travel & Shops", Expanded = false })
				local alertSec = halloweenTab:CreateSection({ Name = "Alerts", Expanded = false })
				local statusRow = sec:CreateText({ Name = "Halloween Status", Text = "Loading..." })
				K.env.onTick = function()
					statusRow:Set(K.StatusLine .. "\n" .. (K.Status or ""))
				end

				local function nameSet(selected)
					local out = {}
					if type(selected) == "table" then
						for k, v in pairs(selected) do
							if v == true and type(k) == "string" then out[k] = true
							elseif type(v) == "string" then out[v] = true end
						end
					end
					return out
				end
				local function refilter() K.listDirty = true end
				sec:CreateToggle({ Name = "Auto Steal Halloween Egg", Default = false, NoRestore = true,
					Note = "steals the eggs of the Corrupted Realm in your priority order and carries each one into the safe zone, where the game delivers it (leaving the dimension with an egg loses it)",
					Callback = function(on) K.setSteal(on == true) end })
				sec:CreateDropdown({ Name = "Halloween Steal Priority", Options = stealPriorityOptions, Default = S.Priority,
					Callback = function(v)
						if table.find(stealPriorityOptions, v) then S.Priority = v; refilter() end
					end })
				local minRarityOptions, rarityNumberByName = saeApi.MinRarityOptions or { "Any" }, saeApi.RarityNumberByName or { Any = 0 }
				local rarityPick = {}
				for i = 2, #minRarityOptions do rarityPick[#rarityPick + 1] = minRarityOptions[i] end
				fixNoneLabel(sec:CreateMultiDropdown({ Name = "Halloween Target Rarity", Default = {}, Options = rarityPick,
					Note = "Only steal eggs of the chosen rarities (empty = all)",
					Callback = function(v) S.TargetRarities = nameSet(v); refilter() end }))
				sec:CreateDropdown({ Name = "Halloween Min Rarity", Options = minRarityOptions, Default = minRarityOptions[1],
					Note = "Steal eggs of the chosen rarity and every rarity above it",
					Callback = function(v) S.MinRarity = rarityNumberByName[v] or 0; refilter() end })
				createValueSlider(sec, { Name = "Halloween Min Steal Value",
					Note = "Skip eggs worth less than this. Drag or type 250k, 50m, 1.5b",
					OnRaw = function(raw) S.MinPrice = tonumber(raw) or 0; refilter() end })
				if saeApi.EggOptions then
					fixNoneLabel(sec:CreateMultiDropdown({ Name = "Halloween Target Eggs", Default = {}, Options = saeApi.EggOptions,
						Note = "Only steal these eggs (empty = all)",
						Callback = function(v)
							local cats = {}
							for label in pairs(nameSet(v)) do
								local cat = saeApi.EggOptionCategory[label]
								if cat then cats[cat] = true end
							end
							S.TargetCategories = cats; refilter()
						end }))
				end
				sec:CreateSlider({ Name = "Halloween Max Carry Distance", Min = 300, Max = 2500, Default = S.MaxCarry, Increment = 50, AllowDecimals = false,
					Note = "Only steal eggs at most this many studs from the safe zone (2500 = any). Only needed for the Fast or Walk carry; the Drop carry delivers far eggs too",
					Callback = function(v) S.MaxCarry = tonumber(v) or 2500; refilter() end })
				sec:CreateDropdown({ Name = "Halloween Carry Method", Options = { "Drop", "Fast", "Walk" }, Default = S.CarryMethod,
					Note = "How a stolen egg gets to the safe zone, where the game delivers it. Drop hops to the safe zone door, drops the egg, picks it up again and runs in (the game does not lose it that way). Fast flies smoothly at about 2.8x your walk speed (the game loses the egg above roughly 1000 studs/s or on any teleport hop). Walk runs at your normal speed",
					Callback = function(v) if v == "Drop" or v == "Fast" or v == "Walk" then S.CarryMethod = v end end })
				sec:CreateDropdown({ Name = "Halloween Go Method", Options = { "Run", "Hop", "Fly" }, Default = S.GoMethod,
					Note = "How every Halloween feature moves you (steal, hit mobs, quest, star, pumpkins): Hop (inside the dimension: the Instant TP hops, fast and never stuck on walls; in the world it walks, since the server rewinds hops there), Fly (slow, above the ground) or Run (on the ground)",
					Callback = function(v) if v == "Hop" or v == "Fly" or v == "Run" then S.GoMethod = v end end })
				if saeApi.Method then
					local deliveryHandle
					deliveryHandle = sec:CreateDropdown({ Name = "Halloween Delivery Method", Options = saeApi.Method.Names, Default = saeApi.Method.Current(),
						Note = "Same setting as the Delivery Method of the Farm tab: how the stolen egg gets home once you are out of the dimension",
						Callback = function(v)
							if saeApi.MethodReady and table.find(saeApi.Method.Names, v) and saeApi.Method.Current() ~= v then saeApi.Method.Apply(v) end
						end })
					local baseApply = saeApi.Method.Apply
					saeApi.Method.Apply = CTN_NO_VIRTUALIZE(function(name)
						baseApply(name)
						if type(deliveryHandle) == "table" and type(deliveryHandle.Set) == "function" then
							pcall(deliveryHandle.Set, deliveryHandle, saeApi.Method.Current(), false)
						end
					end)
					addCleanup(function() saeApi.Method.Apply = baseApply end)
				end
				farmSec:CreateToggle({ Name = "Auto Hit Mobs", Default = false, NoRestore = true,
					Note = "flies to the monsters of the dimension and swings the best bat of your backpack at them",
					Callback = function(on) K.setKill(on == true) end })
				farmSec:CreateDropdown({ Name = "Mob To Hit", Options = K.MONSTERS, Default = S.Monster,
					Callback = function(v) if table.find(K.MONSTERS, v) then S.Monster = v end end })
				farmSec:CreateToggle({ Name = "Auto Return Pumpkin Event", Default = false, NoRestore = true,
					Note = "Pumpkin Moon only: catches the walking pumpkins and carries them to the pumpkin deposit area, enters the dimension when the event starts",
					Callback = function(on) K.setPumpkinReturn(on == true) end })
				farmSec:CreateToggle({ Name = "Auto Farm Halloween Egg", Default = false, NoRestore = true,
					Note = "opens the Halloween egg at your base every few seconds; can run together with Auto Steal Halloween Egg",
					Callback = function(on) K.setOpenEgg(on == true) end })
				farmSec:CreateToggle({ Name = "Auto Fish", Default = false, NoRestore = true,
					Note = "needs the Haunted Rod (finish Auto Echo Quest first): casts with a perfect charge at the Ghost Fisherman's ripples, clicks through the reel and dodges the ghost fish chase",
					Callback = function(on) K.setFish(on == true) end })
				local questOn, questPick = false, {}
				questSec:CreateToggle({ Name = "Auto Echo Quest", Default = false, NoRestore = true,
					Note = "plays through Echo the ghostly dog's quest (talk, memories, fishing spot, Phantom Express ticket); the extras selected below run along with it",
					Callback = function(on) questOn = on == true; K.setQuest(questOn, questPick) end })
				questSec:CreateMultiDropdown({ Name = "Echo Quest Extras", Default = {}, Options = K.QUEST_FARMS,
					Callback = function(picked) questPick = picked; if questOn then K.setQuest(true, picked) end end })
				farmSec:CreateToggle({ Name = "Auto Pumpkin Boom", Default = false, NoRestore = true,
					Note = "pumpkin boss: flies over the drops the server announces, then hands them in at the altar",
					Callback = function(on) K.setPumpkin(on == true) end })
				farmSec:CreateToggle({ Name = "Auto Buy Halloween Egg", Default = false, NoRestore = true,
					Note = "buys a Halloween Dimension egg with your candy corn as soon as you have the price (the game's own price)",
					Callback = function(on) K.setBuy(on == true) end })
				questSec:CreateToggle({ Name = "Auto Trade Souls", Default = false, NoRestore = true,
					Note = "in the Phantom Express town: opens the Soul shop and trades while you have enough souls",
					Callback = function(on) K.setSouls(on == true) end })
				questSec:CreateToggle({ Name = "Auto Vacuum Ghouler Boss", Default = false, NoRestore = true,
					Note = "town boss: stands 42 studs from it with the Ghost Vacuum and sucks it (take the vacuum first)",
					Callback = function(on) K.setGhouler(on == true) end })
				questSec:CreateToggle({ Name = "Echo Cast And Chase (Experimental)", Default = false, NoRestore = true,
					Note = "last stage of Echo's quest: casts at the ripples and follows the chase path itself; off = you do it by hand",
					Callback = function(on) K.setChase(on == true) end })
				farmSec:CreateToggle({ Name = "Auto Play Cursed Island Wars", Default = false, NoRestore = true,
					Note = "during the event: stays on your island, swings the bat at enemies in reach and fires the pumpkin launcher at them or at their base",
					Callback = function(on) K.setWars(on == true) end })
				farmSec:CreateDropdown({ Name = "Island Wars Target", Options = { "Enemies And Base", "Walls And Crystal" }, Default = S.WarsTarget,
					Note = "Enemies And Base = players and bots first; Walls And Crystal = only the enemy barrier and crystal",
					Callback = function(v) S.WarsTarget = tostring(v or "Enemies And Base") end })
				questSec:CreateDropdown({ Name = "Ghost Target", Options = { "Strongest", "Closest" }, Default = S.GhostTarget,
					Note = "town ghosts: the strongest first (Vengeful, Haunted) or the closest",
					Callback = function(v) S.GhostTarget = tostring(v or "Strongest") end })
				farmSec:CreateDropdown({ Name = "Shooting Star Mode", Options = { "Hold", "Bat" }, Default = S.StarMode,
					Note = "Hold = the game's hold and catch remotes; Bat = hits it with the bat",
					Callback = function(v) S.StarMode = tostring(v or "Hold") end })
				alertSec:CreateToggle({ Name = "Notify When Backpack Is Full", Default = false,
					Note = "tells you once when the game's capacity label shows n/n",
					Callback = function(on) K.setFull(on == true) end })
				sec:CreateToggle({ Name = "Run To Safezone When Chased", Default = false, NoRestore = true,
					Note = "a monster chases you in the dimension: flies to the dimension spawn (an egg in your hands is never dropped)",
					Callback = function(on) K.escapeOn = on == true end })
				alertSec:CreateToggle({ Name = "Event Alerts", Default = true,
					Note = "Phantom Express arrival, Blood Moon, shooting star, portal state",
					Callback = function(on) K.alertsOn = on == true end })

				travelSec:CreateButton({ Name = "Halloween Shop", ButtonText = "Fly", Callback = function()
					task.spawn(function()
						if game:GetService("Players").LocalPlayer:GetAttribute("InHalloweenDimension") ~= true then K.enter() end
						K.openShop()
					end)
				end })
				travelSec:CreateButton({ Name = "Soul Shop (Spirit Guardian)", ButtonText = "Fly", Callback = function() task.spawn(K.openSoulShop) end })
				travelSec:CreateButton({ Name = "Enter Halloween Dimension", ButtonText = "Tween", Callback = function() task.spawn(K.enter, nil, "tween") end })
				travelSec:CreateButton({ Name = "Back To The World", ButtonText = "Tween", Callback = function() task.spawn(K.leave, nil, "tween") end })

				travelSec:CreateSlider({ Name = "Halloween Fly Speed", Min = 50, Max = 115, Default = S.SpeedPct, Increment = 1, AllowDecimals = false,
					Note = "% of your walk speed; 115 is the maximum (faster = the server rewinds you)",
					Callback = function(v) S.SpeedPct = math.min(tonumber(v) or 110, 115) end })
				travelSec:CreateSlider({ Name = "Halloween Fly Height", Min = 5, Max = 120, Default = S.FlyHeight, Increment = 5, AllowDecimals = false,
					Callback = function(v) S.FlyHeight = tonumber(v) or 30 end })
				questSec:CreateSlider({ Name = "Phantom Express Stay", Min = 20, Max = 600, Default = S.TrainStay, Increment = 10, AllowDecimals = false,
					Note = "seconds spent in the train town before Auto Board uses Return to Halloween (only when the game enables the prompt)",
					Callback = function(v) S.TrainStay = tonumber(v) or 90 end })
				questSec:CreateButton({ Name = "Copy Quest State", ButtonText = "Copy", ConfirmText = "Copied",
					Callback = function() K.copyScan() end })
				K.HubReady = true
			end)
			if not okHalloween then
				warn("[Linkhive] Halloween section: " .. tostring(errHalloween))
				pcall(function() LinkhiveLib.Banner("Halloween section failed: " .. tostring(errHalloween), 15) end)
			end
		end
	end

	do
		local eventsTab = lib.eventsTab
		if eventsTab then
			local hollowSection = eventsTab:CreateSection({ Name = "The Hollow", Expanded = true })
			local rallyStatus = hollowSection:CreateText({ Name = "Status", Text = "Idle" })

			local autoRally = false
			local autoJoin = false
			local raceSpeedScale = 1.4

			local eventShopSection = eventsTab:CreateSection({ Name = "Event Shop", Expanded = false })
			local shopStatus = eventShopSection:CreateText({ Name = "Status", Text = "Idle" })
			local autoBuyShop = false
			local eventOffers = { "MutationToken", "CashBooster", "SpeedBoost", "TreadmillBoost", "RacingBat" }
			pcall(function()
				local raceData = safeRequire(function() return ReplicatedStorage.Data.RaceRally end)
				if raceData and raceData.OrderedOffers then
					local realOffers = {}
					for _, off in ipairs(raceData.OrderedOffers()) do
						if off and (off.Id or off.Name or off._id) then
							table.insert(realOffers, tostring(off.Id or off.Name or off._id))
						end
					end
					if #realOffers > 0 then eventOffers = realOffers end
				end
			end)
			local selectedShopTarget = eventOffers[1] or "MutationToken"

			local function raceJoined()
				return localPlayer:GetAttribute("RaceId") ~= nil
			end

			local function joinOpen()
				local endsAt = workspace:GetAttribute("TheHollowJoinEndsAt")
				return type(endsAt) == "number" and endsAt > workspace:GetServerTimeNow()
			end

			local function findTrack()
				local raceId = localPlayer:GetAttribute("RaceId")
				if type(raceId) == "string" then
					for _, track in ipairs(game:GetService("CollectionService"):GetTagged("RaceTrack")) do
						if track.Name == raceId then return track end
					end
				end
				return workspace:FindFirstChild("TheHollowTrack")
			end

			local goHeat = CTN_NO_VIRTUALIZE(function(track)
				local heats = track and track:FindFirstChild("RaceHeats")
				return heats and heats:FindFirstChild(tostring(localPlayer:GetAttribute("RaceHeat")))
			end)

			local driveRace = CTN_NO_VIRTUALIZE(function(track, speedScale, isCancelled, onProgress)
				local RunService = game:GetService("RunService")
				local okRace, MountRace = pcall(require, ReplicatedStorage.Data.MountRace)
				local okPath, TrackPath = pcall(require, ReplicatedStorage.Shared.Modules.RaceTrackPath)
				if not (okRace and okPath) then
					return "race modules not found"
				end
				local topSpeed = 120
				pcall(function()
					topSpeed = require(ReplicatedStorage.Shared.Flags.MountRaceFlags).TopSpeed:Get()
				end)
				local speed = topSpeed * speedScale
				local heat = goHeat(track)
				local character = localPlayer.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not (character and root and track and track:FindFirstChild("AttachmentTrack")) then
					return "race mount or track path not found"
				end
				local function readyMount()
					local found = character:FindFirstChild("RaceMount")
					if found and found:FindFirstChild("HumanoidRootPart") and found:FindFirstChild("Hitbox") then
						return found
					end
				end
				local mount = readyMount()
				local mountWaitEnds = os.clock() + 10
				while not mount and os.clock() < mountWaitEnds and not isCancelled() do
					task.wait(0.1)
					mount = readyMount()
				end
				if not mount then
					return "race mount not found"
				end
				local ok, path = pcall(TrackPath.new, track.AttachmentTrack)
				if not ok then
					return "track path: " .. tostring(path)
				end
				local controller
				if type(filtergc) == "function" then
					pcall(function()
						for _, t in ipairs(filtergc("table", { Keys = { "AirSeconds", "Launched", "Rig" } }, false)) do
							if type(t.Rig) == "table" and t.Rig.Root == root then
								controller = t
								break
							end
						end
					end)
				end
				local finishedAt = localPlayer:GetAttribute("RaceFinishTime")
				local distance = path:Project(root.Position, 0, path.Length, path.Length)
				local lastReport = 0
				local lostSince
				while not isCancelled() do
					local dt = math.min(RunService.Heartbeat:Wait(), 0.25)
					if localPlayer:GetAttribute("RaceFinishTime") ~= finishedAt or (heat and heat:GetAttribute("RacePhase") == "Results") then
						return "finished"
					end
					if not root.Parent then
						return "character gone"
					end
					mount = readyMount()
					if not mount then
						lostSince = lostSince or os.clock()
						if os.clock() - lostSince > 10 then
							return "race mount lost"
						end
						continue
					end
					lostSince = nil
					distance += speed * dt
					local frame = MountRace.RiderFrame(mount, path:FrameAt(distance))
					if controller then
						controller:Place(frame)
					else
						root.CFrame = frame
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
					end
					if os.clock() - lastReport > 0.4 then
						lastReport = os.clock()
						pcall(onProgress, distance, path.Length)
					end
				end
				return "cancelled"
			end)

			local function goAt(track)
				local heat = goHeat(track)
				return heat and tonumber(heat:GetAttribute("RaceGoAt")) or nil
			end

			local function findEventRemotes()
				local remotes = {}
				local net = ReplicatedStorage:FindFirstChild("Packages") and ReplicatedStorage.Packages:FindFirstChild("Networking")
				if net then
					remotes.Buy = net:FindFirstChild("RF/RaceRally/AskBuy")
					remotes.Enter = net:FindFirstChild("RF/TheHollow/AskEnter")
				end
				return remotes
			end

			local buyEventItem = CTN_JIT(function(itemId)
				local remotes = findEventRemotes()
				if remotes.Buy and remotes.Buy:IsA("RemoteFunction") then
					local ok, res = pcall(remotes.Buy.InvokeServer, remotes.Buy, itemId or "MutationToken")
					shopStatus:Set(ok and ("Purchased: " .. tostring(itemId or "MutationToken")) or ("Purchase failed: " .. tostring(res)))
					return ok
				end
				shopStatus:Set("Event buy remote not detected")
				return false
			end)

			local enterHollow = CTN_JIT(function()
				local enter = findEventRemotes().Enter
				if not (enter and enter:IsA("RemoteFunction")) then
					return "join remote not found"
				end
				local ok, joined, reason = pcall(enter.InvokeServer, enter)
				if ok and joined then
					return nil
				end
				return ok and tostring(reason or "refused") or tostring(joined)
			end)

			local rallyGen = 0
			local rallyRun = false
			local nextJoinAt = 0
			local nextBuyAt = 0

			hollowSection:CreateToggle({
				Name = "Auto Race",
				Note = "Rides every lap of The Hollow on the track spline as soon as the race starts",
				Default = false,
				Callback = function(enabled)
					autoRally = enabled == true
					if not autoRally then
						rallyGen += 1
						rallyRun = false
						saeApi.ReleaseMovement("rally")
						rallyStatus:Set("Idle")
					end
				end,
			})

			hollowSection:CreateToggle({
				Name = "Auto Join",
				Note = "Presses Teleport To Race for you whenever you are not in a race",
				Default = false,
				Callback = function(enabled)
					autoJoin = enabled == true
				end,
			})

			hollowSection:CreateSlider({
				Name = "Race Speed",
				Note = "% of the mount's top speed; 160 is a boost pad, faster and the server stops counting your laps",
				Min = 100,
				Max = 160,
				Default = 140,
				Increment = 5,
				Unit = "%",
				Callback = function(val)
					raceSpeedScale = math.clamp((tonumber(val) or 140) / 100, 1, 1.6)
				end,
			})

			eventShopSection:CreateToggle({
				Name = "Auto Buy Limited Items",
				Note = "Automatically buy limited event shop items when funds are available",
				Default = false,
				Callback = function(enabled)
					autoBuyShop = enabled == true
				end,
			})

			eventShopSection:CreateDropdown({
				Name = "Target Item",
				Options = eventOffers,
				Default = selectedShopTarget,
				Callback = function(sel)
					selectedShopTarget = sel
				end,
			})

			eventShopSection:CreateButton({
				Name = "Buy Limited Item",
				Note = "Attempt to purchase the active limited event item once",
				Callback = function()
					buyEventItem(selectedShopTarget)
				end,
			})

			scheduler.Add(function()
				if autoBuyShop and os.clock() >= nextBuyAt then
					nextBuyAt = os.clock() + 5
					pcall(buyEventItem, selectedShopTarget)
				end

				if not autoRally and not autoJoin then
					return false
				end

				if not raceJoined() then
					if saeApi.Movement.Owner == "rally" then
						rallyGen += 1
						rallyRun = false
						saeApi.ReleaseMovement("rally")
					end
					if not autoJoin then
						rallyStatus:Set("Not in a race - enable Auto Join to enter")
						return false
					end
					if saeApi.Steal and (saeApi.Steal.Active or saeApi.Steal.Carrying) then
						rallyStatus:Set("Waiting for Auto Steal before entering")
						return false
					end
					if os.clock() >= nextJoinAt then
						nextJoinAt = os.clock() + 3
						rallyStatus:Set(joinOpen() and "Entering The Hollow (race forming)" or "Entering The Hollow")
						task.spawn(function()
							local refused = enterHollow()
							if refused then
								rallyStatus:Set("Join refused: " .. refused)
							end
						end)
					end
					return false
				end

				if not autoRally or rallyRun then
					return false
				end

				local track = findTrack()
				local heat = goHeat(track)
				local phase = heat and heat:GetAttribute("RacePhase")
				local start = goAt(track)
				if phase ~= "Racing" or not start or workspace:GetServerTimeNow() < start then
					if heat and heat:GetAttribute("RaceWaitForOthers") == true or phase == "Joining" then
						rallyStatus:Set("Waiting for players...")
					elseif start then
						rallyStatus:Set(string.format("On the grid, go in %.0fs", math.max(0, start - workspace:GetServerTimeNow())))
					else
						rallyStatus:Set("On the grid - " .. tostring(phase or "waiting for the start"))
					end
					return false
				end

				if not saeApi.ClaimMovement("rally") then
					return false
				end

				local curGen = rallyGen + 1
				rallyGen = curGen
				rallyRun = true

				task.spawn(function()
					local function isCancelled()
						return not autoRally or rallyGen ~= curGen or saeApi.Movement.Owner ~= "rally" or not raceJoined()
					end

					local heat = goHeat(track)
					local laps = tonumber(heat and heat:GetAttribute("RaceLaps")) or 3
					local result = driveRace(track, raceSpeedScale, isCancelled, function(distance, length)
						local lap = tonumber(localPlayer:GetAttribute("RaceLap")) or 1
						rallyStatus:Set(string.format("Lap %d/%d - %d%%", lap, laps, math.floor((distance % length) / length * 100)))
					end)
					if result ~= "finished" and not isCancelled() then
						rallyStatus:Set("Race drive stopped: " .. tostring(result))
					end

					if not raceJoined() then
						local place = localPlayer:GetAttribute("RaceFinishPlace")
						rallyStatus:Set(place and ("Finished, place " .. tostring(place)) or "Race over")
					end
					rallyRun = false
					saeApi.ReleaseMovement("rally")
					scheduler.Wake()
				end)

				return false
			end)
		end
	end

	lib.pendingTabs[#lib.pendingTabs + 1] = {
		name = "Developer",
		build = function(tab)
			local section = tab:CreateSection({ Name = "Team", Expanded = true })
			section:CreateText({
				Name = "Who builds Linkhive",
				Text = "The developers behind Linkhive and its Steal An Egg automation suite.",
			})
			section:CreateButton({
				Name = "Linkhive.lol",
				Note = "Lead Developer",
				Icon = AIRFLOW_ICON,
				IconSize = 32,
				UntintIcon = true,
				Callback = function()
					if type(v.Notify) == "function" then
						pcall(v.Notify, "Linkhive.lol", "Lead Developer", 4)
					end
				end,
			})
			section:CreateButton({
				Name = "afkar.lol",
				Note = "Developer",
				Icon = AFKAR_AVATAR,
				IconSize = 32,
				UntintIcon = true,
				Callback = function()
					if type(v.Notify) == "function" then
						pcall(v.Notify, "afkar.lol", "Developer", 4)
					end
				end,
			})
			section:CreateText({
				Name = "Credits",
				Text = "Interface built on Airflow-UI by PookiePepelsss.",
			})
		end,
	}

	local webhookState = {
		carryUid = nil,
		carryName = nil,
		carryRarity = 0,
		carryRarityName = "Unknown",
		finishedAt = 0,
		sentAt = 0,
	}

	local webhookToggle, webhookUrl, webhookBotName
	local webhookSuccessToggle, webhookFailureToggle, webhookRareToggle, webhookRareDropdown
	local webhookStatusText

	local categoryForCarry = CTN_JIT(function(carryUid)
		local safeCarry = type(saeApi) == "table" and saeApi.SafeCarry or nil
		if type(safeCarry) == "table" and safeCarry.Category ~= nil then
			return safeCarry.Category
		end
		local records = fieldRecords()
		if records then
			for _, record in pairs(records) do
				if type(record) == "table" and tostring(record.Uid) == tostring(carryUid) then
					return record.AssetCategory or record.AssetId
				end
			end
		end
		return nil
	end)

	local httpPostJson = CTN_JIT(function(url, body)
		local sender
		if typeof(request) == "function" then
			sender = request
		elseif typeof(http_request) == "function" then
			sender = http_request
		elseif type(getgenv) == "function" then
			local env = getgenv()
			if type(env) == "table" then
				if type(env.request) == "function" then
					sender = env.request
				elseif type(env.http_request) == "function" then
					sender = env.http_request
				elseif type(env.http) == "table" and type(env.http.request) == "function" then
					sender = env.http.request
				end
			end
		end
		if type(sender) ~= "function" then
			return false, "This executor cannot send web requests"
		end
		local ok, result = pcall(sender, {
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = body,
		})
		if not ok then return false, tostring(result) end
		local status = type(result) == "table" and tonumber(result.StatusCode or result.Status) or nil
		if status and (status < 200 or status >= 300) then
			return false, "Discord replied with HTTP " .. tostring(status)
		end
		return true, nil
	end)

	local webhookColour = CTN_JIT(function(kind)
		if kind == "success" then return 0x2E7D32 end
		if kind == "failure" then return 0xB3261E end
		return 0xFFC700
	end)

	local webhookSetStatus = CTN_JIT(function(message)
		if webhookStatusText then webhookStatusText:Set(tostring(message)) end
	end)

	local webhookSend = CTN_JIT(function(title, description, colour)
		if not webhookUrl then return false, "The Webhook tab is not ready yet" end
		local url = tostring(webhookUrl:Get() or "")
		if url == "" then return false, "Add a Discord webhook URL first" end

		local now = os.clock()
		if now - webhookState.sentAt < 2 then
			return false, "One post every two seconds, Discord rate limits us"
		end
		webhookState.sentAt = now

		local botName = webhookBotName and tostring(webhookBotName:Get() or "") or ""
		if botName == "" then botName = "Linkhive" end

		local ok, encoded = pcall(function()
			return HttpService:JSONEncode({
				username = botName,
				embeds = {
					{
						title = tostring(title),
						description = tostring(description),
						color = colour,
						footer = { text = "Linkhive - Steal An Egg" },
						timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
					},
				},
			})
		end)
		if not ok then return false, "Could not encode the message" end
		return httpPostJson(url, encoded)
	end)

	local webhookTick = CTN_JIT(function()
		local steal = type(saeApi) == "table" and saeApi.Steal or nil
		if type(steal) ~= "table" then return end

		if steal.Carrying == true and type(steal.CarryUid) == "string" and steal.CarryUid ~= webhookState.carryUid then
			webhookState.carryUid = steal.CarryUid
			local name, rarityNumber, rarityName = describeEgg(categoryForCarry(steal.CarryUid))
			webhookState.carryName = name
			webhookState.carryRarity = rarityNumber
			webhookState.carryRarityName = rarityName
		end

		local finishedAt = tonumber(steal.LastFinishedAt) or 0
		if finishedAt <= 0 or finishedAt == webhookState.finishedAt then return end
		webhookState.finishedAt = finishedAt

		local hadEgg = webhookState.carryName ~= nil
		local eggName = webhookState.carryName or "an egg"
		local rarityNumber = webhookState.carryRarity or 0
		local rarityName = webhookState.carryRarityName or "Unknown"
		webhookState.carryUid = nil
		webhookState.carryName = nil

		saeApi.StealHistory = saeApi.StealHistory or {}
		local history = saeApi.StealHistory
		history[#history + 1] = { Name = eggName, Rarity = rarityName, Ok = hadEgg, At = os.clock() }
		if #history > 12 then table.remove(history, 1) end

		if not saeApi.Toggle(webhookToggle, false) then return end

		if hadEgg and saeApi.Toggle(webhookSuccessToggle, true) then
			local ok, err = webhookSend("Steal delivered",
				string.format("**%s** (%s) is safe on your plot.", eggName, rarityName),
				webhookColour("success"))
			webhookSetStatus(ok and ("Last post: delivered " .. eggName) or ("Post failed: " .. tostring(err)))
		elseif not hadEgg and saeApi.Toggle(webhookFailureToggle, false) then
			local ok, err = webhookSend("Steal failed",
				"Linkhive could not bring an egg home this time.",
				webhookColour("failure"))
			webhookSetStatus(ok and "Last post: steal failed" or ("Post failed: " .. tostring(err)))
		else
			webhookSetStatus("Nothing to post for that run")
		end

		if hadEgg and saeApi.Toggle(webhookRareToggle, false) then
			local minimum = 0
			if webhookRareDropdown then
				minimum = tonumber(RARE_NUMBER_BY_NAME[tostring(webhookRareDropdown:Get())]) or 0
			end
			if minimum > 0 and rarityNumber >= minimum then
				webhookSend("Rare egg stolen",
					string.format("**%s** came home with a %s rarity.", eggName, rarityName),
					webhookColour("rare"))
				webhookSetStatus("Last post: rare egg " .. eggName)
			end
		end
	end)

	scheduler.Add(function()
		webhookTick()
		return false
	end)

	lib.pendingTabs[#lib.pendingTabs + 1] = {
		name = "Webhook",
		build = function(tab)
			local section = tab:CreateSection({ Name = "Discord Webhook", Expanded = true })
			section:CreateText({
				Name = "How it works",
				Text = "Paste a Discord webhook URL, switch the sender on and pick the events you want. Linkhive then posts a short embed whenever a steal run finishes.",
			})
			webhookUrl = section:CreateInput({
				Name = "Webhook URL",
				Placeholder = "https://discord.com/api/webhooks/...",
				Default = "",
			})
			webhookBotName = section:CreateInput({
				Name = "Bot name",
				Placeholder = "Linkhive",
				Default = "Linkhive",
			})
			webhookToggle = section:CreateToggle({
				Name = "Enable webhook",
				Note = "Nothing is posted while this is off",
				Default = false,
			})

			local eventsSection = tab:CreateSection({ Name = "Events", Expanded = true })
			webhookSuccessToggle = eventsSection:CreateToggle({
				Name = "Steal success",
				Note = "Post when an egg reaches your plot",
				Default = true,
			})
			webhookFailureToggle = eventsSection:CreateToggle({
				Name = "Steal failed",
				Note = "Post when a run ends without an egg",
				Default = false,
			})
			webhookRareToggle = eventsSection:CreateToggle({
				Name = "Rare egg",
				Note = "Extra post when the stolen egg is rare",
				Default = false,
			})

			local rareOptions = RARE_OPTIONS
			local rareDefault = rareOptions[math.max(2, #rareOptions - 3)] or rareOptions[#rareOptions] or "Any"
			webhookRareDropdown = eventsSection:CreateDropdown({
				Name = "Rare from",
				Note = "Eggs at this rarity and above count as rare",
				Options = rareOptions,
				Default = rareDefault,
			})

			local testSection = tab:CreateSection({ Name = "Test", Expanded = true })
			webhookStatusText = testSection:CreateText({ Name = "Status", Text = "Idle" })
			testSection:CreateButton({
				Name = "Send test message",
				Note = "Posts a sample embed to the URL above",
				Icon = "send",
				Callback = function()
					if tostring(webhookUrl:Get() or "") == "" then
						webhookSetStatus("Add a webhook URL first")
						return
					end
					local ok, err = webhookSend("Linkhive test",
						"If you can read this, the webhook is wired up correctly.",
						webhookColour("rare"))
					webhookSetStatus(ok and "Test message sent" or ("Test failed: " .. tostring(err)))
				end,
			})
			testSection:CreateButton({
				Name = "Clear status",
				Note = "Reset the line above",
				Callback = function() webhookSetStatus("Idle") end,
			})
		end,
	}

	local UPDATES_URL = tostring(lib.LH_UI_BASE or "") .. "Linkhive_Updates.luau"

	local parseUpdateFeed = CTN_JIT(function(text)
		if type(text) ~= "string" or #text < 8 then return nil end
		local ls = (type(lib.resolveLoadstring) == "function" and lib.resolveLoadstring()) or loadstring
		if typeof(ls) == "function" then
			local okChunk, chunk = pcall(ls, text)
			if okChunk and typeof(chunk) == "function" then
				local okRun, data = pcall(chunk)
				if okRun and type(data) == "table" then return data end
			end
		end
		local okJson, data = pcall(function() return HttpService:JSONDecode(text) end)
		if okJson and type(data) == "table" then return data end
		return nil
	end)

	local fetchUpdateFeed = CTN_JIT(function()
		local remote
		local ok, err = pcall(function() remote = game:HttpGet(UPDATES_URL) end)
		if ok and type(remote) == "string" and #remote > 8 then
			local data = parseUpdateFeed(remote)
			if data then return data end
		end
		return nil, tostring(err or "Failed to load update feed from URL")
	end)

	lib.pendingTabs[#lib.pendingTabs + 1] = {
		name = "Updates",
		build = function(tab)
			local section = tab:CreateSection({ Name = "What's new", Expanded = true })
			local versionText = section:CreateText({ Name = "Version", Text = "Checking for updates..." })
			local changesText = section:CreateText({ Name = "Changes", Text = " " })

			local loadFeed = CTN_JIT(function()
				local data, err = fetchUpdateFeed()
				if not data then
					versionText:Set("Update feed unavailable")
					changesText:Set(tostring(err or "Try again in a moment."))
					return
				end

				local version = tostring(data.Version or data.version or "unknown")
				local released = data.Released or data.released or data.Date or data.date
				versionText:Set(released and string.format("Version %s   -   %s", version, tostring(released)) or ("Version " .. version))

				local changes = data.Changes or data.changes or {}
				local lines = {}
				if type(changes) == "table" then
					for index, change in ipairs(changes) do
						if type(change) == "table" then
							local kind = change.Type or change.Kind or change.type or "Changed"
							local body = change.Text or change.Change or change.text or change.Description or ""
							lines[#lines + 1] = string.format("%d. [%s] %s", index, tostring(kind), tostring(body))
						elseif type(change) == "string" then
							lines[#lines + 1] = string.format("%d. %s", index, change)
						end
					end
				end
				changesText:Set(#lines > 0 and table.concat(lines, "\n") or "No changes listed for this build.")
			end)

			section:CreateButton({
				Name = "Check for updates",
				Note = "Fetch the changelog again",
				Icon = "refresh-cw",
				Callback = function() loadFeed() end,
			})

			task.delay(0.6, function() pcall(loadFeed) end)
		end,
	}
end
end

v:Finalize({ Window = linkhiveWindow, MainTab = defaultTab, ShowMainTab = true })

task.defer(CTN_NO_VIRTUALIZE(function()
	for i = 1, 3 do
		RunService.Heartbeat:Wait()
	end

	if type(saeApi.RestoreStealPanel) == "function" then
		local ok, err = pcall(saeApi.RestoreStealPanel)
		if not ok and fn then
			pcall(fn, "[Linkhive] RestoreStealPanel error: " .. tostring(err))
		end
	end
end))

