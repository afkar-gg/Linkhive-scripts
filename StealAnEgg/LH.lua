print("hi")
local LhEnv = getgenv and getgenv() or _G

if LhEnv.LH_SAE_Loading and (os.clock() - (LhEnv.LH_SAE_LoadStartTime or 0) < 20) then
    warn("[Linkhive] Script is already loading, skipping duplicate execution.")
    return
end
LhEnv.LH_SAE_Loading = true
LhEnv.LH_SAE_LoadStartTime = os.clock()

local entryToken = os.clock()

if LhEnv.LH_SAE_Running then
    if type(LhEnv.LH_SAE_StealCleanup) == "function" then pcall(LhEnv.LH_SAE_StealCleanup) end
    if type(LhEnv.LH_SAE_HatchCleanup) == "function" then pcall(LhEnv.LH_SAE_HatchCleanup) end
    if type(LhEnv.LH_SAE_DefenseCleanup) == "function" then pcall(LhEnv.LH_SAE_DefenseCleanup) end
    if type(LhEnv.LH_SAE_MovementCleanup) == "function" then pcall(LhEnv.LH_SAE_MovementCleanup) end
    if type(LhEnv.LH_SAE_MiscCleanup) == "function" then pcall(LhEnv.LH_SAE_MiscCleanup) end
    if type(LhEnv.LH_SAE_StatsCleanup) == "function" then pcall(LhEnv.LH_SAE_StatsCleanup) end
    if type(LhEnv.LH_SAE_WindowCleanup) == "function" then pcall(LhEnv.LH_SAE_WindowCleanup) end
end
LhEnv.LH_SAE_Running = true
LhEnv.LH_SAE_RunToken = entryToken

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local isfile = type(isfile) == "function" and isfile or function() return false end
local readfile = type(readfile) == "function" and readfile or function() return "" end
local writefile = type(writefile) == "function" and writefile or function() end
local isfolder = type(isfolder) == "function" and isfolder or function() return false end
local makefolder = type(makefolder) == "function" and makefolder or function() end
local fireproximityprompt = type(fireproximityprompt) == "function" and fireproximityprompt or function() end
local setclipboard = type(setclipboard) == "function" and setclipboard or function() end

local WINDOW_FOLDER = "StealAnEgg"
local DATA_FOLDER = "Linkhive_StealAnEgg"
local CONFIG_FOLDER = "WindUI/StealAnEgg"
local AUTOSAVE_CONFIG_NAME = "__autosave"
local AUTOSAVE_STATE_FILE = "WindUI/StealAnEgg/autosave-state.json"
local AUTOLOAD_STATE_FILE = "WindUI/StealAnEgg/autoload-state.json"
local AUTOSAVE_FLAGS_FILE = "WindUI/StealAnEgg/autosave-flags.json"
local WINDOW_PREFS_FILE = "Linkhive_StealAnEgg/WindowPrefs.json"
local WINDUI_CACHE_FILE = "LinkhiveCache/windui_source.lua"
local DEFAULT_BACKGROUND = "rbxassetid://78131090774816"
local DEFAULT_WINDOW_SIZE = UDim2.fromOffset(620, 480)
local DEFAULT_MOBILE_WINDOW_SIZE = UDim2.fromOffset(580, 350)

local function EnsureFolder(path)
    if not isfolder(path) then
        pcall(makefolder, path)
    end
end

EnsureFolder("LinkhiveCache")
EnsureFolder("WindUI")
EnsureFolder(CONFIG_FOLDER)
EnsureFolder(DATA_FOLDER)

local function ReadJson(path, default)
    if not isfile(path) then return default end
    local ok, content = pcall(readfile, path)
    if not ok or type(content) ~= "string" or #content == 0 then return default end
    local decodedOk, data = pcall(HttpService.JSONDecode, HttpService, content)
    if not decodedOk or type(data) ~= "table" then return default end
    return data
end

local function WriteJson(path, data)
    local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
    if not ok then return false end
    return pcall(writefile, path, encoded)
end

local WindUI = nil
pcall(function()
    if isfile(WINDUI_CACHE_FILE) then
        local cached = readfile(WINDUI_CACHE_FILE)
        if type(cached) == "string" and #cached > 1000 then
            WindUI = loadstring(cached)()
        end
    end
end)

if not WindUI then
    local ok, res = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua")
    end)
    if ok and type(res) == "string" and #res > 1000 then
        pcall(function() writefile(WINDUI_CACHE_FILE, res) end)
        WindUI = loadstring(res)()
    else
        local localFallback = "random/windui.lua"
        if isfile(localFallback) then
            WindUI = loadstring(readfile(localFallback))()
        end
    end
end

if not WindUI then
    warn("[Linkhive] Failed to load WindUI.")
    LhEnv.LH_SAE_Running = false
    LhEnv.LH_SAE_Loading = false
    return
end

WindUI:SetNotificationLower(true)

WindUI:AddTheme({
    Name = "Beeswarm",
    Accent = Color3.fromRGB(250, 180, 20),
    Dialog = Color3.fromRGB(28, 24, 14),
    Outline = Color3.fromRGB(90, 75, 25),
    Surface = Color3.fromRGB(38, 32, 18),
    Background = Color3.fromHex("#FFC700"),
    Text = Color3.fromHex("#ffffff"),
    Placeholder = Color3.fromRGB(120, 95, 35),
    Button = Color3.fromHex("#241C10"),
    Icon = Color3.fromHex("#3E2D0C"),

    ElementBackground = Color3.fromHex("#1C170E"),
    ElementBackgroundTransparency = 0,
    ElementTitle = Color3.fromHex("#FFFFFF"),
    ElementDesc = Color3.fromHex("#E2D4BA"),
    ElementIcon = Color3.fromRGB(250, 180, 20),

    Toggle = Color3.fromRGB(250, 180, 20),
    ToggleBar = Color3.fromHex("#FFFFFF"),

    SectionBox = Color3.fromHex("#261A07"),
    SectionBoxBackground = Color3.fromHex("#171209"),
    SectionBoxBackgroundTransparency = 0,
    SectionBoxBorder = Color3.fromHex("#523D18"),
    SectionBoxBorderTransparency = 0.5,

    TabTitle = Color3.fromHex("#261A07"),
    TabIcon = Color3.fromHex("#3E2D0C"),
    TabText = Color3.fromHex("#261A07"),

    WindowTopbarTitle = Color3.fromHex("#261A07"),
    WindowTopbarAuthor = Color3.fromHex("#523D18"),
    WindowTopbarIcon = Color3.fromHex("#261A07"),
    WindowTopbarButtonIcon = Color3.fromHex("#261A07"),

    DropdownBackground = Color3.fromHex("#171209"),
    DropdownTabBackground = Color3.fromHex("#241D12"),
})

WindUI:AddTheme({
    Name = "Beeswarm Dark",
    Accent = Color3.fromRGB(250, 180, 20),
    Dialog = Color3.fromHex("#1A140A"),
    Outline = Color3.fromHex("#523D18"),
    Surface = Color3.fromHex("#241C10"),
    Background = Color3.fromHex("#120E06"),
    Text = Color3.fromHex("#FEF3C7"),
    Placeholder = Color3.fromRGB(180, 160, 100),
    Button = Color3.fromHex("#2C2214"),
    Icon = Color3.fromRGB(250, 180, 20),

    ElementBackground = Color3.fromHex("#1C160C"),
    ElementBackgroundTransparency = 0,
    ElementTitle = Color3.fromHex("#FFFFFF"),
    ElementDesc = Color3.fromHex("#E2D4BA"),
    ElementIcon = Color3.fromRGB(250, 180, 20),

    Toggle = Color3.fromRGB(250, 180, 20),
    ToggleBar = Color3.fromHex("#FFFFFF"),

    SectionBox = Color3.fromHex("#FEF3C7"),
    SectionBoxBackground = Color3.fromHex("#171209"),
    SectionBoxBackgroundTransparency = 0,
    SectionBoxBorder = Color3.fromHex("#523D18"),
    SectionBoxBorderTransparency = 0.5,

    TabTitle = Color3.fromHex("#FEF3C7"),
    TabIcon = Color3.fromRGB(250, 180, 20),
    TabText = Color3.fromHex("#FEF3C7"),

    DropdownBackground = Color3.fromHex("#171209"),
    DropdownTabBackground = Color3.fromHex("#241D12"),
})

WindUI:AddTheme({
    Name = "Lunar Moon",
    Accent = Color3.fromHex("#FFFFFF"),
    Dialog = Color3.fromHex("#0F0F14"),
    Outline = Color3.fromHex("#404050"),
    Surface = Color3.fromHex("#1A1A22"),
    Background = Color3.fromHex("#08080C"),
    Text = Color3.fromHex("#FFFFFF"),
    Placeholder = Color3.fromHex("#888899"),
})

WindUI:AddTheme({
    Name = "Winter Frost",
    Accent = Color3.fromHex("#00BFFF"),
    Dialog = Color3.fromHex("#0B1520"),
    Outline = Color3.fromHex("#1E4A6E"),
    Surface = Color3.fromHex("#102232"),
    Background = Color3.fromHex("#070E16"),
    Text = Color3.fromHex("#E0F4FF"),
    Placeholder = Color3.fromHex("#5A94B8"),
})

WindUI:AddTheme({
    Name = "Elegant Night",
    Accent = Color3.fromHex("#9B59B6"),
    Dialog = Color3.fromHex("#140D1A"),
    Outline = Color3.fromHex("#4E2866"),
    Surface = Color3.fromHex("#1F1329"),
    Background = Color3.fromHex("#0D0812"),
    Text = Color3.fromHex("#F5E6FF"),
    Placeholder = Color3.fromHex("#8E5A9E"),
})

local windowPrefs = ReadJson(WINDOW_PREFS_FILE, {
    Theme = "Beeswarm",
    Background = DEFAULT_BACKGROUND,
    Transparency = 0.2,
})
local SelectedTheme = windowPrefs.Theme or "Beeswarm"
local SelectedBackgroundImage = windowPrefs.Background or DEFAULT_BACKGROUND
local SelectedBackgroundTransparency = tonumber(windowPrefs.Transparency) or 0.2

local function gradient(text, startColor, endColor)
    local result = ""
    local length = #text
    for i = 1, length do
        local t = (i - 1) / math.max(length - 1, 1)
        local r = math.floor(startColor.R * 255 + (endColor.R * 255 - startColor.R * 255) * t)
        local g = math.floor(startColor.G * 255 + (endColor.G * 255 - startColor.G * 255) * t)
        local b = math.floor(startColor.B * 255 + (endColor.B * 255 - startColor.B * 255) * t)
        local char = text:sub(i, i)
        result = result .. string.format('<font color="rgb(%d,%d,%d)">%s</font>', r, g, b, char)
    end
    return result
