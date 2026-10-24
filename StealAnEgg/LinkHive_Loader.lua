local env = getgenv()

if env.LinkhiveLoaderRan then
	print("Linkhive already executed")
	return
end
env.LinkhiveLoaderRan = true

local cfg = {
	Url = "https://raw.githubusercontent.com/afkar-gg/Linkhive-scripts/refs/heads/main/StealAnEgg/LinkHive.lua",
	Delay = 1,
	Tween = game:GetService("TweenService"),
}

local function new(class, props, parent)
	local inst = Instance.new(class)
	for key, value in pairs(props) do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local ui = {}
ui.gui = new("ScreenGui", { Name = "LinkhiveLoader", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999 }, type(gethui) == "function" and gethui() or game:GetService("CoreGui"))
ui.card = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(280, 92),
	BackgroundColor3 = Color3.fromHex("#FFC700"),
	BorderSizePixel = 0,
}, ui.gui)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, ui.card)
new("UIStroke", { Color = Color3.fromHex("#5C4200"), Thickness = 1.5 }, ui.card)
new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(16, 10),
	Size = UDim2.new(1, -32, 0, 24),
	Font = Enum.Font.GothamBold,
	Text = "Linkhive",
	TextSize = 17,
	TextColor3 = Color3.fromHex("#2B1F00"),
	TextXAlignment = Enum.TextXAlignment.Left,
}, ui.card)
ui.status = new("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(16, 36),
	Size = UDim2.new(1, -32, 0, 16),
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = Color3.fromHex("#7A5F00"),
	TextXAlignment = Enum.TextXAlignment.Left,
}, ui.card)
ui.track = new("Frame", {
	Position = UDim2.new(0, 16, 1, -22),
	Size = UDim2.new(1, -32, 0, 6),
	BackgroundColor3 = Color3.fromHex("#F2B900"),
	BorderSizePixel = 0,
}, ui.card)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, ui.track)
ui.bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#5C4200"), BorderSizePixel = 0 }, ui.track)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, ui.bar)

function ui.step(text, fraction)
	ui.status.Text = text
	cfg.Tween:Create(ui.bar, TweenInfo.new(0.25), { Size = UDim2.fromScale(fraction, 1) }):Play()
end

function ui.close(holdSeconds)
	task.wait(holdSeconds)
	cfg.Tween:Create(ui.card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	task.wait(0.3)
	ui.gui:Destroy()
end

function ui.fail(text, holdSeconds)
	env.LinkhiveLoaderRan = nil
	ui.step(text, 1)
	ui.close(holdSeconds)
end

ui.step("Starting", 0.1)
task.wait(cfg.Delay)

task.spawn(function()
	ui.step("Downloading Linkhive", 0.35)
	local ok, source = pcall(game.HttpGet, game, cfg.Url)
	if not ok or type(source) ~= "string" or #source == 0 then
		return ui.fail("Download failed, run again", 3)
	end

	ui.step("Compiling", 0.6)
	task.wait()
	local chunk, err = loadstring(source)
	if not chunk then
		return ui.fail("Compile failed: " .. tostring(err), 4)
	end

	ui.step("Loading hub", 0.85)
	task.wait()
	ok, err = pcall(chunk)
	if not ok then
		warn("Linkhive failed: " .. tostring(err))
		return ui.fail("Failed to start, see console", 4)
	end

	ui.step("Done", 1)
	ui.close(0.3)
end)
