local SCRIPT_URL = "https://raw.githubusercontent.com/afkar-gg/Linkhive-scripts/refs/heads/main/StealAnEgg/LinkHive.lua"
local START_DELAY = 1

local env = getgenv()

if env.LinkhiveLoaderRan then
	print("Linkhive already executed")
	return
end
env.LinkhiveLoaderRan = true

local cloneRef = type(cloneref) == "function" and cloneref or function(inst) return inst end
local TweenService = cloneRef(game:GetService("TweenService"))

local gui = Instance.new("ScreenGui")
gui.Name = "LinkhiveLoader"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.Parent = type(gethui) == "function" and gethui() or cloneRef(game:GetService("CoreGui"))

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(280, 92)
card.BackgroundColor3 = Color3.fromHex("#FFC700")
card.BorderSizePixel = 0
card.Parent = gui
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

local stroke = Instance.new("UIStroke", card)
stroke.Color = Color3.fromHex("#5C4200")
stroke.Thickness = 1.5

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 10)
title.Size = UDim2.new(1, -32, 0, 24)
title.Font = Enum.Font.GothamBold
title.Text = "Linkhive"
title.TextSize = 17
title.TextColor3 = Color3.fromHex("#2B1F00")
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = card

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.fromOffset(16, 36)
status.Size = UDim2.new(1, -32, 0, 16)
status.Font = Enum.Font.GothamMedium
status.Text = "Starting"
status.TextSize = 11
status.TextColor3 = Color3.fromHex("#7A5F00")
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = card

local track = Instance.new("Frame")
track.Position = UDim2.new(0, 16, 1, -22)
track.Size = UDim2.new(1, -32, 0, 6)
track.BackgroundColor3 = Color3.fromHex("#F2B900")
track.BorderSizePixel = 0
track.Parent = card
Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

local bar = Instance.new("Frame")
bar.Size = UDim2.fromScale(0, 1)
bar.BackgroundColor3 = Color3.fromHex("#5C4200")
bar.BorderSizePixel = 0
bar.Parent = track
Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

local function setStep(text, fraction)
	status.Text = text
	TweenService:Create(bar, TweenInfo.new(0.25), { Size = UDim2.fromScale(fraction, 1) }):Play()
end

local function close()
	TweenService:Create(card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	task.wait(0.3)
	gui:Destroy()
end

setStep("Starting", 0.1)
task.wait(START_DELAY)

task.spawn(function()
	setStep("Downloading Linkhive", 0.35)
	local fetched, source = pcall(game.HttpGet, game, SCRIPT_URL)
	if not fetched or type(source) ~= "string" or #source == 0 then
		env.LinkhiveLoaderRan = nil
		setStep("Download failed, run again", 1)
		task.wait(3)
		return close()
	end

	setStep("Compiling", 0.6)
	task.wait()
	local chunk, compileError = loadstring(source)
	if not chunk then
		env.LinkhiveLoaderRan = nil
		setStep("Compile failed: " .. tostring(compileError), 1)
		task.wait(4)
		return close()
	end

	setStep("Loading hub", 0.85)
	task.wait()
	local ran, runError = pcall(chunk)
	if not ran then
		env.LinkhiveLoaderRan = nil
		warn("Linkhive failed: " .. tostring(runError))
		setStep("Failed to start, see console", 1)
		task.wait(4)
		return close()
	end

	setStep("Done", 1)
	task.wait(0.3)
	close()
end)