end

local notificationsEnabled = true
local function Notify(title, content, icon, duration)
    if not notificationsEnabled then return end
    WindUI:Notify({
        Title = title or "Linkhive",
        Content = content or "",
        Icon = icon or "check",
        Duration = duration or 3,
        Background = SelectedBackgroundImage,
    })
end

local isMobile = UserInputService.TouchEnabled
if LocalPlayer and LocalPlayer.OsPlatform then
    local platform = LocalPlayer.OsPlatform
    if platform == Enum.Platform.IOS or platform == Enum.Platform.Android then
        isMobile = true
    end
end

local windowTitle = gradient(
    "Linkhive - Steal An Egg",
    Color3.fromHex("#777777"),
    Color3.fromHex("#000000")
)

local Window = WindUI:CreateWindow({
    Title = windowTitle,
    Author = "discord.gg/linkhive",
    Theme = SelectedTheme,
    Size = isMobile and DEFAULT_MOBILE_WINDOW_SIZE or DEFAULT_WINDOW_SIZE,
    Folder = WINDOW_FOLDER,
    SideBarWidth = 180,
    ScrollBarEnabled = true,
    Icon = "rbxassetid://95796400321273",
    BackgroundImageTransparency = SelectedBackgroundTransparency,
    Background = SelectedBackgroundImage,
})

local UI_BUILD_DELAY = 0.08

Window:Tag({
    Title = "Keyless",
    Color = Color3.fromHex("#F59E0B"),
    Radius = 8,
})
Window:DisableTopbarButtons({"Fullscreen"})
Window:SetUIScale(0.9)
Window:SetToggleKey(Enum.KeyCode.RightShift)
Window:EditOpenButton({
    Title = "Open Linkhive",
    Icon = "rbxassetid://95796400321273",
    CornerRadius = UDim.new(0, 16),
    StrokeThickness = 2,
    Draggable = true,
    Color = ColorSequence.new(
        Color3.fromRGB(255, 215, 0),
        Color3.fromRGB(255, 140, 0)
    ),
    Enabled = true,
})

local HomeSection = Window:Section({ Title = "Home", Icon = "star", Opened = true })
task.wait(UI_BUILD_DELAY)
local DiscordTab = HomeSection:Tab({ Title = "Discord", Icon = "messages-square" })
task.wait(UI_BUILD_DELAY)
local GameStatsTab = HomeSection:Tab({ Title = "Game Stats", Icon = "bar-chart-2" })
task.wait(UI_BUILD_DELAY)
Window:Divider()
local FeaturesSection = Window:Section({ Title = "Features", Icon = "box", Opened = true, Box = true })
task.wait(UI_BUILD_DELAY)
local MainTab = FeaturesSection:Tab({ Title = "Main", Icon = "egg", Box = true })
task.wait(UI_BUILD_DELAY)
local LocalTab = FeaturesSection:Tab({ Title = "Local", Icon = "user", Box = true })
task.wait(UI_BUILD_DELAY)
local MiscTab = FeaturesSection:Tab({ Title = "Misc", Icon = "boxes" })
task.wait(UI_BUILD_DELAY)
Window:Divider()
local SettingsTab = Window:Tab({ Title = "Settings", Icon = "settings" })
task.wait(UI_BUILD_DELAY)

DiscordTab:Paragraph({
    Title = "Join the Linkhive Community",
    Desc = "Get the latest updates, give feedback, and get support for Linkhive automation tools.",
    Image = "rbxassetid://95796400321273",
    ImageSize = 32,
})

DiscordTab:Button({
    Title = "Copy Discord Invite",
    Icon = "copy",
    Callback = function()
        setclipboard("https://discord.gg/linkhive")
        Notify("Discord", "Copied invite link to clipboard!", "check", 3)
    end,
})
task.wait(UI_BUILD_DELAY)

local function formatUptime(seconds)
    seconds = math.floor(seconds or 0)
    local hours = math.floor(seconds / 3600)
    local mins = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    if hours > 0 then
        return string.format("%dh %dm %ds", hours, mins, secs)
    elseif mins > 0 then
        return string.format("%dm %ds", mins, secs)
    else
        return string.format("%ds", secs)
    end
end

local ServerInfoSection = GameStatsTab:Section({ Title = "Server & Game Info", Icon = "server", Box = true, BoxBorder = true, Opened = true })
local serverInfoParaFull = ServerInfoSection:Paragraph({
    Title = "Server Details",
    Desc = string.format("Job ID: %s\nGame Version: %s\nUptime: loading...", game.JobId, tostring(game.PlaceVersion)),
    Image = "activity",
    ImageSize = 28,
})
ServerInfoSection:Button({
    Title = "Copy Job ID",
    Icon = "copy",
    Callback = function()
        setclipboard(game.JobId)
        Notify("Server Info", "Job ID copied to clipboard!", "check", 3)
    end,
})

local statsClosed = false
task.spawn(function()
    while not statsClosed do
        task.wait(1)
        pcall(function()
            serverInfoParaFull:SetDesc(string.format("Job ID: %s\nGame Version: %s\nUptime: %s", game.JobId, tostring(game.PlaceVersion), formatUptime(Workspace.DistributedGameTime)))
        end)
    end
end)
LhEnv.LH_SAE_StatsCleanup = function()
    statsClosed = true
    LhEnv.LH_SAE_StatsCleanup = nil
end

local ConfigManager = Window.ConfigManager
Window.PendingFlags = Window.PendingFlags or {}
local autoSaveState = ReadJson(AUTOSAVE_STATE_FILE, { enabled = true })
local autoLoadState = ReadJson(AUTOLOAD_STATE_FILE, { enabled = false, name = "" })
local autoSaveEnabled = autoSaveState.enabled ~= false
local configLoading = true
local autoSaveQueued = false
local autoSaveConfig = (type(ConfigManager) == "table" or type(ConfigManager) == "userdata") and type(ConfigManager.CreateConfig) == "function" and ConfigManager:CreateConfig(AUTOSAVE_CONFIG_NAME) or nil

local function SaveAutoSaveState()
    WriteJson(AUTOSAVE_STATE_FILE, { enabled = autoSaveEnabled })
end

local function SaveAutoLoadState(enabled, name)
    autoLoadState = {
        enabled = enabled == true,
        name = enabled and tostring(name or "") or "",
    }
    WriteJson(AUTOLOAD_STATE_FILE, autoLoadState)
end

local function SaveAutoSnapshot()
    if not autoSaveEnabled or configLoading then return end
    if autoSaveConfig then
        if Window.PendingFlags then
            for k, v in pairs(Window.PendingFlags) do
                autoSaveConfig:Register(k, v)
            end
        end
        pcall(function() autoSaveConfig:Save() end)
    end
    if Window and Window.GetFlags then
        local ok, flags = pcall(function() return Window:GetFlags() end)
        if ok and type(flags) == "table" then
            local function serializable(value, depth)
                if depth > 8 then return nil end
                local valueType = typeof(value)
                if valueType == "EnumItem" then return value.Name end
                if valueType == "string" or valueType == "number" or valueType == "boolean" then return value end
                if valueType ~= "table" then return nil end
                local result = {}
                for key, item in pairs(value) do
                    local safeItem = serializable(item, depth + 1)
                    if safeItem ~= nil then result[key] = safeItem end
                end
                return result
            end
            WriteJson(AUTOSAVE_FLAGS_FILE, serializable(flags, 0))
        end
    end
end

local function QueueAutoSave()
    if not autoSaveEnabled or configLoading or autoSaveQueued then return end
    autoSaveQueued = true
    task.delay(0.5, function()
        autoSaveQueued = false
        SaveAutoSnapshot()
    end)
end

local function CopyOptions(options)
    local copied = {}
    for key, value in pairs(options or {}) do
        copied[key] = value
    end
    return copied
end

local function TrackConfigSection(section)
    if not section or section.__LHConfigTracked then return section end
    section.__LHConfigTracked = true
    for _, methodName in ipairs({ "Toggle", "Dropdown", "Slider", "Input", "Colorpicker", "Keybind" }) do
        local rawMethod = section[methodName]
        if rawMethod then
            section[methodName] = function(self, options, ...)
                local tracked = type(options) == "table" and CopyOptions(options) or options
                local callback = type(tracked) == "table" and tracked.Callback or nil
                if type(callback) == "function" then
                    tracked.Callback = function(value, ...)
                        if not configLoading then QueueAutoSave() end
                        local results = table.pack(callback(value, ...))
                        return table.unpack(results, 1, results.n)
                    end
                end
                local control = rawMethod(self, tracked, ...)
                if control and type(tracked) == "table" and tracked.Flag then
                    Window.PendingFlags = Window.PendingFlags or {}
                    Window.PendingFlags[tracked.Flag] = control
                    if autoSaveConfig then
                        autoSaveConfig:Register(tracked.Flag, control)
                    end
                end
                return control
            end
        end
    end
    return section
end

local function EnableTabConfigTracking(tab)
    if not tab or tab.__LHTabTracked then return end
    tab.__LHTabTracked = true
    local rawSection = tab.Section
    if not rawSection then return end
    tab.Section = function(self, options, ...)
        local section = rawSection(self, options, ...)
        return TrackConfigSection(section)
    end
end

EnableTabConfigTracking(MainTab)
EnableTabConfigTracking(LocalTab)
EnableTabConfigTracking(MiscTab)
EnableTabConfigTracking(SettingsTab)

-- ============================================================================
-- GAME REFERENCES & ANTI-CHEAT NEUTRALIZATION (Modern Architecture)
-- ============================================================================
local Remotes = nil
pcall(function()
    Remotes = require(ReplicatedStorage:WaitForChild("Shared", 5):WaitForChild("Remotes", 5))
end)
local EggWorldRemotes = (Remotes and Remotes.EggWorld) or {}
local NetFolder = ReplicatedStorage:FindFirstChild("Packages")
    and ReplicatedStorage.Packages:FindFirstChild("Networking")

local carryRF = EggWorldRemotes.AskFieldEggCarry
    or (NetFolder and NetFolder:FindFirstChild("RF/EggWorld/AskFieldEggCarry"))
local dropRF = EggWorldRemotes.AskFieldEggDrop
    or (NetFolder and NetFolder:FindFirstChild("RF/EggWorld/AskFieldEggDrop"))
