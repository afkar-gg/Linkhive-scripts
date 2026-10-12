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

local getconnections, queue_on_teleport, queueonteleport, loadstring, WebSocket, syn, fluxus = nil, nil, nil, nil, nil, nil, nil

local lib = {
	handles = {},
	states = {},
	ThemeHooks = {},
	mainWindow = nil,
	eventsWindow = nil,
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

	local CONFIG_FILE = "Linkhive_Config.json"
	local store = {}
	pcall(function()
		if isfile and isfile(CONFIG_FILE) then
			local d = HttpService:JSONDecode(readfile(CONFIG_FILE))
			if type(d) == "table" then store = d end
		end
	end)
	local saving = false
	local function saveSoon()
		if saving then return end
		saving = true
		task.delay(0.6, function()
			saving = false
			pcall(function() if writefile then writefile(CONFIG_FILE, HttpService:JSONEncode(store)) end end)
		end)
	end
	local function setStored(key, v) store[key] = v; saveSoon() end

	local function newSignalList()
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
	end

	local C = {
		BG       = Color3.fromHex("#FFC700"),
		HEADER   = Color3.fromHex("#FFC700"),
		ROW      = Color3.fromHex("#FFF0C4"),
		OFF_BG   = Color3.fromHex("#F2B900"),
		ON_BG    = Color3.fromHex("#5C4200"),
		BORDER   = Color3.fromHex("#C79400"),
		TEXT     = Color3.fromHex("#2B1F00"),
		WHITE    = Color3.fromHex("#FFFFFF"),
		SILVER   = Color3.fromHex("#7A5F00"),
		SILVER2  = Color3.fromHex("#8A6B00"),
		MOONTEXT = Color3.fromHex("#FFE9A8"),
		DIM      = Color3.fromHex("#9A7B00"),
		MOON     = Color3.fromHex("#5C4200"),
		MOON2    = Color3.fromHex("#3A2A00"),
		TABIDLE  = Color3.fromHex("#7A5F00"),
		GOLD     = Color3.fromHex("#5C4200"),
		YELLOW   = Color3.fromHex("#5C4200"),
		RED      = c3(179, 38, 30),
		GREEN    = c3(30, 122, 60),
		DEEP1    = Color3.fromHex("#FFF6DC"),
		DEEP2    = Color3.fromHex("#FFE9A8"),
		DEEP3    = Color3.fromHex("#C79400"),
		DEEP4    = Color3.fromHex("#5C4200"),
	}
	C.ACCENT, C.ACCENT2 = C.MOON, C.MOON2
	C.TRACKOFF = C.OFF_BG

	--!mv:omit
	local function corner(inst, r)
		local c = Instance.new("UICorner", inst)
		c.CornerRadius = UDim.new(0, r or 8)
		return c
	end
	--!mv:omit
	local function stroke(inst, col, th, tr)
		local s = Instance.new("UIStroke", inst)
		s.Color = col or C.BORDER; s.Thickness = th or 1; s.Transparency = tr or 0
		return s
	end
	--!mv:omit
	local function label(parent, text, size, color, font, ax, ay)
		local l = Instance.new("TextLabel", parent)
		l.BackgroundTransparency = 1
		l.Size = size or UDim2.new(1, 0, 1, 0)
		l.Text = text or ""; l.TextSize = 13
		l.TextColor3 = color or C.TEXT
		l.Font = font or Enum.Font.GothamMedium
		l.TextXAlignment = ax or Enum.TextXAlignment.Left
		l.TextYAlignment = ay or Enum.TextYAlignment.Center
		return l
	end
	--!mv:omit
	local function liveGrad(inst)
		local old = inst:FindFirstChild("TextGrad")
		if old then old:Destroy() end
		local g = Instance.new("UIGradient", inst)
		g.Name = "TextGrad"
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.DEEP4),
			ColorSequenceKeypoint.new(0.25, C.MOON2),
			ColorSequenceKeypoint.new(0.5, C.DEEP4),
			ColorSequenceKeypoint.new(0.75, C.MOON2),
			ColorSequenceKeypoint.new(1, C.DEEP4),
		})
		return g
	end
	--!mv:omit
	local function addLivingStroke(parent, thickness)
		local s = Instance.new("UIStroke", parent)
		s.Color = C.DEEP3; s.Thickness = thickness or 1.5
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local g = Instance.new("UIGradient", s)
		g.Rotation = 45
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.DEEP4),
			ColorSequenceKeypoint.new(0.25, C.DEEP3),
			ColorSequenceKeypoint.new(0.5, C.DEEP4),
			ColorSequenceKeypoint.new(0.75, C.DEEP3),
			ColorSequenceKeypoint.new(1, C.DEEP4),
		})
		return s
	end
	--!mv:omit
	local function makeSwitch(parent, initial)
		local pill = Instance.new("Frame", parent)
		pill.Size = UDim2.new(0, 40, 0, 20)
		pill.BackgroundColor3 = initial and C.ON_BG or C.OFF_BG
		pill.BackgroundTransparency = 0.1
		pill.BorderSizePixel = 0
		corner(pill, 10); addLivingStroke(pill, 1)
		local knob = Instance.new("Frame", pill)
		knob.Size = UDim2.new(0, 14, 0, 14)
		knob.Position = initial and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
		knob.BackgroundColor3 = initial and C.WHITE or C.SILVER2
		knob.BorderSizePixel = 0
		corner(knob, 7)
		local btn = Instance.new("TextButton", pill)
		btn.Size = UDim2.new(1, 0, 1, 0); btn.BackgroundTransparency = 1; btn.Text = ""
		local function setState(on)
			TweenService:Create(pill, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{BackgroundColor3 = on and C.ON_BG or C.OFF_BG}):Play()
			TweenService:Create(knob, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{Position = on and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7),
				 BackgroundColor3 = on and C.WHITE or C.SILVER2}):Play()
		end
		return pill, btn, setState
	end
	local function guiParent()
		if typeof(gethui) == "function" then
			local ok, r = pcall(gethui)
			if ok and typeof(r) == "Instance" then return r end
		end
		return game:GetService("CoreGui")
	end
	--!mv:omit
	local function drag(handle, target)
		local dragging, dragStart, startPos = false, nil, nil
		handle.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = true; dragStart = inp.Position; startPos = target.Position
			end
		end)
		UIS.InputChanged:Connect(function(inp)
			if not dragging then return end
			if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
				local d = inp.Position - dragStart
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end)
		UIS.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "LinkhiveGui"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset = true
	pcall(function() gui.Parent = guiParent() end)
	if not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
	lib.Gui = gui

	lib.UI = {C = C, corner = corner, stroke = stroke, label = label, liveGrad = liveGrad,
		addLivingStroke = addLivingStroke, makeSwitch = makeSwitch, gui = gui,
		Tween = TweenService, drag = drag, Shimmer = function() end}

	local AIRFLOW_URL = "https://raw.githubusercontent.com/PookiePepelsss/Airflow-UI/refs/heads/main/Source.luau"
	local AIRFLOW_CACHE = "Linkhive_Airflow.luau"
	local AIRFLOW_ICON = "rbxassetid://95796400321273"
	local AIRFLOW_ICON_ID = AIRFLOW_ICON:match("(%d+)") or AIRFLOW_ICON
	local HUB_NAME = "Linkhive"

	pcall(function()
		local roots = {guiParent(), game:GetService("CoreGui"), Players.LocalPlayer:FindFirstChild("PlayerGui")}
		for _, root in ipairs(roots) do
			if typeof(root) == "Instance" then
				local old = root:FindFirstChild(HUB_NAME)
				if old then old:Destroy() end
			end
		end
	end)

	local Airflow
	do
		local function resolveLoadstring()
			local fn = loadstring
			if typeof(fn) ~= "function" and type(getgenv) == "function" then fn = getgenv().loadstring end
			if typeof(fn) ~= "function" and type(getfenv) == "function" then
				local env = getfenv(0)
				if env then fn = env.loadstring end
			end
			return fn
		end

		local src
		pcall(function()
			if type(isfile) == "function" and isfile(AIRFLOW_CACHE) then
				local cached = readfile(AIRFLOW_CACHE)
				if type(cached) == "string" and #cached > 2000 then src = cached end
			end
		end)
		if not src then
			pcall(function() src = game:HttpGet(AIRFLOW_URL) end)
			if type(src) == "string" and #src > 2000 then
				pcall(function() if type(writefile) == "function" then writefile(AIRFLOW_CACHE, src) end end)
			end
		end

		local ls = resolveLoadstring()
		if type(src) == "string" and typeof(ls) == "function" then
			local ok, res = pcall(function() return ls(src)() end)
			if ok and type(res) == "table" then Airflow = res end
		end
		if not Airflow then
			lib.LoadFailed = true
			warn("[Linkhive] Airflow-UI could not be loaded (no HttpGet / no loadstring). The window will stay empty.")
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
				Success = c3(30, 122, 60),
				Warning = Color3.fromHex("#8A5A00"),
				Error = c3(179, 38, 30),
			})
			Airflow:SetTheme("Linkhive")
		end)
	end

	lib.ThemeNames = {"Linkhive"}
	lib.ThemeName = "Linkhive"
	lib.SetTheme = function() end
	lib.RunThemeHooksFrom = function() end

	lib.NoAnim = false
	lib.SoundOn = true
	lib.ParticlesOn = false
	lib.AnimUser = true
	lib.AnimAuto = true
	lib.SetNoAnim = function(on) lib.NoAnim = on == true; lib.AnimUser = not lib.NoAnim end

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

	--!mv:omit
	local function notifyImpl(title, text, dur)
		pcall(function()
			if Airflow and Airflow.Notify then
				Airflow:Notify({
					Title = tostring(title or ""),
					Content = tostring(text or ""),
					Icon = "info",
					Type = "Info",
					Duration = tonumber(dur) or 4,
				})
			end
		end)
	end
	lib.Notify = notifyImpl

	local bannerToken = 0
	--!mv:omit
	local function bannerImpl(text, dur)
		pcall(function()
			bannerToken = bannerToken + 1
			local mine = bannerToken
			local old = gui:FindFirstChild("LinkhiveBanner")
			if old then old:Destroy() end
			local f = Instance.new("TextLabel", gui)
			f.Name = "LinkhiveBanner"
			f.AnchorPoint = Vector2.new(0.5, 0)
			f.Position = UDim2.new(0.5, 0, 0, 42)
			f.Size = UDim2.new(0, 0, 0, 24); f.AutomaticSize = Enum.AutomaticSize.X
			f.BackgroundColor3 = C.BG; f.BackgroundTransparency = 0.2
			f.BorderSizePixel = 0; f.ZIndex = 920
			f.Text = tostring(text or ""); f.Font = Enum.Font.GothamBold; f.TextSize = 10
			f.TextColor3 = C.TEXT
			local pad = Instance.new("UIPadding", f)
			pad.PaddingLeft = UDim.new(0, 12); pad.PaddingRight = UDim.new(0, 12)
			corner(f, 12); addLivingStroke(f, 1.2)
			local sc = Instance.new("UIScale", f); sc.Scale = 0.85
			TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
			task.delay(tonumber(dur) or 5, function()
				if bannerToken == mine and f.Parent then
					TweenService:Create(f, TweenInfo.new(0.3), {BackgroundTransparency = 1, TextTransparency = 1}):Play()
					task.delay(0.3, function() pcall(function() f:Destroy() end) end)
				end
			end)
		end)
	end
	lib.Banner = bannerImpl

	local riskToken = 0
	--!mv:omit
	local function riskBadgeImpl(title, text, dur)
		pcall(function()
			riskToken = riskToken + 1
			local mine = riskToken
			local old = gui:FindFirstChild("LinkhiveRisk")
			if old then old:Destroy() end
			local f = Instance.new("Frame", gui)
			f.Name = "LinkhiveRisk"
			f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.new(0.5, 0, 0.5, 0)
			f.Size = UDim2.new(0, 300, 0, 92)
			f.BackgroundColor3 = C.BG; f.BackgroundTransparency = 0.15
			f.BorderSizePixel = 0; f.ZIndex = 930
			corner(f, 14)
			local st = Instance.new("UIStroke", f)
			st.Color = C.RED; st.Thickness = 2.5; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			local t = label(f, tostring(title or ""), UDim2.new(1, -20, 0, 18), C.RED, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
			t.Position = UDim2.new(0, 10, 0, 8); t.TextSize = 12; t.ZIndex = 931
			local d = label(f, tostring(text or ""), UDim2.new(1, -24, 0, 56), C.SILVER, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
			d.Position = UDim2.new(0, 12, 0, 28); d.TextSize = 10; d.TextWrapped = true
			d.TextYAlignment = Enum.TextYAlignment.Top; d.ZIndex = 931
			local sc = Instance.new("UIScale", f); sc.Scale = 0.85
			TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
			local endAt = os.clock() + (tonumber(dur) or 10)
			task.spawn(function()
				local dim = false
				while riskToken == mine and f.Parent and os.clock() < endAt do
					dim = not dim
					TweenService:Create(st, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {Transparency = dim and 0.85 or 0}):Play()
					task.wait(0.3)
				end
				if riskToken == mine and f.Parent then
					TweenService:Create(f, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
					TweenService:Create(st, TweenInfo.new(0.3), {Transparency = 1}):Play()
					TweenService:Create(t, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
					TweenService:Create(d, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
					task.wait(0.35)
					pcall(function() f:Destroy() end)
				end
			end)
		end)
	end
	lib.RiskBadge = riskBadgeImpl

	--!mv:omit
	local function splashImpl(lines)
		pcall(function()
			lines = lines or {}
			local rowH = 17
			local hh = 54 + #lines * rowH
			local f = Instance.new("Frame", gui)
			f.Name = "LinkhiveSplash"
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.new(0.5, 0, 0.5, 0)
			f.Size = UDim2.new(0, 258, 0, hh)
			f.BackgroundColor3 = C.BG; f.BorderSizePixel = 0; f.ZIndex = 950
			corner(f, 10); addLivingStroke(f, 1.5)
			local bad = 0
			for _, ln in ipairs(lines) do if ln.Ok == false then bad = bad + 1 end end
			local t = label(f, "Linkhive", UDim2.new(1, -24, 0, 22), C.TEXT, Enum.Font.GothamBold)
			t.Position = UDim2.new(0, 14, 0, 8); t.TextSize = 15; t.ZIndex = 951; liveGrad(t)
			local sub = label(f, bad == 0 and "Everything loaded" or (bad .. " problem" .. (bad > 1 and "s" or "") .. " found"),
				UDim2.new(1, -24, 0, 12), bad == 0 and C.GREEN or C.MOON2, Enum.Font.GothamMedium)
			sub.Position = UDim2.new(0, 14, 0, 30); sub.TextSize = 9.5; sub.ZIndex = 951
			for i, ln in ipairs(lines) do
				local y = 50 + (i - 1) * rowH
				local dot = Instance.new("Frame", f)
				dot.Size = UDim2.new(0, 7, 0, 7); dot.Position = UDim2.new(0, 16, 0, y + 5)
				dot.BackgroundColor3 = ln.Ok and C.GREEN or C.RED; dot.BorderSizePixel = 0; dot.ZIndex = 951
				corner(dot, 4)
				local tx = label(f, ln.Text, UDim2.new(1, -40, 0, rowH), ln.Ok and C.SILVER or C.GOLD, Enum.Font.GothamMedium)
				tx.Position = UDim2.new(0, 30, 0, y); tx.TextSize = 9.5; tx.ZIndex = 951
				tx.TextTruncate = Enum.TextTruncate.AtEnd
			end
			task.delay(bad == 0 and 3.5 or 7, function()
				if f.Parent then pcall(function() f:Destroy() end) end
			end)
		end)
	end
	lib.Splash = splashImpl

	lib.GuideSeen = function() return store["GuideSeen"] == true end
	lib.MarkGuideSeen = function() setStored("GuideSeen", true) end

	do
		local acc, frames = 0, 0
		--!mv:omit
		local function onFpsFrame(dt)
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
		end
		RunService.RenderStepped:Connect(onFpsFrame)
	end

	local fireAtFinalize = {}
	local EVENT_SECTIONS = {["Dr Scramble Lab & Mech"] = true}

	local airflowSections = {}

	local function pathKey(section, name)
		return tostring(section.tab.name) .. ">" .. tostring(section.name) .. ">" .. tostring(name)
	end
	local function queueAf(section, fn)
		if section._afBuilt or lib._finalized then
			pcall(fn)
		else
			section._afQueue = section._afQueue or {}
			table.insert(section._afQueue, fn)
		end
	end
	local function register(section, cfg, h, kind)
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
	end
	local function applyExclusive(h, groupRef, value)
		if not (value and groupRef) then return end
		local on = {}
		for _, m in ipairs(groupRef.members) do
			if m ~= h and m:Get() then on[#on + 1] = m end
		end
		local extra = #on + 1 - (groupRef.max or 1)
		for i = 1, extra do if on[i] then on[i]:Set(false, true) end end
	end

	--!mv:omit
	local function compatRow(section, cfg, height)
		section.count = section.count + 1
		local holder = Instance.new("Frame", section.body)
		holder.Size = UDim2.new(1, 0, 0, height)
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = section.count * 1000
		holder:SetAttribute("sname", string.lower(tostring(cfg.Name or "")))
		local row = Instance.new("Frame", holder)
		row.Size = UDim2.new(1, -6, 1, 0)
		row.BackgroundColor3 = C.ROW; row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		corner(row, 10); addLivingStroke(row, 1)
		section._lastHolder = holder
		if cfg.Name then
			local l = label(row, tostring(cfg.Name), UDim2.new(1, -104, 0, 16), C.TEXT, Enum.Font.GothamBold)
			l.Position = UDim2.new(0, 10, 0, 5); l.TextSize = 11
			l.TextTruncate = Enum.TextTruncate.AtEnd
		end
		return row, holder
	end

	local Section = {}
	Section.__index = Section

	--!mv:omit
	local function afNote(cfg)
		if cfg.Note and cfg.Note ~= "" then return tostring(cfg.Note) end
		return nil
	end

	function Section:CreateToggle(cfg)
		local key = pathKey(self, cfg.Name)
		local value = cfg.Default == true
		local restored = false
		if store[key] ~= nil then value = store[key] == true; restored = value ~= (cfg.Default == true) end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "Toggle"}
		h._controller = {GetValue = function() return value end}
		local groupRef
		local paint = function() end
		local subRows = {}
		h._subs = subRows
		h._addSub = function(_, child)
			table.insert(subRows, child)
			if child._applyVisible then child._applyVisible(value == true) end
		end
		h._refreshSubs = function()
			for _, c in ipairs(subRows) do
				if c._applyVisible then c._applyVisible(value == true) end
			end
		end

		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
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
		else
			local row = compatRow(self, cfg, 30)
			local pill, click, setSwitch = makeSwitch(row, value)
			pill.Position = UDim2.new(1, -52, 0, 5)
			paint = function() setSwitch(value) end
			click.MouseButton1Click:Connect(function() h:Set(not value, true) end)
		end

		h.Set = function(_, v, fire)
			v = v == true
			if v == value then return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end) else paint() end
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
		if cfg.Callback and (value or restored) then table.insert(fireAtFinalize, function() cfg.Callback(value) end) end
		return h
	end

	function Section:CreateButton(cfg)
		local h = {Name = cfg.Name, Kind = "Button"}
		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
				local af = self.afTab:CreateButton({
					Name = cfg.Name,
					Desc = afNote(cfg),
					Callback = function() if cfg.Callback then task.spawn(cfg.Callback) end end,
				})
				h._af = af
				if h._btnText then pcall(function() af:SetText(tostring(h._btnText)) end) end
				if h._applyVis then h._applyVis() end
			end)
			function h.SetText(_, t)
				h._btnText = t
				if h._af then pcall(function() h._af:SetText(tostring(t)) end) end
			end
		else
			local row = compatRow(self, cfg, 30)
			local bw = 84
			local b = Instance.new("TextButton", row)
			b.Size = UDim2.new(0, bw, 0, 22); b.Position = UDim2.new(1, -(bw + 8), 0.5, -11)
			b.BackgroundColor3 = C.MOON; b.Text = tostring(cfg.ButtonText or "Run")
			b.TextColor3 = C.MOONTEXT; b.TextSize = 10; b.Font = Enum.Font.GothamBold; b.BorderSizePixel = 0
			corner(b, 7)
			b.MouseButton1Click:Connect(function()
				b.Text = tostring(cfg.ConfirmText or cfg.ButtonText or "Run")
				task.delay(1.2, function() b.Text = tostring(cfg.ButtonText or "Run") end)
				if cfg.Callback then task.spawn(cfg.Callback) end
			end)
			function h.SetText(_, t) b.Text = tostring(t) end
		end
		function h.Pulse() end
		register(self, cfg, h, "Button")
		return h
	end

	function Section:CreateText(cfg)
		local text = tostring(cfg.Text or "")
		local h = {Name = cfg.Name, Kind = "Text"}
		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
				local af = self.afTab:CreateParagraph({ Title = tostring(cfg.Name or ""), Content = text })
				h._af = af
				pcall(function() af:Set(text) end)
				if h._applyVis then h._applyVis() end
			end)
			function h.Set(_, t) text = tostring(t); if h._af then pcall(function() h._af:Set(text) end) end end
		else
			local row = compatRow(self, cfg, 46)
			local tx = label(row, text, UDim2.new(1, -20, 0, 0), C.SILVER, Enum.Font.GothamMedium)
			tx.Position = UDim2.new(0, 10, 0, 22); tx.TextSize = 10; tx.TextWrapped = true
			tx.AutomaticSize = Enum.AutomaticSize.Y
			tx.TextYAlignment = Enum.TextYAlignment.Top
			function h.Set(_, t) text = tostring(t); tx.Text = text end
		end
		function h.Get() return text end
		register(self, cfg, h, "Text")
		return h
	end

	function Section:CreateLabel(cfg)
		return self:CreateText({Name = cfg.Name, Text = cfg.Text})
	end

	function Section:CreateSlider(cfg)
		local key = pathKey(self, cfg.Name)
		local minV, maxV = tonumber(cfg.Min) or 0, tonumber(cfg.Max) or 100
		local inc = tonumber(cfg.Increment) or 1
		local value = tonumber(cfg.Default) or minV
		local restored = false
		if type(store[key]) == "number" then value = store[key]; restored = value ~= (tonumber(cfg.Default) or minV) end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "Slider"}
		local paint = function() end

		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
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
		else
			local row = compatRow(self, cfg, 40)
			local valBox = Instance.new("TextBox", row)
			valBox.Size = UDim2.new(0, 80, 0, 18); valBox.Position = UDim2.new(1, -88, 0, 4)
			valBox.BackgroundTransparency = 1; valBox.TextColor3 = C.ACCENT2
			valBox.Font = Enum.Font.GothamBold; valBox.TextSize = 10.5
			valBox.TextXAlignment = Enum.TextXAlignment.Right; valBox.ClearTextOnFocus = false
			local track = Instance.new("Frame", row)
			track.Size = UDim2.new(1, -20, 0, 6); track.Position = UDim2.new(0, 10, 1, -12)
			track.BackgroundColor3 = C.TRACKOFF; track.BorderSizePixel = 0; corner(track, 3)
			local fill = Instance.new("Frame", track)
			fill.Size = UDim2.new(0, 0, 1, 0); fill.BackgroundColor3 = C.ACCENT; fill.BorderSizePixel = 0; corner(fill, 3)
			local thumb = Instance.new("Frame", track)
			thumb.Size = UDim2.new(0, 14, 0, 14); thumb.AnchorPoint = Vector2.new(0.5, 0.5)
			thumb.BackgroundColor3 = C.WHITE; thumb.BorderSizePixel = 0; corner(thumb, 7); stroke(thumb, C.ACCENT, 2)
			local function isFocused()
				local ok, r = pcall(function() return valBox:IsFocused() end)
				return ok and r == true
			end
			paint = function()
				local t = maxV > minV and (value - minV) / (maxV - minV) or 0
				fill.Size = UDim2.new(t, 0, 1, 0); thumb.Position = UDim2.new(t, 0, 0.5, 0)
				if not isFocused() then
					valBox.Text = (inc % 1 ~= 0) and string.format("%g", value) or tostring(math.floor(value + 0.5))
					if cfg.Unit and cfg.Unit ~= "" then valBox.Text = valBox.Text .. " " .. cfg.Unit end
				end
			end
			local dragging = false
			track.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then dragging = true end
			end)
			UIS.InputEnded:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then dragging = false end
			end)
			UIS.InputChanged:Connect(function(inp)
				if not dragging then return end
				if inp.UserInputType ~= Enum.UserInputType.MouseMovement and inp.UserInputType ~= Enum.UserInputType.Touch then return end
				local a, s = track.AbsolutePosition, track.AbsoluteSize
				local rel = math.clamp((inp.Position.X - a.X) / math.max(s.X, 1), 0, 1)
				h:Set(minV + (maxV - minV) * rel, true)
			end)
			valBox.FocusLost:Connect(function()
				local n = tonumber(string.match(valBox.Text, "-?%d+%.?%d*"))
				if n then h:Set(n, true) else paint() end
			end)
			paint()
		end

		h.Set = function(_, v, fire)
			v = tonumber(v) or value
			v = math.clamp(v, minV, maxV)
			if inc > 0 and inc % 1 == 0 then v = minV + math.floor((v - minV) / inc + 0.5) * inc end
			if v == value then paint(); return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end) else paint() end
			setStored(key, v)
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, v) end
			subs.Fire(v)
		end
		function h.Get() return value end
		function h.GetValue() return value end
		function h.Subscribe(_, fn) return subs.Connect(fn) end
		register(self, cfg, h, "Slider")
		if cfg.Callback then table.insert(fireAtFinalize, function() cfg.Callback(value) end) end
		return h
	end

	function Section:CreateDropdown(cfg)
		local key = pathKey(self, cfg.Name)
		local options = cfg.Options or {}
		local value = cfg.Default
		if type(store[key]) == "string" and table.find(options, store[key]) then value = store[key] end
		if value == nil then value = options[1] end
		local subs = newSignalList()
		local h = {Name = cfg.Name, Kind = "Dropdown"}

		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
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
		else
			local row = compatRow(self, cfg, 30)
			local bw = 116
			local box = Instance.new("TextButton", row)
			box.Size = UDim2.new(0, bw, 0, 20); box.Position = UDim2.new(1, -(bw + 8), 0, 5)
			box.BackgroundColor3 = C.DEEP1; box.Text = tostring(value); box.TextColor3 = C.TEXT
			box.TextSize = 9.5; box.Font = Enum.Font.GothamBold; box.BorderSizePixel = 0
			box.TextXAlignment = Enum.TextXAlignment.Left; box.TextTruncate = Enum.TextTruncate.AtEnd
			corner(box, 6); addLivingStroke(box, 1)
			local pad = Instance.new("UIPadding", box)
			pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 16)
			local list = Instance.new("Frame", self.body)
			list.Visible = false; list.BackgroundColor3 = C.DEEP1; list.BorderSizePixel = 0
			list.Size = UDim2.new(1, -6, 0, 0); list.AutomaticSize = Enum.AutomaticSize.Y
			list.LayoutOrder = 999999; corner(list, 8); addLivingStroke(list, 1)
			local ll = Instance.new("UIListLayout", list)
			ll.Padding = UDim.new(0, 2); ll.SortOrder = Enum.SortOrder.LayoutOrder
			local lp = Instance.new("UIPadding", list)
			lp.PaddingTop = UDim.new(0, 4); lp.PaddingBottom = UDim.new(0, 4)
			lp.PaddingLeft = UDim.new(0, 4); lp.PaddingRight = UDim.new(0, 4)
			local function rebuild()
				for _, ch in ipairs(list:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
				for i, opt in ipairs(options) do
					local o = Instance.new("TextButton", list)
					o.Size = UDim2.new(1, 0, 0, 22); o.LayoutOrder = i
					o.BackgroundColor3 = (opt == value) and C.ON_BG or C.DEEP2
					o.Text = tostring(opt); o.TextColor3 = C.TEXT; o.TextSize = 10
					o.Font = Enum.Font.GothamMedium; o.BorderSizePixel = 0
					o.TextXAlignment = Enum.TextXAlignment.Left
					corner(o, 6)
					local op = Instance.new("UIPadding", o); op.PaddingLeft = UDim.new(0, 8)
					o.MouseButton1Click:Connect(function() h:Set(opt, true); list.Visible = false end)
				end
			end
			box.MouseButton1Click:Connect(function()
				list.Visible = not list.Visible
				if list.Visible then rebuild() end
			end)
			h._box = box
		end

		h.Set = function(_, v, fire)
			if v == nil or v == value then return end
			value = v
			if h._af then pcall(function() h._af:Set(v, true) end)
			elseif h._box then h._box.Text = tostring(v) end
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
		if cfg.Callback then table.insert(fireAtFinalize, function() cfg.Callback(value) end) end
		return h
	end

	function Section:CreateMultiDropdown(cfg)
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

		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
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
		else
			local row = compatRow(self, cfg, 30)
			local bw = 116
			local box = Instance.new("TextButton", row)
			box.Size = UDim2.new(0, bw, 0, 20); box.Position = UDim2.new(1, -(bw + 8), 0, 5)
			box.BackgroundColor3 = C.DEEP1; box.TextColor3 = C.TEXT
			box.TextSize = 9.5; box.Font = Enum.Font.GothamBold; box.BorderSizePixel = 0
			box.TextXAlignment = Enum.TextXAlignment.Left
			corner(box, 6); addLivingStroke(box, 1)
			local list = Instance.new("Frame", self.body)
			list.Visible = false; list.BackgroundColor3 = C.DEEP1; list.BorderSizePixel = 0
			list.Size = UDim2.new(1, -6, 0, 0); list.AutomaticSize = Enum.AutomaticSize.Y
			list.LayoutOrder = 999998; corner(list, 8); addLivingStroke(list, 1)
			local ll = Instance.new("UIListLayout", list)
			ll.Padding = UDim.new(0, 2); ll.SortOrder = Enum.SortOrder.LayoutOrder
			local lp = Instance.new("UIPadding", list)
			lp.PaddingTop = UDim.new(0, 4); lp.PaddingBottom = UDim.new(0, 4)
			lp.PaddingLeft = UDim.new(0, 4); lp.PaddingRight = UDim.new(0, 4)
			local function paint()
				local n = 0
				for _ in pairs(selected) do n = n + 1 end
				if n == 0 then box.Text = "All"
				elseif n == 1 then box.Text = tostring((next(selected)))
				else box.Text = n .. " picked" end
			end
			local function rebuild()
				for _, ch in ipairs(list:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
				for i, opt in ipairs(options) do
					local o = Instance.new("TextButton", list)
					o.Size = UDim2.new(1, 0, 0, 22); o.LayoutOrder = i
					o.BackgroundColor3 = selected[opt] and C.ON_BG or C.DEEP2
					o.Text = tostring(opt); o.TextColor3 = C.TEXT; o.TextSize = 10
					o.Font = Enum.Font.GothamMedium; o.BorderSizePixel = 0
					o.TextXAlignment = Enum.TextXAlignment.Left
					corner(o, 6)
					local op = Instance.new("UIPadding", o); op.PaddingLeft = UDim.new(0, 8)
					o.MouseButton1Click:Connect(function()
						if selected[opt] then selected[opt] = nil else selected[opt] = true end
						paint(); rebuild()
						setStored(key, copy())
						if cfg.Callback then task.spawn(cfg.Callback, copy()) end
						subs.Fire(copy())
					end)
				end
			end
			box.MouseButton1Click:Connect(function()
				list.Visible = not list.Visible
				if list.Visible then rebuild() end
			end)
			paint()
			h._paint = paint
		end

		function h.Get() return copy() end
		function h.GetValue() return copy() end
		function h.Subscribe(_, fn) return subs.Connect(fn) end
		function h.Set(_, v, fire)
			selected = {}
			if type(v) == "table" then
				for k, x in pairs(v) do
					if x == true and type(k) == "string" then selected[k] = true elseif type(x) == "string" then selected[x] = true end
				end
			end
			if h._af then pcall(function() h._af:Set(asList(selected), true) end) end
			if h._paint then h._paint() end
			setStored(key, copy())
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, copy()) end
			subs.Fire(copy())
		end
		function h.SetOptions(_, opts) options = opts or {} end
		register(self, cfg, h, "MultiDropdown")
		if cfg.Callback and (restored or next(selected) ~= nil) then table.insert(fireAtFinalize, function() cfg.Callback(copy()) end) end
		return h
	end

	function Section:CreateInput(cfg)
		local key = pathKey(self, cfg.Name)
		local value = cfg.Default and tostring(cfg.Default) or ""
		if type(store[key]) == "string" then value = store[key] end
		local h = {Name = cfg.Name, Kind = "Input"}

		if self.mode == "airflow" and self.afTab then
			queueAf(self, function()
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
		else
			local row = compatRow(self, cfg, 30)
			local bw = 116
			local tb = Instance.new("TextBox", row)
			tb.Size = UDim2.new(0, bw, 0, 20); tb.Position = UDim2.new(1, -(bw + 8), 0, 5)
			tb.BackgroundColor3 = C.DEEP1; tb.TextColor3 = C.TEXT; tb.TextSize = 9.5
			tb.Font = Enum.Font.GothamMedium; tb.BorderSizePixel = 0
			tb.PlaceholderText = cfg.Placeholder or ""; tb.PlaceholderColor3 = C.DIM
			tb.Text = value; tb.ClearTextOnFocus = false
			corner(tb, 6); addLivingStroke(tb, 1)
			tb.FocusLost:Connect(function()
				local t = tb.Text
				if cfg.MaxLength then t = string.sub(t, 1, cfg.MaxLength) end
				h:Set(t, true)
			end)
		end

		function h.Get() return value end
		function h.GetValue() return value end
		function h.Set(_, v, fire)
			value = tostring(v or "")
			if h._af then pcall(function() h._af:Set(value, true) end) end
			setStored(key, value)
			if fire ~= false and cfg.Callback then task.spawn(cfg.Callback, value) end
		end
		register(self, cfg, h, "Input")
		return h
	end

	local FORCE_SECTIONS_OPEN = true
	local function sectionStartsOpen(cfg)
		if FORCE_SECTIONS_OPEN then return true end
		return cfg.Expanded ~= false
	end
	function Section:_afSetOpen(open)
		self._afOpen = open ~= false
		for _, el in ipairs(self._afElements or {}) do
			if el._setSectionOpen then el._setSectionOpen(self._afOpen) end
		end
		if self._afHeading then
			local mark = self._afOpen and "v  " or ">  "
			pcall(function() self._afHeading:Set(mark .. tostring(self.name)) end)
		end
	end
	function Section:_afBuild()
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
		for _, fn in ipairs(queue or {}) do pcall(fn) end
		self:_afSetOpen(self._afOpen)
	end
	local Tab = {}
	Tab.__index = Tab
	function Tab:CreateSection(cfg)
		local target = self
		if EVENT_SECTIONS[cfg.Name] and lib.eventsWindow and lib.eventsWindow.tabs.Events then
			target = lib.eventsWindow.tabs.Events
		end
		local sec = setmetatable({
			name = cfg.Name, tab = target, window = target.window,
			mode = target.mode, afTab = target.afTab, count = 0,
		}, Section)
		if sec.mode == "airflow" and sec.afTab then
			sec._afQueue = {}
			sec._afElements = {}
			sec._afOpen = sectionStartsOpen(cfg)
			table.insert(airflowSections, sec)
			if lib._finalized then sec:_afBuild() end
		else
			local page = target.page
			local head = Instance.new("TextButton", page)
			head.Size = UDim2.new(1, 0, 0, 26); head.BackgroundTransparency = 1; head.Text = ""
			target.secCount = (target.secCount or 0) + 1
			head.LayoutOrder = target.secCount * 10
			local accent = Instance.new("Frame", head)
			accent.Size = UDim2.new(0, 3, 0, 14); accent.Position = UDim2.new(0, 2, 0.5, -7)
			accent.BackgroundColor3 = C.MOON; accent.BorderSizePixel = 0; corner(accent, 2)
			local lbl = label(head, tostring(cfg.Name), UDim2.new(1, -30, 1, 0), C.TEXT, Enum.Font.GothamBold)
			lbl.TextSize = 12; lbl.Position = UDim2.new(0, 12, 0, 0)
			local arrow = label(head, ">", UDim2.new(0, 16, 1, 0), C.MOON2, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
			arrow.Position = UDim2.new(1, -18, 0, 0); arrow.TextSize = 10
			local body = Instance.new("Frame", page)
			body.Size = UDim2.new(1, 0, 0, 0); body.AutomaticSize = Enum.AutomaticSize.Y
			body.BackgroundTransparency = 1; body.LayoutOrder = target.secCount * 10 + 1
			local bl = Instance.new("UIListLayout", body)
			bl.Padding = UDim.new(0, 4); bl.SortOrder = Enum.SortOrder.LayoutOrder
			sec.body = body
			local open = sectionStartsOpen(cfg)
			body.Visible = open; arrow.Rotation = open and 90 or 0
			head.MouseButton1Click:Connect(function()
				open = not open; body.Visible = open
				TweenService:Create(arrow, TweenInfo.new(0.16), {Rotation = open and 90 or 0}):Play()
			end)
		end
		return sec
	end
	for _, name in ipairs({"CreateToggle", "CreateButton", "CreateText", "CreateLabel", "CreateSlider", "CreateDropdown", "CreateMultiDropdown", "CreateInput"}) do
		Tab[name] = function(self, cfg)
			self._default = self._default or self:CreateSection({Name = "General", Expanded = true})
			return self._default[name](self._default, cfg)
		end
	end

	--!mv:omit
	local function newToolWindowImpl(cfg)
		local w = tonumber(cfg.w) or 262
		local h = tonumber(cfg.h) or 410
		local frame = Instance.new("Frame", gui)
		frame.Name = cfg.frameName or ("LinkhiveTool_" .. tostring(cfg.name or "tool"))
		frame.Size = UDim2.new(0, w, 0, h)
		frame.Position = cfg.pos or UDim2.new(1, -(w + 12), 0.5, -math.floor(h / 2))
		frame.BackgroundColor3 = C.BG
		frame.BackgroundTransparency = 0.06
		frame.BorderSizePixel = 0
		frame.Active = true
		frame.ClipsDescendants = true
		frame.Visible = false
		frame.ZIndex = 40
		corner(frame, 10); addLivingStroke(frame, 1.5)

		local header = Instance.new("Frame", frame)
		header.Name = "Header"
		header.Size = UDim2.new(1, 0, 0, 30)
		header.BackgroundColor3 = C.HEADER; header.BackgroundTransparency = 0.15
		header.BorderSizePixel = 0
		corner(header, 10)
		local title = label(header, tostring(cfg.title or "Tool"), UDim2.new(1, -70, 1, 0), C.TEXT, Enum.Font.GothamBold)
		title.Position = UDim2.new(0, 10, 0, 0); title.TextSize = 12
		liveGrad(title)
		local close = Instance.new("TextButton", header)
		close.Size = UDim2.new(0, 20, 0, 20); close.Position = UDim2.new(1, -26, 0.5, -10)
		close.BackgroundColor3 = C.DEEP2; close.Text = "X"; close.TextSize = 10
		close.TextColor3 = C.RED; close.Font = Enum.Font.GothamBold; close.BorderSizePixel = 0
		corner(close, 6); stroke(close, C.BORDER, 1)

		local content = Instance.new("Frame", frame)
		content.Name = "Content"
		content.Size = UDim2.new(1, 0, 1, -30); content.Position = UDim2.new(0, 0, 0, 30)
		content.BackgroundTransparency = 1; content.ClipsDescendants = true

		local page = Instance.new("ScrollingFrame", content)
		page.Name = cfg.tabName or "Tool"
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1; page.BorderSizePixel = 0
		page.ScrollBarThickness = 3; page.ScrollBarImageColor3 = C.ACCENT
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		local pl = Instance.new("UIListLayout", page)
		pl.Padding = UDim.new(0, 5); pl.SortOrder = Enum.SortOrder.LayoutOrder
		local pp = Instance.new("UIPadding", page)
		pp.PaddingTop = UDim.new(0, 4); pp.PaddingLeft = UDim.new(0, 6)
		pp.PaddingRight = UDim.new(0, 6); pp.PaddingBottom = UDim.new(0, 10)

		local tab = setmetatable({name = cfg.tabName or "Tool", mode = "compat", page = page}, Tab)
		local win = {tab = tab, content = content, frame = frame, title = title, name = cfg.name}
		tab.window = win
		win.OnClose = newSignalList()
		win.wantOpen = false
		function win.SetOpen(on)
			on = on == true
			if win.wantOpen == on and frame.Visible == on then return end
			win.wantOpen = on
			frame.Visible = on
			win.OnClose.Fire(on)
		end
		function win.IsOpen() return win.wantOpen end
		function win.Select() win.SetOpen(true) end
		close.MouseButton1Click:Connect(function() win.SetOpen(false) end)
		drag(header, frame)
		return win
	end
	lib.NewToolWindow = newToolWindowImpl

	local function makeMainWindow(cfg)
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
						Steps = {"Preparing interface", "Loading icons", "Almost there"},
						Duration = 1.2,
					},
					ConfigurationSaving = { Enabled = false },
					Parent = guiParent(),
				})
			end)
			if ok then afWin = res end
		end

		if afWin then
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
					untint(inst)
					pcall(function()
						inst:GetPropertyChangedSignal("ImageColor3"):Connect(function() untint(inst) end)
					end)
				end
				local function sweep()
					if afWin._logo then watch(afWin._logo) end
					local winGui = guiParent():FindFirstChild(HUB_NAME)
					if winGui then
						for _, d in ipairs(winGui:GetDescendants()) do watch(d) end
						if not afWin._iconHooked then
							afWin._iconHooked = true
							winGui.DescendantAdded:Connect(function(d) pcall(watch, d) end)
						end
					end
				end
				sweep()
				for _, d in ipairs({0.4, 1.5, 3.0}) do
					task.delay(d, function() pcall(sweep) end)
				end
			end)
		end

		local main = {name = cfg.name or "main", isMain = true, tabs = {}, order = {}, current = nil, af = afWin}
		function main.AddTab(_, name, hidden, display)
			local label_ = tostring(display or name)
			local afTab
			if afWin then
				pcall(function() afTab = afWin:CreateTab({ Name = label_ }) end)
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
	end

	local Win = {}
	Win.__index = Win
	function Win:GetDefaultTab() return self.defaultTab end
	function Win:CreateTab(cfg) return self.main:AddTab(cfg.Name) end
	function Win:CreateState(cfg)
		local key = "State>" .. tostring(cfg.Name)
		local value = cfg.Default == true
		if store[key] ~= nil then value = store[key] == true end
		local subs = newSignalList()
		local st = {Name = cfg.Name}
		function st.Get() return value end
		function st.Set(_, v)
			v = v == true
			if v == value then return end
			value = v; setStored(key, v); subs.Fire(v)
		end
		function st.Subscribe(_, fn) return subs.Connect(fn) end
		lib.states[cfg.Name] = st
		return st
	end
	function Win:GetState(name) return lib.states[name] end
	function Win:CreateExclusiveGroup(cfg) return {members = {}, max = cfg.MaxActive or 1, Name = cfg.Name} end

	function lib:CreateWindow(cfg)
		local main = makeMainWindow({name = "main", w = 640, h = 480})
		lib.mainWindow = main
		lib.eventsWindow = main
		lib.newWindow = nil
		lib._finalized = false
		table.clear(airflowSections)
		local w = setmetatable({main = main, events = main}, Win)
		w.defaultTab = main:AddTab(cfg.DefaultTab or "Main")
		main:AddTab("Events", false, "Events")
		return w
	end

	local function importConfig(text)
		text = (tostring(text or ""):gsub("^%s+", ""))
		text = (text:gsub("%s+$", ""))
		local body = text:match("^SHCFG1:(.+)$") or text
		local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
		if not ok or type(data) ~= "table" then return nil, "That is not a valid config" end
		local n = 0
		for key, v in pairs(data) do
			if type(key) == "string" and key ~= "GuideSeen" and key ~= "Dock>Locked" and key ~= "Theme" then
				local tv = type(v)
				if tv == "boolean" or tv == "number" or tv == "string" or tv == "table" then
					local h = lib.handles[key]
					if h and type(h.Set) == "function" then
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
	end

	local function buildConfigTab()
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
			local text = "SHCFG1:" .. json
			local copied = pcall(function() setclipboard(text) end)
			say(copied and ("Copied " .. #text .. " characters") or "Clipboard is not available on this executor")
		end})
		local paste = sec:CreateInput({Name = "Pasted config", Placeholder = "Paste a shared config here", Default = ""})
		sec:CreateButton({Name = "Import pasted config", ButtonText = "Import", ConfirmText = "Done", Callback = function()
			local n, err = importConfig(paste:Get())
			if n then say("Imported " .. n .. " settings"); paste:Set("", false) else say(err) end
		end})
		status = sec:CreateText({Name = "Status", Text = "Ready"})
	end

	local function buildDock()
		local SZ, GAP, TOP, RIGHT = 44, 8, 66, 10
		local locked = store["Dock>Locked"] == true
		local defs = {
			{id = "speed", label = "Speed"}, {id = "lock", label = "Lock"},
		}
		for i, def in ipairs(defs) do
			local col, rw = (i - 1) % 2, math.floor((i - 1) / 2)
			local btn = Instance.new("TextButton", gui)
			btn.Name = "YE_Float_" .. def.id
			btn.Size = UDim2.new(0, SZ, 0, SZ)
			btn.Position = UDim2.new(1, -(SZ * 2 + GAP + RIGHT) + col * (SZ + GAP), 0, TOP + rw * (SZ + GAP))
			btn.BackgroundColor3 = C.ROW; btn.BackgroundTransparency = 0.2; btn.BorderSizePixel = 0
			btn.Text = ""; btn.AutoButtonColor = false; btn.ZIndex = 500; btn.Active = true
			corner(btn, 12); addLivingStroke(btn, 1.5)
			local l = Instance.new("TextLabel", btn)
			l.Size = UDim2.new(1, 0, 1, 0); l.BackgroundTransparency = 1; l.Text = def.label
			l.TextColor3 = C.TEXT; l.Font = Enum.Font.GothamBold; l.TextSize = 9; l.TextWrapped = true; l.ZIndex = 501
			local glow = Instance.new("UIStroke", btn)
			glow.Thickness = 2.5; glow.Color = C.GREEN; glow.Transparency = 1
			glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			local dot = Instance.new("Frame", btn)
			dot.Size = UDim2.new(0, 7, 0, 7); dot.Position = UDim2.new(1, -11, 0, 4)
			dot.BackgroundColor3 = C.GREEN; dot.BorderSizePixel = 0; dot.Visible = false; dot.ZIndex = 502
			corner(dot, 4)
			local function mark(on)
				dot.Visible = on == true
				TweenService:Create(glow, TweenInfo.new(0.25), {Transparency = on == true and 0.45 or 1}):Play()
			end
			local dragging, ds, dp, moved = false, nil, nil, false
			btn.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = not locked; ds = inp.Position; dp = btn.Position; moved = false
				end
			end)
			UIS.InputChanged:Connect(function(inp)
				if not dragging then return end
				if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
					local d = inp.Position - ds
					if d.Magnitude > 4 then moved = true end
					btn.Position = UDim2.new(dp.X.Scale, dp.X.Offset + d.X, dp.Y.Scale, dp.Y.Offset + d.Y)
				end
			end)
			UIS.InputEnded:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then dragging = false end
			end)
			btn.MouseButton1Click:Connect(function()
				if moved then return end
				if def.id == "speed" then
					local hd = lib.handles["Player>Movement>Speed Boost"]
					if hd then hd:Set(not hd:Get(), true) end
				elseif def.id == "lock" then
					locked = not locked; setStored("Dock>Locked", locked); mark(locked)
				end
			end)
			if def.id == "speed" then
				task.spawn(function()
					while btn.Parent do
						local hd = lib.handles["Player>Movement>Speed Boost"]
						mark(hd and hd:Get())
						task.wait(0.5)
					end
				end)
			else
				mark(locked)
			end
		end
	end

	function lib:Finalize(cfg)
		local main = lib.mainWindow
		buildConfigTab()
		for _, sec in ipairs(airflowSections) do pcall(function() sec:_afBuild() end) end
		lib._finalized = true
		if main then
			main:Select((cfg and cfg.MainTab and cfg.MainTab.name) or main.order[1])
			main:SetOpen(true)
		end
		buildDock()
		task.delay(3, function() lib.ParticlesOn = true end)
		for _, fn in ipairs(fireAtFinalize) do task.spawn(pcall, fn) end
		table.clear(fireAtFinalize)
	end

	lib.CreateWindow = lib.CreateWindow
end
local LinkhiveLib = lib

local fn, v, linkhiveWindow, defaultTab, Players, RunService, ReplicatedStorage, CoreGui, UserInputService, localPlayer
local networking, safeRequire, tbl, uiParent, generateRandomId, addCleanup, legacySliders, createValueSlider, fixNoneLabel, scheduler
local saeApi, mutationLabel, stealPriorityOptions, stealPriority, autoStealToggle, espSection, espModule, color, sequence, palettes

do
	local CollectionService, ProximityPromptService, scrambleLabSection, autoFavoriteSection, healState, minRarityOptions, rarityNumberByName

	do
		fn = function(debugMessage)
			local genv = typeof(getgenv) == "function" and getgenv() or _G

			if type(genv.LinkhiveDebugPrint) == "function" then
				pcall(genv.LinkhiveDebugPrint, debugMessage)
			end
		end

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

		safeRequire = function(moduleGetter)
			local ok, result = pcall(function()
				return require(moduleGetter())
			end)

			return ok and result or nil
		end

		tbl = {
			EggState = safeRequire(function()
				return ReplicatedStorage.Client.EggState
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

		local function getUiParent()
			if typeof(gethui) == "function" then
				local ok, result = pcall(gethui)
				if ok and typeof(result) == "Instance" then
					return result
				end
			end

			return CoreGui
		end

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

			addCleanup = function(cleanupFn)
				table.insert(cleanupCallbacks, cleanupFn)
			end

			legacySliders = {}

			createValueSlider = function(sliderParent, sliderCfg)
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
			end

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

				local function fixText(textLabel)
					if flag then
						return
					end

					if textLabel.Text == "None" then
						flag = true
						textLabel.Text = text
						flag = false
					end
				end

				local function handleDescendant(descendant)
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
				end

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

			local function trackConnection(trackedConnection)
				connections[#connections + 1] = trackedConnection
			end

			local function disconnectAll()
				for _, trackedConn in ipairs(connections) do
					pcall(function()
						trackedConn:Disconnect()
					end)
				end

				table.clear(connections)
			end

			local function LinkhiveToolKeeper()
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

					if type(getgc) == "function" then
						pcall(function()
							for _, gcFunction in ipairs(getgc(false)) do
								if type(gcFunction) == "function" and islclosure(gcFunction) then
									pcall(debug.info, gcFunction, "n")
								end
							end
						end)
					end
				end)
			end
			;(typeof(getgenv) == "function" and getgenv() or _G).LinkhiveToolKeeper = LinkhiveToolKeeper
			task.defer(LinkhiveToolKeeper)
			addCleanup(disconnectAll)
		end

		do
			local n = 0.35
			local idleSeconds = 5
			local taskList = {}
			local flag = true

			scheduler = {
				Add = function(runCallback)
					local taskRecord = { Run = runCallback, Gap = n, Idle = idleSeconds, Repeat = false, Hold = 0 }
					table.insert(taskList, taskRecord)
					return taskRecord
				end,
				Wake = function()
					flag = true
				end,
				Backoff = function(backoffTask, holdSeconds)
					if backoffTask then
						backoffTask.Hold = tonumber(holdSeconds) or 6
					end
				end,
			}

			local connection = RunService.Heartbeat:Connect(function(deltaTime)
				local wasWoken = flag
				flag = false

				for _, loopTask in ipairs(taskList) do
					loopTask.Gap = loopTask.Gap + deltaTime
					loopTask.Idle = loopTask.Idle + deltaTime

					if loopTask.Hold > 0 then
						loopTask.Hold = loopTask.Hold - deltaTime
					else
						local flag2 = loopTask.Gap >= n
						local repeat_

						if flag2 then
							repeat_ = wasWoken or loopTask.Repeat or loopTask.Idle >= idleSeconds
						else
							repeat_ = flag2
						end

						if repeat_ then
							loopTask.Gap = 0
							loopTask.Idle = 0
							local ok, result = pcall(loopTask.Run, loopTask)
							loopTask.Repeat = ok and result == true
						end
					end
				end
			end)

			addCleanup(function()
				connection:Disconnect()
			end)
		end

		scrambleLabSection = defaultTab:CreateSection({ Name = "Dr Scramble Lab & Mech", Expanded = false })
		local autoStealSection = defaultTab:CreateSection({ Name = "Auto Steal", Expanded = true })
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

			local function disconnectHealth()
				for i = #healthConnections, 1, -1 do
					local healthConnection = healthConnections[i]

					if healthConnection and healthConnection.Connected then
						healthConnection:Disconnect()
					end

					healthConnections[i] = nil
				end
			end

			local function restoreHumanoid()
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
			end

			local function disableDeathStates(deathHumanoid)
				if not deathHumanoid or not deathHumanoid.Parent then
					return false
				end

				return pcall(function()
					deathHumanoid.BreakJointsOnDeath = false
					deathHumanoid.RequiresNeck = false
					deathHumanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
				end) and deathHumanoid.BreakJointsOnDeath == false and deathHumanoid.RequiresNeck == false and deathHumanoid:GetStateEnabled(Enum.HumanoidStateType.Dead) == false
			end

			local function healHumanoid(healTarget)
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
			end

			local function attachHumanoid(attachTarget)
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
			end

			local function getLocalHumanoid()
				local character = localPlayer.Character
				return character and character:FindFirstChildOfClass("Humanoid") or nil
			end

			local connection = localPlayer.CharacterAdded:Connect(function()
				task.defer(function()
					attachHumanoid(getLocalHumanoid())
				end)
			end)

			local connection2 = RunService.Heartbeat:Connect(function()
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
				HopStop = 48,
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
				SpeedJitter = 0.08,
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
			IsNight = function()
				local areaEggCycle = tbl.AreaEggCycle
				if type(areaEggCycle) ~= "table" or type(areaEggCycle.IsNightPhase) ~= "function" then
					return false
				end
				local ok, result = pcall(areaEggCycle.IsNightPhase, workspace:GetServerTimeNow())
				return ok and result == true
			end,
			WallSealed = function()
				local areaEggResetWall = tbl.AreaEggResetWall
				if type(areaEggResetWall) ~= "table" or type(areaEggResetWall.IsSealed) ~= "function" then
					return false
				end
				local ok, result = pcall(areaEggResetWall.IsSealed)
				return ok and result == true
			end,
			WallOpenDelay = function()
				local areaEggResetCycle = tbl.AreaEggResetCycle
				if type(areaEggResetCycle) ~= "table" then
					return 5
				end
				return (tonumber(areaEggResetCycle.WallCountdownDelayAfterDayStartsSeconds) or 2) + (tonumber(areaEggResetCycle.WallCountdownSeconds) or 3)
			end,
			ClaimMovement = function(owner)
				local movement = saeApi.Movement
				if movement.Owner == nil or movement.Owner == owner or movement.Owner == "treadmill" and owner ~= "treadmill" or movement.Owner == "scramble" and owner == "steal" then
					movement.Owner = owner
					return true
				end
				return false
			end,
			ReleaseMovement = function(movementOwner)
				if saeApi.Movement.Owner == movementOwner then
					saeApi.Movement.Owner = nil
				end
			end,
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

			local function notifyListeners()
				for _, listenerFn in ipairs(humanoidListeners) do
					task.defer(function()
						pcall(listenerFn)
					end)
				end
			end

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

			local function bindControls(humanoid)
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
			end

			local function restartAnimate(animCharacter)
				local animate = animCharacter and animCharacter:FindFirstChild("Animate")

				if animate and animate:IsA("LocalScript") then
					task.spawn(function()
						animate.Enabled = false
						task.wait()
						animate.Enabled = true
					end)
				end
			end

			local function disconnectSwapLinks()
				for _, link in ipairs(swapState.Links) do
					pcall(function()
						link:Disconnect()
					end)
				end

				table.clear(swapState.Links)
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

			saeApi.Grounded = function(groundedHumanoid)
				if not groundedHumanoid then
					local character = localPlayer.Character
					groundedHumanoid = character and character:FindFirstChildOfClass("Humanoid")
				end

				if not groundedHumanoid or groundedHumanoid.Health <= 0 or groundedHumanoid.FloorMaterial == Enum.Material.Air then
					return false
				end
				return groundedStates[groundedHumanoid:GetState()] == true
			end

			saeApi.ShieldPaused = false

			saeApi.WalkSpeed = function()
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
			end

			local function swapHumanoid()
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
			end

			local function disableUgiConnections()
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
			end

			local function stopShield()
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
			end

			local function shieldTick()
				if saeApi.ShieldPaused then
					return
				end

				if shieldMethod == shieldMethods[1] then
					swapHumanoid()
				else
					disableUgiConnections()
				end
			end

			local function startShield()
				shieldTick()
				n = 0

				connection = RunService.Heartbeat:Connect(function(deltaTime)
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
				end)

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
			end

			saeApi.Swapped = function()
				if shieldMethod ~= shieldMethods[1] then
					return true
				end
				local character = localPlayer.Character
				return swapState.Clone ~= nil and character ~= nil and swapState.Clone.Parent == character
			end

			saeApi.Shield = function(shieldKey, shieldEnabled)
				shieldRequests[shieldKey] = shieldEnabled == true or nil
				if next(shieldRequests) == nil then
					stopShield()
					return
				end

				if connection then
					return
				end
				startShield()
			end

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

		saeApi.Toggle = function(toggleHandle, toggleFallback)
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
		end

		saeApi.Root = function()
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			return humanoidRootPart and humanoidRootPart:IsDescendantOf(workspace) and humanoidRootPart or nil
		end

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

		local function averagePlacedPoints()
			local placedPointList = saeApi.PlacedPoints()
			if #placedPointList == 0 then
				return nil
			end
			local vector = Vector3.zero

			for _, placedPoint in ipairs(placedPointList) do
				vector += placedPoint
			end

			return vector / #placedPointList
		end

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

			local function getTreadmillParts()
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
			end

			local function hideBeltParts()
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
			end

			local function restoreBeltParts()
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
			end

			saeApi.HoldBelt = function()
				n += 1
				hideBeltParts()
			end

			saeApi.ReleaseBelt = function()
				n = math.max(0, n - 1)

				if n == 0 then
					restoreBeltParts()
				end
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

			saeApi.OnBelt = function()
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
			end
		end

		saeApi.ExitBelt = function()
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
		end

		saeApi.Flying = false
		saeApi.Driving = 0

		saeApi.BeginFlight = function()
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
		end

		saeApi.SetFlightVelocity = function(assemblyLinearVelocity)
			local flightRoot = saeApi.Root()

			if flightRoot then
				flightRoot.AssemblyLinearVelocity = assemblyLinearVelocity
				flightRoot.AssemblyAngularVelocity = Vector3.zero
			end
		end

		saeApi.EndFlight = function()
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
		end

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

			saeApi.GodMode = function(godModeEnabled)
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
			end
		end

		saeApi.GodTick = function()
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoid.Health < humanoid.MaxHealth then
				pcall(function()
					humanoid.Health = humanoid.MaxHealth
				end)
			end
		end

		saeApi.StopWalking = function()
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoidRootPart then
				pcall(function()
					humanoid:MoveTo(humanoidRootPart.Position)
					humanoid:Move(Vector3.zero, false)
				end)
			end
		end

		local function walkToPoint(walkTarget, walkReach, walkTimeout, walkCancel)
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
		end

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

		local enabledAreas, n, targetCategories, forcedQueue, priorityUids, cancelledUids, flag, indexEggValues, minStealValue, carryHeightOffset
		local maxRunSpeed, stopSteal

		do
			local areaList = {
				"Forest",
				"Desert",
				"Snow",
				"Lake",
				"Jungle",
				"Volcano",
				"Prehistoric",
				"Cosmic",
				"Abyss Ocean",
				"Cherry Blossom",
				"Light Dark",
				"Titan Temple",
			}

			local areaSet = {}

			for _, areaName in ipairs(areaList) do
				areaSet[areaName] = true
			end

			task.spawn(function()
				local eggState = tbl.EggState

				local ok, result = pcall(function()
					return eggState.ReadFieldEggs()
				end)

				if ok and type(result) == "table" and type(result.Records) == "table" then
					for _, record in pairs(result.Records) do
						local areaId = type(record) == "table" and record.AreaId or nil

						if type(areaId) == "string" and not areaSet[areaId] then
							areaSet[areaId] = true
							table.insert(areaList, areaId)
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

			stealPriorityOptions = { "Best Rarity", "Biggest Weight", "Best Mutation", "Highest Value", "Lowest Value" }
			enabledAreas = {}
			n = 0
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
				Callback = function()
					if stopSteal then
						stopSteal()
					end
				end,
			})

			for _, areaNameLoop in ipairs(areaList) do
				enabledAreas[areaNameLoop] = true
			end

			fixNoneLabel(autoStealSection:CreateMultiDropdown({
				Name = "Target Areas",
				Options = areaList,
				Default = areaList,
				Callback = function(areaSelected)
					local selectedAreas = {}

					if type(areaSelected) == "table" then
						for k, areaValue in pairs(areaSelected) do
							if areaValue == true and type(k) == "string" then
								selectedAreas[k] = true
							elseif type(areaValue) == "string" then
								selectedAreas[areaValue] = true
							end
						end
					end

					if next(selectedAreas) == nil then
						for _, fallbackAreaName in ipairs(areaList) do
							selectedAreas[fallbackAreaName] = true
						end
					end

					enabledAreas = selectedAreas
				end,
			}))
		end

		autoStealSection:CreateDropdown({
			Name = "Min Rarity",
			Note = "Steal eggs of the chosen rarity and every rarity above it",
			Options = minRarityOptions,
			Default = minRarityOptions[1],
			Callback = function(rarityName)
				n = rarityNumberByName[rarityName] or 0
			end,
		})

		createValueSlider(autoStealSection, {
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

			fixNoneLabel(autoStealSection:CreateMultiDropdown({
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
			local riftCooldown = 30
			local riftToggle = nil
			local flag2 = false
			local nextRiftAt = 0

			local function getOwnedCategories()
				local ownedCategories = {}
				local save2 = tbl.Save

				if type(save2) == "table" and type(save2.Get) == "function" then
					local ok, result = pcall(save2.Get)

					if ok and type(result) == "table" then
						local pairs = pairs
						local inventory = result.Inventory or {}

						for _, invItem in pairs(inventory) do
							if type(invItem) == "table" and invItem.Category ~= nil then
								ownedCategories[tostring(invItem.Category)] = true
							end
						end

						local invPairs = pairs
						local eggInventory = result.EggInventory or {}

						for _, eggInvItem in invPairs(eggInventory) do
							if type(eggInvItem) == "table" and eggInvItem.AssetCategory ~= nil then
								ownedCategories[tostring(eggInvItem.AssetCategory)] = true
							end
						end
					end
				end

				return ownedCategories
			end

			local function refreshRiftNeeds()
				local rfScrambleTradeInAskState = networking:FindFirstChild("RF/ScrambleTradeIn/AskState")
				if not rfScrambleTradeInAskState or not rfScrambleTradeInAskState:IsA("RemoteFunction") then
					return
				end
				local ok, result = pcall(rfScrambleTradeInAskState.InvokeServer, rfScrambleTradeInAskState)
				if not ok or type(result) ~= "table" or type(result.Requirements) ~= "table" then
					return
				end
				local ownedSet = getOwnedCategories()
				local riftNeeds = {}

				for _, requirement in pairs(result.Requirements) do
					if not ownedSet[tostring(requirement)] then
						riftNeeds[tostring(requirement)] = true
					end
				end

				saeApi.Steal.RiftNeeds = riftNeeds
			end

			scheduler.Add(function()
				if not saeApi.Steal.RiftPriority or flag2 or os.clock() < nextRiftAt then
					return false
				end
				flag2 = true
				nextRiftAt = os.clock() + riftCooldown

				task.spawn(function()
					pcall(refreshRiftNeeds)
					flag2 = false
				end)

				return false
			end)

			local function consumeRiftNeeds()
				local riftNeeds = saeApi.Steal.RiftNeeds
				if not saeApi.Steal.RiftPriority or next(riftNeeds) == nil then
					return
				end
				local ownedSet2 = getOwnedCategories()
				local flag3 = false

				for k in pairs(riftNeeds) do
					if ownedSet2[k] then
						riftNeeds[k] = nil
						flag3 = true
					end
				end

				if flag3 then
					scheduler.Wake()
				end
			end

			local save2 = tbl.Save

			if type(save2) == "table" and type(save2.FieldSignal) == "function" then
				for _, saveFieldName in ipairs({ "EggInventory", "Inventory" }) do
					local ok, result = pcall(save2.FieldSignal, saveFieldName)

					if ok and type(result) == "table" and type(result.Connect) == "function" then
						local ok2, result2 = pcall(result.Connect, result, function()
							task.defer(consumeRiftNeeds)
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

			riftToggle = autoStealSection:CreateToggle({
				Name = "Steal Missing Lab Eggs",
				Default = false,
				Callback = function()
					saeApi.Steal.RiftPriority = saeApi.Toggle(riftToggle, false) == true
					nextRiftAt = 0

					if not saeApi.Steal.RiftPriority then
						saeApi.Steal.RiftNeeds = {}
					end

					scheduler.Wake()
				end,
			})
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

			local function getSaveData()
				local save2 = tbl.Save

				if type(save2) == "table" and type(save2.Get) == "function" then
					local ok, result = pcall(save2.Get)
					if ok and type(result) == "table" then
						return result
					end
				end

				return nil
			end

			local function buildMissingIndex()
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
			end

			local function invokeRemote(invokeRemoteName, ...)
				local invokeRemoteInst = networking:FindFirstChild(invokeRemoteName)
				if not invokeRemoteInst or not invokeRemoteInst:IsA("RemoteFunction") then
					return false
				end
				local ok, result = pcall(invokeRemoteInst.InvokeServer, invokeRemoteInst, ...)
				return ok and result ~= false
			end

			local function collectAssetIds(moduleTable, listPaths)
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
			end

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

			local function claimIndexEggs()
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
			end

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

			indexToggle = autoStealSection:CreateToggle({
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

		saeApi.SafeCarry.RunHandle = autoStealSection:CreateSlider({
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

		saeApi.SafeCarry.CarryHandle = autoStealSection:CreateSlider({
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

		saeApi.SafeCarry.StopsHandle = autoStealSection:CreateSlider({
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
			Names = { "Run", "Fly" },
			Current = function()
				return saeApi.SafeCarry.GoMethod or "Fly"
			end,
			Apply = function(name)
				local sc = saeApi.SafeCarry

				if not table.find(saeApi.GoMethod.Names, name) then
					name = "Fly"
				end
				sc.GoMethod = name
				sc.RunHeight = name == "Fly" and 50 or 0
				local handle = sc.GoHandle

				if handle and type(handle.Set) == "function" then
					pcall(handle.Set, handle, name, false)
				end
			end,
		}

		saeApi.SafeCarry.Cap = function(ratio)
			return math.min(ratio, 1.15)
		end

		saeApi.NoticeLib = LinkhiveLib

		saeApi.Method = {
			Names = { "Normal", "Instant TP", "Delivery Stop" },
			Current = function()
				local sc = saeApi.SafeCarry

				if sc.Teleport then
					return "Instant TP"
				end

				if sc.LineDrop then
					return "Delivery Stop"
				end
				return "Normal"
			end,
			Apply = function(name)
				local sc = saeApi.SafeCarry
				local ag = saeApi.AntiGuard

				if not table.find(saeApi.Method.Names, name) then
					name = "Normal"
				end

				saeApi.MethodApplying = true
				sc.Teleport = name == "Instant TP"
				sc.StopMode = name == "Delivery Stop"
				sc.LineDrop = name ~= "Normal"
				sc.HopStop = name == "Instant TP" and 14 or 48
				sc.SnapPickup = false

				if name == "Instant TP" and saeApi.GoMethod.Current() == "Fly" then
					saeApi.GoMethod.Apply("Run")
				end
				sc.SpeedJitter = sc.LineDrop and 0 or 0.08

				if name == "Delivery Stop" or name == "Instant TP" then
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
			end,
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
		saeApi.SafeCarry.TpFpsHandle = autoStealSection:CreateToggle({
			Name = "Instant TP FPS Cap (60 / 30)",
			Note = "Instant TP: the FPS cap flips between 60 and 30 from the start of the steal until it is over",
			Default = true,
			Callback = function(fpsCapEnabled)
				if type(fpsCapEnabled) ~= "boolean" then
					fpsCapEnabled = saeApi.Toggle(saeApi.SafeCarry.TpFpsHandle, true)
				end
				saeApi.SafeCarry.TpFpsCap = fpsCapEnabled == true

				if not saeApi.SafeCarry.TpFpsCap then
					pcall(saeApi.CarryCap.Off)
				end
			end,
		})

		saeApi.SafeCarry.GoHandle = autoStealSection:CreateDropdown({
			Name = "Go Method",
			Note = "How you reach the egg: Run (on the ground) or Fly (above the ground)",
			Options = saeApi.GoMethod.Names,
			Default = "Fly",
			Callback = function(goMethodName)
				if table.find(saeApi.GoMethod.Names, goMethodName) and saeApi.GoMethod.Current() ~= goMethodName then
					saeApi.GoMethod.Apply(goMethodName)
				end
			end,
		})

		saeApi.SafeCarry.MethodHandle = autoStealSection:CreateDropdown({
			Name = "Delivery Method",
			Note = "Normal (walk) / Instant TP (the hub's Instant Steal method: hops home, egg put down at the line and taken back) / Delivery Stop (hops with stops)",
			Options = saeApi.Method.Names,
			Default = "Delivery Stop",
			Callback = function(deliveryMethodName)
				if saeApi.MethodReady and table.find(saeApi.Method.Names, deliveryMethodName) and saeApi.Method.Current() ~= deliveryMethodName then
					saeApi.Method.Apply(deliveryMethodName)
				end
			end,
		})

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

		saeApi.ClearClones = function()
			if LinkhiveLib.ReleaseCamera then
				pcall(LinkhiveLib.ReleaseCamera)
			end
			pcall(saeApi.DropClone)
		end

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
				if fps == "pulse" then
					cap.Gen = (cap.Gen or 0) + 1
					local mine = cap.Gen

					task.spawn(function()
						local high = true

						while cap.Active and cap.Gen == mine do
							pcall(setfpscap, high and 60 or 30)
							high = not high
							task.wait(0.15)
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
				local normal = 240
				local handle = saeApi.FpsCapHandle

				if handle and type(handle.Get) == "function" then
					local ok, value = pcall(handle.Get, handle)
					normal = ok and tonumber(value) or 240
				end

				if type(setfpscap) == "function" then
					pcall(setfpscap, math.clamp(math.floor(normal), 5, 1000))
				end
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

			local function ser(v, depth)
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
			end
			A.Ser = ser

			A.GuardObjects = function()
				local list = {}
				local seen = {}

				local function consider(inst)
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
				end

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

			A.Island = function()
				local area = saeApi.Steal.CarryAreaId

				if type(area) ~= "string" or area == "" then
					area = localPlayer:GetAttribute("AreaId")
				end
				return type(area) == "string" and area ~= "" and area or "unknown"
			end

			A.Event = function(name, data)
				if not A.Active or #A.Events >= (A.Detail == 1 and 120 or (A.Detail == 2 and 300 or 600)) then
					return
				end
				A.Events[#A.Events + 1] = string.format("[%6.2f] %s %s", os.clock() - A.T0, name, data ~= nil and ser(data) or "")
			end

			local function copy(text)
				local fn = setclipboard or toclipboard
				if type(fn) == "function" then
					return pcall(fn, text)
				end
				return false
			end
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

			A.Record = function(island, level, ok)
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
			end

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

			local function hook(name, fn)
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
			end

			hook("RE/Alerts/Raise", function(...)
				A.Event("alert", { ... })
			end)

			hook("RE/RigSync/Refresh", function(...)
				local args = { ... }
				local first = args[1]

				if type(first) == "table" and first.Action == "Relocate" then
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

			Tune.Apply = function()
				local sc = saeApi.SafeCarry
				sc.EasyRatio = Tune.Ratio
				sc.HopRatio = Tune.HopRatio
				sc.HopGap = Tune.HopGap
			end

			Tune.Learn = function(mode, island, ok, rejected)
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
			end
		end

		saeApi.AntiGuard.Handle = linkhiveWindow:CreateState({ Name = "Anti Guard Enabled", Default = false })

		pcall(function()
			saeApi.AntiGuard.Enabled = saeApi.AntiGuard.Handle:Get() == true
		end)

		pcall(function()
			saeApi.AntiGuard.Handle:Subscribe(function(antiGuardState)
				if type(antiGuardState) ~= "boolean" then
					antiGuardState = saeApi.AntiGuard.Handle:Get()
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
			end)
		end)

		saeApi.AntiGuard.PanelHandle = autoStealSection:CreateToggle({
			Name = "Anti Guard Panel",
			Default = true,
			Callback = function(panelShown)
				if type(panelShown) ~= "boolean" then
					panelShown = saeApi.Toggle(saeApi.AntiGuard.PanelHandle, true)
				end

				saeApi.AntiGuard.PanelShown = panelShown

				if saeApi.AntiGuard.ShowPanel then
					pcall(saeApi.AntiGuard.ShowPanel, panelShown)
				end
			end,
		})

		local stealToggleRef = nil
		local stateStatusHandle = nil
		local eggStatusHandle = nil
		local str = "None"
		local str2 = "Idle"
		local flag2 = false
		local stealGeneration = 0
		local nextAttemptByUid = {}
		local attemptCooldown = 20
		local uid = nil
		local shouldCancelSteal

		shouldCancelSteal = function(cancelUid)
			return cancelUid ~= stealGeneration or not saeApi.Toggle(stealToggleRef, false)
		end

		local computeNextReset

		do
			local scheduledWakes = {}

			local function scheduleWake(wakeTime)
				if type(wakeTime) ~= "number" or scheduledWakes[wakeTime] then
					return
				end
				scheduledWakes[wakeTime] = true

				task.delay(math.max(0, wakeTime - workspace:GetServerTimeNow()) + 0.05, function()
					scheduledWakes[wakeTime] = nil
					scheduler.Wake()
				end)
			end

			local lastNightAt = 0

			computeNextReset = function()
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
			end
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

		local function getUidSet(excludeFirstArea)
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
		end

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

		resetSnapshot = function()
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
		end

		isSnapshotSatisfied = function()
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
		end

		local buildStealList

		do
			local function categoryInfo(categoryArg)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag3 = type(directory) == "table" and directory[tostring(categoryArg)] or nil
				local rarity = type(flag3) == "table" and type(flag3.Rarity) == "table" and flag3.Rarity or nil
				local categoryInfoRec = {}

				if rarity then
					rarity = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				categoryInfoRec.RarityNumber = rarity or 0
				categoryInfoRec.EarningRate = type(flag3) == "table" and tonumber(flag3.EarningRate) or 0
				return categoryInfoRec
			end

			local function mutationMultiplier(mutationsArg)
				local mutations = tbl.Mutations

				if type(mutations) == "table" and type(mutations.EarningsFor) == "function" then
					local ok, result = pcall(mutations.EarningsFor, type(mutationsArg) == "table" and mutationsArg or {})
					if ok and type(result) == "number" then
						return result
					end
				end

				return 1
			end

			local function weightForScale(weightCategory, weightScale)
				local eggRecords = tbl.EggRecords

				if type(eggRecords) == "table" and type(eggRecords.WeightKgForScale) == "function" then
					local ok, result = pcall(eggRecords.WeightKgForScale, weightCategory, weightScale)
					if ok and type(result) == "number" then
						return result
					end
				end

				return 0
			end

			buildStealList = function(includeAll, allowCarried)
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
					local flag8 = includeAll == true or forcedEntry ~= nil or flag5 or flag7 or flag6 ~= nil or enabledAreas[tostring(record.AreaId)] == true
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
						local flag13 = next(targetCategories) == nil or targetCategories[str3] == true
						local candidateScale = tonumber(record.AssetScale) or 1
						local candidateMutationMult = mutationMultiplier(record.Mutations)
						local scaleWeight = candidateScale > 5 and (candidateScale / 5) ^ 1.2 * 19.637875755794113 or candidateScale ^ 1.85
						local flag14 = minStealValue <= 0 or candidateInfo.EarningRate * scaleWeight * candidateMutationMult >= minStealValue
						flag14 = flag12 and flag13 and flag14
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
			end
		end

		local proximityLimit = 6
		local applyMove, haltRoot, detach, isRagdolled2, startTeleport

		do
			local teleportTarget = nil
			local connection = nil

			applyMove = function(movePart, moveTarget, moveSpeed, moveDt, moveStateTable)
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
			end

			haltRoot = function()
				local haltRootInst = saeApi.Root()

				if haltRootInst then
					pcall(function()
						haltRootInst.AssemblyLinearVelocity = Vector3.zero
						haltRootInst.AssemblyAngularVelocity = Vector3.zero
					end)
				end
			end

			local connection2 = nil
			local moveState = {}

			detach = function()
				teleportTarget = nil

				if connection then
					connection:Disconnect()
					connection = nil
				end

				if connection2 then
					connection2:Disconnect()
					connection2 = nil
				end
			end

			isRagdolled2 = function()
				local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
				return num ~= nil and num > workspace:GetServerTimeNow()
			end

			local flag3 = false

			local function alwaysTrue()
				if flag3 then
					return true
				end
				return true
			end

			startTeleport = function(teleportArg, teleportActive)
				teleportTarget = teleportArg
				flag3 = teleportActive == true
				if connection or not teleportArg then
					return
				end
				moveState = {}

				connection = RunService.Heartbeat:Connect(function()
					if not teleportTarget or alwaysTrue() or isRagdolled2() or saeApi.AntiGuard.Busy then
						return
					end
					local teleportRoot = saeApi.Root()
					if not teleportRoot then
						return
					end

					pcall(function()
						local rotation = teleportRoot.CFrame.Rotation
						teleportRoot.CFrame = CFrame.new(teleportTarget) * rotation
						teleportRoot.AssemblyLinearVelocity = Vector3.zero
						teleportRoot.AssemblyAngularVelocity = Vector3.zero
					end)
				end)

				connection2 = RunService.PreSimulation:Connect(function(deltaTime)
					if not teleportTarget or not alwaysTrue() or isRagdolled2() or saeApi.AntiGuard.Busy then
						return
					end
					local teleportRoot2 = saeApi.Root()

					if teleportRoot2 then
						applyMove(teleportRoot2, teleportTarget, 400, deltaTime, moveState)
					end
				end)
			end
		end

		addCleanup(detach)
		local stopTeleport

		stopTeleport = function()
			detach()
			saeApi.EndFlight()
			saeApi.GodMode(false)
			local character = localPlayer.Character
			character = character and character:FindFirstChildOfClass("Humanoid")

			if character then
				character.PlatformStand = false
			end
		end

		local carryTimeout, isSlotClear, findCarryPrompt

		do
			local slotMargin = 1.5
			carryTimeout = 0.6

			local function horizontalDistance(distancePosA, distancePosB)
				local x = distancePosB.X
				return (Vector3.new(distancePosA.X, 0, distancePosA.Z) - Vector3.new(x, 0, distancePosB.Z)).Magnitude
			end

			local function getPivotPos(pivotModel)
				local ok, result = pcall(function()
					return pivotModel:GetPivot().Position
				end)

				return ok and result or nil
			end

			isSlotClear = function(slotPart, slotExcludeName, slotTarget)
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
			end

			saeApi.Steal.WrongEgg = function(carryUid)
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
			end

			findCarryPrompt = function(promptUid, promptTarget, promptMaxDistance)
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
			end
		end

		local carryFieldEggByUid

		carryFieldEggByUid = function(carryEggUid)
			local eggState = tbl.EggState

			if type(carryEggUid) == "string" and type(eggState) == "table" and type(eggState.CarryFieldEgg) == "function" then
				pcall(eggState.CarryFieldEgg, carryEggUid)
			end
		end

		local waitForCorrectEgg

		do
			local function currentCarryUid()
				local carryUid = saeApi.Steal.CarryUid
				return type(carryUid) == "string" and carryUid or nil
			end

			local function carryUidMatches(matchUid)
				local carryUid = currentCarryUid()
				if not carryUid or type(matchUid) ~= "string" then
					return true
				end
				return carryUid == matchUid
			end

			local function isUidInHand(handUid)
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
			end

			local function releaseHeldEgg(releasePlayer)
				local eggState = tbl.EggState

				if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
					pcall(eggState.DropFieldEgg, "PlayerRequest")
				end

				local releaseElapsed = 0

				while saeApi.Steal.Carrying and releaseElapsed < 1 and not shouldCancelSteal(releasePlayer) do
					releaseElapsed += RunService.Heartbeat:Wait()
				end
			end

			waitForCorrectEgg = function(waitEggUid, waitPlayer)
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
			end
		end

		local grabEggAtPrompt

		grabEggAtPrompt = function(grabEggRecord, grabPlayer)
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
						pcall(function()
							grabPrompt.HoldDuration = 0
						end)

						missStreak = 0

						if typeof(fireproximityprompt) == "function" then
							pcall(fireproximityprompt, grabPrompt)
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
		end

		local isRagdolled

		local ragdollModule = safeRequire(function()
			return ReplicatedStorage.Shared.Modules.Ragdoll
		end)

		isRagdolled = function()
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
		end

		local nearestNodeTo, jumpWaitLimit, snapDistance, moveToPoint, stealHome, isGuardSleeping, guardStrikePoint

		do
			local function waitForEggAvailable(availableUid, snapshotPlayer)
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
			end

			local function distanceToEggNode(distEgg)
				local distRoot = saeApi.Root()
				local position = typeof(distEgg.CFrame) == "CFrame" and distEgg.CFrame.Position or nil
				if not distRoot or not position then
					return math.huge
				end
				return (distRoot.Position - position).Magnitude
			end

			nearestNodeTo = function(nodes)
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
			end

			jumpWaitLimit = 20
			snapDistance = 90
			local standupTries = 6

			moveToPoint = function(moveTarget, movePlayer, mustBeCarrying, moveMaxSpeed, abortIfDisplaced, extraCheck)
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

				local connection = RunService.Heartbeat:Connect(function(deltaTime)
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

					pcall(function()
						beatRoot.CFrame = CFrame.new(position) * cframe
						beatRoot.AssemblyLinearVelocity = Vector3.zero
						beatRoot.AssemblyAngularVelocity = Vector3.zero
					end)

					if flag4 then
						flag3 = true
					end
				end)

				local connection2 = RunService.PreSimulation:Connect(function(deltaTime)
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
				end)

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
			end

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

			stealHome = function()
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
			end

			saeApi.StealHome = stealHome

			saeApi.InsideBase = function(insidePosition)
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
			end

			local function teleportCharacterTo(teleportPosition)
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

				pcall(function()
					character:PivotTo(cFrame)
				end)

				if (teleportRoot.Position - teleportPosition).Magnitude > 3 then
					pcall(function()
						teleportRoot.CFrame = cFrame
					end)
				end

				for _, descendant in ipairs(character:GetDescendants()) do
					if descendant:IsA("BasePart") then
						pcall(function()
							descendant.AssemblyLinearVelocity = Vector3.zero
							descendant.AssemblyAngularVelocity = Vector3.zero
						end)
					end
				end

				return true
			end

			local function snapPartsToRoot(snapPosition)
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
						pcall(function()
							descendant.CFrame = snapPartsRoot.CFrame
							descendant.AssemblyLinearVelocity = Vector3.zero
						end)
					end
				end
			end

			local function waitForStand(standPlayer, standPosition)
				local standElapsed = 0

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
							for _, descendant in ipairs(character:GetDescendants()) do
								if descendant:IsA("Constraint") and string.find(descendant.Name, "RagdollConstraint", 1, true) then
									flag3 = true
									break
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
			end

			local function guardForArea(guardArea)
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("GuardAreas")
				local areaId = world and guardArea and guardArea.AreaId and world:FindFirstChild(guardArea.AreaId)
				return areaId and areaId:FindFirstChild("Guard") or nil
			end

			isGuardSleeping = function(sleepArea)
				local sleepingGuard = guardForArea(sleepArea)
				return sleepingGuard ~= nil and sleepingGuard:GetAttribute("GuardState") == "Sleeping"
			end

			local guardOffset = 3

			guardStrikePoint = function(strikeArea)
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
			end

			local function watchRagdollLanding(armPlayer, destination)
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
			end

			local function awaitLanding(landingPlayer, watch, onTick)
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
			end

			local teleportSnapDistance = 20

			local function grabEggTimed(timedEgg, timedGrabPlayer, grabDuration, movePosition)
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
							pcall(function()
								timedPrompt.HoldDuration = 0
							end)

							if typeof(fireproximityprompt) == "function" then
								pcall(fireproximityprompt, timedPrompt)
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
			end

			local function secureEgg(secureEggTarget, securePlayer, alreadyCarrying, secureGuard)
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
			end

			local huge = math.huge
			local huge2 = math.huge

			local function nearestPromptPart(promptPosition, maxDistance, promptUid)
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
			end

			local function nodePosition(nodeUid)
				local areaEggSlotsClient = workspace:FindFirstChild("AreaEggSlotsClient")
				local foundNode = workspace:FindFirstChild(nodeUid) or areaEggSlotsClient and areaEggSlotsClient:FindFirstChild(nodeUid)
				if not foundNode then
					return nil
				end

				local ok, result = pcall(function()
					return foundNode:GetPivot().Position
				end)

				return ok and result or nil
			end

			local function eggBottomPosition(bottomUid)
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
			end

			local function isHeldByOther(heldUid)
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
			end

			local function chaseAndGrabEgg(chasePlayer, chaseUid)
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

						connection = RunService.PreSimulation:Connect(function(deltaTime)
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

							pcall(function()
								followRoot.AssemblyLinearVelocity = assemblyLinearVelocity
								followRoot.AssemblyAngularVelocity = Vector3.zero
							end)
						end)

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
						pcall(function()
							chasePrompt.HoldDuration = 0
						end)

						huge4 = 0

						if typeof(fireproximityprompt) ~= "function" then
							state = 46
						else
							state = 45
						end
					elseif state == 45 then
						pcall(fireproximityprompt, chasePrompt)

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
			end

			local function flyAndGrabEgg(flyEgg, flyPlayer)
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
			end

			local guardClaim = { Uid = nil, Freed = nil, Token = nil }
			local claimRange = 3

			local function findThreateningGuard()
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
			end

			local function strikeGuardThenChase(strikePlayer, strikeUid, guardPos)
				local targetGuard = findThreateningGuard()
				if not targetGuard then
					return false
				end
				local strikeLandingWatch = watchRagdollLanding(strikePlayer, guardPos + Vector3.new(0, 3, 0))
				local strikeElapsed = 0

				while true do
					if not strikeLandingWatch.Landed and strikeElapsed < jumpWaitLimit and not shouldCancelSteal(strikePlayer) then
						local ok, result = pcall(function()
							return targetGuard:GetPivot().Position
						end)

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
			end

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

			saeApi.SafeCarry.Avoid = function(from, to)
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
			end

			saeApi.SafeCarry.NewHuman = function(carrying)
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
			end

			saeApi.SafeCarry.React = function(min, max)
				local lo = math.max(0, math.min(min, max))
				local hi = math.max(min, max, 0)
				return lo + math.random() * (hi - lo)
			end

			saeApi.SafeCarry.RunTo = function(runToEgg, runToPlayer)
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

				if str3 == "field" then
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
						local runSpeed = safeCarry.Cap(safeCarry.RunSpeed)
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
							local runSpeed = safeCarry.Cap(safeCarry.RunSpeed)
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
							pcall(function()
								humanoid.Jump = true
							end)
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

				local connection = RunService.Heartbeat:Connect(function()
					local waitRoot = saeApi.Root()
					if not waitRoot or not vector or saeApi.Steal.Carrying or saeApi.AntiGuard.Busy then
						return
					end
					local vector2 = Vector3.new(vector.X - waitRoot.Position.X, 0, vector.Z - waitRoot.Position.Z)

					pcall(function()
						if vector2.Magnitude > 1.5 then
							local rotation = waitRoot.CFrame.Rotation
							waitRoot.CFrame = CFrame.new(vector.X, waitRoot.Position.Y, vector.Z) * rotation
						end

						waitRoot.AssemblyLinearVelocity = Vector3.new(0, math.min(waitRoot.AssemblyLinearVelocity.Y, 0), 0)
					end)
				end)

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
			end

			saeApi.SafeCarry.Pace = function()
				local paceRunSpeed = tonumber(saeApi.SafeCarry.RunSpeed) or 1
				paceRunSpeed = saeApi.SafeCarry.Cap(paceRunSpeed)
				return math.max(saeApi.WalkSpeed() * paceRunSpeed, 16)
			end

			saeApi.SafeCarry.Plan = function(areaId, distance, mult)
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
			end

			saeApi.SafeCarry.Unsafe = function(unsafeEgg)
				local safeCarry = saeApi.SafeCarry
				if not safeCarry.Enabled or type(unsafeEgg) ~= "table" or not unsafeEgg.Uid or not safeCarry.Blocked[unsafeEgg.Uid] then
					return nil
				end
				return string.format("the guard caught you with this %s before, skipping it", tostring(unsafeEgg.Category))
			end

			saeApi.SafeCarry.Settle = function(settlePlayer, settleEgg)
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
			end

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

			saeApi.SafeCarry.Regrab = function(regrabPlayer, uid, force)
				local sc = saeApi.SafeCarry

				if saeApi.Steal.Carrying then
					return true
				end

				if not sc.Teleport or (saeApi.AntiGuard.Enabled and not force) then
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
			end

			saeApi.SafeCarry.LineDropHome = function(lineDropPlayer)
				if LinkhiveLib.ReleaseCamera then pcall(LinkhiveLib.ReleaseCamera) end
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
						if type(rigSyncAction) == "table" and rigSyncAction.Action == "Relocate" then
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

						pcall(function()
							moveLoopRoot.AssemblyLinearVelocity = Vector3.new(moveVelocity.X, moveLoopRoot.AssemblyLinearVelocity.Y, moveVelocity.Z)
						end)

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

						pcall(saeApi.PostClone)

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
									pcall(function()
										hopLoopRoot.CFrame = CFrame.new(x2, hopY, lineLaneZ) * CFrame.Angles(0, 1.5707963267948966, 0)
										hopLoopRoot.AssemblyLinearVelocity = Vector3.zero
										hopLoopRoot.AssemblyAngularVelocity = Vector3.zero
									end)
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

									local settle = 0

									while settle < 0.12 and not shouldCancelSteal(lineDropPlayer) do
										settle += RunService.Heartbeat:Wait()
										tripStop()
									end

									str2 = string.format("Delivery step %d/%d: dropping the egg", hopStops, hopStopsWanted + 1)
									local eggState = tbl.EggState

									if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
										pcall(eggState.DropFieldEgg, "PlayerRequest")
									end

									local dropWait = 0

									while steal.Carrying and dropWait < 1 and not shouldCancelSteal(lineDropPlayer) do
										dropWait += RunService.Heartbeat:Wait()
										tripStop()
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
											pcall(function()
												stopRoot.CFrame = CFrame.new(x2, hopY, lineLaneZ) * CFrame.Angles(0, 1.5707963267948966, 0)
												stopRoot.AssemblyLinearVelocity = Vector3.zero
												stopRoot.AssemblyAngularVelocity = Vector3.zero
											end)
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
					local hopWait = 0

					while hopWait < (safeCarry.Teleport and 0.05 or safeCarry.DropDelay) and steal.Carrying and not shouldCancelSteal(lineDropPlayer) do
						hopWait += RunService.Heartbeat:Wait()
					end

					if steal.Carrying then
						str2 = "Line Drop: dropping the egg next to the line"
						local eggState = tbl.EggState

						if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
							pcall(eggState.DropFieldEgg, "PlayerRequest")
						end

						local dropWait = 0

												while steal.Carrying and dropWait < 1 and not shouldCancelSteal(lineDropPlayer) do
							dropWait += RunService.Heartbeat:Wait()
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
							pcall(function()
								shakeRoot.CFrame = CFrame.new(flag4 and vector2 or vector) * CFrame.Angles(0, 1.5707963267948966, 0)
								shakeRoot.AssemblyLinearVelocity = Vector3.zero
							end)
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
								pcall(function()
									humanoid.PlatformStand = false
									local state = humanoid:GetState()

									if state == Enum.HumanoidStateType.Physics or state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown then
										humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
									end
								end)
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
			end

			saeApi.SafeCarry.Home = function(homePlayer)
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
					baseSpeed = scaledSpeed
					safeCarry.PlanOk = planOk
					safeCarry.FloorSpeed = safeCarry.BeatGuard and math.min(beatGuardSpeed + math.max(safeCarry.GuardMargin, 1), planMaxSpeed) or 0
					str2 = string.format("Carrying home at %d (carry %d, guard %d, max %d)%s", math.floor(scaledSpeed + 0.5), math.floor(homeGuardSpeed + 0.5), math.floor(beatGuardSpeed + 0.5), math.floor(planMaxSpeed + 0.5), planOk and "" or ", guard is faster, going at your max safe speed")
				end

				local function raiseToCarryHeight()
					local carryHeight = math.max(0, safeCarry.Height)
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
					local climbHeight = flag3 and 0 or math.max(0, safeCarry.Height)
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
						pcall(function()
							if humanoid and vector2.Magnitude > 0.01 then
								humanoid:MoveTo(carryLoopRoot.Position + vector2.Unit * math.min(vector2.Magnitude, 30))
							end
						end)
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

						pcall(function()
							carryLoopRoot.AssemblyLinearVelocity = Vector3.new(vector3.X, homeVy, vector3.Z)
						end)
					else
						local vector3 = vector2.Magnitude > 0.01 and vector2.Unit * math.min(carryStepSpeed, vector2.Magnitude / 0.05) or Vector3.zero

						pcall(function()
							carryLoopRoot.AssemblyLinearVelocity = Vector3.new(vector3.X, carryLoopRoot.AssemblyLinearVelocity.Y, vector3.Z)

							if safeCarry.RunAnimate and humanoid and vector2.Magnitude > 0.01 then
								humanoid:Move(vector2.Unit, false)
							end
						end)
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
					local eggState = tbl.EggState

					if type(eggState) == "table" and type(eggState.DropFieldEgg) == "function" then
						pcall(eggState.DropFieldEgg, "PlayerRequest")
					end
				end

				return safeCarry.LastDelivered >= now
			end

			local InstantEngine = (function()
				local conns, alive = {}, true
				local EggState = tbl.EggState
				local function remote(name)
					return networking:FindFirstChild(name)
				end
				local function root()
					return saeApi.Root()
				end
				local function walkSpeed()
					return saeApi.WalkSpeed()
				end

local CFG = {
	SpeedCap = 1.15,
	HopRatio = 1.515,
	HopMin = 40,
	HopGap = 0.06,
	HopGapMin = 0.06,
	HopGapMax = 0.2,
	HopRetries = 6,
	HopLift = 42,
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

local state = { Carrying = false, Uid = nil, Delivered = 0, Busy = false, Cancel = false, Mult = 1, PulledAt = 0, HeldSeen = 0, GuessedDrop = false }

if type(EggState) == "table" and type(EggState.CarryChanged) == "table" and type(EggState.CarryChanged.Connect) == "function" then
	conns[#conns + 1] = EggState.CarryChanged:Connect(function(carryPayload)
		local carrying = type(carryPayload) == "table" and carryPayload.IsCarrying == true
		if carrying and carryPayload.GuardDisabled == true then
			carrying = false
		end
		state.GuessedDrop = false
		if carrying then
			state.HeldSeen = os.clock()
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
	conns[#conns + 1] = remote("RE/RigSync/Refresh").OnClientEvent:Connect(function(rigRefreshAction)
		if type(rigRefreshAction) == "table" and rigRefreshAction.Action == "Relocate" then
			state.PulledAt = os.clock()
		end
	end)
end)

local function takeEgg(uid)
	if type(uid) == "string" and type(EggState) == "table" and type(EggState.CarryFieldEgg) == "function" then
		pcall(EggState.CarryFieldEgg, uid)
	end
end

local function dropEgg()
	if type(EggState) == "table" and type(EggState.DropFieldEgg) == "function" then
		pcall(EggState.DropFieldEgg, "PlayerRequest")
	end
end

local function promptNear(position, radius)
	local best, bestDistance = nil, radius
	for _, child in ipairs(workspace:GetChildren()) do
		if child.Name == "SmartPromptPart" and child:IsA("BasePart") then
			local prompt = child:FindFirstChild("CarryAreaEgg")
			if prompt and prompt:IsA("ProximityPrompt") then
				local distance = (child.Position - position).Magnitude
				if distance < bestDistance then
					best, bestDistance = prompt, distance
				end
			end
		end
	end
	return best
end

local function heldByMe(uid)
	local character = localPlayer.Character
	if type(uid) ~= "string" or not character then
		return false
	end
	local egg = workspace:FindFirstChild(uid)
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
end

task.spawn(function()
	while alive do
		task.wait(0.2)
		if not state.Carrying then
			if state.GuessedDrop and heldByMe(state.Uid) then
				state.GuessedDrop, state.Carrying, state.HeldSeen = false, true, os.clock()
			end
		elseif heldByMe(state.Uid) then
			state.HeldSeen = os.clock()
		elseif os.clock() - state.HeldSeen > 0.8 then
			state.Carrying, state.GuessedDrop = false, true
		end
	end
end)

local function snapshot()
	local list = {}
	local ok, result = pcall(function()
		return remote("RF/EggWorld/AskFieldEggSnapshot"):InvokeServer()
	end)
	local records = ok and type(result) == "table" and result.Records or nil
	if type(records) ~= "table" then
		return list
	end
	for _, record in pairs(records) do
		if type(record) == "table" and type(record.Uid) == "string" and (record.State == "Slot" or record.State == "Dropped") and typeof(record.BottomCFrame) == "CFrame" then
			list[#list + 1] = record
		end
	end
	return list
end

local function eggPosition(uid)
	for _, record in ipairs(snapshot()) do
		if record.Uid == uid then
			return record.BottomCFrame.Position
		end
	end
	return nil
end

local function status(text)
	str2 = text
end

local function frozenCamera()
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
end

local fpsGen = 0
local function fpsOn()
	if typeof(setfpscap) ~= "function" or saeApi.SafeCarry.TpFpsCap == false then
		return
	end
	fpsGen += 1
	local mine = fpsGen
	task.spawn(function()
		local high = true
		local started = os.clock()
		while fpsGen == mine and os.clock() - started < 60 do
			pcall(setfpscap, high and FPS[1] or FPS[2])
			high = not high
			task.wait(FPS[3])
		end
	end)
end

local function fpsOff()
	fpsGen += 1
	if typeof(setfpscap) == "function" then
		pcall(setfpscap, 240)
	end
end

local stealClone = nil
local function dropClone()
	local copy = stealClone
	stealClone = nil
	if copy then
		pcall(function()
			copy:Destroy()
		end)
	end
end

local function postClone()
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
		stealClone = copy
	end
end

local function lineInfo()
	local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
	world = world and world:FindFirstChild("Areas")
	world = world and world:FindFirstChild("SeparationLine")
	local ok = world and world:IsA("BasePart")
	return ok and world.Position.X or 552.2, ok and world.Position.Y or 67.67
end

local function homePoint()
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
end

local function place(position)
	local r = root()
	if not r then
		return
	end
	pcall(function()
		r.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(90), 0)
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
	end)
end

local dangerCache, dangerAt = {}, 0
local function dangers()
	if os.clock() - dangerAt < 1 then
		return dangerCache
	end
	dangerAt = os.clock()
	local list = {}
	local function add(inst)
		local ok, cf, size = pcall(function()
			if inst:IsA("Model") then
				return inst:GetBoundingBox()
			elseif inst:IsA("BasePart") then
				return inst.CFrame, inst.Size
			end
		end)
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
end

local function avoid(from, to)
	for _, d in ipairs(dangers()) do
		local x0, x1, z0, z1 = d.MinX - 12, d.MaxX + 12, d.MinZ - 12, d.MaxZ + 12
		local inside = from.X >= x0 and from.X <= x1 and from.Z >= z0 and from.Z <= z1
		if not inside then
			local t0, t1, hit = 0, 1, true
			for _, axis in ipairs({ { from.X, to.X - from.X, x0, x1 }, { from.Z, to.Z - from.Z, z0, z1 } }) do
				local pos, delta, lo, hi = axis[1], axis[2], axis[3], axis[4]
				if math.abs(delta) < 1e-6 then
					if pos < lo or pos > hi then
						hit = false
					end
				else
					local ta, tb = (lo - pos) / delta, (hi - pos) / delta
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
end

local function eggNow(uid, cache)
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
end

local function grab(uid, timeout)
	local cache = { At = 0 }
	local waited, since = 0, 1
	while not state.Carrying and waited < timeout and not state.Cancel do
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
				local prompt = promptNear(egg - Vector3.new(0, 3, 0), 10)
				if prompt and typeof(fireproximityprompt) == "function" then
					pcall(function()
						prompt.HoldDuration = 0
					end)
					pcall(fireproximityprompt, prompt)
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
end

local function regrab(uid)
	if state.Carrying then
		return true
	end
	local r = root()
	local egg = eggPosition(uid)
	if r and egg and Vector3.new(r.Position.X - egg.X, 0, r.Position.Z - egg.Z).Magnitude > CFG.RegrabFar then
		status("The egg fell far behind, teleporting onto it")
		place(egg + Vector3.new(0, 3, 0))
	else
		status("The egg fell close, taking it back")
	end
	return grab(uid, 3)
end

local function groundY(position, fallback)
	local y = fallback
	pcall(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { localPlayer.Character }
		params.IgnoreWater = true
		local hit = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
		if hit and hit.Material ~= Enum.Material.Water and math.abs(hit.Position.Y - fallback) < 40 then
			y = hit.Position.Y + 3.5
		end
	end)
	return y
end

local function carrySpeed(distance)
	local ws = walkSpeed()
	local base = ws * math.min(CFG.CarryRatio, CFG.SpeedCap) * state.Mult
	local fast = base * 1.5
	local excess = 5.5 * base
	local limit = fast
	if distance and distance > excess then
		limit = math.min(fast, base * distance / (distance - excess))
	end
	return math.min(math.max(math.min(base * CFG.EasyRatio, limit), base), math.max(ws * CFG.SpeedCap, base))
end

local function runHome(lineX, laneZ)
	local started = os.clock()
	local home = homePoint()
	local checkpoint = lineX - 7
	local height = CFG.Height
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
end

local function instantTP(uid)
	local started = os.clock()
	local lineX, lineY = lineInfo()
	local r = root()
	if not r then
		return false
	end
	local laneZ = math.clamp(r.Position.Z, -425, -300)
	local landing = Vector3.new(lineX + CFG.LandOffset, lineY + 3.35, laneZ)

	local hopStep = math.max(walkSpeed() * CFG.HopRatio, CFG.HopMin)
	local hopY = r.Position.Y + CFG.HopLift
	local x = r.Position.X
	local retries = 0
	local releaseCamera = frozenCamera()
	state.ReleaseCamera = releaseCamera
	pcall(postClone)
	fpsOn()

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
		local held = 0
		while held < CFG.HopGap do
			place(Vector3.new(nextX, hopY, laneZ))
			held += RunService.Heartbeat:Wait()
		end

		local check = root()
		local pulled = state.PulledAt > pulledBefore or (check ~= nil and (check.Position.X - nextX > 10 or check.AssemblyLinearVelocity.Magnitude > 150))
		if pulled and state.Carrying and not state.Cancel then
			retries += 1
			CFG.HopGap = math.min(CFG.HopGapMax, CFG.HopGap + 0.02)
			if retries > CFG.HopRetries then
				break
			end
			status(string.format("Instant TP: pulled back, retry %d/%d", retries, CFG.HopRetries))
			local settle = 0
			while settle < 0.12 and not state.Cancel do
				place(Vector3.new(x, hopY, laneZ))
				settle += RunService.Heartbeat:Wait()
			end
		else
			x = nextX
			CFG.HopGap = math.max(CFG.HopGapMin, CFG.HopGap - 0.01)
		end
	end

	status("Instant TP: landing next to the line")
	landing = Vector3.new(landing.X, groundY(landing, landing.Y), landing.Z)
	local function land()
		local current = root()
		if current and current.Position.X <= landing.X + 1 and current.Position.Y > landing.Y - 25 then
			pcall(function()
				current.AssemblyLinearVelocity = Vector3.zero
			end)
			return
		end
		place(landing)
	end
	land()
	for attempt = 1, 3 do
		local settle = 0
		while settle < CFG.LandSettle and not state.Cancel do
			settle += RunService.Heartbeat:Wait()
		end
		local landed = root()
		if state.Carrying and landed and (landed.Position.X - landing.X > 12 or landed.Position.Y < landing.Y - 25) then
			status("Instant TP: landing retry " .. attempt)
			land()
		else
			break
		end
	end
	dropClone()

	if state.Carrying and not state.Cancel then
		local delay = 0
		while delay < CFG.DropDelay do
			delay += RunService.Heartbeat:Wait()
		end
		status("Instant TP: dropping the egg")
		dropEgg()
		local waited = 0
		while state.Carrying and waited < 1 and not state.Cancel do
			waited += RunService.Heartbeat:Wait()
		end
		local current = root()
		if current then
			pcall(function()
				current.AssemblyLinearVelocity = Vector3.zero
				current.AssemblyAngularVelocity = Vector3.zero
			end)
		end
		releaseCamera()
		dropClone()
		status("Instant TP: taking the egg back")
		if not grab(uid, 3) and not regrab(uid) then
			fpsOff()
			status("Could not take the egg back")
			return false
		end
		dropClone()
	end
	releaseCamera()

	local ok = false
	if state.Carrying then
		ok = runHome(lineX, laneZ)
	end
	fpsOff()
	return ok or state.Delivered >= started
end

				local E = {}

				function E.deliver(uid, cancelFn)
					state.Cancel = false
					state.Uid = uid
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
					pcall(dropClone)
					if state.ReleaseCamera then
						pcall(state.ReleaseCamera)
						state.ReleaseCamera = nil
					end
					pcall(fpsOff)
					if not ok then
						status("Instant TP error: " .. tostring(result))
						return false
					end
					return result == true
				end

				addCleanup(function()
					alive = false
					for _, c in ipairs(conns) do
						pcall(function()
							c:Disconnect()
						end)
					end
				end)
				return E
			end)()

			saeApi.InstantEngine = InstantEngine
			saeApi.SafeCarry.InstantHome = function(instantPlayer)
				local uid = saeApi.Steal.CarryUid
				if not saeApi.AntiGuard.Enabled and type(uid) == "string" then
					return InstantEngine.deliver(uid, function()
						return shouldCancelSteal(instantPlayer)
					end)
				end
				return saeApi.SafeCarry.LineDropHome(instantPlayer)
			end

			local function deliverOnce(deliverPlayer)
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

								pcall(function()
									carryRoot.AssemblyLinearVelocity = Vector3.new(0, riseVelocity, 0)
								end)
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
						return saeApi.SafeCarry.Home(deliverPlayer)
					end
				end

				if saeApi.SafeCarry.Teleport then
					if saeApi.Steal.Carrying then
						saeApi.ClearClones()
					end
					return saeApi.SafeCarry.InstantHome(deliverPlayer)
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
			end

			local function deliverAttempt(deliveryEgg)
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
			end

			local function formatCompactNumber(numValue)
				local scaledNumber = tonumber(numValue) or 0
				local unitSuffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local suffixIndex = 1

				while math.abs(scaledNumber) >= 1000 and suffixIndex < #unitSuffixes do
					scaledNumber /= 1000
					suffixIndex += 1
				end

				return string.format(suffixIndex == 1 and "%.0f%s" or "%.2f%s", scaledNumber, unitSuffixes[suffixIndex])
			end

			local function describeEgg(eggInfo)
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
			end

			local flag3 = false
			local stealRetryInterval = 0.5
			local stealCooldown = 0.6
			local nextScanAt = 0
			local nextIdleAt = 0

			local function runSteal()
				local stealGen = stealGeneration
				saeApi.Steal.Active = true

				if saeApi.SafeCarry.Teleport and saeApi.SafeCarry.TpFpsCap ~= false then
					pcall(saeApi.CarryCap.On, "pulse")
					task.spawn(function()
						while saeApi.Steal.Active do
							task.wait(0.25)
						end
						pcall(saeApi.CarryCap.Off)
					end)
				end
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
					if flag4 or flag5 then
						return (finishSteal("Target is right here, taking it"))
					end
				end

				if saeApi.SafeCarry.Enabled and saeApi.SafeCarry.Approach == "Run" then
					local runToResult = saeApi.SafeCarry.RunTo(targetEgg, stealGen)
					local flag4, runFailReason

					if runToResult then
						if waitForCorrectEgg(targetEgg.Uid, stealGen) then
							flag4 = deliverAttempt(stealGen)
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
			end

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

			scheduler.Add(function()
				local flag4 = nil

				if stateStatusHandle then
					flag4 = type(stateStatusHandle.Set) == "function"
				end

				if flag4 then
					pcall(stateStatusHandle.Set, nil, str2)
				end

				local flag5 = nil

				if eggStatusHandle then
					flag5 = type(eggStatusHandle.Set) == "function"
				end

				if flag5 then
					pcall(eggStatusHandle.Set, nil, str)
				end

				if not saeApi.Toggle(stealToggleRef, false) then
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
			end)
		end

		stealToggleRef = autoStealToggle

		stopSteal = function()
			stealGeneration += 1
			table.clear(nextAttemptByUid)
			saeApi.Steal.Active = false
			saeApi.Steal.Wanted = false
			local stealToggleOn = saeApi.Toggle(stealToggleRef, false)
			saeApi.Shield("steal", stealToggleOn)

			if not stealToggleOn then
				saeApi.Movement.StealFirst = false
				table.clear(forcedQueue)
				table.clear(priorityUids)
				table.clear(cancelledUids)
			end

			stopTeleport()
			saeApi.StopWalking()
			scheduler.Wake()
		end

		do
			local function resetStealState()
				stealGeneration += 1
				saeApi.Steal.Active = false
				stopTeleport()
				saeApi.StopWalking()
			end

			local function isStealToggleOn()
				if saeApi.Toggle(stealToggleRef, false) then
					return true
				end

				if stealToggleRef and type(stealToggleRef.Set) == "function" then
					pcall(stealToggleRef.Set, stealToggleRef, true)
				end

				return false
			end

			saeApi.CancelSteal = function(cancelledUid)
				if type(cancelledUid) ~= "string" then
					return
				end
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

		--!mv:omit
		local function flushUiQueue()
			local uiQueue = saeApi.UiQueue
			if #uiQueue == 0 then
				return
			end
			saeApi.UiQueue = {}

			for _, queuedCallback in ipairs(uiQueue) do
				pcall(queuedCallback)
			end
		end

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

			local function findAssetEntry(assetCategory)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag3 = type(directory) == "table" and directory[tostring(assetCategory)] or nil
				return type(flag3) == "table" and flag3 or nil
			end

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
			local function refreshPlaceEggs()
				if type(saeApi.PlaceEggRefresh) == "function" then
					saeApi.PlaceEggRefresh()
				end
			end

			local function selectedNames(selection)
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
			end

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

			local function setMinPlaceValue(valueArg, unitArg)
				if valueArg ~= nil then
					minValueNumber = math.max(0, math.floor(tonumber(valueArg) or minValueNumber))
				end

				if unitArg ~= nil then
					str3 = tostring(unitArg)
				end

				placeMinValue = minValueNumber * (valueUnits[str3] or valueUnits["M/s"]).Mult
			end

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

			local function invokeRemoteFn(remoteName, remoteArgs)
				local remoteInst = networking:FindFirstChild(remoteName)
				if not remoteInst or not remoteInst:IsA("RemoteFunction") then
					return false, nil
				end
				return pcall(remoteInst.InvokeServer, remoteInst, remoteArgs)
			end

			local function findEggAsset(lookupEgg)
				local directory = tbl.Assets and tbl.Assets.Directory
				local flag4 = type(directory) == "table" and directory[tostring(lookupEgg.AssetCategory)] or nil
				return type(flag4) == "table" and flag4 or nil
			end

			local function eggRarityOf(rarityLookupEgg)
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
			end

			local function eggIncomeOf(incomeLookupEgg)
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
			end

			local function backpackSlots()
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
			end

			local function collectPlaceCandidates()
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
			end

			local function canPlaceNow(placedCountArg)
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
			end

			local function computeCapacity()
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
			end

			local gridY = -0.5
			local gridMin = -24

			local function penPositions()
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
			end

			local gridRng = Random.new()

			local function buildGridSlots(occupiedPositions)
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
			end

			local function updatePlaceStatus()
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
			end

			local function flyPath(flyTarget, cancelFn)
				local flyRoot = saeApi.Root()
				if not flyRoot then
					return false
				end
				local position = flyRoot.Position
				local flyTimeout = (flyTarget - position).Magnitude / math.max(400, 1) + 3
				local flag4 = nil
				local flyElapsed = 0

				local connection2 = RunService.Heartbeat:Connect(function(deltaTime)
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
				end)

				while flag4 == nil do
					RunService.Heartbeat:Wait()
				end

				connection2:Disconnect()
				return flag4
			end

			local function separationLineX()
				local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
				world = world and world:FindFirstChild("Areas")
				world = world and world:FindFirstChild("SeparationLine")
				return world and world:IsA("BasePart") and world.Position.X or 552
			end

			local flyToPoint = nil

			local function oppositeHomePos(checkPos)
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
			end

			flyToPoint = function(destPos, destCancel, moveOwner, skipHome)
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
				local moveAltitude = math.max(moveRoot.Position.Y, raisedDest.Y) + penAltOffset

				local ok, result = pcall(function()
					return flyPath(Vector3.new(moveRoot.Position.X, moveAltitude, moveRoot.Position.Z), destCancel) and flyPath(Vector3.new(raisedDest.X, moveAltitude, raisedDest.Z), destCancel) and flyPath(raisedDest, destCancel)
				end)

				ok = ok and result == true
				saeApi.Driving = math.max(0, saeApi.Driving - 1)
				saeApi.Shield(moveOwner or "place", false)
				return ok
			end

			saeApi.FlyTo = function(flyDest, flyCancel, flyOwner)
				return flyToPoint(flyDest, flyCancel, flyOwner or "fly")
			end

			local function runPlaceEgg()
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
					if not (placedThisPass >= remainingSlots or isPlaceCancelled()) then
						if not ensureAtPen() then
							str3 = "Pen out of reach, stopping this pass"
							break
						else
							local ok, result = pcall(eggState.WearEggTool, candEgg.Uid)

							if ok and result ~= false then
								task.wait(0.15)
								local slotAttempts = 0
								local flag4 = false

								for _, slotCFrame in ipairs(buildGridSlots(occupiedPenPositions)) do
									if not (isPlaceCancelled() or slotAttempts >= maxPlaceAttempts) then
										slotAttempts += 1
										local AskPlaceEgg, placeResult = invokeRemoteFn("RF/EggWorld/AskPlaceEgg", { Uid = candEgg.Uid, LocalCFrame = slotCFrame })

										if AskPlaceEgg and placeResult ~= false then
											table.insert(occupiedPenPositions, Vector2.new(slotCFrame.Position.X, slotCFrame.Position.Z))
											placedThisPass += 1
											flag4 = true
											break
										else
											continue
										end
									end

									break
								end

								if flag4 then
									failStreak = 0
									continue
								else
									failedPlaceUids[candEgg.Uid] = true
									failStreak += 1
									if not (failStreak >= 2) then
										continue
									end
								end
							else
								failedPlaceUids[candEgg.Uid] = true
								continue
							end
						end
					end

					break
				end

				if type(eggState.DoffEggTool) == "function" then
					pcall(eggState.DoffEggTool)
				end

				if placedThisPass == 0 then
					placeNextAt = os.clock() + placeRetryDelay
				end

				return placedThisPass > 0
			end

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

			local connection2 = RunService.Heartbeat:Connect(function(deltaTime)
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

			local function invokeTreadmillRemote(treadmillRemoteName)
				local treadmillRemote = networking:FindFirstChild(treadmillRemoteName)
				if not treadmillRemote or not treadmillRemote:IsA("RemoteFunction") then
					return false, nil, nil
				end
				local ok, result, result2 = pcall(treadmillRemote.InvokeServer, treadmillRemote)
				return ok, result, result2
			end

			local notGroundedCount = 0
			local flag3 = false

			local function handleWearResult(wearOk, wearResult, wearErr)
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
			end

			local treadmillToggle = nil
			local stayOnToggle = nil
			local flag4 = false
			local treadmillGen = 0
			local flag5 = false
			local treadmill = saeApi.Treadmill

			local function isTreadmillOn()
				return saeApi.Toggle(treadmillToggle, false)
			end

			local function isMovementBusy()
				local movement = saeApi.Movement
				return movement.PlaceWanted or movement.ScrambleWanted or movement.MutationWanted or movement.FracturedWanted or movement.Owner ~= nil and movement.Owner ~= "treadmill" or saeApi.Steal.Active or saeApi.Steal.Carrying
			end

			local function tryRideTreadmill()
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
			end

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

				if flag4 or isMovementBusy() then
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

			local function invokeHatchRemote(hatchRemoteName, hatchRemoteArgs)
				local hatchRemote = networking:FindFirstChild(hatchRemoteName)
				if not hatchRemote or not hatchRemote:IsA("RemoteFunction") then
					return false, nil
				end
				return pcall(hatchRemote.InvokeServer, hatchRemote, hatchRemoteArgs)
			end

			local function passesHatchFilter(filterEgg)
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
			end

			local function listReadyEggs()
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
			end

			local function isHatchEnabled()
				return saeApi.Toggle(hatchToggle, false) or saeApi.RiftOn("Hatch")
			end

			local function performHatch()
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
			end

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

			local function hatch()
				hatchGen += 1
				table.clear(hatchFailTimes)
				scheduler.Wake()
			end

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

			local function setMinHatchValue(hatchValueArg, hatchUnitArg)
				if hatchValueArg ~= nil then
					hatchMinValueState.Value = math.max(0, math.floor(tonumber(hatchValueArg) or hatchMinValueState.Value))
				end

				if hatchUnitArg ~= nil then
					hatchMinValueState.Unit = tostring(hatchUnitArg)
				end

				hatchConfig.MinIncome = hatchMinValueState.Value * (hatchValueUnits[hatchMinValueState.Unit] or hatchValueUnits["M/s"]).Mult
				hatch()
			end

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

			local function getEquipCapacity(saveData)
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
			end

			local function equipEggIncome(equipIncomeEgg)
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
			end

			local function collectInventory()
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
			end

			local function selectEquipUids(equipItems, equipCapacity)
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
			end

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
			end)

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

			local function rarityLabelFor(targetRarity)
				for _, rarityLabel in ipairs(maxRarityOptions) do
					if maxRarityValueByName[rarityLabel] == targetRarity then
						return rarityLabel
					end
				end

				return maxRarityOptions[1]
			end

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

			local function formatMoney(formatAmount)
				local scaledAmount = tonumber(formatAmount) or 0
				local moneySuffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local suffixIndex = 1

				while math.abs(scaledAmount) >= 1000 and suffixIndex < #moneySuffixes do
					scaledAmount /= 1000
					suffixIndex += 1
				end

				return string.format(suffixIndex == 1 and "$%.0f%s" or "$%.2f%s", scaledAmount, moneySuffixes[suffixIndex])
			end

			local function buildNameSet(selectedNames, nameToCategory)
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
			end

			local function rarityNumberFor(categoryName)
				local directory2 = tbl.Assets and tbl.Assets.Directory
				local flag6 = type(directory2) == "table" and directory2[tostring(categoryName)] or nil
				local rarity = type(flag6) == "table" and flag6.Rarity or nil
				local flag7 = type(rarity) == "table"

				if flag7 then
					flag7 = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				return flag7 or math.huge
			end

			local function computeIncome(itemData)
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
			end

			local function isNonEmptyTable(container)
				return type(container) == "table" and next(container) ~= nil
			end

			local function getSaveData()
				local save3 = tbl.Save
				if type(save3) ~= "table" or type(save3.Get) ~= "function" then
					return nil
				end
				local ok, result = pcall(save3.Get)
				return ok and type(result) == "table" and result or nil
			end

			local function collectPetSellMatches()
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
			end

			local function collectEggSellMatches()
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
			end

			local function sendSellSelection(petUids, eggUids)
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
			end

			local function dispatchSell(petUidList, eggUidList)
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
			end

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
			end)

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

			local function createValueThreshold(widgetName, widgetNote, parentToggle, valueCallback)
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
			end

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
			local function fuseRarityLabelFor(fuseTargetRarity)
				for _, fuseRarityLabel in ipairs(fuseRarityOptions) do
					if fuseRarityValueByName[fuseRarityLabel] == fuseTargetRarity then
						return fuseRarityLabel
					end
				end

				return fuseRarityOptions[#fuseRarityOptions]
			end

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

			local function callRemoteFunction(remoteName, remoteArg)
				local remoteInstance = networking:FindFirstChild(remoteName)
				if not remoteInstance or not remoteInstance:IsA("RemoteFunction") then
					return false, nil
				end

				if remoteArg == nil then
					return pcall(remoteInstance.InvokeServer, remoteInstance)
				end
				return pcall(remoteInstance.InvokeServer, remoteInstance, remoteArg)
			end

			local function getFuseSaveData()
				local save4 = tbl.Save
				if type(save4) ~= "table" or type(save4.Get) ~= "function" then
					return nil
				end
				local ok, result = pcall(save4.Get)
				return ok and type(result) == "table" and result or nil
			end

			local function getAssetEntry(assetCategory)
				local directory = tbl.Assets and tbl.Assets.Directory
				return type(directory) == "table" and directory[tostring(assetCategory)] or nil
			end

			local function getAssetRarity(rarityCategory)
				local assetEntry2 = getAssetEntry(rarityCategory)
				local rarity = type(assetEntry2) == "table" and assetEntry2.Rarity or nil
				local flag6 = type(rarity) == "table"

				if flag6 then
					flag6 = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				return flag6 or math.huge
			end

			local function getAssetDisplayName(displayCategory)
				local namedAssetEntry = getAssetEntry(displayCategory)
				return tostring(type(namedAssetEntry) == "table" and namedAssetEntry.DisplayName or displayCategory)
			end

			local function computeFuseIncome(fuseItem)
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
			end

			local function hasEntries(candidateTable)
				return type(candidateTable) == "table" and next(candidateTable) ~= nil
			end

			local function formatFuseMoney(fuseRawAmount)
				local fuseScaledAmount = tonumber(fuseRawAmount) or 0
				local fuseMoneySuffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local fuseSuffixIndex = 1

				while math.abs(fuseScaledAmount) >= 1000 and fuseSuffixIndex < #fuseMoneySuffixes do
					fuseScaledAmount /= 1000
					fuseSuffixIndex += 1
				end

				return string.format(fuseSuffixIndex == 1 and "$%.0f%s" or "$%.2f%s", fuseScaledAmount, fuseMoneySuffixes[fuseSuffixIndex])
			end

			local function fusePriceFor(fuseItems)
				local fuseKernel = tbl.FuseKernel
				if type(fuseKernel) ~= "table" or type(fuseKernel.PriceFor) ~= "function" then
					return nil
				end
				local ok, result = pcall(fuseKernel.PriceFor, fuseItems)
				return ok and tonumber(result) or nil
			end

			local function canFusePet(petUid, petItem, equippedSet)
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
			end

			local function planFuse(fuseSave)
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
			end

			local function runFuseStep(fuseRunGeneration)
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
			end

			local function describeFuseStatus(statusSave)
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
			end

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
			end)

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

		local function getFavoriteSaveData()
			local save = tbl.Save
			if type(save) ~= "table" or type(save.Get) ~= "function" then
				return nil
			end
			local ok, result = pcall(save.Get)
			return ok and type(result) == "table" and result or nil
		end

		local function getFavoriteAssetEntry(favCategory)
			local directory2 = tbl.Assets and tbl.Assets.Directory
			return type(directory2) == "table" and directory2[tostring(favCategory)] or nil
		end

		local function getFavoriteRarity(favRarityCategory)
			local favAssetEntry2 = getFavoriteAssetEntry(favRarityCategory)
			local rarity = type(favAssetEntry2) == "table" and favAssetEntry2.Rarity or nil
			local flag3 = type(rarity) == "table"

			if flag3 then
				flag3 = tonumber(rarity.RarityNumber or rarity.Rank)
			end

			return flag3 or 0
		end

		local function computeFavoriteIncome(favItem)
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
		end

		local function buildMutationSet(mutationItem)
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
		end

		local function matchesFavoriteRules(ruleItem)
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
		end

		local function isUidCoolingDown(cooldownUid)
			return (favoriteUidCooldowns[cooldownUid] or 0) > os.clock()
		end

		local function collectFavoriteTargets(favoriteSave)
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
		end

		local function collectEquippedTargets(equippedSave, favoriteMode, unfavoriteMode)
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
		end

		local function writeFavorites(favoriteUids, setFavorite)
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
		end

		local function dispatchFavoriteWrite(targetUids, favoriteValue)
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
		end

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
		end)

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

		local function applyFavoriteValue(favRawValue, favUnitLabel)
			if favRawValue ~= nil then
				favoriteCurrentValue = math.max(0, math.floor(tonumber(favRawValue) or favoriteCurrentValue))
			end

			if favUnitLabel ~= nil then
				str2 = tostring(favUnitLabel)
			end

			favoriteMinValue = favoriteCurrentValue * (favoriteValueUnitConfig[str2] or favoriteValueUnitConfig["M/s"]).Mult
			scheduler.Wake()
		end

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

	saeApi.MechBoot = function(mechSection)
		local ok, result = pcall(function()
			return require(ReplicatedStorage.Shared.Util.ScrambleBossHazards)
		end)

		local mech = {
			Handle = nil,
			Row = nil,
			Status = "Idle",
			Shown = nil,
			Busy = false,
			Generation = 0,
			Hazards = {},
			TravelSpeed = 250,
			Radius = 18,
			SwingGap = 0.12,
			Dodge = true,
			TryBall = true,
			Leave = true,
			BaitSpeed = 225,
			Interval = 1800,
			Run = nil,
			SwapTools = true,
			SwapIndex = 1,
			SwapSince = 0,
			MainHold = 0.3,
			SecondHold = 0.4,
			LastSwing = 0,
			DefeatedAt = nil,
			Links = {},
		}

		saeApi.Mech = mech

		local function isMechEnabled()
			return saeApi.Toggle(mech.Handle, false) == true
		end

		local function findScrambleArena()
			return workspace:FindFirstChild("ScrambleArena")
		end

		local function findScramblePortal()
			return workspace:FindFirstChild("ScrambleArenaPortal")
		end

		local function isInScrambleArena()
			return localPlayer:GetAttribute("InScrambleArena") == true
		end

		mech.StealFirst = function()
			local steal = saeApi.Steal
			local movement = saeApi.Movement
			if movement.PlaceWanted == true then
				return "Auto Place Egg goes first"
			end

			if movement.MutationWanted == true then
				return "Scrambled Mutation goes first"
			end
			local flag = saeApi.Toggle(autoStealToggle, false) == true and steal ~= nil
			local flag2

			if flag then
				flag2 = steal.Wanted == true or steal.Carrying == true or steal.Active == true
			else
				flag2 = flag
			end

			if flag2 then
				return "Auto Steal goes first"
			end
			return nil
		end

		pcall(function()
			local scheduleIntervalSeconds = require(ReplicatedStorage.Shared.Flags.ScrambleBossFlags).ScheduleIntervalSeconds
			local interval = type(scheduleIntervalSeconds) == "table" and tonumber(scheduleIntervalSeconds.Value) or nil

			if interval and interval > 0 then
				mech.Interval = interval
			end
		end)

		mech.Clock = function(clockSeconds)
			local n = math.max(0, math.floor(clockSeconds + 0.5))
			return string.format("%d:%02d", math.floor(n / 60), n % 60)
		end

		mech.Timer = function()
			local serverTimeNow = workspace:GetServerTimeNow()
			local scrambleArena = workspace:FindFirstChild("ScrambleArena")
			local n = scrambleArena and tonumber(scrambleArena:GetAttribute("SpawnsAt")) or 0

			if workspace:FindFirstChild("ScrambleArenaPortal") then
				if serverTimeNow < n then
					return "Mech portal is open  |  boss spawns in " .. mech.Clock(n - serverTimeNow)
				end
				return "Mech portal is open now"
			end

			local interval = mech.Interval
			return "Next Mech portal in " .. mech.Clock(math.ceil(serverTimeNow / interval) * interval - serverTimeNow)
		end

		local function findHitbox(hitboxModel)
			if not hitboxModel then
				return nil
			end
			local hitbox = hitboxModel:FindFirstChild("Hitbox", true)
			if hitbox and hitbox:IsA("BasePart") then
				return hitbox
			end

			for _, descendant in ipairs(hitboxModel:GetDescendants()) do
				if descendant:IsA("TouchTransmitter") and descendant.Parent and descendant.Parent:IsA("BasePart") then
					return descendant.Parent
				end
			end

			return nil
		end

		local function touchInterest(touchPart)
			local mechRootPart = saeApi.Root()
			if not mechRootPart or not touchPart or type(firetouchinterest) ~= "function" then
				return
			end

			pcall(function()
				firetouchinterest(mechRootPart, touchPart, 0)
				task.wait(0.05)
				firetouchinterest(mechRootPart, touchPart, 1)
			end)
		end

		local function isHazardous(hazardPosition, hazardTime)
			if not mech.Dodge or not ok or type(result) ~= "table" or type(result.Contains) ~= "function" then
				return false
			end

			for k, hazard in pairs(mech.Hazards) do
				local n = tonumber(hazard.At) or 0
				local warnDuration = tonumber(hazard.Warn) or 0
				if hazardTime > n + (tonumber(hazard.Duration) or 0.5) + 1.5 then
					mech.Hazards[k] = nil
					continue
				end

				if hazardTime >= n - warnDuration - 0.1 then
					local ok2, result2 = pcall(result.Contains, hazard, hazardPosition, hazardTime)
					if ok2 and result2 then
						return true
					end
				end
			end

			return false
		end

		local function findScramblerGear()
			local character = localPlayer.Character
			local backpack = localPlayer:FindFirstChildOfClass("Backpack")

			for _, gearContainer in ipairs({ character, backpack }) do
				if gearContainer then
					for _, child in ipairs(gearContainer:GetChildren()) do
						if child:IsA("Tool") and tostring(child:GetAttribute("ItemType")) == "Gear" then
							if string.find(string.lower(tostring(child:GetAttribute("GearName") or "")), "scrambler", 1, true) then
								return child
							end
						end
					end
				end
			end

			return nil
		end

		local function swingTool()
			local lastSwing = mech.LastSwing
			if os.clock() - lastSwing < mech.SwingGap then
				return
			end
			mech.LastSwing = os.clock()
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local flag = type(saeApi.FindBat) == "function" and saeApi.FindBat() or nil
			local swapTools = mech.SwapTools and findScramblerGear() or nil
			local flag2

			if flag and swapTools and flag ~= swapTools then
				local secondHold = mech.SwapIndex == 2 and mech.SecondHold or mech.MainHold
				local swapSince = mech.SwapSince

				if secondHold <= os.clock() - swapSince then
					mech.SwapIndex = mech.SwapIndex == 2 and 1 or 2
					mech.SwapSince = os.clock()
				end

				flag2 = mech.SwapIndex == 2 and swapTools or flag
			else
				flag2 = flag or swapTools
			end

			if not flag2 or not humanoid then
				return
			end

			if flag2.Parent ~= character then
				pcall(function()
					humanoid:EquipTool(flag2)
				end)
			end

			pcall(function()
				flag2:Activate()
			end)
		end

		local function moveTo(targetPosition, lookTarget)
			local character = localPlayer.Character
			local moveRootPart = saeApi.Root()
			if not character or not moveRootPart then
				return
			end

			if (moveRootPart.Position - targetPosition).Magnitude > 3 then
				pcall(function()
					character:PivotTo(CFrame.lookAt(targetPosition, Vector3.new(lookTarget.X, targetPosition.Y, lookTarget.Z)))
					moveRootPart.AssemblyLinearVelocity = Vector3.zero
				end)
			end
		end

		local function findMechHitbox(arenaModel)
			local mech2 = arenaModel:FindFirstChild("Mech")
			local hitbox = mech2 and mech2:FindFirstChild("Hitbox")
			if hitbox and hitbox:IsA("BasePart") then
				return hitbox.Position, mech2
			end

			for _, child in ipairs(arenaModel:GetChildren()) do
				if child:IsA("Model") and child.Name ~= "Ball" and child.Name ~= "LeaveTeleport" and child.Name ~= "Structure" then
					local hitbox2 = child:FindFirstChild("Hitbox")
					if hitbox2 and hitbox2:IsA("BasePart") then
						return hitbox2.Position, child
					end
				end
			end

			return nil, nil
		end

		local function handleBallPhase(ballArena, ballRoot)
			local ball = ballArena:FindFirstChild("Ball")
			if not ball then
				return false
			end
			local position = ball:GetBoundingBox().Position
			local n = (tonumber(ballArena:GetAttribute("FloorY")) or position.Y) + 3
			local coreStage = tonumber(ballArena:GetAttribute("CoreStage")) or 0

			if ballArena:GetAttribute("BallStunned") == true then
				mech.Run = nil
				local vector = Vector3.new(ballRoot.Position.X - position.X, 0, ballRoot.Position.Z - position.Z)
				local unit = vector.Magnitude > 1 and vector.Unit or Vector3.new(1, 0, 0)
				moveTo(Vector3.new(position.X, n, position.Z) + unit * 10, position)
				swingTool()
				mech.Status = string.format("Smashing the core  |  stage %d / 3  |  core %s", coreStage, tostring(ballArena:GetAttribute("CoreHealth") or "?"))
				return true
			end

			local str = tostring(ballArena:GetAttribute("BallTarget"))
			local attribute = ballArena:GetAttribute("BallCoil")

			if not mech.Run and str == tostring(localPlayer.UserId) and type(attribute) == "string" and attribute ~= "" then
				local coils = ballArena:FindFirstChild("Coils")
				coils = coils and coils:FindFirstChild(attribute)
				coils = coils and coils:GetAttribute("Home")

				if typeof(coils) == "Vector3" then
					local vector = Vector3.new(coils.X - position.X, 0, coils.Z - position.Z)

					if vector.Magnitude > 1 then
						local goalOffset = vector.Unit * 40
						mech.Run = { Goal = Vector3.new(coils.X, n, coils.Z) + goalOffset, Until = os.clock() + 8, Coil = attribute }
					end
				end
			end

			if mech.Run then
				local vector = Vector3.new(mech.Run.Goal.X - ballRoot.Position.X, 0, mech.Run.Goal.Z - ballRoot.Position.Z)
				local flag = vector.Magnitude < 4

				if not flag then
					local until_ = mech.Run.Until
					flag = os.clock() > until_
				end

				if flag then
					mech.Run = nil

					pcall(function()
						ballRoot.AssemblyLinearVelocity = Vector3.new(0, ballRoot.AssemblyLinearVelocity.Y, 0)
					end)
				else
					local baitVelocity = vector.Unit * mech.BaitSpeed

					pcall(function()
						ballRoot.AssemblyLinearVelocity = Vector3.new(baitVelocity.X, ballRoot.AssemblyLinearVelocity.Y, baitVelocity.Z)
					end)

					mech.Status = string.format("Baiting the ball into %s  |  stage %d / 3", mech.Run.Coil, coreStage)
				end

				return true
			end

			local vector = Vector3.new(ballRoot.Position.X - position.X, 0, ballRoot.Position.Z - position.Z)

			if vector.Magnitude > 18 or vector.Magnitude < 6 then
				local vector2 = vector.Magnitude < 1 and Vector3.new(1, 0, 0) or vector.Unit
				moveTo(Vector3.new(position.X, n, position.Z) + vector2 * 12, position)
			end

			mech.Status = string.format("Ball phase, waiting for it to lock on  |  stage %d / 3", coreStage)
			return true
		end

		local function handleHumanChase(chaseArena, chaseRoot)
			local scrambleHuman = chaseArena:FindFirstChild("ScrambleHuman")
			if not scrambleHuman then
				return false
			end
			local humanoidRootPart = scrambleHuman:FindFirstChild("HumanoidRootPart") or scrambleHuman.PrimaryPart or scrambleHuman:FindFirstChildWhichIsA("BasePart")
			local position = humanoidRootPart and humanoidRootPart.Position or scrambleHuman:GetPivot().Position
			humanoidRootPart = humanoidRootPart and humanoidRootPart.AssemblyLinearVelocity or Vector3.zero
			local n = position + Vector3.new(humanoidRootPart.X, 0, humanoidRootPart.Z) * 0.15
			local vector = Vector3.new(chaseRoot.Position.X - n.X, 0, chaseRoot.Position.Z - n.Z)
			local vector2 = vector.Magnitude > 1 and vector.Unit * 5 or Vector3.zero
			local chaseGoalPosition = Vector3.new(n.X, chaseRoot.Position.Y, n.Z) + vector2
			local character = localPlayer.Character

			pcall(function()
				character:PivotTo(CFrame.lookAt(chaseGoalPosition, Vector3.new(position.X, chaseGoalPosition.Y, position.Z)))
			end)

			swingTool()
			mech.Status = string.format("Chasing Dr Scramble  |  hits %s / %s", tostring(chaseArena:GetAttribute("HumanHits") or 0), tostring(chaseArena:GetAttribute("HumanNeeded") or 3))
			return true
		end

		local function fightBoss()
			local fightArena = findScrambleArena()
			local fightRoot = saeApi.Root()
			local character = localPlayer.Character
			character = character and character:FindFirstChildOfClass("Humanoid")
			if not fightArena or not fightRoot then
				return
			end
			local str = tostring(fightArena:GetAttribute("Phase"))
			local n = tonumber(fightArena:GetAttribute("Health")) or 0
			local bossMaxHealth = tonumber(fightArena:GetAttribute("MaxHealth")) or 0

			if tostring(fightArena:GetAttribute("GrabVictim")) == tostring(localPlayer.UserId) and character then
				character.Jump = true
				swingTool()
				mech.Status = "Grabbed, breaking free"
				return
			end

			if str == "Ball" and mech.TryBall and handleBallPhase(fightArena, fightRoot) then
				return
			end

			if str == "Human" and handleHumanChase(fightArena, fightRoot) then
				return
			end
			local bossPosition, flag = findMechHitbox(fightArena)

			if not bossPosition then
				local spawnCountdown = (tonumber(fightArena:GetAttribute("SpawnsAt")) or 0) - workspace:GetServerTimeNow()
				mech.Status = spawnCountdown > 0 and "In the arena  |  boss spawns in " .. mech.Clock(spawnCountdown) or string.format("Phase %s, waiting for the boss", str)
				return
			end

			local serverTimeNow = workspace:GetServerTimeNow()
			local arenaFloorY = (tonumber(fightArena:GetAttribute("FloorY")) or bossPosition.Y) + 3
			local bestMagnitude = nil
			local bestPosition = nil

			for i = 0, 15 do
				local circleAngle = i / 16 * 3.1415926535897931 * 2
				local radius = mech.Radius
				local z = bossPosition.Z
				local radius2 = mech.Radius
				local vector = Vector3.new(bossPosition.X + math.cos(circleAngle) * radius, arenaFloorY, z + math.sin(circleAngle) * radius2)
				local magnitude = (vector - fightRoot.Position).Magnitude

				if isHazardous(vector, serverTimeNow) or isHazardous(vector, serverTimeNow + 0.4) then
					magnitude += 10000
				end

				if not bestMagnitude or magnitude < bestMagnitude then
					bestMagnitude = magnitude
					bestPosition = vector
				end
			end

			if bestPosition then
				moveTo(bestPosition, bossPosition)
			end

			swingTool()
			flag = flag and flag:GetAttribute("Overheated") == true
			mech.Status = string.format("Fighting %s  |  boss %d / %d%s", str, math.floor(n + 0.5), math.floor(bossMaxHealth + 0.5), flag and "  |  OVERHEAT" or "")
		end

		local function leaveArena()
			local leaveArenaModel = findScrambleArena()
			local teleportPart = findHitbox(leaveArenaModel and leaveArenaModel:FindFirstChild("LeaveTeleport"))
			if not teleportPart then
				return
			end
			local character = localPlayer.Character

			pcall(function()
				character:PivotTo(CFrame.new(teleportPart.Position + Vector3.new(0, 3, 0)))
			end)

			task.wait(0.2)
			touchInterest(teleportPart)
		end

		local function travelToPortal(travelGeneration)
			local portalModel = findScramblePortal()
			local portalHitbox = findHitbox(portalModel)
			if not portalModel or not portalHitbox then
				return false
			end
			local flag = type(saeApi.StealHome) == "function" and saeApi.StealHome() or nil

			if flag and saeApi.InsideBase() then
				local flag2 = mech.Respawned == true
				local n = flag + Vector3.new(0, 3, 0)
				local travelSpeed = flag2 and math.min(mech.TravelSpeed, 300) or mech.TravelSpeed
				local now = os.clock()
				local exitTo = nil

				while true do
					if not (os.clock() - now < 20) then
						exitTo = 1
						break
					else
						if travelGeneration ~= mech.Generation or not isMechEnabled() or isInScrambleArena() or mech.StealFirst() then
							exitTo = 2
							break
						else
							local exitRootPart = saeApi.Root()

							if exitRootPart then
								local toSafeZone = n - exitRootPart.Position

								if toSafeZone.Magnitude <= 4 then
									exitTo = 1
									break
								else
									mech.Status = flag2 and "Respawned, going out through the safe zone" or "Leaving the base through the safe zone"
									local magnitude = toSafeZone.Magnitude
									local travelStep = math.min(travelSpeed * RunService.Heartbeat:Wait(), magnitude)

									pcall(function()
										local rotation = exitRootPart.CFrame.Rotation
										exitRootPart.CFrame = CFrame.new(exitRootPart.Position + toSafeZone.Unit * travelStep) * rotation
										exitRootPart.AssemblyLinearVelocity = Vector3.zero
									end)

									continue
								end
							end
						end

						break
					end
				end

				if exitTo ~= 1 then
					if exitTo == 2 then
						return false
					end
					return false
				end

				if flag2 then
					mech.Status = "Respawned, resting in the safe zone"
					local restElapsed = 0

					while restElapsed < 0.75 do
						local restRootPart = saeApi.Root()

						if restRootPart then
							pcall(function()
								restRootPart.AssemblyLinearVelocity = Vector3.zero
							end)
						end

						restElapsed += RunService.Heartbeat:Wait()
					end
				end
			end

			mech.Respawned = false
			local position = portalHitbox.Position
			local now = os.clock()
			local exitTo2 = nil
			local travelRootPart

			while true do
				if not (os.clock() - now < 60) then
					exitTo2 = 1
					break
				else
					if travelGeneration ~= mech.Generation or not isMechEnabled() or isInScrambleArena() or mech.StealFirst() then
						exitTo2 = 1
						break
					else
						travelRootPart = saeApi.Root()

						if not travelRootPart then
							exitTo2 = 2
							break
						else
							local vector = Vector3.new(position.X - travelRootPart.Position.X, 0, position.Z - travelRootPart.Position.Z)

							if not (vector.Magnitude <= 14) then
								local n = vector.Unit * math.min(mech.TravelSpeed, vector.Magnitude / 0.05)
								mech.Status = string.format("Going to the Mech portal, %d studs", math.floor(vector.Magnitude + 0.5))

								pcall(function()
									travelRootPart.AssemblyLinearVelocity = Vector3.new(n.X, travelRootPart.AssemblyLinearVelocity.Y, n.Z)
								end)

								RunService.Heartbeat:Wait()
								continue
							end
						end
					end

					break
				end
			end

			if exitTo2 ~= 1 then
				if exitTo2 == 2 then
					return false
				end

				pcall(function()
					travelRootPart.AssemblyLinearVelocity = Vector3.zero
				end)

				touchInterest(portalHitbox)
				task.wait(0.4)

				if not isInScrambleArena() then
					pcall(function()
						local rfScrambleBossEnterArena = networking:FindFirstChild("RF/ScrambleBoss/EnterArena")

						if rfScrambleBossEnterArena then
							rfScrambleBossEnterArena:InvokeServer()
						end
					end)
				end
			end

			local now2 = os.clock()

			while not isInScrambleArena() and os.clock() - now2 < 5 do
				task.wait(0.1)
			end

			return isInScrambleArena()
		end

		local function runMechBoss()
			mech.Busy = true
			mech.Generation = mech.Generation + 1
			local generation = mech.Generation
			saeApi.Shield("mech", true)

			pcall(function()
				if saeApi.Treadmill and saeApi.Treadmill.Riding or type(saeApi.OnBelt) == "function" and saeApi.OnBelt() then
					saeApi.ExitBelt()
				end
			end)

			if not isInScrambleArena() and not mech.StealFirst() then
				pcall(travelToPortal, generation)
			end

			while generation == mech.Generation and isMechEnabled() and isInScrambleArena() and not mech.StealFirst() do
				local str = findScrambleArena()
				str = str and tostring(str:GetAttribute("Phase")) or ""

				if str == "Defeated" or str == "Final" or str == "Ended" or str == "Won" then
					mech.Status = "Dr Scramble defeated, going back home"
					mech.DefeatedAt = mech.DefeatedAt or os.clock()
					local leave = mech.Leave

					if leave then
						local defeatedAt = mech.DefeatedAt
						leave = os.clock() - defeatedAt > 15
					end

					if leave then
						pcall(leaveArena)
						task.wait(2)
					else
						task.wait(0.3)
					end
				else
					pcall(fightBoss)
					RunService.Heartbeat:Wait()
				end
			end

			if isInScrambleArena() and mech.StealFirst() then
				mech.Status = tostring(mech.StealFirst()) .. ", leaving the arena"
				pcall(leaveArena)
				local n = 0

				while isInScrambleArena() and n < 5 do
					n += task.wait(0.2)
				end
			end

			mech.DefeatedAt = nil
			mech.Run = nil
			saeApi.Shield("mech", false)
			saeApi.ReleaseMovement("mech")
			mech.Busy = false
			scheduler.Wake()
		end

		pcall(function()
			local reScrambleBossHazard = networking:FindFirstChild("RE/ScrambleBoss/Hazard")

			if reScrambleBossHazard and reScrambleBossHazard:IsA("RemoteEvent") then
				table.insert(mech.Links, reScrambleBossHazard.OnClientEvent:Connect(function(hazardData)
					if type(hazardData) == "table" then
						mech.Hazards[hazardData.Id or #mech.Hazards + 1] = hazardData
					end
				end))
			end
		end)

		table.insert(mech.Links, localPlayer.CharacterAdded:Connect(function()
			mech.Respawned = true
		end))

		mech.Row = mechSection:CreateText({ Name = "Mech Status", Text = "Idle" })

		mech.Handle = mechSection:CreateToggle({
			Name = "Auto Mech Boss",
			Default = false,
			Callback = function()
				if not isMechEnabled() then
					mech.Generation = mech.Generation + 1
				end

				scheduler.Wake()
			end,
		})

		for _, sliderConfig in ipairs({
			{ "Mech Tween Speed", 100, 1000, 250, 10, "studs/s", "TravelSpeed" },
			{ "Main Weapon Hold", 0, 1.5, 0.3, 0.01, "s", "MainHold" },
			{ "Scrambler Hold", 0, 1.5, 0.4, 0.01, "s", "SecondHold" },
		}) do
			mechSection:CreateSlider({
				Name = sliderConfig[1],
				Min = sliderConfig[2],
				Max = sliderConfig[3],
				Default = sliderConfig[4],
				Increment = sliderConfig[5],
				Unit = sliderConfig[6],
				SubOf = mech.Handle,
				Callback = function(sliderValue)
					mech[sliderConfig[7]] = math.clamp(tonumber(sliderValue) or sliderConfig[4], sliderConfig[2], sliderConfig[3])
				end,
			})
		end

		for _, toggleConfig in ipairs({
			{ "Swap Two Weapons", "SwapTools" },
			{ "Dodge Attacks", "Dodge" },
			{ "Ball And Core Phase", "TryBall" },
			{ "Leave After Fight", "Leave" },
		}) do
			mechSection:CreateToggle({
				Name = toggleConfig[1],
				Default = true,
				SubOf = mech.Handle,
				Callback = function(toggleState)
					mech[toggleConfig[2]] = toggleState ~= false
				end,
			})
		end

		scheduler.Add(function()
			local row = mech.Row

			if not isMechEnabled() then
				mech.Status = "Off  |  " .. mech.Timer()
			elseif not mech.Busy then
				if isInScrambleArena() then
					mech.Status = "In the arena"
				else
					mech.Status = mech.Timer()
				end
			end

			if row and mech.Shown ~= mech.Status and type(row.Set) == "function" then
				mech.Shown = mech.Status
				pcall(row.Set, row, mech.Status)
			end

			local invisibilityHandle = saeApi.InvisibilityHandle
			local flag = invisibilityHandle ~= nil and saeApi.Toggle(invisibilityHandle, false)

			if isMechEnabled() and (mech.Busy or isInScrambleArena() or findScramblePortal()) then
				mech.InvisResumeAt = nil

				if not saeApi.InvisMech then
					saeApi.InvisMech = true

					if flag then
						saeApi.Notify("Invisibility", "Invisibility is paused for the Mech boss and comes back after it.")
					end
				end
			elseif saeApi.InvisMech and not mech.Busy then
				mech.InvisResumeAt = mech.InvisResumeAt or os.clock() + 5

				if mech.InvisResumeAt <= os.clock() then
					mech.InvisResumeAt = nil
					saeApi.InvisMech = false

					if flag then
						saeApi.Notify("Invisibility", "The Mech boss is over, Invisibility is back on.")
					end
				end
			end

			if not isMechEnabled() or mech.Busy then
				return true
			end

			if isInScrambleArena() or findScramblePortal() then
				local stealFirstReason = mech.StealFirst()
				if stealFirstReason then
					mech.Status = stealFirstReason .. "  |  " .. mech.Timer()
					return true
				end
				local character = localPlayer.Character
				if character and character:GetAttribute("InvisApplied") == true then
					mech.Status = "Leaving Invisibility for the boss"
					return true
				end

				if not saeApi.ClaimMovement("mech") then
					mech.Status = "Waiting for " .. tostring(saeApi.Movement.Owner or "movement")
					return true
				end
				task.spawn(runMechBoss)
				return true
			end

			return true
		end)

		addCleanup(function()
			saeApi.InvisMech = false
			mech.Generation = mech.Generation + 1

			for _, link in ipairs(mech.Links) do
				pcall(function()
					link:Disconnect()
				end)
			end

			pcall(saeApi.Shield, "mech", false)
			pcall(saeApi.ReleaseMovement, "mech")
		end)
	end

	saeApi.MechBoot(scrambleLabSection)

	do
		local n = 5
		local stateCacheInterval = 5
		local autoTradeInToggle = nil
		local autoRerollToggle = nil
		local flag = false
		local tradeGeneration = 0
		local nextTradeAt = 0
		local stateCachedAt = 0
		local cachedLabState = nil
		local stateFetchedAt = 0
		local str = ""
		local flag2 = false

		local function invokeRemote(remotePath, payload)
			local remote = networking:FindFirstChild(remotePath)
			if not remote or not remote:IsA("RemoteFunction") then
				return false, nil, nil
			end

			if payload == nil then
				return pcall(remote.InvokeServer, remote)
			end
			return pcall(remote.InvokeServer, remote, payload)
		end

		local function getSaveData()
			local save2 = tbl.Save
			if type(save2) ~= "table" or type(save2.Get) ~= "function" then
				return nil
			end
			local ok, result = pcall(save2.Get)
			return ok and type(result) == "table" and result or nil
		end

		local function assetDisplayName(assetId)
			local directory = tbl.Assets and tbl.Assets.Directory
			local flag3 = type(directory) == "table" and directory[tostring(assetId)] or nil
			return tostring(type(flag3) == "table" and flag3.DisplayName or assetId)
		end

		local function fetchLabState(forceRefresh)
			if not forceRefresh and type(cachedLabState) == "table" and os.clock() < stateCachedAt then
				return cachedLabState
			end
			stateCachedAt = os.clock() + stateCacheInterval
			local AskState, stateResult = invokeRemote("RF/ScrambleTradeIn/AskState")

			if AskState and type(stateResult) == "table" then
				cachedLabState = stateResult
				stateFetchedAt = os.clock()
			end

			return cachedLabState
		end

		local function computeRecipe(labState, saveData)
			local requirements = type(labState) == "table" and labState.Requirements or nil
			if type(requirements) ~= "table" or #requirements == 0 then
				return nil, "No active recipe"
			end
			local equippedSet = {}

			if type(saveData.EquippedAssets) == "table" then
				for _, equippedAsset in pairs(saveData.EquippedAssets) do
					equippedSet[equippedAsset] = true
				end
			end

			local categoryCandidates = {}

			for _, requirement in ipairs(requirements) do
				categoryCandidates[tostring(requirement)] = {}
			end

			local pairs = pairs
			local inventory = saveData.Inventory or {}

			for k, inventoryItem in pairs(inventory) do
				local flag3 = type(inventoryItem) == "table" and categoryCandidates[tostring(inventoryItem.Category)] or nil

				if flag3 and inventoryItem.InFuse ~= true and inventoryItem.IsFavorite ~= true and not equippedSet[k] then
					local flag4 = type(inventoryItem.Mutations) == "table" and next(inventoryItem.Mutations) ~= nil
					table.insert(flag3, { Uid = k, Scale = tonumber(inventoryItem.Scale) or 0, Mutated = flag4 })
				end
			end

			for _, candidateList in pairs(categoryCandidates) do
				table.sort(candidateList, function(itemA, itemB)
					if itemA.Mutated ~= itemB.Mutated then
						return itemB.Mutated
					end
					return itemA.Scale < itemB.Scale
				end)
			end

			local chosenUids = {}
			local usedUids = {}

			for _, requirement in ipairs(requirements) do
				local requirementCandidates = categoryCandidates[tostring(requirement)]
				local ipairs = ipairs
				requirementCandidates = requirementCandidates or {}
				local chosenCandidate = nil

				for _, candidate in ipairs(requirementCandidates) do
					if not usedUids[candidate.Uid] then
						chosenCandidate = candidate
						break
					else
						chosenCandidate = nil
					end
				end

				if not chosenCandidate then
					return nil, "Missing " .. assetDisplayName(requirement)
				end
				usedUids[chosenCandidate.Uid] = true
				table.insert(chosenUids, chosenCandidate.Uid)
			end

			return chosenUids
		end

		local function buildLabStatusText()
			local labStateSnapshot = cachedLabState
			if type(labStateSnapshot) ~= "table" then
				return "Lab status unknown"
			end

			if labStateSnapshot.Unlocked ~= true then
				return "Lab is locked on this account"
			end
			local requirementNames = {}
			local ipairs = ipairs
			local requirements = labStateSnapshot.Requirements or {}

			for _, requirement in ipairs(requirements) do
				table.insert(requirementNames, assetDisplayName(requirement))
			end

			local secondsUntilRotation = (tonumber(labStateSnapshot.SecondsUntilRotation) or 0) - (os.clock() - stateFetchedAt)

			if secondsUntilRotation < 0 then
				secondsUntilRotation = 0
			end

			local str2 = string.format("%s  -  needs %s  -  pity %s/%s  -  free rerolls %s  -  rotates in %d:%02d", tostring(labStateSnapshot.BannerDisplayName or labStateSnapshot.BannerId or "Lab"), #requirementNames > 0 and table.concat(requirementNames, ", ") or "unknown", tostring(labStateSnapshot.PityCount or 0), tostring(labStateSnapshot.PityThreshold or 0), tostring(labStateSnapshot.FreeRefreshesRemaining or 0), math.floor(secondsUntilRotation / 60), math.floor(secondsUntilRotation % 60))

			if str ~= "" then
				str2 ..= "  -  " .. str
			end

			return str2
		end

		local function runTradeIn(generation)
			local currentLabState = fetchLabState(true)
			if type(currentLabState) ~= "table" or currentLabState.Unlocked ~= true then
				return
			end

			if currentLabState.PendingReward ~= nil and currentLabState.PendingReward ~= false then
				local AskFinishaide, claimResult = invokeRemote("RF/ScrambleTradeIn/AskFinishaide")
				str = AskFinishaide and claimResult ~= false and "Reward claimed" or "Reward claim failed"
				stateCachedAt = 0
				return
			end

			local inventorySave = getSaveData()
			if not inventorySave then
				return
			end
			local chosenRecipeUids, recipeError = computeRecipe(currentLabState, inventorySave)

			if not chosenRecipeUids then
				str = recipeError or "Recipe not ready"
				local flag3 = generation == tradeGeneration and saeApi.Toggle(autoRerollToggle, false)

				if flag3 then
					flag3 = (tonumber(currentLabState.FreeRefreshesRemaining) or 0) > 0
				end

				if flag3 then
					local AskRefresh, refreshOk, refreshError = invokeRemote("RF/ScrambleTradeIn/AskRefresh")

					if AskRefresh and refreshOk ~= false then
						str = "Recipe rerolled"
					else
						str = tostring(refreshError or "Reroll rejected")
					end

					stateCachedAt = 0
				end

				return
			end

			if not saeApi.Toggle(autoTradeInToggle, false) then
				str = "Ready to trade in"
				return
			end

			if generation ~= tradeGeneration then
				return
			end
			local AskTradeIn, tradeOk, tradeError = invokeRemote("RF/ScrambleTradeIn/AskTradeIn", chosenRecipeUids)

			if AskTradeIn and tradeOk ~= false then
				str = "Trade-in sent"
			else
				str = tostring(tradeError or "Trade rejected")
			end

			stateCachedAt = 0
		end

		local labStatusParagraph = scrambleLabSection:CreateText({ Name = "Lab Status", Text = "Loading Lab data..." })

		autoTradeInToggle = scrambleLabSection:CreateToggle({
			Name = "Auto Lab Trade-In",
			Default = false,
			Callback = function()
				tradeGeneration += 1
				str = ""
				nextTradeAt = 0
				stateCachedAt = 0
				scheduler.Wake()
			end,
		})

		autoRerollToggle = scrambleLabSection:CreateToggle({
			Name = "Auto Reroll Lab Recipe",
			Default = false,
			Callback = function()
				tradeGeneration += 1
				str = ""
				nextTradeAt = 0
				stateCachedAt = 0
				scheduler.Wake()
			end,
		})

		for _, riftOption in ipairs({
			{ Key = "Place", Name = "Place Lab Recipe Eggs" },
			{ Key = "Hatch", Name = "Hatch Lab Recipe Eggs" },
		}) do
			local key = riftOption.Key

			saeApi.Rift.Handles[key] = scrambleLabSection:CreateToggle({
				Name = riftOption.Name,
				Default = false,
				Callback = function()
					saeApi.Rift.Next = 0
					local restartFn = saeApi.Rift.Restart[key]

					if type(restartFn) == "function" then
						restartFn()
					end

					scheduler.Wake()
				end,
			})
		end

		scheduler.Add(function()
			local tradeInEnabled = saeApi.Toggle(autoTradeInToggle, false)
			local rerollEnabled = saeApi.Toggle(autoRerollToggle, false)
			local stateRefreshInterval = (tradeInEnabled or rerollEnabled) and 5 or 30

			if not flag2 and (cachedLabState == nil or stateCachedAt == 0 or os.clock() - stateFetchedAt >= stateRefreshInterval) then
				flag2 = true

				task.spawn(function()
					pcall(fetchLabState, true)
					flag2 = false
				end)
			end

			if labStatusParagraph and type(labStatusParagraph.Set) == "function" then
				pcall(labStatusParagraph.Set, labStatusParagraph, buildLabStatusText())
			end

			local flag3 = flag

			if not flag then
				flag3 = not (tradeInEnabled or rerollEnabled)
			end

			if flag3 or os.clock() < nextTradeAt then
				return false
			end
			flag = true
			nextTradeAt = os.clock() + n
			local capturedTradeGeneration = tradeGeneration

			task.spawn(function()
				pcall(runTradeIn, capturedTradeGeneration)
				flag = false
				scheduler.Wake()
			end)

			return false
		end)
	end

	local n = 6
	local huntCooldownInterval = 1.5
	local tweenSpeed = 400
	local lostPartNames, shopItems, droneRecords, dropRecords, samplesReserve, snapshot, snapshotAt, flag, huntGeneration, huntCooldownUntil
	local str, str2, scramblerToolState, droneApproachOffset, flag2, hotbarState, eventLatch, flag3, objectiveCooldownUntil, huntStatusParagraph
	local requestRemote, getSnapshot, getState, isEventRunning, getWindowStatus, hasLostPart, countLostParts, buildScrambleStatus, getRootPart, flyTo
	local firePrompt, findSecretPrompt, resolvePosition, isInSecretZone, isOutsideBase, leaveBaseSafely, navigateTo, returnToBase, discoverExperiment, collectLostParts
	local openVault, findScramblerTool, countShopPurchases, buyShopItems

	do
		local vector = Vector3.new(2120, -120, -355)
		lostPartNames = { "LostPart1", "LostPart2" }

		shopItems = {
			{ Label = "Experiment #001", Id = "LimitedTimeExperimentPet" },
			{ Label = "Nibbles #013", Id = "Nibbles013" },
			{ Label = "Scrambled Mutation", Id = "MutationConsumable" },
			{ Label = "2x Cash Booster", Id = "CashBooster" },
			{ Label = "1.25x Speed", Id = "SpeedBoost" },
			{ Label = "2x Treadmill Booster", Id = "TreadmillBooster" },
		}

		local shopLabels = {}

		for _, shopItem in ipairs(shopItems) do
			shopLabels[#shopLabels + 1] = shopItem.Label
		end

		droneRecords = {}
		dropRecords = {}
		samplesReserve = 0
		local priorityShopLabels = { ["Experiment #001"] = true, ["Nibbles #013"] = true, ["Scrambled Mutation"] = true }
		snapshot = nil
		snapshotAt = -math.huge
		flag = false
		huntGeneration = 0
		huntCooldownUntil = 0
		str = ""
		str2 = ""
		scramblerToolState = { Tool = nil, EquipAt = 0 }
		droneApproachOffset = 16
		flag2 = false
		hotbarState = { Index = 1, Since = 0, Tool = nil }
		eventLatch = { Latch = false, Ended = false }
		flag3 = false
		objectiveCooldownUntil = 0
		huntStatusParagraph = nil

		local function findScrambleRequest()
			local packages = ReplicatedStorage:FindFirstChild("Packages")
			packages = packages and packages:FindFirstChild("Networking")
			packages = packages and packages:FindFirstChild("RF/Scramble/Request")
			if packages and packages:IsA("RemoteFunction") then
				return packages
			end
			return nil
		end

		requestRemote = function(action, ...)
			local requestRemoteFn = findScrambleRequest()
			if not requestRemoteFn then
				return nil
			end
			local packedArgs = table.pack(...)

			local ok, result = pcall(function()
				return requestRemoteFn:InvokeServer(action, table.unpack(packedArgs, 1, packedArgs.n))
			end)

			if not ok or type(result) ~= "table" then
				return nil
			end

			if type(result.Snapshot) == "table" then
				snapshot = result.Snapshot
				snapshotAt = os.clock()
			elseif action == "Snapshot" and type(result.State) == "table" then
				snapshot = result
				snapshotAt = os.clock()
			end

			return result
		end

		getSnapshot = function(force)
			if force or snapshot == nil or os.clock() - snapshotAt >= n then
				requestRemote("Snapshot")
			end

			return snapshot
		end

		getState = function()
			local snap = snapshot
			return type(snap) == "table" and type(snap.State) == "table" and snap.State or nil
		end

		isEventRunning = function()
			local snapState = snapshot
			if type(snapState) ~= "table" or snapState.Enabled == false or type(snapState.State) ~= "table" then
				return false
			end
			local num = tonumber(snapState.EventEndsAt)
			return num == nil or workspace:GetServerTimeNow() < num
		end

		getWindowStatus = function()
			local snapWindow = snapshot
			local window = type(snapWindow) == "table" and snapWindow.Window or nil
			if type(window) ~= "table" then
				return false, nil
			end
			local serverTimeNow = workspace:GetServerTimeNow()
			local num = tonumber(window.StartsAt)
			local num2 = tonumber(window.EndsAt)
			local flag4 = window.Active == true
			local flag5

			if flag4 then
				flag5 = flag4
			else
				flag5 = num and num2 and serverTimeNow >= num and serverTimeNow < num2
			end

			if flag5 then
				return true, num2 and math.max(0, num2 - serverTimeNow) or nil
			end
			local num3 = tonumber(window.NextAt)
			return false, num3 and math.max(0, num3 - serverTimeNow) or nil
		end

		hasLostPart = function(eventState, partName)
			local lostParts = type(eventState) == "table" and eventState.LostParts or nil
			if type(lostParts) ~= "table" then
				return false
			end

			if lostParts[partName] then
				return true
			end

			for _, lostPart in pairs(lostParts) do
				if lostPart == partName then
					return true
				end
			end

			return false
		end

		countLostParts = function(countState)
			local lostPartCount = 0

			for _, lostPartName in ipairs(lostPartNames) do
				if hasLostPart(countState, lostPartName) then
					lostPartCount += 1
				end
			end

			return lostPartCount
		end

		local function formatDuration(seconds)
			local totalSeconds = math.max(0, math.floor(tonumber(seconds) or 0))
			if totalSeconds >= 3600 then
				return string.format("%dh %dm", totalSeconds // 3600, totalSeconds % 3600 // 60)
			end
			return string.format("%dm %ds", totalSeconds // 60, totalSeconds % 60)
		end

		buildScrambleStatus = function()
			local stateData = getState()
			if not stateData then
				return "Dr Scramble event is not running"
			end

			if not isEventRunning() then
				return "Dr Scramble event has ended"
			end
			local isWindowActive, windowRemaining = getWindowStatus()
			local str3

			if isWindowActive then
				str3 = "Outbreak live " .. formatDuration(windowRemaining or 0)
			else
				str3 = isWindowActive
			end

			str3 = str3 or (windowRemaining and "Outbreak in " .. formatDuration(windowRemaining) or "Outbreak soon")
			local str4 = stateData.Completed == true and "Vault claimed"

			if not str4 then
				str4 = string.format("Lost %d/2  Drone %d/3", countLostParts(stateData), math.min(3, tonumber(stateData.DroneParts) or 0))
			end

			if isWindowActive then
				local liveDroneCount = 0

				for _, liveDrone in pairs(droneRecords) do
					if (tonumber(liveDrone.Health) or 0) > 0 then
						liveDroneCount += 1
					end
				end

				str3 ..= string.format("  %d drones", liveDroneCount)
			end

			local str5 = string.format("Samples %d  -  %s  -  %s", tonumber(stateData.Samples) or 0, str4, str3)

			if str2 ~= "" and saeApi.Toggle(nil, false) then
				str5 ..= "  -  " .. str2
			end

			if str ~= "" then
				str5 ..= "  -  " .. str
			end

			return str5
		end

		getRootPart = function()
			return saeApi.Root()
		end

		flyTo = function(targetPosition, isCancelled, toleranceRadius, speed)
			local moveSpeed = speed or 400
			local root = getRootPart()
			if not root then
				return false
			end
			toleranceRadius = toleranceRadius or 1
			if (root.Position - targetPosition).Magnitude <= toleranceRadius then
				return true
			end
			saeApi.Shield("scramble", true)
			local settleDeadline = os.clock() + 6

			while not saeApi.Swapped() and os.clock() < settleDeadline and not isCancelled() do
				str = "Waiting for the character to settle"
				RunService.Heartbeat:Wait()
			end

			local driveRoot = getRootPart() or root
			local character = localPlayer.Character
			saeApi.Driving = saeApi.Driving + 1
			local position = driveRoot.Position
			local flag4 = nil
			local driveTimeout = (targetPosition - position).Magnitude / moveSpeed + 3
			local driveElapsed = 0

			local connection = RunService.Heartbeat:Connect(function(deltaTime)
				if flag4 ~= nil or saeApi.AntiGuard.Busy then
					return
				end
				driveElapsed += deltaTime
				local driveRootPart = getRootPart()
				if not driveRootPart or isCancelled() or driveElapsed > driveTimeout or localPlayer.Character ~= character then
					flag4 = false
					return
				end

				if (driveRootPart.Position - position).Magnitude > 8 then
					position = driveRootPart.Position
				end

				local toTarget = targetPosition - position
				local driveStep = moveSpeed * deltaTime
				local flag5 = toTarget.Magnitude <= math.max(driveStep, toleranceRadius)
				position = flag5 and targetPosition or position + toTarget.Unit * driveStep
				local vector2 = Vector3.new(toTarget.X, 0, toTarget.Z)
				local cframe = vector2.Magnitude > 0.05 and CFrame.lookAt(Vector3.zero, vector2.Unit) or driveRootPart.CFrame.Rotation

				pcall(function()
					driveRootPart.CFrame = CFrame.new(position) * cframe
					driveRootPart.AssemblyLinearVelocity = Vector3.zero
					driveRootPart.AssemblyAngularVelocity = Vector3.zero
				end)

				if flag5 then
					flag4 = true
				end
			end)

			while flag4 == nil do
				RunService.Heartbeat:Wait()
			end

			connection:Disconnect()
			saeApi.Driving = math.max(0, saeApi.Driving - 1)
			saeApi.Shield("scramble", false)
			return flag4
		end

		firePrompt = function(prompt)
			if typeof(prompt) ~= "Instance" or not prompt:IsA("ProximityPrompt") then
				return false
			end

			local ok = pcall(function()
				prompt:InputHoldBegin()
				local holdDuration = tonumber(type(saeApi.PromptHold) == "function" and saeApi.PromptHold(prompt) or prompt.HoldDuration) or 0

				if holdDuration > 0 then
					task.wait(holdDuration + 0.2)
				end

				prompt:InputHoldEnd()
			end)

			if not ok and type(fireproximityprompt) == "function" then
				ok = pcall(fireproximityprompt, prompt)
			end

			return ok
		end

		local function findCave()
			local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
			local secretZones = world and world:FindFirstChild("SecretZones")
			return secretZones and secretZones:FindFirstChild("Cave") or nil
		end

		findSecretPrompt = function(zoneName)
			local cave = findCave()
			local teleporter = cave and cave:FindFirstChild("Teleporter")
			teleporter = teleporter and teleporter:FindFirstChild(zoneName)
			teleporter = teleporter and teleporter:FindFirstChild("SecretZonePrompt", true)
			return teleporter and teleporter:IsA("ProximityPrompt") and teleporter or nil
		end

		resolvePosition = function(inst, fallback)
			inst = inst and inst.Parent
			if inst and inst:IsA("Attachment") then
				return inst.WorldPosition
			end

			if inst and inst:IsA("BasePart") then
				return inst.Position
			end
			return fallback
		end

		isInSecretZone = function()
			local secretZoneRoot = getRootPart()
			if not secretZoneRoot then
				return false
			end
			local position = secretZoneRoot.Position
			local vector2 = Vector3.new(position.X - vector.X, 0, position.Z - vector.Z)
			return position.Y < -60 and vector2.Magnitude < 160
		end

		local function getSeparationX()
			local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
			world = world and world:FindFirstChild("Areas")
			world = world and world:FindFirstChild("SeparationLine")
			return world and world:IsA("BasePart") and world.Position.X or 552
		end

		isOutsideBase = function(checkPosition)
			if not checkPosition then
				checkPosition = getRootPart()
				checkPosition = checkPosition and checkPosition.Position
			end

			return checkPosition ~= nil and checkPosition.X < getSeparationX()
		end

		local connection = localPlayer.CharacterAdded:Connect(function()
			saeApi.ScrambleRespawned = true
			scramblerToolState.Tool = nil
			scramblerToolState.EquipAt = 0
		end)

		addCleanup(function()
			pcall(function()
				connection:Disconnect()
			end)
		end)

		leaveBaseSafely = function(cancelFn, targetPos)
			if not isOutsideBase() then
				saeApi.ScrambleRespawned = false
				return true
			end

			if targetPos and isOutsideBase(targetPos) then
				return true
			end

			local function restInSafeZone()
				str = "Respawned, resting in the safe zone"
				local restUntil = os.clock() + 0.75

				while os.clock() < restUntil do
					if cancelFn() then
						return false
					end
					task.wait(0.1)
				end

				saeApi.ScrambleRespawned = false
				return true
			end

			local flag4 = type(saeApi.StealHome) == "function" and saeApi.StealHome() or nil
			if not flag4 then
				saeApi.ScrambleRespawned = false
				return true
			end
			local flag5 = saeApi.ScrambleRespawned == true

			if saeApi.DistanceTo(flag4) <= 12 then
				if flag5 then
					return (restInSafeZone())
				end
				return true
			end

			str = flag5 and "Respawned, easing out through the safe zone" or "Leaving the base through the safe zone"
			local flyFn = flyTo
			local flyResult = flyFn(flag4 + Vector3.new(0, 3, 0), cancelFn, 3, flag5 and math.min(400, 300) or nil)
			if flyResult and flag5 then
				return (restInSafeZone())
			end
			return flyResult
		end

		local function flyToTarget(target, cancelCheck, flyTolerance)
			local flyRoot = getRootPart()
			if not flyRoot then
				return false
			end
			saeApi.Shield("scramblefly", true)
			local position = flyRoot.Position
			local flag4 = true

			if Vector3.new(target.X - position.X, 0, target.Z - position.Z).Magnitude > 250 then
				local flyHeight = math.max(position.Y, target.Y, 98)
				flag4 = flyTo(Vector3.new(position.X, flyHeight, position.Z), cancelCheck, 2) and flyTo(Vector3.new(target.X, flyHeight, target.Z), cancelCheck, 2)
			end

			flag4 = flag4 and flyTo(target, cancelCheck, math.min(flyTolerance, 2))
			saeApi.Shield("scramblefly", false)
			return flag4
		end

		local function getSafeZoneTarget()
			local flag4 = type(saeApi.StealHome) == "function" and saeApi.StealHome() or nil
			return flag4 and flag4 + Vector3.new(0, 3, 0) or nil
		end

		navigateTo = function(navTarget, navCancelled, navTolerance)
			local navToleranceDefault = navTolerance or 6
			if saeApi.DistanceTo(navTarget) <= navToleranceDefault then
				return true
			end
			local currentlyOutside = isOutsideBase()
			local targetOutside = isOutsideBase(navTarget)

			if currentlyOutside and not targetOutside then
				if not leaveBaseSafely(navCancelled, navTarget) then
					return false
				end
			elseif targetOutside and not currentlyOutside then
				local safeZoneTarget = getSafeZoneTarget()

				if safeZoneTarget and (safeZoneTarget - navTarget).Magnitude > 12 and saeApi.DistanceTo(safeZoneTarget) > 12 then
					str = "Coming back through the safe zone"
					if not flyToTarget(safeZoneTarget, navCancelled, 3) then
						return false
					end
				end
			end

			return flyToTarget(navTarget, navCancelled, navToleranceDefault)
		end

		returnToBase = function(returnCancelled)
			if isOutsideBase() or returnCancelled() or saeApi.IsNight() or saeApi.WallSealed() then
				return
			end
			local returnTarget = getSafeZoneTarget()

			if returnTarget then
				str = "Coming back through the safe zone"
				navigateTo(returnTarget, returnCancelled, 4)
			end
		end

		local function enterSecretCave(caveCancelled)
			if isInSecretZone() then
				return true
			end
			local Entry = findSecretPrompt("Entry")
			local entryPosition = resolvePosition(Entry, Vector3.new(2125.7, 73.1, -295.4))
			str = "Flying to the Secret Cave"
			if not navigateTo(entryPosition, caveCancelled, 6) then
				return false
			end

			for i = 1, 4 do
				if caveCancelled() then
					return false
				end
				str = "Entering the Secret Cave"
				firePrompt(Entry or findSecretPrompt("Entry"))
				local caveWaitUntil = os.clock() + 1.5

				while os.clock() < caveWaitUntil and not isInSecretZone() do
					RunService.Heartbeat:Wait()
				end

				if isInSecretZone() then
					return true
				end
			end

			str = "Cave door missed, flying in"
			local quest = type(snapshot) == "table" and snapshot.Quest or nil
			local position = type(quest) == "table" and type(quest.EscapedExperiment) == "table" and quest.EscapedExperiment.Position or nil

			if typeof(position) == "Vector3" then
				pcall(saeApi.FlyTo, position, caveCancelled, "scramble")
			end

			return isInSecretZone()
		end

		local function getQuestTarget(questKey)
			local quest = type(snapshot) == "table" and snapshot.Quest or nil
			local flag4 = type(quest) == "table" and quest[questKey] or nil
			local position = type(flag4) == "table" and flag4.Position or nil
			if typeof(position) == "Vector3" then
				return position
			end
			local drScrambleEvent = workspace:FindFirstChild("DrScrambleEvent")
			drScrambleEvent = drScrambleEvent and drScrambleEvent:FindFirstChild(questKey)
			if drScrambleEvent and drScrambleEvent:IsA("Model") then
				return drScrambleEvent:GetPivot().Position
			end
			return nil
		end

		local function getInteractRadius(radiusKey)
			local questSnap = snapshot
			local interactions = type(questSnap) == "table" and questSnap.Interactions or nil
			return math.max(4, (type(interactions) == "table" and tonumber(interactions[radiusKey]) or 12) - 4)
		end

		discoverExperiment = function(discoverCancelled)
			local discoveredState = getState()
			if not discoveredState or discoveredState.Discovered == true then
				return true
			end
			local EscapedExperiment = getQuestTarget("EscapedExperiment")
			if not EscapedExperiment or not enterSecretCave(discoverCancelled) then
				return false
			end
			str = "Talking to the Escaped Experiment"
			if not flyTo(EscapedExperiment, discoverCancelled, getInteractRadius("NpcRadius")) then
				return false
			end
			local Discover = requestRemote("Discover")
			getSnapshot(true)
			return Discover ~= nil and getState() ~= nil and getState().Discovered == true
		end

		collectLostParts = function(collectCancelled)
			local collectState = getState()
			local flag4 = not collectState or collectState.Completed == true
			local flag5

			if flag4 then
				flag5 = flag4
			else
				local lostPartTotal = #lostPartNames
				flag5 = countLostParts(collectState) >= lostPartTotal
			end

			if flag5 then
				return
			end

			if collectState.Discovered ~= true and not discoverExperiment(collectCancelled) then
				return
			end

			for _, lostPart in ipairs(lostPartNames) do
				if collectCancelled() then
					return
				end

				if not hasLostPart(getState(), lostPart) then
					local drScrambleEvent = workspace:FindFirstChild("DrScrambleEvent")
					local hitbox = drScrambleEvent and drScrambleEvent:FindFirstChild(lostPart)
					hitbox = hitbox and hitbox:FindFirstChild("Hitbox", true)
					local claimLostPart = hitbox and hitbox:FindFirstChild("ClaimLostPart", true)
					local position = hitbox and hitbox:IsA("BasePart") and hitbox.Position or getQuestTarget(lostPart)

					if position then
						str = "Flying to " .. (lostPart == "LostPart1" and "Lost Part 1" or "Lost Part 2")

						if navigateTo(position + Vector3.new(0, 2, 0), collectCancelled, 3) then
							str = "Collecting the lost part"
							local collectPosition = position + Vector3.new(0, 2.5, 0)
							local character = localPlayer.Character
							saeApi.Shield("scramble", true)
							saeApi.Driving = saeApi.Driving + 1

							local connection2 = RunService.Heartbeat:Connect(function()
								local collectRoot = saeApi.Root()
								if not collectRoot or collectRoot.Parent ~= character or saeApi.AntiGuard.Busy or saeApi.Movement.Owner ~= "scramble" then
									return
								end

								pcall(function()
									local rotation = collectRoot.CFrame.Rotation
									collectRoot.CFrame = CFrame.new(collectPosition) * rotation
									collectRoot.AssemblyLinearVelocity = Vector3.zero
									collectRoot.AssemblyAngularVelocity = Vector3.zero
								end)
							end)

							for i = 1, 4 do
								if not collectCancelled() then
									claimLostPart = claimLostPart or hitbox and hitbox:FindFirstChild("ClaimLostPart", true)
									firePrompt(claimLostPart)
									task.wait(0.6)
									getSnapshot(true)
									if not hasLostPart(getState(), lostPart) then
										continue
									end
								end

								break
							end

							connection2:Disconnect()
							saeApi.Driving = math.max(0, saeApi.Driving - 1)
							saeApi.Shield("scramble", false)
							if collectCancelled() then
								return
							end
							continue
						end
					end
				end
			end
		end

		openVault = function(vaultCancelled)
			local vaultState = getState()
			if not vaultState or vaultState.Completed == true then
				return
			end
			local num = tonumber(vaultState.TotalParts)

			if not num then
				num = countLostParts(vaultState) + (tonumber(vaultState.DroneParts) or 0)
			end

			if num < 5 then
				return
			end
			local ExperimentVault = getQuestTarget("ExperimentVault")
			if not ExperimentVault or not enterSecretCave(vaultCancelled) then
				return
			end
			str = "Opening the Experiment Vault"
			if not flyTo(ExperimentVault, vaultCancelled, getInteractRadius("VaultRadius")) then
				return
			end
			requestRemote("Vault")
			getSnapshot(true)
			local vaultStateAfter = getState()

			if vaultStateAfter and vaultStateAfter.Completed == true then
				str = "Vault opened, The Scrambler unlocked"
			end
		end

		findScramblerTool = function()
			local function isScramblerConsumable(tool)
				if not tool or not tool:IsA("Tool") then
					return false
				end

				if tostring(tool:GetAttribute("ItemType")) ~= "MutationConsumable" then
					return false
				end
				local attribute = tool:GetAttribute("MutationId") or tool:GetAttribute("MutationTemplate")
				if attribute ~= nil then
					return tostring(attribute) == "Scrambled"
				end
				return string.find(string.lower(tool.Name), "scrambled", 1, true) ~= nil
			end

			local character = localPlayer.Character

			if character then
				for _, child in ipairs(character:GetChildren()) do
					if isScramblerConsumable(child) then
						return child, true
					end
				end
			end

			local backpack = localPlayer:FindFirstChildOfClass("Backpack")

			if backpack then
				for _, child in ipairs(backpack:GetChildren()) do
					if isScramblerConsumable(child) then
						return child, false
					end
				end
			end

			return nil, false
		end

		countShopPurchases = function(purchaseState, shopEntry)
			local shopPurchases = type(purchaseState) == "table" and purchaseState.ShopPurchases or nil
			local flag4 = type(shopPurchases) == "table" and shopPurchases[shopEntry.Id] or nil
			if type(flag4) ~= "table" then
				return 0
			end
			local shopPeriod = type(snapshot) == "table" and snapshot.ShopPeriod or nil
			if flag4.Period ~= nil and shopPeriod ~= nil and flag4.Period ~= shopPeriod then
				return 0
			end
			return tonumber(flag4.Count) or 0
		end

		buyShopItems = function(buyCancelled)
			local shopSnap = getSnapshot(true)
			if type(shopSnap) ~= "table" or type(shopSnap.Shop) ~= "table" then
				return
			end

			for _, shopItemConfig in ipairs(shopItems) do
				if buyCancelled() then
					return
				end

				if priorityShopLabels[shopItemConfig.Label] == true then
					for i = 1, 10 do
						local shopSnapState = snapshot
						local shopState = getState()
						local shopIterFn, shopIterState, shopIterIndex = ipairs(type(shopSnapState) == "table" and shopSnapState.Shop or {})
						local shopListing = nil

						for _, shopEntryData in shopIterFn, shopIterState, shopIterIndex do
							if type(shopEntryData) == "table" and shopEntryData.Id == shopItemConfig.Id then
								shopListing = shopEntryData
							end
						end

						if not (not shopListing or not shopState or buyCancelled()) then
							local num = tonumber(shopListing.PurchaseLimit)

							if not (num and countShopPurchases(shopState, shopListing) >= num) then
								if not ((tonumber(shopState.Samples) or 0) - (tonumber(shopListing.Price) or math.huge) < samplesReserve) then
									local Shop = requestRemote("Shop", shopListing.Id, { Quote = shopListing.Quote, Sequence = tonumber(shopState.ShopSequence) or 0 })

									if not (type(Shop) ~= "table" or Shop.Ok ~= true) then
										str = "Bought " .. shopItemConfig.Label
										task.wait(0.4)
										continue
									end
								end
							end
						end

						break
					end
				end
			end
		end
	end

	local teleportMinDistance, droneHuntTimeout, huntLoopInterval, droneWaypoints, droneCooldowns, movementMode, teleportMaxDistance, teleportCooldown, stopTracking, legacyScrambleSlot
	local buildLostPartsStatus, shouldHuntScramble, needsScrambleObjectives, runScrambleHunt

	do
		local minFlyHeight = 98
		teleportMinDistance = 12
		droneHuntTimeout = 20
		huntLoopInterval = 3

		droneWaypoints = {
			Vector3.new(2000, 90, -360),
			Vector3.new(2700, 90, -370),
			Vector3.new(3400, 90, -365),
			Vector3.new(4100, 90, -360),
			Vector3.new(4800, 90, -370),
			Vector3.new(5500, 90, -360),
			Vector3.new(5900, 90, -365),
		}

		droneCooldowns = {}
		local trackerState = {
			Link = nil,
			Goal = nil,
			Look = nil,
			Character = nil,
			Track = nil,
			Dir = nil,
			Last = nil,
			LastAt = nil,
			Vel = nil,
			SwapWait = nil,
		}
		local userId = localPlayer.UserId
		local droneTierLabels = {}

		for _, tierConfig in ipairs({
			{ Label = "Scrap Drone", Tier = "ScrapDrone" },
			{ Label = "Reactor Drone", Tier = "ReactorDrone" },
			{ Label = "Augmented Drone", Tier = "AugmentedDrone" },
		}) do
			droneTierLabels[#droneTierLabels + 1] = tierConfig.Label
		end

		local huntableTiers = { ScrapDrone = true, ReactorDrone = true, AugmentedDrone = true }
		local sortMode = ({ "Nearest", "Rare First", "Most HP First" })[1]
		movementMode = ({ "Tween", "Teleport" })[1]
		teleportMaxDistance = 110
		teleportCooldown = 1.5
		local teleportReadyAt = 0
		local lastTeleportAt = -math.huge

		local function isOwnedByLocal(ownerRecord)
			local num = type(ownerRecord) == "table" and tonumber(ownerRecord.OwnerUserId) or nil
			return num == nil or num == userId
		end

		local function toPosition(inputValue)
			if typeof(inputValue) == "CFrame" then
				return inputValue.Position
			end

			if typeof(inputValue) == "Vector3" then
				return inputValue
			end
			return nil
		end

		local function onRemote(remoteName, callback)
			local remoteEvent = networking:FindFirstChild(remoteName)
			if not remoteEvent or not remoteEvent:IsA("RemoteEvent") then
				return
			end

			local connection = remoteEvent.OnClientEvent:Connect(function(...)
				pcall(callback, ...)
			end)

			addCleanup(function()
				pcall(function()
					connection:Disconnect()
				end)
			end)
		end

		onRemote("RE/Scramble/Drones", function(dronesPayload)
			if type(dronesPayload) ~= "table" then
				return
			end
			local pairs = pairs
			local upserts = type(dronesPayload.Upserts) == "table" and dronesPayload.Upserts or {}

			for _, upsert in pairs(upserts) do
				if type(upsert) == "table" and upsert.Id ~= nil and isOwnedByLocal(upsert) then
					local id = tostring(upsert.Id)
					local attributes = type(upsert.Attributes) == "table" and upsert.Attributes or {}
					local droneRecord = droneRecords[id] or {}
					droneRecord.Id = id
					droneRecord.Position = toPosition(upsert.CFrame) or droneRecord.Position
					droneRecord.Health = tonumber(upsert.Health) or droneRecord.Health or 1
					droneRecord.Tier = tostring(attributes.ScrambleTier or droneRecord.Tier or "")
					droneRecord.Area = tostring(attributes.ScrambleArea or droneRecord.Area or "")
					droneRecord.Seen = os.clock()
					droneRecords[id] = droneRecord
				end
			end

			local pairsFn = pairs
			local removed = type(dronesPayload.Removed) == "table" and dronesPayload.Removed or {}

			for k, removedEntry in pairsFn(removed) do
				droneRecords[tostring(type(removedEntry) == "string" and removedEntry or k)] = nil
			end
		end)

		onRemote("RE/Scramble/Effect", function(effectName, effectPosition, effect)
			if effectName ~= "Hit" or type(effect) ~= "table" or effect.DroneId == nil then
				return
			end
			local effectDrone = droneRecords[tostring(effect.DroneId)]
			if not effectDrone then
				return
			end
			effectDrone.Position = toPosition(effectPosition) or effectDrone.Position
			effectDrone.Health = (tonumber(effectDrone.Health) or 1) - (tonumber(effect.Amount) or 1)

			if type(effect.Motion) == "string" and string.find(effect.Motion, "\"Death\"", 1, true) then
				effectDrone.Health = 0
			end

			if effectDrone.Health <= 0 then
				droneRecords[effectDrone.Id] = nil
			end
		end)

		onRemote("RE/Scramble/Drops", function(dropsPayload)
			local pairs = pairs
			local drops = type(dropsPayload) == "table" and dropsPayload or {}

			for _, dropInfo in pairs(drops) do
				if type(dropInfo) == "table" and dropInfo.Id ~= nil and isOwnedByLocal(dropInfo) then
					local dropPosition = toPosition(dropInfo.Position) or toPosition(dropInfo.Origin)

					if dropPosition then
						dropRecords[tostring(dropInfo.Id)] = {
							Position = dropPosition,
							Radius = tonumber(dropInfo.Radius) or 6,
							ExpiresAt = tonumber(dropInfo.ExpiresAt),
							Kind = dropInfo.Kind,
						}
					end
				end
			end
		end)

		onRemote("RE/Scramble/State", function(statePayload)
			if type(statePayload) ~= "table" then
				return
			end

			if statePayload.Patch == true and type(snapshot) == "table" then
				for k, patchValue in pairs(statePayload) do
					if k ~= "Patch" then
						snapshot[k] = patchValue
					end
				end
			elseif type(statePayload.State) == "table" then
				snapshot = statePayload
			end

			snapshotAt = os.clock()
		end)

		onRemote("RE/Scramble/RemoveDrops", function(removeDropsPayload)
			local pairs = pairs
			local removedDrops = type(removeDropsPayload) == "table" and removeDropsPayload or {}

			for k, dropEntry in pairs(removedDrops) do
				local dropTable = dropRecords
				local tostring = tostring
				dropEntry = type(dropEntry) == "string" and dropEntry or k
				dropTable[tostring(dropEntry)] = nil
			end
		end)

		local function findPersonalDrone(droneId)
			local scrambleLocalVisuals = workspace:FindFirstChild("ScrambleLocalVisuals")
			return scrambleLocalVisuals and scrambleLocalVisuals:FindFirstChild("PersonalDrone_" .. droneId) or nil
		end

		local droneUpvalues = nil
		local scanReadyAt = 0

		local function scanDroneTable()
			if droneUpvalues and next(droneUpvalues) ~= nil then
				return droneUpvalues
			end
			droneUpvalues = nil
			if os.clock() < scanReadyAt or type(getgc) ~= "function" or not getWindowStatus() then
				return nil
			end
			scanReadyAt = os.clock() + 15

			for _, gcObject in ipairs(getgc(false)) do
				if type(gcObject) == "function" and islclosure(gcObject) then
					local ok, result = pcall(debug.info, gcObject, "s")

					if ok and type(result) == "string" and string.find(result, "PersonalDrones", 1, true) then
						local ok2, result2 = pcall(debug.getupvalues, gcObject)

						if ok2 and type(result2) == "table" then
							for _, upvalue in pairs(result2) do
								if type(upvalue) == "table" then
									local _, firstValue = next(upvalue)
									if type(firstValue) == "table" and firstValue.OwnerUserId ~= nil and firstValue.CFrame ~= nil then
										droneUpvalues = upvalue
										return upvalue
									end
								end
							end

							continue
						end
					end
				end
			end

			return nil
		end

		local function syncDronesFromMemory()
			local droneTable = scanDroneTable()
			if not droneTable then
				return
			end

			for k, droneEntry in pairs(droneTable) do
				if type(droneEntry) == "table" and isOwnedByLocal(droneEntry) then
					local str3 = tostring(droneEntry.Id or k)
					local attributes = type(droneEntry.Attributes) == "table" and droneEntry.Attributes or {}
					local syncedDroneRecord = droneRecords[str3]
					local num = tonumber(droneEntry.Health)

					if not syncedDroneRecord then
						syncedDroneRecord = { Id = str3, Health = num or 1 }
						droneRecords[str3] = syncedDroneRecord
					elseif num then
						syncedDroneRecord.Health = math.min(num, tonumber(syncedDroneRecord.Health) or num)
					end

					syncedDroneRecord.Position = toPosition(droneEntry.CFrame) or syncedDroneRecord.Position
					syncedDroneRecord.Tier = tostring(attributes.ScrambleTier or syncedDroneRecord.Tier or "")
					syncedDroneRecord.Area = tostring(attributes.ScrambleArea or syncedDroneRecord.Area or "")

					if attributes.DroneState == "Death" then
						syncedDroneRecord.Health = 0
					end
				end
			end

			for k in pairs(droneRecords) do
				if droneTable[k] == nil then
					droneRecords[k] = nil
				end
			end
		end

		local function syncDronesFromVisuals()
			pcall(syncDronesFromMemory)
			local scrambleLocalVisuals = workspace:FindFirstChild("ScrambleLocalVisuals")
			if not scrambleLocalVisuals then
				return
			end

			for _, child in ipairs(scrambleLocalVisuals:GetChildren()) do
				local attribute = child:GetAttribute("ScrambleDroneId")

				if child:IsA("Model") and attribute ~= nil and string.sub(child.Name, 1, 14) == "PersonalDrone_" then
					local str3 = tostring(attribute)

					if child:GetAttribute("DroneState") == "Death" then
						droneRecords[str3] = nil
					elseif not droneRecords[str3] then
						local ok, result = pcall(child.GetPivot, child)

						droneRecords[str3] = {
							Id = str3,
							Position = ok and result.Position or nil,
							Health = tonumber(child:GetAttribute("Health")) or 1,
							Tier = tostring(child:GetAttribute("ScrambleTier") or ""),
							Area = tostring(child:GetAttribute("ScrambleArea") or ""),
							Seen = os.clock(),
						}
					end
				end
			end
		end

		local function getDronePosition(droneInfo)
			local droneModel = findPersonalDrone(droneInfo.Id)
			local hitbox = droneModel and droneModel:FindFirstChild("Hitbox")
			if hitbox and hitbox:IsA("BasePart") then
				return hitbox.Position
			end

			if droneModel and droneModel.PrimaryPart then
				return droneModel.PrimaryPart.Position
			end
			return droneInfo.Position
		end

		local function listHuntableDrones()
			local huntable = {}
			local now = os.clock()

			for k, huntableRecord in pairs(droneRecords) do
				local flag4 = huntableRecord.Tier == nil or huntableRecord.Tier == "" or huntableTiers[huntableRecord.Tier] == true

				if flag4 then
					flag4 = (tonumber(huntableRecord.Health) or 0) > 0
				end

				flag4 = flag4 and huntableRecord.Position
				local flag5

				if flag4 then
					flag5 = (droneCooldowns[k] or 0) <= now
				else
					flag5 = flag4
				end

				if flag5 then
					huntable[#huntable + 1] = huntableRecord
				end
			end

			return huntable
		end

		local function pickTargetDrone()
			local targetRoot = getRootPart()
			if not targetRoot then
				return nil
			end
			local huge = math.huge
			local bestDrone = nil

			for _, droneCandidate in ipairs(listHuntableDrones()) do
				local magnitude = ((getDronePosition(droneCandidate) or droneCandidate.Position) - targetRoot.Position).Magnitude
				local sortModeRef = sortMode
				local droneScore

				if sortModeRef == "Rare First" then
					if droneCandidate.Tier == "AugmentedDrone" then
						droneScore = magnitude - 200000
					elseif droneCandidate.Tier ~= "ReactorDrone" then
						droneScore = magnitude
					else
						droneScore = magnitude - 100000
					end
				elseif sortModeRef == "Most HP First" then
					droneScore = magnitude - (tonumber(droneCandidate.Health) or 0) * 100000
				else
					droneScore = magnitude
				end

				if droneScore < huge then
					huge = droneScore
					bestDrone = droneCandidate
				end
			end

			return bestDrone
		end

		local function pickNearestDrop()
			local dropRoot = getRootPart()
			if not dropRoot then
				return nil, nil
			end
			local serverTimeNow = workspace:GetServerTimeNow()
			local huge = math.huge
			local bestDropId = nil
			local bestDrop = nil

			for k, dropRecord in pairs(dropRecords) do
				if dropRecord.ExpiresAt and dropRecord.ExpiresAt < serverTimeNow then
					dropRecords[k] = nil
				else
					local magnitude = (dropRecord.Position - dropRoot.Position).Magnitude
					local dropScore

					if dropRecord.Kind == "Part" then
						dropScore = magnitude - 100000
					else
						dropScore = magnitude
					end

					if dropScore < huge then
						huge = dropScore
						bestDropId = k
						bestDrop = dropRecord
					end
				end
			end

			return bestDropId, bestDrop
		end

		stopTracking = function()
			if not trackerState.Link then
				if trackerState.SwapWait then
					trackerState.SwapWait = nil
					saeApi.Shield("scramble", false)
				end

				return
			end

			trackerState.Link:Disconnect()
			local trackerGoalRef = trackerState
			local trackerLookRef = trackerState
			local trackerCharacterRef = trackerState
			trackerState.Link = nil
			trackerGoalRef.Goal = nil
			trackerLookRef.Look = nil
			trackerCharacterRef.Character = nil
			local trackerDirRef = trackerState
			local trackerLastRef = trackerState
			local trackerLastAtRef = trackerState
			local trackerVelRef = trackerState
			trackerState.Track = nil
			trackerDirRef.Dir = nil
			trackerLastRef.Last = nil
			trackerLastAtRef.LastAt = nil
			trackerVelRef.Vel = nil
			saeApi.Driving = math.max(0, saeApi.Driving - 1)
			saeApi.Shield("scramble", false)
		end

		addCleanup(stopTracking)

		local function startTracking(goal, look, track)
			if track ~= trackerState.Track then
				local resetLastAtRef = trackerState
				local resetVelRef = trackerState
				trackerState.Last = nil
				resetLastAtRef.LastAt = nil
				resetVelRef.Vel = nil
			end

			local setLookRef = trackerState
			local setTrackRef = trackerState
			trackerState.Goal = goal
			setLookRef.Look = look
			setTrackRef.Track = track
			local character = localPlayer.Character

			if trackerState.Link and trackerState.Character ~= character then
				stopTracking()
				local retryLookRef = trackerState
				local retryTrackRef = trackerState
				trackerState.Goal = goal
				retryLookRef.Look = look
				retryTrackRef.Track = track
			end

			if trackerState.Link or not character then
				return
			end

			if not saeApi.Swapped() then
				saeApi.Shield("scramble", true)
				trackerState.SwapWait = trackerState.SwapWait or os.clock() + 6
				local swapWait = trackerState.SwapWait
				if os.clock() < swapWait then
					str = "Waiting for the character to settle"
					return
				end
			end

			if trackerState.SwapWait then
				trackerState.SwapWait = nil
			else
				saeApi.Shield("scramble", true)
			end

			trackerState.Character = character
			saeApi.Driving = saeApi.Driving + 1

			trackerState.Link = RunService.Heartbeat:Connect(function(deltaTime)
				local trackRoot = saeApi.Root()
				local goal2 = trackerState.Goal
				if not trackRoot or not goal2 or trackRoot.Parent ~= trackerState.Character or saeApi.AntiGuard.Busy or saeApi.Movement.Owner ~= "scramble" then
					return
				end
				local position = trackRoot.Position

				if trackerState.Track then
					local ok, last = pcall(trackerState.Track)

					if ok and typeof(last) == "Vector3" then
						local now = os.clock()

						if not trackerState.Last or not trackerState.LastAt then
							local updateLastRef = trackerState
							trackerState.Last = last
							updateLastRef.LastAt = now
						elseif (last - trackerState.Last).Magnitude > 0.01 then
							local frameDelta = math.max(now - trackerState.LastAt, 0.0041666666666666666)
							local measuredVelocity = (last - trackerState.Last) / frameDelta

							if measuredVelocity.Magnitude < 400 then
								local velocityLerp = math.clamp(frameDelta * 12, 0.2, 0.8)
								trackerState.Vel = trackerState.Vel and trackerState.Vel:Lerp(measuredVelocity, velocityLerp) or measuredVelocity
							end

							local updateLastRef2 = trackerState
							trackerState.Last = last
							updateLastRef2.LastAt = now
						elseif now - trackerState.LastAt > 0.25 and trackerState.Vel then
							trackerState.Vel = trackerState.Vel:Lerp(Vector3.zero, math.clamp(deltaTime * 6, 0, 1))
						end

						local vel = trackerState.Vel or Vector3.zero
						local look2 = trackerState.Last + vel * (math.clamp(now - trackerState.LastAt, 0, 0.25) + 0.1)
						local vector = Vector3.new(position.X - look2.X, 0, position.Z - look2.Z)

						if vector.Magnitude > 0.5 then
							local unit = vector.Unit
							local directionLerp = math.clamp(deltaTime * 5, 0, 1)
							local dir = trackerState.Dir and trackerState.Dir:Lerp(unit, directionLerp) or unit
							trackerState.Dir = dir.Magnitude > 0.01 and dir.Unit or unit
						end

						goal2 = look2 + (trackerState.Dir or Vector3.new(0, 0, 1)) * droneApproachOffset + Vector3.new(0, -1, 0)
						local goalLookRef = trackerState
						trackerState.Goal = goal2
						goalLookRef.Look = look2

						if (goal2 - position).Magnitude <= 40 then
							local frameDelta2 = math.max(deltaTime, 0.0041666666666666666)
							local desiredVelocity = vel + (goal2 - position) / math.max(0.1, frameDelta2)
							local maxSpeed = math.max(400, vel.Magnitude + 80)

							if maxSpeed < desiredVelocity.Magnitude then
								desiredVelocity = desiredVelocity.Unit * maxSpeed
							end

							local assemblyLinearVelocity = desiredVelocity + Vector3.new(0, workspace.Gravity * frameDelta2 * 0.5, 0)
							local vector2 = Vector3.new(look2.X - position.X, 0, look2.Z - position.Z)

							pcall(function()
								if vector2.Magnitude > 0.05 then
									trackRoot.CFrame = CFrame.lookAt(position, position + vector2.Unit)
								end

								trackRoot.AssemblyLinearVelocity = assemblyLinearVelocity
								trackRoot.AssemblyAngularVelocity = Vector3.zero
							end)

							return
						end
					end
				end

				local vector

				if Vector3.new(goal2.X - position.X, 0, goal2.Z - position.Z).Magnitude > 250 then
					local trackFlyHeight = math.max(minFlyHeight, goal2.Y)
					vector = position.Y < trackFlyHeight - 2 and Vector3.new(position.X, trackFlyHeight, position.Z) or Vector3.new(goal2.X, trackFlyHeight, goal2.Z)
				else
					vector = goal2
				end

				local targetDelta = vector - position
				local tweenStep = tweenSpeed * deltaTime
				vector = targetDelta.Magnitude <= tweenStep and vector or position + targetDelta.Unit * tweenStep
				local look2 = trackerState.Look or goal2
				local vector2 = Vector3.new(look2.X - vector.X, 0, look2.Z - vector.Z)
				local cframe = vector2.Magnitude > 0.05 and CFrame.lookAt(Vector3.zero, vector2.Unit) or trackRoot.CFrame.Rotation

				pcall(function()
					trackRoot.CFrame = CFrame.new(vector) * cframe
					trackRoot.AssemblyLinearVelocity = Vector3.zero
					trackRoot.AssemblyAngularVelocity = Vector3.zero
				end)
			end)
		end

		local function isBatTool(batTool)
			if typeof(batTool) ~= "Instance" or not batTool:IsA("Tool") then
				return false
			end
			local attribute = batTool:GetAttribute("GearName")
			local gears = tbl.Gears
			local directory = type(gears) == "table" and gears.Directory or nil
			local flag4 = type(attribute) == "string" and type(directory) == "table" and directory[attribute] or nil
			return type(flag4) == "table" and (flag4.ToolController == "Slap" or flag4.SlapPower ~= nil)
		end

		local function isScramblerTool(scramblerTool)
			if typeof(scramblerTool) ~= "Instance" or not scramblerTool:IsA("Tool") then
				return false
			end

			if tostring(scramblerTool:GetAttribute("ItemType")) ~= "Gear" then
				return false
			end
			local str3 = tostring(scramblerTool:GetAttribute("GearName") or "")
			if str3 == "" then
				return false
			end
			return string.find(string.lower(str3), "scrambler", 1, true) ~= nil
		end

		local function getCharacterAndBackpack()
			return localPlayer.Character, localPlayer:FindFirstChildOfClass("Backpack")
		end

		local function findAnyBat()
			local foundBat = saeApi.FindBat()
			if foundBat then
				return foundBat
			end
			local characterRef, backpackRef = getCharacterAndBackpack()

			for _, container in ipairs({ characterRef, backpackRef }) do
				if container then
					for _, child in ipairs(container:GetChildren()) do
						if isBatTool(child) or isScramblerTool(child) then
							return child
						end
					end
				end
			end

			return nil
		end

		scramblerToolState.Valid = function(validTool)
			if typeof(validTool) ~= "Instance" or not validTool:IsA("Tool") then
				return false
			end
			return saeApi.IsBatTool(validTool) or isBatTool(validTool) or isScramblerTool(validTool)
		end

		scramblerToolState.Owned = function(ownedTool)
			if typeof(ownedTool) ~= "Instance" or not ownedTool:IsA("Tool") then
				return false
			end
			local ownedCharacter, ownedBackpack = getCharacterAndBackpack()
			local parent = ownedTool.Parent
			local flag4 = parent ~= nil
			local flag5

			if flag4 then
				flag5 = parent == ownedCharacter or parent == ownedBackpack
			else
				flag5 = flag4
			end

			return flag5
		end

		scramblerToolState.Name = function(namedTool)
			if isScramblerTool(namedTool) then
				return "The Scrambler"
			end
			return tostring(namedTool:GetAttribute("GearName") or namedTool.Name)
		end

		scramblerToolState.Put = function(putTool, humanoid, parent)
			local equipAt = scramblerToolState.EquipAt
			if os.clock() - equipAt < 0.4 then
				return false
			end
			scramblerToolState.EquipAt = os.clock()

			pcall(function()
				humanoid:EquipTool(putTool)
			end)

			if putTool.Parent ~= parent then
				pcall(function()
					putTool.Parent = parent
				end)
			end

			return putTool.Parent == parent
		end

		local function ensureScramblerEquipped()
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
			if not character or not humanoid or humanoid.Health <= 0 then
				return nil, false
			end
			local tool = character:FindFirstChildWhichIsA("Tool")

			if tool ~= nil and scramblerToolState.Valid(tool) then
				scramblerToolState.Tool = tool
				str2 = scramblerToolState.Name(tool)
				return tool, true
			end

			if not scramblerToolState.Owned(scramblerToolState.Tool) then
				scramblerToolState.Tool = findAnyBat()
			end

			local tool2 = scramblerToolState.Tool
			if not tool2 then
				str2 = ""
				return nil, false
			end
			str2 = scramblerToolState.Name(tool2)
			scramblerToolState.Put(tool2, humanoid, character)
			return tool2, tool2.Parent == character
		end

		local function swingOnce()
			local equippedTool, equippedOk = ensureScramblerEquipped()

			if equippedTool and equippedOk then
				if flag2 then
					pcall(function()
						equippedTool:Activate()
					end)

					task.defer(function()
						pcall(function()
							equippedTool:Deactivate()
						end)
					end)
				else
					pcall(function()
						equippedTool:Deactivate()
						equippedTool:Activate()
					end)
				end
			end

			return equippedTool ~= nil
		end

		local function pickBatPair()
			local pairCharacter, pairBackpack = getCharacterAndBackpack()
			local scramblerBat = nil
			local primaryBat = nil
			local secondaryBat = nil

			for _, pairContainer in ipairs({ pairCharacter, pairBackpack }) do
				if pairContainer then
					for _, child in ipairs(pairContainer:GetChildren()) do
						if scramblerToolState.Valid(child) then
							if isScramblerTool(child) then
								scramblerBat = scramblerBat or child
							elseif saeApi.IsBatTool(child) and (primaryBat == nil or not saeApi.IsBatTool(primaryBat)) then
								if secondaryBat then
									primaryBat = child
								else
									secondaryBat = primaryBat
									primaryBat = child
								end
							elseif primaryBat == nil then
								primaryBat = child
							elseif secondaryBat == nil then
								secondaryBat = child
							end
						end
					end
				end
			end

			return primaryBat, scramblerBat or secondaryBat
		end

		local function pulseTool(pulseTarget)
			pcall(function()
				pulseTarget:Activate()
			end)

			task.defer(function()
				pcall(function()
					pulseTarget:Deactivate()
				end)
			end)
		end

		hotbarState.SpamUntil = 0
		hotbarState.List = {}
		hotbarState.Dirty = true
		hotbarState.BuiltAt = 0
		hotbarState.NextBag = 0
		hotbarState.Links = {}

		hotbarState.Click = function(clickTool)
			pcall(clickTool.Deactivate, clickTool)
			pcall(clickTool.Activate, clickTool)
		end

		hotbarState.Rebuild = function()
			hotbarState.Dirty = false
			hotbarState.BuiltAt = os.clock()
			table.clear(hotbarState.List)
			local clickCharacter, clickBackpack = getCharacterAndBackpack()

			for _, clickContainer in ipairs({ clickCharacter, clickBackpack }) do
				if clickContainer then
					for _, child in ipairs(clickContainer:GetChildren()) do
						if scramblerToolState.Valid(child) then
							hotbarState.List[#hotbarState.List + 1] = child
						end
					end
				end
			end
		end

		hotbarState.Beat = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			if hotbarState.SpamUntil <= now then
				return
			end

			if hotbarState.Dirty or now - hotbarState.BuiltAt > 1 then
				hotbarState.Rebuild()
			end

			local character = localPlayer.Character
			local flag4 = now >= hotbarState.NextBag

			if flag4 then
				hotbarState.NextBag = now + 0.25
			end

			for _, spamTool in ipairs(hotbarState.List) do
				local parent = spamTool.Parent

				if parent == character then
					hotbarState.Click(spamTool)
				elseif flag4 and parent ~= nil then
					hotbarState.Click(spamTool)
				end
			end
		end)

		hotbarState.Unwatch = function()
			for i = #hotbarState.Links, 1, -1 do
				pcall(function()
					hotbarState.Links[i]:Disconnect()
				end)

				hotbarState.Links[i] = nil
			end
		end

		hotbarState.Watch = function(watchCharacter)
			hotbarState.Unwatch()
			hotbarState.Dirty = true
			if not watchCharacter then
				return
			end

			hotbarState.Links[#hotbarState.Links + 1] = watchCharacter.ChildAdded:Connect(function(child)
				if not child:IsA("Tool") then
					return
				end
				hotbarState.Dirty = true
				local spamUntil = hotbarState.SpamUntil

				if os.clock() < spamUntil and scramblerToolState.Valid(child) then
					hotbarState.Click(child)
					task.defer(hotbarState.Click, child)
				end
			end)

			hotbarState.Links[#hotbarState.Links + 1] = watchCharacter.ChildRemoved:Connect(function(child)
				if child:IsA("Tool") then
					hotbarState.Dirty = true
				end
			end)

			task.defer(function()
				local backpack = localPlayer:FindFirstChildOfClass("Backpack") or localPlayer:WaitForChild("Backpack", 5)

				if backpack and localPlayer.Character == watchCharacter then
					hotbarState.Links[#hotbarState.Links + 1] = backpack.ChildAdded:Connect(function()
						hotbarState.Dirty = true
					end)

					hotbarState.Links[#hotbarState.Links + 1] = backpack.ChildRemoved:Connect(function()
						hotbarState.Dirty = true
					end)
				end
			end)
		end

		hotbarState.Watch(localPlayer.Character)
		hotbarState.CharLink = localPlayer.CharacterAdded:Connect(hotbarState.Watch)

		addCleanup(function()
			hotbarState.SpamUntil = 0
			hotbarState.Unwatch()

			for _, linkKey in ipairs({ "Beat", "CharLink" }) do
				if hotbarState[linkKey] then
					pcall(function()
						hotbarState[linkKey]:Disconnect()
					end)

					hotbarState[linkKey] = nil
				end
			end
		end)

		local function swapAndSwing()
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
			if not character or not humanoid or humanoid.Health <= 0 then
				return false
			end
			local swapPrimaryBat, swapSecondaryBat = pickBatPair()
			if not swapPrimaryBat or not swapSecondaryBat then
				return swingOnce()
			end
			local batPair = { swapPrimaryBat, swapSecondaryBat }
			local holdTimes = { 0.3, 0.4 }
			local activeBat = batPair[hotbarState.Index]

			if hotbarState.Tool ~= activeBat then
				local hotbarToolRef = hotbarState
				local hotbarSinceRef = hotbarState
				local now = os.clock()
				hotbarToolRef.Tool = activeBat
				hotbarSinceRef.Since = now
			end

			local flag4 = activeBat.Parent == character

			if flag4 then
				local since = hotbarState.Since
				flag4 = os.clock() - since >= holdTimes[hotbarState.Index]
			end

			if flag4 then
				hotbarState.Index = hotbarState.Index == 1 and 2 or 1
				activeBat = batPair[hotbarState.Index]
				local hotbarToolRef2 = hotbarState
				local hotbarSinceRef2 = hotbarState
				local now = os.clock()
				hotbarToolRef2.Tool = activeBat
				hotbarSinceRef2.Since = now
			end

			scramblerToolState.Tool = activeBat
			str2 = scramblerToolState.Name(activeBat)

			if activeBat.Parent ~= character then
				pcall(function()
					humanoid:EquipTool(activeBat)
				end)

				if activeBat.Parent ~= character then
					pcall(function()
						activeBat.Parent = character
					end)
				end

				hotbarState.Since = os.clock()

				if activeBat.Parent == character then
					pulseTool(activeBat)
					task.defer(pulseTool, activeBat)
				end

				return true
			end

			pulseTool(activeBat)
			return true
		end

		local function collectDrops(dropCancelled, avoidPosition, avoidRadius)
			local now = os.clock()
			local dropDeadline = now + huntLoopInterval

			while os.clock() < dropDeadline and not dropCancelled() do
				local dropId, drop = pickNearestDrop()
				local flag4 = not drop

				if not flag4 then
					if avoidPosition then
						flag4 = (drop.Position - avoidPosition).Magnitude > (avoidRadius or 40)
					else
						flag4 = avoidPosition
					end
				end

				if flag4 then
					if avoidPosition and os.clock() - now < 1.2 then
						task.wait(0.1)
						continue
					end
					return
				end

				if isOutsideBase() and not isOutsideBase(drop.Position) then
					stopTracking()
					str = "Leaving the base through the safe zone"
					if not navigateTo(drop.Position + Vector3.new(0, 2.5, 0), dropCancelled, 6) then
						return
					end
					continue
				end

				str = drop.Kind == "Part" and "Picking up a Drone Part" or "Picking up Samples"
				startTracking(drop.Position + Vector3.new(0, 2.5, 0), drop.Position)
				local pickupTimeout = os.clock() + 2.5

				while dropRecords[dropId] and os.clock() < pickupTimeout and not dropCancelled() do
					task.wait(0.1)
				end

				dropRecords[dropId] = nil
				dropDeadline = os.clock() + 1.2
			end
		end

		local function huntDrone(drone, huntCancelled)
			local now = os.clock()
			local lastHealth = tonumber(drone.Health) or 0
			local closeSince = nil
			local stuckSince = nil
			local dronePositionFn = nil
			local flag4 = false

			while not huntCancelled() do
				local huntDroneRecord = droneRecords[drone.Id]
				local flag5 = not huntDroneRecord

				if not flag5 then
					flag5 = (tonumber(huntDroneRecord.Health) or 0) <= 0
				end

				if flag5 then
					return true
				end
				local huntDroneModel = findPersonalDrone(drone.Id)
				if huntDroneModel and huntDroneModel:GetAttribute("DroneState") == "Death" then
					droneRecords[drone.Id] = nil
					return true
				end
				local huntRoot = getRootPart()
				local flag6 = huntRoot ~= nil and huntDroneRecord.Position ~= nil

				if flag6 then
					flag6 = (huntRoot.Position - (getDronePosition(huntDroneRecord) or huntDroneRecord.Position)).Magnitude <= 30
				end

				if flag6 and not huntDroneModel then
					local now2 = closeSince or os.clock()
					if os.clock() - now2 > 1.5 then
						droneRecords[drone.Id] = nil
						return false
					end
					closeSince = now2
				else
					closeSince = nil
				end

				local currentHealth = tonumber(huntDroneRecord.Health) or 0

				if currentHealth ~= lastHealth then
					stuckSince = nil
					lastHealth = currentHealth
				end

				if droneHuntTimeout < os.clock() - now then
					droneCooldowns[drone.Id] = os.clock() + 30
					return false
				end
				local position = getDronePosition(huntDroneRecord) or huntDroneRecord.Position
				local huntRoot2 = getRootPart()
				if not huntRoot2 then
					return false
				end

				if isOutsideBase() and not isOutsideBase(position) then
					stopTracking()
					str = "Leaving the base through the safe zone"
					if not navigateTo(position, huntCancelled, 12) then
						return false
					end

					if huntCancelled() then
						return false
					end
				end

				if not dronePositionFn then
					local droneInst = nil
					local isBasePart = nil

					dronePositionFn = function()
						local droneRecord = droneRecords[drone.Id]
						if not droneRecord then
							return nil
						end

						if not droneInst or not droneInst.Parent then
							droneInst = findPersonalDrone(drone.Id)
							local hitbox = droneInst and droneInst:FindFirstChild("Hitbox")
							isBasePart = hitbox and hitbox:IsA("BasePart") and hitbox or droneInst and droneInst.PrimaryPart or nil
						end

						if isBasePart and isBasePart.Parent then
							return isBasePart.Position
						end
						return droneRecord.Position
					end
				end

				if flag2 then
					startTracking(position + Vector3.new(0, -1, 16), position, dronePositionFn)
				else
					startTracking(position + Vector3.new(0, -1, 5), position)
				end

				if (huntRoot2.Position - position).Magnitude <= 60 and not flag2 then
					ensureScramblerEquipped()
				end

				local magnitude = (huntRoot2.Position - position).Magnitude
				local flag7 = false

				if flag2 then
					flag7 = math.max(12, droneApproachOffset + 7)
				end

				local flag8 = magnitude <= (flag7 or 12)

				if flag8 then
					if flag2 then
						hotbarState.SpamUntil = os.clock() + 0.2
					end

					local now2 = stuckSince or os.clock()
					if os.clock() - now2 > 8 then
						droneCooldowns[drone.Id] = os.clock() + 30
						return false
					end
					local flag9 = false

					if flag2 then
						flag9 = swapAndSwing()
					end

					if flag9 or not flag2 and swingOnce() then
						str = string.format("Smashing %s  %d HP", huntDroneRecord.Tier ~= "" and huntDroneRecord.Tier or "drone", math.max(0, tonumber(huntDroneRecord.Health) or 0))
						stuckSince = now2
					elseif not flag4 then
						str = "No bat found, get any bat to smash drones"
						flag4 = true
						stuckSince = now2
					else
						stuckSince = now2
					end
				else
					str = "Flying to a drone"
				end

				local wait = task.wait
				local flag9 = false

				if flag2 then
					flag9 = flag8
				end

				wait(flag9 and 0.03 or 0.1)
			end

			return false
		end

		local function searchForDrones(isCancelled)
			for _, waypoint in ipairs(droneWaypoints) do
				if isCancelled() then
					return false
				end
				str = "Looking for drones"
				startTracking(waypoint)
				local searchDeadline = os.clock() + 12

				while os.clock() < searchDeadline and not isCancelled() do
					syncDronesFromVisuals()
					if #listHuntableDrones() > 0 then
						return true
					end

					if saeApi.DistanceTo(waypoint) < 8 then
						break
					end
					task.wait(0.2)
				end
			end

			return #listHuntableDrones() > 0
		end

		local function shouldCollectEgg()
			local serverTimeNow = workspace:GetServerTimeNow()
			local isEventActive, eventPartCount = getWindowStatus()
			if isEventActive and eventPartCount and eventPartCount < 25 then
				return next(dropRecords) ~= nil
			end

			for _, eggRecord in pairs(dropRecords) do
				if eggRecord.Kind == "Part" or eggRecord.ExpiresAt and eggRecord.ExpiresAt - serverTimeNow < 30 then
					return true
				end
			end

			return false
		end

		local lastWindowIndex = nil

		local function getWindowIndex()
			local window = type(snapshot) == "table" and snapshot.Window or nil
			return type(window) == "table" and window.Index or nil
		end

		local function runDroneHunt(shouldAbort)
			local flag4 = lastWindowIndex ~= nil and lastWindowIndex == getWindowIndex()

			while not shouldAbort() do
				RunService.Heartbeat:Wait()
				if shouldAbort() then
					break
				end
				syncDronesFromVisuals()

				if shouldCollectEgg() then
					collectDrops(shouldAbort)
				end

				if isOutsideBase() then
					stopTracking()
					if not leaveBaseSafely(shouldAbort) then
						break
					end
				end

				local targetRecord = pickTargetDrone()

				if not targetRecord and next(dropRecords) ~= nil then
					collectDrops(shouldAbort)
					syncDronesFromVisuals()
					targetRecord = pickTargetDrone()
				end

				if not targetRecord then
					if not getWindowStatus() or flag4 then
						break
					end
					lastWindowIndex = getWindowIndex()
					flag4 = true
					if not searchForDrones(shouldAbort) then
						break
					end
					continue
				end

				local position = getDronePosition(targetRecord) or targetRecord.Position
				local flag5 = getRootPart()
				local magnitude = flag5 and (flag5.Position - position).Magnitude or 0
				flag5 = movementMode == "Teleport" and flag5

				if flag5 then
					flag5 = not (isOutsideBase() and not isOutsideBase(position))
				end

				if flag5 then
					if magnitude > teleportMinDistance and magnitude <= teleportMaxDistance and os.clock() >= teleportReadyAt and os.clock() - lastTeleportAt >= teleportCooldown then
						lastTeleportAt = os.clock()
						local vector = Vector3.new
						local flag6 = false

						if flag2 then
							flag6 = 16
						end

						local teleportPos = position + vector(0, -1, flag6 or 5)
						startTracking(teleportPos, position)
						local rootPart = getRootPart()

						if rootPart then
							str = "Teleporting to the next drone"

							pcall(function()
								rootPart.CFrame = CFrame.lookAt(teleportPos, Vector3.new(position.X, teleportPos.Y, position.Z))
								rootPart.AssemblyLinearVelocity = Vector3.zero
								rootPart.AssemblyAngularVelocity = Vector3.zero
							end)

							local settleDeadline = os.clock() + 0.8

							while true do
								if os.clock() < settleDeadline and not shouldAbort() then
									local currentRootPart = getRootPart()

									if currentRootPart and (currentRootPart.Position - teleportPos).Magnitude > 40 then
										teleportReadyAt = os.clock() + 30
										str = "Teleport pulled back, tweening"
										break
									else
										RunService.Heartbeat:Wait()
										continue
									end
								end

								break
							end
						end
					end
				end

				huntDrone(targetRecord, shouldAbort)
			end

			collectDrops(shouldAbort)
			stopTracking()
		end

		local lostPartNames2 = { LostPart1 = "Mechanical Gear", LostPart2 = "Wiring Harness" }

		saeApi.ScrambleLostPart = function(lostPartKey)
			return hasLostPart(getState(), lostPartKey)
		end

		legacyScrambleSlot = nil

		buildLostPartsStatus = function()
			local scrambleEventData = getState()
			if not scrambleEventData then
				return "Lost Parts: no event data"
			end
			local drScrambleEvent = workspace:FindFirstChild("DrScrambleEvent")
			local lostPartStatuses = {}
			local onMapCount = 0
			local collectedCount = 0

			for _, lostPartId in ipairs(lostPartNames) do
				local partInstance = drScrambleEvent and drScrambleEvent:FindFirstChild(lostPartId)

				if partInstance then
					onMapCount += 1
				end

				if hasLostPart(scrambleEventData, lostPartId) then
					collectedCount += 1
				elseif partInstance then
					local ok, result = pcall(partInstance.GetPivot, partInstance)
					ok = ok and saeApi.DistanceTo(result.Position) or nil
					lostPartStatuses[#lostPartStatuses + 1] = ok and string.format("%s %d studs", lostPartNames2[lostPartId], math.floor(ok)) or lostPartNames2[lostPartId]
				else
					lostPartStatuses[#lostPartStatuses + 1] = lostPartNames2[lostPartId] .. " not on map"
				end
			end

			local str3 = string.format("Lost Parts on map %d/2  -  Collected %d/2", onMapCount, collectedCount)
			local str4

			if #lostPartStatuses > 0 then
				str4 = str3 .. "  -  " .. table.concat(lostPartStatuses, "  -  ")
			else
				str4 = str3
			end

			return str4
		end

		local function leaveSecretCave(shouldCancel)
			if not isInSecretZone() then
				return true
			end
			local Exit = findSecretPrompt("Exit")
			local exitPoint = resolvePosition(Exit, nil)
			if not exitPoint then
				return false
			end
			str = "Leaving the Secret Cave"
			if not flyTo(exitPoint, shouldCancel, 4) then
				return false
			end

			for i = 1, 4 do
				if shouldCancel() then
					return false
				end
				firePrompt(Exit or findSecretPrompt("Exit"))
				local caveWaitUntil = os.clock() + 1.5

				while os.clock() < caveWaitUntil and isInSecretZone() do
					RunService.Heartbeat:Wait()
				end

				if not isInSecretZone() then
					return true
				end
			end

			return not isInSecretZone()
		end

		local function isNightOrSealed()
			return saeApi.IsNight() or saeApi.WallSealed()
		end

		local function waitForWallDrop(stopCheck)
			if not isNightOrSealed() then
				return true
			end
			stopTracking()

			while isNightOrSealed() and not stopCheck() do
				str = saeApi.IsNight() and "Night, waiting for the wall to drop" or "Waiting for the wall to drop"
				RunService.Heartbeat:Wait()
			end

			return not stopCheck()
		end

		shouldHuntScramble = function()
			if not saeApi.Toggle(nil, false) or not isEventRunning() then
				return false
			end

			if eventLatch.Ended then
				return false
			end

			if getWindowStatus() then
				return true
			end
			syncDronesFromVisuals()
			return #listHuntableDrones() > 0 or next(dropRecords) ~= nil
		end

		needsScrambleObjectives = function()
			local scrambleEvent = getState()
			if not scrambleEvent or scrambleEvent.Completed == true or not isEventRunning() then
				return false
			end
			local num = tonumber(scrambleEvent.TotalParts)

			if not num then
				num = countLostParts(scrambleEvent) + (tonumber(scrambleEvent.DroneParts) or 0)
			end

			local flag4 = saeApi.Toggle(nil, false)

			if flag4 then
				local partGoalCount = #lostPartNames
				flag4 = countLostParts(scrambleEvent) < partGoalCount
			end

			local flag5 = saeApi.Toggle(nil, false) and (num >= 5 or scrambleEvent.Discovered ~= true)
			return flag4 or flag5
		end

		runScrambleHunt = function(runId)
			local function isScrambleRunStale()
				return runId ~= huntGeneration or saeApi.Movement.Owner ~= "scramble"
			end

			local function shouldStopScramble()
				return isScrambleRunStale() or not shouldHuntScramble() or isNightOrSealed()
			end

			while true do
				if shouldHuntScramble() and not isScrambleRunStale() then
					if waitForWallDrop(isScrambleRunStale) then
						pcall(runDroneHunt, shouldStopScramble)
						if isNightOrSealed() then
							continue
						end
					end
				end

				break
			end

			stopTracking()
			if isScrambleRunStale() or shouldHuntScramble() then
				return
			end

			if not needsScrambleObjectives() then
				returnToBase(isScrambleRunStale)
				str = ""
				return
			end

			if not waitForWallDrop(isScrambleRunStale) then
				return
			end
			getSnapshot(true)
			local scrambleData = getState()
			if not scrambleData then
				return
			end

			if not needsScrambleObjectives() then
				str = ""
				return
			end

			if saeApi.Toggle(nil, false) and scrambleData.Discovered ~= true then
				pcall(discoverExperiment, isScrambleRunStale)
			end

			if saeApi.Toggle(nil, false) then
				pcall(collectLostParts, function()
					return isScrambleRunStale() or not saeApi.Toggle(nil, false) or shouldHuntScramble() or isNightOrSealed()
				end)
			end

			if saeApi.Toggle(nil, false) then
				pcall(openVault, function()
					return isScrambleRunStale() or not saeApi.Toggle(nil, false) or shouldHuntScramble() or isNightOrSealed()
				end)
			end

			if isInSecretZone() and not isScrambleRunStale() then
				pcall(leaveSecretCave, isScrambleRunStale)
			end

			if not isInSecretZone() and not shouldHuntScramble() then
				pcall(returnToBase, isScrambleRunStale)
			end
		end
	end

	local leaveTreadmill

	leaveTreadmill = function(cancelToken)
		if not (saeApi.Treadmill.Riding or saeApi.OnBelt()) then
			return true
		end

		for i = 1, 3 do
			if cancelToken() then
				return false
			end
			str = "Jumping off the treadmill"
			saeApi.Treadmill.Riding = false
			task.spawn(saeApi.LeaveBelt)
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")

			if humanoid then
				pcall(function()
					humanoid.Sit = false
					humanoid.Jump = true
					humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				end)
			end

			local rootPartA = getRootPart()

			if rootPartA then
				local position = rootPartA.Position
				local jumpTargetPos = position + Vector3.new(0, 18, 0)
				local now = os.clock()

				while true do
					RunService.Heartbeat:Wait()
					local rootPartB = getRootPart()

					if not rootPartB then
						break
					else
						local lerpAlpha = math.min(1, (os.clock() - now) / 0.25)

						pcall(function()
							local rotation = rootPartB.CFrame.Rotation
							rootPartB.CFrame = CFrame.new(position:Lerp(jumpTargetPos, lerpAlpha)) * rotation
							rootPartB.AssemblyLinearVelocity = Vector3.zero
							rootPartB.AssemblyAngularVelocity = Vector3.zero
						end)

						if not (lerpAlpha >= 1) then
							continue
						end
						break
					end
				end
			end

			if not (saeApi.Treadmill.Riding or saeApi.OnBelt()) then
				return true
			end
		end

		return not saeApi.OnBelt()
	end

	do
		local priorityLabels = { "Highest Value", "Best Rarity", "Biggest Size" }
		local statusColors = { idle = "#8C93A6", work = "#FFC857", good = "#57E08A", stop = "#FF6B6B" }
		local reachRadius = 6

		local mutationState = {
			Handle = nil,
			BuyHandle = nil,
			Loop = 0,
			MinRarity = 0,
			MinIncome = 0,
			Priority = priorityLabels[1],
			SkipMutated = true,
			Targets = {},
			Cooldown = 0,
			Status = "Idle",
			State = "idle",
			Detail = "Turn it on to start applying Scrambled",
			RarityColor = "#FFFFFF",
			Icon = "",
			Ui = { Accent = nil, Card = nil, Egg = nil, Icon = nil, Meta = nil, Title = nil },
			Row = nil,
			Left = 0,
			Pen = 0,
			Match = 0,
			Tries = 0,
			Hits = 0,
			Locked = nil,
			Short = false,
			EggOptions = {},
			EggCategory = {},
		}

		local directory = tbl.Assets and tbl.Assets.Directory
		local directoryEntries = {}

		if type(directory) == "table" then
			for k, directoryEntry in pairs(directory) do
				local rarity = type(directoryEntry) == "table" and directoryEntry.Rarity or nil
				local flag4 = type(rarity) == "table"

				if flag4 then
					flag4 = tonumber(rarity.RarityNumber or rarity.Rank)
				end

				local rarityNumber = flag4 or nil

				if rarityNumber then
					table.insert(directoryEntries, {
						Category = tostring(k),
						Name = tostring(directoryEntry.DisplayName or k),
						Rarity = rarityNumber,
						RarityName = tostring(rarity.DisplayName or rarity._id or rarityNumber),
					})
				end
			end
		end

		table.sort(directoryEntries, function(eggA, eggB)
			if eggA.Rarity ~= eggB.Rarity then
				return eggA.Rarity > eggB.Rarity
			end
			return eggA.Name < eggB.Name
		end)

		for _, sortedEgg in ipairs(directoryEntries) do
			local str3 = string.format("%s [%s]", sortedEgg.Name, sortedEgg.RarityName)

			if mutationState.EggCategory[str3] then
				str3 = string.format("%s [%s] (%s)", sortedEgg.Name, sortedEgg.RarityName, sortedEgg.Category)
			end

			table.insert(mutationState.EggOptions, str3)
			mutationState.EggCategory[str3] = sortedEgg.Category
		end

		local function findAssetDirectory(categoryId)
			local directory2 = tbl.Assets and tbl.Assets.Directory
			return type(directory2) == "table" and directory2[tostring(categoryId)] or nil
		end

		local function rarityOf(eggInfo)
			local assetEntry = findAssetDirectory(eggInfo.AssetCategory)
			local rarity = type(assetEntry) == "table" and assetEntry.Rarity or nil
			local flag4 = type(rarity) == "table"

			if flag4 then
				flag4 = tonumber(rarity.RarityNumber or rarity.Rank)
			end

			return flag4 or 0
		end

		local function incomeOf(egg)
			local assetInfo = findAssetDirectory(egg.AssetCategory)
			local earningRate = type(assetInfo) == "table" and tonumber(assetInfo.EarningRate) or 0
			local assetScale = tonumber(egg.AssetScale) or 0
			if earningRate <= 0 or assetScale <= 0 then
				return 0
			end
			return earningRate * (assetScale > 5 and (assetScale / 5) ^ 1.2 * 19.637875755794113 or assetScale ^ 1.85)
		end

		local function isScrambled(eggTable)
			if tostring(eggTable.BaseMutation or "") == "Scrambled" then
				return true
			end

			if type(eggTable.Mutations) == "table" then
				for k, mutation in pairs(eggTable.Mutations) do
					if type(mutation) == "string" and mutation == "Scrambled" then
						return true
					end

					if type(k) == "string" and k == "Scrambled" and mutation ~= false then
						return true
					end
				end
			end

			return false
		end

		local function readOwnerEggs()
			local eggState = tbl.EggState
			if type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
				return {}
			end
			local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
			if not ok or type(result) ~= "table" then
				return {}
			end
			local ownerEggs = {}

			for k, eggObj in pairs(result) do
				if type(eggObj) == "table" and eggObj.Placement ~= nil then
					k = eggObj.Uid or k
					eggObj.Uid = k
					ownerEggs[#ownerEggs + 1] = eggObj
				end
			end

			return ownerEggs
		end

		local function getEggPosition(eggInstance)
			eggInstance = eggInstance and eggInstance.Uid

			if eggInstance then
				local areaEggSlotsClient = workspace:FindFirstChild("AreaEggSlotsClient")
				areaEggSlotsClient = areaEggSlotsClient and areaEggSlotsClient:FindFirstChild(eggInstance)

				if areaEggSlotsClient then
					local ok, result = pcall(function()
						return areaEggSlotsClient:GetPivot().Position
					end)

					if ok and typeof(result) == "Vector3" then
						return result
					end
				end
			end

			if type(saeApi.PenAnchor) == "function" then
				local ok, result = pcall(saeApi.PenAnchor)
				if ok and typeof(result) == "Vector3" then
					return result
				end
			end

			return nil
		end

		local function moveToEgg(eggTarget, loopToken)
			local eggPos = getEggPosition(eggTarget)
			if eggPos == nil then
				return true
			end

			if saeApi.DistanceTo(eggPos) <= reachRadius then
				return true
			end

			local function shouldKeepFlying()
				if loopToken ~= mutationState.Loop or not saeApi.Toggle(mutationState.Handle, false) then
					return true
				end

				if saeApi.Movement.PlaceWanted == true then
					return true
				end
				return saeApi.Movement.ScrambleWanted == true or saeApi.Steal.Wanted == true
			end

			if saeApi.Treadmill.Riding or saeApi.OnBelt() then
				saeApi.ExitBelt()
			end

			saeApi.HoldBelt()
			local ok, result = pcall(saeApi.FlyTo, eggPos + Vector3.new(0, 3, 0), shouldKeepFlying, "mutation")
			saeApi.ReleaseBelt()
			saeApi.LeaveBelt()
			result = ok and result

			if result then
				local arrivalRadius = reachRadius + 4
				result = saeApi.DistanceTo(eggPos) <= arrivalRadius
			end

			return result
		end

		local eggSource = findScramblerTool

		local function toolUses(toolItem)
			if not toolItem then
				return 0
			end
			local num = tonumber(toolItem:GetAttribute("Uses"))
			if num ~= nil then
				return num
			end
			local usesMatch = string.match(toolItem.Name, "%[X(%d+)%]")
			return tonumber(usesMatch) or 1
		end

		local function currentEgg()
			local activeTool = eggSource()
			if not activeTool then
				return nil, 0
			end
			local toolUsesCount = toolUses(activeTool)
			if toolUsesCount <= 0 then
				return nil, 0
			end
			return activeTool, toolUsesCount
		end

		mutationState.Grip = function(toolToGrip)
			local character = localPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not character or not humanoid or not toolToGrip or toolToGrip.Parent == nil then
				return false
			end

			if toolToGrip.Parent ~= character then
				pcall(function()
					humanoid:EquipTool(toolToGrip)
				end)

				if toolToGrip.Parent ~= character then
					pcall(function()
						toolToGrip.Parent = character
					end)
				end

				task.wait(0.2)
			end

			return toolToGrip.Parent == character
		end

		local function tryBuyScrambled()
			if not saeApi.Toggle(mutationState.BuyHandle, false) or flag3 then
				return false
			end
			flag3 = true
			local flag4 = false

			local ok, result = pcall(function()
				flag4 = mutationState.Purchase()
			end)

			flag3 = false

			if not ok then
				mutationState.Status = "Buy failed: " .. tostring(result)
			end

			return flag4
		end

		mutationState.Purchase = function()
			local boughtCount = 0
			local short = false

			for i = 1, 10 do
				local flag4 = boughtCount == 0 and getSnapshot(true) or snapshot
				local eventSnapshot = getState()

				if not (type(flag4) ~= "table" or type(eventSnapshot) ~= "table") then
					local shopIter, shopState, shopControl = ipairs(type(flag4.Shop) == "table" and flag4.Shop or {})
					local mutationConsumable = nil

					for _, shopItem in shopIter, shopState, shopControl do
						if type(shopItem) == "table" and shopItem.Id == "MutationConsumable" then
							mutationConsumable = shopItem
						end
					end

					if mutationConsumable then
						local num = tonumber(mutationConsumable.PurchaseLimit)

						if not (num and countShopPurchases(eventSnapshot, mutationConsumable) >= num) then
							local huge = tonumber(mutationConsumable.Price) or math.huge

							if (tonumber(eventSnapshot.Samples) or 0) - huge < samplesReserve then
								short = true

								if boughtCount == 0 then
									mutationState.Status = "Need " .. tostring(math.floor(huge)) .. " Samples"
								end

								break
							else
								local Shop = requestRemote("Shop", mutationConsumable.Id, { Quote = mutationConsumable.Quote, Sequence = tonumber(eventSnapshot.ShopSequence) or 0 })

								if not (type(Shop) ~= "table" or Shop.Ok ~= true) then
									boughtCount += 1
									task.wait(0.4)
									continue
								end
							end
						end
					end
				end

				break
			end

			if boughtCount > 0 then
				mutationState.Status = string.format("Bought %d Scrambled", boughtCount)
				mutationState.Short = short
				return true
			end

			mutationState.Short = short
			return false
		end

		local function pickBestEgg()
			local pen = 0
			local match = 0
			local bestScore = -1
			local bestEgg = nil

			for _, ownedEgg in ipairs(readOwnerEggs()) do
				pen += 1
				local skipMutated = mutationState.SkipMutated and isScrambled(ownedEgg)
				local flag4 = false

				if skipMutated then
					flag4 = true
				end

				local flag5 = not flag4

				if flag5 then
					local minRarity = mutationState.MinRarity
					flag5 = rarityOf(ownedEgg) < minRarity
				end

				if flag5 then
					flag4 = true
				end

				local flag6 = not flag4 and mutationState.MinIncome > 0

				if flag6 then
					local minIncome = mutationState.MinIncome
					flag6 = incomeOf(ownedEgg) < minIncome
				end

				if flag6 then
					flag4 = true
				end

				if not flag4 and next(mutationState.Targets) ~= nil and mutationState.Targets[tostring(ownedEgg.AssetCategory)] ~= true then
					flag4 = true
				end

				if not flag4 then
					match += 1
					local eggScore

					if mutationState.Priority == priorityLabels[2] then
						eggScore = rarityOf(ownedEgg) * 1000 + (tonumber(ownedEgg.AssetScale) or 0)
					elseif mutationState.Priority == priorityLabels[3] then
						eggScore = tonumber(ownedEgg.AssetScale) or 0
					else
						eggScore = incomeOf(ownedEgg)
					end

					local flag7 = eggScore > bestScore

					if not flag7 and bestEgg ~= nil and eggScore == bestScore and ownedEgg.Uid == mutationState.Locked then
						bestScore = eggScore
						bestEgg = ownedEgg
					elseif flag7 then
						bestScore = eggScore
						bestEgg = ownedEgg
					end
				end
			end

			local stateRef = mutationState
			mutationState.Pen = pen
			stateRef.Match = match
			return bestEgg
		end

		local function colorToHex(color8)
			if typeof(color8) ~= "Color3" then
				return "#FFFFFF"
			end
			return string.format("#%02X%02X%02X", math.floor(color8.R * 255 + 0.5), math.floor(color8.G * 255 + 0.5), math.floor(color8.B * 255 + 0.5))
		end

		local function boostColor(hexString)
			local ok, result = pcall(Color3.fromHex, hexString)
			if not ok or typeof(result) ~= "Color3" then
				return hexString
			end
			local hue, saturation, brightness = result:ToHSV()
			return colorToHex(Color3.fromHSV(hue, math.min(saturation, 0.78), math.max(brightness, 0.82)))
		end

		local function iconOf(eggEntry)
			local assetData = findAssetDirectory(eggEntry and eggEntry.AssetCategory)
			local icon = type(assetData) == "table" and assetData.Icon or nil
			if icon == nil then
				return ""
			end

			if tonumber(icon) then
				return "rbxassetid://" .. tostring(icon)
			end
			return tostring(icon)
		end

		local function rarityInfoOf(eggEntry2)
			local assetData2 = findAssetDirectory(eggEntry2 and eggEntry2.AssetCategory)
			local rarity = type(assetData2) == "table" and assetData2.Rarity or nil
			local flag4 = type(rarity) == "table"

			if flag4 then
				flag4 = tostring(rarity.DisplayName or rarity._id or "")
			end

			flag4 = flag4 or ""
			local packedColors = table.pack(boostColor(colorToHex(type(rarity) == "table" and rarity.Color or nil)))
			return flag4, table.unpack(packedColors, 1, packedColors.n)
		end

		local function nameOf(eggEntry3)
			if type(eggEntry3) ~= "table" then
				return "No egg selected"
			end
			local assetData3 = findAssetDirectory(eggEntry3.AssetCategory)
			local flag4 = type(assetData3) == "table"

			if flag4 then
				flag4 = tostring(assetData3.DisplayName or eggEntry3.AssetCategory)
			end

			return flag4 or tostring(eggEntry3.AssetCategory)
		end

		local function refreshMutationUi()
			local idle = statusColors[mutationState.State] or statusColors.idle

			if mutationState.Ui.Accent and type(mutationState.Ui.Accent.Set) == "function" then
				mutationState.Ui.Accent.Set({ Background = idle })
			end

			if mutationState.Ui.Title and type(mutationState.Ui.Title.Set) == "function" then
				mutationState.Ui.Title.Set({ Text = mutationState.Status, Color = idle })
			end

			if mutationState.Ui.Egg and type(mutationState.Ui.Egg.Set) == "function" then
				mutationState.Ui.Egg.Set({ Text = mutationState.Detail, Color = mutationState.RarityColor })
			end

			if mutationState.Ui.Meta and type(mutationState.Ui.Meta.Set) == "function" then
				mutationState.Ui.Meta.Set({
					Text = string.format("Charges %d  Eggs %d/%d  Tries %d  Applied %d", mutationState.Left, mutationState.Match, mutationState.Pen, mutationState.Tries, mutationState.Hits),
				})
			end

			if mutationState.Ui.Icon and type(mutationState.Ui.Icon.Set) == "function" then
				mutationState.Ui.Icon.Set({ Visible = mutationState.Icon ~= "", Image = mutationState.Icon, StrokeColor = mutationState.RarityColor })
			end

			if mutationState.Row and type(mutationState.Row.Set) == "function" then
				pcall(mutationState.Row.Set, mutationState.Row, mutationState.Status .. "  -  " .. mutationState.Detail)
			end
		end

		local function updateEggDetail(eggEntry4)
			if type(eggEntry4) ~= "table" then
				mutationState.Detail = "No egg matches the filters"
				mutationState.RarityColor = "#C7CBD6"
				mutationState.Icon = ""
				return
			end

			local rarityName, rarityHex = rarityInfoOf(eggEntry4)
			local eggScale = tonumber(eggEntry4.AssetScale) or 0
			mutationState.Detail = string.format("%s   %.2f kg", nameOf(eggEntry4), eggScale)

			if rarityName ~= "" then
				mutationState.Detail = mutationState.Detail .. "   " .. string.upper(rarityName)
			end

			mutationState.RarityColor = rarityHex
			mutationState.Icon = iconOf(eggEntry4)
		end

		mutationState.Apply = function(applyEgg, toolInstance)
			if not mutationState.Grip(toolInstance) then
				mutationState.State = "work"
				mutationState.Status = "Could not hold Scrambled"
				mutationState.Cooldown = os.clock() + 2
				return false
			end

			local packages = ReplicatedStorage:FindFirstChild("Packages")
			packages = packages and packages:FindFirstChild("Networking")
			local rfBossMasteryAskUseMutationConsu = packages and packages:FindFirstChild("RF/BossMastery/AskUseMutationConsumable")

			if not rfBossMasteryAskUseMutationConsu or not rfBossMasteryAskUseMutationConsu:IsA("RemoteFunction") then
				mutationState.State = "stop"
				mutationState.Status = "Mutation remote is missing"
				mutationState.Cooldown = os.clock() + 10
				return false
			end

			mutationState.State = "work"
			mutationState.Status = "Applying Scrambled"
			mutationState.Tries = mutationState.Tries + 1

			local ok, result = pcall(function()
				return rfBossMasteryAskUseMutationConsu:InvokeServer(applyEgg.Uid)
			end)

			if not ok or type(result) ~= "table" then
				mutationState.Cooldown = os.clock() + 10
				return false
			end

			if result.Success == true then
				mutationState.Status = "Scrambled applied"
				mutationState.Locked = nil
				mutationState.State = "good"
				mutationState.Hits = mutationState.Hits + 1
				return true
			end

			local str3 = tostring(result.Message or "")
			local messageLower = string.lower(str3)
			mutationState.Status = str3 ~= "" and str3 or "Try failed"
			mutationState.State = "work"

			if string.find(messageLower, "not found") or string.find(messageLower, "invalid") then
				mutationState.Locked = nil
				mutationState.Cooldown = os.clock() + 3
				return false
			end

			return true
		end

		mutationState.Settle = function()
			local settleUntil = os.clock() + 3

			while os.clock() < settleUntil do
				if saeApi.Grounded() then
					return
				end
				RunService.Heartbeat:Wait()
			end
		end

		mutationState.Over = function(overToken)
			if overToken ~= mutationState.Loop or not saeApi.Toggle(mutationState.Handle, false) then
				return true
			end

			if saeApi.Movement.PlaceWanted == true then
				return true
			end
			return saeApi.Movement.ScrambleWanted == true or saeApi.Steal.Wanted == true
		end

		mutationState.Idle = function(status, detail, cooldownSecs)
			mutationState.State = "idle"
			mutationState.Status = status
			mutationState.Left = 0
			mutationState.Detail = detail
			mutationState.RarityColor = "#C7CBD6"
			mutationState.Icon = ""
			mutationState.Cooldown = os.clock() + (cooldownSecs or 5)
		end

		local function runMutationLoop(mutationToken)
			if saeApi.Movement.ScrambleWanted == true or saeApi.Steal.Wanted == true then
				mutationState.State = "work"
				mutationState.Status = saeApi.Movement.ScrambleWanted == true and "Drone hunt goes first" or "Auto Steal goes first"
				mutationState.Cooldown = os.clock() + 2
				return
			end

			local cooldown = mutationState.Cooldown
			if os.clock() < cooldown then
				return
			end
			local activeEgg, remainingUses = currentEgg()

			if not activeEgg then
				pcall(pickBestEgg)
				if tryBuyScrambled() then
					mutationState.Cooldown = os.clock() + 0.5
					return
				end

				if mutationState.Short then
					mutationState.Idle("Out of Samples, waiting for more", "Hunt drones to earn Samples", 10)
					return
				end

				if not string.find(mutationState.Status, "Samples", 1, true) then
					mutationState.Status = "Need a Scrambled consumable"
				end

				mutationState.Idle(mutationState.Status, "Buy Scrambled from the event shop", 5)
				return
			end

			mutationState.Left = remainingUses
			local chosenEgg = pickBestEgg()

			if not chosenEgg or not chosenEgg.Uid then
				mutationState.State = "stop"
				mutationState.Status = "Waiting"
				updateEggDetail(nil)
				return
			end

			if saeApi.Movement.PlaceWanted == true then
				mutationState.State = "work"
				mutationState.Status = "Auto Place goes first"
				mutationState.Cooldown = os.clock() + 2
				return
			end

			if not saeApi.ClaimMovement("mutation") then
				mutationState.State = "work"
				mutationState.Status = "Waiting for " .. tostring(saeApi.Movement.Owner or "movement")
				mutationState.Cooldown = os.clock() + 2
				return
			end

			saeApi.Movement.MutationWanted = true

			local ok, result = pcall(function()
				while not mutationState.Over(mutationToken) do
					local activeEgg2, remainingUses2 = currentEgg()

					if activeEgg2 then
						mutationState.Left = remainingUses2
						local chosenEgg2 = pickBestEgg()

						if not chosenEgg2 or not chosenEgg2.Uid then
							mutationState.State = "stop"
							mutationState.Status = "Waiting"
							updateEggDetail(nil)
							break
						else
							if chosenEgg2.Uid ~= mutationState.Locked then
								mutationState.Locked = chosenEgg2.Uid
								mutationState.Status = "New target picked"
							end

							updateEggDetail(chosenEgg2)

							if not moveToEgg(chosenEgg2, mutationToken) then
								mutationState.State = "work"
								mutationState.Status = "Could not reach the egg"
								mutationState.Cooldown = os.clock() + 3
								break
							elseif not mutationState.Over(mutationToken) then
								if mutationState.Apply(chosenEgg2, activeEgg2) then
									pcall(refreshMutationUi)
									task.wait(0.35)
									continue
								end
							end
						end
					end

					break
				end
			end)

			if not ok then
				mutationState.Status = "Stopped: " .. tostring(result)
				mutationState.State = "work"
				mutationState.Cooldown = os.clock() + 3
			end

			mutationState.Settle()
			saeApi.Movement.MutationWanted = false
			saeApi.ReleaseMovement("mutation")
		end

		mutationState.Handle = scrambleLabSection:CreateToggle({
			Name = "Auto Use Scrambled Mutation",
			Default = false,
			Callback = function(toggleState)
				mutationState.Loop = mutationState.Loop + 1
				saeApi.Movement.MutationWanted = false
				saeApi.ReleaseMovement("mutation")
				if toggleState ~= true then
					return
				end
				local loop = mutationState.Loop

				task.spawn(function()
					while loop == mutationState.Loop and saeApi.Toggle(mutationState.Handle, false) do
						pcall(runMutationLoop, loop)
						pcall(refreshMutationUi)
						task.wait(mutationState.State == "idle" and 3 or 1)
					end
				end)
			end,
		})

		if type(scrambleLabSection.CreateCanvas) == "function" then
			local statusCanvas = scrambleLabSection:CreateCanvas({
				Name = "Scrambled Status",
				ShowTitle = false,
				Layout = "free",
				SubOf = mutationState.Handle,
				Style = {
					TextScale = 1,
					LineHeight = 1.1,
					MinLines = 4,
					MaxLines = 4,
					AutoHeight = true,
					BackgroundTransparency = 0.35,
					TextColor = Color3.fromRGB(255, 255, 255),
					TextStrokeTransparency = 0.7,
				},
				Build = function(canvas)
					mutationState.Ui.Card = canvas:Frame({
						X = 0,
						Y = 0,
						Width = 1,
						Height = 3.6,
						Corner = 0.3,
						Background = "#151821",
						BackgroundTransparency = 0.25,
					})

					mutationState.Ui.Accent = canvas:Frame({
						Parent = mutationState.Ui.Card,
						X = 0.08,
						Y = 0.18,
						Width = 0.16,
						Height = 3.24,
						Corner = 0.2,
						Background = statusColors.idle,
					})

					mutationState.Ui.Icon = canvas:Image({
						Parent = mutationState.Ui.Card,
						X = 0.42,
						Y = 0.3,
						Width = 3,
						Height = 3,
						Corner = 0.3,
						Background = "#242938",
						BackgroundTransparency = 0.1,
						StrokeThickness = 0.06,
						StrokeTransparency = 0,
						Visible = false,
					})

					mutationState.Ui.Title = canvas:Text({
						Parent = mutationState.Ui.Card,
						X = 3.7,
						Y = 0.32,
						Width = 1,
						Height = 1.05,
						Scale = 1.16,
						Wrap = false,
						Text = mutationState.Status,
						Color = statusColors.idle,
						TextStrokeTransparency = 1,
					})

					mutationState.Ui.Egg = canvas:Text({
						Parent = mutationState.Ui.Card,
						X = 3.7,
						Y = 1.42,
						Width = 1,
						Height = 1,
						Scale = 1,
						Wrap = false,
						Text = mutationState.Detail,
						Color = "#FFFFFF",
						TextStrokeTransparency = 1,
					})

					mutationState.Ui.Meta = canvas:Text({
						Parent = mutationState.Ui.Card,
						X = 3.7,
						Y = 2.42,
						Width = 1,
						Height = 0.9,
						Scale = 0.86,
						Wrap = false,
						Text = "Charges 0  Eggs 0/0  Tries 0  Applied 0",
						Color = "#AEB4C6",
						TextStrokeTransparency = 1,
					})

					refreshMutationUi()
				end,
			})

			addCleanup(function()
				pcall(function()
					statusCanvas:Destroy()
				end)
			end)
		else
			mutationState.Row = scrambleLabSection:CreateText({ Name = "Scrambled Status", Text = "Idle", SubOf = mutationState.Handle })
		end

		scrambleLabSection:CreateDropdown({
			Name = "Mutation Min Rarity",
			Note = "Only eggs of this rarity and above are used",
			Options = minRarityOptions,
			Default = minRarityOptions[1],
			SubOf = mutationState.Handle,
			Callback = function(selectedRarity)
				mutationState.MinRarity = rarityNumberByName[selectedRarity] or 0
			end,
		})

		local unitMultipliers = {
			["K/s"] = { Min = 0, Max = 1000, Mult = 1000 },
			["M/s"] = { Min = 0, Max = 1000, Mult = 1000000 },
			["B/s"] = { Min = 0, Max = 100, Mult = 1e9 },
		}

		local incomeSlider = { Slider = nil, Value = 0, Unit = "M/s" }

		local function setMinIncome(rawValue, unitName)
			if rawValue ~= nil then
				incomeSlider.Value = math.max(0, math.floor(tonumber(rawValue) or incomeSlider.Value))
			end

			if unitName ~= nil then
				incomeSlider.Unit = tostring(unitName)
			end

			mutationState.MinIncome = incomeSlider.Value * (unitMultipliers[incomeSlider.Unit] or unitMultipliers["M/s"]).Mult
		end

		incomeSlider.Slider = createValueSlider(scrambleLabSection, {
			Name = "Min Mutation Value",
			Note = "Skip eggs worth less than this (0 = off)",
			SubOf = mutationState.Handle,
			Legacy = "Mutation Min Value",
			SectionName = "Dr Scramble Event",
			OnRaw = function(rawSliderValue)
				setMinIncome(math.floor(rawSliderValue / 1000), "K/s")
			end,
		})

		scrambleLabSection:CreateDropdown({
			Name = "Mutation Priority",
			Note = "Which egg gets the consumable first",
			Options = priorityLabels,
			Default = priorityLabels[1],
			SubOf = mutationState.Handle,
			Callback = function(priorityValue)
				mutationState.Priority = tostring(priorityValue)
			end,
		})

		fixNoneLabel(scrambleLabSection:CreateMultiDropdown({
			Name = "Mutation Target Eggs",
			Note = "Only use the consumable on these eggs (empty = all)",
			Options = mutationState.EggOptions,
			Default = {},
			SubOf = mutationState.Handle,
			Callback = function(targetSelection)
				local targets = {}

				if type(targetSelection) == "table" then
					for k, targetValue in pairs(targetSelection) do
						k = targetValue == true and type(k) == "string" and k or type(targetValue) == "string" and targetValue
						local targetKey = k or nil

						if targetKey and mutationState.EggCategory[targetKey] then
							targets[mutationState.EggCategory[targetKey]] = true
						end
					end
				end

				mutationState.Targets = targets
			end,
		}))

		mutationState.BuyHandle = scrambleLabSection:CreateToggle({
			Name = "Auto Buy Scrambled",
			Note = "Buy another Scrambled from the event shop when you run out",
			Default = false,
			SubOf = mutationState.Handle,
			Callback = function()
				mutationState.Cooldown = 0
			end,
		})

		addCleanup(function()
			mutationState.Loop = mutationState.Loop + 1
			saeApi.Movement.MutationWanted = false
			saeApi.ReleaseMovement("mutation")
		end)
	end

	do
		local invisResumeAt = nil
		local flag4 = false
		local flag5 = false

		scheduler.Add(function()
			if not flag5 and os.clock() - snapshotAt >= n then
				flag5 = true

				task.spawn(function()
					pcall(getSnapshot, true)
					flag5 = false
				end)
			end

			local flag6 = nil

			if huntStatusParagraph then
				flag6 = type(huntStatusParagraph.Set) == "function"
			end

			if flag6 then
				pcall(huntStatusParagraph.Set, nil, buildScrambleStatus())
			end

			local flag7 = nil

			if legacyScrambleSlot then
				flag7 = type(legacyScrambleSlot.Set) == "function"
			end

			if flag7 then
				pcall(legacyScrambleSlot.Set, nil, buildLostPartsStatus())
			end

			local outbreakActive = getWindowStatus()
			local isNightNow = saeApi.IsNight()

			if outbreakActive and not flag4 then
				eventLatch.Latch = isNightNow
				eventLatch.Ended = false
			end

			if not isNightNow then
				eventLatch.Latch = false
			elseif outbreakActive and not eventLatch.Latch and not eventLatch.Ended then
				eventLatch.Ended = true
				str = "Night arrived, this outbreak is over"
				table.clear(droneRecords)
				table.clear(dropRecords)
			end

			if not outbreakActive then
				eventLatch.Ended = false
			end

			if flag4 and not outbreakActive then
				task.delay(15, function()
					if not getWindowStatus() then
						table.clear(droneRecords)
						table.clear(droneCooldowns)
					end
				end)
			end

			flag4 = outbreakActive

			if saeApi.Toggle(nil, false) and not flag3 and os.clock() >= objectiveCooldownUntil and isEventRunning() then
				flag3 = true
				objectiveCooldownUntil = os.clock() + 8

				task.spawn(function()
					pcall(buyShopItems, function()
						return not saeApi.Toggle(nil, false)
					end)

					flag3 = false
				end)
			end

			local droneHuntWanted = shouldHuntScramble()
			local scrambleWanted = needsScrambleObjectives()
			saeApi.Movement.ScrambleWanted = droneHuntWanted or scrambleWanted
			local invisibilityHandle = saeApi.InvisibilityHandle
			local flag8 = invisibilityHandle ~= nil and saeApi.Toggle(invisibilityHandle, false)

			if droneHuntWanted then
				invisResumeAt = nil

				if not saeApi.InvisSuspended then
					saeApi.InvisSuspended = true
					flag8 = flag8 and type(v.Notify) == "function"

					if flag8 then
						pcall(v.Notify, "Invisibility", "Invisibility is paused for the drone hunt and comes back after it.", 5)
					end
				end
			elseif saeApi.InvisSuspended and not flag then
				invisResumeAt = invisResumeAt or os.clock() + 5

				if os.clock() >= invisResumeAt then
					invisResumeAt = nil
					saeApi.InvisSuspended = false

					if flag8 and type(v.Notify) == "function" then
						pcall(v.Notify, "Invisibility", "The drone hunt is over, Invisibility is back on.", 5)
					end
				end
			end

			local character = localPlayer.Character
			if droneHuntWanted and not flag and character and character:GetAttribute("InvisApplied") == true then
				str = "Leaving Invisibility for the hunt"
				return true
			end

			if flag then
				return droneHuntWanted
			end

			if not (droneHuntWanted or scrambleWanted) or os.clock() < huntCooldownUntil then
				if not droneHuntWanted and not scrambleWanted then
					str = ""
				end

				return false
			end

			local steal = saeApi.Steal
			if steal.Active or steal.Carrying or steal.Wanted then
				str = "Auto Steal goes first"
				return droneHuntWanted
			end

			if not saeApi.ClaimMovement("scramble") then
				str = "Waiting for " .. tostring(saeApi.Movement.Owner or "movement") .. " to finish"
				return droneHuntWanted
			end
			flag = true
			huntCooldownUntil = os.clock() + huntCooldownInterval
			local scrambleRunId = huntGeneration

			task.spawn(function()
				pcall(leaveTreadmill, function()
					return scrambleRunId ~= huntGeneration
				end)

				saeApi.HoldBelt()
				pcall(runScrambleHunt, scrambleRunId)
				stopTracking()
				saeApi.ReleaseBelt()
				saeApi.ReleaseMovement("scramble")
				flag = false
				scheduler.Wake()
			end)

			return droneHuntWanted
		end)
	end

	addCleanup(function()
		huntGeneration += 1
		stopTracking()
		saeApi.InvisSuspended = false
		saeApi.Movement.ScrambleWanted = false
		saeApi.ReleaseMovement("scramble")
	end)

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

		local function getLocalParts()
			local character = localPlayer.Character
			local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
			character = character and character:FindFirstChildOfClass("Humanoid")
			if humanoidRootPart and character and character.Health > 0 then
				return humanoidRootPart, character
			end
			return nil, nil
		end

		local function stopSpeedBoost()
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
		end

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

			connection = RunService.Heartbeat:Connect(function()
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
				if (saeApi.SafeCarry.StopMode or saeApi.SafeCarry.Teleport) and saeApi.Toggle(createToggle, false) and LinkhiveLib and LinkhiveLib.Banner then
					LinkhiveLib.Banner((saeApi.SafeCarry.StopMode and "Delivery Stop" or "Instant TP") .. ": max 115%, faster = bug", 5)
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

		local connection2 = RunService.Heartbeat:Connect(function()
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

		local function shouldApplyInvis()
			return flag4 and not saeApi.InvisSuspended and not saeApi.InvisMech
		end

		local function getHumanoid(character)
			return character and character:FindFirstChildOfClass("Humanoid") or nil
		end

		local function findNetworkingChild(remoteName)
			return networking:FindFirstChild(remoteName)
		end

		local function isInvisApplied(character2)
			return character2 ~= nil and character2:GetAttribute("InvisApplied") == true
		end

		local function askTreadmillDoff()
			local AskDoff = findNetworkingChild("RF/Treadmill/AskDoff")

			if AskDoff and AskDoff:IsA("RemoteFunction") then
				for i = 1, 2 do
					pcall(AskDoff.InvokeServer, AskDoff)
				end
			end
		end

		local function fireRigWipe(rigArg)
			local AskRigWipe = findNetworkingChild("RE/RigSync/AskRigWipe")

			if AskRigWipe and AskRigWipe:IsA("RemoteEvent") then
				pcall(AskRigWipe.FireServer, AskRigWipe, rigArg)
			end
		end

		local function stashTools(character3)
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
		end

		local function killCharacter(character4)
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
		end

		local function setupInvisibilityRig(parent)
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
		end

		local function isPlayerBusy()
			local active = saeApi.Steal.Active or saeApi.Steal.Carrying or saeApi.Flying

			if not active then
				active = (saeApi.Driving or 0) > 0
			end

			return active
		end

		saeApi.RequestRespawn = function()
			flag8 = true
		end

		local function runInvisibilityRespawn()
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
		end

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

		local connection2 = RunService.Heartbeat:Connect(function()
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

		addCleanup(function()
			connection2:Disconnect()
		end)

		local connection3 = RunService.Heartbeat:Connect(function()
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

		local function getPlayerControls()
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
		end

		local createToggle = nil
		local flag4 = false
		local connection = nil
		local ragdollSuppressUntil = 0
		local setRagdollCharacter = nil
		local ragdollCharacterConnections = {}
		local ragdollHumanoidConnections = {}
		local ragdollGeneration = 0
		local ragdollCharacter = nil
		local humanoid = nil

		local function disconnectAll(connections)
			for _, connection5 in ipairs(connections) do
				if connection5.Connected then
					connection5:Disconnect()
				end
			end

			table.clear(connections)
		end

		local function trackCharacterConnection(connection2)
			ragdollCharacterConnections[#ragdollCharacterConnections + 1] = connection2
		end

		local function trackHumanoidConnection(connection3)
			ragdollHumanoidConnections[#ragdollHumanoidConnections + 1] = connection3
		end

		local function clampRagdollVelocity()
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
		end

		local function clearClientRagdoll()
			if type(ragdollModule) ~= "table" then
				return
			end

			if type(ragdollModule.ClearClientRagdoll) == "function" then
				pcall(ragdollModule.ClearClientRagdoll)
			end

			if type(ragdollModule.Unragdoll) == "function" then
				pcall(ragdollModule.Unragdoll, ragdollCharacter)
			end
		end

		local function destroyRagdollJoints()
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
		end

		local function reenableJoints()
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
		end

		local function reenableControls()
			local controls = getPlayerControls()

			if controls and controls.controlsEnabled == false then
				pcall(function()
					controls:Enable()
				end)
			end
		end

		local function restoreCameraSubject()
			local currentCamera = workspace.CurrentCamera

			if currentCamera and humanoid and currentCamera.CameraSubject ~= humanoid then
				pcall(function()
					currentCamera.CameraSubject = humanoid
				end)
			end
		end

		local function restoreHumanoidState()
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
		end

		local function isRagdolled()
			if type(ragdollModule) == "table" and type(ragdollModule.IsRagdolled) == "function" then
				local ok, result = pcall(ragdollModule.IsRagdolled, ragdollCharacter)
				if ok and result == true then
					return true
				end
			end

			local num = tonumber(localPlayer:GetAttribute("RagdollEndTime"))
			return num ~= nil and num > workspace:GetServerTimeNow()
		end

		local ragdollGraceWindow = 21

		local function isAntiGuardActive()
			if saeApi.AntiGuard.Busy == true then
				return true
			end

			if (tonumber(saeApi.AntiGuard.HitArms) or 0) <= 0 then
				return false
			end
			return os.clock() - (tonumber(saeApi.AntiGuard.HitArmedAt) or 0) <= ragdollGraceWindow
		end

		local function isHumanoidRagdolled()
			if not humanoid or not humanoid.Parent then
				return false
			end

			if humanoid.PlatformStand then
				return true
			end
			return ragdollStates[humanoid:GetState()] == true
		end

		local function hasRagdollJoints()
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
		end

		local function runRagdollFixes()
			clampRagdollVelocity()
			clearClientRagdoll()
			destroyRagdollJoints()
			reenableJoints()
			restoreHumanoidState()
			reenableControls()
			restoreCameraSubject()
		end

		local function markRagdollPending()
			if not flag4 or isAntiGuardActive() then
				return
			end
			ragdollSuppressUntil = os.clock() + antiRagdollGrace
		end

		local function syncRagdollCharacter()
			local character = localPlayer.Character

			if character ~= ragdollCharacter then
				if character then
					setRagdollCharacter(character)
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
				setRagdollCharacter(ragdollCharacter)
			end
		end

		local function ragdollHeartbeat()
			if not flag4 then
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
		end

		setRagdollCharacter = function(character5)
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
		end

		local function stopAntiRagdoll()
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
		end

		local function startAntiRagdoll()
			stopAntiRagdoll()
			flag4 = true
			getPlayerControls()
			connection = RunService.Heartbeat:Connect(ragdollHeartbeat)

			trackCharacterConnection(localPlayer.CharacterAdded:Connect(function(character)
				if flag4 then
					task.defer(function()
						if flag4 and character == localPlayer.Character then
							setRagdollCharacter(character)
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
					setRagdollCharacter(localPlayer.Character)
				end
			end))

			if localPlayer.Character then
				setRagdollCharacter(localPlayer.Character)
			end
		end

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

		local function healHumanoid(humanoid7)
			if flag4 and humanoid7.Parent and humanoid7.Health > 0 and humanoid7.Health < humanoid7.MaxHealth then
				pcall(function()
					humanoid7.Health = humanoid7.MaxHealth
				end)
			end
		end

		local function watchHealCharacter(character6)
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

			table.insert(healConnections, RunService.Heartbeat:Connect(function()
				healHumanoid(humanoid)
			end))

			healHumanoid(humanoid)
		end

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

		local function disableTrapTouch(part)
			if part:IsA("BasePart") and trapTouchStates[part] == nil then
				trapTouchStates[part] = part.CanTouch

				pcall(function()
					part.CanTouch = false
				end)
			end
		end

		local function handleTrapPart(trapPart)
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
		end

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

		local function shortenPrompt(prompt)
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
		end

		local function findCarryAreaPrompt(part2)
			if part2.Name ~= "SmartPromptPart" then
				return nil
			end
			local carryAreaEgg = part2:FindFirstChild("CarryAreaEgg")
			return carryAreaEgg and carryAreaEgg:IsA("ProximityPrompt") and carryAreaEgg or nil
		end

		saeApi.PromptHold = function(prompt2)
			local savedHold = promptHoldDurations[prompt2]
			if type(savedHold) == "number" then
				return savedHold
			end
			return prompt2.HoldDuration
		end

		local function startPromptWatcher()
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
		end

		local function stopPromptWatcher()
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
		end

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

		local function serverTime()
			return workspace:GetServerTimeNow()
		end

		local function getBatTrigger()
			local trigger = combatState.Trigger
			if trigger and trigger.Parent then
				return trigger
			end
			local reBatSwingTrigger = networking:FindFirstChild("RE/BatSwing/Trigger")
			combatState.Trigger = reBatSwingTrigger
			return reBatSwingTrigger
		end

		local function ragdollEndTimeOf(player2)
			return tonumber(player2:GetAttribute("RagdollEndTime")) or 0
		end

		combat.SetLead = function(leadValue)
			sweepAngleFactor = math.clamp((tonumber(leadValue) or -275) / 1000, -0.4, 0.1)
		end

		combat.SetSweep = function(sweepValue)
			sweepScale = math.clamp((tonumber(sweepValue) or 60) / 100, 0, 2.5)
		end

		combat.Ragdolled = function(player3)
			return ragdollEndTimeOf(player3) > serverTime()
		end

		combat.SelfRagdolled = function()
			local ragdollEndTime = ragdollEndTimeOf(localPlayer)
			if ragdollEndTime <= serverTime() then
				return false
			end
			return ragdollEndTime ~= combatState.SpawnRagdoll
		end

		combat.Humanoid = function(character7)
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
		end

		local function rangeBonusOf(tool2)
			local gears = tbl.Gears
			local directory = type(gears) == "table" and gears.Directory or nil
			local flag4 = type(directory) == "table"

			if flag4 then
				flag4 = directory[tostring(tool2:GetAttribute("GearName") or tool2.Name)]
			end

			flag4 = flag4 or nil
			local batControllerData = type(flag4) == "table" and flag4.BatControllerData or nil
			return type(batControllerData) == "table" and tonumber(batControllerData.RangeBonus) or 0
		end

		combat.Range = function(targetTool)
			local dragonEventScale = workspace:GetAttribute("DragonEggEventActive") == true and 2.5 or 1
			return (baseBatReach + batReachBonus + (targetTool and rangeBonusOf(targetTool) or 0)) * dragonEventScale
		end

		combat.PickBat = function(character8)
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
		end

		local function equipTool(parent, humanoid8, tool3)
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
		end

		combat.Parts = function(player4)
			player4 = player4 and player4.Character
			local humanoidRootPart = player4 and player4:FindFirstChild("HumanoidRootPart")
			local humanoid = player4 and player4:FindFirstChildOfClass("Humanoid")
			if not humanoidRootPart or not humanoid or humanoid.Health <= 0 then
				return nil, nil
			end
			return player4, humanoidRootPart
		end

		combat.Hittable = function(player5)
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
		end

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

		local function sortAxes(sizeVec)
			if sizeVec.X <= sizeVec.Y and sizeVec.X <= sizeVec.Z then
				return "X", "Y", "Z"
			end

			if sizeVec.Y <= sizeVec.Z then
				return "Y", "X", "Z"
			end
			return "Z", "X", "Y"
		end

		local function dominantAxis(cFrame)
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
		end

		local function isAxisNearWall(localPos, halfSize, axisPrimary, axisSecondary)
			if axisPrimary == axisSecondary then
				return true
			end
			local axisLimit = halfSize[axisPrimary] + wallPadding
			return math.abs(localPos[axisPrimary]) <= axisLimit
		end

		local function pushOffWalls(fromPos, toPos)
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
		end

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

		combat.ResetWalls = function()
			table.clear(combatState.WallSide)
		end

		local lastGroundScanAt = 0
		local lastGroundCharacter = nil

		local function snapToGround(position2)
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
		end

		local function updateTrack(trackKey, trackPart)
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
		end

		local function pickBestOption()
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
		end

		local function resolvePendingHits()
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
		end

		combat.Plan = function(targetPlayer, selfRoot, targetRootPart, skipWallCheck)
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
		end

		combat.Steer = function(steerRootPart, plan, currentSpeed, maxSpeed, deltaTime)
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
		end

		combat.TryHit = function(hitTarget, hitPlan)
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
		end

		combat.ReadyBat = function()
			local character = localPlayer.Character
			local readyHumanoid = combat.Humanoid(character)
			if not character or not readyHumanoid or readyHumanoid.Health <= 0 then
				return false
			end
			local readyBat = combat.PickBat(character)
			return readyBat ~= nil and equipTool(character, readyHumanoid, readyBat)
		end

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

		combat.IsHolder = function(queriedPlayer)
			return combatState.Holders[queriedPlayer] == true
		end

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

		local function getSelectedTargetMode()
			for i, modeName in ipairs(targetModes) do
				if saeApi.Toggle(combatUi.Handles[i], false) then
					return modeName
				end
			end

			return nil
		end

		local function isAuraEnabled()
			return saeApi.Toggle(combatUi.AuraHandle, false) == true
		end

		saeApi.CombatActive = function()
			return getSelectedTargetMode() ~= nil or isAuraEnabled()
		end

		local function shouldTargetPlayer(candidatePlayer)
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
		end

		local function findChaseTarget(auraOrigin)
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
		end

		local function findNearestPlayer(searchOrigin, maxDistance)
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
		end

		local function stopChasing()
			combatUi.Plan = nil

			if combatUi.Moving then
				combatUi.Moving = false
				saeApi.EndFlight()
				saeApi.GodMode(false)
				saeApi.Shield("combat", false)
				combat.ResetWalls()
			end

			saeApi.ReleaseMovement("combat")
		end

		combat.OnNewLife(function()
			combatUi.AuraVictim = nil
			combatUi.Target = nil
			combatUi.Plan = nil
			pcall(stopChasing)
		end)

		local function isMovementBlocked()
			local movement = saeApi.Movement
			return saeApi.Steal.Active or saeApi.Steal.Carrying or saeApi.Steal.Wanted and saeApi.Toggle(autoStealToggle, false) or movement.Owner ~= nil and movement.Owner ~= "combat" and movement.Owner ~= "treadmill"
		end

		local function doAuraAttack(auraSelfRoot)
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
		end

		local function updateCombat()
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
		end

		local function buildPlayerOptions()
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
		end

		local function labelForPlayer(playerName)
			for k, mappedName in pairs(combatUi.LabelToName) do
				if mappedName == playerName then
					return k
				end
			end

			return nil
		end

		local connection = RunService.PreSimulation:Connect(function(deltaTime)
			local plan = combatUi.Plan
			if not plan or not combatUi.Moving then
				return
			end
			local simRootPart = saeApi.Root()

			if simRootPart then
				combat.Steer(simRootPart, plan, combatUi.Speed, math.max(combatUi.Speed, combatUi.MaxSpeed), deltaTime)
			end
		end)

		local uiUpdateInterval = 0.05
		local nextUiUpdate = 0

		local connection2 = RunService.Heartbeat:Connect(function()
			local flag4 = getSelectedTargetMode() ~= nil
			local auraEnabled = isAuraEnabled()

			if not auraEnabled then
				combatUi.AuraVictim = nil
			end

			local now = os.clock()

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

		local function checkExclusiveToggle(toggleWidget, toggleName)
			if saeApi.Toggle(toggleWidget, false) and saeApi.Toggle(saeApi.InvisibilityHandle, false) then
				saeApi.UiDefer(function()
					pcall(toggleWidget.Set, toggleWidget, false, false)
					saeApi.Notify(toggleName, "Turn off Invisibility first, both cannot be on at the same time")
				end)

				return true
			end

			return false
		end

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

		local function areHitsPinned()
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
		end

		local function refreshQuickBarButton()
			if quickBarButton and type(quickBarButton.SetActionText) == "function" then
				pcall(quickBarButton.SetActionText, quickBarButton, areHitsPinned() and "Remove" or "Add")
			end
		end

		local function toggleHitsOnQuickBar()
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
		end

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

	local function loadFont(fontPath, fontWeight)
		local ok, result = pcall(Font.new, fontPath, fontWeight, Enum.FontStyle.Normal)
		return ok and result or nil
	end

	espModule = {
		MainFont = loadFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.ExtraBold),
		StatusFont = loadFont("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular),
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

local discordWebhookSection, eggPredictorSection, fusePredictorSection, predictorUi, sortModes, statusGroups, n, paint, bold, color2
local predictorState, id, predictorCanvas, entryRowCache, lineTextCache, layoutEntries, flag, relayoutTicks, flag2, refreshTimer
local flag3, requestEggRefresh, readOwnedEggRecords, sortEggRecords, buildPredictorPanel, getLineText, getEntryRow, summarizeEggs, matchesFilter, updateSpotlight
local updateEntryRow, relayoutEntries

do
	do
		do
			local accent = {}
			local accentTextStops = {}
			local accentTextStop1 = { 0, color(170, 255, 160) }
			local accentTextStop2 = { 0.45, color(58, 255, 55) }
			local accentTextStop3 = { 1, color(20, 109, 0) }
			accentTextStops[1] = accentTextStop1
			accentTextStops[2] = accentTextStop2
			accentTextStops[3] = accentTextStop3
			accent.Text = sequence(accentTextStops)
			local accentStrokeStops = {}
			local accentStrokeStop1 = { 0, color(10, 52, 6) }
			local accentStrokeStop2 = { 1, color(3, 16, 0) }
			accentStrokeStops[1] = accentStrokeStop1
			accentStrokeStops[2] = accentStrokeStop2
			accent.Stroke = sequence(accentStrokeStops)
			accent.Outline = color(58, 255, 55)
			palettes.Accent = accent
		end

		do
			local sheen = {}
			local sheenTextStops = {}
			local sheenTextStop1 = { 0, color(255, 255, 255) }
			local sheenTextStop2 = { 0.5, color(222, 222, 222) }
			local sheenTextStop3 = { 1, color(255, 255, 255) }
			sheenTextStops[1] = sheenTextStop1
			sheenTextStops[2] = sheenTextStop2
			sheenTextStops[3] = sheenTextStop3
			sheen.Text = sequence(sheenTextStops)
			local sheenStrokeStops = {}
			local sheenStrokeStop1 = { 0, color(8, 8, 8) }
			local sheenStrokeStop2 = { 1, color(8, 8, 8) }
			sheenStrokeStops[1] = sheenStrokeStop1
			sheenStrokeStops[2] = sheenStrokeStop2
			sheen.Stroke = sequence(sheenStrokeStops)
			sheen.Outline = color(255, 255, 255)
			palettes.Sheen = sheen
		end

		espModule.Palettes = palettes

		espModule.PaletteFromColor = function(baseColor)
			local color3 = Color3.new(1, 1, 1)
			local color4 = Color3.new(0, 0, 0)
			local palette = {}
			local sequence2 = espModule.Sequence
			local textStops = {}
			local textStop1 = { 0, baseColor:Lerp(color3, 0.5) }
			local textStop2 = { 0.4, baseColor:Lerp(color3, 0.1) }
			local textStop3 = { 1, baseColor:Lerp(color4, 0.25) }
			textStops[1] = textStop1
			textStops[2] = textStop2
			textStops[3] = textStop3
			palette.Text = sequence2(textStops)
			local sequence3 = espModule.Sequence
			local strokeStops = {}
			local strokeStop1 = { 0, baseColor:Lerp(color4, 0.55) }
			local strokeStop2 = { 0.55, baseColor:Lerp(color4, 0.75) }
			local strokeStop3 = { 1, baseColor:Lerp(color4, 0.92) }
			strokeStops[1] = strokeStop1
			strokeStops[2] = strokeStop2
			strokeStops[3] = strokeStop3
			palette.Stroke = sequence3(strokeStops)
			palette.Outline = baseColor:Lerp(color3, 0.25)
			return palette
		end

		espModule.SizeScale = 1
		local sizeListeners = {}

		espModule.OnSizeChanged = function(sizeCallback)
			table.insert(sizeListeners, sizeCallback)
		end

		espModule.SetSizeScale = function(sizeScale)
			if espModule.SizeScale == sizeScale then
				return
			end
			espModule.SizeScale = sizeScale

			for _, listener in ipairs(sizeListeners) do
				pcall(listener)
			end
		end

		espModule.RowHeight = function(scale)
			local currentCamera = workspace.CurrentCamera
			return math.max(6, math.floor(math.clamp((currentCamera and currentCamera.ViewportSize.Y or 1080) * 0.014, 13, 19) * (scale or espModule.SizeScale)))
		end

		espModule.ScaledWidth = function(widthBase, widthScale)
			return math.max(30, math.floor(widthBase * (widthScale or espModule.SizeScale)))
		end

		espModule.CreateRuntime = function()
			local screenGui = Instance.new("ScreenGui")
			screenGui.Name = generateRandomId()
			screenGui.Archivable = false
			screenGui.ResetOnSpawn = false
			screenGui.IgnoreGuiInset = true
			screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			screenGui.DisplayOrder = 48
			screenGui.Parent = uiParent
			return screenGui
		end

		espModule.CreateTag = function(parent, maxDistance)
			local billboardGui = Instance.new("BillboardGui")
			billboardGui.Name = generateRandomId()
			billboardGui.AlwaysOnTop = true
			billboardGui.LightInfluence = 0
			billboardGui.MaxDistance = maxDistance
			local frame = Instance.new("Frame")
			frame.Name = generateRandomId()
			frame.BackgroundTransparency = 1
			frame.BorderSizePixel = 0
			frame.Size = UDim2.fromScale(1, 1)
			frame.Parent = billboardGui
			local uiListLayout = Instance.new("UIListLayout")
			uiListLayout.Name = generateRandomId()
			uiListLayout.FillDirection = Enum.FillDirection.Vertical
			uiListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			uiListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			uiListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			uiListLayout.Parent = frame
			billboardGui.Parent = parent
			return billboardGui, frame
		end

		espModule.CreateTextRow = function(parent, fontFace, layoutOrder, rowHeight)
			local frame = Instance.new("Frame")
			frame.Name = generateRandomId()
			frame.BackgroundTransparency = 1
			frame.BorderSizePixel = 0
			frame.Size = UDim2.fromScale(1, rowHeight)
			frame.LayoutOrder = layoutOrder
			frame.Parent = parent

			local function createTextLabel(zIndex)
				local textLabel = Instance.new("TextLabel")
				textLabel.Name = generateRandomId()
				textLabel.BackgroundTransparency = 1
				textLabel.Size = UDim2.fromScale(1, 1)
				textLabel.Text = ""
				textLabel.TextScaled = true
				textLabel.TextStrokeTransparency = 1
				textLabel.TextXAlignment = Enum.TextXAlignment.Center
				textLabel.TextYAlignment = Enum.TextYAlignment.Center
				textLabel.ZIndex = zIndex

				if fontFace then
					textLabel.FontFace = fontFace
				else
					textLabel.Font = Enum.Font.GothamBold
				end

				textLabel.Parent = frame
				return textLabel
			end

			local shadowLabel = createTextLabel(2)
			shadowLabel.Position = UDim2.fromOffset(1, 1)
			shadowLabel.TextColor3 = Color3.new(0, 0, 0)
			shadowLabel.TextTransparency = 0.1
			local mainLabel = createTextLabel(3)
			mainLabel.TextColor3 = Color3.new(1, 1, 1)
			local uiStroke = Instance.new("UIStroke")
			uiStroke.Name = generateRandomId()
			uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			uiStroke.LineJoinMode = Enum.LineJoinMode.Round
			uiStroke.Color = Color3.new(1, 1, 1)
			uiStroke.Transparency = 0.05

			uiStroke.Thickness = pcall(function()
				uiStroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
			end) and 0.05 or 1.2

			uiStroke.Parent = mainLabel
			local uiGradient = Instance.new("UIGradient")
			uiGradient.Name = generateRandomId()
			uiGradient.Rotation = 90
			uiGradient.Parent = uiStroke
			local uiGradient2 = Instance.new("UIGradient")
			uiGradient2.Name = generateRandomId()
			uiGradient2.Rotation = 90
			uiGradient2.Parent = mainLabel
			return { Holder = frame, Shadow = shadowLabel, Label = mainLabel, StrokeGradient = uiGradient, TextGradient = uiGradient2, Palette = nil }
		end

		espModule.SetRow = function(row, text, palette)
			if row.Label.Text ~= text then
				row.Label.Text = text
				row.Shadow.Text = text
			end

			if row.Palette ~= palette then
				row.Palette = palette
				row.TextGradient.Color = palette.Text
				row.TextGradient.Rotation = palette.Rotation or 90
				row.StrokeGradient.Color = palette.Stroke
			end
		end

		espModule.ReadToggle = function(toggleHandle, fallbackValue)
			if type(toggleHandle) ~= "table" then
				return fallbackValue == true
			end

			local ok, result = pcall(function()
				local controller = toggleHandle._controller
				return type(controller) == "table" and type(controller.GetValue) == "function" and controller.GetValue()
			end)

			if ok and type(result) == "boolean" then
				return result
			end

			for _, methodName in ipairs({ "Get", "GetValue" }) do
				local ok2, result2 = pcall(function()
					return toggleHandle[methodName]
				end)

				if ok2 and type(result2) == "function" then
					local ok3, result3 = pcall(result2, toggleHandle)
					if ok3 and type(result3) == "boolean" then
						return result3
					end
				end
			end

			return fallbackValue == true
		end

		espModule.SyncSoon = function(syncCallback)
			syncCallback()
			task.delay(0.35, syncCallback)
		end

		espModule.GetGuardAreas = function()
			local world = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
			world = world and world:FindFirstChild("Areas")
			return world and world:FindFirstChild("GuardAreas")
		end

		espModule.FindGuardRoot = function(guardInst)
			local humanoidRootPart = guardInst:FindFirstChild("HumanoidRootPart")
			if humanoidRootPart and humanoidRootPart:IsA("BasePart") then
				return humanoidRootPart
			end

			if guardInst.PrimaryPart then
				return guardInst.PrimaryPart
			end
			return guardInst:FindFirstChildWhichIsA("BasePart", true)
		end

		espModule.WatchGuards = function(guardEventCallback)
			local guardConnections = {}
			local guardAreasContainer = espModule.GetGuardAreas()
			if not guardAreasContainer then
				return guardConnections
			end

			local function watchArea(child)
				local guard = child:FindFirstChild("Guard")

				if guard and guard:IsA("Model") then
					guardEventCallback(child.Name, guard)
				end

				table.insert(guardConnections, child.ChildAdded:Connect(function(child2)
					if child2.Name == "Guard" and child2:IsA("Model") then
						guardEventCallback(child.Name, child2)
					end
				end))
			end

			for _, child in ipairs(guardAreasContainer:GetChildren()) do
				watchArea(child)
			end

			table.insert(guardConnections, guardAreasContainer.ChildAdded:Connect(watchArea))
			return guardConnections
		end

		espModule.DisconnectAll = function(connectionList)
			for _, connectionEntry in ipairs(connectionList) do
				pcall(function()
					connectionEntry:Disconnect()
				end)
			end

			table.clear(connectionList)
		end

		local maxHighlights = 18
		local allColumns

		allColumns = {
			"Icon",
			"Name",
			"Rarity",
			"Mutation",
			"Value",
			"Weight",
			"Size",
			"Sell Price",
			"Distance",
			"Area",
			"State",
		}

		local infoColumns = { "Icon", "Name", "Value" }
		local highlightModes = { "Off", "Rare Only", "All Shown" }
		local rowWeights = { Icon = 3.2, Name = 1.35, Rarity = 1.2, Mutation = 1, Value = 1.1, Info = 1 }
		local rarityFont

		local function loadRarityFont()
			local ok, result = pcall(Font.new, "rbxassetid://12187365977", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
			return ok and result or espModule.StatusFont
		end

		rarityFont = loadRarityFont()
		local secretGradient

		do
			local sequence2 = espModule.Sequence
			local secretTextStops = {}
			local secretTextStop1 = { 0, Color3.fromRGB(255, 255, 255) }
			local secretTextStop2 = { 0.2, Color3.fromRGB(206, 212, 224) }
			local secretTextStop3 = { 0.42, Color3.fromRGB(74, 80, 94) }
			local secretTextStop4 = { 0.58, Color3.fromRGB(42, 46, 56) }
			local secretTextStop5 = { 0.78, Color3.fromRGB(158, 166, 182) }
			local secretTextStop6 = { 1, Color3.fromRGB(250, 252, 255) }
			secretTextStops[1] = secretTextStop1
			secretTextStops[2] = secretTextStop2
			secretTextStops[3] = secretTextStop3
			secretTextStops[4] = secretTextStop4
			secretTextStops[5] = secretTextStop5
			secretTextStops[6] = secretTextStop6
			secretGradient = sequence2(secretTextStops)
		end

		local valuePalette = espModule.PaletteFromColor(Color3.fromRGB(77, 255, 122))
		local namePalette = {}

		do
			local sequence2 = espModule.Sequence
			local nameTextStops = {}
			local nameTextStop1 = { 0, Color3.fromRGB(255, 255, 255) }
			local nameTextStop2 = { 0.5, Color3.fromRGB(222, 238, 255) }
			local nameTextStop3 = { 1, Color3.fromRGB(255, 255, 255) }
			nameTextStops[1] = nameTextStop1
			nameTextStops[2] = nameTextStop2
			nameTextStops[3] = nameTextStop3
			namePalette.Text = sequence2(nameTextStops)
		end

		do
			local sequence2 = espModule.Sequence
			local nameStrokeStops = {}
			local nameStrokeStop1 = { 0, Color3.fromRGB(8, 8, 8) }
			local nameStrokeStop2 = { 1, Color3.fromRGB(8, 8, 8) }
			nameStrokeStops[1] = nameStrokeStop1
			nameStrokeStops[2] = nameStrokeStop2
			namePalette.Stroke = sequence2(nameStrokeStops)
		end

		namePalette.Outline = Color3.fromRGB(255, 255, 255)
		local tagHeightOffset = 0.8
		local fixedSizeScale = 4.5
		local distanceScaleFactor = 20
		local frameTimeBudget = 0.002
		local mutationPalettes = { Golden = espModule.Palettes.Gold }

		do
			local silver = {}
			local sequence2 = espModule.Sequence
			local silverTextStops = {}
			local silverTextStop1 = { 0, Color3.fromRGB(255, 255, 255) }
			local silverTextStop2 = { 0.45, Color3.fromRGB(214, 222, 232) }
			local silverTextStop3 = { 1, Color3.fromRGB(150, 160, 175) }
			silverTextStops[1] = silverTextStop1
			silverTextStops[2] = silverTextStop2
			silverTextStops[3] = silverTextStop3
			silver.Text = sequence2(silverTextStops)
			local sequence3 = espModule.Sequence
			local silverStrokeStops = {}
			local silverStrokeStop1 = { 0, Color3.fromRGB(60, 66, 78) }
			local silverStrokeStop2 = { 0.55, Color3.fromRGB(30, 33, 40) }
			local silverStrokeStop3 = { 1, Color3.fromRGB(10, 11, 14) }
			silverStrokeStops[1] = silverStrokeStop1
			silverStrokeStops[2] = silverStrokeStop2
			silverStrokeStops[3] = silverStrokeStop3
			silver.Stroke = sequence3(silverStrokeStops)
			silver.Outline = Color3.fromRGB(214, 222, 232)
			mutationPalettes.Silver = silver
		end

		mutationPalettes.Sakura = espModule.PaletteFromColor(Color3.fromRGB(255, 158, 216))
		mutationPalettes.GreatBloom = espModule.PaletteFromColor(Color3.fromRGB(124, 255, 196))
		mutationPalettes.Boss = espModule.PaletteFromColor(Color3.fromRGB(255, 122, 122))
		mutationPalettes.Monstrous = espModule.PaletteFromColor(Color3.fromRGB(192, 139, 255))

		do
			local rainbow = {}
			local sequence2 = espModule.Sequence
			local rainbowTextStops = {}
			local rainbowTextStop1 = { 0, Color3.fromRGB(255, 107, 107) }
			local rainbowTextStop2 = { 0.2, Color3.fromRGB(255, 179, 107) }
			local rainbowTextStop3 = { 0.4, Color3.fromRGB(255, 240, 107) }
			local rainbowTextStop4 = { 0.6, Color3.fromRGB(107, 255, 138) }
			local rainbowTextStop5 = { 0.8, Color3.fromRGB(107, 200, 255) }
			local rainbowTextStop6 = { 1, Color3.fromRGB(185, 107, 255) }
			rainbowTextStops[1] = rainbowTextStop1
			rainbowTextStops[2] = rainbowTextStop2
			rainbowTextStops[3] = rainbowTextStop3
			rainbowTextStops[4] = rainbowTextStop4
			rainbowTextStops[5] = rainbowTextStop5
			rainbowTextStops[6] = rainbowTextStop6
			rainbow.Text = sequence2(rainbowTextStops)
			local sequence3 = espModule.Sequence
			local rainbowStrokeStops = {}
			local rainbowStrokeStop1 = { 0, Color3.fromRGB(20, 20, 30) }
			local rainbowStrokeStop2 = { 1, Color3.fromRGB(8, 8, 12) }
			rainbowStrokeStops[1] = rainbowStrokeStop1
			rainbowStrokeStops[2] = rainbowStrokeStop2
			rainbow.Stroke = sequence3(rainbowStrokeStops)
			rainbow.Outline = Color3.fromRGB(255, 255, 255)
			rainbow.Rotation = 0
			mutationPalettes.Rainbow = rainbow
		end

		local fallbackPalette = espModule.PaletteFromColor(Color3.fromRGB(143, 227, 255))
		local rfEggWorldAskFieldEggSnapshot = networking:FindFirstChild("RF/EggWorld/AskFieldEggSnapshot")
		local snapshotRetryAt = 0
		local espConfig

		espConfig = {
			Eggs = false,
			MinRarity = 5,
			Specific = {},
			MutationSet = {},
			AnyMutation = false,
			NoMutation = false,
			Info = {},
			Highlight = highlightModes[1],
			MinValue = 0,
			HighlightMin = 6,
			MaxDistance = math.huge,
			SizeScale = 0.75,
			FixedSize = false,
			OwnBase = true,
		}

		for _, infoColumn in ipairs(infoColumns) do
			espConfig.Info[infoColumn] = true
		end

		local espTags = {}
		local espConnections, lastRecords, flag4, revision, sessionId, flag5, runtimeGui, highlightCount, paletteForCategory
		local paletteCache = {}
		espConnections = {}
		lastRecords = nil
		flag4 = false
		revision = 0
		sessionId = 0
		flag5 = false
		runtimeGui = nil
		highlightCount = 0

		paletteForCategory = function(assetCategory)
			local cachedPalette = paletteCache[assetCategory]
			if cachedPalette then
				return cachedPalette
			end
			local directory = tbl.Assets and tbl.Assets.Directory
			local flag6 = type(directory) == "table" and directory[assetCategory]
			local rarity = type(flag6) == "table" and type(flag6.Rarity) == "table" and flag6.Rarity or nil
			local color3 = rarity and typeof(rarity.Color) == "Color3" and rarity.Color or Color3.new(1, 1, 1)
			local categoryPalette = espModule.PaletteFromColor(color3)
			local rarityGradient = rarity and rarity.RarityGradient

			if rarity and typeof(rarityGradient) ~= "Instance" then
				local assets = ReplicatedStorage:FindFirstChild("Assets")
				assets = assets and assets:FindFirstChild("UI")
				assets = assets and assets:FindFirstChild("RarityGradients")

				if assets then
					assets = assets:FindFirstChild(tostring(rarity._id or rarity.DisplayName or ""))
				end

				rarityGradient = assets and assets:FindFirstChild("RarityGradient") or nil
			end

			if typeof(rarityGradient) == "Instance" and rarityGradient:IsA("UIGradient") then
				categoryPalette.Text = rarityGradient.Color
				categoryPalette.Rotation = rarityGradient.Rotation
			end

			local name

			if rarity then
				name = tostring(rarity.DisplayName or rarity._id or "")
			else
				name = rarity
			end

			name = name or ""
			local rarityPalette

			if string.upper(name) ~= "SECRET" then
				rarityPalette = categoryPalette
			else
				rarityPalette = { Text = secretGradient, Stroke = categoryPalette.Stroke, Outline = categoryPalette.Outline, Rotation = 90 }
			end

			local rarityInfo = {}
			local number

			if rarity then
				number = tonumber(rarity.RarityNumber or rarity.Rank)
			else
				number = rarity
			end

			rarityInfo.Number = number or 0
			rarityInfo.Name = name
			rarityInfo.Color = color3
			rarityInfo.Palette = categoryPalette
			rarityInfo.RarityPalette = rarityPalette
			local displayName = type(flag6) == "table"

			if displayName then
				displayName = tostring(flag6.DisplayName or assetCategory)
			end

			rarityInfo.DisplayName = displayName or tostring(assetCategory)
			rarityInfo.Icon = type(flag6) == "table" and flag6.Icon or nil
			rarityInfo.EarningRate = type(flag6) == "table" and tonumber(flag6.EarningRate) or 0
			paletteCache[assetCategory] = rarityInfo
			return rarityInfo
		end

		local applyTagSize, requestTagUpdate, resizeAllTags, espControls, normalizeInfoSet

		do
			local function findAreaEggSlot(areaName)
				local areaEggSlotsClient = workspace:FindFirstChild("AreaEggSlotsClient")
				areaEggSlotsClient = areaEggSlotsClient and areaEggSlotsClient:FindFirstChild(areaName)
				if areaEggSlotsClient and areaEggSlotsClient:IsA("Model") then
					local hitbox = areaEggSlotsClient:FindFirstChild("Hitbox")
					return areaEggSlotsClient, hitbox and hitbox:IsA("BasePart") and hitbox or nil
				end
				return nil, nil
			end

			local function ensureRuntime()
				if not runtimeGui or not runtimeGui.Parent then
					runtimeGui = espModule.CreateRuntime()
				end
			end

			local function formatCompactNumber(numberValue)
				local absValue = tonumber(numberValue) or 0
				local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
				local suffixIndex = 1

				while math.abs(absValue) >= 1000 and suffixIndex < #suffixes do
					absValue /= 1000
					suffixIndex += 1
				end

				return string.format(suffixIndex == 1 and "%.0f%s" or "%.2f%s", absValue, suffixes[suffixIndex])
			end

			local function distanceToSize(worldSize)
				local currentCamera = workspace.CurrentCamera
				if not currentCamera then
					return espConfig.MaxDistance
				end
				return math.min(espConfig.MaxDistance, worldSize * currentCamera.ViewportSize.Y / (2 * distanceScaleFactor * math.tan(math.rad(currentCamera.FieldOfView) * 0.5)))
			end

			local function layoutTag(tagInstance)
				local tagRows = {
					{ tagInstance.IconHolder, rowWeights.Icon, tagInstance.ShowIcon },
					{ tagInstance.NameRow.Holder, rowWeights.Name, tagInstance.ShowName },
					{ tagInstance.RarityRow.Holder, rowWeights.Rarity, tagInstance.ShowRarity },
					{ tagInstance.MutationRow.Holder, rowWeights.Mutation, tagInstance.ShowMutation },
					{ tagInstance.ValueRow.Holder, rowWeights.Value, tagInstance.ShowValue },
					{ tagInstance.ExtraRow.Holder, rowWeights.Info, tagInstance.ShowExtra },
				}

				local totalWeight = 0

				for _, tagRow in ipairs(tagRows) do
					if tagRow[3] then
						totalWeight += tagRow[2]
					end
				end

				local weightSum = math.max(totalWeight, 1)

				for _, rowEntry in ipairs(tagRows) do
					rowEntry[1].Visible = rowEntry[3]
					rowEntry[1].Size = UDim2.fromScale(1, rowEntry[3] and rowEntry[2] / weightSum or 0)
				end

				local rowWidth = espModule.ScaledWidth(120, espConfig.SizeScale)
				local height = math.max(1, math.floor(espModule.RowHeight(espConfig.SizeScale) * weightSum))

				if tagInstance.Width ~= rowWidth or tagInstance.Height ~= height or tagInstance.Fixed ~= espConfig.FixedSize then
					tagInstance.Width = rowWidth
					tagInstance.Height = height
					tagInstance.Fixed = espConfig.FixedSize

					if espConfig.FixedSize then
						local fixedPixels = fixedSizeScale * espConfig.SizeScale
						tagInstance.Billboard.Size = UDim2.fromScale(fixedPixels, fixedPixels * height / rowWidth)
						tagInstance.Billboard.MaxDistance = distanceToSize(fixedPixels)
					else
						tagInstance.Billboard.Size = UDim2.fromOffset(rowWidth, height)
						tagInstance.Billboard.MaxDistance = espConfig.MaxDistance
					end
				end
			end

			applyTagSize = function(tagHandle)
				tagHandle.Width = nil
				layoutTag(tagHandle)
			end

			local function createTag()
				local billboard, tagFrame = espModule.CreateTag(runtimeGui, espConfig.MaxDistance)
				local frame = Instance.new("Frame")
				frame.Name = generateRandomId()
				frame.BackgroundTransparency = 1
				frame.BorderSizePixel = 0
				frame.LayoutOrder = 0
				frame.Parent = tagFrame
				local imageLabel = Instance.new("ImageLabel")
				imageLabel.Name = generateRandomId()
				imageLabel.AnchorPoint = Vector2.new(0.5, 1)
				imageLabel.BackgroundTransparency = 1
				imageLabel.Position = UDim2.fromScale(0.5, 1)
				imageLabel.Size = UDim2.fromScale(1, 1)
				imageLabel.ScaleType = Enum.ScaleType.Fit
				imageLabel.Parent = frame
				local uiAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
				uiAspectRatioConstraint.Name = generateRandomId()
				uiAspectRatioConstraint.AspectRatio = 1
				uiAspectRatioConstraint.DominantAxis = Enum.DominantAxis.Height
				uiAspectRatioConstraint.Parent = imageLabel

				local tagData = {
					Billboard = billboard,
					IconHolder = frame,
					Icon = imageLabel,
					NameRow = espModule.CreateTextRow(tagFrame, espModule.MainFont, 1, 0.4),
					RarityRow = espModule.CreateTextRow(tagFrame, rarityFont, 2, 0.2),
					MutationRow = espModule.CreateTextRow(tagFrame, espModule.MainFont, 3, 0.2),
					ValueRow = espModule.CreateTextRow(tagFrame, espModule.MainFont, 4, 0.2),
					ExtraRow = espModule.CreateTextRow(tagFrame, espModule.MainFont, 5, 0.2),
					Highlight = nil,
					Anchor = nil,
					CFrame = nil,
					Width = nil,
					Height = nil,
					ShowIcon = false,
					ShowName = true,
					ShowRarity = false,
					ShowMutation = false,
					ShowValue = false,
					ShowExtra = false,
				}

				layoutTag(tagData)
				return tagData
			end

			local function removeHighlight(tagToUnhighlight)
				if tagToUnhighlight.Highlight then
					tagToUnhighlight.Highlight:Destroy()
					tagToUnhighlight.Highlight = nil
					highlightCount -= 1
				end
			end

			local function earningsFor(eggRecord, eggRarityInfo)
				local assetScale = tonumber(eggRecord.AssetScale) or 1
				local scaleFactor = assetScale > 5 and (assetScale / 5) ^ 1.2 * 19.637875755794113 or assetScale ^ 1.85
				local mutations = tbl.Mutations
				local flag6 = type(mutations) == "table" and type(mutations.EarningsFor) == "function"
				local mutationMultiplier = 1

				if flag6 then
					local ok, result = pcall(mutations.EarningsFor, type(eggRecord.Mutations) == "table" and eggRecord.Mutations or {})
					local flag7 = ok and type(result) == "number"
					local defaultMultiplier = 1

					if flag7 then
						mutationMultiplier = result
					else
						mutationMultiplier = defaultMultiplier
					end
				end

				return eggRarityInfo.EarningRate * scaleFactor * mutationMultiplier
			end

			local function readOwnBaseEggs()
				local baseRecords = {}
				local eggState = tbl.EggState
				local placedEggRenders = workspace:FindFirstChild("PlacedEggRenders")
				if not placedEggRenders or type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
					return baseRecords
				end
				local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
				if not ok or type(result) ~= "table" then
					return baseRecords
				end
				local str = tostring(localPlayer.UserId)
				local renderChildren = {}

				for _, child in ipairs(placedEggRenders:GetChildren()) do
					if string.find(child.Name, str, 1, true) then
						renderChildren[#renderChildren + 1] = child
					end
				end

				for k, ownedRecord in pairs(result) do
					if type(ownedRecord) == "table" and ownedRecord.Placement ~= nil and type(ownedRecord.AssetCategory) == "string" then
						local base = tostring(k)
						local renderModel = nil

						for _, renderChild in ipairs(renderChildren) do
							if renderChild.Name == base or string.find(renderChild.Name, base, 1, true) or renderChild:GetAttribute("Uid") == base then
								renderModel = renderChild
								break
							end
						end

						if renderModel then
							local ok2, result2 = pcall(function()
								return renderModel:IsA("Model") and renderModel:GetPivot() or renderModel.CFrame
							end)

							local mutations = type(ownedRecord.Mutations) == "table" and ownedRecord.Mutations or {}

							baseRecords[#baseRecords + 1] = {
								Uid = "base:" .. base,
								AssetCategory = ownedRecord.AssetCategory,
								AssetScale = ownedRecord.AssetScale,
								Mutations = mutations,
								BaseMutation = ownedRecord.BaseMutation or mutations[1],
								State = "Base",
								AreaId = "Your Base",
								BottomCFrame = ok2 and result2 or nil,
								Model = renderModel,
							}
						end
					end
				end

				return baseRecords
			end

			local function passesFilters(filterEgg, filterRarity)
				if filterEgg.State == "Claimed" then
					return false
				end

				if espConfig.MinRarity > 0 and filterRarity.Number < espConfig.MinRarity then
					return false
				end
				local flag6 = espConfig.MinValue > 0

				if flag6 then
					local minValue = espConfig.MinValue
					flag6 = earningsFor(filterEgg, filterRarity) < minValue
				end

				if flag6 then
					return false
				end
				return true
			end

			local function renderEggTag(tagUi, tagEgg, tagRarity)
				local model, hitbox

				if typeof(tagEgg.Model) == "Instance" then
					model = tagEgg.Model
					hitbox = model:FindFirstChild("Hitbox", true) or model:FindFirstChildWhichIsA("BasePart", true)
					hitbox = hitbox and hitbox:IsA("BasePart") and hitbox or nil
				else
					model, hitbox = findAreaEggSlot(tagEgg.Uid)
				end

				local bottomCFrame = tagEgg.BottomCFrame

				if typeof(bottomCFrame) == "CFrame" then
					local terrain = hitbox or workspace.Terrain

					if tagUi.Anchor ~= terrain or tagUi.CFrame ~= bottomCFrame then
						tagUi.Anchor = terrain
						tagUi.CFrame = bottomCFrame
						tagUi.Billboard.Adornee = terrain
						tagUi.Billboard.StudsOffsetWorldSpace = bottomCFrame.Position - terrain.Position + Vector3.new(0, (hitbox and hitbox.Position.Y - bottomCFrame.Position.Y or 1) + tagHeightOffset, 0)
					end
				end

				local info = espConfig.Info
				local baseMutation = tagEgg.BaseMutation
				local showMutation = type(baseMutation) == "string" and baseMutation ~= ""
				local renderScale = tonumber(tagEgg.AssetScale) or 1
				local showIcon = info.Icon == true and tagRarity.Icon ~= nil

				if showIcon and tagUi.Icon.Image ~= tostring(tagRarity.Icon) then
					tagUi.Icon.Image = tostring(tagRarity.Icon)
				end

				local showName = info.Name == true

				if showName then
					espModule.SetRow(tagUi.NameRow, tagRarity.DisplayName, namePalette)
				end

				local showRarity = info.Rarity == true and tagRarity.Name ~= ""

				if showRarity then
					local rarityPalette = tagRarity.RarityPalette
					espModule.SetRow(tagUi.RarityRow, string.upper(tagRarity.Name), rarityPalette)
				end

				showMutation = info.Mutation == true and showMutation

				if showMutation then
					espModule.SetRow(tagUi.MutationRow, string.upper(mutationLabel(baseMutation)), mutationPalettes[baseMutation] or fallbackPalette)
				end

				local showValue = info.Value == true

				if showValue then
					espModule.SetRow(tagUi.ValueRow, "$" .. formatCompactNumber(earningsFor(tagEgg, tagRarity)) .. "/s", valuePalette)
				end

				local extraParts = {}
				local eggRecords = tbl.EggRecords

				if info.Weight and type(eggRecords) == "table" and type(eggRecords.WeightKgForScale) == "function" then
					local ok, result = pcall(eggRecords.WeightKgForScale, tagEgg.AssetCategory, renderScale)

					if ok and tonumber(result) then
						table.insert(extraParts, formatCompactNumber(result) .. " kg")
					end
				end

				if info.Size then
					table.insert(extraParts, string.format("x%.2f", renderScale))
				end

				if info["Sell Price"] and type(eggRecords) == "table" and type(eggRecords.SellPrice) == "function" then
					local ok, result = pcall(eggRecords.SellPrice, tagEgg)

					if ok and tonumber(result) then
						table.insert(extraParts, "$" .. formatCompactNumber(result))
					end
				end

				if info.Distance and typeof(bottomCFrame) == "CFrame" then
					local character = localPlayer.Character
					character = character and character:FindFirstChild("HumanoidRootPart")

					if character then
						table.insert(extraParts, string.format("%dm", math.floor((character.Position - bottomCFrame.Position).Magnitude + 0.5)))
					end
				end

				if info.Area and tagEgg.AreaId ~= nil then
					table.insert(extraParts, tostring(tagEgg.AreaId))
				end

				if info.State and tagEgg.State ~= nil and tagEgg.State ~= "Slot" then
					table.insert(extraParts, tostring(tagEgg.State))
				end

				local showExtra = #extraParts > 0

				if showExtra then
					espModule.SetRow(tagUi.ExtraRow, table.concat(extraParts, "  |  "), espModule.Palettes.Sheen)
				end

				if tagUi.ShowIcon ~= showIcon or tagUi.ShowName ~= showName or tagUi.ShowRarity ~= showRarity or tagUi.ShowMutation ~= showMutation or tagUi.ShowValue ~= showValue or tagUi.ShowExtra ~= showExtra then
					tagUi.ShowIcon = showIcon
					tagUi.ShowName = showName
					tagUi.ShowRarity = showRarity
					tagUi.ShowMutation = showMutation
					tagUi.ShowValue = showValue
					tagUi.ShowExtra = showExtra
					layoutTag(tagUi)
				end

				if (espConfig.Highlight == highlightModes[3] or espConfig.Highlight == highlightModes[2] and tagRarity.Number >= espConfig.HighlightMin) and model then
					if not tagUi.Highlight and highlightCount < maxHighlights then
						local highlight = Instance.new("Highlight")
						highlight.Name = generateRandomId()
						highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						highlight.FillTransparency = 0.82
						highlight.OutlineTransparency = 0.05
						highlight.FillColor = tagRarity.Color
						highlight.OutlineColor = tagRarity.Palette.Outline
						highlight.Parent = runtimeGui
						tagUi.Highlight = highlight
						highlightCount += 1
					end

					if tagUi.Highlight and tagUi.Highlight.Adornee ~= model then
						tagUi.Highlight.Adornee = model
					end
				else
					removeHighlight(tagUi)
				end
			end

			local function destroyTag(tagToDestroy)
				removeHighlight(tagToDestroy)
				tagToDestroy.Billboard:Destroy()
			end

			local function clearAllTags()
				local currentTags = espTags
				local oldRuntime = runtimeGui
				espTags = {}
				runtimeGui = nil
				highlightCount = 0

				task.spawn(function()
					local now = os.clock()

					for _, staleTag in pairs(currentTags) do
						if staleTag.Highlight then
							staleTag.Highlight:Destroy()
						end

						staleTag.Billboard:Destroy()

						if frameTimeBudget < os.clock() - now then
							RunService.Heartbeat:Wait()
							now = os.clock()
						end
					end

					if oldRuntime then
						oldRuntime:Destroy()
					end
				end)
			end

			local function updateTags(fieldRecords, updateSessionId, updateRevision)
				local function isStillCurrent()
					return updateSessionId == sessionId and updateRevision == revision and flag4
				end

				ensureRuntime()
				local seenUids = {}
				local now = os.clock()

				for _, fieldEgg in pairs(fieldRecords) do
					local uid = type(fieldEgg) == "table" and fieldEgg.Uid

					if type(uid) == "string" and type(fieldEgg.AssetCategory) == "string" then
						local eggRarity = paletteForCategory(fieldEgg.AssetCategory)

						if espConfig.Eggs and passesFilters(fieldEgg, eggRarity) then
							seenUids[uid] = true
							local eggTag = espTags[uid]

							if not eggTag then
								eggTag = createTag()
								espTags[uid] = eggTag
							end

							renderEggTag(eggTag, fieldEgg, eggRarity)
						end
					end

					if not (frameTimeBudget < os.clock() - now) then
						continue
					end
					RunService.Heartbeat:Wait()
					now = os.clock()
					if not isStillCurrent() then
						return
					end
				end

				if espConfig.Eggs and espConfig.OwnBase then
					for _, eggRecord in ipairs(readOwnBaseEggs()) do
						local eggStyleInfo = paletteForCategory(eggRecord.AssetCategory)

						if passesFilters(eggRecord, eggStyleInfo) then
							seenUids[eggRecord.Uid] = true
							local eggTagEntry = espTags[eggRecord.Uid]

							if not eggTagEntry then
								eggTagEntry = createTag()
								espTags[eggRecord.Uid] = eggTagEntry
							end

							renderEggTag(eggTagEntry, eggRecord, eggStyleInfo)
						end
					end
				end

				for k, staleEggTag in pairs(espTags) do
					if not seenUids[k] then
						espTags[k] = nil
						destroyTag(staleEggTag)
					end
				end

				return true
			end

			local flag6 = false
			local flag7 = false

			requestTagUpdate = function()
				if not flag4 or not lastRecords then
					return
				end
				flag6 = true
				if flag7 then
					return
				end
				flag7 = true

				task.defer(function()
					while flag4 and lastRecords and flag6 do
						flag6 = false
						sessionId += 1
						local ok, result = pcall(updateTags, lastRecords, sessionId, revision)

						if ok and result ~= true then
							flag6 = true
						end

						RunService.Heartbeat:Wait()
					end

					flag7 = false
				end)
			end

			local function refreshFieldEggs()
				local startGeneration = revision

				if lastRecords and next(espTags) == nil then
					requestTagUpdate()
				end

				local eggState = tbl.EggState
				local flag8 = type(eggState) == "table" and type(eggState.ReadFieldEggs) == "function"
				local records = nil

				if flag8 then
					local ok, result = pcall(eggState.ReadFieldEggs)
					ok = ok and type(result) == "table" and type(result.Records) == "table"
					records = nil

					if ok then
						records = result.Records
					end
				end

				if records == nil and rfEggWorldAskFieldEggSnapshot and os.clock() >= snapshotRetryAt then
					snapshotRetryAt = os.clock() + 30
					local ok, result = pcall(rfEggWorldAskFieldEggSnapshot.InvokeServer, rfEggWorldAskFieldEggSnapshot)

					if ok and type(result) == "table" and type(result.Records) == "table" then
						records = result.Records
					end
				end

				if startGeneration ~= revision or not flag4 then
					return
				end

				if records ~= nil then
					local recordsCopy = {}

					for k, record in pairs(records) do
						recordsCopy[k] = record
					end

					lastRecords = recordsCopy
				end

				if lastRecords then
					requestTagUpdate()
				end
			end

			local function scheduleFieldRefresh()
				task.spawn(pcall, refreshFieldEggs)
			end

			local function debouncedRefresh()
				if flag5 then
					return
				end
				flag5 = true

				task.delay(0.5, function()
					flag5 = false

					if flag4 then
						scheduleFieldRefresh()
					end
				end)
			end

			resizeAllTags = function()
				for _, eggTag in pairs(espTags) do
					applyTagSize(eggTag)
				end
			end

			local function stopEggMonitor()
				flag4 = false
				revision += 1
				sessionId += 1
				espModule.DisconnectAll(espConnections)
				clearAllTags()
			end

			local function startEggMonitor()
				if flag4 then
					scheduleFieldRefresh()
					return
				end
				flag4 = true
				local monitorGeneration = revision
				local eggState = tbl.EggState

				if type(eggState) == "table" then
					for _, eventName in ipairs({ "FieldRefreshed", "FieldShifted", "FieldGone", "FieldClaimed", "SnapshotRefreshed" }) do
						local eggEvent = eggState[eventName]

						if type(eggEvent) == "table" and type(eggEvent.Connect) == "function" then
							local ok, result = pcall(eggEvent.Connect, eggEvent, debouncedRefresh)

							if ok and result then
								table.insert(espConnections, result)
							end
						end
					end
				end

				for _, containerName in ipairs({ "AreaEggSlotsClient", "PlacedEggRenders" }) do
					local containerInst = workspace:FindFirstChild(containerName)

					if containerInst then
						table.insert(espConnections, containerInst.ChildAdded:Connect(debouncedRefresh))
						table.insert(espConnections, containerInst.ChildRemoved:Connect(debouncedRefresh))
					end
				end

				task.spawn(function()
					while monitorGeneration == revision do
						task.wait(10)
						if monitorGeneration == revision then
							debouncedRefresh()
							continue
						end
						break
					end
				end)

				task.spawn(function()
					while monitorGeneration == revision do
						task.wait(1)

						if monitorGeneration == revision then
							if espConfig.Info.Distance then
								requestTagUpdate()
							end

							continue
						end

						break
					end
				end)

				scheduleFieldRefresh()
			end

			local function syncEggMonitor()
				if espConfig.Eggs then
					startEggMonitor()
				else
					stopEggMonitor()
				end
			end

			espControls = { Eggs = nil }
			local eggToggleState = { Eggs = false }
			local flag8 = false

			local function applyEggToggle()
				if flag8 then
					return
				end
				local eggsEnabled = espModule.ReadToggle(espControls.Eggs, eggToggleState.Eggs)
				if eggsEnabled == espConfig.Eggs and flag4 == eggsEnabled then
					return
				end
				espConfig.Eggs = eggsEnabled
				syncEggMonitor()
			end

			addCleanup(function()
				flag8 = true
				espConfig.Eggs = false
				stopEggMonitor()
			end)

			normalizeInfoSet = function(infoOptions)
				local infoSet = {}

				if type(infoOptions) == "table" then
					for k, optionValue in pairs(infoOptions) do
						k = optionValue == true and type(k) == "string" and k
						local flag9

						if k then
							flag9 = k
						else
							flag9 = type(optionValue) == "string" and optionValue
						end

						flag9 = flag9 or nil

						if flag9 then
							infoSet[flag9] = true
						end
					end
				end

				return infoSet
			end

			espControls.Eggs = espSection:CreateToggle({
				Name = "ESP Eggs",
				Default = false,
				Callback = function(enabled)
					eggToggleState.Eggs = enabled == true
					espModule.SyncSoon(applyEggToggle)
				end,
			})
		end

		espSection:CreateToggle({
			Name = "ESP Fixed Size",
			Default = false,
			SubOf = espControls.Eggs,
			Callback = function(fixedSizeOn)
				local fixedSize = fixedSizeOn == true

				if espConfig.FixedSize ~= fixedSize then
					espConfig.FixedSize = fixedSize
					resizeAllTags()
				end
			end,
		})

		espSection:CreateToggle({
			Name = "ESP Own Base Eggs",
			Note = "Also show the eggs placed in your own base",
			Default = true,
			SubOf = espControls.Eggs,
			Callback = function(ownBaseOn)
				espConfig.OwnBase = ownBaseOn ~= false
				requestTagUpdate()
			end,
		})

		do
			local rarityOptions = { "Any" }
			local rarityValueByName = { Any = 0 }
			local eggNameOptions = {}
			local categoryByName = {}
			local mutationOptions = { "Any Mutation", "No Mutation" }
			local directory = tbl.Assets and tbl.Assets.Directory
			local rarityNameByNumber = {}
			local eggEntries = {}

			if type(directory) == "table" then
				for k, eggData in pairs(directory) do
					local rarity = type(eggData) == "table" and eggData.Rarity or nil
					local flag6 = type(rarity) == "table"

					if flag6 then
						flag6 = tonumber(rarity.RarityNumber or rarity.Rank)
					end

					flag6 = flag6 or nil

					if flag6 then
						local str = tostring(rarity.DisplayName or rarity._id or flag6)
						rarityNameByNumber[flag6] = rarityNameByNumber[flag6] or str

						table.insert(eggEntries, {
							Category = tostring(k),
							Name = tostring(eggData.DisplayName or k),
							Rarity = flag6,
							RarityName = str,
						})
					end
				end
			end

			local sortedRarities = {}

			for k in pairs(rarityNameByNumber) do
				table.insert(sortedRarities, k)
			end

			table.sort(sortedRarities)

			for _, rarityNumber in ipairs(sortedRarities) do
				local str = string.format("%d - %s", rarityNumber, rarityNameByNumber[rarityNumber])
				table.insert(rarityOptions, str)
				rarityValueByName[str] = rarityNumber
			end

			table.sort(eggEntries, function(entryA, entryB)
				if entryA.Rarity ~= entryB.Rarity then
					return entryA.Rarity > entryB.Rarity
				end
				return entryA.Name < entryB.Name
			end)

			for _, eggEntry in ipairs(eggEntries) do
				local str = string.format("%s [%s]", eggEntry.Name, eggEntry.RarityName)

				if categoryByName[str] then
					str = string.format("%s [%s] (%s)", eggEntry.Name, eggEntry.RarityName, eggEntry.Category)
				end

				table.insert(eggNameOptions, str)
				categoryByName[str] = eggEntry.Category
			end

			local mutationIds = {}
			local mutations = tbl.Mutations

			if type(mutations) == "table" and type(mutations.IdSet) == "table" then
				for k in pairs(mutations.IdSet) do
					table.insert(mutationIds, tostring(k))
				end
			end

			table.sort(mutationIds)

			for _, mutationId in ipairs(mutationIds) do
				table.insert(mutationOptions, mutationId)
			end

			local function rarityLabelFor(targetRarity)
				for _, rarityOption in ipairs(rarityOptions) do
					if rarityValueByName[rarityOption] == targetRarity then
						return rarityOption
					end
				end

				return rarityOptions[1]
			end

			espSection:CreateDropdown({
				Name = "ESP Min Rarity",
				Note = "Show eggs of the chosen rarity and every rarity above it",
				Options = rarityOptions,
				Default = rarityLabelFor(5),
				SubOf = espControls.Eggs,
				Callback = function(selectedRarity)
					espConfig.MinRarity = rarityValueByName[type(selectedRarity) == "table" and selectedRarity[1] or selectedRarity] or 0
					requestTagUpdate()
				end,
			})
		end

		fixNoneLabel(espSection:CreateMultiDropdown({
			Name = "ESP Show Info",
			Options = allColumns,
			Default = infoColumns,
			SubOf = espControls.Eggs,
			Callback = function(selectedInfo)
				espConfig.Info = normalizeInfoSet(selectedInfo)
				requestTagUpdate()
			end,
		}))

		do
			local unitConfig = {
				["K/s"] = { Min = 0, Max = 1000, Mult = 1000 },
				["M/s"] = { Min = 0, Max = 1000, Mult = 1000000 },
				["B/s"] = { Min = 0, Max = 100, Mult = 1e9 },
			}

			local minValue = 0
			local str = "M/s"

			local function setMinValue(value, unit)
				if value ~= nil then
					minValue = math.max(0, math.floor(tonumber(value) or minValue))
				end

				if unit ~= nil then
					str = tostring(unit)
				end

				espConfig.MinValue = minValue * (unitConfig[str] or unitConfig["M/s"]).Mult
				requestTagUpdate()
			end

			createValueSlider(espSection, {
				Name = "Min ESP Value",
				SubOf = espControls.Eggs,
				Legacy = "ESP Min Value",
				SectionName = "ESP",
				OnRaw = function(rawValue)
					setMinValue(math.floor(rawValue / 1000), "K/s")
				end,
			})
		end

		espSection:CreateSlider({
			Name = "ESP Egg Size",
			Min = 50,
			Max = 200,
			Default = 75,
			Increment = 5,
			Unit = "%",
			SubOf = espControls.Eggs,
			Callback = function(sizeValue)
				local num = tonumber(sizeValue)

				if num and espConfig.SizeScale ~= num / 100 then
					espConfig.SizeScale = num / 100
					resizeAllTags()
				end
			end,
		})

		do
			local guardLabelOffset = 1
			local guardScale = 0.75

			local guardStatePalettes = {
				Sleeping = espModule.Palettes.Accent,
				Waking = espModule.Palettes.Gold,
				Chasing = espModule.Palettes.Red,
			}

			local orange = espModule.Palettes.Orange
			local guardTags = {}
			local guardWatchConnections = {}
			local flag6 = false
			local guardRuntime = nil

			local function guardStateLabel(guard)
				local attribute = guard:GetAttribute("GuardState")
				if attribute == "Sleeping" then
					return "Sleeping"
				end

				if attribute == "Waking" then
					return "Waking Up"
				end

				if attribute == "Chasing" then
					local attribute2 = guard:GetAttribute("TargetPlayer")
					if attribute2 == tostring(localPlayer.UserId) then
						return "Chasing You"
					end
					local playerByUserId = tonumber(attribute2) and Players:GetPlayerByUserId(tonumber(attribute2))
					return playerByUserId and "Chasing " .. playerByUserId.DisplayName or "Chasing"
				end

				return attribute and tostring(attribute) or "Awake"
			end

			local function applyGuardTag(tagRecord, guardInst)
				local statePalette = guardStatePalettes[guardInst:GetAttribute("GuardState")] or orange
				tagRecord.Highlight.FillColor = statePalette.Outline
				tagRecord.Highlight.OutlineColor = statePalette.Outline
				espModule.SetRow(tagRecord.StateRow, guardStateLabel(guardInst), statePalette)
			end

			local function sizeGuardTag(tagWidget)
				local floor = math.floor
				tagWidget.Tag.Size = UDim2.fromOffset(espModule.ScaledWidth(115, guardScale), floor(espModule.RowHeight(guardScale) * 1.6))
			end

			local function removeGuardTag(adornee)
				local existingTag = guardTags[adornee]
				if not existingTag then
					return
				end
				guardTags[adornee] = nil
				espModule.DisconnectAll(existingTag.Connections)
				existingTag.Highlight:Destroy()
				existingTag.Tag:Destroy()
			end

			local function addGuardTag(guardName, adornee)
				if guardTags[adornee] then
					return
				end
				local guardRoot = espModule.FindGuardRoot(adornee)
				if not guardRoot then
					return
				end

				if not guardRuntime or not guardRuntime.Parent then
					guardRuntime = espModule.CreateRuntime()
				end

				local highlight = Instance.new("Highlight")
				highlight.Name = generateRandomId()
				highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				highlight.FillTransparency = 0.76
				highlight.OutlineTransparency = 0.02
				highlight.Adornee = adornee
				highlight.Parent = guardRuntime
				local ok, result, result2 = pcall(adornee.GetBoundingBox, adornee)
				local flag7 = ok and typeof(result) == "CFrame"
				local tagOffsetY = 6

				if flag7 then
					tagOffsetY = result.Position.Y + result2.Y * 0.5 - guardRoot.Position.Y + guardLabelOffset
				end

				local guardBillboard, guardTagFrame = espModule.CreateTag(guardRuntime, math.huge)
				guardBillboard.Adornee = guardRoot
				guardBillboard.StudsOffsetWorldSpace = Vector3.new(0, tagOffsetY, 0)
				local guardNameRow = espModule.CreateTextRow(guardTagFrame, espModule.StatusFont, 1, 0.45)
				local guardStateRow = espModule.CreateTextRow(guardTagFrame, espModule.StatusFont, 2, 0.55)
				local sheen = espModule.Palettes.Sheen
				espModule.SetRow(guardNameRow, tostring(guardName) .. " Guard", sheen)
				local guardTagRecord = { Highlight = highlight, Tag = guardBillboard, StateRow = guardStateRow, Connections = {} }
				guardTags[adornee] = guardTagRecord
				sizeGuardTag(guardTagRecord)
				applyGuardTag(guardTagRecord, adornee)

				local function refreshGuardTag()
					applyGuardTag(guardTagRecord, adornee)
				end

				table.insert(guardTagRecord.Connections, adornee:GetAttributeChangedSignal("GuardState"):Connect(refreshGuardTag))
				table.insert(guardTagRecord.Connections, adornee:GetAttributeChangedSignal("TargetPlayer"):Connect(refreshGuardTag))

				table.insert(guardTagRecord.Connections, adornee.AncestryChanged:Connect(function()
					if not adornee:IsDescendantOf(workspace) then
						removeGuardTag(adornee)
					end
				end))
			end

			local function clearGuardTags()
				flag6 = false
				espModule.DisconnectAll(guardWatchConnections)

				for k in pairs(guardTags) do
					removeGuardTag(k)
				end

				if guardRuntime then
					guardRuntime:Destroy()
					guardRuntime = nil
				end
			end

			local function startGuardWatch()
				if flag6 then
					return
				end
				flag6 = true
				guardWatchConnections = espModule.WatchGuards(addGuardTag)
			end

			local guardsToggle = nil
			local flag7 = false
			local flag8 = false

			local function syncGuardWatch()
				if flag8 then
					return
				end

				if espModule.ReadToggle(guardsToggle, flag7) then
					startGuardWatch()
				elseif flag6 then
					clearGuardTags()
				end
			end

			addCleanup(function()
				flag8 = true
				clearGuardTags()
			end)

			guardsToggle = espSection:CreateToggle({
				Name = "ESP Guards",
				Default = false,
				Callback = function(guardsOn)
					flag7 = guardsOn == true
					espModule.SyncSoon(syncGuardWatch)
				end,
			})

			espSection:CreateSlider({
				Name = "ESP Guard Size",
				Min = 50,
				Max = 200,
				Default = 75,
				Increment = 5,
				Unit = "%",
				SubOf = guardsToggle,
				Callback = function(guardSizeValue)
					local num = tonumber(guardSizeValue)

					if num and guardScale ~= num / 100 then
						guardScale = num / 100

						for _, guardTagEntry in pairs(guardTags) do
							sizeGuardTag(guardTagEntry)
						end
					end
				end,
			})
		end

		do
			local lostPartDefs = {
				{ Id = "LostPart1", Label = "Mechanical Gear" },
				{ Id = "LostPart2", Label = "Wiring Harness" },
			}

			local defaultPalette = espModule.PaletteFromColor(Color3.fromRGB(255, 216, 61))
			local accent = espModule.Palettes.Accent
			local lostPartRuntime = nil
			local lostPartTags = {}
			local flag6 = false
			local connection = nil
			local lostPartsToggle = nil
			local flag7 = false
			local flag8 = false

			local function removeLostPartTag(partId)
				local lostPartTag = lostPartTags[partId]
				if not lostPartTag then
					return
				end
				lostPartTags[partId] = nil

				pcall(function()
					lostPartTag.Highlight:Destroy()
					lostPartTag.Tag:Destroy()
				end)
			end

			local function updateLostParts()
				local drScrambleEvent = workspace:FindFirstChild("DrScrambleEvent")

				for _, partDef in ipairs(lostPartDefs) do
					local partModel = drScrambleEvent and drScrambleEvent:FindFirstChild(partDef.Id)
					local hitbox = partModel and (partModel:FindFirstChild("Hitbox", true) or partModel.PrimaryPart or partModel:FindFirstChildWhichIsA("BasePart", true))
					local partTagState = lostPartTags[partDef.Id]

					if partTagState and (partTagState.Model ~= partModel or not hitbox) then
						removeLostPartTag(partDef.Id)
						partTagState = nil
					end

					if hitbox and not partTagState then
						if not lostPartRuntime or not lostPartRuntime.Parent then
							lostPartRuntime = espModule.CreateRuntime()
						end

						local highlight = Instance.new("Highlight")
						highlight.Name = generateRandomId()
						highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						highlight.FillTransparency = 0.7
						highlight.OutlineTransparency = 0.02
						highlight.Adornee = partModel
						highlight.Parent = lostPartRuntime
						local partBillboard, partTagFrame = espModule.CreateTag(lostPartRuntime, 25000)
						partBillboard.Adornee = hitbox
						partBillboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
						local floor = math.floor
						partBillboard.Size = UDim2.fromOffset(espModule.ScaledWidth(160), floor(espModule.RowHeight() * 1.6))
						local partNameRow = espModule.CreateTextRow(partTagFrame, espModule.StatusFont, 1, 0.5)
						local partInfoRow = espModule.CreateTextRow(partTagFrame, espModule.StatusFont, 2, 0.5)
						espModule.SetRow(partNameRow, partDef.Label, espModule.Palettes.Sheen)
						partTagState = { Model = partModel, Hitbox = hitbox, Highlight = highlight, Tag = partBillboard, InfoRow = partInfoRow }
						lostPartTags[partDef.Id] = partTagState
					end

					if partTagState then
						local flag9 = type(saeApi.ScrambleLostPart) == "function" and saeApi.ScrambleLostPart(partDef.Id) == true
						local rowPalette = flag9 and accent or defaultPalette
						espModule.SetRow(partTagState.InfoRow, flag9 and "Collected" or string.format("%d studs", math.floor(saeApi.DistanceTo(partTagState.Hitbox.Position))), rowPalette)
						partTagState.Highlight.FillColor = rowPalette.Outline
						partTagState.Highlight.OutlineColor = rowPalette.Outline
					end
				end
			end

			local function clearLostPartTags()
				flag6 = false

				if connection then
					connection:Disconnect()
					connection = nil
				end

				for k in pairs(lostPartTags) do
					removeLostPartTag(k)
				end

				if lostPartRuntime then
					lostPartRuntime:Destroy()
					lostPartRuntime = nil
				end
			end

			local function startLostPartWatch()
				if flag6 then
					return
				end
				flag6 = true
				local scanTimer = 1

				connection = RunService.Heartbeat:Connect(function(deltaTime)
					scanTimer += deltaTime

					if scanTimer >= 0.3 then
						scanTimer = 0
						pcall(updateLostParts)
					end
				end)
			end

			local function syncLostParts()
				if flag8 then
					return
				end

				if espModule.ReadToggle(lostPartsToggle, flag7) then
					startLostPartWatch()
				elseif flag6 then
					clearLostPartTags()
				end
			end

			addCleanup(function()
				flag8 = true
				clearLostPartTags()
			end)

			lostPartsToggle = espSection:CreateToggle({
				Name = "ESP Lost Parts",
				Default = false,
				Callback = function(lostPartsOn)
					flag7 = lostPartsOn == true
					espModule.SyncSoon(syncLostParts)
				end,
			})
		end

		local TextService = game:GetService("TextService")
		local font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.ExtraBold, Enum.FontStyle.Normal)
		local nameGradientSequence

		do
			local colorSequence = ColorSequence.new
			local gradientKeypoints = {}
			local gradientStart = ColorSequenceKeypoint.new(0, Color3.fromRGB(138, 255, 205))
			local gradientMid = ColorSequenceKeypoint.new(0.5, Color3.fromRGB(125, 225, 255))
			gradientKeypoints[1] = gradientStart
			gradientKeypoints[2] = gradientMid

			do
				local values = table.pack(ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 135, 255)))
				table.move(values, 1, values.n, 3, gradientKeypoints)
			end

			nameGradientSequence = colorSequence(gradientKeypoints)
		end

		local colorSequence

		colorSequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(7, 73, 66)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(35, 17, 79)),
		})

		local flag6 = false
		local playerEspGeneration = 0
		local playerEspRuntime = nil
		local playerTags = {}
		local playerEspConnections = {}
		local avatarCache = {}
		local playerScale, playerInfoOptions, playersToggle, flag7, flag8

		do
			local textBoundsCache = {}
			playerScale = 0.75
			playerInfoOptions = { Name = true, Username = false, Avatar = false, Tool = true }
			playersToggle = nil
			flag7 = false
			flag8 = false

			local function normalizeAssetId(textureId)
				local str = tostring(textureId or "")
				if str:match("^%d+$") then
					return "rbxassetid://" .. str
				end
				return str
			end

			local function findToolIcon(tool)
				if not tool or not tool:IsA("Tool") then
					return ""
				end
				local iconId = normalizeAssetId(tool.TextureId)
				if iconId ~= "" then
					return iconId
				end

				for _, attributeName in ipairs({ "Icon", "Image", "Thumbnail", "TextureId" }) do
					local attribute = tool:GetAttribute(attributeName)
					if type(attribute) == "string" and normalizeAssetId(attribute) ~= "" then
						return normalizeAssetId(attribute)
					end
				end

				for _, descendant in ipairs(tool:GetDescendants()) do
					if descendant:IsA("Decal") or descendant:IsA("Texture") then
						iconId = normalizeAssetId(descendant.Texture)
					elseif descendant:IsA("ImageLabel") or descendant:IsA("ImageButton") then
						iconId = normalizeAssetId(descendant.Image)
					end

					if iconId ~= "" then
						return iconId
					end
				end

				return ""
			end

			local function playerTagHeight()
				local currentCamera = workspace.CurrentCamera
				return math.max(1, math.floor(math.clamp((currentCamera and currentCamera.ViewportSize.Y or 1080) * 0.024, 26, 35) * playerScale))
			end

			local function measureText(text, size)
				local str = text .. "@" .. size
				local cachedBounds = textBoundsCache[str]
				if cachedBounds then
					return cachedBounds
				end
				local getTextBoundsParams = Instance.new("GetTextBoundsParams")
				getTextBoundsParams.Text = text
				getTextBoundsParams.Font = font
				getTextBoundsParams.Size = size
				getTextBoundsParams.Width = 1000

				local ok, result = pcall(function()
					return TextService:GetTextBoundsAsync(getTextBoundsParams)
				end)

				getTextBoundsParams:Destroy()
				ok = ok and result.X

				if not ok then
					ok = (utf8.len(text) or #text) * size * 0.56
				end

				textBoundsCache[str] = ok
				return ok
			end

			local function setupUiStroke(uiStroke, color3, scaledThickness, fallbackThickness)
				uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
				uiStroke.Color = color3
				uiStroke.LineJoinMode = Enum.LineJoinMode.Round
				uiStroke.Transparency = 0

				uiStroke.Thickness = pcall(function()
					uiStroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
				end) and scaledThickness or fallbackThickness
			end

			local function createTextLabel(parent, zIndex)
				local textLabel = Instance.new("TextLabel")
				textLabel.Name = generateRandomId()
				textLabel.AnchorPoint = Vector2.new(0, 0.5)
				textLabel.BackgroundTransparency = 1
				textLabel.FontFace = font
				textLabel.Text = ""
				textLabel.TextScaled = true
				textLabel.TextStrokeTransparency = 1
				textLabel.TextXAlignment = Enum.TextXAlignment.Center
				textLabel.TextYAlignment = Enum.TextYAlignment.Center
				textLabel.ZIndex = zIndex
				textLabel.Parent = parent
				return textLabel
			end

			local function createImageLabel(parent, zIndex)
				local imageLabel = Instance.new("ImageLabel")
				imageLabel.Name = generateRandomId()
				imageLabel.AnchorPoint = Vector2.new(0, 0.5)
				imageLabel.BackgroundTransparency = 1
				imageLabel.ScaleType = Enum.ScaleType.Fit
				imageLabel.ZIndex = zIndex
				imageLabel.Parent = parent
				local uiAspectRatioConstraint = Instance.new("UIAspectRatioConstraint")
				uiAspectRatioConstraint.Name = generateRandomId()
				uiAspectRatioConstraint.AspectRatio = 1
				uiAspectRatioConstraint.Parent = imageLabel
				return imageLabel
			end

			local function layoutPlayerTag(tagState)
				local tagHeight = playerTagHeight()
				local visible = playerInfoOptions.Name == true or playerInfoOptions.Username == true
				local visible2 = playerInfoOptions.Avatar == true
				local visible3 = playerInfoOptions.Tool == true and tagState.ToolIcon.Image ~= ""
				local avatarHeight = visible2 and math.floor(tagHeight * 0.72) or 0
				local toolHeight = visible3 and math.floor(tagHeight * 0.82) or 0
				local nameHeight = math.floor(tagHeight * 0.7)
				local gapSize = math.max(1, math.floor(tagHeight * 0.04))
				local name = playerInfoOptions.Username == true and tagState.Player.Name or tagState.Player.DisplayName
				tagState.Name.Text = name
				tagState.Shadow.Text = name
				local nameWidth = visible and math.floor(math.clamp(measureText(name, nameHeight) + 4, nameHeight, 230)) or 0
				local cursorX = 0
				local avatarOffsetX = 0

				if visible2 then
					cursorX = 0 + avatarHeight
				end

				local nameOffsetX = 0

				if visible then
					if not (cursorX > 0) then
						nameOffsetX = cursorX
					else
						nameOffsetX = cursorX + gapSize
					end

					cursorX = nameOffsetX + nameWidth
				end

				local toolOffsetX = 0

				if visible3 then
					if not (cursorX > 0) then
						toolOffsetX = cursorX
					else
						toolOffsetX = cursorX + gapSize
					end

					cursorX = toolOffsetX + toolHeight
				end

				local totalWidth = math.max(cursorX, 1)
				local shadowOffsetX = 1 / totalWidth
				local shadowOffsetY = 1 / tagHeight
				tagState.Billboard.Size = UDim2.fromOffset(totalWidth, tagHeight)
				tagState.Avatar.Visible = visible2
				tagState.Name.Visible = visible
				tagState.Shadow.Visible = visible
				tagState.ToolIcon.Visible = visible3
				tagState.ToolShadow.Visible = visible3
				tagState.Avatar.Position = UDim2.fromScale(avatarOffsetX / totalWidth, 0.5)
				tagState.Avatar.Size = UDim2.fromScale(avatarHeight / totalWidth, avatarHeight / tagHeight)
				tagState.Name.Position = UDim2.fromScale(nameOffsetX / totalWidth, 0.5)
				tagState.Name.Size = UDim2.fromScale(nameWidth / totalWidth, nameHeight / tagHeight)
				tagState.Shadow.Position = UDim2.fromScale(nameOffsetX / totalWidth + shadowOffsetX, 0.5 + shadowOffsetY)
				tagState.Shadow.Size = tagState.Name.Size
				tagState.ToolIcon.Position = UDim2.fromScale(toolOffsetX / totalWidth, 0.5)
				tagState.ToolIcon.Size = UDim2.fromScale(toolHeight / totalWidth, toolHeight / tagHeight)
				tagState.ToolShadow.Position = UDim2.fromScale(toolOffsetX / totalWidth + shadowOffsetX, 0.5 + shadowOffsetY)
				tagState.ToolShadow.Size = tagState.ToolIcon.Size
			end

			local function createPlayerTag(player, adornee, headPart, adornee2)
				local highlight = Instance.new("Highlight")
				highlight.Name = generateRandomId()
				highlight.Adornee = adornee
				highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				highlight.FillColor = Color3.fromRGB(0, 67, 148)
				highlight.FillTransparency = 0.76
				highlight.OutlineColor = Color3.fromRGB(72, 207, 255)
				highlight.OutlineTransparency = 0.02
				highlight.Parent = playerEspRuntime
				adornee2 = adornee2 or headPart
				local tagStudsOffset = 3.1

				if adornee2 ~= headPart then
					tagStudsOffset = math.clamp(headPart.Position.Y - adornee2.Position.Y + 3.1, 3.8, 6)
				end

				local billboardGui = Instance.new("BillboardGui")
				billboardGui.Name = generateRandomId()
				billboardGui.Adornee = adornee2
				billboardGui.AlwaysOnTop = true
				billboardGui.LightInfluence = 0
				billboardGui.MaxDistance = math.huge
				billboardGui.Size = UDim2.fromOffset(1, 1)
				billboardGui.StudsOffsetWorldSpace = Vector3.new(0, tagStudsOffset, 0)
				billboardGui.Parent = playerEspRuntime
				local frame = Instance.new("Frame")
				frame.Name = generateRandomId()
				frame.Size = UDim2.fromScale(1, 1)
				frame.BackgroundTransparency = 1
				frame.Parent = billboardGui
				local avatarImage = createImageLabel(frame, 2)
				avatarImage.ScaleType = Enum.ScaleType.Crop
				local uiCorner = Instance.new("UICorner")
				uiCorner.Name = generateRandomId()
				uiCorner.CornerRadius = UDim.new(1, 0)
				uiCorner.Parent = avatarImage
				local shadowLabel = createTextLabel(frame, 1)
				shadowLabel.TextColor3 = Color3.fromRGB(7, 19, 34)
				shadowLabel.TextTransparency = 0.05
				local nameLabel = createTextLabel(frame, 2)
				nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				local uiStroke = Instance.new("UIStroke")
				uiStroke.Name = generateRandomId()
				setupUiStroke(uiStroke, Color3.fromRGB(255, 255, 255), 0.044, 1.4)
				uiStroke.Parent = nameLabel
				local uiGradient = Instance.new("UIGradient")
				uiGradient.Name = generateRandomId()
				uiGradient.Color = colorSequence
				uiGradient.Rotation = 90
				uiGradient.Parent = uiStroke
				local uiGradient2 = Instance.new("UIGradient")
				uiGradient2.Name = generateRandomId()
				uiGradient2.Color = nameGradientSequence
				uiGradient2.Rotation = 90
				uiGradient2.Parent = nameLabel
				local toolShadowImage = createImageLabel(frame, 1)
				toolShadowImage.ImageColor3 = Color3.fromRGB(0, 0, 0)
				toolShadowImage.ImageTransparency = 0.35

				local playerTagData = {
					Player = player,
					Highlight = highlight,
					Billboard = billboardGui,
					Avatar = avatarImage,
					Shadow = shadowLabel,
					Name = nameLabel,
					ToolShadow = toolShadowImage,
					ToolIcon = createImageLabel(frame, 2),
				}

				layoutPlayerTag(playerTagData)
				return playerTagData
			end

			local function restoreNameDisplay(nameTag)
				if nameTag.NameHumanoid and nameTag.NameHumanoid.Parent and nameTag.NameDistance ~= nil then
					pcall(function()
						nameTag.NameHumanoid.NameDisplayDistance = nameTag.NameDistance
					end)
				end

				nameTag.NameHumanoid = nil
				nameTag.NameDistance = nil
			end

			local function hideNameDisplay(hideTagState, character)
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if not humanoid then
					return
				end

				if hideTagState.NameHumanoid ~= humanoid then
					restoreNameDisplay(hideTagState)
					hideTagState.NameHumanoid = humanoid
					hideTagState.NameDistance = humanoid.NameDisplayDistance
				end

				pcall(function()
					humanoid.NameDisplayDistance = 0
				end)
			end

			local function clearPlayerTag(cleanupTag)
				espModule.DisconnectAll(cleanupTag.CharacterConnections)

				if cleanupTag.Tag then
					pcall(function()
						cleanupTag.Tag.Highlight:Destroy()
					end)

					pcall(function()
						cleanupTag.Tag.Billboard:Destroy()
					end)

					cleanupTag.Tag = nil
				end

				restoreNameDisplay(cleanupTag)
				cleanupTag.Character = nil
			end

			local function refreshToolIcon(toolTag)
				if not toolTag.Tag or not toolTag.Character then
					return
				end
				local toolIconId = findToolIcon(toolTag.Character:FindFirstChildOfClass("Tool"))
				toolTag.Tag.ToolIcon.Image = toolIconId
				toolTag.Tag.ToolShadow.Image = toolIconId
				layoutPlayerTag(toolTag.Tag)
			end

			local function loadAvatarImage(avatarTag, playerInst, version)
				local image = avatarCache[playerInst.UserId]

				if image == nil then
					local ok, result = pcall(function()
						return Players:GetUserThumbnailAsync(playerInst.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
					end)

					image = ok and result or ""
					avatarCache[playerInst.UserId] = image
				end

				if flag6 and avatarTag.Version == version and avatarTag.Tag then
					avatarTag.Tag.Avatar.Image = image
				end
			end

			local function attachPlayerTag(attachTagState, ownerPlayer, character)
				clearPlayerTag(attachTagState)
				attachTagState.Version = attachTagState.Version + 1
				local version = attachTagState.Version
				if not flag6 or not character then
					return
				end
				attachTagState.Character = character

				task.spawn(function()
					local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 5)
					if not flag6 or attachTagState.Version ~= version or not head or not head:IsA("BasePart") or not character:IsDescendantOf(workspace) then
						return
					end

					if not playerEspRuntime or not playerEspRuntime.Parent then
						playerEspRuntime = espModule.CreateRuntime()
					end

					local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
					attachTagState.Tag = createPlayerTag(ownerPlayer, character, head, humanoidRootPart and humanoidRootPart:IsA("BasePart") and humanoidRootPart or nil)
					hideNameDisplay(attachTagState, character)

					local function refreshTagTool()
						task.defer(function()
							if flag6 and attachTagState.Version == version then
								refreshToolIcon(attachTagState)
							end
						end)
					end

					table.insert(attachTagState.CharacterConnections, character.ChildAdded:Connect(function(child)
						if child:IsA("Tool") then
							refreshTagTool()
						elseif child:IsA("Humanoid") then
							hideNameDisplay(attachTagState, character)
						end
					end))

					table.insert(attachTagState.CharacterConnections, character.ChildRemoved:Connect(function(child)
						if child:IsA("Tool") then
							refreshTagTool()
						end
					end))

					table.insert(attachTagState.CharacterConnections, character.AncestryChanged:Connect(function()
						if attachTagState.Version == version and not character:IsDescendantOf(workspace) then
							attachTagState.Version = attachTagState.Version + 1
							clearPlayerTag(attachTagState)
						end
					end))

					refreshToolIcon(attachTagState)
					loadAvatarImage(attachTagState, ownerPlayer, version)
				end)
			end

			local function removePlayerTag(player)
				local storedTag = playerTags[player]
				if not storedTag then
					return
				end
				storedTag.Version = storedTag.Version + 1
				clearPlayerTag(storedTag)
				espModule.DisconnectAll(storedTag.PlayerConnections)
				playerTags[player] = nil
			end

			local function addPlayerTag(player)
				if player == localPlayer or playerTags[player] then
					return
				end

				local newTagState = {
					Version = 0,
					Character = nil,
					Tag = nil,
					NameHumanoid = nil,
					NameDistance = nil,
					CharacterConnections = {},
					PlayerConnections = {},
				}

				playerTags[player] = newTagState

				table.insert(newTagState.PlayerConnections, player.CharacterAdded:Connect(function(character)
					attachPlayerTag(newTagState, player, character)
				end))

				table.insert(newTagState.PlayerConnections, player.CharacterRemoving:Connect(function(character)
					if newTagState.Character == character then
						newTagState.Version = newTagState.Version + 1
						clearPlayerTag(newTagState)
					end
				end))

				attachPlayerTag(newTagState, player, player.Character)
			end

			local function relayoutPlayerTags()
				for _, existingTagState in pairs(playerTags) do
					if existingTagState.Tag then
						layoutPlayerTag(existingTagState.Tag)
					end
				end
			end

			local function stopPlayerEsp()
				flag6 = false
				playerEspGeneration += 1
				espModule.DisconnectAll(playerEspConnections)
				local playerList = {}

				for k in pairs(playerTags) do
					table.insert(playerList, k)
				end

				for _, playerObj in ipairs(playerList) do
					removePlayerTag(playerObj)
				end

				if playerEspRuntime then
					playerEspRuntime:Destroy()
					playerEspRuntime = nil
				end
			end

			local function startPlayerEsp()
				if flag6 then
					return
				end
				flag6 = true
				playerEspGeneration += 1
				local espGeneration = playerEspGeneration
				playerEspRuntime = espModule.CreateRuntime()

				for _, player in ipairs(Players:GetPlayers()) do
					addPlayerTag(player)
				end

				table.insert(playerEspConnections, Players.PlayerAdded:Connect(addPlayerTag))
				table.insert(playerEspConnections, Players.PlayerRemoving:Connect(removePlayerTag))
				local currentCamera = workspace.CurrentCamera

				if currentCamera then
					table.insert(playerEspConnections, currentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(relayoutPlayerTags))
				end

				task.spawn(function()
					while true do
						if flag6 and espGeneration == playerEspGeneration then
							task.wait(1)

							if not (not flag6 or espGeneration ~= playerEspGeneration) then
								for k, playerTagState in pairs(playerTags) do
									local character = k.Character
									local adornee = playerTagState.Tag and playerTagState.Tag.Billboard.Parent and playerTagState.Tag.Billboard.Adornee and playerTagState.Tag.Billboard.Adornee:IsDescendantOf(workspace)

									if character and character:IsDescendantOf(workspace) and (playerTagState.Character ~= character or not adornee) then
										attachPlayerTag(playerTagState, k, character)
									end
								end

								continue
							end
						end

						break
					end
				end)
			end

			local function syncPlayerEsp()
				if flag8 then
					return
				end

				if espModule.ReadToggle(playersToggle, flag7) then
					startPlayerEsp()
				elseif flag6 then
					stopPlayerEsp()
				end
			end

			addCleanup(function()
				flag8 = true
				stopPlayerEsp()
			end)

			playersToggle = espSection:CreateToggle({
				Name = "ESP Players",
				Default = false,
				Callback = function(playersOn)
					flag7 = playersOn == true
					espModule.SyncSoon(syncPlayerEsp)
				end,
			})

			fixNoneLabel(espSection:CreateMultiDropdown({
				Name = "ESP Player Info",
				Options = { "Name", "Username", "Avatar", "Tool" },
				Default = { "Name", "Tool" },
				SubOf = playersToggle,
				Callback = function(selectedOptions)
					local playerInfoSet = { Name = false, Username = false, Avatar = false, Tool = false }

					if type(selectedOptions) == "table" then
						for k, selectedValue in pairs(selectedOptions) do
							if type(selectedValue) == "string" and playerInfoSet[selectedValue] ~= nil then
								playerInfoSet[selectedValue] = true
							elseif type(k) == "string" and selectedValue == true and playerInfoSet[k] ~= nil then
								playerInfoSet[k] = true
							end
						end
					end

					playerInfoOptions = playerInfoSet
					relayoutPlayerTags()
				end,
			}))

			espSection:CreateSlider({
				Name = "ESP Player Size",
				Min = 50,
				Max = 200,
				Default = 75,
				Increment = 5,
				Unit = "%",
				SubOf = playersToggle,
				Callback = function(playerSizeValue)
					local num = tonumber(playerSizeValue)

					if num and playerScale ~= num / 100 then
						playerScale = math.clamp(num / 100, 0.5, 2)
						relayoutPlayerTags()
					end
				end,
			})
		end
	end

	local slideInTime = 3
	local stealScanInterval = 0.002
	local snapshotTimeout = 4
	local slideOvershoot = 1.03
	local tweenInfo3 = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local tweenInfo4 = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local tweenInfo5 = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local TweenService = game:GetService("TweenService")
	local color3 = Color3.fromRGB
	local makeColorSequence

	makeColorSequence = function(keypointList)
		local keypoints = {}

		for i, keypoint in ipairs(keypointList) do
			keypoints[i] = ColorSequenceKeypoint.new(keypoint[1], keypoint[2])
		end

		return ColorSequence.new(keypoints)
	end

	local stealStyles = {}

	do
		local hud = {}
		local hudKeypoints = {}
		local hudStart = { 0, color3(0, 118, 255) }
		local hudEnd = { 1, color3(72, 204, 255) }
		hudKeypoints[1] = hudStart
		hudKeypoints[2] = hudEnd
		hud.Color = makeColorSequence(hudKeypoints)
		hud.Rotation = -90
		hud.Stroke = color3(0, 28, 76)
		hud.Light = color3(172, 226, 255)
		stealStyles.Hud = hud
	end

	do
		local steal = {}
		local stealKeypoints = {}
		local stealStart = { 0, color3(60, 255, 0) }
		local stealEnd = { 1, color3(136, 255, 0) }
		stealKeypoints[1] = stealStart
		stealKeypoints[2] = stealEnd
		steal.Color = makeColorSequence(stealKeypoints)
		steal.Rotation = -90
		steal.Stroke = color3(11, 72, 0)
		steal.Light = color3(190, 255, 180)
		stealStyles.Steal = steal
	end

	do
		local queued = {}
		local queuedKeypoints = {}
		local queuedStart = { 0, color3(118, 118, 132) }
		local queuedEnd = { 1, color3(172, 172, 186) }
		queuedKeypoints[1] = queuedStart
		queuedKeypoints[2] = queuedEnd
		queued.Color = makeColorSequence(queuedKeypoints)
		queued.Rotation = -90
		queued.Stroke = color3(28, 28, 34)
		queued.Light = color3(214, 214, 226)
		stealStyles.Queued = queued
	end

	do
		local priorityOn = {}
		local priorityKeypoints = {}
		local priorityStart = { 0, color3(255, 247, 0) }
		local priorityEnd = { 1, color3(255, 136, 0) }
		priorityKeypoints[1] = priorityStart
		priorityKeypoints[2] = priorityEnd
		priorityOn.Color = makeColorSequence(priorityKeypoints)
		priorityOn.Rotation = 90
		priorityOn.Stroke = color3(0, 0, 0)
		priorityOn.Light = color3(132, 112, 0)
		stealStyles.PriorityOn = priorityOn
	end

	do
		local cancel = {}
		local cancelKeypoints = {}
		local cancelStart = { 0, color3(214, 17, 17) }
		local cancelEnd = { 1, color3(253, 20, 20) }
		cancelKeypoints[1] = cancelStart
		cancelKeypoints[2] = cancelEnd
		cancel.Color = makeColorSequence(cancelKeypoints)
		cancel.Rotation = -90
		cancel.Stroke = color3(72, 0, 0)
		cancel.Light = color3(255, 103, 103)
		stealStyles.Cancel = cancel
	end

	do
		local Linkhive = {}
		local linkhiveKeypoints = {}
		local linkhiveStart = { 0, color3(132, 74, 255) }
		local linkhiveMid1 = { 0.34, color3(178, 74, 255) }
		local linkhiveMid2 = { 0.6, color3(255, 104, 206) }
		local linkhiveMid3 = { 0.78, color3(255, 168, 232) }
		local linkhiveEnd = { 1, color3(146, 66, 255) }
		linkhiveKeypoints[1] = linkhiveStart
		linkhiveKeypoints[2] = linkhiveMid1
		linkhiveKeypoints[3] = linkhiveMid2
		linkhiveKeypoints[4] = linkhiveMid3
		linkhiveKeypoints[5] = linkhiveEnd
		Linkhive.Color = makeColorSequence(linkhiveKeypoints)
		Linkhive.Rotation = -115
		Linkhive.Stroke = color3(44, 10, 80)
		Linkhive.Light = color3(226, 178, 255)
		stealStyles.Linkhive = Linkhive
	end

	do
		local c3 = Color3.fromRGB
		local function moonStyle(style, a, b, strokeColor, fill)
			style.Color = ColorSequence.new(a, b)
			style.Rotation = 0
			style.Stroke = strokeColor
			style.StrokeSeq = ColorSequence.new({
				ColorSequenceKeypoint.new(0, strokeColor),
				ColorSequenceKeypoint.new(0.5, strokeColor:Lerp(c3(58, 42, 0), 0.65)),
				ColorSequenceKeypoint.new(1, strokeColor),
			})
			style.Fill = fill or c3(0, 0, 0)
			style.Light = strokeColor
		end
		local UC = LinkhiveLib.UI.C
		moonStyle(stealStyles.Hud, UC.TEXT, UC.TEXT, UC.BORDER, UC.DEEP1)
		moonStyle(stealStyles.Steal, UC.MOONTEXT, UC.MOONTEXT, UC.MOON, UC.MOON)
		moonStyle(stealStyles.Queued, UC.TEXT, UC.SILVER, UC.BORDER, UC.ROW)
		moonStyle(stealStyles.PriorityOn, UC.MOON2, UC.MOON2, UC.MOON, UC.DEEP2)
		moonStyle(stealStyles.Cancel, UC.RED, UC.RED, UC.RED, UC.DEEP1)

		LinkhiveLib.ThemeHooks[#LinkhiveLib.ThemeHooks + 1] = function(mapColor, mapSeq)
			for _, st in pairs(stealStyles) do
				if type(st) == "table" then
					for k, v in pairs(st) do
						local t = typeof(v)

						if t == "Color3" then
							st[k] = mapColor(v)
						elseif t == "ColorSequence" then
							st[k] = mapSeq(v)
						end
					end
				end
			end
		end
		LinkhiveLib.RunThemeHooksFrom("Moon")
	end

	local buildEggStyle

	do
		local secretKeypoints = {}
		local secretStart = { 0, color3(255, 255, 255) }
		local secretMid1 = { 0.2, color3(206, 212, 224) }
		local secretMid2 = { 0.42, color3(74, 80, 94) }
		local secretMid3 = { 0.58, color3(42, 46, 56) }
		local secretMid4 = { 0.78, color3(158, 166, 182) }
		local secretEnd = { 1, color3(250, 252, 255) }
		secretKeypoints[1] = secretStart
		secretKeypoints[2] = secretMid1
		secretKeypoints[3] = secretMid2
		secretKeypoints[4] = secretMid3
		secretKeypoints[5] = secretMid4
		secretKeypoints[6] = secretEnd
		local secretSequence = makeColorSequence(secretKeypoints)
		local eggStyleCache = {}
		local rarityGradients = nil

		buildEggStyle = function(assetCategory)
			local cachedStyle = eggStyleCache[assetCategory]
			if cachedStyle then
				return cachedStyle
			end
			local directory = tbl.Assets and tbl.Assets.Directory
			local flag4 = type(directory) == "table" and directory[assetCategory] or nil
			local rarity = type(flag4) == "table" and type(flag4.Rarity) == "table" and flag4.Rarity or nil
			local rarityGradient = rarity and rarity.RarityGradient or nil

			if rarity and typeof(rarityGradient) ~= "Instance" then
				if rarityGradients == nil then
					local assets = ReplicatedStorage:FindFirstChild("Assets")
					assets = assets and assets:FindFirstChild("UI")
					rarityGradients = assets and assets:FindFirstChild("RarityGradients") or false
				end

				rarityGradient = rarityGradients

				if rarityGradients then
					rarityGradient = rarityGradients:FindFirstChild(tostring(rarity._id or rarity.DisplayName or ""))
				end

				rarityGradient = rarityGradient and rarityGradient:FindFirstChild("RarityGradient") or nil
			end

			local str

			if rarity then
				str = tostring(rarity.DisplayName or rarity._id or "")
			else
				str = rarity
			end

			str = str or ""
			local color4 = rarity and typeof(rarity.Color) == "Color3" and rarity.Color or color3(255, 255, 255)
			local color5 = makeColorSequence({ { 0, color4 }, { 1, color4 } })
			local gradientRotation

			if string.upper(str) == "SECRET" then
				gradientRotation = 90
				color5 = secretSequence
			else
				local isUIGradient = typeof(rarityGradient) == "Instance" and rarityGradient:IsA("UIGradient")
				gradientRotation = 90

				if isUIGradient then
					color5 = rarityGradient.Color
					gradientRotation = rarityGradient.Rotation
				end
			end

			local icon = type(flag4) == "table" and flag4.Icon or nil

			if tonumber(icon) then
				icon = "rbxassetid://" .. tostring(icon)
			end

			local styleRecord = {}
			local flag5 = type(flag4) == "table"
			local name

			if flag5 then
				name = tostring(flag4.DisplayName or assetCategory)
			else
				name = flag5
			end

			styleRecord.Name = name or tostring(assetCategory)
			styleRecord.Icon = icon and tostring(icon) or ""
			local rarityNumber

			if rarity then
				rarityNumber = tonumber(rarity.RarityNumber or rarity.Rank)
			else
				rarityNumber = rarity
			end

			styleRecord.RarityNumber = rarityNumber or 0
			styleRecord.GradientColor = color5
			styleRecord.GradientRotation = gradientRotation
			styleRecord.EarningRate = type(flag4) == "table" and tonumber(flag4.EarningRate) or 0
			eggStyleCache[assetCategory] = styleRecord
			return styleRecord
		end
	end

	local computeEggValue

	computeEggValue = function(egg, styleInfo)
		local assetScale = tonumber(egg.AssetScale) or 1
		local scaleFactor = assetScale > 5 and (assetScale / 5) ^ 1.2 * 19.637875755794113 or assetScale ^ 1.85
		local mutations = type(egg.Mutations) == "table" and egg.Mutations or {}

		if #mutations == 0 and type(egg.BaseMutation) == "string" and egg.BaseMutation ~= "" then
			mutations = { egg.BaseMutation }
		end

		local mutations2 = tbl.Mutations
		local flag4 = type(mutations2) == "table" and type(mutations2.EarningsFor) == "function"
		local mutationMultiplier = 1

		if flag4 then
			local ok, result = pcall(mutations2.EarningsFor, mutations)
			ok = ok and type(result) == "number"
			local defaultMultiplier = 1

			if ok then
				mutationMultiplier = result
			else
				mutationMultiplier = defaultMultiplier
			end
		end

		return styleInfo.EarningRate * scaleFactor * mutationMultiplier
	end

	local formatMoney
	local unitSuffixes = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx" }

	formatMoney = function(amount)
		local numericValue = tonumber(amount) or 0
		local suffixIndex = 1

		while numericValue >= 1000 and suffixIndex < #unitSuffixes do
			numericValue /= 1000
			suffixIndex += 1
		end

		local str = suffixIndex == 1 and tostring(math.floor(numericValue)) or string.format("%.1f", math.floor(numericValue * 10) / 10)
		local str2 = unitSuffixes[suffixIndex] .. "/s"
		return "$" .. string.gsub(str, "%.0$", "") .. str2
	end

	local setLabelText

	setLabelText = function(label, text)
		if label and label.Text ~= text then
			label.Text = text
		end
	end

	local flag4 = false
	local panelGeneration = 0
	local hudRefs = nil
	local spareOverlay = nil
	local spareButton = nil
	local imageLabel = nil
	local windowFrame = nil
	local panelFrame = nil
	local position = nil
	local title = nil
	local sparePanelSlot = nil
	local eggListFrame = nil
	local sparePanelFrame = nil
	local flag6 = false
	local panelOpenState = linkhiveWindow:CreateState({ Name = "Steal Panel Open", Default = true })
	local flag7 = false
	local tween = nil
	local tween2 = nil
	local sparePanelTimer = 0
	local toolbar = nil
	local stealPanelRefs = nil
	local spareSortIndex = 1
	local rowByUid = {}
	local recordByUid = {}
	local stealPanelConnections = {}
	local uiStroke, thickness, flag8, flag9, flag10, ensureStealPanel, findGameHudRefs, cloneWithoutScripts, scrambleNames, uiMetrics
	local applyStrokeRatios, refreshStrokeRatios

	do
		local obj = setmetatable({}, { __mode = "k" })
		uiStroke = nil
		thickness = nil
		flag8 = false
		flag9 = false
		flag10 = false
		ensureStealPanel = nil

		findGameHudRefs = function()
			local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
			local hud = playerGui and playerGui:FindFirstChild("HUD")
			local gameHUD = hud and hud:FindFirstChild("GameHUD")
			local rightButtons = gameHUD and gameHUD:FindFirstChild("RightButtons")
			local activePets = playerGui and playerGui:FindFirstChild("ActivePets")

			local hudElementRefs = {
				Hud = hud,
				GameHud = gameHUD,
				Column = rightButtons,
				Eggs = rightButtons and rightButtons:FindFirstChild("EggsButton"),
				Pets = rightButtons and rightButtons:FindFirstChild("PetsButton"),
				ActivePets = activePets,
				GrowingEggs = playerGui and playerGui:FindFirstChild("GrowingEggs"),
			}

			if not (hud and gameHUD and rightButtons and hudElementRefs.Eggs and hudElementRefs.Pets and activePets and activePets:FindFirstChild("Frame")) then
				return nil
			end
			return hudElementRefs
		end

		cloneWithoutScripts = function(sourceInst)
			local ok, result = pcall(function()
				return sourceInst:Clone()
			end)

			if not ok or typeof(result) ~= "Instance" then
				return nil
			end

			for _, descendant in ipairs(result:GetDescendants()) do
				if descendant:IsA("LuaSourceContainer") then
					descendant:Destroy()
				end
			end

			return result
		end

		scrambleNames = function(targetInst)
			targetInst.Name = generateRandomId()

			for _, descendant in ipairs(targetInst:GetDescendants()) do
				descendant.Name = generateRandomId()
			end
		end

		local basePanelThickness = 2.3120369911193848
		local panelRefWidth = 556
		local buttonRefWidth = 86.24
		uiMetrics = { Panel = basePanelThickness, Hud = basePanelThickness }

		local function computeStrokeThickness(usePanelWidth)
			if usePanelWidth then
				local x = panelFrame and panelFrame.AbsoluteSize.X or 0
				return x > 0 and basePanelThickness * x / panelRefWidth or nil
			end
			local button = spareButton and spareButton.Button
			button = button and button.Size.X.Offset or 0
			return button > 0 and basePanelThickness * button / buttonRefWidth or nil
		end

		local function applyStrokeThickness(strokeInst, ratioInfo)
			local thickness = computeStrokeThickness(ratioInfo.Panel)

			if thickness and strokeInst.Parent then
				strokeInst.Thickness = ratioInfo.Ratio * thickness
			end
		end

		applyStrokeRatios = function(rootInst, usePanel)
			local panel = usePanel and uiMetrics.Panel or uiMetrics.Hud

			if not panel or panel <= 0 then
				panel = 2.3120369911193848
			end

			for _, descendant in ipairs(rootInst:GetDescendants()) do
				if descendant:IsA("UIStroke") then
					local ok, result = pcall(function()
						return descendant.StrokeSizingMode
					end)

					if not ok or result ~= Enum.StrokeSizingMode.ScaledSize then
						local ratioRecord = { Ratio = descendant.Thickness / panel, Panel = usePanel == true }
						obj[descendant] = ratioRecord
						applyStrokeThickness(descendant, ratioRecord)
					end
				end
			end
		end

		refreshStrokeRatios = function()
			for k, storedRatio in pairs(obj) do
				applyStrokeThickness(k, storedRatio)
			end
		end
	end

	local applyStyle

	--!mv:omit
	local function applyStyleImpl(widget, style)
		if not widget or widget.Style == style then
			return
		end
		local hadStyle = widget.Style ~= nil
		widget.Style = style
		if hadStyle and widget.Pulse then
			task.spawn(widget.Pulse)
		end

		if widget.Gradient then
			widget.Gradient.Color = style.Color
			widget.Gradient.Rotation = style.Rotation
		end

		if widget.Stroke then
			if widget.Stroke:IsA("UIGradient") then
				widget.Stroke.Color = style.StrokeSeq or ColorSequence.new(style.Stroke)
			else
				widget.Stroke.Color = style.Stroke
			end
		end

		if style.Fill and widget.Button then
			widget.Button.BackgroundColor3 = style.Fill
		end

		if widget.Light then
			widget.Light.Color = style.Light
		end
	end
	applyStyle = applyStyleImpl

	local setupHoverFx

	--!mv:omit
	local function setupHoverFxImpl(buttonWidget)
		if not buttonWidget then
			return
		end
		local scale = buttonWidget.Scale

		if not scale then
			scale = Instance.new("UIScale")
			scale.Parent = buttonWidget.Button
			buttonWidget.Scale = scale
		end

		local function tweenScale(scaleValue)
			TweenService:Create(scale, tweenInfo5, { Scale = scaleValue }):Play()
		end

		buttonWidget.Button.MouseEnter:Connect(function()
			tweenScale(1.08)
		end)

		buttonWidget.Button.MouseLeave:Connect(function()
			tweenScale(1)
		end)

		buttonWidget.Button.MouseButton1Down:Connect(function()
			tweenScale(0.94)
		end)

		buttonWidget.Button.MouseButton1Up:Connect(function()
			tweenScale(1.08)
		end)
	end
	setupHoverFx = setupHoverFxImpl

	local playShimmer

	do
		local tweenInfo6 = TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tweenInfo7 = TweenInfo.new(6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tweenInfo8 = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local activeShimmerTweens = {}

		--!mv:omit
		local function playShimmerImpl(styledWidget)
			for _, shimmerTween in ipairs(activeShimmerTweens) do
				pcall(function()
					shimmerTween:Cancel()
				end)
			end

			table.clear(activeShimmerTweens)
			if not styledWidget or LinkhiveLib.NoAnim then
				return
			end

			local function trackTween(tween3)
				activeShimmerTweens[#activeShimmerTweens + 1] = tween3
				tween3:Play()
			end

			local gradient = styledWidget.Gradient

			if gradient then
				gradient.Rotation = -115
				gradient.Offset = Vector2.new(-0.30000001192092896, 0)
				trackTween(TweenService:Create(gradient, tweenInfo6, { Offset = Vector2.new(0.30000001192092896, 0) }))
				trackTween(TweenService:Create(gradient, tweenInfo7, { Rotation = -65 }))
			end

			local light = styledWidget.Light

			if light then
				light.Color = color3(255, 233, 168)
				trackTween(TweenService:Create(light, tweenInfo8, { Color = color3(255, 252, 235) }))
			end
		end
		playShimmer = playShimmerImpl
	end

	do
		local setIdentity = setthreadidentity or set_thread_identity

		local function readFieldRecords()
			local eggState = tbl.EggState

			if type(eggState) == "table" and type(eggState.ReadFieldEggs) == "function" then
				local records = nil

				task.spawn(function()
					local ok, result = pcall(eggState.ReadFieldEggs)

					if ok and type(result) == "table" and type(result.Records) == "table" and next(result.Records) ~= nil then
						records = result.Records
					end
				end)

				if type(setIdentity) == "function" then
					pcall(setIdentity, 8)
				end

				if records then
					return records
				end
			end

			local rfEggWorldAskFieldEggSnapshot = networking:FindFirstChild("RF/EggWorld/AskFieldEggSnapshot")
			if not rfEggWorldAskFieldEggSnapshot or not rfEggWorldAskFieldEggSnapshot:IsA("RemoteFunction") then
				return nil
			end
			local flag11 = false
			local records = nil

			task.spawn(function()
				local ok, result = pcall(rfEggWorldAskFieldEggSnapshot.InvokeServer, rfEggWorldAskFieldEggSnapshot)

				if ok and type(result) == "table" and type(result.Records) == "table" then
					records = result.Records
				end

				flag11 = true
			end)

			local now = os.clock()

			while not flag11 and os.clock() - now < snapshotTimeout do
				RunService.Heartbeat:Wait()
			end

			return records
		end

		local function isGrowingEggsOpen()
			local flag11 = hudRefs ~= nil

			if flag11 then
				flag11 = hudRefs.ActivePets and hudRefs.ActivePets.Enabled or hudRefs.GrowingEggs and hudRefs.GrowingEggs.Enabled
			end

			return flag11 or false
		end

		local function slideHudColumn(slideOut, instant)
			local column = hudRefs and hudRefs.Column
			if not column or not column.Parent then
				return
			end

			if tween2 then
				tween2:Cancel()
				tween2 = nil
			end

			local position2 = column.Position
			local udim2 = UDim2.new(position2.X.Scale, slideOut and math.ceil(column.AbsoluteSize.X * slideOvershoot) or 0, position2.Y.Scale, position2.Y.Offset)
			if instant then
				column.Position = udim2
				return
			end
			tween2 = TweenService:Create(column, slideOut and tweenInfo3 or tweenInfo4, { Position = udim2 })
			tween2:Play()
		end

		local unusedScanDelay = 0.106

		--!mv:omit
		local function setButtonVisible(targetRow, visible)
			if targetRow and targetRow.Button.Visible ~= visible then
				targetRow.Button.Visible = visible
			end
		end

		--!mv:omit
		local function updateRowRank(row, rank, badgeStyle, totalCount)
			local visible = rank ~= nil
			row.Rank = rank
			setButtonVisible(row.Steal, not visible)
			setButtonVisible(row.Up, visible)
			setButtonVisible(row.Down, visible)
			setButtonVisible(row.Cancel, visible)

			if visible then
				applyStyle(row.Up, rank > 1 and stealStyles.Hud or stealStyles.Queued)
				applyStyle(row.Down, rank < (totalCount or rank) and stealStyles.Hud or stealStyles.Queued)
			end

			applyStyle(row.Star, rank == 1 and stealStyles.PriorityOn or stealStyles.Queued)

			if row.Badge then
				if row.Badge.Visible ~= visible then
					row.Badge.Visible = visible
				end

				if visible then
					setLabelText(row.Badge, "#" .. rank)
					badgeStyle = badgeStyle and stealStyles.Steal or stealStyles.PriorityOn

					if row.BadgeStyle ~= badgeStyle and row.BadgeGradient then
						row.BadgeStyle = badgeStyle
						row.BadgeGradient.Color = badgeStyle.Color
						row.BadgeGradient.Rotation = 90
					end
				end
			end
		end

		local flagReady = false
		local win = nil

		local function syncToolbar()
			if not toolbar then
				return
			end
			local autoStealOn = saeApi.Toggle(autoStealToggle, false)

			if toolbar.On ~= autoStealOn then
				toolbar.On = autoStealOn
				toolbar.ToggleHandle:Set(autoStealOn, false)
			end

			local method = saeApi.Method.Current()

			if toolbar.Mode ~= method then
				toolbar.Mode = method
				toolbar.GuardHandle:Set(method)
				local methodHandle = saeApi.SafeCarry.MethodHandle

				if saeApi.MethodReady and methodHandle and type(methodHandle.Set) == "function" then
					pcall(methodHandle.Set, methodHandle, method, false)
				end
			end

			if toolbar.SortShown ~= stealPriority then
				toolbar.SortShown = stealPriority
				toolbar.SortHandle.SetText(tostring(stealPriority))
			end
		end

		local cancelCooldown = 4
		local cancelUntilByUid = {}
		local orderByUid = {}

		local function rebuildRows()
			if not eggListFrame then
				return
			end
			syncToolbar()
			local sortedRows = {}

			for _, record in pairs(recordByUid) do
				table.insert(sortedRows, record)
			end

			local planOrder = {}
			local planHeroUid = nil

			if type(saeApi.StealPlan) == "function" then
				task.spawn(function()
					local ok, result, result2 = pcall(saeApi.StealPlan)

					if ok and type(result) == "table" then
						planOrder = result
						planHeroUid = result2
					end
				end)
			end

			local planIndexByUid = {}

			for i, planUid in ipairs(planOrder) do
				if planIndexByUid[planUid] == nil then
					planIndexByUid[planUid] = i
				end
			end

			local sortMode = stealPriority

			table.sort(sortedRows, function(rowA, rowB)
				local indexA = planIndexByUid[rowA.Uid]
				local indexB = planIndexByUid[rowB.Uid]
				if indexA ~= nil ~= (indexB ~= nil) then
					return indexA ~= nil
				end

				if indexA and indexB then
					return indexA < indexB
				end

				if sortMode == stealPriorityOptions[1] and rowA.Style.RarityNumber ~= rowB.Style.RarityNumber then
					return rowA.Style.RarityNumber > rowB.Style.RarityNumber
				end
				local flag11 = sortMode == stealPriorityOptions[2]

				if flag11 then
					flag11 = (rowA.Weight or 0) ~= (rowB.Weight or 0)
				end

				if flag11 then
					return (rowA.Weight or 0) > (rowB.Weight or 0)
				end

				if sortMode == stealPriorityOptions[5] and rowA.Value ~= rowB.Value then
					return rowA.Value < rowB.Value
				end

				if rowA.Value ~= rowB.Value then
					return rowA.Value > rowB.Value
				end
				return rowA.Uid < rowB.Uid
			end)

			local now = os.clock()
			local unpinnedRows = {}
			local pinnedRows = {}

			for _, sortedRow in ipairs(sortedRows) do
				local cancelUntil = cancelUntilByUid[sortedRow.Uid]

				if cancelUntil and cancelUntil > now and orderByUid[sortedRow.Uid] then
					table.insert(pinnedRows, sortedRow)
				else
					cancelUntilByUid[sortedRow.Uid] = nil
					table.insert(unpinnedRows, sortedRow)
				end
			end

			table.sort(pinnedRows, function(pinnedA, pinnedB)
				return orderByUid[pinnedA.Uid] < orderByUid[pinnedB.Uid]
			end)

			for _, pinnedRow in ipairs(pinnedRows) do
				table.insert(unpinnedRows, math.clamp(orderByUid[pinnedRow.Uid], 1, #unpinnedRows + 1), pinnedRow)
			end

			table.clear(orderByUid)

			for i, unpinnedRow in ipairs(unpinnedRows) do
				orderByUid[unpinnedRow.Uid] = i
				local rowUi = rowByUid[unpinnedRow.Uid]

				if rowUi then
					if rowUi.Frame.LayoutOrder ~= i then
						rowUi.Frame.LayoutOrder = i
					end

					updateRowRank(rowUi, planIndexByUid[unpinnedRow.Uid], unpinnedRow.Uid == planHeroUid, #planOrder)
				end
			end
		end

		--!mv:omit
		local function mkBtn(parent, text, size, pos, anchor, style)
			local U = LinkhiveLib.UI
			local button = Instance.new("TextButton")
			button.AutoButtonColor = false
			button.BackgroundColor3 = U.C.ROW
			button.BackgroundTransparency = 0.05
			button.BorderSizePixel = 0
			button.Text = ""
			button.Size = size
			button.Position = pos or UDim2.new()
			button.AnchorPoint = anchor or Vector2.new(0, 0)
			button.ZIndex = 3
			U.corner(button, 8)
			local liveStroke = U.addLivingStroke(button, 1)
			liveStroke.Color = U.C.DEEP4
			local strokeObj = liveStroke:FindFirstChildOfClass("UIGradient")
			local gradient = Instance.new("UIGradient")
			local lbl = Instance.new("TextLabel")
			lbl.Name = "Label"
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 10
			lbl.TextColor3 = U.C.TEXT
			lbl.Text = text or ""
			lbl.ZIndex = 4
			lbl.Parent = button
			gradient.Parent = lbl
			local scale = Instance.new("UIScale")
			scale.Parent = button
			button.Parent = parent

			local function bounce(value, time, easing)
				TweenService:Create(scale, TweenInfo.new(time, easing or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = value }):Play()
			end

			button.MouseButton1Down:Connect(function()
				bounce(0.92, 0.08)
			end)
			button.MouseButton1Up:Connect(function()
				bounce(1, 0.22, Enum.EasingStyle.Back)
			end)
			button.MouseLeave:Connect(function()
				bounce(1, 0.15)
			end)

			local w = { Button = button, Gradient = gradient, Stroke = strokeObj, Label = lbl }
			w.Pulse = function()
				scale.Scale = 1.14
				bounce(1, 0.38, Enum.EasingStyle.Back)
			end

			if style then
				applyStyle(w, style)
			end
			return w
		end

		--!mv:omit
		local function createRow(uid)
			local U = LinkhiveLib.UI
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 52)
			row.BackgroundColor3 = U.C.ROW
			row.BackgroundTransparency = 0.15
			row.BorderSizePixel = 0
			U.corner(row, 8)
			U.addLivingStroke(row, 1)

			local rowScale = Instance.new("UIScale")
			rowScale.Scale = 0.9
			rowScale.Parent = row

			local accent = Instance.new("Frame")
			accent.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			accent.BorderSizePixel = 0
			accent.Position = UDim2.new(0, 4, 0.5, -16)
			accent.Size = UDim2.fromOffset(3, 32)
			accent.ZIndex = 2
			U.corner(accent, 2)
			local accentGradient = Instance.new("UIGradient")
			accentGradient.Rotation = 90
			accentGradient.Parent = accent
			accent.Parent = row

			local iconHolder = Instance.new("Frame")
			iconHolder.BackgroundColor3 = U.C.DEEP1
			iconHolder.BorderSizePixel = 0
			iconHolder.Position = UDim2.new(0, 11, 0.5, -18)
			iconHolder.Size = UDim2.fromOffset(36, 36)
			iconHolder.ZIndex = 2
			U.corner(iconHolder, 9)
			iconHolder.Parent = row

			local icon = Instance.new("ImageLabel")
			icon.BackgroundTransparency = 1
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.Size = UDim2.fromScale(0.92, 0.92)
			icon.ScaleType = Enum.ScaleType.Fit
			icon.ZIndex = 3
			icon.Parent = iconHolder

			local nameLabel = Instance.new("TextLabel")
			nameLabel.BackgroundTransparency = 1
			nameLabel.Position = UDim2.new(0, 54, 0, 4)
			nameLabel.Size = UDim2.new(1, -60, 0, 14)
			nameLabel.Font = Enum.Font.GothamBold
			nameLabel.TextSize = 11
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			nameLabel.TextColor3 = U.C.TEXT
			nameLabel.Text = ""
			nameLabel.ZIndex = 2
			nameLabel.Parent = row
			local nameGradient = Instance.new("UIGradient")
			nameGradient.Parent = nameLabel
			if U.Shimmer then U.Shimmer(nameGradient) end

			local valueLabel = Instance.new("TextLabel")
			valueLabel.BackgroundTransparency = 1
			valueLabel.Position = UDim2.new(0, 54, 0, 18)
			valueLabel.Size = UDim2.fromOffset(70, 13)
			valueLabel.Font = Enum.Font.GothamBold
			valueLabel.TextSize = 10
			valueLabel.TextXAlignment = Enum.TextXAlignment.Left
			valueLabel.TextColor3 = Color3.fromRGB(30, 122, 60)
			valueLabel.Text = ""
			valueLabel.ZIndex = 2
			valueLabel.Parent = row

			local detailLabel = Instance.new("TextLabel")
			detailLabel.BackgroundTransparency = 1
			detailLabel.Position = UDim2.new(0, 126, 0, 18)
			detailLabel.Size = UDim2.new(1, -132, 0, 13)
			detailLabel.Font = Enum.Font.GothamMedium
			detailLabel.TextSize = 9
			detailLabel.TextXAlignment = Enum.TextXAlignment.Left
			detailLabel.TextTruncate = Enum.TextTruncate.AtEnd
			detailLabel.TextColor3 = U.C.SILVER2
			detailLabel.Text = ""
			detailLabel.ZIndex = 2
			detailLabel.Parent = row

			local badge = Instance.new("TextLabel")
			badge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			badge.BorderSizePixel = 0
			badge.Position = UDim2.new(0, 5, 0, 2)
			badge.Size = UDim2.fromOffset(24, 13)
			badge.Font = Enum.Font.GothamBold
			badge.TextSize = 9.5
			badge.TextColor3 = Color3.fromRGB(20, 14, 0)
			badge.Text = "#1"
			badge.Visible = false
			badge.ZIndex = 6
			U.corner(badge, 6)
			local badgeGradient = Instance.new("UIGradient")
			badgeGradient.Parent = badge
			badge.Parent = row

			local rowWidget = {
				Uid = uid,
				Rank = nil,
				Frame = row,
				Icon = icon,
				Label = nameLabel,
				ValueLabel = valueLabel,
				DetailLabel = detailLabel,
				Gradient = nameGradient,
				AccentGradient = accentGradient,
				Badge = badge,
				BadgeGradient = badgeGradient,
			}

			rowWidget.Steal = mkBtn(row, "Steal", UDim2.fromOffset(54, 20), UDim2.new(1, -6, 0, 38), Vector2.new(1, 0.5), stealStyles.Steal)
			rowWidget.Cancel = mkBtn(row, "X", UDim2.fromOffset(22, 20), UDim2.new(1, -6, 0, 38), Vector2.new(1, 0.5), stealStyles.Cancel)
			rowWidget.Down = mkBtn(row, "v", UDim2.fromOffset(22, 20), UDim2.new(1, -30, 0, 38), Vector2.new(1, 0.5), stealStyles.Hud)
			rowWidget.Up = mkBtn(row, "^", UDim2.fromOffset(22, 20), UDim2.new(1, -54, 0, 38), Vector2.new(1, 0.5), stealStyles.Hud)
			rowWidget.Star = mkBtn(row, "TOP", UDim2.fromOffset(30, 20), UDim2.new(1, -78, 0, 38), Vector2.new(1, 0.5), stealStyles.Queued)
			rowWidget.Cancel.Button.Visible = false
			rowWidget.Down.Button.Visible = false
			rowWidget.Up.Button.Visible = false
			rowWidget.Star.Label.TextSize = 8.5
			rowWidget.Steal.Label.TextSize = 9.5

			for _, moveBtn in ipairs({ { rowWidget.Up, -1 }, { rowWidget.Down, 1 } }) do
				moveBtn[1].Button.Activated:Connect(function()
					if type(saeApi.MoveInPlan) == "function" then
						saeApi.MoveInPlan(rowWidget.Uid, moveBtn[2])
					end

					saeApi.UiDefer(rebuildRows)
				end)
			end

			rowWidget.Steal.Button.Activated:Connect(function()
				if rowWidget.Rank == nil and type(saeApi.StealNow) == "function" then
					saeApi.StealNow(rowWidget.Uid, false)
				end

				saeApi.UiDefer(rebuildRows)
			end)

			rowWidget.Cancel.Button.Activated:Connect(function()
				cancelUntilByUid[rowWidget.Uid] = os.clock() + cancelCooldown

				if type(saeApi.CancelSteal) == "function" then
					saeApi.CancelSteal(rowWidget.Uid)
				end

				saeApi.UiDefer(rebuildRows)
			end)

			rowWidget.Star.Button.Activated:Connect(function()
				if type(saeApi.PrioritizeSteal) == "function" then
					saeApi.PrioritizeSteal(rowWidget.Uid)
				end

				saeApi.UiDefer(rebuildRows)
			end)

			row.Parent = eggListFrame
			TweenService:Create(rowScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			return rowWidget
		end

		local function updateRow(rowState, recordData)
			local style = recordData.Style

			if rowState.Category ~= recordData.Category then
				rowState.Category = recordData.Category

				if rowState.Icon then
					rowState.Icon.Image = style.Icon
				end

				if rowState.Gradient then
					rowState.Gradient.Color = style.GradientColor
					rowState.Gradient.Rotation = style.GradientRotation
					if rowState.AccentGradient then
						rowState.AccentGradient.Color = style.GradientColor
					end
				end
			end

			setLabelText(rowState.Label, style.Name)
			setLabelText(rowState.ValueLabel, formatMoney(recordData.Value))
			setLabelText(rowState.DetailLabel, recordData.Detail or "")
		end

		local function formatWeight(weight)
			local weightValue = tonumber(weight) or 0
			local str = weightValue >= 1000 and string.format("%.0f", weightValue) or string.format("%.2f", weightValue)
			local intPart, decPart = string.match(str, "^(%-?%d+)(%.%d+)$")
			intPart = intPart or str
			local formatted

			while true do
				local subCount
				formatted, subCount = string.gsub(intPart, "^(%-?%d+)(%d%d%d)", "%1,%2")

				if subCount == 0 then
					break
				else
					intPart = formatted
				end
			end

			return formatted .. (decPart or "") .. " Kg"
		end

		local function formatDetail(categoryId, scale)
			local str = string.format("x%.2f", scale)
			local eggRecords = tbl.EggRecords
			local flag11 = type(eggRecords) == "table" and type(eggRecords.WeightKgForScale) == "function"
			local weightKg = 0

			if flag11 then
				local ok, result = pcall(eggRecords.WeightKgForScale, categoryId, scale)

				if ok and tonumber(result) then
					weightKg = tonumber(result)
					str ..= "  " .. utf8.char(183) .. "  " .. formatWeight(result)
				end
			end

			return str, weightKg
		end

		local schedulePanelRefresh = nil

		local function refreshRecords(generation)
			local records = readFieldRecords()

			if records and generation == panelGeneration and flag4 then
				local seenUids = {}
				local now = os.clock()
				local bestValue = -1
				local bestRecord = nil

				for _, fieldRecord in pairs(records) do
					local uid = type(fieldRecord) == "table" and fieldRecord.Uid or nil
					local flag11 = fieldRecord.State == "Slot" or fieldRecord.State == "Dropped" or fieldRecord.State == "Carried"

					if type(uid) == "string" and flag11 and type(fieldRecord.AssetCategory) == "string" then
						seenUids[uid] = true
						local eggStyle = buildEggStyle(fieldRecord.AssetCategory)
						local recordEntry = recordByUid[uid]

						if not recordEntry then
							recordEntry = { Uid = uid }
							recordByUid[uid] = recordEntry
						end

						local scale = tonumber(fieldRecord.AssetScale) or 1

						if recordEntry.Detail == nil or recordEntry.Scale ~= scale or recordEntry.Category ~= fieldRecord.AssetCategory then
							recordEntry.Scale = scale
							local detailText, weightKgResult = formatDetail(fieldRecord.AssetCategory, scale)
							recordEntry.Detail = detailText
							recordEntry.Weight = weightKgResult
						end

						recordEntry.Category = fieldRecord.AssetCategory
						recordEntry.Style = eggStyle
						recordEntry.Value = computeEggValue(fieldRecord, eggStyle)
						recordEntry.Position = typeof(fieldRecord.BottomCFrame) == "CFrame" and fieldRecord.BottomCFrame.Position or nil

						if (fieldRecord.State == "Slot" or fieldRecord.State == "Dropped") and eggStyle.Icon ~= "" and recordEntry.Value > bestValue then
							bestValue = recordEntry.Value
							bestRecord = recordEntry
						end

						if flag6 and eggListFrame then
							local existingRowUi = rowByUid[uid]

							if not existingRowUi then
								local createdRow = createRow(uid)
								rowByUid[uid] = createdRow
								existingRowUi = createdRow
							end

							updateRow(existingRowUi, recordEntry)
						end
					end

					if not (stealScanInterval < os.clock() - now) then
						continue
					end
					RunService.Heartbeat:Wait()
					now = os.clock()
					if generation ~= panelGeneration or not flag4 then
						return
					end
				end

				for k in pairs(recordByUid) do
					if not seenUids[k] then
						recordByUid[k] = nil
						local staleRow = rowByUid[k]

						if staleRow then
							rowByUid[k] = nil
							staleRow.Frame:Destroy()
						end
					end
				end

				if imageLabel and bestRecord and imageLabel.Image ~= bestRecord.Style.Icon then
					imageLabel.Image = bestRecord.Style.Icon
				elseif imageLabel and not bestRecord then
					imageLabel.Image = ""
				end

				local hero = saeApi.Hero
				if hero and hero.Name and hero.Name.Parent then
					hero.Name.Text = bestRecord and tostring(bestRecord.Style.Name) or "None"

					hero.Value.Text = bestRecord and formatMoney(bestRecord.Value) or ""
				end

				rebuildRows()
			end
		end

		local lastRefreshAt = 0

		local function refreshPanel(refreshGeneration)
			if flag9 and os.clock() - lastRefreshAt < 10 then
				flag10 = true
				return
			end
			flag9 = true
			lastRefreshAt = os.clock()
			pcall(refreshRecords, refreshGeneration)

			if lastRefreshAt == lastRefreshAt then
				flag9 = false
			end

			if flag10 then
				flag10 = false
				schedulePanelRefresh()
			end
		end

		schedulePanelRefresh = function()
			if flag8 or not flag4 then
				return
			end
			flag8 = true
			local scheduledGeneration = panelGeneration

			task.delay(flag6 and 0.3 or 1, function()
				flag8 = false

				if flag4 and scheduledGeneration == panelGeneration then
					task.spawn(pcall, refreshPanel, scheduledGeneration)
				end
			end)
		end

		local function openStealPanel(selectTab)
			if flag6 or not win then
				return
			end
			flag6 = true

			if selectTab then
				panelOpenState:Set(true)
			end

			win.SetOpen(true)
			task.spawn(pcall, refreshPanel, panelGeneration)
		end

		local function closeStealPanel(panelOpenState2, syncToggleState)
			if not flag6 or not win then
				return
			end
			flag6 = false

			if syncToggleState then
				panelOpenState:Set(false)
			end

			win.SetOpen(false)
		end

		--!mv:omit
		local function buildStealPanel()
			local U = LinkhiveLib.UI
			win = LinkhiveLib.NewToolWindow({
				name = "steal",
				tabName = "StealPanel",
				frameName = "LinkhiveSteal",
				title = "Steal Panel",
				tabTitle = "Steal",
				w = 262,
				h = 410,
				pos = UDim2.new(1, -274, 0.5, -math.floor(math.min(410, math.max(240, ((workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y) or 600) - 60)) / 2)),
			})
			local tab = win.tab

			local page = tab.page
			local bar = Instance.new("Frame")
			bar.Name = "Bar"
			bar.BackgroundTransparency = 1
			bar.Size = UDim2.new(1, 0, 0, 82)
			bar.Position = UDim2.new(0, 0, 0, 66)
			bar.Parent = win.content
			page.Position = UDim2.new(0, 0, 0, 148)
			page.Size = UDim2.new(1, 0, 1, -148)

			local hero = Instance.new("Frame")
			hero.Name = "Hero"
			hero.BackgroundColor3 = U.C.ROW
			hero.BackgroundTransparency = 0.15
			hero.BorderSizePixel = 0
			hero.Position = UDim2.new(0, 8, 0, 4)
			hero.Size = UDim2.new(1, -16, 0, 58)
			U.corner(hero, 12)
			U.addLivingStroke(hero, 1)
			hero.Parent = win.content
			local heroIcon = Instance.new("ImageLabel")
			heroIcon.BackgroundTransparency = 1
			heroIcon.Position = UDim2.new(0, 6, 0, 3)
			heroIcon.Size = UDim2.fromOffset(52, 52)
			heroIcon.ScaleType = Enum.ScaleType.Fit
			heroIcon.Image = ""
			heroIcon.Parent = hero
			local heroTag = U.label(hero, "STRONGEST EGG", UDim2.new(1, -70, 0, 12), U.C.SILVER, Enum.Font.GothamBold)
			heroTag.Position = UDim2.new(0, 64, 0, 6)
			heroTag.TextSize = 8.5
			local heroName = U.label(hero, "None", UDim2.new(1, -70, 0, 18), U.C.TEXT, Enum.Font.GothamBold)
			heroName.Position = UDim2.new(0, 64, 0, 19)
			heroName.TextSize = 13
			heroName.TextTruncate = Enum.TextTruncate.AtEnd
			local heroValue = U.label(hero, "", UDim2.new(1, -70, 0, 14), Color3.fromRGB(30, 122, 60), Enum.Font.GothamBold)
			heroValue.Position = UDim2.new(0, 64, 0, 38)
			heroValue.TextSize = 11
			imageLabel = heroIcon
			saeApi.Hero = { Name = heroName, Value = heroValue }

			--!mv:omit
			local function makeSwitchButton(text, pos, onChange)
				local btn = mkBtn(bar, text .. ": OFF", UDim2.new(0.5, -11, 0, 26), pos, nil, stealStyles.Queued)
				btn.Label.TextSize = 10
				local obj = { State = false }

				function obj:Set(v)
					v = v == true

					if v == self.State then
						return
					end
					self.State = v
					applyStyle(btn, v and stealStyles.Steal or stealStyles.Queued)
					btn.Label.Text = text .. (v and ": ON" or ": OFF")
				end

				btn.Button.Activated:Connect(function()
					onChange(not obj.State)
				end)

				return obj
			end

			local toggleHandle = makeSwitchButton("Auto Steal", UDim2.new(0, 8, 0, 4), function(v)
				local handle = autoStealToggle

				if handle and type(handle.Set) == "function" then
					pcall(handle.Set, handle, v == true)
				end

				saeApi.UiDefer(syncToolbar)
			end)

			local modeButton = mkBtn(bar, "Mode: Normal", UDim2.new(0, 112, 0, 22), UDim2.new(0, 8, 0, 35), nil, stealStyles.Queued)
			modeButton.Label.TextSize = 8.5
			modeButton.Label.TextTruncate = Enum.TextTruncate.AtEnd

			local modeBadge = Instance.new("Frame")
			modeBadge.Name = "ModeBadge"
			modeBadge.BackgroundColor3 = U.C.ROW
			modeBadge.BackgroundTransparency = 0.15
			modeBadge.BorderSizePixel = 0
			modeBadge.Position = UDim2.new(0, 126, 0, 35)
			modeBadge.Size = UDim2.new(1, -162, 0, 22)
			U.corner(modeBadge, 11)
			U.addLivingStroke(modeBadge, 1.2)
			modeBadge.Parent = bar
			local modeBadgeTitle = U.label(modeBadge, "Normal", UDim2.new(1, -10, 0, 11), U.C.TEXT, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
			modeBadgeTitle.Position = UDim2.new(0, 5, 0, 1)
			modeBadgeTitle.TextSize = 9
			modeBadgeTitle.TextTruncate = Enum.TextTruncate.AtEnd
			U.liveGrad(modeBadgeTitle)
			local modeBadgeHint = U.label(modeBadge, "< editable with Mode", UDim2.new(1, -10, 0, 9), U.C.SILVER2, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
			modeBadgeHint.Position = UDim2.new(0, 5, 0, 11)
			modeBadgeHint.TextSize = 7

			--!mv:omit
			local function layoutMode()
				if modeBadge.Visible then
					modeButton.Button.Size = UDim2.new(0, 112, 0, 22)
				else
					modeButton.Button.Size = UDim2.new(1, -46, 0, 22)
				end
			end

			--!mv:omit
			local function hideGuide()
				modeBadge.Visible = false
				layoutMode()
				LinkhiveLib.MarkGuideSeen()
			end

			local helpButton = mkBtn(bar, "?", UDim2.fromOffset(24, 22), UDim2.new(1, -32, 0, 35), nil, stealStyles.Hud)
			helpButton.Label.TextSize = 11
			local guideCard = Instance.new("Frame")
			guideCard.Name = "DeliveryGuide"
			guideCard.BackgroundColor3 = U.C.BG
			guideCard.BackgroundTransparency = 0.12
			guideCard.BorderSizePixel = 0
			guideCard.Position = UDim2.new(0, 8, 0, 4)
			guideCard.Size = UDim2.new(1, -16, 1, -8)
			guideCard.ZIndex = 90
			guideCard.Visible = false
			U.corner(guideCard, 12)
			U.addLivingStroke(guideCard, 1.5)
			guideCard.Parent = win.content
			local guideScroll = Instance.new("ScrollingFrame")
			guideScroll.BackgroundTransparency = 1
			guideScroll.BorderSizePixel = 0
			guideScroll.Position = UDim2.new(0, 6, 0, 6)
			guideScroll.Size = UDim2.new(1, -12, 1, -44)
			guideScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
			guideScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			guideScroll.ScrollBarThickness = 3
			guideScroll.ScrollBarImageColor3 = U.C.MOON
			guideScroll.ZIndex = 91
			guideScroll.Parent = guideCard
			local guideText = U.label(guideScroll, "", UDim2.new(1, -8, 0, 0), U.C.SILVER, Enum.Font.GothamMedium)
			guideText.AutomaticSize = Enum.AutomaticSize.Y
			guideText.TextWrapped = true
			guideText.RichText = true
			guideText.TextSize = 10
			guideText.TextYAlignment = Enum.TextYAlignment.Top
			guideText.ZIndex = 92
			guideText.Text = "<b>HOW DELIVERY WORKS</b>\n"
				.. "<b>Normal</b>: you carry the egg home on foot. Slowest, but the least risky.\n"
				.. "<b>Instant TP</b>: you hop to the line, put the egg down, take it back, then cross. Fast.\n"
				.. "<b>Delivery Stop</b>: the same trip with pauses (Delivery Steps). Slower, safer.\n\n"
				.. "<b>RISKS</b>\n"
				.. "- Above 115% speed the server rejects the delivery or pulls you back.\n"
				.. "- A guard hit can send the egg back to its nest.\n"
				.. "- Fewer Delivery Steps is faster but works less often.\n"
				.. "- Keep Anti Guard on to slip past the guard when you grab the egg."
			local guideClose = mkBtn(guideCard, "Got it", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 1, -30), nil, stealStyles.Steal)
			guideClose.Label.TextSize = 10

			--!mv:omit
			local function openGuide()
				guideCard.Visible = true
				page.ScrollingEnabled = false
			end

			--!mv:omit
			local function closeGuide()
				guideCard.Visible = false
				page.ScrollingEnabled = true
				hideGuide()
			end

			helpButton.Button.Activated:Connect(openGuide)
			guideClose.Button.Activated:Connect(closeGuide)
			local badgeTap = Instance.new("TextButton")
			badgeTap.BackgroundTransparency = 1
			badgeTap.Text = ""
			badgeTap.Size = UDim2.new(1, 0, 1, 0)
			badgeTap.ZIndex = 5
			badgeTap.Parent = modeBadge
			badgeTap.Activated:Connect(openGuide)

			if LinkhiveLib.GuideSeen() then
				modeBadge.Visible = false
			else
				task.delay(40, hideGuide)
			end
			layoutMode()
			local modeStyles = { Normal = stealStyles.Queued, ["Instant TP"] = stealStyles.Steal, ["Delivery Stop"] = stealStyles.PriorityOn }
			local guardHandle = { Name = "Normal" }

			function guardHandle:Set(name)
				if not modeStyles[name] then
					return
				end
				self.Name = name
				applyStyle(modeButton, modeStyles[name])
				modeButton.Label.Text = "Mode: " .. name
			end

			local branch = nil
			local branchButtons = {}

			--!mv:omit
			local function refreshBranch()
				for _, entry in ipairs(branchButtons) do
					applyStyle(entry.Button, entry.Name == entry.Group.Current() and stealStyles.Steal or stealStyles.Queued)
				end
			end

			modeButton.Button.Activated:Connect(function()
				hideGuide()
				if not branch then
					local groups = {
						{ Title = "DELIVER", Names = saeApi.Method.Names, Current = saeApi.Method.Current, Apply = saeApi.Method.Apply },
						{ Title = "GO METHOD", Names = saeApi.GoMethod.Names, Current = saeApi.GoMethod.Current, Apply = saeApi.GoMethod.Apply },
					}
					local total = 8

					for _, group in ipairs(groups) do
						total += 22 + math.ceil(#group.Names / 2) * 26
					end

					branch = Instance.new("ScrollingFrame")
					branch.Name = "ModeBranch"
					branch.CanvasSize = UDim2.new(0, 0, 0, total)
					branch.ScrollBarThickness = 3
					branch.ScrollBarImageColor3 = U.C.MOON
					branch.ScrollingDirection = Enum.ScrollingDirection.Y
					branch.BackgroundColor3 = U.C.BG
					branch.BackgroundTransparency = 0.05
					branch.BorderSizePixel = 0
					branch.Position = UDim2.new(0, 8, 0, 126)
					branch.Size = UDim2.new(1, -16, 0, math.min(total, 170))
					branch.Active = true
					branch.ScrollingEnabled = true
					branch.ZIndex = 60
					branch.Visible = false
					U.corner(branch, 8)
					U.addLivingStroke(branch, 1)
					branch.Parent = win.content

					local cursor = 6

					for _, group in ipairs(groups) do
						local title = U.label(branch, group.Title, UDim2.new(1, -16, 0, 14), U.C.MOON2, Enum.Font.GothamBold)
						title.Position = UDim2.new(0, 10, 0, cursor)
						title.TextSize = 9
						cursor += 18

						for i, name in ipairs(group.Names) do
							local col = (i - 1) % 2
							local y = cursor + math.floor((i - 1) / 2) * 26
							local optionButton = mkBtn(branch, name, UDim2.new(0.5, -11, 0, 22),
								UDim2.new(col == 0 and 0 or 0.5, col == 0 and 8 or 3, 0, y), nil, stealStyles.Queued)
							optionButton.Label.TextSize = 9.5
							optionButton.Label.TextTruncate = Enum.TextTruncate.AtEnd
							branchButtons[#branchButtons + 1] = { Button = optionButton, Name = name, Group = group }
							optionButton.Button.Activated:Connect(function()
								group.Apply(name)
								refreshBranch()
								saeApi.UiDefer(syncToolbar)
							end)
						end
						cursor += math.ceil(#group.Names / 2) * 26 + 4
					end
				end

				branch.Visible = not branch.Visible
				page.ScrollingEnabled = not branch.Visible
				refreshBranch()
			end)

			local lastSortCycleTime = 0

			--!mv:omit
			local function cycleSort()
				if os.clock() - lastSortCycleTime < 0.25 then
					return
				end
				lastSortCycleTime = os.clock()
				local nextSortMode = stealPriorityOptions[(table.find(stealPriorityOptions, stealPriority) or 4) % #stealPriorityOptions + 1]
				local priorityHandle = saeApi.Steal.PriorityHandle

				if priorityHandle and type(priorityHandle.Set) == "function" then
					pcall(priorityHandle.Set, priorityHandle, nextSortMode)
				end

				if stealPriority ~= nextSortMode then
					stealPriority = nextSortMode

					if type(saeApi.ResortSteal) == "function" then
						saeApi.ResortSteal()
					end
				end

				saeApi.UiDefer(function()
					syncToolbar()
					rebuildRows()
				end)
			end

			local sortButton = mkBtn(bar, "Sort: " .. tostring(stealPriority), UDim2.new(0.5, -11, 0, 26), UDim2.new(0.5, 3, 0, 4), nil, stealStyles.Hud)
			sortButton.Label.TextSize = 9
			sortButton.Label.TextTruncate = Enum.TextTruncate.AtEnd
			sortButton.Button.Activated:Connect(function()
				sortButton.Pulse()
				cycleSort()
			end)
			local sortHandle = {
				SetText = function(t)
					sortButton.Label.Text = "Sort: " .. tostring(t)
				end,
			}

			local strip = Instance.new("Frame")
			strip.Name = "Strip"
			strip.BackgroundTransparency = 1
			strip.Position = UDim2.new(0, 8, 0, 62)
			strip.Size = UDim2.new(1, -16, 0, 16)
			strip.Parent = bar

			local guardDot = Instance.new("Frame")
			guardDot.Position = UDim2.new(0, 0, 0.5, -3)
			guardDot.Size = UDim2.fromOffset(7, 7)
			guardDot.BackgroundColor3 = U.C.DIM
			guardDot.BorderSizePixel = 0
			U.corner(guardDot, 4)
			guardDot.Parent = strip

			local guardText = U.label(strip, "AG", UDim2.fromOffset(20, 16), U.C.DIM, Enum.Font.GothamBold)
			guardText.Position = UDim2.new(0, 11, 0, 0)
			guardText.TextSize = 9

			local phaseText = U.label(strip, "Idle", UDim2.fromOffset(92, 16), U.C.SILVER, Enum.Font.GothamMedium)
			phaseText.Position = UDim2.new(0, 34, 0, 0)
			phaseText.TextSize = 9
			phaseText.TextTruncate = Enum.TextTruncate.AtEnd

			local track = Instance.new("Frame")
			track.BackgroundColor3 = U.C.DEEP1
			track.BorderSizePixel = 0
			track.Position = UDim2.new(0, 130, 0.5, -3)
			track.Size = UDim2.new(1, -130, 0, 6)
			U.corner(track, 3)
			track.Parent = strip

			local fill = Instance.new("Frame")
			fill.BackgroundColor3 = U.C.MOON2
			fill.BorderSizePixel = 0
			fill.Size = UDim2.new(0, 0, 1, 0)
			U.corner(fill, 3)
			local fillGradient = Instance.new("UIGradient")
			fillGradient.Color = ColorSequence.new(U.C.DEEP3, U.C.MOON2)
			fillGradient.Parent = fill
			fill.Parent = track

			local ticks = {}

			for i = 1, 6 do
				local tick = Instance.new("Frame")
				tick.BackgroundColor3 = U.C.MOON2
				tick.BackgroundTransparency = 0.3
				tick.BorderSizePixel = 0
				tick.Size = UDim2.fromOffset(2, 10)
				tick.AnchorPoint = Vector2.new(0.5, 0.5)
				tick.Visible = false
				tick.ZIndex = 3
				tick.Parent = track
				ticks[i] = tick
			end

			local shownStops = -1

			--!mv:omit
			local function updateStrip()
				local now = os.clock()
				local trip = saeApi.Trip
				local fresh = trip ~= nil and now - (trip.At or 0) < 1.5
				local text = "Idle"
				local progress = 0
				local stops = 0

				if fresh and (trip.Phase == "Hopping" or trip.Phase == "Stop") then
					stops = trip.Stops or 0
					progress = trip.Progress or 0

					if trip.Phase == "Stop" then
						text = string.format("Step %d/%d done", trip.Stop or 0, stops)
					elseif stops > 1 then
						text = string.format("Hopping, step %d/%d", trip.Stop or 1, stops)
					else
						text = "Hopping"
					end
				elseif saeApi.Steal.Carrying then
					text = "Carrying the egg"
				elseif saeApi.Steal.Active then
					text = "Going to the egg"
				end

				if stops ~= shownStops then
					shownStops = stops

					for i, tick in ipairs(ticks) do
						tick.Visible = i <= stops - 1
						tick.Position = UDim2.new(i / math.max(stops, 1), 0, 0.5, 0)
					end
				end

				phaseText.Text = text
				modeBadgeTitle.Text = tostring(saeApi.Method.Current()) .. " | " .. tostring(saeApi.GoMethod.Current())
				fill.Size = UDim2.new(math.clamp(progress, 0, 1), 0, 1, 0)

				local guard = saeApi.AntiGuard
				local running = guard.Busy == true
				guardDot.BackgroundColor3 = running and U.C.MOON2 or (guard.Enabled and U.C.MOON or U.C.DIM)
				guardText.TextColor3 = running and U.C.MOON2 or (guard.Enabled and U.C.MOON or U.C.DIM)
			end

			local stripWin = win
			task.spawn(function()
				while flag4 and win == stripWin and stripWin.frame.Parent do
					task.wait(0.2)

					if flag6 then
						pcall(updateStrip)
					end
				end
			end)

			local speed = tab:CreateSection({ Name = "Speed", Expanded = false })

			--!mv:omit
			local function linkSlider(name, minV, maxV, handle, unit, fallback)
				local start = fallback or 100

				if handle and type(handle.Get) == "function" then
					local ok, v = pcall(handle.Get, handle)
					start = ok and tonumber(v) or start
				end

				local mine
				mine = speed:CreateSlider({
					Name = name,
					Min = minV,
					Max = maxV,
					Default = start,
					Increment = 1,
					Unit = unit or "%",
					Callback = function(v)
						if flagReady and handle and type(handle.Set) == "function" then
							pcall(handle.Set, handle, v, true)
						end
					end,
				})

				if handle and type(handle.Subscribe) == "function" then
					local ok, connection = pcall(handle.Subscribe, handle, function(v)
						mine:Set(v, false)
					end)

					if ok and connection then
						table.insert(stealPanelConnections, connection)
					end
				end

				mine:Set(start, false)
				return mine
			end

			linkSlider("Go Speed", 50, 115, saeApi.SafeCarry.RunHandle)
			linkSlider("Carry Speed", 80, 115, saeApi.SafeCarry.CarryHandle)
			linkSlider("Delivery Steps", 1, 6, saeApi.SafeCarry.StopsHandle, "", 3)

			local eggs = tab:CreateSection({ Name = "Field Eggs", Expanded = true })
			local list = Instance.new("Frame")
			list.Name = "EggList"
			list.BackgroundTransparency = 1
			list.Size = UDim2.new(1, -6, 0, 0)
			list.AutomaticSize = Enum.AutomaticSize.Y
			list.LayoutOrder = 1
			list.Parent = eggs.body
			local layout = Instance.new("UIListLayout")
			layout.Padding = UDim.new(0, 4)
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = list

			local emptyLabel = U.label(list, "No eggs on the field", UDim2.new(1, 0, 0, 28), U.C.DIM, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
			emptyLabel.TextSize = 10.5
			emptyLabel.LayoutOrder = -1

			--!mv:omit
			local function refreshEmpty()
				local count = 0

				for _, child in ipairs(list:GetChildren()) do
					if child:IsA("Frame") then
						count += 1
					end
				end

				emptyLabel.Visible = count == 0
			end

			table.insert(stealPanelConnections, list.ChildAdded:Connect(function()
				task.defer(refreshEmpty)
			end))
			table.insert(stealPanelConnections, list.ChildRemoved:Connect(function()
				task.defer(refreshEmpty)
			end))

			toolbar = { ToggleHandle = toggleHandle, GuardHandle = guardHandle, SortHandle = sortHandle }

			saeApi.StealPanelSync = function()
				saeApi.UiDefer(syncToolbar)
			end

			title = win.title
			eggListFrame = list
			panelFrame = win.frame
			windowFrame = win.frame
			position = win.frame.Position
			stealPanelRefs = {}

			win.OnClose.Connect(function(on)
				if on == true then
					openStealPanel(true)
				else
					closeStealPanel(true, true)
				end
			end)

			refreshEmpty()
			return true
		end

		--!mv:omit
		local function teardownStealPanel()
			if not flag4 then
				return
			end
			flag4 = false
			panelGeneration += 1
			flag8 = false
			flag10 = false

			if flag6 then
				flag6 = false

				if not isGrowingEggsOpen() then
					slideHudColumn(false, true)
				end
			end

			if tween then
				tween:Cancel()
				tween = nil
			end

			espModule.DisconnectAll(stealPanelConnections)
			table.clear(rowByUid)
			table.clear(recordByUid)

			if windowFrame then
				windowFrame:Destroy()
			end

			if sparePanelFrame then
				sparePanelFrame:Destroy()
			end

			windowFrame = nil
			panelFrame = nil
			win = nil
			position = nil
			title = nil
			sparePanelSlot = nil
			eggListFrame = nil
			sparePanelFrame = nil
			sparePanelTimer = 0
			toolbar = nil
			stealPanelRefs = nil
			spareSortIndex = 1
			hudRefs = nil
		end

		--!mv:omit
		local function openStealPanelImpl()
			if flag4 then
				return
			end

			hudRefs = {}
			flag4 = true
			panelGeneration += 1
			local panelSessionId = panelGeneration

			if not buildStealPanel() then
				teardownStealPanel()
				return
			end

			if flag7 then
				flag7 = false
				task.spawn(openStealPanel)
			end

			table.insert(stealPanelConnections, panelOpenState:Subscribe(function(on)
				if not flag4 or panelSessionId ~= panelGeneration then
					return
				end

				if on == true then
					openStealPanel(false)
				else
					closeStealPanel(false, false)
				end
			end))

			local eggState = tbl.EggState

			if type(eggState) == "table" then
				for _, fieldEventName in ipairs({ "FieldRefreshed", "FieldShifted", "FieldGone", "FieldClaimed", "SnapshotRefreshed" }) do
					local fieldEventSignal = eggState[fieldEventName]

					if type(fieldEventSignal) == "table" and type(fieldEventSignal.Connect) == "function" then
						local ok, result = pcall(fieldEventSignal.Connect, fieldEventSignal, schedulePanelRefresh)

						if ok and result then
							table.insert(stealPanelConnections, result)
						end
					end
				end
			end

			local areaEggSlotsClient = workspace:FindFirstChild("AreaEggSlotsClient")

			if areaEggSlotsClient then
				table.insert(stealPanelConnections, areaEggSlotsClient.ChildAdded:Connect(schedulePanelRefresh))
				table.insert(stealPanelConnections, areaEggSlotsClient.ChildRemoved:Connect(schedulePanelRefresh))
			end

			task.spawn(function()
				local refreshElapsed = 0

				while flag4 and panelSessionId == panelGeneration do
					refreshElapsed += task.wait(0.5)

					if not flag4 or panelSessionId ~= panelGeneration then
						break
					end

					if not (win and win.frame and win.frame.Parent) then
						task.defer(function()
							teardownStealPanel()

							if saeApi.Toggle(nil, true) then
								ensureStealPanel()
							end
						end)

						break
					end

					if flag6 then
						if refreshElapsed >= slideInTime then
							schedulePanelRefresh()
							refreshElapsed = 0
						else
							rebuildRows()
						end
					end
				end
			end)

			task.spawn(pcall, refreshPanel, panelSessionId)
		end
		ensureStealPanel = openStealPanelImpl

		addCleanup(function()
			teardownStealPanel()

			if spareOverlay then
				spareOverlay:Destroy()
			end

			playShimmer(nil)
			spareOverlay = nil
			spareButton = nil
			imageLabel = nil
		end)

		saeApi.RestoreStealPanel = function()
			flagReady = true

			local methodHandle = saeApi.SafeCarry.MethodHandle
			local savedMode = methodHandle and type(methodHandle.Get) == "function" and methodHandle.Get() or "Delivery Stop"
			saeApi.Method.Apply(savedMode)
			saeApi.MethodReady = true
			if panelOpenState:Get() ~= true then
				return
			end

			if flag4 and windowFrame and not flag6 then
				task.spawn(openStealPanel)
			else
				flag7 = true
			end
		end
	end

	task.defer(ensureStealPanel)

	do
		local predictorTab = linkhiveWindow:CreateTab({ Name = "Predictor", SectionsExpanded = true })
		discordWebhookSection = predictorTab:CreateSection({ Name = "Discord Webhook", Expanded = false })
		eggPredictorSection = predictorTab:CreateSection({ Name = "Egg Predictor", Expanded = true })
		fusePredictorSection = predictorTab:CreateSection({ Name = "Fuse Predictor", Expanded = false })

		local function makeFont(fontFamily, fontWeight)
			local ok, result = pcall(Font.new, fontFamily, fontWeight, Enum.FontStyle.Normal)
			return ok and result or nil
		end

		predictorUi = {
			Ready = type(eggPredictorSection.CreateCanvas) == "function",
			Bullet = utf8.char(8226),
			Color = {
				Text = "#FFFFFF",
				Income = "#4DFF7A",
				Clock = "#FFC24D",
				Ready = "#4DFF7A",
				Growing = "#FFC24D",
				Inventory = "#7FD8FF",
				Weight = "#CDE7FF",
				Scale = "#FFDF8A",
				Separator = "#7A8CC0",
				Hint = "#9FB8FF",
			},
			NameFont = makeFont("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.ExtraBold),
		}

		predictorUi.RarityFont = makeFont("rbxassetid://12187365977", Enum.FontWeight.Bold) or makeFont("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular)
		local sequence2 = espModule.Sequence
		local nameGradientKeys = {}
		local nameKeypoint1 = { 0, Color3.fromRGB(255, 255, 255) }
		local nameKeypoint2 = { 0.5, Color3.fromRGB(222, 238, 255) }
		local nameKeypoint3 = { 1, Color3.fromRGB(255, 255, 255) }
		nameGradientKeys[1] = nameKeypoint1
		nameGradientKeys[2] = nameKeypoint2
		nameGradientKeys[3] = nameKeypoint3
		predictorUi.NameGradient = sequence2(nameGradientKeys)
		local sequence3 = espModule.Sequence
		local secretGradientKeys = {}
		local secretKeypoint1 = { 0, Color3.fromRGB(255, 255, 255) }
		local secretKeypoint2 = { 0.2, Color3.fromRGB(206, 212, 224) }
		local secretKeypoint3 = { 0.42, Color3.fromRGB(74, 80, 94) }
		local secretKeypoint4 = { 0.58, Color3.fromRGB(42, 46, 56) }
		local secretKeypoint5 = { 0.78, Color3.fromRGB(158, 166, 182) }
		local secretKeypoint6 = { 1, Color3.fromRGB(250, 252, 255) }
		secretGradientKeys[1] = secretKeypoint1
		secretGradientKeys[2] = secretKeypoint2
		secretGradientKeys[3] = secretKeypoint3
		secretGradientKeys[4] = secretKeypoint4
		secretGradientKeys[5] = secretKeypoint5
		secretGradientKeys[6] = secretKeypoint6
		predictorUi.SecretGradient = sequence3(secretGradientKeys)
		predictorUi.SecretRotation = 90

		predictorUi.Paint = function(paintColorHex, paintText)
			return string.format("<font color=\"%s\">%s</font>", paintColorHex, paintText)
		end

		predictorUi.Bold = function(boldText)
			return "<b>" .. tostring(boldText) .. "</b>"
		end

		predictorUi.Escape = function(escapeText)
			return (string.gsub(tostring(escapeText), "[<>&]", { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" }))
		end

		predictorUi.Separator = function()
			return predictorUi.Paint(predictorUi.Color.Separator, "  " .. predictorUi.Bullet .. "  ")
		end

		predictorUi.FormatRate = function(rateValue)
			local rateNumber = tonumber(rateValue) or 0
			if rateNumber >= 1e12 then
				return string.format("%.2fT/s", rateNumber / 1e12)
			end

			if rateNumber >= 1e9 then
				return string.format("%.2fB/s", rateNumber / 1e9)
			end

			if rateNumber >= 1000000 then
				return string.format("%.2fM/s", rateNumber / 1000000)
			end

			if rateNumber >= 1000 then
				return string.format("%.1fK/s", rateNumber / 1000)
			end
			return string.format("%d/s", math.floor(rateNumber))
		end

		predictorUi.FormatWeight = function(weightValue)
			local weightNumber = tonumber(weightValue) or 0
			local str = weightNumber >= 1000 and string.format("%.0f", weightNumber) or string.format("%.2f", weightNumber)
			local weightIntPart, weightDecPart = string.match(str, "^(%-?%d+)(%.%d+)$")
			weightIntPart = weightIntPart or str
			local weightGrouped

			while true do
				local weightGroupCount
				weightGrouped, weightGroupCount = string.gsub(weightIntPart, "^(%-?%d+)(%d%d%d)", "%1,%2")

				if weightGroupCount ~= 0 then
					weightIntPart = weightGrouped
				else
					break
				end
			end

			return weightGrouped .. (weightDecPart or "") .. " Kg"
		end

		predictorUi.FormatClock = function(clockValue)
			local clockSeconds = math.max(0, math.floor(tonumber(clockValue) or 0))
			return string.format("%02dh %02dm %02ds", math.floor(clockSeconds / 3600), math.floor(clockSeconds % 3600 / 60), clockSeconds % 60)
		end

		predictorUi.ScaleFactor = function(scaleFactorInput)
			if scaleFactorInput > 5 then
				return (scaleFactorInput / 5) ^ 1.2 * 19.637875755794113
			end
			return scaleFactorInput ^ 1.85
		end

		predictorUi.MutationMultiplier = function(mutationInput)
			mutationInput = type(mutationInput) == "table" and mutationInput or {}
			local mutations = tbl.Mutations

			if type(mutations) == "table" and type(mutations.EarningsFor) == "function" then
				local ok, result = pcall(mutations.EarningsFor, mutationInput)
				if ok and type(result) == "number" then
					return result
				end
			end

			return 1
		end

		local mutationColorMap = {
			Golden = "#FFD34D",
			Silver = "#E6EEF7",
			Sakura = "#FF9ED8",
			GreatBloom = "#7CFFC4",
			Boss = "#FF7A7A",
			Monstrous = "#C08BFF",
		}

		local rainbowPalette = { "#FF6B6B", "#FFB36B", "#FFF06B", "#6BFF8A", "#6BC8FF", "#B96BFF" }

		predictorUi.MutationText = function(mutationNames)
			local mutationParts = {}

			if type(mutationNames) == "table" then
				for _, mutationName in ipairs(mutationNames) do
					local mutationUpper = string.upper(mutationLabel(mutationName))

					if mutationName == "Rainbow" or mutationName == "Prismatic" then
						local rainbowParts = {}

						for i = 1, #mutationUpper do
							table.insert(rainbowParts, predictorUi.Paint(rainbowPalette[(i - 1) % #rainbowPalette + 1], string.sub(mutationUpper, i, i)))
						end

						table.insert(mutationParts, predictorUi.Bold(table.concat(rainbowParts)))
					else
						table.insert(mutationParts, predictorUi.Bold(predictorUi.Paint(mutationColorMap[mutationName] or "#8FE3FF", predictorUi.Escape(mutationUpper))))
					end
				end
			end

			return table.concat(mutationParts, " ")
		end

		local rarityGradients = nil

		local function resolveRarityGradient(assetInfo)
			if type(assetInfo) == "table" and typeof(assetInfo.RarityGradient) == "Instance" then
				return assetInfo.RarityGradient
			end

			if rarityGradients == nil then
				local assets = ReplicatedStorage:FindFirstChild("Assets")
				assets = assets and assets:FindFirstChild("UI")
				rarityGradients = assets and assets:FindFirstChild("RarityGradients") or false
			end

			if not rarityGradients or type(assetInfo) ~= "table" then
				return nil
			end
			local gradientInstance = rarityGradients:FindFirstChild(tostring(assetInfo._id or assetInfo.DisplayName or ""))
			return gradientInstance and gradientInstance:FindFirstChild("RarityGradient") or nil
		end

		local assetInfoCache = {}

		predictorUi.AssetInfo = function(categoryArg)
			local category = tostring(categoryArg)
			local cachedAssetInfo = assetInfoCache[category]
			if cachedAssetInfo then
				return cachedAssetInfo
			end
			local directory = tbl.Assets and tbl.Assets.Directory
			local flag11 = type(directory) == "table" and directory[category] or nil

			if flag11 == nil and type(directory) == "table" then
				local normalizedCategory = string.gsub(string.lower(category), "[^%a%d]", "")

				for k, directoryEntry in pairs(directory) do
					if type(directoryEntry) == "table" then
						local matchCandidates = {}
						local str = tostring(k)
						local str2 = tostring(directoryEntry._id or "")
						local tostring = tostring
						local displayName = directoryEntry.DisplayName or ""
						local packedDisplayName = table.pack(tostring(displayName))
						matchCandidates[1] = str
						matchCandidates[2] = str2

						do
							local values = table.pack(table.unpack(packedDisplayName, 1, packedDisplayName.n))
							table.move(values, 1, values.n, 3, matchCandidates)
						end

						local egg = type(directoryEntry.Egg) == "table" and directoryEntry.Egg or nil

						if egg ~= nil then
							matchCandidates[#matchCandidates + 1] = tostring(egg.ModelName or "")
						end

						for _, candidate in ipairs(matchCandidates) do
							if candidate ~= "" and string.gsub(string.lower(candidate), "[^%a%d]", "") == normalizedCategory then
								flag11 = directoryEntry
								break
							end
						end
					end

					if flag11 == nil then
						continue
					end
					break
				end
			end

			local rarity = type(flag11) == "table" and type(flag11.Rarity) == "table" and flag11.Rarity or nil
			local icon = type(flag11) == "table" and flag11.Icon or nil
			local rarity2

			if rarity then
				rarity2 = tostring(rarity.DisplayName or rarity._id or "Common")
			else
				rarity2 = rarity
			end

			rarity2 = rarity2 or "Common"
			local color4 = rarity and typeof(rarity.Color) == "Color3" and rarity.Color or Color3.fromRGB(255, 255, 255)
			local assetInfoEntry = {}
			local name = type(flag11) == "table"

			if name then
				name = tostring(flag11.DisplayName or category)
			end

			assetInfoEntry.Name = name or category
			assetInfoEntry.Category = category
			assetInfoEntry.Rarity = rarity2
			local rarityNumber

			if rarity then
				rarityNumber = tonumber(rarity.RarityNumber or rarity.Rank)
			else
				rarityNumber = rarity
			end

			assetInfoEntry.RarityNumber = rarityNumber or 0
			assetInfoEntry.Color = color4
			assetInfoEntry.Hex = "#" .. string.upper(color4:ToHex())
			assetInfoEntry.Gradient = resolveRarityGradient(rarity)
			assetInfoEntry.EarningRate = type(flag11) == "table" and tonumber(flag11.EarningRate) or 0
			assetInfoEntry.Icon = type(icon) == "string" and icon ~= "" and icon or nil
			assetInfoCache[category] = assetInfoEntry
			return assetInfoEntry
		end

		predictorUi.Income = function(incomeAssetInfo, incomeScale, incomeMutations)
			if type(incomeScale) ~= "number" or incomeScale <= 0 then
				return 0
			end
			return math.max(math.round(incomeAssetInfo.EarningRate * predictorUi.ScaleFactor(incomeScale) * predictorUi.MutationMultiplier(incomeMutations)), 1)
		end

		local function isShown(guiObject)
			if typeof(guiObject) ~= "Instance" or not guiObject:IsDescendantOf(game) then
				return false
			end

			while guiObject do
				if guiObject:IsA("GuiObject") and not guiObject.Visible then
					return false
				end

				if guiObject:IsA("LayerCollector") then
					return guiObject.Enabled
				end
				guiObject = guiObject.Parent
			end

			return false
		end

		predictorUi.PageVisible = function()
			local ok, result = pcall(function()
				return predictorTab.Page
			end)

			if not ok or typeof(result) ~= "Instance" then
				return true
			end
			return isShown(result) and result.AbsoluteSize.X > 0
		end

		predictorUi.IsShown = isShown
	end

	sortModes = { "Value", "Rarity", "Time Left" }

	statusGroups = {
		{ Key = "Ready", Title = "READY TO HATCH", Color = predictorUi.Color.Ready },
		{ Key = "Growing", Title = "GROWING", Color = predictorUi.Color.Growing },
		{ Key = "Inventory", Title = "IN INVENTORY", Color = predictorUi.Color.Inventory },
	}

	n = 1
	paint = predictorUi.Paint
	bold = predictorUi.Bold
	color2 = predictorUi.Color
	predictorState = { Sort = sortModes[1], Spotlight = true }
	id = nil
	local strokeThicknessBase = 0.0909
	predictorCanvas = nil
	local spotlightCard = {
		Action = nil,
		ActionUnits = nil,
		Flying = nil,
		Focus = nil,
		Hatching = nil,
		Icon = nil,
		Info = nil,
		Name = nil,
		Rarity = nil,
	}
	entryRowCache = {}
	lineTextCache = {}
	layoutEntries = {}
	local cardPixelWidth = 0
	local cardPixelHeight = 0
	local strokeUnitScale = 0.06
	local lastResizeWidth = -1
	local lastResizeHeight = -1
	local lastContentHeight = -1
	local nameColumnWidth = 4
	local rarityColumnWidth = 3
	flag = false
	relayoutTicks = 0
	flag2 = true
	refreshTimer = 0
	flag3 = false
	local spotlightFocused = nil

	requestEggRefresh = function()
		flag2 = true
	end

	do
		local function wrapDiffedHandle(textHandle)
			if not textHandle or textHandle.DiffWrapped then
				return textHandle
			end
			local set = textHandle.Set
			textHandle.DiffWrapped = true

			textHandle.Set = function(newSpec)
				if type(newSpec) ~= "table" then
					return set(newSpec)
				end
				local spec = textHandle.Spec
				local changedFields = nil

				for k, specValue in pairs(newSpec) do
					if spec[k] ~= specValue then
						changedFields = changedFields or {}
						changedFields[k] = specValue
					end
				end

				if changedFields then
					set(changedFields)
				end

				return textHandle
			end

			return textHandle
		end

		local function makeSizeKey(sizeHandle, sizeValue)
			local textKey = string.gsub(tostring(sizeHandle.Spec.Text or ""), "%d", "0")
			return tostring(cardPixelHeight) .. "|" .. tostring(sizeValue) .. "|" .. textKey
		end

		local function computeGrowthTimes(growthRecord, serverTime)
			local eggRecords = tbl.EggRecords
			if type(eggRecords) ~= "table" or type(eggRecords.GrowthSecondsRemaining) ~= "function" then
				return 0, 0
			end
			local speedMultiplier = 1

			if type(eggRecords.GrowthSpeedMultiplier) == "function" then
				local ok, result = pcall(eggRecords.GrowthSpeedMultiplier, growthRecord)

				if ok and type(result) == "number" then
					speedMultiplier = result
				end
			end

			local ok, result = pcall(eggRecords.GrowthSecondsRemaining, growthRecord, serverTime, speedMultiplier)
			ok = ok and type(result) == "number"
			local fallbackRemaining = 0

			if not ok then
				result = fallbackRemaining
			end

			local growthDuration = 0

			if type(eggRecords.GrowthDuration) == "function" then
				local ok2
				ok2, growthDuration = pcall(eggRecords.GrowthDuration, growthRecord)
				ok2 = ok2 and type(growthDuration) == "number"
				local fallbackDuration = 0

				if not ok2 then
					growthDuration = fallbackDuration
				end
			end

			return result, growthDuration
		end

		local function getWeightKg(weightRecord)
			local eggRecords = tbl.EggRecords

			if type(eggRecords) == "table" and type(eggRecords.WeightKg) == "function" then
				local ok, result = pcall(eggRecords.WeightKg, weightRecord)
				if ok and type(result) == "number" then
					return result
				end
			end

			return 0
		end

		readOwnedEggRecords = function()
			local eggState = tbl.EggState
			if type(eggState) ~= "table" or type(eggState.ReadOwnerEggs) ~= "function" then
				return nil
			end
			local ok, result = pcall(eggState.ReadOwnerEggs, localPlayer.UserId)
			if not ok or type(result) ~= "table" then
				return nil
			end
			local serverTimeNow = workspace:GetServerTimeNow()
			local records = {}

			for k, eggData in pairs(result) do
				if type(eggData) == "table" then
					local eggInfo = predictorUi.AssetInfo(eggData.AssetCategory)
					local eggScale = tonumber(eggData.AssetScale) or 0
					local mutations = type(eggData.Mutations) == "table" and eggData.Mutations or {}

					local eggRecord = {
						Id = k,
						Info = eggInfo,
						Scale = eggScale,
						Weight = getWeightKg(eggData),
						Mutations = mutations,
						Income = predictorUi.Income(eggInfo, eggScale, mutations),
						Status = "Inventory",
						Remaining = math.huge,
						Percent = 0,
					}

					if eggData.Placement ~= nil then
						local ok2, result2 = pcall(eggState.IsReadyToHatch, k)

						if ok2 and result2 then
							eggRecord.Status = "Ready"
							eggRecord.Remaining = 0
							eggRecord.Percent = 100
						else
							local eggRemainingSeconds, durationSeconds = computeGrowthTimes(eggData, serverTimeNow)
							eggRecord.Status = "Growing"
							eggRecord.Remaining = eggRemainingSeconds

							if durationSeconds > 0 then
								eggRecord.Percent = math.clamp(math.floor((1 - eggRemainingSeconds / durationSeconds) * 100), 0, 100)
							end
						end
					end

					table.insert(records, eggRecord)
				end
			end

			return records
		end

		sortEggRecords = function(sortList)
			local sort = predictorState.Sort

			table.sort(sortList, function(recordA, recordB)
				if sort == sortModes[2] and recordA.Info.RarityNumber ~= recordB.Info.RarityNumber then
					return recordA.Info.RarityNumber > recordB.Info.RarityNumber
				end

				if sort == sortModes[3] and recordA.Remaining ~= recordB.Remaining then
					return recordA.Remaining < recordB.Remaining
				end
				return recordA.Income > recordB.Income
			end)
		end

		local function formatStatusText(statusRecord)
			if statusRecord.Status == "Ready" then
				return bold(paint(color2.Ready, "Ready to hatch"))
			end

			if statusRecord.Status == "Growing" then
				return bold(paint(color2.Clock, predictorUi.FormatClock(statusRecord.Remaining))) .. predictorUi.Separator() .. paint(color2.Growing, statusRecord.Percent .. "%")
			end
			return paint(color2.Inventory, "In inventory")
		end

		local function formatEggDetail(detailRecord)
			local detailParts = {}
			local mutationText = predictorUi.MutationText(detailRecord.Mutations)
			table.insert(detailParts, bold(paint(color2.Income, predictorUi.FormatRate(detailRecord.Income))))
			table.insert(detailParts, paint(color2.Scale, string.format("%.2fx", detailRecord.Scale)))
			table.insert(detailParts, paint(color2.Weight, predictorUi.FormatWeight(detailRecord.Weight)))

			if mutationText ~= "" then
				table.insert(detailParts, mutationText)
			end

			return table.concat(detailParts, predictorUi.Separator())
		end

		local iconSize = 5
		local nameX = iconSize + 0.8
		local nameHeight = 1.2
		local nameScale = 1.2
		local rarityScale = 0.936
		local entryIconSize = 2.3
		local entryPadding = 0.25
		local detailGap = 0.18
		local detailX = entryIconSize + 0.6
		local columnGap = 0.24
		local rowGap = 0.22

		local function gradientForRarity(rarityAsset)
			if string.upper(tostring(rarityAsset.Rarity)) == "SECRET" then
				return predictorUi.SecretGradient
			end
			return rarityAsset.Gradient
		end

		local function colorForRarity(colorAsset)
			return gradientForRarity(colorAsset) ~= nil and Color3.fromRGB(255, 255, 255) or colorAsset.Color
		end

		local function gradientRotationForRarity(rotationAsset)
			if string.upper(tostring(rotationAsset.Rarity)) == "SECRET" then
				return predictorUi.SecretRotation
			end
			return nil
		end

		local function getLiveEggHandle(candidateHandle)
			local liveEggHandle = candidateHandle and candidateHandle.Get()
			if not liveEggHandle or cardPixelHeight <= 0 then
				return nil
			end

			if liveEggHandle.Text ~= tostring(candidateHandle.Spec.Text or "") then
				return nil
			end
			return liveEggHandle
		end

		local function measureWidth(widthHandle)
			local widthKey = makeSizeKey(widthHandle, "w")
			if widthHandle.WidthKey == widthKey then
				return widthHandle.WidthUnits
			end
			local measuredEggHandle = getLiveEggHandle(widthHandle)
			if not measuredEggHandle then
				return nil
			end
			local size = measuredEggHandle.Size
			local textWrapped = measuredEggHandle.TextWrapped
			measuredEggHandle.TextWrapped = false
			measuredEggHandle.Size = UDim2.fromOffset(100000, math.max(1, size.Y.Offset))
			local x = measuredEggHandle.TextBounds.X
			measuredEggHandle.Size = size
			measuredEggHandle.TextWrapped = textWrapped
			if x <= 0 then
				return nil
			end
			local widthUnits = x / cardPixelHeight
			widthHandle.WidthKey = widthKey
			widthHandle.WidthUnits = widthUnits
			return widthHandle.WidthUnits
		end

		local function measureHeight(heightHandle, linesValue)
			local heightKey = makeSizeKey(heightHandle, math.floor(linesValue * 100 + 0.5))
			if heightHandle.HeightKey == heightKey then
				return heightHandle.HeightUnits
			end
			local measuredHeightHandle = getLiveEggHandle(heightHandle)
			if not measuredHeightHandle then
				return nil
			end
			local size = measuredHeightHandle.Size
			measuredHeightHandle.Size = UDim2.fromOffset(math.max(1, math.floor(linesValue * cardPixelHeight + 0.5)), 100000)
			local y = measuredHeightHandle.TextBounds.Y
			measuredHeightHandle.Size = size
			if y <= 0 then
				return nil
			end
			local heightUnits = y / cardPixelHeight
			heightHandle.HeightKey = heightKey
			heightHandle.HeightUnits = heightUnits
			return heightHandle.HeightUnits
		end

		local function hatchEgg(eggId)
			local rfEggWorldAskHatch = networking:FindFirstChild("RF/EggWorld/AskHatch")
			if not rfEggWorldAskHatch or not rfEggWorldAskHatch:IsA("RemoteFunction") then
				return false
			end
			local ok, result = pcall(rfEggWorldAskHatch.InvokeServer, rfEggWorldAskHatch, eggId)
			if not ok or result == false then
				return false
			end
			task.wait(0.35)
			local rfEggWorldAskFinishHatch = networking:FindFirstChild("RF/EggWorld/AskFinishHatch")

			if rfEggWorldAskFinishHatch and rfEggWorldAskFinishHatch:IsA("RemoteFunction") then
				pcall(rfEggWorldAskFinishHatch.InvokeServer, rfEggWorldAskFinishHatch, eggId)
			end

			return true
		end

		spotlightCard.RunAction = function()
			local focus = spotlightCard.Focus
			if type(focus) ~= "table" or focus.Id == nil then
				return
			end
			local str = tostring(focus.Id)

			if focus.Status == "Inventory" then
				local eggState = tbl.EggState
				if type(eggState) == "table" and type(eggState.WearEggTool) == "function" and pcall(eggState.WearEggTool, str) then
					return
				end
				local rfEggWorldAskWearTool = networking:FindFirstChild("RF/EggWorld/AskWearTool")

				if rfEggWorldAskWearTool and rfEggWorldAskWearTool:IsA("RemoteFunction") then
					pcall(rfEggWorldAskWearTool.InvokeServer, rfEggWorldAskWearTool, str)
				end

				return
			end

			if focus.Status == "Ready" then
				if not spotlightCard.Hatching then
					spotlightCard.Hatching = true
					pcall(hatchEgg, str)
					spotlightCard.Hatching = false
				end

				return
			end

			if spotlightCard.Flying or type(saeApi.FlyTo) ~= "function" then
				return
			end
			local placedEggRenders = workspace:FindFirstChild("PlacedEggRenders")
			local placedEggModel = nil

			if placedEggRenders then
				for _, child in ipairs(placedEggRenders:GetChildren()) do
					if string.find(child.Name, str, 1, true) or child:GetAttribute("Uid") == str then
						placedEggModel = child
						break
					end
				end
			end

			if not placedEggModel then
				return
			end

			local ok, result = pcall(function()
				return placedEggModel:IsA("Model") and placedEggModel:GetPivot() or placedEggModel.CFrame
			end)

			if not ok then
				return
			end
			local movement = saeApi.Movement
			if movement.Owner ~= nil and movement.Owner ~= "treadmill" or movement.PlaceWanted or saeApi.Steal.Active or saeApi.Steal.Wanted or saeApi.Steal.Carrying then
				return
			end
			spotlightCard.Flying = true

			if saeApi.ClaimMovement("predictor") then
				if saeApi.Treadmill.Riding or saeApi.OnBelt() then
					pcall(saeApi.ExitBelt)
				end

				pcall(saeApi.FlyTo, result.Position + Vector3.new(0, 3, 0), function()
					return false
				end, "fly")

				saeApi.ReleaseMovement("predictor")
			end

			spotlightCard.Flying = false
		end

		buildPredictorPanel = function(eggCardCanvas)
			predictorCanvas = eggCardCanvas
			eggCardCanvas:SetDock(5, { Gap = rowGap, DividerColor = Color3.fromRGB(170, 174, 184) })
			local eggCardRoot = eggCardCanvas:Dock()

			spotlightCard.Icon = eggCardCanvas:Image({
				Parent = eggCardRoot,
				X = 0,
				Y = 0,
				Width = iconSize,
				Height = iconSize,
				Corner = 0.35,
				Background = "#000000",
				BackgroundTransparency = 0.26,
				StrokeThickness = strokeThicknessBase,
				StrokeTransparency = 0,
				ZIndex = 8,
			})

			spotlightCard.Name = eggCardCanvas:Text({
				Parent = eggCardRoot,
				X = nameX,
				Y = 0,
				Height = nameHeight,
				Scale = nameScale,
				Wrap = false,
				Gradient = predictorUi.NameGradient,
				TextStrokeTransparency = 1,
				ZIndex = 9,
			})

			spotlightCard.Rarity = eggCardCanvas:Text({
				Parent = eggCardRoot,
				X = nameX,
				Y = 0,
				Height = nameHeight,
				Scale = rarityScale,
				Wrap = false,
				Font = predictorUi.RarityFont,
				TextStrokeTransparency = 1,
				StrokeTransparency = 0.08,
				ZIndex = 9,
			})

			spotlightCard.Info = eggCardCanvas:Text({ Parent = eggCardRoot, X = nameX, Y = nameHeight, Height = iconSize - nameHeight, Wrap = false, ZIndex = 9 })

			spotlightCard.Action = eggCardCanvas:Button({
				Parent = eggCardRoot,
				X = 0,
				Y = 0,
				Width = 5,
				Height = nameHeight - 0.1,
				Text = "",
				Scale = 1,
				Background = "#000000",
				BackgroundTransparency = 0.55,
				HoverTransparency = 0.3,
				PressTransparency = 0.15,
				Corner = 0.35,
				StrokeColor = Color3.fromRGB(255, 255, 255),
				StrokeThickness = strokeThicknessBase,
				StrokeTransparency = 0.6,
				Visible = false,
				ZIndex = 10,
				Callback = function()
					if type(spotlightCard.RunAction) == "function" then
						task.spawn(spotlightCard.RunAction)
					end
				end,
			})

			eggCardCanvas:OnResize(function(resizeWidget, newWidth, newHeight)
				if newWidth == lastResizeWidth and newHeight == lastResizeHeight then
					return
				end
				lastResizeWidth = newWidth
				lastResizeHeight = newHeight
				cardPixelWidth = newWidth / math.max(newHeight, 1)
				cardPixelHeight = newHeight
				relayoutTicks = 2
				strokeUnitScale = 0.9 / math.max(eggCardCanvas:TextSize(), 1)
				spotlightCard.Rarity.Set({ StrokeThickness = strokeUnitScale })

				for _, rowEntry in ipairs(entryRowCache) do
					rowEntry.Rarity.Set({ StrokeThickness = strokeUnitScale })
				end
			end)

			for _, cardFieldName in ipairs({ "Icon", "Name", "Rarity", "Info", "Action" }) do
				wrapDiffedHandle(spotlightCard[cardFieldName])
			end
		end

		getLineText = function(lineIndex)
			local eggLineLabel = lineTextCache[lineIndex]

			if not eggLineLabel then
				eggLineLabel = predictorCanvas:Text({ Name = "Line", X = 0, Y = 0, Width = 1, Height = 1, Wrap = true, Visible = false })
				lineTextCache[lineIndex] = wrapDiffedHandle(eggLineLabel)
			end

			return eggLineLabel
		end

		getEntryRow = function(rowIndex)
			local cachedRow = entryRowCache[rowIndex]
			if cachedRow then
				return cachedRow
			end
			local rowEntryWidget = { Frame = nil, Id = nil, Icon = nil, Name = nil, Rarity = nil, Detail = nil, Status = nil }

			rowEntryWidget.Frame = predictorCanvas:Button({
				Name = "Entry",
				Text = "",
				Background = "#000000",
				BackgroundTransparency = 0.74,
				HoverTransparency = 0.46,
				PressTransparency = 0.3,
				Corner = 0.35,
				X = 0,
				Y = 0,
				Width = 1,
				Height = 1,
				Visible = false,
				Callback = function()
					if rowEntryWidget.Id ~= nil then
						id = rowEntryWidget.Id
						requestEggRefresh()
					end
				end,
			})

			rowEntryWidget.Icon = predictorCanvas:Image({
				Parent = rowEntryWidget.Frame,
				X = entryPadding,
				Y = 0,
				Width = entryIconSize,
				Height = entryIconSize,
				Corner = 0.35,
				Background = "#000000",
				BackgroundTransparency = 0.45,
				StrokeThickness = strokeThicknessBase,
				StrokeTransparency = 0,
			})

			rowEntryWidget.Name = predictorCanvas:Text({
				Parent = rowEntryWidget.Frame,
				X = entryPadding + detailX,
				Y = 0,
				Width = 1,
				Height = nameHeight,
				Scale = nameScale,
				Wrap = false,
				Gradient = predictorUi.NameGradient,
				TextStrokeTransparency = 1,
			})

			rowEntryWidget.Rarity = predictorCanvas:Text({
				Parent = rowEntryWidget.Frame,
				X = entryPadding + detailX,
				Y = 0,
				Width = 1,
				Height = nameHeight,
				Scale = rarityScale,
				Wrap = false,
				Font = predictorUi.RarityFont,
				TextStrokeTransparency = 1,
				StrokeTransparency = 0.08,
				StrokeThickness = strokeUnitScale,
			})

			rowEntryWidget.Detail = predictorCanvas:Text({
				Parent = rowEntryWidget.Frame,
				X = entryPadding + detailX,
				Y = nameHeight,
				Width = math.max(1, cardPixelWidth - detailX - entryPadding * 2),
				Height = 1,
				Wrap = true,
			})

			rowEntryWidget.Status = predictorCanvas:Text({ Parent = rowEntryWidget.Frame, X = 0, Y = 0, Width = 1, Height = nameHeight, Wrap = false, Align = "Right" })

			for _, rowFieldName in ipairs({ "Frame", "Icon", "Name", "Rarity", "Detail", "Status" }) do
				wrapDiffedHandle(rowEntryWidget[rowFieldName])
			end

			entryRowCache[rowIndex] = rowEntryWidget
			return rowEntryWidget
		end

		summarizeEggs = function(summaryRecords)
			local statusCounts = { Ready = 0, Growing = 0, Inventory = 0 }
			local totalIncome = 0
			local topRecord = nil

			for _, summaryRecord in ipairs(summaryRecords) do
				local status = summaryRecord.Status
				statusCounts[status] = statusCounts[status] + 1
				totalIncome += summaryRecord.Income

				if not topRecord or summaryRecord.Income > topRecord.Income then
					topRecord = summaryRecord
				end
			end

			return bold(paint(color2.Text, tostring(#summaryRecords) .. " eggs")) .. predictorUi.Separator() .. bold(paint(color2.Ready, statusCounts.Ready .. " ready")) .. predictorUi.Separator() .. bold(paint(color2.Growing, statusCounts.Growing .. " growing")) .. predictorUi.Separator() .. bold(paint(color2.Inventory, statusCounts.Inventory .. " in bag")) .. predictorUi.Separator() .. paint(color2.Text, "Total") .. " " .. bold(paint(color2.Income, predictorUi.FormatRate(totalIncome))), topRecord
		end

		matchesFilter = function(searchRecord, query)
			if query == "" then
				return true
			end
			local str = " " .. searchRecord.Status
			local searchHaystack = string.lower(tostring(searchRecord.Info.Name) .. " " .. tostring(searchRecord.Info.Rarity) .. str)

			for _, mutation in ipairs(searchRecord.Mutations) do
				searchHaystack ..= " " .. string.lower(tostring(mutation))
			end

			return string.find(searchHaystack, query, 1, true) ~= nil
		end

		local function formatCardInfo(cardRecord)
			local infoLines = {}
			local incomeText = bold(paint(color2.Income, predictorUi.FormatRate(cardRecord.Income)))
			local str = paint(color2.Scale, string.format("%.2fx", cardRecord.Scale)) .. predictorUi.Separator() .. paint(color2.Weight, predictorUi.FormatWeight(cardRecord.Weight))
			infoLines[1] = incomeText
			infoLines[2] = str

			do
				local values = table.pack(formatStatusText(cardRecord))
				table.move(values, 1, values.n, 3, infoLines)
			end

			local mutationLine = predictorUi.MutationText(cardRecord.Mutations)
			table.insert(infoLines, mutationLine ~= "" and mutationLine or paint(color2.Hint, "Tap an egg below to preview it"))
			return table.concat(infoLines, "\n")
		end

		updateSpotlight = function(focusRecord)
			local flag11 = predictorState.Spotlight and focusRecord ~= nil

			if spotlightFocused ~= flag11 then
				spotlightFocused = flag11
				predictorCanvas:SetDock(flag11 and 5 or 0, { Gap = rowGap })
			end

			spotlightCard.Icon.Set({ Visible = flag11 })
			spotlightCard.Name.Set({ Visible = flag11 })
			spotlightCard.Rarity.Set({ Visible = flag11 })
			spotlightCard.Info.Set({ Visible = flag11 })
			spotlightCard.Action.Set({ Visible = flag11 })
			spotlightCard.Focus = flag11 and focusRecord or nil
			if not flag11 then
				return
			end
			local info = focusRecord.Info

			spotlightCard.Action.Set({
				Text = focusRecord.Status == "Inventory" and bold(paint(color2.Inventory, "Hold egg")) or (focusRecord.Status == "Ready" and bold(paint(color2.Ready, "Hatch egg")) or bold(paint(color2.Growing, "Fly to egg"))),
			})

			spotlightCard.Icon.Set({ Visible = info.Icon ~= nil, Image = info.Icon or "", StrokeColor = info.Color })
			spotlightCard.Name.Set({ Text = predictorUi.Escape(info.Name) })

			spotlightCard.Rarity.Set({
				Text = string.upper(tostring(info.Rarity)),
				Color = colorForRarity(info),
				Gradient = gradientForRarity(info),
				GradientRotation = gradientRotationForRarity(info),
			})

			spotlightCard.Info.Set({ Text = formatCardInfo(focusRecord) })
		end

		updateEntryRow = function(rowWidget, updateRecord)
			local info = updateRecord.Info
			rowWidget.Id = updateRecord.Id
			rowWidget.Frame.Set({ Visible = true, BackgroundTransparency = updateRecord.Id == id and 0.12 or 0.74 })
			rowWidget.Icon.Set({ Visible = info.Icon ~= nil, Image = info.Icon or "", StrokeColor = info.Color })
			rowWidget.Name.Set({ Text = predictorUi.Escape(info.Name) })

			rowWidget.Rarity.Set({
				Text = string.upper(tostring(info.Rarity)),
				Color = colorForRarity(info),
				Gradient = gradientForRarity(info),
				GradientRotation = gradientRotationForRarity(info),
			})

			rowWidget.Detail.Set({ Text = formatEggDetail(updateRecord) })
			rowWidget.Status.Set({ Text = formatStatusText(updateRecord) })
		end

		relayoutEntries = function()
			if cardPixelWidth <= 0 then
				return
			end
			flag = false
			local cardAvailableWidth = math.max(1, cardPixelWidth - nameX)
			local actionWidth = measureWidth(spotlightCard.Action)

			if actionWidth then
				spotlightCard.ActionUnits = actionWidth + 1.4
			else
				flag = true
			end

			local actionWidthClamped = math.min(spotlightCard.ActionUnits or 5, cardAvailableWidth * 0.45)
			local remainingAfterAction = math.max(1, cardAvailableWidth - actionWidthClamped - columnGap)
			spotlightCard.Action.Set({ X = cardPixelWidth - actionWidthClamped, Y = 0.05, Width = actionWidthClamped, Height = nameHeight - 0.1 })
			local cardRarityWidth = measureWidth(spotlightCard.Rarity)

			if cardRarityWidth then
				rarityColumnWidth = cardRarityWidth + 0.1
			else
				flag = true
			end

			local cardNameWidth = measureWidth(spotlightCard.Name)

			if cardNameWidth then
				nameColumnWidth = math.min(cardNameWidth + 0.1, math.max(1, remainingAfterAction - rarityColumnWidth - columnGap))
			else
				flag = true
			end

			spotlightCard.Name.Set({ X = nameX, Y = 0, Width = nameColumnWidth, Height = nameHeight })

			spotlightCard.Rarity.Set({
				X = nameX + nameColumnWidth + columnGap,
				Y = 0,
				Width = math.max(0.5, math.min(rarityColumnWidth, remainingAfterAction - nameColumnWidth - columnGap)),
				Height = nameHeight,
			})

			spotlightCard.Info.Set({ X = nameX, Y = nameHeight, Width = cardAvailableWidth, Height = math.max(1, iconSize - nameHeight) })
			local eggItemWidth = math.max(1, cardPixelWidth - detailX - entryPadding * 2)
			local eggRowOffset = 0

			for _, eggLayoutEntry in ipairs(layoutEntries) do
				if eggLayoutEntry.Kind == "text" then
					local handle = eggLayoutEntry.Handle
					local eggEntryHeight = measureHeight(handle, cardPixelWidth)

					if eggEntryHeight then
						eggLayoutEntry.Height = eggEntryHeight
					else
						flag = true
					end

					local eggEntryHeightPx = math.max(1, eggLayoutEntry.Height or 1)
					handle.Set({ X = 0, Y = eggRowOffset + (eggLayoutEntry.Gap and 0.5 or 0), Width = cardPixelWidth, Height = eggEntryHeightPx })
					eggRowOffset += eggEntryHeightPx + rowGap * 0.5 + (eggLayoutEntry.Gap and 0.5 or 0)
				else
					local item = eggLayoutEntry.Item
					local eggDetailHeight = measureHeight(item.Detail, eggItemWidth)

					if eggDetailHeight then
						item.DetailUnits = eggDetailHeight
					else
						flag = true
					end

					local eggDetailHeightUnits = math.clamp(item.DetailUnits or 1, 1, 4)
					local eggStatusWidth = measureWidth(item.Status)

					if eggStatusWidth then
						item.StatusUnits = eggStatusWidth + 0.23
					else
						flag = true
					end

					local eggStatusWidthUnits = math.min(eggItemWidth * 0.42, math.max(2.73, item.StatusUnits or 2.73))
					local eggRemainingAfterStatus = math.max(1, eggItemWidth - eggStatusWidthUnits - columnGap)
					local itemRarityWidth = measureWidth(item.Rarity)

					if itemRarityWidth then
						item.RarityUnits = itemRarityWidth + 0.1
					else
						flag = true
					end

					local eggRarityWidthUnits = math.min(item.RarityUnits or 3, eggRemainingAfterStatus * 0.5)
					local itemNameWidth = measureWidth(item.Name)

					if itemNameWidth then
						item.NameUnits = itemNameWidth + 0.1
					else
						flag = true
					end

					local min = math.min
					local max = math.max
					local nameUnits = item.NameUnits or 4
					local max2 = math.max
					local eggRemainingForName = eggRemainingAfterStatus - eggRarityWidthUnits - columnGap
					local eggNameWidthUnits = min(max(1, nameUnits), max2(1, eggRemainingForName))
					local eggIconGap = detailGap * 2
					local eggRowHeight = math.max(eggDetailHeightUnits + nameHeight, 2.3) + eggIconGap
					local eggRowVerticalCenter = (eggRowHeight - eggDetailHeightUnits - nameHeight) / 2
					item.Frame.Set({ X = 0, Y = eggRowOffset, Width = cardPixelWidth, Height = eggRowHeight })
					item.Icon.Set({ Y = (eggRowHeight - entryIconSize) / 2 })
					item.Name.Set({ X = entryPadding + detailX, Y = eggRowVerticalCenter, Width = eggNameWidthUnits })
					item.Rarity.Set({ X = entryPadding + detailX + eggNameWidthUnits + columnGap, Y = eggRowVerticalCenter, Width = math.max(0.5, eggRarityWidthUnits) })
					item.Detail.Set({ X = entryPadding + detailX, Y = eggRowVerticalCenter + nameHeight, Width = eggItemWidth, Height = eggDetailHeightUnits })

					item.Status.Set({
						Visible = eggLayoutEntry.HasStatus,
						X = entryPadding + detailX + eggItemWidth - eggStatusWidthUnits,
						Y = eggRowVerticalCenter,
						Width = math.max(0.5, eggStatusWidthUnits),
					})

					eggRowOffset += eggRowHeight + rowGap
				end
			end

			local eggListContentHeight = math.max(1, eggRowOffset)

			if math.abs(eggListContentHeight - lastContentHeight) > 0.01 then
				lastContentHeight = eggListContentHeight
				predictorCanvas:SetContentLines(eggListContentHeight)
			end
		end
	end
end

local notify, TweenService, GuiService, StarterGui, antiGuard, antiGuardTheme, LinkhiveAntiGuard

do
	local function refreshEggList()
		if not predictorCanvas then
			return
		end
		relayoutTicks = 2
		local eggRecords = readOwnedEggRecords()
		table.clear(layoutEntries)
		local textLineCount = 0

		local function addTextLine(lineText, lineGap)
			textLineCount += 1
			local eggLineHandle = getLineText(textLineCount)
			eggLineHandle.Set({ Visible = true, Text = lineText })
			table.insert(layoutEntries, { Kind = "text", Handle = eggLineHandle, Gap = lineGap })
		end

		local itemCount

		if not eggRecords then
			updateSpotlight(nil)
			addTextLine(bold(paint(color2.Hint, "Egg data is not available yet")), false)
			itemCount = 0
		else
			sortEggRecords(eggRecords)
			local summaryText, topEggRecord = summarizeEggs(eggRecords)
			addTextLine(summaryText, false)
			local focusedRecord = nil

			if id ~= nil then
				focusedRecord = nil

				for _, spotlightRecord in ipairs(eggRecords) do
					if spotlightRecord.Id == id then
						focusedRecord = spotlightRecord
						break
					else
						focusedRecord = nil
					end
				end
			end

			updateSpotlight(focusedRecord or topEggRecord)
			local searchQuery = string.lower(predictorCanvas:Query())
			local filteredRecords = {}

			for _, filterRecord in ipairs(eggRecords) do
				if matchesFilter(filterRecord, searchQuery) then
					table.insert(filteredRecords, filterRecord)
				end
			end

			if #filteredRecords == 0 then
				addTextLine(paint(color2.Hint, #eggRecords == 0 and "No eggs yet" or string.format("No results for \"%s\"", predictorUi.Escape(searchQuery))), false)
				itemCount = 0
			else
				itemCount = 0

				for _, statusGroup in ipairs(statusGroups) do
					local groupRecords = {}

					for _, groupRecord in ipairs(filteredRecords) do
						if groupRecord.Status == statusGroup.Key then
							table.insert(groupRecords, groupRecord)
						end
					end

					if #groupRecords > 0 then
						local flag4 = #layoutEntries > 0
						addTextLine(string.format("<b><font color=\"%s\">%s</font></b> <font color=\"#AAAAAA\">(%d)</font>", statusGroup.Color, statusGroup.Title, #groupRecords), flag4)

						for _, rowRecord in ipairs(groupRecords) do
							itemCount += 1
							local eggRow = getEntryRow(itemCount)
							updateEntryRow(eggRow, rowRecord)
							table.insert(layoutEntries, { Kind = "item", Item = eggRow, HasStatus = true })
						end
					end
				end
			end
		end

		for i = textLineCount + 1, #lineTextCache do
			lineTextCache[i].Set({ Visible = false })
		end

		for i = itemCount + 1, #entryRowCache do
			entryRowCache[i].Frame.Set({ Visible = false })
		end

		relayoutEntries()
		relayoutTicks = 2
	end

	predictorUi.RequestEggRefresh = requestEggRefresh

	if not predictorUi.Ready then
		eggPredictorSection:CreateText({ Name = "Egg Predictor", Text = "Update the Linkhive library to use the predictor canvas." })
	else
		eggPredictorSection:CreateDropdown({
			Name = "Sort By",
			Options = sortModes,
			Default = sortModes[1],
			Callback = function(sort)
				if table.find(sortModes, sort) then
					predictorState.Sort = sort
					requestEggRefresh()
				end
			end,
		})

		eggPredictorSection:CreateToggle({
			Name = "Preview Card",
			Default = true,
			Callback = function(toggleValue)
				predictorState.Spotlight = toggleValue == true
				requestEggRefresh()
			end,
		})

		local eggCanvas = eggPredictorSection:CreateCanvas({
			Name = "Egg Predictor",
			Search = true,
			SearchPlaceholder = "Search eggs...",
			Layout = "free",
			Style = {
				TextScale = 0.84,
				LineHeight = 1.1,
				MinLines = 16,
				MaxLines = 32,
				BackgroundTransparency = 0.5,
				ScrollBarColor = Color3.fromRGB(170, 174, 184),
				TextColor = Color3.fromRGB(255, 255, 255),
				TextStrokeTransparency = 0.7,
			},
			Build = function(eggBuildCanvas)
				buildPredictorPanel(eggBuildCanvas)
				requestEggRefresh()
			end,
		})

		addCleanup(function()
			eggCanvas:Destroy()
		end)

		local connection = RunService.Heartbeat:Connect(function(deltaTime)
			local pageVisible = predictorUi.PageVisible()
			local flag4

			if pageVisible then
				flag4 = predictorCanvas == nil or predictorUi.IsShown(predictorCanvas:Root())
			else
				flag4 = pageVisible
			end

			if flag4 and not flag3 then
				flag2 = true
			end

			flag3 = flag4
			if not pageVisible then
				return
			end
			refreshTimer += deltaTime

			if flag4 and flag2 or refreshTimer >= n then
				refreshTimer = 0

				if flag4 then
					flag2 = false
					pcall(refreshEggList)
				end

				if predictorUi.RefreshFuse then
					pcall(predictorUi.RefreshFuse)
				end
			end

			if flag4 and (relayoutTicks > 0 or flag) then
				if relayoutTicks > 0 then
					relayoutTicks -= 1
				end

				pcall(relayoutEntries)
			end

			if predictorUi.PlaceFuse then
				predictorUi.PlaceFuse()
			end
		end)

		addCleanup(function()
			connection:Disconnect()
		end)
	end

	local paint2, bold2, color3, fuseIconSize, fuseNameX, fuseNameHeight, fuseNameScale, fuseRarityScale, fuseSlotIconSize, fuseSlotPadding
	local fuseDetailGap, fuseDetailX, fuseRowGap, activeFuseCanvas

	do
		local scaleBands = {
			{ min = 0.85, max = 1.05, weight = 2000 },
			{ min = 1.45, max = 1.55, weight = 250 },
			{ min = 1.9, max = 2.1, weight = 125 },
			{ min = 2.85, max = 3.15, weight = 62.5 },
			{ min = 3.8, max = 4.2, weight = 31.25 },
			{ min = 0.3, max = 0.45, weight = 18 },
			{ min = 0.1, max = 0.2, weight = 5 },
			{ min = 5.8, max = 6.2, weight = 15.625 },
			{ min = 9.5, max = 12.5, weight = 3 },
			{ min = 12, max = 17, weight = 0.05 },
			{ min = 20, max = 35, weight = 0.0001 },
		}

		paint2 = predictorUi.Paint
		bold2 = predictorUi.Bold
		color3 = predictorUi.Color
		fuseIconSize = 5
		fuseNameX = fuseIconSize + 0.8
		fuseNameHeight = 1.2
		fuseNameScale = 1.2
		fuseRarityScale = 0.936
		fuseSlotIconSize = 2.3
		fuseSlotPadding = 0.25
		fuseDetailGap = 0.18
		fuseDetailX = fuseSlotIconSize + 0.6
		local fuseColumnGap = 0.24
		fuseRowGap = 0.22
		local fuseStrokeUnitScale = 0.0909
		activeFuseCanvas = nil
		local fuseCard = {}
		local slotCache = {}
		local lineCache = {}
		local fuseLayoutEntries = {}
		local fuseCardPixelWidth = 0
		local fuseCardPixelHeight = 0
		local fuseStrokeScale = 0.06
		local fuseLastResizeWidth = -1
		local fuseLastResizeHeight = -1
		local fuseLastContentHeight = -1
		local fuseNameColumnWidth = 4
		local fuseRarityColumnWidth = 3
		local flag4 = false
		local fuseResizeCountdown = 0
		local cachedBands = nil

		local colorBands = {
			{ Min = 0, Color = "#8F98A8" },
			{ Min = 0.3, Color = "#C6CDDA" },
			{ Min = 0.85, Color = "#FFFFFF" },
			{ Min = 1.45, Color = "#7CFF9E" },
			{ Min = 1.9, Color = "#4FE0FF" },
			{ Min = 2.85, Color = "#6FA0FF" },
			{ Min = 3.8, Color = "#C08BFF" },
			{ Min = 5.8, Color = "#FF9A3D" },
			{ Min = 9.5, Color = "#FF5C5C" },
			{ Min = 12, Color = "#FFD34D" },
			{ Min = 20, Color = "#FF4DE8" },
		}

		local function colorForScale(scale)
			local bestMin = -math.huge
			local str = "#FFFFFF"

			for _, scaleBand in ipairs(colorBands) do
				if scale + 0.001 >= scaleBand.Min and scaleBand.Min > bestMin then
					str = scaleBand.Color
					bestMin = scaleBand.Min
				end
			end

			return str
		end

		local function weightForScale(category, scaleArg)
			local eggRecords = tbl.EggRecords
			if type(eggRecords) ~= "table" or type(eggRecords.WeightKgForScale) ~= "function" then
				return nil
			end
			local ok, result = pcall(eggRecords.WeightKgForScale, category, scaleArg)
			if ok and type(result) == "number" and result > 0 then
				return result
			end
			return nil
		end

		local function bestMutation(mutations)
			if type(mutations) ~= "table" or #mutations == 0 then
				return nil
			end
			local bestMultiplier = -math.huge
			local bestMutationName = nil

			for _, mutation in ipairs(mutations) do
				local multiplier = predictorUi.MutationMultiplier({ mutation })

				if multiplier > bestMultiplier then
					bestMultiplier = multiplier
					bestMutationName = mutation
				end
			end

			return bestMutationName
		end

		local function getScaleBands()
			if cachedBands then
				return cachedBands
			end
			local eggRecords = tbl.EggRecords
			local getupvalues_ = type(debug) == "table" and debug.getupvalues or getupvalues

			if type(eggRecords) == "table" and type(eggRecords.DrawAssetScale) == "function" and type(getupvalues_) == "function" then
				local ok, result = pcall(getupvalues_, eggRecords.DrawAssetScale)

				if ok and type(result) == "table" then
					for _, upvalue in pairs(result) do
						if type(upvalue) == "table" and type(upvalue[1]) == "table" and upvalue[1].min and upvalue[1].weight then
							cachedBands = upvalue
							break
						end
					end
				end
			end

			cachedBands = cachedBands or scaleBands
			return cachedBands
		end

		local function bandWeightBias(scales, minScale, maxScale)
			local fuseKernel = tbl.FuseKernel

			if type(fuseKernel) == "table" and type(fuseKernel.BandWeightBias) == "function" then
				local ok, result = pcall(fuseKernel.BandWeightBias, scales, minScale, maxScale)
				if ok and type(result) == "number" then
					return result
				end
			end

			return math.exp(math.log((scales[1] + scales[2] + scales[3]) / 3) / 0.69314718055994529 * (math.log((minScale + maxScale) / 2) / 0.69314718055994529) * 0.6)
		end

		local function readFuseState()
			local save = tbl.Save
			if type(save) ~= "table" or type(save.Get) ~= "function" then
				return nil
			end
			local ok, result = pcall(save.Get)
			if not ok or type(result) ~= "table" then
				return nil
			end
			local fusionSlots = type(result.FusionSlots) == "table" and result.FusionSlots or {}
			local inventory = type(result.Inventory) == "table" and result.Inventory or {}
			local fuseItems = {}

			for i = 1, 3 do
				local slotId = fusionSlots[i]
				local flag5 = slotId ~= nil and inventory[slotId] or nil

				if type(flag5) == "table" then
					table.insert(fuseItems, {
						Category = flag5.Category,
						Scale = tonumber(flag5.Scale) or 1,
						Mutations = type(flag5.Mutations) == "table" and flag5.Mutations or {},
					})
				end
			end

			return {
				Items = fuseItems,
				Locked = result.FusionLocked == true,
				Duration = tonumber(result.FusionDuration) or 0,
				Reward = result.FusionEggReward ~= nil and result.FusionEggReward ~= false,
			}
		end

		local function fuseGradientForRarity(fuseRarityAsset)
			if string.upper(tostring(fuseRarityAsset.Rarity)) == "SECRET" then
				return predictorUi.SecretGradient
			end
			return fuseRarityAsset.Gradient
		end

		local function fuseColorForRarity(fuseColorAsset)
			return fuseGradientForRarity(fuseColorAsset) ~= nil and Color3.fromRGB(255, 255, 255) or fuseColorAsset.Color
		end

		local function fuseRotationForRarity(fuseRotationAsset)
			if string.upper(tostring(fuseRotationAsset.Rarity)) == "SECRET" then
				return predictorUi.SecretRotation
			end
			return nil
		end

		local function buildFuseCard(fuseCardCanvas)
			activeFuseCanvas = fuseCardCanvas
			fuseCardCanvas:SetDock(5, { Gap = fuseRowGap, DividerColor = Color3.fromRGB(170, 174, 184) })
			local fuseCardRoot = fuseCardCanvas:Dock()

			fuseCard.Icon = fuseCardCanvas:Image({
				Parent = fuseCardRoot,
				X = 0,
				Y = 0,
				Width = fuseIconSize,
				Height = fuseIconSize,
				Corner = 0.35,
				Background = "#000000",
				BackgroundTransparency = 0.26,
				StrokeThickness = fuseStrokeUnitScale,
				StrokeTransparency = 0,
				ZIndex = 8,
			})

			fuseCard.Name = fuseCardCanvas:Text({
				Parent = fuseCardRoot,
				X = fuseNameX,
				Y = 0,
				Height = fuseNameHeight,
				Scale = fuseNameScale,
				Wrap = false,
				Gradient = predictorUi.NameGradient,
				TextStrokeTransparency = 1,
				ZIndex = 9,
			})

			fuseCard.Rarity = fuseCardCanvas:Text({
				Parent = fuseCardRoot,
				X = fuseNameX,
				Y = 0,
				Height = fuseNameHeight,
				Scale = fuseRarityScale,
				Wrap = false,
				Font = predictorUi.RarityFont,
				TextStrokeTransparency = 1,
				StrokeTransparency = 0.08,
				ZIndex = 9,
			})

			fuseCard.Info = fuseCardCanvas:Text({ Parent = fuseCardRoot, X = fuseNameX, Y = fuseNameHeight, Height = fuseIconSize - fuseNameHeight, Wrap = false, ZIndex = 9 })

			fuseCardCanvas:OnResize(function(fuseResizeWidget, fuseNewWidth, fuseNewHeight)
				if fuseNewWidth == fuseLastResizeWidth and fuseNewHeight == fuseLastResizeHeight then
					return
				end
				fuseLastResizeWidth = fuseNewWidth
				fuseLastResizeHeight = fuseNewHeight
				fuseCardPixelWidth = fuseNewWidth / math.max(fuseNewHeight, 1)
				fuseCardPixelHeight = fuseNewHeight
				fuseResizeCountdown = 2
				fuseStrokeScale = 0.9 / math.max(fuseCardCanvas:TextSize(), 1)
				fuseCard.Rarity.Set({ StrokeThickness = fuseStrokeScale })

				for _, slotRowEntry in ipairs(slotCache) do
					slotRowEntry.Rarity.Set({ StrokeThickness = fuseStrokeScale })
				end
			end)
		end

		local function getLiveSlotHandle(slotHandle)
			local liveFuseHandle = slotHandle and slotHandle.Get()
			if not liveFuseHandle or fuseCardPixelHeight <= 0 then
				return nil
			end

			if liveFuseHandle.Text ~= tostring(slotHandle.Spec.Text or "") then
				return nil
			end
			return liveFuseHandle
		end

		local function measureSlotWidth(slotWidthHandle)
			local measuredFuseHandle = getLiveSlotHandle(slotWidthHandle)
			if not measuredFuseHandle then
				return nil
			end
			local size = measuredFuseHandle.Size
			local textWrapped = measuredFuseHandle.TextWrapped
			measuredFuseHandle.TextWrapped = false
			measuredFuseHandle.Size = UDim2.fromOffset(100000, math.max(1, size.Y.Offset))
			local x = measuredFuseHandle.TextBounds.X
			measuredFuseHandle.Size = size
			measuredFuseHandle.TextWrapped = textWrapped
			if x <= 0 then
				return nil
			end
			return x / fuseCardPixelHeight
		end

		local function measureSlotHeight(slotHeightHandle, slotLinesValue)
			local measuredSlotHandle = getLiveSlotHandle(slotHeightHandle)
			if not measuredSlotHandle then
				return nil
			end
			local size = measuredSlotHandle.Size
			measuredSlotHandle.Size = UDim2.fromOffset(math.max(1, math.floor(slotLinesValue * fuseCardPixelHeight + 0.5)), 100000)
			local y = measuredSlotHandle.TextBounds.Y
			measuredSlotHandle.Size = size
			if y <= 0 then
				return nil
			end
			return y / fuseCardPixelHeight
		end

		local function getFuseLineLabel(fuseLineIndex)
			local cachedLineLabel = lineCache[fuseLineIndex]

			if not cachedLineLabel then
				local newLineLabel = activeFuseCanvas:Text({ Name = "Line", X = 0, Y = 0, Width = 1, Height = 1, Wrap = true, Visible = false })
				lineCache[fuseLineIndex] = newLineLabel
				cachedLineLabel = newLineLabel
			end

			return cachedLineLabel
		end

		local function getFuseSlot(fuseSlotIndex)
			local cachedSlot = slotCache[fuseSlotIndex]
			if cachedSlot then
				return cachedSlot
			end

			local slotWidget = {
				Frame = activeFuseCanvas:Frame({
					Name = "Slot",
					Background = "#000000",
					BackgroundTransparency = 0.74,
					Corner = 0.35,
					X = 0,
					Y = 0,
					Width = 1,
					Height = 1,
					Visible = false,
				}),
			}

			slotWidget.Icon = activeFuseCanvas:Image({
				Parent = slotWidget.Frame,
				X = fuseSlotPadding,
				Y = 0,
				Width = fuseSlotIconSize,
				Height = fuseSlotIconSize,
				Corner = 0.35,
				Background = "#000000",
				BackgroundTransparency = 0.45,
				StrokeThickness = fuseStrokeUnitScale,
				StrokeTransparency = 0,
			})

			slotWidget.Name = activeFuseCanvas:Text({
				Parent = slotWidget.Frame,
				X = fuseSlotPadding + fuseDetailX,
				Y = 0,
				Width = 1,
				Height = fuseNameHeight,
				Scale = fuseNameScale,
				Wrap = false,
				Gradient = predictorUi.NameGradient,
				TextStrokeTransparency = 1,
			})

			slotWidget.Rarity = activeFuseCanvas:Text({
				Parent = slotWidget.Frame,
				X = fuseSlotPadding + fuseDetailX,
				Y = 0,
				Width = 1,
				Height = fuseNameHeight,
				Scale = fuseRarityScale,
				Wrap = false,
				Font = predictorUi.RarityFont,
				TextStrokeTransparency = 1,
				StrokeTransparency = 0.08,
				StrokeThickness = fuseStrokeScale,
			})

			slotWidget.Detail = activeFuseCanvas:Text({
				Parent = slotWidget.Frame,
				X = fuseSlotPadding + fuseDetailX,
				Y = fuseNameHeight,
				Width = math.max(1, fuseCardPixelWidth - fuseDetailX - fuseSlotPadding * 2),
				Height = 1,
				Wrap = true,
			})

			slotWidget.Status = activeFuseCanvas:Text({
				Parent = slotWidget.Frame,
				X = 0,
				Y = 0,
				Width = 1,
				Height = fuseNameHeight,
				Wrap = false,
				Align = "Right",
				Color = color3.Hint,
			})

			slotCache[fuseSlotIndex] = slotWidget
			return slotWidget
		end

		local function layoutFuseCard()
			if fuseCardPixelWidth <= 0 then
				return
			end
			flag4 = false
			local fuseAvailableWidth = math.max(1, fuseCardPixelWidth - fuseNameX)
			local fuseCardRarityWidth = measureSlotWidth(fuseCard.Rarity)

			if fuseCardRarityWidth then
				fuseRarityColumnWidth = fuseCardRarityWidth + 0.1
			else
				flag4 = true
			end

			local fuseCardNameWidth = measureSlotWidth(fuseCard.Name)

			if fuseCardNameWidth then
				fuseNameColumnWidth = math.min(fuseCardNameWidth + 0.1, math.max(1, fuseAvailableWidth - fuseRarityColumnWidth - fuseColumnGap))
			else
				flag4 = true
			end

			fuseCard.Name.Set({ X = fuseNameX, Y = 0, Width = fuseNameColumnWidth, Height = fuseNameHeight })

			fuseCard.Rarity.Set({
				X = fuseNameX + fuseNameColumnWidth + fuseColumnGap,
				Y = 0,
				Width = math.max(0.5, math.min(fuseRarityColumnWidth, fuseAvailableWidth - fuseNameColumnWidth - fuseColumnGap)),
				Height = fuseNameHeight,
			})

			fuseCard.Info.Set({ X = fuseNameX, Y = fuseNameHeight, Width = fuseAvailableWidth, Height = math.max(1, fuseIconSize - fuseNameHeight) })
			local fuseItemWidth = math.max(1, fuseCardPixelWidth - fuseDetailX - fuseSlotPadding * 2)
			local fuseRowOffset = 0

			for _, fuseLayoutEntry in ipairs(fuseLayoutEntries) do
				if fuseLayoutEntry.Kind == "text" then
					local handle = fuseLayoutEntry.Handle
					local fuseEntryHeight = measureSlotHeight(handle, fuseCardPixelWidth)

					if fuseEntryHeight then
						fuseLayoutEntry.Height = fuseEntryHeight
					else
						flag4 = true
					end

					local fuseEntryHeightPx = math.max(1, fuseLayoutEntry.Height or 1)
					handle.Set({ X = 0, Y = fuseRowOffset + (fuseLayoutEntry.Gap and 0.5 or 0), Width = fuseCardPixelWidth, Height = fuseEntryHeightPx })
					fuseRowOffset += fuseEntryHeightPx + fuseRowGap * 0.5 + (fuseLayoutEntry.Gap and 0.5 or 0)
				else
					local slot = fuseLayoutEntry.Slot
					local fuseDetailHeight = measureSlotHeight(slot.Detail, fuseItemWidth)

					if fuseDetailHeight then
						slot.DetailUnits = fuseDetailHeight
					else
						flag4 = true
					end

					local fuseDetailHeightUnits = math.clamp(slot.DetailUnits or 1, 1, 4)
					local fuseStatusWidth = measureSlotWidth(slot.Status)

					if fuseStatusWidth then
						slot.StatusUnits = fuseStatusWidth + 0.23
					else
						flag4 = true
					end

					local fuseStatusWidthUnits = math.min(fuseItemWidth * 0.42, math.max(2.73, slot.StatusUnits or 2.73))
					local fuseRemainingAfterStatus = math.max(1, fuseItemWidth - fuseStatusWidthUnits - fuseColumnGap)
					local fuseSlotRarityWidth = measureSlotWidth(slot.Rarity)

					if fuseSlotRarityWidth then
						slot.RarityUnits = fuseSlotRarityWidth + 0.1
					else
						flag4 = true
					end

					local fuseRarityWidthUnits = math.min(slot.RarityUnits or 3, fuseRemainingAfterStatus * 0.5)
					local fuseSlotNameWidth = measureSlotWidth(slot.Name)

					if fuseSlotNameWidth then
						slot.NameUnits = fuseSlotNameWidth + 0.1
					else
						flag4 = true
					end

					local min = math.min
					local max = math.max
					local nameUnits = slot.NameUnits or 4
					local max2 = math.max
					local fuseRemainingForName = fuseRemainingAfterStatus - fuseRarityWidthUnits - fuseColumnGap
					local fuseNameWidthUnits = min(max(1, nameUnits), max2(1, fuseRemainingForName))
					local fuseIconGap = fuseDetailGap * 2
					local fuseRowHeight = math.max(fuseDetailHeightUnits + fuseNameHeight, 2.3) + fuseIconGap
					local fuseRowVerticalCenter = (fuseRowHeight - fuseDetailHeightUnits - fuseNameHeight) / 2
					slot.Frame.Set({ X = 0, Y = fuseRowOffset, Width = fuseCardPixelWidth, Height = fuseRowHeight })
					slot.Icon.Set({ Y = (fuseRowHeight - fuseSlotIconSize) / 2 })
					slot.Name.Set({ X = fuseSlotPadding + fuseDetailX, Y = fuseRowVerticalCenter, Width = fuseNameWidthUnits })
					slot.Rarity.Set({ X = fuseSlotPadding + fuseDetailX + fuseNameWidthUnits + fuseColumnGap, Y = fuseRowVerticalCenter, Width = math.max(0.5, fuseRarityWidthUnits) })
					slot.Detail.Set({ X = fuseSlotPadding + fuseDetailX, Y = fuseRowVerticalCenter + fuseNameHeight, Width = fuseItemWidth, Height = fuseDetailHeightUnits })
					slot.Status.Set({ X = fuseSlotPadding + fuseDetailX + fuseItemWidth - fuseStatusWidthUnits, Y = fuseRowVerticalCenter, Width = math.max(0.5, fuseStatusWidthUnits) })
					fuseRowOffset += fuseRowHeight + fuseRowGap
				end
			end

			local fuseListContentHeight = math.max(1, fuseRowOffset)

			if math.abs(fuseListContentHeight - fuseLastContentHeight) > 0.01 then
				fuseLastContentHeight = fuseListContentHeight
				activeFuseCanvas:SetContentLines(fuseListContentHeight)
			end
		end

		local function updateFuseCard(cardAsset, fuseState)
			local flag5 = cardAsset ~= nil
			activeFuseCanvas:SetDock(flag5 and 5 or 0, { Gap = fuseRowGap })
			fuseCard.Icon.Set({ Visible = flag5 })
			fuseCard.Name.Set({ Visible = flag5 })
			fuseCard.Rarity.Set({ Visible = flag5 })
			fuseCard.Info.Set({ Visible = flag5 })
			if not flag5 then
				return
			end
			fuseCard.Icon.Set({ Visible = cardAsset.Icon ~= nil, Image = cardAsset.Icon or "", StrokeColor = cardAsset.Color })
			fuseCard.Name.Set({ Text = predictorUi.Escape(cardAsset.Name) })

			fuseCard.Rarity.Set({
				Text = string.upper(tostring(cardAsset.Rarity)),
				Color = fuseColorForRarity(cardAsset),
				Gradient = fuseGradientForRarity(cardAsset),
				GradientRotation = fuseRotationForRarity(cardAsset),
			})

			local statusText = paint2(color3.Text, string.format("Fusing %d of 3 pets", #fuseState.Items))

			if fuseState.Reward then
				statusText = bold2(paint2(color3.Ready, "Fuse finished, claim your egg"))
			elseif fuseState.Locked then
				local fuseRemainingSeconds = fuseState.Duration > 1e9 and fuseState.Duration - workspace:GetServerTimeNow() or 0
				statusText = bold2(paint2(color3.Clock, fuseRemainingSeconds > 0 and "Fusing" .. predictorUi.Separator() .. predictorUi.FormatClock(fuseRemainingSeconds) or "Fusing"))
			end

			local set = fuseCard.Info.Set
			local setArgs = {}
			local concat = table.concat
			local fuseInfoLines = {}
			local fuseIncomeText = bold2(paint2(color3.Income, predictorUi.FormatRate(predictorUi.Income(cardAsset, fuseState.Items[1].Scale, fuseState.Items[1].Mutations))))
			local loadedText = paint2(color3.Text, string.format("%d/3 loaded", #fuseState.Items))
			fuseInfoLines[1] = fuseIncomeText
			fuseInfoLines[2] = loadedText
			fuseInfoLines[3] = statusText
			setArgs.Text = concat(fuseInfoLines, "\n")
			set(setArgs)
		end

		local function refreshFuse()
			if not activeFuseCanvas then
				return
			end
			fuseResizeCountdown = 2
			table.clear(fuseLayoutEntries)
			local fuseTextLineCount = 0

			local function addFuseTextLine(fuseLineText, fuseLineGap)
				fuseTextLineCount += 1
				local fuseLineLabel = getFuseLineLabel(fuseTextLineCount)
				fuseLineLabel.Set({ Visible = true, Text = fuseLineText })
				table.insert(fuseLayoutEntries, { Kind = "text", Handle = fuseLineLabel, Gap = fuseLineGap })
			end

			local function addFuseHeader(headerText, headerColor)
				local flag5 = #fuseLayoutEntries > 0
				addFuseTextLine(string.format("<b><font color=\"%s\">%s</font></b>", headerColor, headerText), flag5)
			end

			local fuseStateValue = readFuseState()
			local fuseItemCount

			if not fuseStateValue then
				updateFuseCard(nil, nil)
				addFuseTextLine(bold2(paint2(color3.Hint, "Fuse machine data is not available yet")), false)
				fuseItemCount = 0
			elseif #fuseStateValue.Items == 0 then
				updateFuseCard(nil, nil)
				addFuseTextLine(bold2(paint2(color3.Text, "Machine is empty")), false)
				addFuseTextLine(paint2(color3.Hint, "Load 3 pets of the same species to see the result odds"), false)
				fuseItemCount = 0
			else
				local items = fuseStateValue.Items
				local eggAssetInfo = predictorUi.AssetInfo(items[1].Category)
				updateFuseCard(eggAssetInfo, fuseStateValue)
				local text = color3.Text
				addFuseHeader(string.format("FUSE MACHINE STATUS (%d/3 PETS)", #items), text)
				addFuseTextLine(paint2(color3.Hint, "Species") .. "  " .. bold2(paint2(eggAssetInfo.Hex, "[" .. string.upper(tostring(eggAssetInfo.Rarity)) .. "]")) .. " " .. bold2(paint2(color3.Text, predictorUi.Escape(eggAssetInfo.Name))), false)
				fuseItemCount = 0

				for i = 1, 3 do
					local fuseItem = items[i]
					fuseItemCount += 1
					local slotRow = getFuseSlot(fuseItemCount)
					slotRow.Frame.Set({ Visible = true })
					slotRow.Status.Set({ Text = "SLOT " .. i })

					if fuseItem then
						slotRow.Icon.Set({ Visible = eggAssetInfo.Icon ~= nil, Image = eggAssetInfo.Icon or "", StrokeColor = eggAssetInfo.Color })
						slotRow.Name.Set({ Text = predictorUi.Escape(eggAssetInfo.Name) })

						slotRow.Rarity.Set({
							Text = string.upper(tostring(eggAssetInfo.Rarity)),
							Color = fuseColorForRarity(eggAssetInfo),
							Gradient = fuseGradientForRarity(eggAssetInfo),
							GradientRotation = fuseRotationForRarity(eggAssetInfo),
						})

						local itemWeight = weightForScale(fuseItem.Category, fuseItem.Scale)
						local scaleText = bold2(paint2(color3.Scale, string.format("%.2fx", fuseItem.Scale)))

						if itemWeight then
							scaleText ..= predictorUi.Separator() .. paint2(color3.Weight, predictorUi.FormatWeight(itemWeight))
						end

						local str = scaleText .. predictorUi.Separator() .. bold2(paint2(color3.Income, predictorUi.FormatRate(predictorUi.Income(eggAssetInfo, fuseItem.Scale, fuseItem.Mutations))))
						local itemMutationText = predictorUi.MutationText(fuseItem.Mutations)

						slotRow.Detail.Set({
							Text = str .. predictorUi.Separator() .. (itemMutationText ~= "" and itemMutationText or paint2(color3.Hint, "Normal")),
						})
					else
						slotRow.Icon.Set({ Visible = false })
						slotRow.Name.Set({ Text = paint2(color3.Hint, "Empty") })
						slotRow.Rarity.Set({ Text = "", Gradient = nil })
						slotRow.Detail.Set({ Text = paint2(color3.Hint, "Add a pet to this slot") })
					end

					table.insert(fuseLayoutEntries, { Kind = "slot", Slot = slotRow })
				end

				local totalScale = 0

				for _, item in ipairs(items) do
					totalScale += item.Scale
				end

				local averageScale = totalScale / #items
				local averageWeight = weightForScale(items[1].Category, averageScale)
				local str = paint2(color3.Hint, "Average Scale") .. "  " .. bold2(paint2(color3.Scale, string.format("%.2fx", averageScale)))

				if averageWeight then
					str ..= predictorUi.Separator() .. paint2(color3.Weight, predictorUi.FormatWeight(averageWeight))
				end

				addFuseTextLine(str, false)
				local bestItemMutation = nil

				for _, item in ipairs(items) do
					local candidateMutation = bestMutation(item.Mutations)

					if candidateMutation then
						if (bestItemMutation and predictorUi.MutationMultiplier({ bestItemMutation }) or 0) < predictorUi.MutationMultiplier({ candidateMutation }) then
							bestItemMutation = candidateMutation
						end
					end
				end

				local mutationList = bestItemMutation and { bestItemMutation } or {}
				addFuseHeader("PREDICTED SIZE PROBABILITIES", color3.Income)

				if #items == 3 then
					local itemScales = { items[1].Scale, items[2].Scale, items[3].Scale }
					local weightBuckets = {}
					local totalWeight = 0

					for _, probBand in ipairs(getScaleBands()) do
						local bandWeight = probBand.weight * bandWeightBias(itemScales, probBand.min, probBand.max)
						totalWeight += bandWeight
						table.insert(weightBuckets, { Min = probBand.min, Max = probBand.max, Weight = bandWeight, Color = colorForScale(probBand.min) })
					end

					table.sort(weightBuckets, function(bucketA, bucketB)
						return bucketA.Weight > bucketB.Weight
					end)

					local bestBucket = weightBuckets[1]

					for _, weightBucket in ipairs(weightBuckets) do
						local percentChance = totalWeight > 0 and weightBucket.Weight / totalWeight * 100 or 0
						local rangeText = bold2(paint2(weightBucket.Color, string.format("%.2fx - %.2fx", weightBucket.Min, weightBucket.Max)))
						local minWeight = weightForScale(items[1].Category, weightBucket.Min)
						local maxWeight = weightForScale(items[1].Category, weightBucket.Max)

						if minWeight and maxWeight then
							local weight = color3.Weight
							local format = string.format
							local formatWeight = predictorUi.FormatWeight
							rangeText ..= predictorUi.Separator() .. paint2(weight, format("%s - %s", predictorUi.FormatWeight(minWeight), formatWeight(maxWeight)))
						end

						addFuseTextLine(rangeText .. predictorUi.Separator() .. bold2(paint2(percentChance >= 10 and color3.Income or (percentChance >= 1 and color3.Clock or color3.Hint), string.format(percentChance >= 1 and "%.1f%%" or "%.3f%%", percentChance))), false)
					end

					addFuseHeader("RESULT PREDICTION", color3.Text)
					addFuseTextLine(paint2(color3.Hint, "Predicted Mutation") .. "  " .. (bestItemMutation and predictorUi.MutationText(mutationList) or paint2(color3.Text, "Normal")), false)

					if bestBucket then
						addFuseTextLine(paint2(color3.Hint, "Estimated Value") .. "  " .. bold2(paint2(color3.Income, predictorUi.FormatRate(predictorUi.Income(eggAssetInfo, bestBucket.Min, mutationList)) .. " ~ " .. predictorUi.FormatRate(predictorUi.Income(eggAssetInfo, bestBucket.Max, mutationList)))) .. predictorUi.Separator() .. paint2(color3.Hint, "at ") .. bold2(paint2(bestBucket.Color, string.format("%.2fx - %.2fx", bestBucket.Min, bestBucket.Max))), false)
					end

					local iterFn, iterState, iterControl = ipairs(weightBuckets)
					local widestBucket = nil

					for _, sortedBucket in iterFn, iterState, iterControl do
						if not widestBucket or sortedBucket.Max > widestBucket.Max then
							widestBucket = sortedBucket
						end
					end

					if widestBucket then
						addFuseTextLine(paint2(color3.Hint, "Best Case") .. "  " .. bold2(paint2(widestBucket.Color, string.format("%.2fx - %.2fx", widestBucket.Min, widestBucket.Max))) .. "  " .. bold2(paint2(color3.Income, predictorUi.FormatRate(predictorUi.Income(eggAssetInfo, widestBucket.Max, mutationList)))), false)
					end
				else
					addFuseTextLine(paint2(color3.Hint, string.format("Load %d more of the same species to see the odds", 3 - #fuseStateValue.Items)), false)
				end
			end

			for i = fuseTextLineCount + 1, #lineCache do
				lineCache[i].Set({ Visible = false })
			end

			for i = fuseItemCount + 1, #slotCache do
				slotCache[i].Frame.Set({ Visible = false })
			end

			layoutFuseCard()
			fuseResizeCountdown = 2
		end

		if not predictorUi.Ready then
			fusePredictorSection:CreateText({
				Name = "Fuse Predictor",
				Text = "Update the Linkhive library to use the predictor canvas.",
			})
		else
			local fuseCanvas = fusePredictorSection:CreateCanvas({
				Name = "Fuse Predictor",
				Layout = "free",
				Style = {
					TextScale = 0.84,
					LineHeight = 1.1,
					MinLines = 16,
					MaxLines = 34,
					BackgroundTransparency = 0.5,
					ScrollBarColor = Color3.fromRGB(170, 174, 184),
					TextColor = Color3.fromRGB(255, 255, 255),
					TextStrokeTransparency = 0.7,
				},
				Build = function(fuseBuildCanvas)
					buildFuseCard(fuseBuildCanvas)

					if type(predictorUi.RequestEggRefresh) == "function" then
						predictorUi.RequestEggRefresh()
					end
				end,
			})

			predictorUi.RefreshFuse = refreshFuse

			predictorUi.PlaceFuse = function()
				if fuseResizeCountdown > 0 or flag4 then
					if fuseResizeCountdown > 0 then
						fuseResizeCountdown -= 1
					end

					pcall(layoutFuseCard)
				end
			end

			addCleanup(function()
				fuseCanvas:Destroy()
			end)
		end
	end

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

		local function saveData()
			local save = tbl.Save
			if type(save) ~= "table" or type(save.Get) ~= "function" then
				return nil
			end
			local ok, result = pcall(save.Get)
			return ok and type(result) == "table" and result or nil
		end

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

		local function buildTrailList()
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
		end

		local function autoBuyTrailWorker(backoffArg)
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
		end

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

		local function autoUpgradeBaseWorker()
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
		end

		autoUpgradeBaseToggle = progressionSection:CreateToggle({
			Name = "Auto Upgrade Base",
			Note = "Automatically upgrade base when money is available",
			Default = false,
		})

		progressApi.AddWorker(autoUpgradeBaseWorker)
		local autoUpgradeTreadmillToggle = nil

		local function autoUpgradeTreadmillWorker()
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
		end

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

		local function autoClaimWorker()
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
		end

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

	local serverSection = linkhiveWindow:CreateTab({ Name = "Server", SectionsExpanded = true }):CreateSection({ Name = "Server", Expanded = true })
	local TeleportService = game:GetService("TeleportService")
	local HttpService = game:GetService("HttpService")
	local GuiService2 = game:GetService("GuiService")

	do
		local function getQueueOnTeleport()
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
		end

		local function setAutoLoadEnabled(autoLoadEnabled)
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
		end

		local autoLoadToggle = nil

		local function applyAutoLoadToggle()
			if autoLoadToggle and saeApi.Toggle(autoLoadToggle, false) then
				setAutoLoadEnabled(true)
			end
		end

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

		local function markJobVisited(visitedJobId)
			teleportDeadline = 0
			currentJobId = nil

			if visitedJobId then
				visitedJobs[visitedJobId] = true
			end
		end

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

		local function fetchServerList(sortMode)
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
		end

		local function serverHop(hopMode)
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
		end

		saeApi.ServerHop = serverHop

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

		local function isTeleportBusy()
			return os.clock() < rejoinDeadline
		end

		local function setTeleportBusy(busy)
			rejoinDeadline = busy and os.clock() + rejoinCooldown or 0
		end

		local function normalizeJobId(rawJobId)
			local match = tostring(rawJobId or ""):match("^%s*(.-)%s*$")
			return match:match("%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x") or match
		end

		local function readJobId()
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
		end

		local function writeJobIdInput(jobIdToWrite)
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
		end

		local function rejoinServer(rejoinFailTitle)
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
		end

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

		local function isErrorPromptVisible()
			local robloxPromptGui = CoreGui:FindFirstChild("RobloxPromptGui")
			robloxPromptGui = robloxPromptGui and robloxPromptGui:FindFirstChild("promptOverlay")
			return robloxPromptGui ~= nil and robloxPromptGui:FindFirstChild("ErrorPrompt") ~= nil
		end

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

		local function handleDisconnectRejoin(disconnectMessage)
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
		end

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

	local miscTab = linkhiveWindow:CreateTab({ Name = "Misc", SectionsExpanded = true })
	local performanceSection = miscTab:CreateSection({ Name = "Performance", Expanded = true })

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

		local function recordPropertyChange(propertyGetter, propertySetter, propertyTarget)
			local ok, result = pcall(propertyGetter)
			if not ok then
				return
			end
			revertRecords[#revertRecords + 1] = { Setter = propertySetter, Value = result }
			pcall(propertySetter, propertyTarget)
		end

		local function setInstanceProperty(targetInstance, propertyName, propertyValue)
			local instanceProps = obj[targetInstance]

			if not instanceProps then
				instanceProps = {}
				obj[targetInstance] = instanceProps
			end

			if instanceProps[propertyName] == nil then
				local ok, result = pcall(function()
					return targetInstance[propertyName]
				end)

				if not ok then
					return
				end
				instanceProps[propertyName] = { Value = result }
			end

			pcall(function()
				targetInstance[propertyName] = propertyValue
			end)
		end

		local function stripEffects(effectInstance)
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
		end

		local function disconnectOptimizer()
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
		end

		local function applyLowQuality()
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
		end

		local function stripDescendants(stripRoot, stripGeneration)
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
		end

		local function drainPendingDescendants()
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
		end

		local function restoreProperties()
			local now = os.clock()

			for k, instancePropMap in pairs(obj) do
				if k.Parent then
					for k2, propRecord in pairs(instancePropMap) do
						pcall(function()
							k[k2] = propRecord.Value
						end)
					end
				end

				obj[k] = nil

				if optimizerYieldInterval < os.clock() - now then
					RunService.Heartbeat:Wait()
					now = os.clock()
				end
			end
		end

		local function disableOptimizer()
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
		end

		local function enableOptimizer()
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

			connection = RunService.Heartbeat:Connect(function()
				if flag5 and optimizerGeneration == generationSnapshot then
					drainPendingDescendants()
				end
			end)

			thread = task.spawn(function()
				if stripDescendants(workspace, generationSnapshot) then
					stripDescendants(Lighting, generationSnapshot)
				end
			end)
		end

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
		local Stats = game:GetService("Stats")
		local overlayBaseWidth = 132
		local overlayScaleFactor = 0.085
		local overlayRefreshInterval = 0.2
		local pingSmoothing = 8
		local overlayPositionState = linkhiveWindow:CreateState({ Name = "FPS and Ping Position", Default = {} })

		local function getOverlayPosition()
			local savedPosition = overlayPositionState:Get()
			if type(savedPosition) == "table" and type(savedPosition.XOffset) == "number" and type(savedPosition.YOffset) == "number" then
				return UDim2.new(tonumber(savedPosition.XScale) or 0, savedPosition.XOffset, tonumber(savedPosition.YScale) or 0, savedPosition.YOffset)
			end
			return UDim2.new(0, 16, 0, 16)
		end

		local function saveOverlayPosition(overlayPosition)
			overlayPositionState:Set({ XScale = overlayPosition.X.Scale, XOffset = overlayPosition.X.Offset, YScale = overlayPosition.Y.Scale, YOffset = overlayPosition.Y.Offset })
		end

		local color4 = Color3.fromRGB(30, 122, 60)
		local color5 = Color3.fromRGB(255, 214, 84)
		local color6 = Color3.fromRGB(255, 96, 96)
		local color7 = Color3.fromRGB(122, 100, 20)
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

		local function fpsColor(fpsValue)
			if fpsValue >= 100 then
				return color4
			end

			if fpsValue >= 50 then
				return color5
			end
			return color6
		end

		local function pingColor(pingValue)
			if pingValue <= 90 then
				return color4
			end

			if pingValue <= 180 then
				return color5
			end
			return color6
		end

		local function updateOverlayScale()
			if not uiScale then
				return
			end
			local currentCamera = workspace.CurrentCamera
			local viewportSize = currentCamera and currentCamera.ViewportSize or Vector2.new(1280, 720)

			if viewportSize.X < 1 then
				viewportSize = Vector2.new(1280, 720)
			end

			uiScale.Scale = math.clamp(viewportSize.X * overlayScaleFactor / overlayBaseWidth, 0.7, 1.4) * userSizeScale
		end

		local function destroyOverlay()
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
		end

		local function createTextLabel(parent, labelXOffset, labelWidth, textColor3)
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
		end

		local function createOverlay()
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
			frame.BackgroundColor3 = Color3.fromRGB(255, 246, 220)
			frame.BackgroundTransparency = 0.28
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
			uiStroke.Color = Color3.fromRGB(122, 100, 20)
			uiStroke.Thickness = 1
			uiStroke.Transparency = 0.9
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
			frame2.BackgroundColor3 = Color3.fromRGB(122, 100, 20)
			frame2.BackgroundTransparency = 0.85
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

			overlayConnections[#overlayConnections + 1] = RunService.RenderStepped:Connect(function(deltaTime)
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
					fpsLabel.TextColor3 = fpsColor(displayFps)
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
					pingLabel.TextColor3 = pingColor(displayPing)
				end
			end)
		end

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

		addCleanup(destroyOverlay)
	end

	do
		local utilitySection = miscTab:CreateSection({ Name = "Utility", Expanded = true })
		local antiAfkState = { Enabled = true, Alive = true, Silenced = {} }

		local function getIdledConnections()
			if type(getconnections) ~= "function" then
				return {}
			end
			local ok, result = pcall(getconnections, localPlayer.Idled)
			return ok and type(result) == "table" and result or {}
		end

		local function silenceIdled()
			for _, idledConnection in ipairs(getIdledConnections()) do
				if pcall(function()
					idledConnection:Disable()
				end) then
					antiAfkState.Silenced[#antiAfkState.Silenced + 1] = idledConnection
				end
			end
		end

		local function restoreIdled()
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
		end

		local obj = setmetatable({}, { __index = function()
			return function()
			end
		end })

		local patchedUpvalues = {}

		local function findAntiAfkClosures()
			local antiAfkRecords = {}
			if type(getgc) ~= "function" or type(debug) ~= "table" or type(debug.getupvalues) ~= "function" then
				return antiAfkRecords
			end
			local ok, result = pcall(getgc, false)
			if not ok or type(result) ~= "table" then
				return antiAfkRecords
			end

			for _, antiAfkFunction in ipairs(result) do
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
		end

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

			if #patchedUpvalues == 0 then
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

	local function buildAntiGuardProfile(stepCount, startAt, stepGap, startStepAt, releaseAt, busyLimit)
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
	end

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

randomName = function()
	local nameChars = {}

	for i = 1, math.random(10, 16) do
		nameChars[i] = string.char(math.random(97, 122))
	end

	return table.concat(nameChars)
end

local hui = nil

pcall(function()
	hui = gethui()
end)

hui = hui or CoreGui
local createInstance

--!mv:omit
local function createInstanceImpl(className, parent, instanceProperties)
	local instance = Instance.new(className)
	instance.Name = randomName()
	local pairs = pairs
	local propertyTable = instanceProperties or {}

	for k, propValue in pairs(propertyTable) do
		instance[k] = propValue
	end

	instance.Parent = parent
	return instance
end
createInstance = createInstanceImpl

local tweenInstance

--!mv:omit
local function tweenInstanceImpl(tweenTarget, tweenDuration, tweenGoal, easingStyle)
	local ok, result = pcall(function()
		local tweenService = TweenService
		local create = tweenService.Create
		local tweenInfo = TweenInfo.new
		local easingStyleOverride = easingStyle
		local quint

		if easingStyle then
			quint = easingStyleOverride
		else
			quint = Enum.EasingStyle.Quint
		end

		return create(tweenService, tweenTarget, tweenInfo(tweenDuration, quint, Enum.EasingDirection.Out), tweenGoal)
	end)

	if ok and result then
		result:Play()
	end
end
tweenInstance = tweenInstanceImpl

local ScreenGui

ScreenGui = createInstance("ScreenGui", nil, {
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = -100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

local Frame

Frame = createInstance("Frame", ScreenGui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 1, -120),
	Size = UDim2.fromOffset(226, 52),
	BackgroundTransparency = 1,
})

local UIScale = createInstance("UIScale", Frame, { Scale = 1 })
local Frame2 = createInstance("Frame", Frame, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = colorPalette.Card, BorderSizePixel = 0, Active = true })
createInstance("UICorner", Frame2, { CornerRadius = UDim.new(0, 14) })
local UIScale2 = createInstance("UIScale", Frame2, { Scale = 0.86 })
createInstance("UIGradient", Frame2, { Color = ColorSequence.new(colorPalette.CardTop, colorPalette.Card), Rotation = 90 })
local UIGradient, Frame3, render, setFlashRequest

do
	local UIStroke = createInstance("UIStroke", Frame2, {
		Thickness = 1.5,
		Color = colorPalette.Stroke,
		Transparency = 0.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})

	UIGradient = createInstance("UIGradient", UIStroke, { Color = ColorSequence.new(colorPalette.Stroke, colorPalette.Stroke) })

	Frame3 = createInstance("Frame", Frame2, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = Color3.fromRGB(255, 246, 220),
		BorderSizePixel = 0,
		ZIndex = 2,
	})

	createInstance("UICorner", Frame3, { CornerRadius = UDim.new(0, 11) })
	local UIStroke2 = createInstance("UIStroke", Frame3, { Thickness = 1.5, Color = colorPalette.Off, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

	local ImageLabel = createInstance("ImageLabel", Frame3, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
		BackgroundTransparency = 1,
		Image = "",
		ImageTransparency = 0.35,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 3,
	})

	createInstance("UICorner", ImageLabel, { CornerRadius = UDim.new(0, 8) })

	createInstance("ImageLabel", Frame3, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Image = "rbxassetid://95796400321273",
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 3,
	})
	local UIScale3 = createInstance("UIScale", ImageLabel, { Scale = 1 })

	createInstance("UIGradient", createInstance("TextLabel", Frame2, {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 56, 0, 7),
		Size = UDim2.new(1, -112, 0, 15),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = colorPalette.Text,
		Text = "Linkhive",
		ZIndex = 2,
	}), { Color = ColorSequence.new(Color3.fromRGB(43, 31, 0), Color3.fromRGB(92, 66, 0)) })

	local guardTitle = createInstance("TextLabel", Frame2, {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 56, 0, 22),
		Size = UDim2.new(1, -112, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = colorPalette.Text,
		Text = "Anti Guard",
		ZIndex = 2,
	})
	createInstance("UIGradient", guardTitle, { Color = ColorSequence.new(Color3.fromRGB(92, 66, 0), Color3.fromRGB(43, 31, 0)) })

	local TextButton = createInstance("TextButton", Frame2, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(42, 22),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 2,
	})

	createInstance("UICorner", TextButton, { CornerRadius = UDim.new(1, 0) })
	local UIGradient2 = createInstance("UIGradient", TextButton, { Color = ColorSequence.new(colorPalette.Off, colorPalette.Off) })

	local Frame4 = createInstance("Frame", TextButton, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.fromRGB(255, 250, 235),
		BorderSizePixel = 0,
		ZIndex = 3,
	})

	createInstance("UICorner", Frame4, { CornerRadius = UDim.new(1, 0) })

	--!mv:omit
	local function accentColor()
		return antiGuard.Enabled and colorPalette.AccentA or colorPalette.Off
	end

	render = function(renderEnabled)
		local renderDuration = renderEnabled and 0 or 0.28

		if antiGuard.Enabled then
			UIGradient2.Color = ColorSequence.new(colorPalette.AccentA, colorPalette.AccentB)
			local strokeGradient = UIGradient
			local colorSequence = ColorSequence.new
			local keypointList = {}
			local keypointStart = ColorSequenceKeypoint.new(0, colorPalette.Stroke)
			local keypointMidA = ColorSequenceKeypoint.new(0.45, colorPalette.AccentA)
			local keypointMidB = ColorSequenceKeypoint.new(0.55, colorPalette.AccentB)
			local new = ColorSequenceKeypoint.new
			local stroke = colorPalette.Stroke
			keypointList[1] = keypointStart
			keypointList[2] = keypointMidA
			keypointList[3] = keypointMidB

			do
				local values = table.pack(new(1, stroke))
				table.move(values, 1, values.n, 4, keypointList)
			end

			strokeGradient.Color = colorSequence(keypointList)
			tweenInstance(Frame4, renderDuration, { Position = UDim2.new(1, -19, 0.5, 0) }, Enum.EasingStyle.Back)
			tweenInstance(ImageLabel, renderDuration, { ImageTransparency = 0 })
			tweenInstance(UIStroke, 0.3, { Transparency = 0 })
		else
			UIGradient2.Color = ColorSequence.new(colorPalette.Off, colorPalette.Off)
			UIGradient.Color = ColorSequence.new(colorPalette.Stroke, colorPalette.Stroke)
			tweenInstance(Frame4, renderDuration, { Position = UDim2.new(0, 3, 0.5, 0) }, Enum.EasingStyle.Back)
			tweenInstance(ImageLabel, renderDuration, { ImageTransparency = 0.35 })
			tweenInstance(UIStroke, 0.3, { Transparency = 0.2 })
		end

		if carryState.FlashUntil <= os.clock() then
			tweenInstance(UIStroke2, renderDuration, { Color = accentColor() })
		end
	end

	setFlashRequest = function(flashColor, flashHold)
		carryState.FlashRequest = { Color = flashColor, Hold = flashHold }
	end

	--!mv:omit
	local function applyFlashRequest()
		local flashRequest = carryState.FlashRequest
		if not flashRequest then
			return
		end
		carryState.FlashRequest = nil
		carryState.FlashUntil = os.clock() + (flashRequest.Hold or 0)
		tweenInstance(UIStroke2, 0.2, { Color = flashRequest.Color })

		if flashRequest.Hold then
			task.delay(flashRequest.Hold, function()
				local flag5 = flag4

				if flag4 then
					local flashUntil = carryState.FlashUntil
					flag5 = os.clock() >= flashUntil
				end

				if flag5 then
					tweenInstance(UIStroke2, 0.3, { Color = accentColor() })
				end
			end)
		end
	end

	--!mv:omit
	local function setGuardHandle(handleEnabled)
		local handle = antiGuard.Handle
		if type(handle) ~= "table" then
			return
		end

		for _, handleMethodName in ipairs({ "Set", "SetValue" }) do
			local ok, result = pcall(function()
				return handle[handleMethodName]
			end)

			if ok and type(result) == "function" and pcall(result, handle, handleEnabled) then
				return
			end
		end
	end

	antiGuard.Render = render

	local TextButton2 = createInstance("TextButton", Frame2, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 10,
	})

	guardConnections[#guardConnections + 1] = TextButton2.MouseButton1Click:Connect(function()
		antiGuard.Enabled = not antiGuard.Enabled
		render(false)
		setGuardHandle(antiGuard.Enabled)
		tweenInstance(UIScale3, 0.12, { Scale = 1.15 })

		task.delay(0.12, function()
			if flag4 then
				tweenInstance(UIScale3, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
	end)

	local size = TextButton.Size

	guardConnections[#guardConnections + 1] = TextButton2.MouseEnter:Connect(function()
		tweenInstance(TextButton, 0.15, { Size = size + UDim2.fromOffset(2, 2) })
	end)

	guardConnections[#guardConnections + 1] = TextButton2.MouseLeave:Connect(function()
		tweenInstance(TextButton, 0.15, { Size = size })
	end)

	local coreGuiNameSet = {
		Hotbar = true,
		HotBar = true,
		Toolbar = true,
		ToolBar = true,
		Backpack = true,
		Inventory = true,
	}

	local coreGuiObjects = {}
	local huge = math.huge
	local huge2 = math.huge
	local rotation = 0
	local cachedBottomOffset = nil

	--!mv:omit
	local function isGuiVisible(visibilityGuiObject)
		while visibilityGuiObject do
			if visibilityGuiObject:IsA("GuiObject") and not visibilityGuiObject.Visible then
				return false
			end

			if visibilityGuiObject:IsA("LayerCollector") then
				return visibilityGuiObject.Enabled
			end
			visibilityGuiObject = visibilityGuiObject.Parent
		end

		return false
	end

	--!mv:omit
	local function getGuiInsetY()
		local ok, result = pcall(function()
			return GuiService:GetGuiInset().Y
		end)

		return ok and result or 0
	end

	--!mv:omit
	local function findTopButtonY(topButtonGuiObject)
		local minY = nil

		for _, descendant in ipairs(topButtonGuiObject:GetDescendants()) do
			if descendant:IsA("GuiButton") and descendant.Visible and descendant.AbsoluteSize.Y > 8 and descendant.AbsoluteSize.X > 8 then
				local y = descendant.AbsolutePosition.Y

				if not minY or y < minY then
					minY = y
				end
			end
		end

		return minY or topButtonGuiObject.AbsolutePosition.Y
	end

	--!mv:omit
	local function collectCoreGuiObjects()
		table.clear(coreGuiObjects)
		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			return
		end

		for _, descendant in ipairs(playerGui:GetDescendants()) do
			if descendant:IsA("GuiObject") and coreGuiNameSet[descendant.Name] then
				coreGuiObjects[#coreGuiObjects + 1] = descendant
			end
		end
	end

	--!mv:omit
	local function gatherTrackedGui()
		local guiElements = {}

		pcall(function()
			if not StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack) then
				return
			end

			for _, child in ipairs(CoreGui.RobloxGui.Backpack:GetChildren()) do
				if child:IsA("GuiObject") then
					guiElements[#guiElements + 1] = child
				end
			end
		end)

		for _, trackedGuiObject in ipairs(coreGuiObjects) do
			if trackedGuiObject.Parent then
				guiElements[#guiElements + 1] = trackedGuiObject
			end
		end

		return guiElements
	end

	--!mv:omit
	local function repositionPanel()
		local currentCamera = workspace.CurrentCamera
		if not currentCamera then
			return
		end
		local viewportSize = currentCamera.ViewportSize
		if viewportSize.X < 10 or viewportSize.Y < 10 then
			return
		end
		local flag5 = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local viewportScale = math.min(viewportSize.X / 1280, viewportSize.Y / 720)
		local scale = (flag5 and math.clamp(viewportScale * 1.05, 0.6, 0.8) * 0.97 or math.clamp(viewportScale, 0.8, 1.1)) * 1.2
		UIScale.Scale = scale
		local backgroundTransparency = flag5 and 0.3 or 0

		if Frame2.BackgroundTransparency ~= backgroundTransparency then
			Frame2.BackgroundTransparency = backgroundTransparency
			Frame3.BackgroundTransparency = backgroundTransparency
		end

		local bottomY = viewportSize.Y - 8 * scale
		local flag6 = false

		for _, measuredGuiObject in ipairs(gatherTrackedGui()) do
			local ok, result = pcall(isGuiVisible, measuredGuiObject)

			if ok and result then
				local absoluteSize = measuredGuiObject.AbsoluteSize
				local y = measuredGuiObject.AbsolutePosition.Y

				if absoluteSize.X > 20 and absoluteSize.Y > 20 and absoluteSize.Y < viewportSize.Y * 0.4 and y + absoluteSize.Y / 2 > viewportSize.Y * 0.5 then
					local ok2, result2 = pcall(findTopButtonY, measuredGuiObject)
					y = ok2 and result2 or y
					flag6 = true
					bottomY = math.min(bottomY, y + getGuiInsetY())
				end
			end
		end

		if flag6 then
			cachedBottomOffset = viewportSize.Y - bottomY
		elseif cachedBottomOffset then
			bottomY = viewportSize.Y - cachedBottomOffset
		end

		local panelY = math.max(bottomY - (flag5 and 4 or 6) * scale - panelHeight * scale / 2, panelHeight * scale / 2 + 8)
		Frame.Position = UDim2.new(0.5, 0, 0, panelY)
	end

	--!mv:omit
	local function renderAntiGuard(deltaTime)
		applyFlashRequest()
		huge += deltaTime
		huge2 += deltaTime

		if huge >= 3 then
			huge = 0
			pcall(collectCoreGuiObjects)
		end

		if huge2 >= 0.2 then
			huge2 = 0
			pcall(repositionPanel)
		end

		if antiGuard.Enabled and not LinkhiveLib.NoAnim then
			rotation = (rotation + deltaTime * (carryState.Active and 360 or 90)) % 360
			UIGradient.Rotation = rotation
		end
	end

	guardConnections[#guardConnections + 1] = RunService.RenderStepped:Connect(renderAntiGuard)
end

render(true)

antiGuard.ShowPanel = function(panelShown)
	ScreenGui.Enabled = panelShown == true
end

LinkhiveLib.ThemeHooks[#LinkhiveLib.ThemeHooks + 1] = function(mapColor, mapSeq, recolorTree)
	for _, key in ipairs({ "Card", "CardTop", "Stroke", "AccentA", "AccentB" }) do
		colorPalette[key] = mapColor(colorPalette[key])
	end
	pcall(recolorTree, ScreenGui)
	pcall(render, false)
end
LinkhiveLib.RunThemeHooksFrom("Moon")

ScreenGui.Enabled = antiGuard.PanelShown == true
ScreenGui.Parent = hui
tweenInstance(UIScale2, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
local findCarriedModel

findCarriedModel = function()
	local rootPart = saeApi.Root()
	if not rootPart then
		return nil
	end

	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") and child:FindFirstChild("Hitbox") then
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
end

local releaseDisguise

do
	local function cloneModel(modelToClone, parent)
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
	end

	local function applyDisguise(disguiseCharacter, disguiseOffset)
		local currentCamera = workspace.CurrentCamera
		if not disguiseCharacter or not currentCamera or carryState.Disguise or not saeApi.SafeCarry.Teleport then
			return
		end
		disguiseOffset = disguiseOffset or Vector3.zero
		local disguise = { Camera = currentCamera, CameraType = currentCamera.CameraType, CameraCFrame = currentCamera.CFrame, Copies = {}, Hidden = {} }
		carryState.Disguise = disguise
		task.delay(14, function()
			if carryState.Disguise == disguise then
				releaseDisguise()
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

		local function applyHiddenParts()
			for _, hiddenPart in ipairs(disguise.Hidden) do
				pcall(function()
					hiddenPart.LocalTransparencyModifier = 1
				end)
			end

			pcall(function()
				if currentCamera.CameraType ~= Enum.CameraType.Scriptable then
					currentCamera.CameraType = Enum.CameraType.Scriptable
				end

				currentCamera.CFrame = disguise.CameraCFrame
			end)
		end

		applyHiddenParts()
		disguise.BindName = randomName()

		if not pcall(function()
			RunService:BindToRenderStep(disguise.BindName, Enum.RenderPriority.Last.Value + 1, applyHiddenParts)
		end) then
			disguise.BindName = nil
			disguise.Link = RunService.RenderStepped:Connect(applyHiddenParts)
		end

		disguise.Beat = RunService.Heartbeat:Connect(applyHiddenParts)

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
	end

	LinkhiveLib.ReleaseCamera = function()
		releaseDisguise()
	end

	releaseDisguise = function()
		local disguise = carryState.Disguise
		if not disguise then
			return
		end
		carryState.Disguise = nil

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

		for _, restoreHiddenPart in ipairs(disguise.Hidden) do
			pcall(function()
				restoreHiddenPart.LocalTransparencyModifier = 0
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
	end

	local function findWorldOffset()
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
	end

	local function moveCharacter(character, movedRootPart, movePosition, moveRotation, freezeFlag)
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
	end

	local function resolveAreaId()
		local areaId = carryState.AreaId

		if type(areaId) ~= "string" or areaId == "" then
			areaId = type(saeApi.Steal) == "table" and saeApi.Steal.CarryAreaId or nil
		end

		if type(areaId) ~= "string" or areaId == "" then
			local attribute = localPlayer:GetAttribute("AreaId")
			areaId = type(attribute) == "string" and attribute or nil
		end

		return areaId
	end

	local profileMap = { lightdark = "LightDark" }

	local function areaToProfile(areaId)
		if type(areaId) ~= "string" then
			return "Default"
		end
		local lower = string.lower
		local lettersOnly = string.gsub(areaId, "[^%a]", "")
		return profileMap[lower(lettersOnly)] or "Default"
	end

	antiGuard.ProfileName = function()
		return areaToProfile(resolveAreaId())
	end

	local function getActiveProfile()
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
	end

	local function buildGuardOptions()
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
	end

	local function computeLinePoint(lineOptions, lineCurrentPosition)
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
	end

	local function resolveTargetPoint(targetOptions, targetCurrentPosition)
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
	end

	local function applyTargetOffset(offsetOptions, offsetCurrentPosition)
		return resolveTargetPoint(offsetOptions, offsetCurrentPosition) + Vector3.new(tonumber(offsetOptions.OffsetX) or 0, tonumber(offsetOptions.Height) or 0, tonumber(offsetOptions.OffsetZ) or 0)
	end

	local function clearBusy()
		carryState.Active = false
		antiGuard.Busy = false
	end

	local function randomJitter(jitterRange)
		local jitterMagnitude = math.max(tonumber(jitterRange) or 0, 0)
		if jitterMagnitude <= 0 then
			return 0
		end
		return (math.random() * 2 - 1) * jitterMagnitude
	end

	local function computeRandomizedSteps(stepOptions)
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
	end

	local function runCarry(carryStartClock)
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
					pcall(function()
						carryRootPart.AssemblyLinearVelocity = Vector3.zero
						carryRootPart.AssemblyAngularVelocity = Vector3.zero
					end)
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

		releaseDisguise()
		clearBusy()

		if isCarryValid() and carryState.Carrying then
			setFlashRequest(colorPalette.Good, 1.6)
		else
			setFlashRequest(colorPalette.Bad, 1.6)
		end
	end

	local function safeRunCarry(safeCarryStartClock)
		if not pcall(runCarry, safeCarryStartClock) then
			pcall(function()
				local character = localPlayer.Character
				character = character and character:FindFirstChildOfClass("Humanoid")

				if character then
					character.PlatformStand = false
				end
			end)

			releaseDisguise()
			clearBusy()
			setFlashRequest(colorPalette.Bad, 1.6)
		end
	end

	local hitArmCooldown = 25

	local function isHitArmed()
		if antiGuard.HitArms <= 0 then
			return false
		end

		if hitArmCooldown < os.clock() - (antiGuard.HitArmedAt or 0) then
			antiGuard.HitArms = 0
			return false
		end
		return true
	end

	local function evaluateCarry()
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
	end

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

	guardConnections[#guardConnections + 1] = RunService.Heartbeat:Connect(function(deltaTime)
		local busy = antiGuard.Busy or carryState.Active
		local flag5

		if busy then
			local busySince = antiGuard.BusySince
			flag5 = os.clock() - busySince > math.max(tonumber(buildGuardOptions().BusyLimit) or antiGuardTheme.BusyLimit, (tonumber(buildGuardOptions().ReleaseAt) or 0) + 1)
		else
			flag5 = busy
		end

		if flag5 then
			releaseDisguise()
			local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoid.PlatformStand then
				pcall(function()
					humanoid.PlatformStand = false
				end)
			end

			clearBusy()
		end

		isHitArmed()
		weldScanTimer += deltaTime
		if weldScanTimer < antiGuardTheme.WeldScanGap then
			return
		end
		weldScanTimer = 0
		local weldCarrying = findCarriedModel() ~= nil

		if weldCarrying ~= carryState.WeldCarrying then
			carryState.WeldCarrying = weldCarrying
			evaluateCarry()
		end
	end)

	addCleanup(function()
		flag4 = false

		for _, cleanupConnection in ipairs(guardConnections) do
			pcall(function()
				cleanupConnection:Disconnect()
			end)
		end

		table.clear(guardConnections)
		releaseDisguise()
		clearBusy()
		antiGuard.Render = nil
		antiGuard.ShowPanel = nil

		pcall(function()
			ScreenGui:Destroy()
		end)
	end)
end

v:Finalize({ Window = linkhiveWindow, MainTab = defaultTab, ShowMainTab = true })

task.defer(function()
	for i = 1, 3 do
		RunService.Heartbeat:Wait()
	end

	if type(saeApi.RestoreStealPanel) == "function" then
		pcall(saeApi.RestoreStealPanel)
	end
end)

