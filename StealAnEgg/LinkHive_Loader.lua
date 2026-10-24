local env = getgenv()

if env.LinkhiveLoaderRan then
	print("Linkhive already executed")
	return
end
env.LinkhiveLoaderRan = true

local cfg = {
	Url = "https://raw.githubusercontent.com/afkar-gg/Linkhive-scripts/refs/heads/main/StealAnEgg/LinkHive.lua",
	AirflowUrl = "https://raw.githubusercontent.com/PookiePepelsss/Airflow-UI/refs/heads/main/Source.luau",
	AirflowCache = "Linkhive_Airflow_v2.luau",
	Icon = "rbxassetid://95796400321273",
	IconId = "95796400321273",
	Delay = 1,
	Hold = 30,
	Patches = {
		{ 'c%(I,%s*{Name%s*=%s*"Body"', 'c("Frame",{Name="Body",ClipsDescendants=true' },
		{ "l%.GroupTransparency%s*=%s*1", "pcall(function() l.GroupTransparency=1 end)" },
		{ "for%s+a,b%s+in%s+pairs%(f%)%s*do%s*e%[a%]%s*=%s*b%s+end", "for a,b in pairs(f) do pcall(function() e[a]=b end) end" },
		{ "for%s+b,c%s+in%s+pairs%(b%)%s*do%s*if%s+b~=\"Parent\"%s*then%s*a%[b%]%s*=%s*c%s+end%s+end", 'for b,c in pairs(b) do if b~="Parent" then pcall(function() a[b]=c end) end end' },
		{ "local%s+h%s*=%s*aa:Create%(e,%s*d,%s*f%)%s*h:Play%(%)%s*return%s+h", "local ok,h=pcall(aa.Create,aa,e,d,f) if ok and h then pcall(h.Play,h) return h end return nil" },
		{ 'local Q=c%("ImageLabel",{Position=UDim2.fromOffset%(22,27%),Size=UDim2.fromOffset%(30,28%),BackgroundTransparency=1,Image="",ImageColor3=a.Accent', 'local Q=c("ImageLabel",{Position=UDim2.fromOffset(22,27),Size=UDim2.fromOffset(30,28),BackgroundTransparency=1,Image="",ImageColor3=Color3.fromRGB(255,255,255)' },
		{ 'local n=c%("ImageLabel",{AnchorPoint=Vector2.new%(%.5,%.5%),Position=UDim2.fromScale%(%.5,%.5%),Size=UDim2.fromScale%(%.5,%.5%),Rotation=-14,BackgroundTransparency=1,ImageColor3=a.Accent', 'local n=c("ImageLabel",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(.5,.5),Rotation=-14,BackgroundTransparency=1,ImageColor3=Color3.fromRGB(255,255,255)' },
		{ "z%(d,UDim2%.fromOffset%(320,140%),UDim2%.new%(1,%-20,0,%-20%),%.85,90%)", "" },
		{ "z%(d,UDim2%.fromOffset%(240,100%),UDim2%.new%(0,10,1,10%),%.9,270%)", "" },
		{ "b%(q,{ImageTransparency=%.6},%.4%)", "b(q,{ImageTransparency=1},.4)" },
		{ "b%(l,{Size=UDim2%.fromScale%(%.85,1%)},m%*%.8,Enum%.EasingStyle%.Quart%)", "b(l,{Size=UDim2.fromScale(.1,1)},.6,Enum.EasingStyle.Quart)" },
	},
	Theme = {
		Base = "Default",
		Accent = Color3.fromHex("#5C4200"),
		AccentDark = Color3.fromHex("#FFE9A8"),
		Background = Color3.fromHex("#FFC700"),
		Surface = Color3.fromHex("#FFF6DC"),
		Surface2 = Color3.fromHex("#FFF0C4"),
		Surface3 = Color3.fromHex("#F2B900"),
		Stroke = Color3.fromHex("#C79400"),
		StrokeHover = Color3.fromHex("#5C4200"),
		Text = Color3.fromHex("#FCFCFC"),
		Muted = Color3.fromHex("#E8DCB4"),
		Glow = Color3.fromHex("#FFC700"),
		Success = Color3.fromRGB(30, 122, 60),
		Warning = Color3.fromHex("#8A5A00"),
		Error = Color3.fromRGB(179, 38, 30),
	},
}