local placeRF = EggWorldRemotes.AskPlaceEgg
    or (NetFolder and NetFolder:FindFirstChild("RF/EggWorld/AskPlaceEgg"))
local hatchRF = EggWorldRemotes.AskHatch
    or (NetFolder and NetFolder:FindFirstChild("RF/EggWorld/AskHatch"))
local completeHatchRF = EggWorldRemotes.AskFinishHatch
    or (NetFolder and NetFolder:FindFirstChild("RF/EggWorld/AskFinishHatch"))
local slowToggleRF = (Remotes and Remotes.Treadmill and Remotes.Treadmill.AskSlowToggleSet)
    or (NetFolder and NetFolder:FindFirstChild("RF/Treadmill/AskSlowToggleSet"))
    or (NetFolder and NetFolder:FindFirstChild("RF/Treadmills/RequestSetSlowToggleEnabled"))
local slowToggleGetRF = (Remotes and Remotes.Treadmill and Remotes.Treadmill.AskSlowToggle)
    or (NetFolder and NetFolder:FindFirstChild("RF/Treadmill/AskSlowToggle"))

local EggState = nil
pcall(function()
    EggState = require(ReplicatedStorage:WaitForChild("Client", 5):WaitForChild("EggState", 5))
end)

local RagdollModule = nil
local RagdollJointsModule = nil
pcall(function()
    local sharedFolder = ReplicatedStorage:WaitForChild("Shared", 5)
    local modulesFolder = sharedFolder and sharedFolder:WaitForChild("Modules", 5)
    if modulesFolder then
        RagdollModule = require(modulesFolder:WaitForChild("Ragdoll", 5))
        RagdollJointsModule = require(modulesFolder:WaitForChild("RagdollJoints", 5))
    end
end)

local PlotsFolder = Workspace:FindFirstChild("Plots")
local AreaEggSlotsFolder = Workspace:FindFirstChild("AreaEggSlotsClient")
local SmartPromptPart = Workspace:FindFirstChild("SmartPromptPart")

local ScriptRunning = true
local ActiveTween = nil
local ActiveCarriedUid = nil

local function getChar()
    return LocalPlayer.Character
end

local function getHRP()
    local char = getChar()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function cancelActiveTween()
    if ActiveTween then
        pcall(function() ActiveTween:Cancel() end)
        ActiveTween = nil
    end
end

local function hideOwnNametag()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, gui in ipairs(pg:GetChildren()) do
            if gui.Name == "Billboard_UI" or gui:IsA("BillboardGui") then
                if gui.Adornee and LocalPlayer.Character and gui.Adornee:IsDescendantOf(LocalPlayer.Character) then
                    gui.Enabled = false
                end
            end
        end
    end
end

local antiRagdollEnabled = false
local antiRagdollConnections = {}
local origRagdollMethods = {}
local antiRagdollLoop = nil

local function cleanupAntiRagdollConnections()
    for _, conn in ipairs(antiRagdollConnections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(antiRagdollConnections)
end

local function applyAntiRagdollToCharacter(char)
    if not antiRagdollEnabled or not char then return end

    cleanupAntiRagdollConnections()

    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            hum:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
        end)

        table.insert(antiRagdollConnections, hum.StateChanged:Connect(function(_, newState)
            if not antiRagdollEnabled then return end
            if newState == Enum.HumanoidStateType.Physics
                or newState == Enum.HumanoidStateType.Ragdoll
                or newState == Enum.HumanoidStateType.FallingDown then
                pcall(function()
                    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                end)
                if RagdollModule and type(RagdollModule.ClearClientRagdoll) == "function" then
                    pcall(RagdollModule.ClearClientRagdoll, char)
                end
            end
        end))

        table.insert(antiRagdollConnections, hum:GetPropertyChangedSignal("PlatformStand"):Connect(function()
            if antiRagdollEnabled and hum.PlatformStand then
                hum.PlatformStand = false
            end
        end))
    end

    local function secureMotor(motor)
        if motor:IsA("Motor6D") then
            if not motor.Enabled then
                motor.Enabled = true
            end
            table.insert(antiRagdollConnections, motor:GetPropertyChangedSignal("Enabled"):Connect(function()
                if antiRagdollEnabled and not motor.Enabled then
                    motor.Enabled = true
                end
            end))
        end
    end

    for _, desc in ipairs(char:GetDescendants()) do
        if desc:IsA("Motor6D") then
            secureMotor(desc)
        elseif desc:GetAttribute("RagdollConstraint") or desc:GetAttribute("RagdollAttachment")
            or desc.Name:find("RagdollConstraint") or desc.Name:find("RagdollAttachment") then
            pcall(function() desc:Destroy() end)
        end
    end

    table.insert(antiRagdollConnections, char.DescendantAdded:Connect(function(desc)
        if not antiRagdollEnabled then return end
        if desc:IsA("Motor6D") then
            secureMotor(desc)
        elseif desc:GetAttribute("RagdollConstraint") or desc:GetAttribute("RagdollAttachment")
            or desc.Name:find("RagdollConstraint") or desc.Name:find("RagdollAttachment") then
            task.defer(function()
                if desc and desc.Parent then
                    pcall(function() desc:Destroy() end)
                end
            end)
        end
    end))
end

local function hookRagdollModules()
    if not RagdollModule or not RagdollJointsModule then return end

    if not origRagdollMethods.Bind and type(RagdollJointsModule.Bind) == "function" then
        origRagdollMethods.Bind = RagdollJointsModule.Bind
        RagdollJointsModule.Bind = function(targetChar, ...)
            if antiRagdollEnabled and targetChar and targetChar == LocalPlayer.Character then
                return
            end
            return origRagdollMethods.Bind(targetChar, ...)
        end
    end

    if not origRagdollMethods.ApplyClientRagdoll and type(RagdollModule.ApplyClientRagdoll) == "function" then
        origRagdollMethods.ApplyClientRagdoll = RagdollModule.ApplyClientRagdoll
        RagdollModule.ApplyClientRagdoll = function(targetChar, ...)
            if antiRagdollEnabled and targetChar and targetChar == LocalPlayer.Character then
                return
            end
            return origRagdollMethods.ApplyClientRagdoll(targetChar, ...)
        end
    end

    if not origRagdollMethods.TimedRagdoll and type(RagdollModule.TimedRagdoll) == "function" then
        origRagdollMethods.TimedRagdoll = RagdollModule.TimedRagdoll
        RagdollModule.TimedRagdoll = function(targetChar, ...)
            if antiRagdollEnabled and targetChar and targetChar == LocalPlayer.Character then
                return
            end
            return origRagdollMethods.TimedRagdoll(targetChar, ...)
        end
    end

    if not origRagdollMethods.TimedRagdollAsync and type(RagdollModule.TimedRagdollAsync) == "function" then
        origRagdollMethods.TimedRagdollAsync = RagdollModule.TimedRagdollAsync
        RagdollModule.TimedRagdollAsync = function(targetChar, ...)
            if antiRagdollEnabled and targetChar and targetChar == LocalPlayer.Character then
                return
            end
            return origRagdollMethods.TimedRagdollAsync(targetChar, ...)
        end
    end

    if not origRagdollMethods.Ragdoll and type(RagdollModule.Ragdoll) == "function" then
        origRagdollMethods.Ragdoll = RagdollModule.Ragdoll
        RagdollModule.Ragdoll = function(targetChar, ...)
            if antiRagdollEnabled and targetChar and targetChar == LocalPlayer.Character then
                return
            end
            return origRagdollMethods.Ragdoll(targetChar, ...)
        end
    end

    if not origRagdollMethods.IsRagdolled and type(RagdollModule.IsRagdolled) == "function" then
        origRagdollMethods.IsRagdolled = RagdollModule.IsRagdolled
        RagdollModule.IsRagdolled = function(targetChar, ...)
            if antiRagdollEnabled and targetChar and targetChar == LocalPlayer.Character then
                return false
            end
            return origRagdollMethods.IsRagdolled(targetChar, ...)
        end
    end
end

local function unhookRagdollModules()
    if RagdollJointsModule and origRagdollMethods.Bind then
        RagdollJointsModule.Bind = origRagdollMethods.Bind
        origRagdollMethods.Bind = nil
    end
    if RagdollModule then
        if origRagdollMethods.ApplyClientRagdoll then
            RagdollModule.ApplyClientRagdoll = origRagdollMethods.ApplyClientRagdoll
            origRagdollMethods.ApplyClientRagdoll = nil
        end
        if origRagdollMethods.TimedRagdoll then
            RagdollModule.TimedRagdoll = origRagdollMethods.TimedRagdoll
            origRagdollMethods.TimedRagdoll = nil
        end
        if origRagdollMethods.TimedRagdollAsync then
            RagdollModule.TimedRagdollAsync = origRagdollMethods.TimedRagdollAsync
            origRagdollMethods.TimedRagdollAsync = nil
        end
        if origRagdollMethods.Ragdoll then
            RagdollModule.Ragdoll = origRagdollMethods.Ragdoll
            origRagdollMethods.Ragdoll = nil
        end
        if origRagdollMethods.IsRagdolled then
            RagdollModule.IsRagdolled = origRagdollMethods.IsRagdolled
            origRagdollMethods.IsRagdolled = nil
        end
    end
end

local function setAntiRagdoll(enabled)
    antiRagdollEnabled = enabled
    cleanupAntiRagdollConnections()

    if enabled then
        hookRagdollModules()
        if LocalPlayer.Character then
            applyAntiRagdollToCharacter(LocalPlayer.Character)
            if RagdollModule and type(RagdollModule.ClearClientRagdoll) == "function" then
                pcall(RagdollModule.ClearClientRagdoll, LocalPlayer.Character)
            end
        end
        if not antiRagdollLoop then
            antiRagdollLoop = RunService.Heartbeat:Connect(function()
                if not antiRagdollEnabled then return end
                local char = LocalPlayer.Character
                if char then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum then
                        local state = hum:GetState()
                        if state == Enum.HumanoidStateType.Physics
                            or state == Enum.HumanoidStateType.Ragdoll
                            or state == Enum.HumanoidStateType.FallingDown then
                            pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
                            if RagdollModule and type(RagdollModule.ClearClientRagdoll) == "function" then
                                pcall(RagdollModule.ClearClientRagdoll, char)
                            end
                        end
                    end
                end
            end)
        end
    else
        if antiRagdollLoop then
            antiRagdollLoop:Disconnect()
            antiRagdollLoop = nil
        end
        unhookRagdollModules()
    end
end

local function prepareCharacter(char)
    if not char then return end
    for _, item in ipairs(char:GetDescendants()) do
        if item:IsA("LocalScript") and (item.Name:find("PushBack") or item.Name:find("AntiCollision") or item.Name == "BillboardUIReparent") then
            pcall(function()
                item.Disabled = true
                item:Destroy()
            end)
        end
    end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hum and hrp and hum:GetAttribute("LHSpeedBypassApplied") ~= true then
        hum.Archivable = true
        local ok, clone = pcall(function() return hum:Clone() end)
        if ok and clone then
            clone:SetAttribute("LHSpeedBypassApplied", true)
            clone.Sit = false
            clone.PlatformStand = false
            clone.AutoRotate = true
            hum:Destroy()
            clone.Parent = char
            if Workspace.CurrentCamera then
                Workspace.CurrentCamera.CameraSubject = clone
            end
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            pcall(function() clone:ChangeState(Enum.HumanoidStateType.Running) end)
        end
    end
    hideOwnNametag()
    if antiRagdollEnabled then
        applyAntiRagdollToCharacter(char)
    end
end

local nametagConn = nil
local pg = LocalPlayer:FindFirstChild("PlayerGui")
if pg then
    nametagConn = pg.ChildAdded:Connect(function(child)
        if child.Name == "Billboard_UI" or child:IsA("BillboardGui") then
            task.defer(function()
                if child.Adornee and LocalPlayer.Character and child.Adornee:IsDescendantOf(LocalPlayer.Character) then
                    child.Enabled = false
                end
            end)
        end
    end)
end

if LocalPlayer.Character then
    task.spawn(prepareCharacter, LocalPlayer.Character)
end
local charConn = LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.2)
    prepareCharacter(char)
end)

LhEnv.LH_SAE_MovementCleanup = function()
    if charConn then charConn:Disconnect() end
    if nametagConn then nametagConn:Disconnect() end
    cancelActiveTween()
    LhEnv.LH_SAE_MovementCleanup = nil
end

-- Detection-safe tweening utilizing ObbyAntiTP PlatformStand grace & UGI kinematic suspension
local function smoothTweenTo(targetCFrame, speed)
    local hrp = getHRP()
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return false end
    cancelActiveTween()

    local distance = (hrp.Position - targetCFrame.Position).Magnitude
    local duration = math.clamp(distance / math.max(speed, 10), 0.05, 30)

    hum.PlatformStand = true
    hum.AutoRotate = false

    local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
    local tween = TweenService:Create(hrp, tweenInfo, { CFrame = targetCFrame })
    ActiveTween = tween

    local noclipConn = RunService.Stepped:Connect(function()
        local c = getChar()
        if not c then return end
        for _, p in ipairs(c:GetChildren()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
        if hrp and hrp.Parent then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end
    end)

    local completed = false
    local conn
    conn = tween.Completed:Connect(function()
        completed = true
        if conn then conn:Disconnect() end
    end)
    tween:Play()

    local startTime = os.clock()
    while not completed and ScriptRunning do
        if not getHRP() then
            cancelActiveTween()
            pcall(function() noclipConn:Disconnect() end)
            if hum and hum.Parent then
                hum.PlatformStand = false
                hum.AutoRotate = true
            end
            return false
        end
        if os.clock() - startTime > duration + 2 then break end
        task.wait(0.03)
    end

    pcall(function() noclipConn:Disconnect() end)
    ActiveTween = nil
    if hum and hum.Parent then
        hum.PlatformStand = false
        hum.AutoRotate = true
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
    end
    return completed
end

local function getLocalPlot()
    if not PlotsFolder then
        PlotsFolder = Workspace:FindFirstChild("Plots")
    end
    if not PlotsFolder then return nil end

    local myName = LocalPlayer.Name
    local myDisplay = LocalPlayer.DisplayName

    for _, plot in ipairs(PlotsFolder:GetChildren()) do
        local sign = plot:FindFirstChild("PlotSign")
        if sign then
            local yourBase = sign:FindFirstChild("YourBase")
            if yourBase and yourBase:IsA("BillboardGui") and yourBase.Enabled then
                return plot
            end
            local pps = sign:FindFirstChild("PlayerPlotSign")
            local pName = pps and pps:FindFirstChild("Frame") and pps.Frame:FindFirstChild("PlayerName")
            if pName and (pName.Text == myName or pName.Text == myDisplay or (myDisplay ~= "" and pName.Text:find(myDisplay, 1, true)) or (myName ~= "" and pName.Text:find(myName, 1, true))) then
                return plot
            end
        end
    end
    return PlotsFolder:FindFirstChild("1") or PlotsFolder:GetChildren()[1]
end

local function parseCFrame(val)
    if typeof(val) == "CFrame" then return val end
    if typeof(val) == "Vector3" then return CFrame.new(val) end
    if type(val) == "string" then
        local parts = {}
        for num in string.gmatch(val, "[%-%d%.]+") do
            table.insert(parts, tonumber(num))
        end
        if #parts >= 12 then
            return CFrame.new(table.unpack(parts))
        elseif #parts >= 3 then
            return CFrame.new(parts[1], parts[2], parts[3])
        end
    end
    return nil
end

local function extractFirstAreaSlotKey(record)
    local uid = tostring(record and record.Uid or "")
    if not uid:match("^FirstAreaEgg_") then return nil end
    return uid:match("([^:]+:Slot_%d+)$")
        or (tostring(record.AreaId or "Forest") .. ":" .. tostring(record.NestId or "Slot_001"))
end

local eggRarities = {
    "All Rarities",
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

local eggRarityRank = {
    Common = 1,
    Uncommon = 2,
    Rare = 3,
    Epic = 4,
    Legendary = 5,
    Mythic = 6,
    Cosmic = 7,
    Secret = 8,
    Eternal = 9,
    Divine = 10,
}
for r, rank in pairs(eggRarityRank) do
    eggRarityRank[string.lower(r)] = rank
end

local eggTypes = { "All Eggs" }
local eggRarityMap = {}
local eggDisplayNameMap = {}
local categoryByEggName = {}

local function loadEggDatabase()
    local ok, Assets = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Data", 5):WaitForChild("Assets", 5))
    end)
    if ok and Assets and type(Assets.Directory) == "table" then
        local sortedList = {}
        local seen = {}
        for category, data in pairs(Assets.Directory) do
            local rName = data.Rarity and (data.Rarity.DisplayName or data.Rarity._id) or "Common"
            local rNum = data.Rarity and data.Rarity.RarityNumber or (eggRarityRank[rName] or 1)
            eggRarityMap[category] = rName

            local eggName = (data.Egg and data.Egg.DisplayName)
                or (data.DisplayName and (data.DisplayName .. " Egg"))
                or (category .. " Egg")
            eggDisplayNameMap[category] = eggName
            categoryByEggName[eggName] = category
            categoryByEggName[category] = category

            if not seen[eggName] then
                seen[eggName] = true
                table.insert(sortedList, { name = eggName, rank = rNum })
            end
        end
        table.sort(sortedList, function(a, b)
            if a.rank ~= b.rank then return a.rank < b.rank end
            return a.name < b.name
        end)
        for _, item in ipairs(sortedList) do
            table.insert(eggTypes, item.name)
        end
    end
end
loadEggDatabase()

local function getEggDisplayName(category)
    return eggDisplayNameMap[category] or (category .. " Egg")
end

local function getEggRarity(category)
    return eggRarityMap[category] or "Common"
end

local function getEggRarityRank(category)
    local r = getEggRarity(category)
    return eggRarityRank[r] or 1
end

local function getGateway()
    local world = Workspace:FindFirstChild("World")
    local areas = world and world:FindFirstChild("Areas")
    local sep = areas and areas:FindFirstChild("SeparationLine")
    local x = sep and sep.Position.X or 553
    local z = sep and sep.Position.Z or -364.5
    return x, z
end

local function getNearbyGuard(myPos, maxDist)
    local guards = Workspace:FindFirstChild("_Guards")
    if not guards then return nil, math.huge end
    local closestGuard, closestDist = nil, maxDist or 22
    for _, g in ipairs(guards:GetChildren()) do
        local hrp = g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart")
        if hrp then
            local dist = (hrp.Position - myPos).Magnitude
            if dist < closestDist then
                closestDist = dist
                closestGuard = g
            end
        end
    end
    return closestGuard, closestDist
end

local function matchesEggFilter(egg, filterState)
    if not filterState then return true end
    if filterState.TargetEggRarities and next(filterState.TargetEggRarities) ~= nil and not filterState.TargetEggRarities["All Rarities"] then
        if not filterState.TargetEggRarities[egg.Rarity] then
            return false
        end
    end
    if filterState.TargetEggTypes and next(filterState.TargetEggTypes) ~= nil and not filterState.TargetEggTypes["All Eggs"] then
        local match = filterState.TargetEggTypes[egg.DisplayName]
            or filterState.TargetEggTypes[egg.Category]
            or filterState.TargetEggTypes[egg.Name]
        if not match then
            return false
        end
    end
    if filterState.WeightCondition and filterState.WeightCondition ~= "Any Weight" then
        local w = egg.Scale or 1.0
        local tw = tonumber(filterState.TargetWeight) or 1.0
        if filterState.WeightCondition == "At least (>=)" then
            if w < tw - 0.01 then return false end
        elseif filterState.WeightCondition == "At most (<=)" then
            if w > tw + 0.01 then return false end
        end
    end
    return true
end

local function getGroundEggs(filterState)
    local list = {}
    local hrp = getHRP()
    local origin = hrp and hrp.Position or Vector3.zero
    local slotsFolder = Workspace:FindFirstChild("AreaEggSlotsClient")

    local records = nil
    if EggState and EggState.ReadFieldEggs then
        local ok, data = pcall(EggState.ReadFieldEggs)
        if ok and type(data) == "table" then
            records = type(data.Records) == "table" and data.Records or data
        end
    end

    if records and next(records) ~= nil then
        for _, record in pairs(records) do
            if type(record) == "table" and (record.State == "Slot" or record.State == "Dropped") and type(record.Uid) == "string" then
                local cf = parseCFrame(record.BottomCFrame) or parseCFrame(record.BoundsCFrame)
                local pos = cf and cf.Position
                local model = slotsFolder and slotsFolder:FindFirstChild(record.Uid)
                if not pos and model then
                    local hb = model:FindFirstChild("Hitbox") or model:FindFirstChildWhichIsA("BasePart")
                    pos = hb and hb.Position or (model.GetPivot and model:GetPivot().Position)
                end
                if pos then
                    local dist = (pos - origin).Magnitude
                    local category = record.AssetCategory or "Unknown"
                    local displayName = getEggDisplayName(category)
                    local rarity = getEggRarity(category)
                    local rank = getEggRarityRank(category)
                    local scale = tonumber(record.AssetScale) or 1.0
                    local slotKey = extractFirstAreaSlotKey(record)

                    local entry = {
                        Uid = record.Uid,
                        Position = pos,
                        CFrame = cf or CFrame.new(pos),
                        Distance = dist,
                        Model = model,
                        Category = category,
                        DisplayName = displayName,
                        Rarity = rarity,
                        RarityRank = rank,
                        Scale = scale,
                        SlotKey = slotKey,
                        Name = string.format("%s [%s]", displayName, rarity),
                    }
                    if matchesEggFilter(entry, filterState) then
                        table.insert(list, entry)
                    end
                end
            end
        end
    elseif slotsFolder then
        for _, model in ipairs(slotsFolder:GetChildren()) do
            if model:IsA("Model") then
                local hb = model:FindFirstChild("Hitbox") or model:FindFirstChildWhichIsA("BasePart")
                if hb then
                    local dist = (hb.Position - origin).Magnitude
                    local category = model.Name
                    local displayName = getEggDisplayName(category)
                    local rarity = getEggRarity(category)
                    local rank = getEggRarityRank(category)
                    local entry = {
                        Uid = model.Name,
                        Position = hb.Position,
                        CFrame = hb.CFrame,
                        Distance = dist,
                        Model = model,
                        Category = category,
                        DisplayName = displayName,
                        Rarity = rarity,
                        RarityRank = rank,
                        Scale = 1.0,
                        SlotKey = nil,
                        Name = string.format("%s [%s]", displayName, rarity),
                    }
                    if matchesEggFilter(entry, filterState) then
                        table.insert(list, entry)
                    end
                end
            end
        end
    end

    local sortOrder = filterState and filterState.SortOrder or "Rarest First"
    table.sort(list, function(a, b)
        if sortOrder == "Closest Distance" then
            return a.Distance < b.Distance
        end
        if a.RarityRank ~= b.RarityRank then
            return a.RarityRank > b.RarityRank
        end
        return a.Distance < b.Distance
    end)
    return list
end

local function isCarryingEgg()
    local char = getChar()
    if char then
        for _, item in ipairs(char:GetChildren()) do
            if item:IsA("Tool") and (item.Name:lower():find("egg") or item.Name:lower():find("parasite") or item:GetAttribute("Uid") or item:GetAttribute("EggUid")) then
                return true, item
            end
        end
    end
    return false, nil
end

local function routeTo(targetPos, speed, checkGuard, eggUid, slotKey)
    local hrp = getHRP()
    if not hrp then return false end
    local gx, gz = getGateway()
    local myPos = hrp.Position
    local points = {}

    local inSafeZone = myPos.X < (gx - 5)
    local targetInSafeZone = targetPos.X < (gx - 5)

    if inSafeZone and not targetInSafeZone then
        local safeY = math.max(myPos.Y, 68)
        table.insert(points, Vector3.new(525, safeY, gz))
        table.insert(points, Vector3.new(gx + 4, safeY, gz))
        table.insert(points, Vector3.new(targetPos.X, safeY, gz))
        table.insert(points, targetPos)
    elseif not inSafeZone and targetInSafeZone then
        local arenaY = math.max(myPos.Y, targetPos.Y, 68)
        table.insert(points, Vector3.new(myPos.X, arenaY, gz))
        table.insert(points, Vector3.new(gx + 4, arenaY, gz))
        table.insert(points, Vector3.new(525, arenaY, gz))
        table.insert(points, targetPos)
    else
        table.insert(points, targetPos)
    end

    for _, pt in ipairs(points) do
        local ok = smoothTweenTo(CFrame.new(pt), speed)
        if not ok and not ScriptRunning then return false end

        if checkGuard and dropRF and carryRF and eggUid then
            local currentHRP = getHRP()
            if currentHRP then
                local guard = getNearbyGuard(currentHRP.Position, 22)
                if guard then
                    pcall(function() dropRF:InvokeServer({ Reason = "PlayerRequest" }) end)
                    task.wait(0.05)
                    local fwd = Vector3.new(currentHRP.Position.X - 8, currentHRP.Position.Y, currentHRP.Position.Z)
                    smoothTweenTo(CFrame.new(fwd), speed)
                    task.wait(0.05)
                    pcall(function() carryRF:InvokeServer({ Uid = eggUid, FirstAreaSlotKey = slotKey }) end)
                    local char = getChar()
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end) end
                end
            end
        end
    end
    return true