local function fetch(url)
	local ok, body = pcall(game.HttpGet, game, url)
	return ok and type(body) == "string" and #body > 0 and body or nil
end

local function loadAirflow()
	local source
	if type(isfile) == "function" and isfile(cfg.AirflowCache) then
		source = readfile(cfg.AirflowCache)
	end
	source = source or fetch(cfg.AirflowUrl)
	if not source then
		return nil
	end
	for _, patch in ipairs(cfg.Patches) do
		source = source:gsub(patch[1], patch[2])
	end
	local ok, lib = pcall(function()
		return loadstring(source)()
	end)
	return ok and type(lib) == "table" and lib or nil
end

local function keepIconWhite(gui)
	local function watch(inst)
		if not inst:IsA("ImageLabel") then
			return
		end
		local function untint()
			if inst.Image:find(cfg.IconId, 1, true) and inst.ImageColor3 ~= Color3.new(1, 1, 1) then
				inst:SetAttribute("AirflowNoTheme", true)
				inst.ImageColor3 = Color3.new(1, 1, 1)
			end
		end
		inst:GetPropertyChangedSignal("Image"):Connect(untint)
		inst:GetPropertyChangedSignal("ImageColor3"):Connect(untint)
		untint()
	end
	for _, inst in ipairs(gui:GetDescendants()) do
		watch(inst)
	end
	gui.DescendantAdded:Connect(watch)
end

local function showLoader()
	local airflow = loadAirflow()
	if not airflow then
		return nil
	end
	local ok, window = pcall(function()
		airflow:AddTheme("Linkhive", cfg.Theme)
		return airflow:CreateWindow({
			Name = "Linkhive",
			LoadingSubtitle = "discord.gg/Linkhive",
			Icon = cfg.Icon,
			Theme = "Linkhive",
			ToggleUIKeybind = "G",
			Size = UDim2.fromOffset(640, 480),
			MinSize = Vector2.new(360, 320),
			OpenButton = false,
			Loading = {
				Enabled = true,
				Title = "Linkhive Hub",
				Text = "Starting",
				Steps = { "Preparing interface", "Loading icons", "Loading modules", "Almost there" },
				Duration = cfg.Hold,
			},
			ConfigurationSaving = { Enabled = false },
			Parent = type(gethui) == "function" and gethui() or game:GetService("CoreGui"),
		})
	end)
	if not ok or not window or not window.Gui then
		return nil
	end
	window.Gui.Name = "LinkhiveLoader"
	keepIconWhite(window.Gui)
	env.LinkhiveLoaderGui = window.Gui
	return window.Gui
end

local function closeLoader()
	local gui = env.LinkhiveLoaderGui
	env.LinkhiveLoaderGui = nil
	if gui then
		pcall(gui.Destroy, gui)
	end
end

local function fail(message)
	env.LinkhiveLoaderRan = nil
	warn("Linkhive: " .. message)
	closeLoader()
end

showLoader()
task.wait(cfg.Delay)

task.spawn(function()
	local source = fetch(cfg.Url)
	if not source then
		return fail("download failed, run again")
	end

	local chunk, err = loadstring(source)
	if not chunk then
		return fail("compile failed: " .. tostring(err))
	end

	task.wait()
	local ok
	ok, err = pcall(chunk)
	if not ok then
		return fail("failed to start: " .. tostring(err))
	end

	closeLoader()
end)
task.spawn(function()
	task.wait(5)
	env.LinkhiveLoaderRan = false
end)