end

local function releaseAllMovementKeys()
    local vim = game:GetService("VirtualInputManager")
    if vim then
        pcall(function()
            vim:SendKeyEvent(false, Enum.KeyCode.W, false, game)
            vim:SendKeyEvent(false, Enum.KeyCode.A, false, game)
            vim:SendKeyEvent(false, Enum.KeyCode.S, false, game)
            vim:SendKeyEvent(false, Enum.KeyCode.D, false, game)
            vim:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
        end)
    end
    if type(keyrelease) == "function" then
        pcall(function()
            keyrelease(0x57)
            keyrelease(0x41)
            keyrelease(0x53)
            keyrelease(0x44)
            keyrelease(0x20)
        end)
    end
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function() hum:Move(Vector3.zero, false) end)
    end
end

local function unthrottleGameSpeed(desiredSpeed)
    if slowToggleRF then
        pcall(function() slowToggleRF:InvokeServer(false) end)
    end
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and desiredSpeed then
        pcall(function() hum.WalkSpeed = desiredSpeed end)
    end
end

local function findEggProximityPrompt(egg)
    if not egg then return nil end
    local eggPos = egg.Position
    local bestPrompt, bestDist = nil, 16
    for _, prompt in ipairs(Workspace:GetDescendants()) do
        if prompt:IsA("ProximityPrompt") and (prompt.Name == "CarryAreaEgg" or (prompt.ActionText and prompt.ActionText:lower():find("steal"))) then
            local anchor = prompt.Parent
            if anchor and anchor:IsA("BasePart") then
                local dist = (anchor.Position - eggPos).Magnitude
                if dist < bestDist then
                    bestDist = dist
                    bestPrompt = prompt
                end
            end
        end
    end
    return bestPrompt
end

local function fireEggProximityPrompt(egg)
    if not egg then return false end
    local prompt = findEggProximityPrompt(egg)
    if prompt then
        prompt.Enabled = true
        if type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt, 0)
        end
    end
    if carryRF then
        pcall(function()
            carryRF:InvokeServer({ Uid = egg.Uid, FirstAreaSlotKey = egg.SlotKey })
        end)
    end
    if not isCarryingEgg() and EggState and EggState.CarryFieldEgg then
        pcall(EggState.CarryFieldEgg, egg.Uid, egg.SlotKey)
    end
    return isCarryingEgg()
end

local function walkToPointLegit(targetPos, timeout, stopDistance)
    stopDistance = stopDistance or 4
    timeout = timeout or 8
    local startTime = os.clock()
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = getHRP()
    if not hum or not hrp then return false end

    local vim = game:GetService("VirtualInputManager")
    local cam = Workspace.CurrentCamera
    local lastPos = hrp.Position
    local stuckTicks = 0
    local lastJump = 0

    if vim then
        pcall(function() vim:SendKeyEvent(true, Enum.KeyCode.W, false, game) end)
    elseif type(keypress) == "function" then
        pcall(keypress, 0x57)
    end

    while ScriptRunning and (os.clock() - startTime < timeout) do
        local curHRP = getHRP()
        if not curHRP then break end

        local curPos = curHRP.Position
        local diff = targetPos - curPos
        local flatDist = Vector3.new(diff.X, 0, diff.Z).Magnitude

        if flatDist <= stopDistance then
            break
        end

        if cam then
            local camPos = cam.CFrame.Position
            local lookTarget = Vector3.new(targetPos.X, camPos.Y, targetPos.Z)
            if (lookTarget - camPos).Magnitude > 0.05 then
                cam.CFrame = CFrame.lookAt(camPos, lookTarget)
            end
        end

        hum:MoveTo(targetPos)

        if (curPos - lastPos).Magnitude < 0.25 then
            stuckTicks = stuckTicks + 1
            if stuckTicks > 8 and (os.clock() - lastJump > 1.0) then
                lastJump = os.clock()
                if vim then
                    pcall(function()
                        vim:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                        task.wait(0.04)
                        vim:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                    end)
                elseif type(keypress) == "function" then
                    pcall(keypress, 0x20)
                    task.wait(0.04)
                    pcall(keyrelease, 0x20)
                end
                stuckTicks = 0
            end
        else
            stuckTicks = 0
        end
        lastPos = curPos

        RunService.Heartbeat:Wait()
    end

    releaseAllMovementKeys()
    local finalHRP = getHRP()
    return finalHRP and (Vector3.new(targetPos.X - finalHRP.Position.X, 0, targetPos.Z - finalHRP.Position.Z).Magnitude <= (stopDistance + 3))
end

local function routeToLegit(targetPos, checkGuard, eggUid, slotKey)
    local hrp = getHRP()
    if not hrp then return false end
    local gx, gz = getGateway()
    local myPos = hrp.Position
    local points = {}

    local inSafeZone = myPos.X < (gx - 5)
    local targetInSafeZone = targetPos.X < (gx - 5)

    if inSafeZone and not targetInSafeZone then
        local safeY = math.max(myPos.Y, 68)
        table.insert(points, Vector3.new(525, safeY, gz))
        table.insert(points, Vector3.new(gx + 6, safeY, gz))
        table.insert(points, Vector3.new(targetPos.X, safeY, gz))
        table.insert(points, targetPos)
    elseif not inSafeZone and targetInSafeZone then
        local arenaY = math.max(myPos.Y, targetPos.Y, 68)
        table.insert(points, Vector3.new(myPos.X, arenaY, gz))
        table.insert(points, Vector3.new(gx + 6, arenaY, gz))
        table.insert(points, Vector3.new(525, arenaY, gz))
        table.insert(points, targetPos)
    else
        table.insert(points, targetPos)
    end

    for idx, pt in ipairs(points) do
        if not ScriptRunning then break end
        local isLast = (idx == #points)
        local stopDist = isLast and 3.5 or 5
        walkToPointLegit(pt, 12, stopDist)

        if checkGuard and dropRF and carryRF and eggUid then
            local currentHRP = getHRP()
            if currentHRP then
                local guard = getNearbyGuard(currentHRP.Position, 22)
                if guard then
                    pcall(function() dropRF:InvokeServer({ Reason = "PlayerRequest" }) end)
                    task.wait(0.05)
                    local fwd = Vector3.new(currentHRP.Position.X - 8, currentHRP.Position.Y, currentHRP.Position.Z)
                    walkToPointLegit(fwd, 1.5, 2)
                    task.wait(0.05)
                    fireEggProximityPrompt({ Uid = eggUid, SlotKey = slotKey, Position = currentHRP.Position })
                    local char = getChar()
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end) end
                end
            end
        end
    end
    releaseAllMovementKeys()
    return true
end

do
    local ActiveCarriedSlotKey = nil
    local stealState = {
        Enabled = false,
        LegitSpeed = 250,
        TweenSpeed = 120,
        LoopDelay = 0.5,
        MovementMode = "Legit",
        TargetEggRarities = { ["All Rarities"] = true },
        TargetEggTypes = { ["All Eggs"] = true },
        SortOrder = "Rarest First",
        WeightCondition = "Any Weight",
        TargetWeight = 1.0,
        GuardAvoidance = true,
        AutoPlace = false,
        AutoHatch = false,
        EggsStolen = 0,
        EgsHatched = 0,
    }

    local stealSection = MainTab:Section({ Title = "Auto Steal Eggs", Icon = "egg", Box = true, BoxBorder = true, Opened = true })

    local stealStatusPara = stealSection:Paragraph({
        Title = "Status",
        Desc = "Idle — toggle to begin stealing eggs.",
        Image = "egg",
        ImageSize = 28,
    })

    local function setStatus(text)
        pcall(function() stealStatusPara:SetDesc(text) end)
    end

    stealSection:Toggle({
        Title = "Auto Steal Eggs",
        Desc = "Finds matching eggs, picks them up, and places them on your plot.",
        Flag = "Steal_AutoSteal",
        Value = false,
        Callback = function(val)
            stealState.Enabled = val
            if val then
                if stealState.MovementMode == "Legit" then
                    unthrottleGameSpeed(stealState.LegitSpeed)
                end
                setStatus("Running — scanning for eggs...")
            else
                setStatus("Stopped.")
                cancelActiveTween()
                releaseAllMovementKeys()
            end
        end,
    })

    stealSection:Dropdown({
        Title = "Target Egg Rarity",
        Flag = "Steal_TargetEggRarity",
        Values = eggRarities,
        Value = { "All Rarities" },
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            if next(map) == nil then map["All Rarities"] = true end
            stealState.TargetEggRarities = map
        end,
    })

    stealSection:Dropdown({
        Title = "Target Egg Type",
        Flag = "Steal_TargetEggType",
        Values = eggTypes,
        Value = { "All Eggs" },
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            if next(map) == nil then map["All Eggs"] = true end
            stealState.TargetEggTypes = map
        end,
    })

    stealSection:Dropdown({
        Title = "Egg Weight Condition",
        Flag = "Steal_WeightCondition",
        Values = { "Any Weight", "At least (>=)", "At most (<=)" },
        Value = "Any Weight",
        Callback = function(val)
            stealState.WeightCondition = val
        end,
    })

    stealSection:Slider({
        Title = "Target Egg Weight",
        Flag = "Steal_TargetWeight",
        Step = 0.05,
        Value = { Min = 0.5, Max = 6.0, Default = 1.0 },
        Callback = function(val)
            stealState.TargetWeight = tonumber(val) or 1.0
        end,
    })

    stealSection:Dropdown({
        Title = "Priority Mode",
        Flag = "Steal_PriorityMode",
        Values = { "Rarest First", "Closest Distance" },
        Value = "Rarest First",
        Callback = function(val)
            stealState.SortOrder = val
        end,
    })

    stealSection:Dropdown({
        Title = "Movement Method",
        Flag = "Steal_MovementMethod",
        Values = { "Legit", "Tween", "Instant Teleport" },
        Value = "Legit",
        Callback = function(val)
            stealState.MovementMode = val
            if stealState.Enabled and val == "Legit" then
                unthrottleGameSpeed(stealState.LegitSpeed)
            end
        end,
    })

    stealSection:Slider({
        Title = "Legit Walk Speed (studs/sec)",
        Value = { Min = 30, Max = 500, Default = 250 },
        Step = 5,
        Flag = "Steal_LegitSpeed",
        Callback = function(val)
            stealState.LegitSpeed = val
            if stealState.Enabled and stealState.MovementMode == "Legit" then
                unthrottleGameSpeed(val)
            end
        end,
    })

    stealSection:Toggle({
        Title = "Guard Avoidance (Drop & Regrab)",
        Desc = "Drops and re-grabs egg when a Guard/Mother approaches within range.",
        Flag = "Steal_GuardAvoidance",
        Value = true,
        Callback = function(val)
            stealState.GuardAvoidance = val
        end,
    })

    stealSection:Slider({
        Title = "Tween Speed (studs/sec)",
        Value = { Min = 20, Max = 400, Default = 120 },
        Step = 5,
        Flag = "Steal_TweenSpeed",
        Callback = function(val)
            stealState.TweenSpeed = val
        end,
    })

    stealSection:Slider({
        Title = "Loop Delay (sec)",
        Value = { Min = 0.1, Max = 3.0, Default = 0.5 },
        Step = 0.1,
        Flag = "Steal_LoopDelay",
        Callback = function(val)
            stealState.LoopDelay = val
        end,
    })

    stealSection:Button({
        Title = "Steal Once Now",
        Icon = "zap",
        Callback = function()
            task.spawn(function()
                local eggs = getGroundEggs(stealState)
                if #eggs == 0 then
                    Notify("Steal An Egg", "No matching ground eggs found.", "info", 3)
                    return
                end
                local egg = eggs[1]
                local targetPos = egg.Position + Vector3.new(0, 1.5, 0)
                if stealState.MovementMode == "Legit" then
                    unthrottleGameSpeed(stealState.LegitSpeed)
                    routeToLegit(targetPos, false)
                    task.wait(0.05)
                    fireEggProximityPrompt(egg)
                    local t0 = os.clock()
                    while not isCarryingEgg() and (os.clock() - t0 < 1.2) do
                        fireEggProximityPrompt(egg)
                        task.wait(0.15)
                    end
                elseif stealState.MovementMode == "Instant Teleport" then
                    local hrp = getHRP()
                    if hrp then hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 1, 0)) end
                    task.wait(0.08)
                    fireEggProximityPrompt(egg)
                else
                    routeTo(targetPos + Vector3.new(0, 1, 0), stealState.TweenSpeed, false)
                    task.wait(0.08)
                    fireEggProximityPrompt(egg)
                end
                ActiveCarriedUid = egg.Uid
                ActiveCarriedSlotKey = egg.SlotKey
                Notify("Steal An Egg", "Pickup fired for: " .. tostring(egg.Name), "check", 2)
            end)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local placeSection = MainTab:Section({ Title = "Auto Place Egg", Icon = "map-pin", Box = true, BoxBorder = true, Opened = true })

    local placeStatusPara = placeSection:Paragraph({
        Title = "Status",
        Desc = "Idle.",
        Image = "map-pin",
        ImageSize = 24,
    })

    placeSection:Toggle({
        Title = "Auto Place Egg on Plot",
        Desc = "After picking up an egg, invokes RequestPlaceEgg on your plot.",
        Flag = "Steal_AutoPlace",
        Value = false,
        Callback = function(val)
            stealState.AutoPlace = val
        end,
    })

    placeSection:Button({
        Title = "Place Egg Now",
        Icon = "map-pin",
        Callback = function()
            task.spawn(function()
                local carried, tool = isCarryingEgg()
                if not carried then
                    Notify("Place Egg", "Not carrying an egg.", "triangle-alert", 3)
                    return
                end
                local plot = getLocalPlot()
                if not plot then
                    Notify("Place Egg", "Could not find your plot.", "triangle-alert", 3)
                    return
                end
                local uid = ActiveCarriedUid or (tool and (tool:GetAttribute("Uid") or tool:GetAttribute("EggUid") or tool.Name))
                if placeRF then
                    local ok = pcall(function()
                        placeRF:InvokeServer({ Uid = uid or "", LocalCFrame = CFrame.new(0, 1, 0) })
                    end)
                    Notify("Place Egg", ok and "Placed egg on plot!" or "Place request failed.", ok and "check" or "x", 3)
                end
            end)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local hatchSection = MainTab:Section({ Title = "Auto Hatch", Icon = "sparkles", Box = true, BoxBorder = true, Opened = true })

    local hatchStatusPara = hatchSection:Paragraph({
        Title = "Status",
        Desc = "Idle.",
        Image = "sparkles",
        ImageSize = 24,
    })

    hatchSection:Toggle({
        Title = "Auto Hatch Eggs",
        Desc = "Continuously invokes AskHatch and AskFinishHatch on ready plot eggs.",
        Flag = "Steal_AutoHatch",
        Value = false,
        Callback = function(val)
            stealState.AutoHatch = val
            if val then
                pcall(function() hatchStatusPara:SetDesc("Running — hatching when ready.") end)
            else
                pcall(function() hatchStatusPara:SetDesc("Stopped.") end)
            end
        end,
    })

    hatchSection:Button({
        Title = "Hatch Now",
        Icon = "sparkles",
        Callback = function()
            task.spawn(function()
                if not hatchRF or not completeHatchRF then
                    Notify("Hatch", "Hatch remotes unavailable.", "triangle-alert", 3)
                    return
                end
                local hatchedAny = false
                if EggState and EggState.ReadOwnedEggs then
                    local ok, owned = pcall(EggState.ReadOwnedEggs)
                    if ok and type(owned) == "table" then
                        local rows = type(owned.Records) == "table" and owned.Records or owned
                        for uid, _ in pairs(rows) do
                            pcall(function()
                                hatchRF:InvokeServer(tostring(uid))
                                task.wait(0.1)
                                completeHatchRF:InvokeServer(tostring(uid))
                                hatchedAny = true
                            end)
                        end
                    end
                end
                Notify("Hatch", hatchedAny and "Hatch cycle fired!" or "No owned eggs ready.", hatchedAny and "check" or "info", 2)
            end)
        end,
    })

    local defenseSection = MainTab:Section({ Title = "Defense", Icon = "shield", Box = true, BoxBorder = true, Opened = true })

    defenseSection:Toggle({
        Title = "Anti Ragdoll",
        Desc = "Prevents your character from being ragdolled or knocked down.",
        Flag = "Main_AntiRagdoll",
        Value = false,
        Callback = function(val)
            setAntiRagdoll(val)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    LhEnv.LH_SAE_DefenseCleanup = function()
        setAntiRagdoll(false)
        LhEnv.LH_SAE_DefenseCleanup = nil
    end

    local stealLoop = true
    LhEnv.LH_SAE_StealCleanup = function()
        stealLoop = false
        stealState.Enabled = false
        stealState.AutoHatch = false
        cancelActiveTween()
        releaseAllMovementKeys()
        LhEnv.LH_SAE_StealCleanup = nil
    end

    task.spawn(function()
        while stealLoop and ScriptRunning do
            task.wait(stealState.LoopDelay)

            if stealState.Enabled then
                local carried, tool = isCarryingEgg()

                if carried and stealState.AutoPlace then
                    local plot = getLocalPlot()
                    if plot then
                        local targetPart = plot:FindFirstChild("TreadmillBottom")
                            or plot:FindFirstChild("CenterPoint")
                            or plot:FindFirstChild("SpawnPoint")
                            or plot:FindFirstChildWhichIsA("BasePart")
                        if targetPart then
                            local destPos = targetPart.Position + Vector3.new(0, 1.5, 0)
                            if stealState.MovementMode == "Legit" then
                                unthrottleGameSpeed(stealState.LegitSpeed)
                                routeToLegit(destPos, stealState.GuardAvoidance, ActiveCarriedUid, ActiveCarriedSlotKey)
                                task.wait(0.05)
                            elseif stealState.MovementMode == "Instant Teleport" then
                                local hrp = getHRP()
                                if hrp then hrp.CFrame = CFrame.new(destPos + Vector3.new(0, 1.5, 0)) end
                            else
                                routeTo(destPos + Vector3.new(0, 1.5, 0), stealState.TweenSpeed, stealState.GuardAvoidance, ActiveCarriedUid, ActiveCarriedSlotKey)
                            end
                            task.wait(0.1)
                        end
                        local uid = ActiveCarriedUid or (tool and (tool:GetAttribute("Uid") or tool:GetAttribute("EggUid") or tool.Name))
                        if placeRF then
                            pcall(function()
                                placeRF:InvokeServer({ Uid = uid or "", LocalCFrame = CFrame.new(0, 1, 0) })
                            end)
                        end
                        ActiveCarriedUid = nil
                        ActiveCarriedSlotKey = nil
                        stealState.EggsStolen = stealState.EggsStolen + 1
                        pcall(function()
                            setStatus(string.format("Placed egg on plot. Total: %d", stealState.EggsStolen))
                        end)
                        pcall(function()
                            placeStatusPara:SetDesc(string.format("Eggs placed this session: %d", stealState.EggsStolen))
                        end)
                    end
                elseif not carried then
                    local eggs = getGroundEggs(stealState)
                    if #eggs == 0 then
                        setStatus("No matching eggs found — waiting...")
                    else
                        local egg = eggs[1]
                        setStatus(string.format("Targeting: %s (%.0f studs)", egg.Name, egg.Distance))
                        local targetPos = egg.Position + Vector3.new(0, 1.5, 0)
                        if stealState.MovementMode == "Legit" then
                            unthrottleGameSpeed(stealState.LegitSpeed)
                            routeToLegit(targetPos, false)
                            task.wait(0.05)
                            fireEggProximityPrompt(egg)
                            local t0 = os.clock()
                            while not isCarryingEgg() and (os.clock() - t0 < 1.2) do
                                fireEggProximityPrompt(egg)
                                task.wait(0.15)
                            end
                        elseif stealState.MovementMode == "Instant Teleport" then
                            local hrp = getHRP()
                            if hrp then hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 1, 0)) end
                            task.wait(0.08)
                            fireEggProximityPrompt(egg)
                        else
                            routeTo(targetPos + Vector3.new(0, 1, 0), stealState.TweenSpeed, false)
                            task.wait(0.08)
                            fireEggProximityPrompt(egg)
                        end
                        ActiveCarriedUid = egg.Uid
                        ActiveCarriedSlotKey = egg.SlotKey
                    end
                end
            end

            if stealState.AutoHatch and hatchRF and completeHatchRF then
                if EggState and EggState.ReadOwnedEggs then
                    local ok, owned = pcall(EggState.ReadOwnedEggs)
                    if ok and type(owned) == "table" then
                        local rows = type(owned.Records) == "table" and owned.Records or owned
                        for uid, _ in pairs(rows) do
                            pcall(function()
                                hatchRF:InvokeServer(tostring(uid))
                                task.wait(0.1)
                                completeHatchRF:InvokeServer(tostring(uid))
                            end)
                        end
                    end
                end
            end
        end
    end)
end


-- ============================================================================
-- LOCAL TAB — Movement
-- ============================================================================
do
    local moveSection = LocalTab:Section({ Title = "Movement", Icon = "move-3d", Box = true, BoxBorder = true, Opened = true })

    local walkSpeedCtrl = nil
    local jumpPowerCtrl = nil

    local function applyWalkSpeed(val)
        local char = getChar()
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = val end
    end

    local function applyJumpPower(val)
        local char = getChar()
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.JumpPower = val end
    end

    moveSection:Slider({
        Title = "WalkSpeed",
        Value = { Min = 16, Max = 500, Default = 16 },
        Step = 2,
        Flag = "Move_WalkSpeed",
        Callback = function(val)
            applyWalkSpeed(val)
        end,
    })

    moveSection:Slider({
        Title = "Jump Power",
        Value = { Min = 50, Max = 500, Default = 50 },
        Step = 5,
        Flag = "Move_JumpPower",
        Callback = function(val)
            applyJumpPower(val)
        end,
    })

    local infiniteJumpEnabled = false
    moveSection:Toggle({
        Title = "Infinite Jump",
        Flag = "Move_InfJump",
        Value = false,
        Callback = function(val)
            infiniteJumpEnabled = val
        end,
    })

    local noclipEnabled = false
    local noclipConn = nil
    moveSection:Toggle({
        Title = "Noclip",
        Flag = "Move_Noclip",
        Value = false,
        Callback = function(val)
            noclipEnabled = val
            if noclipConn then pcall(function() noclipConn:Disconnect() end) noclipConn = nil end
            if val then
                noclipConn = RunService.Stepped:Connect(function()
                    local char = getChar()
                    if not char then return end
                    for _, p in ipairs(char:GetDescendants()) do
                        if p:IsA("BasePart") then p.CanCollide = false end
                    end
                end)
            end
        end,
    })

    local infJumpConn = UserInputService.JumpRequest:Connect(function()
        if not infiniteJumpEnabled then return end
        local char = getChar()
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end)

    local charAddedConn = Players.LocalPlayer.CharacterAdded:Connect(function(char)
        task.wait(0.5)
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        if walkSpeedCtrl and walkSpeedCtrl.Value then hum.WalkSpeed = walkSpeedCtrl.Value end
        if jumpPowerCtrl and jumpPowerCtrl.Value then hum.JumpPower = jumpPowerCtrl.Value end
    end)

    LhEnv.LH_SAE_MovementCleanup = function()
        if noclipConn then pcall(function() noclipConn:Disconnect() end) noclipConn = nil end
        if infJumpConn then pcall(function() infJumpConn:Disconnect() end) end
        if charAddedConn then pcall(function() charAddedConn:Disconnect() end) end
        applyWalkSpeed(16)
        applyJumpPower(50)
        LhEnv.LH_SAE_MovementCleanup = nil
    end
    task.wait(UI_BUILD_DELAY)
end

-- ============================================================================
-- MISC TAB
-- ============================================================================
do
    local miscSection = MiscTab:Section({ Title = "Miscellaneous", Icon = "wrench", Box = true, BoxBorder = true, Opened = true })

    local antiAfkEnabled = false
    local antiAfkConn = nil

    local function startAntiAfk()
        if antiAfkConn then pcall(function() antiAfkConn:Disconnect() end) antiAfkConn = nil end
        local VirtualUser = game:GetService("VirtualUser")
        antiAfkConn = Players.LocalPlayer.Idled:Connect(function()
            pcall(function() VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.new()) end)
        end)
    end

    if antiAfkEnabled then startAntiAfk() end

    miscSection:Toggle({
        Title = "Anti AFK",
        Flag = "Misc_AntiAFK",
        Value = false,
        Callback = function(val)
            antiAfkEnabled = val
            if val then
                startAntiAfk()
            else
                if antiAfkConn then pcall(function() antiAfkConn:Disconnect() end) antiAfkConn = nil end
            end
        end,
    })

    miscSection:Toggle({
        Title = "Disable Slow Treadmill",
        Desc = "Toggles the slow treadmill speed off on your plot.",
        Flag = "Misc_SlowTreadmill",
        Value = false,
        Callback = function(val)
            if slowToggleRF then
                pcall(function() slowToggleRF:InvokeServer(not val) end)
            end
        end,
    })

    miscSection:Button({
        Title = "Copy Place & Job ID",
        Icon = "copy",
        Callback = function()
            setclipboard(string.format("PlaceId: %s | JobId: %s", tostring(game.PlaceId), tostring(game.JobId)))
            Notify("Misc", "Place & Job ID copied!", "check", 2)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local perfSection = MiscTab:Section({ Title = "Performance / Reduce Lag", Icon = "gauge", Box = true, BoxBorder = true, Opened = true })

    local fpsPara = perfSection:Paragraph({
        Title = "FPS Monitor",
        Desc = "Loading...",
        Image = "gauge",
        ImageSize = 24,
    })

    local fpsRunning = true
    task.spawn(function()
        local lastTime = os.clock()
        local frameCount = 0
        local fpsConn = RunService.RenderStepped:Connect(function()
            frameCount = frameCount + 1
        end)
        while fpsRunning do
            task.wait(1)
            local elapsed = os.clock() - lastTime
            local fps = math.floor(frameCount / math.max(elapsed, 0.001))
            frameCount = 0
            lastTime = os.clock()
            pcall(function() fpsPara:SetDesc(string.format("FPS: %d", fps)) end)
        end
        pcall(function() fpsConn:Disconnect() end)
    end)

    perfSection:Toggle({
        Title = "Remove Textures & Decals",
        Flag = "Perf_NoTextures",
        Value = false,
        Callback = function(val)
            for _, v in ipairs(Workspace:GetDescendants()) do
                if v:IsA("Decal") or v:IsA("Texture") then
                    v.Transparency = val and 1 or 0
                end
            end
        end,
    })

    perfSection:Toggle({
        Title = "Disable Particles & Trails",
        Flag = "Perf_NoFX",
        Value = false,
        Callback = function(val)
            for _, v in ipairs(Workspace:GetDescendants()) do
                if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Smoke") or v:IsA("Fire") or v:IsA("Sparkles") then
                    v.Enabled = not val
                end
            end
        end,
    })

    perfSection:Toggle({
        Title = "Hide Other Players",
        Flag = "Perf_HidePlayers",
        Value = false,
        Callback = function(val)
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LocalPlayer and player.Character then
                    for _, part in ipairs(player.Character:GetDescendants()) do
                        if part:IsA("BasePart") or part:IsA("Decal") then
                            part.LocalTransparencyModifier = val and 1 or 0
                        end
                    end
                end
            end
        end,
    })

    perfSection:Toggle({
        Title = "Mute Game Sounds",
        Flag = "Perf_MuteSounds",
        Value = false,
        Callback = function(val)
            game:GetService("SoundService").RespectFilteringEnabled = true
            for _, v in ipairs(Workspace:GetDescendants()) do
                if v:IsA("Sound") then v.Volume = val and 0 or 1 end
            end
        end,
    })

    LhEnv.LH_SAE_MiscCleanup = function()
        fpsRunning = false
        if antiAfkConn then pcall(function() antiAfkConn:Disconnect() end) antiAfkConn = nil end
        LhEnv.LH_SAE_MiscCleanup = nil
    end
    task.wait(UI_BUILD_DELAY)
end

-- ============================================================================
-- SETTINGS TAB
-- ============================================================================
do
    local ConfigSection = SettingsTab:Section({ Title = "Configuration", Icon = "file-text", Box = true, BoxBorder = true, Opened = true })
    local configNameInput = ""
    local selectedConfig = ""
    local configDropdown = nil
    local autoLoadToggle = nil
    local autoSaveToggle = nil

    local function GetConfigList()
        local list = {}
        if ConfigManager and type(ConfigManager.AllConfigs) == "function" then
            local ok, res = pcall(function() return ConfigManager:AllConfigs() end)
            if ok and type(res) == "table" then
                for _, name in ipairs(res) do
                    if name ~= AUTOSAVE_CONFIG_NAME and not table.find(list, name) then
                        table.insert(list, name)
                    end
                end
            end
        end
        local configDir = "WindUI/StealAnEgg/config"
        if isfolder(configDir) and type(listfiles) == "function" then
            local ok, files = pcall(listfiles, configDir)
            if ok and type(files) == "table" then
                for _, f in ipairs(files) do
                    local name = f:match("([^\\/]+)%.json$")
                    if name and name ~= AUTOSAVE_CONFIG_NAME and not table.find(list, name) then
                        table.insert(list, name)
                    end
                end
            end
        end
        table.sort(list)
        return list
    end

    local function RefreshConfigDropdown()
        if not configDropdown then return end
        local list = GetConfigList()
        if #list == 0 then list = { "No config found" } end
        pcall(function() configDropdown:Refresh(list) end)
    end

    ConfigSection:Input({
        Title = "Config Name",
        Placeholder = "Enter name...",
        Callback = function(val)
            configNameInput = val or ""
        end,
    })

    local initialConfigs = GetConfigList()
    if #initialConfigs == 0 then initialConfigs = { "No config found" } end

    configDropdown = ConfigSection:Dropdown({
        Title = "Select Config",
        Values = initialConfigs,
        Value = (autoLoadState.name ~= "" and autoLoadState.name) or initialConfigs[1],
        Callback = function(val)
            if val and val ~= "No config found" then
                selectedConfig = val
                configNameInput = val
                if autoLoadState.enabled then
                    SaveAutoLoadState(true, val)
                end
            end
        end,
    })

    ConfigSection:Button({
        Title = "Save Config",
        Icon = "save",
        Callback = function()
            local target = (configNameInput ~= "" and configNameInput) or (selectedConfig ~= "" and selectedConfig ~= "No config found" and selectedConfig)
            if not target or target == "" or not ConfigManager then
                Notify("Config", "Enter or select a config name first", "triangle-alert", 3)
                return
            end
            local cfg = ConfigManager:CreateConfig(target)
            if cfg then
                if Window.PendingFlags then
                    for k, v in pairs(Window.PendingFlags) do cfg:Register(k, v) end
                end
                cfg:Save()
                selectedConfig = target
                RefreshConfigDropdown()
                Notify("Config", "Config saved: " .. target, "check", 3)
            end
        end,
    })

    ConfigSection:Button({
        Title = "Load Config",
        Icon = "folder-up",
        Callback = function()
            local target = (selectedConfig ~= "" and selectedConfig ~= "No config found" and selectedConfig) or (configNameInput ~= "" and configNameInput)
            if not target or target == "" or not ConfigManager then
                Notify("Config", "Select a config to load first", "triangle-alert", 3)
                return
            end
            local cfg = ConfigManager:CreateConfig(target)
            if cfg then
                configLoading = true
                if Window.PendingFlags then
                    for k, v in pairs(Window.PendingFlags) do cfg:Register(k, v) end
                end
                local ok, err = pcall(function() cfg:Load() end)
                task.delay(0.5, function()
                    configLoading = false
                    QueueAutoSave()
                end)
                if ok then
                    Notify("Config", "Config loaded: " .. target, "check", 3)
                else
                    Notify("Config", "Failed: " .. tostring(err or target), "triangle-alert", 3)
                end
            end
        end,
    })

    ConfigSection:Button({
        Title = "Delete Config",
        Icon = "trash-2",
        Callback = function()
            local target = (selectedConfig ~= "" and selectedConfig ~= "No config found" and selectedConfig) or (configNameInput ~= "" and configNameInput)
            if not target or target == "" or not ConfigManager then
                Notify("Config", "Select a config to delete first", "triangle-alert", 3)
                return
            end
            local cfg = ConfigManager:CreateConfig(target)
            if cfg then
                pcall(function() cfg:Delete() end)
                if target == selectedConfig then selectedConfig = "" end
                RefreshConfigDropdown()
                Notify("Config", "Config deleted: " .. target, "check", 3)
            end
        end,
    })

    ConfigSection:Button({
        Title = "Refresh Config List",
        Icon = "rotate-cw",
        Callback = function()
            RefreshConfigDropdown()
            Notify("Config", "Config list refreshed", "check", 2)
        end,
    })

    autoLoadToggle = ConfigSection:Toggle({
        Title = "Auto Load Config",
        Value = autoLoadState.enabled == true,
        Callback = function(val)
            local target = (selectedConfig ~= "" and selectedConfig ~= "No config found" and selectedConfig) or configNameInput
            if val and (target == "" or target == "No config found") then
                SaveAutoLoadState(false, "")
                task.defer(function() if autoLoadToggle and autoLoadToggle.Set then autoLoadToggle:Set(false) end end)
                if not configLoading then Notify("Config", "Select a config before enabling Auto Load", "triangle-alert", 3) end
                return
            end
            SaveAutoLoadState(val, target)
            if not configLoading then
                Notify("Config", val and ("Auto Load set: " .. target) or "Auto Load disabled", "check", 3)
            end
        end,
    })

    autoSaveToggle = ConfigSection:Toggle({
        Title = "Auto Save Config",
        Value = autoSaveEnabled,
        Callback = function(val)
            autoSaveEnabled = val
            SaveAutoSaveState()
            if autoSaveEnabled and not configLoading then SaveAutoSnapshot() end
            if not configLoading then
                Notify("Config", autoSaveEnabled and "Auto Save enabled" or "Auto Save disabled", "check", 2)
            end
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local InterfaceSection = SettingsTab:Section({ Title = "Interface", Icon = "layout", Box = true, BoxBorder = true, Opened = true })

    InterfaceSection:Slider({
        Title = "UI Scale",
        Step = 0.05,
        Value = { Min = 0.65, Max = 1.15, Default = 0.9 },
        Callback = function(val)
            Window:SetUIScale(val)
        end,
    })

    InterfaceSection:Toggle({
        Title = "Notifications",
        Value = notificationsEnabled,
        Callback = function(val)
            notificationsEnabled = val
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local AppearanceSection = SettingsTab:Section({ Title = "Appearance", Icon = "palette", Box = true, BoxBorder = true, Opened = true })

    AppearanceSection:Dropdown({
        Title = "Theme",
        Values = { "Beeswarm", "Beeswarm Dark", "Lunar Moon", "Winter Frost", "Elegant Night" },
        Value = SelectedTheme,
        Callback = function(val)
            SelectedTheme = val
            pcall(function() Window:SetTheme(val) end)
            windowPrefs.Theme = val
            WriteJson(WINDOW_PREFS_FILE, windowPrefs)
        end,
    })

    AppearanceSection:Slider({
        Title = "Background Transparency",
        Step = 0.05,
        Value = { Min = 0, Max = 1, Default = SelectedBackgroundTransparency },
        Callback = function(val)
            SelectedBackgroundTransparency = val
            pcall(function() Window:SetBackgroundTransparency(val) end)
            windowPrefs.Transparency = val
            WriteJson(WINDOW_PREFS_FILE, windowPrefs)
        end,
    })
    task.wait(UI_BUILD_DELAY)
end

-- ============================================================================
-- Window / Lifecycle cleanup
-- ============================================================================
LhEnv.LH_SAE_WindowCleanup = function()
    ScriptRunning = false
    statsClosed = true
    cancelActiveTween()
    LhEnv.LH_SAE_WindowCleanup = nil
end

Window:OnDestroy(function()
    ScriptRunning = false
    statsClosed = true
    LhEnv.LH_SAE_Running = false
    cancelActiveTween()
end)

-- Auto-load config after build
task.delay(0.6, function()
    if autoLoadState.enabled and autoLoadState.name ~= "" and ConfigManager then
        local cfg = ConfigManager:CreateConfig(autoLoadState.name)
        if cfg then
            if Window.PendingFlags then
                for k, v in pairs(Window.PendingFlags) do cfg:Register(k, v) end
            end
            pcall(function() cfg:Load() end)
        end
    end
    task.delay(0.1, function()
        configLoading = false
        if autoSaveEnabled then SaveAutoSnapshot() end
    end)
end)

LhEnv.LH_SAE_Loading = false
Notify("Linkhive", "Steal An Egg hub loaded!", "check", 4)
print("[Linkhive] Steal An Egg loaded.")
