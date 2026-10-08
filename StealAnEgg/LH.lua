local LhEnv = getgenv and getgenv() or _G

if LhEnv.LH_SAE_Loading and (os.clock() - (LhEnv.LH_SAE_LoadStartTime or 0) < 20) then
    return
end
LhEnv.LH_SAE_Loading = true
LhEnv.LH_SAE_LoadStartTime = os.clock()

local entryToken = os.clock()

if LhEnv.LH_SAE_Running then
    if type(LhEnv.LH_SAE_StealCleanup) == "function" then pcall(LhEnv.LH_SAE_StealCleanup) end
    if type(LhEnv.LH_SAE_HatchCleanup) == "function" then pcall(LhEnv.LH_SAE_HatchCleanup) end
    if type(LhEnv.LH_SAE_DefenseCleanup) == "function" then pcall(LhEnv.LH_SAE_DefenseCleanup) end
    if type(LhEnv.LH_SAE_BypassCleanup) == "function" then pcall(LhEnv.LH_SAE_BypassCleanup) end
    if type(LhEnv.LH_SAE_MovementCleanup) == "function" then pcall(LhEnv.LH_SAE_MovementCleanup) end
    if type(LhEnv.LH_SAE_MiscCleanup) == "function" then pcall(LhEnv.LH_SAE_MiscCleanup) end
    if type(LhEnv.LH_SAE_StatsCleanup) == "function" then pcall(LhEnv.LH_SAE_StatsCleanup) end
    if type(LhEnv.LH_SAE_WindowCleanup) == "function" then pcall(LhEnv.LH_SAE_WindowCleanup) end
end
LhEnv.LH_SAE_Running = true
LhEnv.LH_SAE_RunToken = entryToken

local function installAntiCheatBypass()
    local getupvals = (debug and debug.getupvalues) or getupvalues
    local setrawmt = setrawmetatable or (debug and (debug :: any).setmetatable) or setmetatable
    if type(filtergc) ~= "function" or type(getupvals) ~= "function" or type(setrawmt) ~= "function" then
        return false
    end

    local matches = filtergc("function", {
        Constants = { "gmatch", "GetFullName" }
    }, false)
    if type(matches) == "function" then
        matches = { matches }
    elseif type(matches) ~= "table" then
        matches = {}
    end

    local patched = 0
    for _, fn in ipairs(matches) do
        local ok, upvals = pcall(getupvals, fn)
        if ok and type(upvals) == "table" then
            for _, uv in pairs(upvals) do
                if typeof(uv) == "table" then
                    pcall(setrawmt, uv, {
                        __newindex = function() end,
                    })
                    patched = patched + 1
                end
            end
        end
    end
    return patched > 0
end

if typeof(game.IsLoaded) == "function" and not game:IsLoaded() then
    game.Loaded:Wait()
end

pcall(installAntiCheatBypass)
task.spawn(function()
    for _ = 1, 20 do
        local ok, done = pcall(installAntiCheatBypass)
        if ok and done then break end
        task.wait(0.2)
    end
end)

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local _TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local function disarmMovementAnticheat()
    pcall(function() Workspace:SetAttribute("ClientObbyAntiTp", false) end)
    Workspace:GetAttributeChangedSignal("ClientObbyAntiTp"):Connect(function()
        if LhEnv.LH_SAE_Running and Workspace:GetAttribute("ClientObbyAntiTp") ~= false then
            pcall(function() Workspace:SetAttribute("ClientObbyAntiTp", false) end)
        end
    end)

    local function secureChar(char)
        task.spawn(function()
            local hrp = char:WaitForChild("HumanoidRootPart", 10)
            if hrp then
                pcall(function()
                    hrp:SetAttribute("KillPartIgnore", true)
                    hrp.RootPriority = 127
                end)
            end
            local hum = char:WaitForChild("Humanoid", 10)
            if hum then
                pcall(function()
                    hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
                    hum.BreakJointsOnDeath = false
                end)
            end
        end)
    end
    if LocalPlayer.Character then secureChar(LocalPlayer.Character) end
    LocalPlayer.CharacterAdded:Connect(secureChar)

    task.defer(function()
        local ok, conns = pcall(getconnections, RunService.Heartbeat)
        if not ok or type(conns) ~= "table" then return end
        for _, con in ipairs(conns) do
            local fn = con.Function
            if fn and type(fn) == "function" then
                local src = debug.info(fn, "s") or ""
                local name = debug.info(fn, "n") or ""
                if src:find("ObbyAntiTPClientController") or name == "check" then
                    pcall(function() con:Disconnect() end)
                    pcall(function() con.Enabled = false end)
                    pcall(function() debug.setupvalue(fn, 12, math.huge) end)
                    pcall(function() debug.setupvalue(fn, 3, true) end)
                end
                if src:find("Volume") or name == "monitorDeletedVolumes" then
                    pcall(function() con:Disconnect() end)
                    pcall(function() con.Enabled = false end)
                end
            end
        end
    end)

    if type(hookmetamethod) == "function" and type(checkcaller) == "function" and not LhEnv.LH_SAE_HealthGuard then
        local ok, oldNewIndex = pcall(function()
            local old
            old = hookmetamethod(game, "__newindex", newcclosure(function(self, key, value)
                if LhEnv.LH_SAE_Running and (key == "Health" or key == "health") and typeof(value) == "number" and value <= 0 and not checkcaller()
                    and typeof(self) == "Instance" and self:IsA("Humanoid") and self:IsDescendantOf(LocalPlayer.Character or game) and self.Parent == LocalPlayer.Character then
                    return
                end
                return old(self, key, value)
            end))
            return old
        end)
        if ok and oldNewIndex then LhEnv.LH_SAE_HealthGuard = true end
    end
end
pcall(disarmMovementAnticheat)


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
Window:SetToggleKey(Enum.KeyCode.G)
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

local DiscordTab, GameStatsTab, MainTab, LocalTab, MiscTab
do
    local HomeSection = Window:Section({ Title = "Home", Icon = "star", Opened = true })
    task.wait(UI_BUILD_DELAY)
    DiscordTab = HomeSection:Tab({ Title = "Discord", Icon = "messages-square" })
    task.wait(UI_BUILD_DELAY)
    GameStatsTab = HomeSection:Tab({ Title = "Game Stats", Icon = "bar-chart-2" })
    task.wait(UI_BUILD_DELAY)
    Window:Divider()
    local FeaturesSection = Window:Section({ Title = "Features", Icon = "box", Opened = true, Box = true })
    task.wait(UI_BUILD_DELAY)
    MainTab = FeaturesSection:Tab({ Title = "Main", Icon = "egg", Box = true })
    task.wait(UI_BUILD_DELAY)
    LocalTab = FeaturesSection:Tab({ Title = "Local", Icon = "user", Box = true })
    task.wait(UI_BUILD_DELAY)
    MiscTab = FeaturesSection:Tab({ Title = "Misc", Icon = "boxes" })
    task.wait(UI_BUILD_DELAY)
end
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

local statsClosed = false
do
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

    statsClosed = false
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

local Remotes = nil
pcall(function()
    Remotes = require(ReplicatedStorage:WaitForChild("Shared", 5):WaitForChild("Remotes", 5))
end)
local EggWorldRemotes = (Remotes and Remotes.EggWorld) or {}
local NetFolder = ReplicatedStorage:FindFirstChild("Packages")
    and ReplicatedStorage.Packages:FindFirstChild("Networking")

local carryRF = EggWorldRemotes.AskFieldEggCarry
    or (NetFolder and NetFolder:FindFirstChild("RF/EggWorld/AskFieldEggCarry"))
local _dropRF = EggWorldRemotes.AskFieldEggDrop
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

local EggState = nil
local PlotState = nil
local SaveModule = nil
local AreaEggCycle = nil
local TreadmillUtil = nil
local AreaEggResetWall = nil
local AreaEggResetConfig = nil

pcall(function()
    local clientFolder = ReplicatedStorage:WaitForChild("Client", 5)
    if clientFolder then
        EggState = require(clientFolder:WaitForChild("EggState", 5))
        PlotState = require(clientFolder:WaitForChild("PlotState", 5))
        AreaEggResetWall = require(clientFolder:WaitForChild("AreaEggResetWall", 5))
    end
end)

pcall(function()
    local sharedFolder = ReplicatedStorage:WaitForChild("Shared", 5)
    if sharedFolder then
        SaveModule = require(sharedFolder:WaitForChild("Save", 5))
        local utilFolder = sharedFolder:WaitForChild("Util", 5)
        if utilFolder then
            AreaEggCycle = require(utilFolder:WaitForChild("AreaEggCycle", 5))
            TreadmillUtil = require(utilFolder:WaitForChild("TreadmillUtil", 5))
        end
    end
    local dataFolder = ReplicatedStorage:WaitForChild("Data", 5)
    if dataFolder then
        AreaEggResetConfig = require(dataFolder:WaitForChild("AreaEggResetCycle", 5))
    end
end)

local RagdollModule = nil
local RagdollJointsModule = nil
local GuardRemotes = nil
pcall(function()
    local sharedFolder = ReplicatedStorage:WaitForChild("Shared", 5)
    if sharedFolder then
        pcall(function()
            GuardRemotes = require(sharedFolder:WaitForChild("Remotes", 5))
        end)
    end
    local modulesFolder = sharedFolder and sharedFolder:WaitForChild("Modules", 5)
    if modulesFolder then
        RagdollModule = require(modulesFolder:WaitForChild("Ragdoll", 5))
        RagdollJointsModule = require(modulesFolder:WaitForChild("RagdollJoints", 5))
    end
end)

local strikeBlocked = false
local originalForestStrike = nil
local function setGuardStrikeBlocked(blocked)
    if not GuardRemotes or not GuardRemotes.GuardPatrol then return end
    if blocked and not strikeBlocked then
        local ok = pcall(function()
            originalForestStrike = GuardRemotes.GuardPatrol.ForestStrike
            GuardRemotes.GuardPatrol.ForestStrike = { FireServer = function() end }
        end)
        strikeBlocked = ok
    elseif not blocked and strikeBlocked then
        pcall(function()
            if originalForestStrike ~= nil then
                GuardRemotes.GuardPatrol.ForestStrike = originalForestStrike
            end
        end)
        strikeBlocked = false
        originalForestStrike = nil
    end
end

if GuardRemotes and GuardRemotes.GuardPatrol and GuardRemotes.GuardPatrol.ForestStrike then
    originalForestStrike = GuardRemotes.GuardPatrol.ForestStrike
    GuardRemotes.GuardPatrol.ForestStrike = { FireServer = function() end }
    strikeBlocked = true
end


local PlotsFolder = Workspace:FindFirstChild("Plots")

local ScriptRunning = true
local ActiveCarriedUid = nil
local ActiveCarryState = { IsCarrying = false, Uid = nil }

local function getChar()
    return LocalPlayer.Character
end

local function getHRP()
    local char = getChar()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function removeTrapHitboxes()
    for _, folderName in ipairs({ "__DEBRIS", "Transient" }) do
        local container = Workspace:FindFirstChild(folderName)
        if container then
            for _, trap in ipairs(container:GetChildren()) do
                if trap.Name == "PlayerTrap" then
                    local hitbox = trap:FindFirstChild("Hitbox")
                    if hitbox then
                        pcall(function() hitbox:Destroy() end)
                    end
                end
            end
        end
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
local origRagdollMethods: { [string]: any } = {}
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

local function getNaturalWalkSpeed()
    local saveFn = SaveModule and (SaveModule.Peek or SaveModule.Get)
    if type(saveFn) == "function" and TreadmillUtil and type(TreadmillUtil.SpeedPowerToWalkSpeed) == "function" then
        local ok, save = pcall(saveFn)
        local sp = ok and type(save) == "table" and tonumber(save.SpeedPower)
        if sp and sp > 0 then
            local okWs, ws = pcall(TreadmillUtil.SpeedPowerToWalkSpeed, sp)
            if okWs and type(ws) == "number" and ws > 16 then
                return ws
            end
        end
    end
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return math.max((hum and hum.WalkSpeed) or 16, 16)
end

local function prepareCharacter(char)
    if not char then return end
    for _, item in ipairs(char:GetDescendants()) do
        if item:IsA("LocalScript") and item.Name:find("PushBack") then
            pcall(function()
                item.Disabled = true
                item:Destroy()
            end)
        end
    end
    hideOwnNametag()
    removeTrapHitboxes()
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

local trapAddedConn = Workspace.DescendantAdded:Connect(function(inst)
    if inst.Name == "Hitbox" and inst.Parent and inst.Parent.Name == "PlayerTrap" then
        task.defer(function()
            if inst and inst.Parent then
                pcall(function() inst:Destroy() end)
            end
        end)
    elseif inst.Name == "PlayerTrap" then
        task.defer(removeTrapHitboxes)
    end
end)

if LocalPlayer.Character then
    task.spawn(prepareCharacter, LocalPlayer.Character)
end
local charConn = LocalPlayer.CharacterAdded:Connect(function(char)
    char:WaitForChild("Humanoid", 8)
    task.wait(0.25)
    prepareCharacter(char)
end)

LhEnv.LH_SAE_BypassCleanup = function()
    if charConn then charConn:Disconnect() end
    if nametagConn then nametagConn:Disconnect() end
    if trapAddedConn then trapAddedConn:Disconnect() end
    LhEnv.LH_SAE_BypassCleanup = nil
end

local function getLocalPlotInfo()
    if PlotState and type(PlotState.ResolvePlot) == "function" then
        local ok, info = pcall(PlotState.ResolvePlot)
        if ok and type(info) == "table" and info.PlotFolder then
            return info
        end
    end
    return nil
end

local function getLocalPlot()
    local info = getLocalPlotInfo()
    if info and info.PlotFolder then
        return info.PlotFolder
    end
    if PlotState and type(PlotState.ResolveLocalSlot) == "function" then
        local ok, slot = pcall(PlotState.ResolveLocalSlot)
        if ok and slot ~= nil then
            if not PlotsFolder then PlotsFolder = Workspace:FindFirstChild("Plots") end
            local found = PlotsFolder and PlotsFolder:FindFirstChild(tostring(slot))
            if found then return found end
        end
    end
    if not PlotsFolder then
        PlotsFolder = Workspace:FindFirstChild("Plots")
    end
    if not PlotsFolder then return nil end

    local myName = LocalPlayer.Name
    local myDisplay = LocalPlayer.DisplayName

    for _, plot in ipairs(PlotsFolder:GetChildren()) do
        local sign = plot:FindFirstChild("PlotSign")
        if sign then
            for _, d in ipairs(sign:GetDescendants()) do
                if d:IsA("TextLabel") then
                    local txt = d.Text
                    if txt == myName or txt == myDisplay
                        or (myDisplay ~= "" and txt:find(myDisplay, 1, true))
                        or (myName ~= "" and txt:find(myName, 1, true)) then
                        return plot
                    end
                end
            end
        end
    end
    return nil
end

local function parseCFrame(val)
    if typeof(val) == "CFrame" then return val end
    if typeof(val) == "Vector3" then return CFrame.new(val) end
    local parts: { number } = {}
    for num in string.gmatch(val, "[%-%d%.]+") do
        local n = tonumber(num)
        if n then
            table.insert(parts, n)
        end
    end
    if #parts >= 12 then
        return CFrame.new(table.unpack(parts))
    elseif #parts >= 3 then
        return CFrame.new(parts[1] or 0, parts[2] or 0, parts[3] or 0)
    end
    return nil
end

local function extractFirstAreaSlotKey(record)
    local uid = tostring(record and record.Uid or "")
    if not uid:match("^FirstAreaEgg_") then return nil end
    return uid:match("_([^_:]+:Slot_%d+)$")
        or (tostring(record.AreaId or "Forest") .. ":" .. tostring(record.NestId or "Slot_001"))
end

local eggRarities = { "All Rarities" }
local eggRarityRank = {}
local eggRarityColors = {}
local areaNames = { "All Areas" }
local eggTypes = { "All Eggs" }
local eggRarityMap = {}
local eggDisplayNameMap = {}
local categoryByEggName = {}

local function loadGameMetadata()
    local okRarity, rarityData = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Data", 5):WaitForChild("Rarity", 5))
    end)
    local rarityDir = okRarity and (type(rarityData) == "table" and (rarityData.Rarities or rarityData) or {}) or {}
    local sortedRarities = {}
    for rName, rConfig in pairs(rarityDir) do
        if type(rConfig) == "table" then
            local rank = tonumber(rConfig.RarityNumber) or tonumber(rConfig.Rank) or 0
            table.insert(sortedRarities, { name = tostring(rName), rank = rank, color = rConfig.Color })
        elseif type(rConfig) == "number" then
            table.insert(sortedRarities, { name = tostring(rName), rank = rConfig })
        end
    end
    table.sort(sortedRarities, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.name < b.name
    end)
    for _, r in ipairs(sortedRarities) do
        eggRarityRank[r.name] = r.rank
        eggRarityRank[string.lower(r.name)] = r.rank
        if r.color then eggRarityColors[r.name] = r.color end
        table.insert(eggRarities, r.name)
    end
    if #eggRarities == 1 then
        for _, fallbackR in ipairs({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Cosmic", "Secret", "Eternal", "Divine" }) do
            table.insert(eggRarities, fallbackR)
            eggRarityRank[fallbackR] = #eggRarities - 1
            eggRarityRank[string.lower(fallbackR)] = #eggRarities - 1
        end
    end

    local okAreas, areasMod = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Data", 5):WaitForChild("Areas", 5))
    end)
    local seenAreas = {}
    if okAreas and areasMod and type(areasMod.Directory) == "table" then
        local sortedAreas = {}
        for aName in pairs(areasMod.Directory) do
            table.insert(sortedAreas, tostring(aName))
        end
        table.sort(sortedAreas)
        for _, aName in ipairs(sortedAreas) do
            if not seenAreas[aName] then
                seenAreas[aName] = true
                table.insert(areaNames, aName)
            end
        end
    end
    local guardAreas = (Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Areas") and Workspace.World.Areas:FindFirstChild("GuardAreas"))
        or (Workspace:FindFirstChild("__OBJECTS") and Workspace.__OBJECTS:FindFirstChild("Areas") and Workspace.__OBJECTS.Areas:FindFirstChild("GuardAreas"))
    if guardAreas then
        for _, child in ipairs(guardAreas:GetChildren()) do
            local aName = child.Name
            if not seenAreas[aName] then
                seenAreas[aName] = true
                table.insert(areaNames, aName)
            end
        end
    end
    if #areaNames == 1 then
        for _, fallbackA in ipairs({ "Forest", "Lake", "Desert", "Jungle", "Snow", "Volcano", "Abyss Ocean", "Prehistoric", "Enchanted Forest", "Cosmic", "Cherry Blossom", "Titan Temple", "Light Dark" }) do
            table.insert(areaNames, fallbackA)
        end
    end

    local okAssets, Assets = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Data", 5):WaitForChild("Assets", 5))
    end)
    if okAssets and Assets and type(Assets.Directory) == "table" then
        local sortedList = {}
        local seen = {}
        for category, data in pairs(Assets.Directory) do
            local rName = data.Rarity and (data.Rarity.DisplayName or data.Rarity._id or data.Rarity.Name) or "Common"
            local rNum = data.Rarity and (tonumber(data.Rarity.RarityNumber) or tonumber(data.Rarity.Rank)) or (eggRarityRank[rName] or 1)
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
loadGameMetadata()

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
    local objects = Workspace:FindFirstChild("__OBJECTS")
    local areas = (objects and objects:FindFirstChild("Areas"))
        or (Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Areas"))
    local gameplay = areas and areas:FindFirstChild("GameplayZ")
    local sep = areas and areas:FindFirstChild("SeparationLine")
    local gx = (sep and sep.Position.X) or (gameplay and gameplay.Position.X) or 552.5
    local gz = (sep and sep.Position.Z) or -364.5
    local gy = (sep and sep.Position.Y) or 68.5
    return gx, gz, gy
end

local function getSafePoint()
    local _, gz, gy = getGateway()
    return Vector3.new(508.0, gy or 68.5, gz)
end

local function _getGatewaySafePos(yOffset)
    local gx, gz = getGateway()
    return Vector3.new(gx - 8, yOffset or 68.5, gz)
end

local function _getGatewayArenaPos(yOffset)
    local gx, gz = getGateway()
    return Vector3.new(gx + 10, yOffset or 78.5, gz)
end

local function getPlotTargetPos()
    local info = getLocalPlotInfo()
    if info then
        if info.CenterPoint and info.CenterPoint:IsA("BasePart") then
            return info.CenterPoint.Position + Vector3.new(0, 2.5, 0)
        end
        if typeof(info.RespawnPointCFrame) == "CFrame" then
            return info.RespawnPointCFrame.Position + Vector3.new(0, 1.5, 0)
        end
        if info.PetArea and info.PetArea:IsA("BasePart") then
            return info.PetArea.Position + Vector3.new(0, 2.5, 0)
        end
    end
    local plot = getLocalPlot()
    if plot then
        local sp = plot:FindFirstChild("CenterPoint") or plot:FindFirstChild("GridCenter") or plot:FindFirstChild("SpawnPoint")
        if sp and sp:IsA("BasePart") then
            return sp.Position + Vector3.new(0, 2.0, 0)
        end
        local toUpdate = plot:FindFirstChild("ToUpdate")
        local petArea = toUpdate and toUpdate:FindFirstChild("PetArea")
        if petArea and petArea:IsA("BasePart") then
            return petArea.Position + Vector3.new(0, 2.5, 0)
        end
    end
    return getSafePoint()
end

local wallOpenSince = nil
local function getCycleState(atTime)
    if not AreaEggCycle or Workspace:GetAttribute("Event_AdminAbuse") == true then
        return false, false, math.huge
    end
    local now = tonumber(atTime) or Workspace:GetServerTimeNow()
    local okNight, night = pcall(AreaEggCycle.IsNightPhase, now)
    local okSeconds, seconds = pcall(AreaEggCycle.SecondsUntilPhaseEnd, now)
    seconds = okSeconds and tonumber(seconds) or math.huge
    local okClose, close = pcall(AreaEggCycle.IsCloseToReset, seconds)
    night = okNight and night == true
    close = not night and okClose and close == true
    return night, close, seconds
end

local function getDawnReadyIn(atTime)
    if not AreaEggCycle then return 0 end
    local now = tonumber(atTime) or Workspace:GetServerTimeNow()
    local okIndex, periodIndex = pcall(AreaEggCycle.PeriodIndexAt, now)
    local okStart, periodStart = false, nil
    if okIndex then
        okStart, periodStart = pcall(AreaEggCycle.PeriodStartTime, periodIndex)
    end
    if not okStart or type(periodStart) ~= "number" then return 0 end
    local cfg = AreaEggResetConfig or {}
    local dawnDelay = (tonumber(cfg.WallCountdownDelayAfterDayStartsSeconds) or 2)
        + (tonumber(cfg.WallCountdownSeconds) or 3) + 0.75
    return math.max(0, periodStart + dawnDelay - now)
end

local function refreshCycleState()
    local night, close, seconds = getCycleState()
    local nowClock = os.clock()
    local sealed = false
    if AreaEggResetWall and type(AreaEggResetWall.IsSealed) == "function" then
        local okSealed, isSealed = pcall(AreaEggResetWall.IsSealed)
        sealed = okSealed and isSealed == true
    end
    if night or sealed then
        wallOpenSince = nil
    else
        wallOpenSince = wallOpenSince or nowClock
    end
    local wallStableIn = wallOpenSince and math.max(0, 0.5 - (nowClock - wallOpenSince)) or 0.5
    local dayReadyIn = math.max(getDawnReadyIn(), wallStableIn)
    local dayReady = not night and not close and not sealed and dayReadyIn <= 0
    return night, close, seconds, dayReady, dayReadyIn
end

local function isTreadmillUiVisible()
    local visible = false
    pcall(function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local elements = pg and pg:FindFirstChild("Elements")
        local left = elements and elements:FindFirstChild("Left")
        local tools = left and left:FindFirstChild("Tools")
        local doubleSpeed = tools and tools:FindFirstChild("DoubleYourSpeed")
        visible = doubleSpeed ~= nil and doubleSpeed.Visible == true
    end)
    return visible
end

local function treadmillUnderRoot()
    local hrp = getHRP()
    local plots = Workspace:FindFirstChild("Plots")
    if not hrp or not plots then return nil end
    for _, item in ipairs(plots:GetDescendants()) do
        if item:IsA("BasePart") and item.Name == "TreadmillBottom" then
            local localPos = item.CFrame:PointToObjectSpace(hrp.Position)
            if math.abs(localPos.X) <= item.Size.X * 0.5 + 3
                and math.abs(localPos.Z) <= item.Size.Z * 0.5 + 3
                and localPos.Y >= -3
                and localPos.Y <= item.Size.Y * 0.5 + 9
            then
                return item
            end
        end
    end
    return nil
end

local function escapeTreadmill()
    local tm = treadmillUnderRoot()
    local mounted = isTreadmillUiVisible()
    if not mounted and not tm then return true end
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = getHRP()
    if not hum or not hrp then return false end
    hum.Sit = false
    hum.PlatformStand = false
    hum.Jump = true
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
    task.wait(0.15)
    return true
end

local function dropCarriedEgg()
    local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    local dropGui = pgui and pgui:FindFirstChild("DropHeldEgg")
    local btn = dropGui and dropGui:FindFirstChild("Button")
    if btn and dropGui.Enabled and type(firesignal) == "function" then
        pcall(firesignal, btn.Activated)
        task.wait(0.05)
        if not isCarryingEgg() then return true end
    end

    if EggState and type(EggState.DropFieldEgg) == "function" then
        local ok, res = pcall(EggState.DropFieldEgg, "PlayerRequest")
        if ok and res then return true end
        task.wait(0.05)
        if not isCarryingEgg() then return true end
    end

    if _dropRF then
        pcall(function()
            _dropRF:InvokeServer({ Reason = "PlayerRequest" })
        end)
    end
    return not isCarryingEgg()
end

local function getNearbyGuard(myPos, maxDist)
    local closestGuard, closestDist = nil, maxDist or 22
    local function checkGuardModel(g)
        if not g or not g:IsA("Model") then return end
        local hrp = g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart")
        if hrp then
            local dist = (hrp.Position - myPos).Magnitude
            if dist < closestDist then
                closestDist = dist
                closestGuard = g
            end
        end
    end

    local gFolder = Workspace:FindFirstChild("_Guards")
    if gFolder then
        for _, g in ipairs(gFolder:GetChildren()) do
            checkGuardModel(g)
        end
    end

    local guardAreas = (Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Areas") and Workspace.World.Areas:FindFirstChild("GuardAreas"))
        or (Workspace:FindFirstChild("__OBJECTS") and Workspace.__OBJECTS:FindFirstChild("Areas") and Workspace.__OBJECTS.Areas:FindFirstChild("GuardAreas"))
    if guardAreas then
        for _, area in ipairs(guardAreas:GetChildren()) do
            local g = area:FindFirstChild("Guard") or area:FindFirstChild("ForestGuardAuthored")
            if g then
                checkGuardModel(g)
            end
        end
    end

    return closestGuard, closestDist
end

local function matchesEggFilter(egg, filterState)
    if not filterState then return true end
    if filterState.TargetAreas and next(filterState.TargetAreas) ~= nil and not filterState.TargetAreas["All Areas"] then
        local eggArea = egg.AreaId or "Forest"
        if not filterState.TargetAreas[eggArea] then
            return false
        end
    end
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

local lastEggSyncAt = 0
local fieldEggSyncBusy = false
local function syncFieldEggsThrottled()
    if EggState and type(EggState.SyncFieldEggs) == "function" and not fieldEggSyncBusy and (os.clock() - lastEggSyncAt >= 0.8) then
        lastEggSyncAt = os.clock()
        fieldEggSyncBusy = true
        task.spawn(function()
            pcall(EggState.SyncFieldEggs)
            fieldEggSyncBusy = false
        end)
    end
end

local function eggStillAvailable(uid)
    if not uid or not EggState or type(EggState.ReadFieldEggs) ~= "function" then
        return true
    end
    local ok, data = pcall(EggState.ReadFieldEggs)
    if not ok or type(data) ~= "table" then return true end
    local records = type(data.Records) == "table" and data.Records or data
    for _, record in pairs(records) do
        if type(record) == "table" and record.Uid == uid then
            return record.State == "Slot" or record.State == "Dropped"
        end
    end
    return false
end

local function isOwnEgg(uid)
    return false
end

local stealState = nil

local function getGroundEggs(filterState)
    local allMatching = {}
    local reachableMatching = {}
    local hrp = getHRP()
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local origin = hrp and hrp.Position or Vector3.zero
    local walkSpeed = math.max((hum and hum.WalkSpeed) or 16, 16)
    local gx, gz = getGateway()
    local _, _, secsLeft = getCycleState()
    local isLegit = (stealState and stealState.MovementMode == "Legit")

    syncFieldEggsThrottled()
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
            if type(record) == "table"
                and (record.State == "Slot" or record.State == "Dropped")
                and type(record.Uid) == "string"
                and not isOwnEgg(record.Uid)
            then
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
                        AreaId = record.AreaId or "Forest",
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
                        table.insert(allMatching, entry)
                        if isLegit then
                            local gatePos = Vector3.new(gx, pos.Y, gz)
                            local outDist = (origin.X < gx and ((origin - gatePos).Magnitude + (pos - gatePos).Magnitude)) or dist
                            local backDist = (pos - gatePos).Magnitude + 45
                            local estRoundTrip = (outDist + backDist) / walkSpeed + 6
                            if estRoundTrip <= math.max(secsLeft, 18) then
                                table.insert(reachableMatching, entry)
                            end
                        else
                            table.insert(reachableMatching, entry)
                        end
                    end
                end
            end
        end
    elseif slotsFolder then
        for _, model in ipairs(slotsFolder:GetChildren()) do
            if model:IsA("Model") and not isOwnEgg(model.Name) then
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
                        table.insert(allMatching, entry)
                        table.insert(reachableMatching, entry)
                    end
                end
            end
        end
    end

    local list = (isLegit and #reachableMatching > 0) and reachableMatching or allMatching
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
    if EggState and type(EggState.ReadCarryState) == "function" then
        local ok, state = pcall(EggState.ReadCarryState)
        if ok and type(state) == "table" then
            local carrying = state.IsCarrying == true or (state.Uid ~= nil and state.IsCarrying ~= false)
            if carrying then
                return true, state.Uid
            end
            return false, nil
        end
    end
    if ActiveCarryState and ActiveCarryState.IsCarrying then
        return true, ActiveCarryState.Uid
    end
    return false, nil
end

local function getInventoryCount()
    local saveFn = SaveModule and (SaveModule.Peek or SaveModule.Get)
    if type(saveFn) ~= "function" then return -1 end
    local ok, save = pcall(saveFn)
    local inv = ok and type(save) == "table" and save.EggInventory
    if type(inv) ~= "table" then return -1 end
    local c = 0
    for _ in pairs(inv) do c = c + 1 end
    return c
end

local function getOwnedEggRecords()
    if EggState and type(EggState.SyncOwnedEggs) == "function" then
        pcall(EggState.SyncOwnedEggs)
    end
    if EggState and type(EggState.ReadOwnerEggs) == "function" then
        local ok, recs = pcall(EggState.ReadOwnerEggs, LocalPlayer.UserId)
        if ok and type(recs) == "table" and next(recs) ~= nil then
            return recs
        end
    end
    local saveFn = SaveModule and (SaveModule.Peek or SaveModule.Get)
    if type(saveFn) == "function" then
        local ok, save = pcall(saveFn)
        if ok and type(save) == "table" and type(save.EggInventory) == "table" then
            return save.EggInventory
        end
    end
    if EggState and type(EggState.ReadOwnedEggs) == "function" then
        local ok, owned = pcall(EggState.ReadOwnedEggs)
        if ok and type(owned) == "table" then
            return type(owned.Records) == "table" and owned.Records or owned
        end
    end
    return {}
end

local function computePlotPlacementSlots(records)
    local info = getLocalPlotInfo()
    local plot = (info and info.PlotFolder) or getLocalPlot()
    local petArea = (info and info.PetArea) or (plot and plot:FindFirstChild("ToUpdate") and plot.ToUpdate:FindFirstChild("PetArea"))
    local centerPoint = (info and info.CenterPoint) or (plot and plot:FindFirstChild("CenterPoint"))
    if not petArea or not centerPoint then return {} end

    local occupied = {}
    for _, rec in pairs(records or {}) do
        local placement = type(rec) == "table" and rec.Placement
        local cf = type(placement) == "table" and placement.LocalCFrame
        if typeof(cf) == "CFrame" then
            table.insert(occupied, cf.Position)
        end
    end

    local result = {}
    local size = petArea.Size
    for x = -size.X * 0.5 + 5, size.X * 0.5 - 5, 7 do
        for z = -size.Z * 0.5 + 5, size.Z * 0.5 - 5, 7 do
            local worldPos = petArea.CFrame:PointToWorldSpace(Vector3.new(x, 1, z))
            local localCF = centerPoint.CFrame:ToObjectSpace(CFrame.new(worldPos))
            local free = true
            for _, pos in ipairs(occupied) do
                if (pos - localCF.Position).Magnitude < 3 then
                    free = false
                    break
                end
            end
            if free then
                table.insert(result, localCF)
            end
        end
    end
    return result
end


local function releaseAllMovementKeys()
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = getHRP()
    if hum and hrp then
        pcall(function() hum:MoveTo(hrp.Position) end)
    end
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
end

local lastSlowToggleCall = 0
local function unthrottleGameSpeed()
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local natSpeed = getNaturalWalkSpeed()
    if hum and (hum.WalkSpeed or 16) < natSpeed then
        hum.WalkSpeed = natSpeed
    end
    if slowToggleRF and (os.clock() - lastSlowToggleCall >= 15) then
        lastSlowToggleCall = os.clock()
        task.spawn(function()
            pcall(function() slowToggleRF:InvokeServer(false) end)
        end)
    end
end
local function findEggProximityPrompt(egg)
    if not egg or not egg.Position then return nil end
    local hrp = getHRP()
    if not hrp then return nil end
    local eggPos = egg.Position
    if (hrp.Position - eggPos).Magnitude > 24 then
        return nil
    end

    local smartPart = Workspace:FindFirstChild("SmartPromptPart")
    if smartPart and smartPart:IsA("BasePart") then
        local pp = smartPart:FindFirstChild("CarryAreaEgg")
        if pp and pp:IsA("ProximityPrompt") then
            pcall(function() smartPart.CFrame = hrp.CFrame end)
            return pp
        end
    end

    local bestPrompt, bestDist = nil, 24
    for _, child in ipairs(Workspace:GetChildren()) do
        if child.Name == "SmartPromptPart" and child:IsA("BasePart") then
            local distToEgg = (child.Position - eggPos).Magnitude
            local distToMe = (child.Position - hrp.Position).Magnitude
            if distToEgg < bestDist or distToMe <= 16 then
                local pp = child:FindFirstChild("CarryAreaEgg")
                if pp and pp:IsA("ProximityPrompt") then
                    pcall(function() child.CFrame = hrp.CFrame end)
                    bestDist = distToEgg
                    bestPrompt = pp
                end
            end
        end
    end
    return bestPrompt
end

local function fireEggProximityPrompt(egg)
    if not egg or not egg.Position then return false end
    local hrp = getHRP()
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp then return false end
    local dist = (hrp.Position - egg.Position).Magnitude
    if dist > 20 then
        return false
    end

    local flatToEgg = Vector3.new(egg.Position.X - hrp.Position.X, 0, egg.Position.Z - hrp.Position.Z)
    if flatToEgg.Magnitude <= 4.5 then
        if hum then
            pcall(function() hum:MoveTo(hrp.Position) end)
        end
        hrp.AssemblyLinearVelocity = Vector3.new(0, hrp.AssemblyLinearVelocity.Y, 0)
    elseif hum and flatToEgg.Magnitude > 0.05 then
        pcall(function() hum:MoveTo(egg.Position) end)
    end

    local prompt = findEggProximityPrompt(egg)
    if prompt and type(fireproximityprompt) == "function" then
        pcall(function() prompt.Enabled = true end)
        pcall(function() prompt.RequiresLineOfSight = false end)
        pcall(function() prompt.MaxActivationDistance = 50 end)
        if type(setproximitypromptduration) == "function" then
            pcall(setproximitypromptduration, prompt, 0)
        else
            pcall(function() prompt.HoldDuration = 0 end)
        end
        for _ = 1, 4 do
            pcall(fireproximityprompt, prompt, 0)
            pcall(fireproximityprompt, prompt)
        end
    end

    if EggState and type(EggState.CarryFieldEgg) == "function" then
        task.spawn(function()
            pcall(EggState.CarryFieldEgg, egg.Uid, egg.SlotKey)
        end)
    end
    if carryRF then
        task.spawn(function()
            pcall(function()
                carryRF:InvokeServer({ Uid = egg.Uid, FirstAreaSlotKey = egg.SlotKey })
            end)
        end)
    end
    return isCarryingEgg()
end

pcall(function()
    game:GetService("ProximityPromptService").PromptButtonHoldBegan:Connect(function(prompt)
        if prompt and prompt.Name == "CarryAreaEgg" and type(fireproximityprompt) == "function" then
            pcall(function()
                if type(setproximitypromptduration) == "function" then
                    setproximitypromptduration(prompt, 0)
                else
                    prompt.HoldDuration = 0
                end
            end)
            pcall(fireproximityprompt, prompt, 0)
            pcall(fireproximityprompt, prompt)
        end
    end)
end)

local PathfindingService = game:GetService("PathfindingService")

local function hasLineOfSight(fromPos, toPos, char)
    local diff = toPos - fromPos
    local dist = diff.Magnitude
    if dist < 3 then return true end
    local origin = fromPos + Vector3.new(0, 2.5, 0)
    local dir = diff.Unit * math.max(0.1, dist - 1.2)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local filterList = {}
    if char then table.insert(filterList, char) end
    local slotsFolder = Workspace:FindFirstChild("AreaEggSlotsClient")
    if slotsFolder then table.insert(filterList, slotsFolder) end
    local guards = Workspace:FindFirstChild("_Guards")
    if guards then table.insert(filterList, guards) end
    params.FilterDescendantsInstances = filterList
    params.IgnoreWater = true

    local hit = Workspace:Raycast(origin, dir, params)
    if not hit then return true end
    if hit.Instance and (not hit.Instance.CanCollide or hit.Instance.Transparency > 0.8) then
        return true
    end
    return false
end

local function pathfindSegment(targetPos, stopDistance, timeout, shouldAbort)
    stopDistance = stopDistance or 4.5
    local char = getChar()
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = getHRP()
    if not hum or not hrp then return false end

    local startDist = Vector3.new(targetPos.X - hrp.Position.X, 0, targetPos.Z - hrp.Position.Z).Magnitude
    if startDist <= stopDistance then
        return true
    end

    local walkSpeed = math.max(hum.WalkSpeed or 16, 16)
    timeout = timeout or math.max(10, (startDist / walkSpeed) * 2.5 + 5)

    local path = PathfindingService:CreatePath({
        AgentRadius = 2.2,
        AgentHeight = 5.0,
        AgentCanJump = true,
        AgentCanClimb = false,
        WaypointSpacing = 10,
    })

    local ok = pcall(function()
        path:ComputeAsync(hrp.Position, targetPos)
    end)

    local waypoints = {}
    if ok and path.Status == Enum.PathStatus.Success then
        waypoints = path:GetWaypoints()
    else
        local steps = math.max(1, math.ceil(startDist / 30))
        for s = 1, steps do
            local p = hrp.Position:Lerp(targetPos, s / steps)
            table.insert(waypoints, { Position = p, Action = Enum.PathWaypointAction.Walk })
        end
    end

    local startTime = os.clock()
    local totalWp = #waypoints
    local wpIdx = (totalWp >= 2) and 2 or 1
    local lastProgressTime = os.clock()
    local lastProgressPos = hrp.Position
    local lastMoveToTime = 0

    while ScriptRunning and wpIdx <= totalWp do
        if shouldAbort and shouldAbort() then
            local stopHRP = getHRP()
            local curChar = getChar()
            local curHum = curChar and curChar:FindFirstChildOfClass("Humanoid")
            if stopHRP and curHum then
                pcall(function() curHum:MoveTo(stopHRP.Position) end)
            end
            return false
        end

        if os.clock() - startTime > timeout then break end

        local curChar = getChar()
        hum = curChar and curChar:FindFirstChildOfClass("Humanoid")
        local curHRP = getHRP()
        if not hum or not curHRP then return false end

        hum.Sit = false
        hum.PlatformStand = false
        local natWs = getNaturalWalkSpeed()
        if (hum.WalkSpeed or 16) < natWs then
            hum.WalkSpeed = natWs
        end

        local curPos = curHRP.Position
        local distToFinal = Vector3.new(targetPos.X - curPos.X, 0, targetPos.Z - curPos.Z).Magnitude
        if distToFinal <= stopDistance then
            pcall(function() hum:MoveTo(curPos) end)
            return true
        end

        while wpIdx < totalWp do
            local skip2 = math.min(wpIdx + 2, totalWp)
            if skip2 > wpIdx and hasLineOfSight(curPos, waypoints[skip2].Position, curChar) then
                wpIdx = skip2
            elseif wpIdx + 1 <= totalWp and hasLineOfSight(curPos, waypoints[wpIdx + 1].Position, curChar) then
                wpIdx = wpIdx + 1
            else
                break
            end
        end

        local currentWp = waypoints[wpIdx]
        local wpPos = currentWp.Position
        local isLast = (wpIdx == totalWp)
        local curSpeed = math.max(hum.WalkSpeed or 16, 16)
        local reachRadius = isLast and stopDistance or math.clamp(curSpeed * 0.075, 4.0, 14.0)
        local flatDist = Vector3.new(wpPos.X - curPos.X, 0, wpPos.Z - curPos.Z).Magnitude

        if flatDist <= reachRadius then
            wpIdx = wpIdx + 1
        else
            if currentWp.Action == Enum.PathWaypointAction.Jump then
                hum.Jump = true
            end

            if os.clock() - lastMoveToTime >= 0.15 then
                lastMoveToTime = os.clock()
                hum:MoveTo(wpPos)
            end

            local elapsedSinceProgress = os.clock() - lastProgressTime
            if elapsedSinceProgress >= 0.35 then
                local deltaDist = (curPos - lastProgressPos).Magnitude
                if deltaDist < 1.2 then
                    escapeTreadmill()
                    hum.Jump = true
                    local moveDir = (wpPos - curPos)
                    if moveDir.Magnitude > 0.1 then
                        local perp = Vector3.new(-moveDir.Z, 0, moveDir.X).Unit * 4
                        hum:MoveTo(curPos + perp)
                    else
                        hum:MoveTo(wpPos)
                    end
                    if elapsedSinceProgress >= 1.2 then
                        wpIdx = wpIdx + 1
                        lastProgressTime = os.clock()
                        lastProgressPos = curPos
                    end
                else
                    lastProgressTime = os.clock()
                    lastProgressPos = curPos
                end
            end
        end

        RunService.Heartbeat:Wait()
    end

    local finalHRP = getHRP()
    if hum and finalHRP then
        pcall(function() hum:MoveTo(finalHRP.Position) end)
    end
    if not finalHRP then return false end
    local finalDist = Vector3.new(targetPos.X - finalHRP.Position.X, 0, targetPos.Z - finalHRP.Position.Z).Magnitude
    return finalDist <= stopDistance + 4.5
end

local function buildMacroCheckpoints(fromPos, targetPos)
    local gx, gz, gy = getGateway()
    gy = gy or 68.5
    local checkpoints = {}
    local inSafe = fromPos.X < (gx - 5)
    local targetInSafe = targetPos.X < (gx - 5)

    local function appendChunked(startPt, endPt)
        local delta = endPt - startPt
        local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
        local maxChunk = 120
        if flatDist > maxChunk then
            local steps = math.ceil(flatDist / maxChunk)
            for s = 1, steps - 1 do
                local alpha = s / steps
                local midPos = startPt:Lerp(endPt, alpha)
                table.insert(checkpoints, midPos)
            end
        end
        table.insert(checkpoints, endPt)
    end

    if inSafe and not targetInSafe then
        local safeApproach = Vector3.new(530, gy, gz)
        local gateCenter = Vector3.new(gx, gy, gz)
        local arenaExit = Vector3.new(570, gy, gz)

        if fromPos.X < 525 then
            table.insert(checkpoints, safeApproach)
        end
        table.insert(checkpoints, gateCenter)
        table.insert(checkpoints, arenaExit)
        appendChunked(arenaExit, targetPos)
    elseif not inSafe and targetInSafe then
        local arenaApproach = Vector3.new(570, gy, gz)
        local gateCenter = Vector3.new(gx, gy, gz)
        local safeExit = Vector3.new(530, gy, gz)
        local safePoint = getSafePoint()

        appendChunked(fromPos, arenaApproach)
        table.insert(checkpoints, gateCenter)
        table.insert(checkpoints, safeExit)
        table.insert(checkpoints, safePoint)
        if (targetPos - safePoint).Magnitude > 8 then
            appendChunked(safePoint, targetPos)
        end
    else
        appendChunked(fromPos, targetPos)
    end

    return checkpoints
end

local function pathfindTo(targetPos, stopDistance, timeout, shouldAbort)
    stopDistance = stopDistance or 4.5
    local hrp = getHRP()
    if not hrp then return false end
    escapeTreadmill()

    local checkpoints = buildMacroCheckpoints(hrp.Position, targetPos)
    for idx, cp in ipairs(checkpoints) do
        if not ScriptRunning then return false end
        if shouldAbort and shouldAbort() then return false end
        local isFinal = (idx == #checkpoints)
        local segStop = isFinal and stopDistance or 6.0
        local ok = pathfindSegment(cp, segStop, timeout, shouldAbort)
        if not ok and isFinal then
            local curHRP = getHRP()
            if not curHRP or Vector3.new(targetPos.X - curHRP.Position.X, 0, targetPos.Z - curHRP.Position.Z).Magnitude > stopDistance + 4.5 then
                return false
            end
        end
    end

    local finalHRP = getHRP()
    return finalHRP ~= nil and Vector3.new(targetPos.X - finalHRP.Position.X, 0, targetPos.Z - finalHRP.Position.Z).Magnitude <= stopDistance + 4.5
end

local function routeToLegit(targetPos, checkGuard, eggUid, slotKey, requireCarry, isenabledFn)
    if not ScriptRunning then return false end
    local gx = getGateway()
    local safePos = getSafePoint()

    local function shouldAbort()
        if not ScriptRunning then return true end
        if isenabledFn and not isenabledFn() and not requireCarry then return true end
        if requireCarry == false then
            local night, resetSoon, _, dayReady = refreshCycleState()
            if night or resetSoon or not dayReady then
                return true
            end
            if isCarryingEgg() then
                return true
            end
            if eggUid and not eggStillAvailable(eggUid) then
                return true
            end
        elseif requireCarry == true then
            if isCarryingEgg() then
                local hrp = getHRP()
                local curState = LhEnv.LH_SAE_StealState
                if hrp and curState and curState.GuardAutoDrop then
                    local maxDist = curState.GuardDropDistance or 22
                    local guard, dist = getNearbyGuard(hrp.Position, maxDist)
                    if guard and dist <= maxDist then
                        dropCarriedEgg()
                        task.wait(0.35)
                        if eggUid then
                            local reGrabDeadline = os.clock() + 2.5
                            while not isCarryingEgg() and os.clock() < reGrabDeadline and ScriptRunning do
                                local gNow, dNow = getNearbyGuard(hrp.Position, maxDist)
                                if not gNow or dNow > 14 then
                                    if EggState and type(EggState.CarryFieldEgg) == "function" then
                                        pcall(EggState.CarryFieldEgg, eggUid, slotKey)
                                    elseif carryRF then
                                        pcall(function() carryRF:InvokeServer({ Uid = eggUid, FirstAreaSlotKey = slotKey }) end)
                                    end
                                end
                                task.wait(0.08)
                            end
                        end
                    end
                end
            else
                local hrp = getHRP()
                if hrp and hrp.Position.X > (gx - 6) and (hrp.Position - safePos).Magnitude > 42 then
                    if eggUid then
                        if EggState and type(EggState.CarryFieldEgg) == "function" then
                            pcall(EggState.CarryFieldEgg, eggUid, slotKey)
                        elseif carryRF then
                            pcall(function() carryRF:InvokeServer({ Uid = eggUid, FirstAreaSlotKey = slotKey }) end)
                        end
                    end
                    if not isCarryingEgg() then
                        return true
                    end
                end
            end
        end
        return false
    end

    local stopDist = (requireCarry == false) and 3.0 or 4.5
    return pathfindTo(targetPos, stopDist, nil, shouldAbort)
end


do
    local ActiveCarriedSlotKey = nil
    local carryConn = nil
    stealState = {
        Enabled = false,
        LoopDelay = 0.5,
        MovementMode = "Fast Glide (Safezone)",
        GlideSpeed = 160,
        TweenSpeed = 160,
        TargetAreas = { ["All Areas"] = true },
        TargetEggRarities = { ["All Rarities"] = true },
        TargetEggTypes = { ["All Eggs"] = true },
        SortOrder = "Rarest First",
        WeightCondition = "Any Weight",
        TargetWeight = 1.0,
        GuardAutoDrop = true,
        GuardDropDistance = 22,
        PingAutoDrop = false,
        PingDropThreshold = 250,
        LastPingDropTime = 0,
        AutoPlace = false,
        AutoHatch = false,
        EggsStolen = 0,
        EggsPlaced = 0,
        EggsHatched = 0,
    }
    LhEnv.LH_SAE_StealState = stealState

    if EggState and EggState.CarryChanged and type(EggState.CarryChanged.Connect) == "function" then
        pcall(function()
            carryConn = EggState.CarryChanged:Connect(function(state)
                if type(state) == "table" then
                    local nowCarrying = state.IsCarrying == true or (state.Uid ~= nil and state.IsCarrying ~= false)
                    ActiveCarryState.IsCarrying = nowCarrying
                    ActiveCarryState.Uid = nowCarrying and state.Uid or nil
                    if nowCarrying and type(state.Uid) == "string" then
                        ActiveCarriedUid = state.Uid
                    end
                else
                    ActiveCarryState.IsCarrying = state == true
                    if not ActiveCarryState.IsCarrying then
                        ActiveCarryState.Uid = nil
                    end
                end
            end)
        end)
    end

    local stealSection = MainTab:Section({ Title = "Auto Steal Eggs", Icon = "egg", Box = true, BoxBorder = true, Opened = true })

    local stealStatusPara = stealSection:Paragraph({
        Title = "Status",
        Desc = "Idle — toggle to begin stealing eggs.",
        Image = "egg",
        ImageSize = 28,
    })

    local function setStatus(text)
        stealState.Status = text
        pcall(function() stealStatusPara:SetDesc(text) end)
    end

    local placeStatusPara = nil
    local hatchStatusPara = nil
    local fastGlideTo = nil
    local safeTeleportTo = nil

    local function placeOwnedEggsOnPlot()
        local records = getOwnedEggRecords()
        local unplacedUids = {}
        for uid, rec in pairs(records) do
            if type(uid) == "string" and type(rec) == "table" and rec.Placement == nil then
                table.insert(unplacedUids, uid)
            end
        end
        if #unplacedUids == 0 then return 0 end

        local plotPos = getPlotTargetPos()
        local hrp = getHRP()
        local char = LocalPlayer.Character
        if hrp and (hrp.Position - plotPos).Magnitude > 26 then
            if stealState.MovementMode == "Teleport Drop Bypass" and char then
                if type(safeTeleportTo) == "function" then
                    safeTeleportTo(plotPos + Vector3.new(0, 2, 0))
                else
                    char:PivotTo(CFrame.new(plotPos + Vector3.new(0, 2, 0)))
                end
            elseif stealState.MovementMode == "Fast Glide (Safezone)" and type(fastGlideTo) == "function" then
                fastGlideTo(plotPos, stealState.GlideSpeed)
            else
                pathfindTo(plotPos, 5, 25)
            end
        end

        local slots = computePlotPlacementSlots(records)
        local placedCount = 0
        for _, uid in ipairs(unplacedUids) do
            if not ScriptRunning then break end
            if #slots == 0 then break end
            if EggState and type(EggState.WearEggTool) == "function" then
                pcall(EggState.WearEggTool, uid)
                task.wait(0.1)
            end
            local placedThis = false
            for idx, localCF in ipairs(slots) do
                local ok, accepted = false, false
                if EggState and type(EggState.PlantEgg) == "function" then
                    ok, accepted = pcall(EggState.PlantEgg, uid, localCF)
                elseif placeRF then
                    ok, accepted = pcall(function()
                        return placeRF:InvokeServer({ Uid = uid, LocalCFrame = localCF })
                    end)
                end
                if ok and accepted == true then
                    table.remove(slots, idx)
                    placedCount = placedCount + 1
                    stealState.EggsPlaced = stealState.EggsPlaced + 1
                    placedThis = true
                    break
                end
            end
            if not placedThis then break end
            task.wait(0.08)
        end
        if EggState and type(EggState.DoffEggTool) == "function" then
            pcall(EggState.DoffEggTool)
        end
        if placedCount > 0 and placeStatusPara then
            pcall(function()
                placeStatusPara:SetDesc(string.format("Eggs placed this session: %d", stealState.EggsPlaced))
            end)
        end
        return placedCount
    end

    local function hatchReadyPlotEggs()
        local records = getOwnedEggRecords()
        local hatchedCount = 0
        for uid, rec in pairs(records) do
            if not ScriptRunning then break end
            if type(uid) == "string" and type(rec) == "table" and rec.Placement ~= nil then
                local ready = true
                if EggState and type(EggState.IsReadyToHatch) == "function" then
                    local okReady, isReady = pcall(EggState.IsReadyToHatch, uid)
                    ready = okReady and isReady == true
                end
                if ready then
                    if EggState and type(EggState.BeginHatch) == "function" and type(EggState.FinishHatch) == "function" then
                        local okB, began = pcall(EggState.BeginHatch, uid)
                        if okB and began == true then
                            local okF, fin = pcall(EggState.FinishHatch, uid)
                            if okF and fin == true then
                                hatchedCount = hatchedCount + 1
                                stealState.EggsHatched = stealState.EggsHatched + 1
                            end
                        end
                    elseif hatchRF and completeHatchRF then
                        pcall(function()
                            hatchRF:InvokeServer(tostring(uid))
                            task.wait(0.08)
                            completeHatchRF:InvokeServer(tostring(uid))
                            hatchedCount = hatchedCount + 1
                            stealState.EggsHatched = stealState.EggsHatched + 1
                        end)
                    end
                    task.wait(0.08)
                end
            end
        end
        if hatchedCount > 0 and hatchStatusPara then
            pcall(function()
                hatchStatusPara:SetDesc(string.format("Hatched %d egg(s) this session.", stealState.EggsHatched))
            end)
        end
        return hatchedCount
    end

    local function getAdaptiveSpeed(requested)
        local req = tonumber(requested or (stealState and (stealState.GlideSpeed or stealState.TweenSpeed)))
        if stealState and stealState.MovementMode == "Legit" then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local curWS = (hum and hum.WalkSpeed) or 16
            local maxLegal = math.max(curWS, 16) * 1.24 + 5.5
            return math.min(req or maxLegal, maxLegal)
        end
        return math.clamp(req or 220, 40, 500)
    end

    local groundRayParams = RaycastParams.new()
    groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
    groundRayParams.IgnoreWater = true

    fastGlideTo = function(targetPos, speed, shouldAbort)
        local hrp = getHRP()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then return false end

        local effectiveSpeed = getAdaptiveSpeed(speed)
        local startPos = hrp.Position
        local delta = targetPos - startPos
        local dist = delta.Magnitude
        if dist <= 3.5 then return true end

        local flat = Vector3.new(delta.X, 0, delta.Z)
        local flatDist = flat.Magnitude
        local flatDir = flatDist > 0.01 and flat.Unit or Vector3.new(0, 0, 1)

        pcall(function() hrp:SetAttribute("KillPartIgnore", true) end)

        local filterList = {}
        if char then table.insert(filterList, char) end
        local eggsFolder = Workspace:FindFirstChild("AreaEggSlotsClient")
        if eggsFolder then table.insert(filterList, eggsFolder) end
        groundRayParams.FilterDescendantsInstances = filterList

        local noclipConn = RunService.Stepped:Connect(function()
            local c = LocalPlayer.Character
            if c then
                for _, part in ipairs(c:GetDescendants()) do
                    if part:IsA("BasePart") then
                        part.CanCollide = false
                        part.CanTouch = false
                    end
                end
            end
        end)

        local oldRotate = hum.AutoRotate
        local oldWalkSpeed = hum.WalkSpeed
        hum.Sit = false
        hum.PlatformStand = true
        hum.AutoRotate = false
        hum.WalkSpeed = 16

        local startTime = os.clock()
        local estDuration = dist / effectiveSpeed
        local deadline = startTime + estDuration + 3.0

        local completed = false
        local hbConn = RunService.Heartbeat:Connect(function(dt)
            if not ScriptRunning or (shouldAbort and shouldAbort()) then
                completed = true
                return
            end
            local curHRP = getHRP()
            if not curHRP then
                completed = true
                return
            end
            local curDist = (targetPos - curHRP.Position).Magnitude
            if curDist <= 3.5 or os.clock() >= deadline then
                completed = true
                return
            end

            if stealState and stealState.GuardAutoDrop and isCarryingEgg() then
                local maxDist = stealState.GuardDropDistance or 22
                local guard, guardDist = getNearbyGuard(curHRP.Position, maxDist)
                if guard and guardDist <= maxDist then
                    dropCarriedEgg()
                    setStatus(string.format("Guard within %.0f studs! Dropped egg during glide.", guardDist))
                end
            end

            local liveSpeed = getAdaptiveSpeed(speed)
            local step = math.min(liveSpeed * dt, curDist)

            local curPos = curHRP.Position
            local nextH = curPos + Vector3.new(flatDir.X * step, 0, flatDir.Z * step)

            local rayOrigin = Vector3.new(nextH.X, 75.0, nextH.Z)
            local groundRay = Workspace:Raycast(rayOrigin, Vector3.new(0, -25.0, 0), groundRayParams)
            local floorY = groundRay and groundRay.Position.Y or (targetPos.Y - 2.85)
            local desiredY = math.clamp(floorY + 2.85, 67.5, 200)

            local nextPos = Vector3.new(nextH.X, desiredY, nextH.Z)
            curHRP.CFrame = CFrame.lookAt(nextPos, nextPos + flatDir)
            curHRP.AssemblyLinearVelocity = Vector3.new(flatDir.X * liveSpeed, 0, flatDir.Z * liveSpeed)
            curHRP.AssemblyAngularVelocity = Vector3.zero
        end)

        while not completed and os.clock() < deadline and ScriptRunning do
            if shouldAbort and shouldAbort() then break end
            task.wait(0.02)
        end

        if hbConn then pcall(function() hbConn:Disconnect() end) end
        if noclipConn then pcall(function() noclipConn:Disconnect() end) end

        if hum and hum.Parent then
            hum.PlatformStand = false
            hum.AutoRotate = oldRotate
            hum.WalkSpeed = oldWalkSpeed or 16
        end
        local finalHRP = getHRP()
        if finalHRP then
            finalHRP.AssemblyLinearVelocity = Vector3.zero
            finalHRP.AssemblyAngularVelocity = Vector3.zero
            return (finalHRP.Position - targetPos).Magnitude <= 10.0
        end
        return false
    end

    local function clearRagdollPhysics()
        local char = LocalPlayer.Character
        if not char then return end
        if RagdollJointsModule and type(RagdollJointsModule.Release) == "function" then
            pcall(RagdollJointsModule.Release, char)
        end
        if RagdollModule and type(RagdollModule.ClearClientRagdoll) == "function" then
            pcall(RagdollModule.ClearClientRagdoll, char)
        end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                p.AssemblyLinearVelocity = Vector3.zero
                p.AssemblyAngularVelocity = Vector3.zero
            elseif p:IsA("Motor6D") then
                p.Enabled = true
            elseif p:GetAttribute("RagdollConstraint") or p:GetAttribute("RagdollAttachment")
                or p.Name:find("RagdollConstraint") or p.Name:find("RagdollAttachment") then
                pcall(function() p:Destroy() end)
            end
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
            hum.Sit = false
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
        end
    end

    safeTeleportTo = function(targetPos)
        local char = LocalPlayer.Character
        local hrp = getHRP()
        if not char or not hrp then return false end

        local targetY = math.clamp(targetPos.Y, 67.5, 200)
        local safePos = Vector3.new(targetPos.X, targetY, targetPos.Z)

        pcall(function() Workspace:SetAttribute("ClientObbyAntiTp", false) end)
        pcall(function() hrp:SetAttribute("KillPartIgnore", true) end)
        pcall(function() hrp.RootPriority = 127 end)

        local restoredCollide = {}
        pcall(function()
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part ~= hrp and part.CanCollide then
                    part.CanCollide = false
                    table.insert(restoredCollide, part)
                end
            end
        end)

        local disabledConns = {}
        if type(getconnections) == "function" then
            local okConns, conns = pcall(getconnections, RunService.Heartbeat)
            if okConns and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    if conn.Enabled and not conn.ForeignState then
                        pcall(function()
                            conn:Disable()
                            table.insert(disabledConns, conn)
                        end)
                    end
                end
            end
        end

        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero

        char:PivotTo(CFrame.new(safePos))
        clearRagdollPhysics()

        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero

        RunService.Heartbeat:Wait()

        for _, conn in ipairs(disabledConns) do
            pcall(function() conn:Enable() end)
        end

        for _, part in ipairs(restoredCollide) do
            pcall(function() part.CanCollide = true end)
        end

        return true
    end


    local function getCurrentPingMs()
        local ok, pingVal = pcall(function()
            return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
        end)
        if ok and type(pingVal) == "number" and pingVal > 0 then
            return pingVal
        end
        local okNet, netPing = pcall(function()
            return LocalPlayer:GetNetworkPing()
        end)
        if okNet and type(netPing) == "number" and netPing > 0 then
            return netPing * 1000
        end
        return 0
    end

    local function getPingDelay()
        local pingMs = getCurrentPingMs()
        if pingMs > 0 then
            return math.clamp(pingMs / 1000, 0.03, 0.35)
        end
        return 0.05
    end

    local function executeDropBypass(targetUid, targetSlotKey, checkDeposited)
        local char = LocalPlayer.Character
        local hrp = getHRP()
        if not char or not hrp then return false end

        local gx, gz, gy = getGateway()
        gy = gy or 68.5
        local dropPos = Vector3.new(gx + 12, gy, gz)

        if hrp.Position.X < (gx - 2) then
            return true
        end

        setStatus("Teleporting to boundary drop point...")
        if type(safeTeleportTo) == "function" then
            safeTeleportTo(dropPos)
        else
            char:PivotTo(CFrame.new(dropPos))
            clearRagdollPhysics()
            if hrp then
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end
        end

        local pingDelay = getPingDelay()
        task.wait(math.clamp(pingDelay * 2.0, 0.22, 0.50))
        RunService.Heartbeat:Wait()

        local checkHRP = getHRP()
        if checkHRP and (checkHRP.Position - dropPos).Magnitude > 6 then
            if type(safeTeleportTo) == "function" then
                safeTeleportTo(dropPos)
            else
                char:PivotTo(CFrame.new(dropPos))
                clearRagdollPhysics()
            end
            task.wait(0.1)
        end

        if not isCarryingEgg() then
            return true
        end

        setStatus("Dropping egg outside area...")
        local dropDeadline = os.clock() + 2.5
        while isCarryingEgg() and os.clock() < dropDeadline and ScriptRunning do
            dropCarriedEgg()
            task.wait(0.12)
        end
        clearRagdollPhysics()

        if isCarryingEgg() then
            setStatus("Failed to drop egg at boundary (aborted)")
            return false
        end

        task.wait(math.clamp(pingDelay * 1.5, 0.15, 0.35))

        setStatus("Re-acquiring dropped egg...")
        local regrabEgg = nil
        local findDeadline = os.clock() + 3.0
        while not regrabEgg and os.clock() < findDeadline and ScriptRunning do
            local eggs = getGroundEggs(nil)
            local best, bestD = nil, math.huge
            for _, egg in ipairs(eggs) do
                local d = (egg.Position - dropPos).Magnitude
                if d < 25 then
                    if targetUid and egg.Uid == targetUid then
                        best = egg
                        bestD = d
                        break
                    elseif d < bestD then
                        best = egg
                        bestD = d
                    end
                end
            end
            regrabEgg = best
            if not regrabEgg then
                task.wait(0.05)
            end
        end

        if not regrabEgg or (regrabEgg.Position - dropPos).Magnitude >= 25 then
            setStatus("Dropped egg not found near boundary (aborted)")
            ActiveCarryState.IsCarrying = false
            ActiveCarryState.Uid = nil
            return false
        end

        local grabDeadline = os.clock() + 3.0
        local lastFire = 0
        while not isCarryingEgg() and os.clock() < grabDeadline and ScriptRunning do
            if (regrabEgg.Position - dropPos).Magnitude >= 25 then
                setStatus("Egg moved outside boundary range (aborted)")
                return false
            end
            if os.clock() - lastFire >= 0.05 then
                lastFire = os.clock()
                local curHRP = getHRP()
                if curHRP and (curHRP.Position - regrabEgg.Position).Magnitude > 6 and LocalPlayer.Character then
                    if type(safeTeleportTo) == "function" then
                        safeTeleportTo(regrabEgg.Position + Vector3.new(0, 1.8, 0))
                    else
                        LocalPlayer.Character:PivotTo(CFrame.new(regrabEgg.Position + Vector3.new(0, 1.8, 0)))
                        clearRagdollPhysics()
                    end
                end
                fireEggProximityPrompt(regrabEgg)
            end
            task.wait(0.02)
        end

        if not isCarryingEgg() then
            setStatus("Failed to re-grab egg at boundary")
            return false
        end

        ActiveCarriedUid = regrabEgg.Uid or targetUid
        ActiveCarriedSlotKey = regrabEgg.SlotKey or targetSlotKey

        task.wait(0.05)

        local curHRP = getHRP()
        if curHRP and (curHRP.Position - dropPos).Magnitude > 30 then
            setStatus("Player too far from boundary after grab (aborted)")
            return false
        end

        setStatus("Tweening past safe zone...")
        local safeGatePos = Vector3.new(gx - 10, gy, gz)
        local glideSpd = tonumber(stealState.GlideSpeed or stealState.TweenSpeed) or 220
        if type(fastGlideTo) == "function" then
            fastGlideTo(safeGatePos, glideSpd, checkDeposited)
        else
            char = LocalPlayer.Character
            if char then
                char:PivotTo(CFrame.new(safeGatePos))
            end
        end
        clearRagdollPhysics()

        return true
    end

    local function returnCarriedEggToSafezone(carriedEgg)
        local invBefore = getInventoryCount()
        local safePos = getSafePoint()
        local gx, gz, gy = getGateway()
        gy = gy or 68.5
        local hrp = getHRP()
        if not hrp then return false end

        local glideSpd = tonumber(stealState.GlideSpeed or stealState.TweenSpeed) or 200
        setStatus("Returning egg to safe zone...")

        local function checkDeposited()
            local nowInv = getInventoryCount()
            local curHRP = getHRP()
            if invBefore >= 0 and nowInv > invBefore then return true end
            if not isCarryingEgg() and curHRP and curHRP.Position.X <= (gx - 2) then return true end
            return false
        end

        if stealState.MovementMode == "Legit" then
            routeToLegit(safePos, false, ActiveCarriedUid, ActiveCarriedSlotKey, true, checkDeposited)
        elseif stealState.MovementMode == "Teleport Drop Bypass" then
            local char = LocalPlayer.Character
            if char and hrp then
                if hrp.Position.X > (gx - 2) then
                    local okBypass = executeDropBypass(ActiveCarriedUid or (carriedEgg and carriedEgg.Uid), ActiveCarriedSlotKey or (carriedEgg and carriedEgg.SlotKey), checkDeposited)
                    if not okBypass then
                        return false
                    end
                end
                if not checkDeposited() then
                    local safeGatePos = Vector3.new(gx - 10, gy, gz)
                    if type(fastGlideTo) == "function" then
                        fastGlideTo(safeGatePos, glideSpd, checkDeposited)
                    elseif type(safeTeleportTo) == "function" then
                        safeTeleportTo(safeGatePos)
                        task.wait(0.05)
                    else
                        char:PivotTo(CFrame.new(safeGatePos))
                        task.wait(0.05)
                    end
                end
                if not checkDeposited() then
                    local plotPos = getPlotTargetPos()
                    if type(fastGlideTo) == "function" then
                        fastGlideTo(plotPos + Vector3.new(0, 1.8, 0), glideSpd, checkDeposited)
                    elseif type(safeTeleportTo) == "function" then
                        safeTeleportTo(plotPos + Vector3.new(0, 1.8, 0))
                    else
                        char:PivotTo(CFrame.new(plotPos + Vector3.new(0, 1.8, 0)))
                    end
                end
            end
        else
            if hrp.Position.X > (gx + 12) then
                local arenaGatePos = Vector3.new(gx + 10, gy, gz)
                fastGlideTo(arenaGatePos, glideSpd, checkDeposited)
            end

            if not checkDeposited() then
                local safeGatePos = Vector3.new(gx - 8, gy, gz)
                fastGlideTo(safeGatePos, glideSpd, checkDeposited)
            end
        end

        local deadline = os.clock() + 1.2
        while ScriptRunning and os.clock() < deadline do
            if checkDeposited() then break end
            task.wait(0.03)
        end

        local checkHRP = getHRP()
        local nowInv = getInventoryCount()
        local deposited = (invBefore >= 0 and nowInv > invBefore) or (not isCarryingEgg() and checkHRP and checkHRP.Position.X <= (gx - 2))

        if not deposited and not isCarryingEgg() and checkHRP and checkHRP.Position.X > (gx - 4) then
            ActiveCarryState.IsCarrying = false
            ActiveCarryState.Uid = nil
            setStatus("Egg dropped in arena — re-acquiring...")
            return false
        end

        ActiveCarryState.IsCarrying = false
        ActiveCarryState.Uid = nil
        ActiveCarriedUid = nil
        ActiveCarriedSlotKey = nil

        if deposited then
            stealState.EggsStolen = stealState.EggsStolen + 1
            setStatus(string.format("Returned egg to safe zone! Total: %d", stealState.EggsStolen))
            if stealState.AutoPlace then
                task.spawn(placeOwnedEggsOnPlot)
            end
            return true
        end
        return false
    end

    local function _getForestNestPosition()
        local world = Workspace:FindFirstChild("World")
        local areas = world and world:FindFirstChild("Areas")
        local ga = areas and areas:FindFirstChild("GuardAreas")
        local forest = ga and ga:FindFirstChild("Forest")
        local nests = forest and forest:FindFirstChild("Nests")
        if nests then
            local p = nests:IsA("BasePart") and nests or nests:FindFirstChildWhichIsA("BasePart", true)
            if p then return p.Position end
        end
        return Vector3.new(605.0, 68.0, -326.5)
    end

    local function _isPlayerRagdolled()
        local char = LocalPlayer.Character
        if not char then return false end
        if RagdollModule and type(RagdollModule.IsRagdolled) == "function" then
            local ok, rag = pcall(RagdollModule.IsRagdolled, char)
            if ok and rag == true then return true end
        end
        local ragEnd = tonumber(LocalPlayer:GetAttribute("RagdollEndTime"))
        if ragEnd and ragEnd > (Workspace:GetServerTimeNow() - 0.2) then
            return true
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            local state = hum:GetState()
            if state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Physics then
                return true
            end
        end
        return false
    end

    local function _getClosestForestEgg()
        local eggs = getGroundEggs(nil)
        local bestEgg, bestDist = nil, math.huge
        local safePos = getSafePoint()
        for _, egg in ipairs(eggs) do
            if (egg.AreaId == "Forest" or egg.Position.X <= 645) and not isOwnEgg(egg.Uid) then
                local dist = (egg.Position - safePos).Magnitude
                if dist < bestDist then
                    bestDist = dist
                    bestEgg = egg
                end
            end
        end
        if not bestEgg then
            for _, egg in ipairs(eggs) do
                if not isOwnEgg(egg.Uid) then
                    local dist = (egg.Position - safePos).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        bestEgg = egg
                    end
                end
            end
        end
        return bestEgg
    end

    local function _getClosestNestPosition(eggs)
        local world = Workspace:FindFirstChild("World")
        local areas = world and world:FindFirstChild("Areas")
        local ga = areas and areas:FindFirstChild("GuardAreas")
        local safePos = getSafePoint()
        local bestPos, bestEgg, bestDist = nil, nil, math.huge
        if ga then
            for _, area in ipairs(ga:GetChildren()) do
                local nests = area:FindFirstChild("Nests")
                if nests then
                    for _, nest in ipairs(nests:GetChildren()) do
                        local p = nest:IsA("BasePart") and nest or nest:FindFirstChildWhichIsA("BasePart", true)
                        if p then
                            local d = (p.Position - safePos).Magnitude
                            if d < bestDist then
                                local nestEgg, nestEggDist = nil, 16
                                for _, egg in ipairs(eggs or {}) do
                                    local ed = (egg.Position - p.Position).Magnitude
                                    if ed < nestEggDist then
                                        nestEggDist = ed
                                        nestEgg = egg
                                    end
                                end
                                if nestEgg then
                                    bestDist = d
                                    bestPos = p.Position
                                    bestEgg = nestEgg
                                end
                            end
                        end
                    end
                end
            end
        end
        return bestPos, bestEgg
    end


    local function _spawnCharacterClone()
        local char = LocalPlayer.Character
        if not char then return nil end
        local wasArchivable = char.Archivable
        char.Archivable = true
        local ok, clone = pcall(function() return char:Clone() end)
        char.Archivable = wasArchivable
        if not ok or not clone then return nil end
        for _, d in ipairs(clone:GetDescendants()) do
            if d:IsA("BaseScript") then
                d:Destroy()
            elseif d:IsA("BasePart") then
                d.Anchored = true
                d.CanCollide = false
                d.CanQuery = false
                d.CanTouch = false
            end
        end
        local cloneHum = clone:FindFirstChildOfClass("Humanoid")
        if cloneHum then
            cloneHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        end
        clone.Name = "LH_CloneAnchor"
        clone.Parent = Workspace
        return clone
    end

    local function _isServerRagdollActive()
        local ragEnd = tonumber(LocalPlayer:GetAttribute("RagdollEndTime"))
        return ragEnd ~= nil and ragEnd > (Workspace:GetServerTimeNow() - 0.1)
    end

    local function stealEggTeleportDrop(targetEgg, isSingleRun)
        if not ScriptRunning or not targetEgg then return false end
        if not getHRP() then return false end

        local function isAborted()
            if not ScriptRunning then return true end
            if not isSingleRun and not stealState.Enabled then return true end
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then return true end
            local night, resetSoon, _, dayReady = refreshCycleState()
            return night or resetSoon or not dayReady
        end

        if isAborted() then return false end

        if isCarryingEgg() then
            return returnCarriedEggToSafezone(targetEgg)
        end

        local char = LocalPlayer.Character
        local hrp = getHRP()
        if not char or not hrp then return false end

        local function _settle()
            task.wait(math.clamp(getPingDelay() * 0.25, 0.02, 0.06))
        end

        local function grabConfirmed(egg, timeout)
            local deadline = os.clock() + timeout
            local lastFire = 0
            while os.clock() < deadline and not isAborted() do
                if isCarryingEgg() then
                    task.wait(0.03)
                    if isCarryingEgg() then return true end
                end
                if os.clock() - lastFire >= 0.04 then
                    lastFire = os.clock()
                    local hrpNow = getHRP()
                    if hrpNow and (hrpNow.Position - egg.Position).Magnitude > 8 and LocalPlayer.Character then
                        if type(safeTeleportTo) == "function" then
                            safeTeleportTo(egg.Position + Vector3.new(0, 1.8, 0))
                        else
                            LocalPlayer.Character:PivotTo(CFrame.new(egg.Position + Vector3.new(0, 1.8, 0)))
                            clearRagdollPhysics()
                        end
                    end
                    fireEggProximityPrompt(egg)
                end
                task.wait(0.02)
            end
            return isCarryingEgg() and true or false
        end

        setStatus("Teleporting to egg: " .. tostring(targetEgg.Name))
        local targetPos = targetEgg.Position + Vector3.new(0, 1.8, 0)
        char = LocalPlayer.Character
        if char and not isAborted() then
            if type(safeTeleportTo) == "function" then
                safeTeleportTo(targetPos)
            else
                char:PivotTo(CFrame.new(targetPos))
                clearRagdollPhysics()
            end
            task.wait(0.05)
        end

        if isAborted() then return false end

        setStatus("Picking up: " .. tostring(targetEgg.Name))
        if not grabConfirmed(targetEgg, 3.0) then
            setStatus("Failed to pick up: " .. tostring(targetEgg.Name))
            return false
        end

        ActiveCarriedUid = targetEgg.Uid
        ActiveCarriedSlotKey = targetEgg.SlotKey

        return returnCarriedEggToSafezone(targetEgg)

    end

    local function stealEggFast(targetEgg, isSingleRun)
        if not ScriptRunning or not targetEgg then return false end
        if not getHRP() then return false end

        local function isAborted()
            if not ScriptRunning then return true end
            if not isSingleRun and not stealState.Enabled then return true end
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then return true end
            local night, resetSoon, _, dayReady = refreshCycleState()
            return night or resetSoon or not dayReady
        end

        if isAborted() then return false end

        local gx, gz = getGateway()
        local glideSpd = tonumber(stealState.GlideSpeed or stealState.TweenSpeed) or 200

        local curHRP = getHRP()
        if curHRP and curHRP.Position.X < (gx - 4) then
            setStatus("Navigating to gateway corridor...")
            local safeGate = Vector3.new(gx - 8, 68.5, gz)
            if (curHRP.Position - safeGate).Magnitude > 6 then
                fastGlideTo(safeGate, glideSpd, isAborted)
            end
            if isAborted() then return false end
            local arenaGate = Vector3.new(gx + 10, 68.5, gz)
            fastGlideTo(arenaGate, glideSpd, isAborted)
            if isAborted() then return false end
        end

        local eggPos = targetEgg.Position
        local approachPos = eggPos + Vector3.new(0, 1.2, 0)

        setStatus("Gliding to egg: " .. tostring(targetEgg.Name))
        local reached = fastGlideTo(approachPos, glideSpd, isAborted)
        if isAborted() then return false end

        curHRP = getHRP()
        if not curHRP or (curHRP.Position - eggPos).Magnitude > 14 then
            if not reached then
                setStatus("Could not reach egg: " .. tostring(targetEgg.Name))
                return false
            end
        end

        setStatus("Picking up: " .. tostring(targetEgg.Name))
        local t0 = os.clock()
        while not isCarryingEgg() and (os.clock() - t0 < 1.0) and not isAborted() do
            fireEggProximityPrompt(targetEgg)
            task.wait(0.04)
        end

        if not isCarryingEgg() then
            setStatus("Pickup failed: " .. tostring(targetEgg.Name))
            return false
        end

        ActiveCarriedUid = targetEgg.Uid
        ActiveCarriedSlotKey = targetEgg.SlotKey

        return returnCarriedEggToSafezone(targetEgg)
    end

    stealSection:Toggle({
        Title = "Auto Steal Eggs",
        Desc = "Finds matching eggs, picks them up, and returns them to your plot.",
        Flag = "Steal_AutoSteal",
        Value = false,
        Callback = function(val)
            stealState.Enabled = val
            if val then
                setGuardStrikeBlocked(true)
                unthrottleGameSpeed()
                removeTrapHitboxes()
                setStatus("Running — scanning for eggs...")
            else
                setGuardStrikeBlocked(false)
                setStatus("Stopped.")
                releaseAllMovementKeys()
            end
        end,
    })

    stealSection:Dropdown({
        Title = "Target Area",
        Flag = "Steal_TargetArea",
        Values = areaNames,
        Value = { "All Areas" },
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            if next(map) == nil then map["All Areas"] = true end
            stealState.TargetAreas = map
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
        Title = "Movement Mode",
        Flag = "Steal_MovementMode",
        Values = { "Fast Glide (Safezone)", "Legit (Server-Validated)", "Teleport Drop Bypass" },
        Value = "Fast Glide (Safezone)",
        Callback = function(val)
            local raw = type(val) == "table" and (val[1] or val.Value) or val
            local s = tostring(raw or "")
            if s:find("Teleport") or s:find("Ragdoll") or s:find("Bypass") then
                stealState.MovementMode = "Teleport Drop Bypass"
            elseif s:find("Fast") or s:find("Glide") then
                stealState.MovementMode = "Fast Glide (Safezone)"
            elseif s:find("Legit") or s:find("Server") then
                stealState.MovementMode = "Legit"
                if stealState.Enabled then
                    unthrottleGameSpeed()
                end
            else
                if not stealState.MovementMode or stealState.MovementMode == "" then
                    stealState.MovementMode = "Teleport Drop Bypass"
                end
            end
        end,
    })

    stealSection:Slider({
        Title = "Glide Speed",
        Flag = "Steal_GlideSpeed",
        Step = 10,
        Value = { Min = 60, Max = 500, Default = 220 },
        Callback = function(val)
            local spd = tonumber(val) or 220
            stealState.GlideSpeed = spd
            stealState.TweenSpeed = spd
        end,
    })

    stealSection:Toggle({
        Title = "Auto Drop on Ping Spike",
        Desc = "Drops carried egg if network latency spikes above threshold.",
        Flag = "Steal_PingAutoDrop",
        Value = false,
        Callback = function(val)
            stealState.PingAutoDrop = val
        end,
    })

    stealSection:Slider({
        Title = "Ping Drop Threshold (ms)",
        Flag = "Steal_PingDropThreshold",
        Step = 10,
        Value = { Min = 100, Max = 800, Default = 250 },
        Callback = function(val)
            stealState.PingDropThreshold = tonumber(val) or 250
        end,
    })

    stealSection:Toggle({
        Title = "Auto Drop Near Guard",
        Desc = "Drops carried egg if guard approaches within danger distance to evade attacks.",
        Flag = "Steal_GuardAutoDrop",
        Value = true,
        Callback = function(val)
            stealState.GuardAutoDrop = val
        end,
    })

    stealSection:Slider({
        Title = "Guard Drop Distance (studs)",
        Flag = "Steal_GuardDropDistance",
        Step = 1,
        Value = { Min = 12, Max = 40, Default = 22 },
        Callback = function(val)
            stealState.GuardDropDistance = tonumber(val) or 22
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
                local night, resetSoon, secs, dayReady, dayReadyIn = refreshCycleState()
                if night or resetSoon or not dayReady then
                    Notify("Steal An Egg", night and "Night phase active — wait for day." or string.format("Arena resetting/opening (%.1fs)", resetSoon and secs or dayReadyIn), "info", 3)
                    return
                end
                local eggs = getGroundEggs(stealState)
                if #eggs == 0 then
                    Notify("Steal An Egg", "No matching ground eggs found.", "info", 3)
                    return
                end
                local egg = eggs[1]
                if stealState.MovementMode == "Fast Glide (Safezone)" then
                    local ok = stealEggFast(egg, true)
                    if ok then
                        Notify("Steal An Egg", "Stolen & returned: " .. tostring(egg.Name), "check", 2)
                    else
                        Notify("Steal An Egg", "Could not complete steal: " .. tostring(egg.Name), "info", 2)
                    end
                    return
                elseif stealState.MovementMode == "Teleport Drop Bypass" then
                    local ok = stealEggTeleportDrop(egg, true)
                    if ok then
                        Notify("Steal An Egg", "Stolen & returned: " .. tostring(egg.Name), "check", 2)
                    else
                        Notify("Steal An Egg", "Could not complete steal: " .. tostring(egg.Name), "info", 2)
                    end
                    return
                end

                local targetPos = egg.Position + Vector3.new(0, 1.5, 0)
                unthrottleGameSpeed()
                local reached = routeToLegit(targetPos, false, egg.Uid, egg.SlotKey, false)

                local curHRP = getHRP()
                if (reached or isCarryingEgg()) and curHRP and (curHRP.Position - egg.Position).Magnitude <= 14 then
                    local t0 = os.clock()
                    while not isCarryingEgg() and (os.clock() - t0 < 0.8) do
                        fireEggProximityPrompt(egg)
                        task.wait(0.08)
                    end
                end

                if isCarryingEgg() then
                    ActiveCarriedUid = egg.Uid
                    ActiveCarriedSlotKey = egg.SlotKey
                    returnCarriedEggToSafezone()
                    Notify("Steal An Egg", "Stolen & returned: " .. tostring(egg.Name), "check", 2)
                else
                    Notify("Steal An Egg", "Could not reach or grab: " .. tostring(egg.Name), "info", 2)
                end
            end)
        end,
    })

    task.wait(UI_BUILD_DELAY)

    do
        local placeSection = MainTab:Section({ Title = "Auto Place Egg", Icon = "map-pin", Box = true, BoxBorder = true, Opened = true })

        placeStatusPara = placeSection:Paragraph({
            Title = "Status",
            Desc = "Idle.",
            Image = "map-pin",
            ImageSize = 24,
        })

        placeSection:Toggle({
            Title = "Auto Place Egg on Plot",
            Desc = "Automatically places stolen eggs from your inventory onto your plot.",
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
                    local count = placeOwnedEggsOnPlot()
                    Notify("Place Egg", count > 0 and string.format("Placed %d egg(s) on plot!", count) or "No unplaced eggs in inventory.", count > 0 and "check" or "info", 3)
                end)
            end,
        })
    end
    task.wait(UI_BUILD_DELAY)

    do
        local hatchSection = MainTab:Section({ Title = "Auto Hatch", Icon = "sparkles", Box = true, BoxBorder = true, Opened = true })

        hatchStatusPara = hatchSection:Paragraph({
            Title = "Status",
            Desc = "Idle.",
            Image = "sparkles",
            ImageSize = 24,
        })

        hatchSection:Toggle({
            Title = "Auto Hatch Eggs",
            Desc = "Automatically hatches ready eggs placed on your plot.",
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
                    local count = hatchReadyPlotEggs()
                    Notify("Hatch", count > 0 and string.format("Hatched %d egg(s)!", count) or "No plot eggs ready to hatch.", count > 0 and "check" or "info", 2)
                end)
            end,
        })
    end
    task.wait(UI_BUILD_DELAY)

    do
        local defenseSection = MainTab:Section({ Title = "Anti-Ragdoll & Defense", Icon = "shield-check", Box = true, BoxBorder = true, Opened = true })

        local defenseStatusPara = defenseSection:Paragraph({
            Title = "Protection Status",
            Desc = "Idle — Anti-Ragdoll is disabled.",
            Image = "shield",
            ImageSize = 28,
        })

        defenseSection:Toggle({
            Title = "Anti Ragdoll",
            Desc = "Prevents your character from being ragdolled or knocked down.",
            Flag = "Main_AntiRagdoll",
            Value = false,
            Callback = function(val)
                setAntiRagdoll(val)
                if val then
                    pcall(function() defenseStatusPara:SetDesc("Active — immune to ragdoll, trips, and physics knockdowns.") end)
                else
                    pcall(function() defenseStatusPara:SetDesc("Disabled.") end)
                end
            end,
        })

        defenseSection:Toggle({
            Title = "Block Guard Strikes",
            Desc = "Blocks mother/guard ForestStrike requests to the server so attacks never connect.",
            Flag = "Defense_BlockGuardStrike",
            Value = true,
            Callback = function(val)
                setGuardStrikeBlocked(val)
            end,
        })
    end
    task.wait(UI_BUILD_DELAY)

    LhEnv.LH_SAE_DefenseCleanup = function()
        setAntiRagdoll(false)
        setGuardStrikeBlocked(false)
        LhEnv.LH_SAE_DefenseCleanup = nil
    end

    local stealLoop = true
    LhEnv.LH_SAE_StealCleanup = function()
        stealLoop = false
        stealState.Enabled = false
        stealState.AutoHatch = false
        setGuardStrikeBlocked(false)
        if carryConn then pcall(function() carryConn:Disconnect() end) ;carryConn = nil end
        releaseAllMovementKeys()
        LhEnv.LH_SAE_StealCleanup = nil
    end

    task.spawn(function()
        while stealLoop and ScriptRunning do
            task.wait(0.08)
            if stealState.PingAutoDrop and isCarryingEgg() then
                local currentPing = getCurrentPingMs()
                if currentPing >= (stealState.PingDropThreshold or 250) and (os.clock() - (stealState.LastPingDropTime or 0) >= 1.5) then
                    stealState.LastPingDropTime = os.clock()
                    dropCarriedEgg()
                    setStatus(string.format("Auto dropped egg! Lag spike: %.0f ms", currentPing))
                    Notify("Auto Drop", string.format("Egg dropped due to lag spike (%.0f ms)", currentPing), "triangle-alert", 3)
                end
            end
        end
    end)

    task.spawn(function()
        while stealLoop and ScriptRunning do
            task.wait(stealState.LoopDelay + math.random() * 0.15)

            local okLoop, loopErr = xpcall(function()
                if stealState.Enabled then
                    setGuardStrikeBlocked(true)
                    removeTrapHitboxes()
                    unthrottleGameSpeed()

                    local carried, carriedUid = isCarryingEgg()
                    if carried then
                        ActiveCarriedUid = ActiveCarriedUid or (type(carriedUid) == "string" and carriedUid or nil)
                        returnCarriedEggToSafezone()
                    else
                        local night, resetSoon, seconds, dayReady, dayReadyIn = refreshCycleState()
                        if night or resetSoon or not dayReady then
                            local hrp = getHRP()
                            local gx = getGateway()
                            if hrp and hrp.Position.X >= gx - 4 then
                                local plotPos = getPlotTargetPos()
                                if stealState.MovementMode == "Teleport Drop Bypass" then
                                    local char = LocalPlayer.Character
                                    if char then
                                        char:PivotTo(CFrame.new(plotPos + Vector3.new(0, 2, 0)))
                                    end
                                elseif stealState.MovementMode == "Fast Glide (Safezone)" and type(fastGlideTo) == "function" then
                                    fastGlideTo(plotPos, stealState.GlideSpeed)
                                else
                                    pathfindTo(plotPos, 5, 20)
                                end
                            end
                            if night then
                                setStatus("Night reset — waiting in safe zone...")
                            elseif resetSoon then
                                setStatus(string.format("Reset in %.0fs — waiting at plot...", seconds))
                            else
                                setStatus(string.format("Arena wall opening in %.1fs...", dayReadyIn))
                            end
                            if stealState.AutoPlace then
                                placeOwnedEggsOnPlot()
                            end
                        else
                            local eggs = getGroundEggs(stealState)
                            if #eggs == 0 then
                                setStatus("No matching reachable eggs — waiting...")
                                if stealState.AutoPlace then
                                    placeOwnedEggsOnPlot()
                                end
                            else
                                local egg = eggs[1]
                                if stealState.MovementMode == "Fast Glide (Safezone)" then
                                    stealEggFast(egg)
                                elseif stealState.MovementMode == "Teleport Drop Bypass" then
                                    stealEggTeleportDrop(egg)
                                else
                                    setStatus(string.format("Pathfinding to: %s (%.0f studs)", egg.Name, egg.Distance))
                                    local targetPos = egg.Position + Vector3.new(0, 1.5, 0)
                                    local reached = routeToLegit(targetPos, false, egg.Uid, egg.SlotKey, false, function()
                                        return stealState.Enabled
                                    end)

                                    local curHRP = getHRP()
                                    if stealState.Enabled and (reached or isCarryingEgg()) and curHRP and (curHRP.Position - egg.Position).Magnitude <= 14 then
                                        setStatus("Grabbing: " .. tostring(egg.Name))
                                        local t0 = os.clock()
                                        while stealState.Enabled and not isCarryingEgg() and (os.clock() - t0 < 0.8) do
                                            fireEggProximityPrompt(egg)
                                            task.wait(0.06)
                                        end
                                    end

                                    if isCarryingEgg() then
                                        ActiveCarriedUid = egg.Uid
                                        ActiveCarriedSlotKey = egg.SlotKey
                                        returnCarriedEggToSafezone()
                                    end
                                end
                            end
                        end
                    end
                elseif stealState.AutoPlace then
                    placeOwnedEggsOnPlot()
                end

                if stealState.AutoHatch then
                    hatchReadyPlotEggs()
                end
            end, debug.traceback)
            if not okLoop then
                stealState.LastError = tostring(loopErr)
            end
        end
    end)
end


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

    local defaultWs = math.floor(getNaturalWalkSpeed())
    walkSpeedCtrl = moveSection:Slider({
        Title = "WalkSpeed",
        Value = { Min = 16, Max = 500, Default = math.clamp(defaultWs, 16, 500) },
        Step = 2,
        Flag = "Move_WalkSpeed",
        Callback = function(val)
            local n = tonumber(val) or 16
            if configLoading and n <= 16 then
                applyWalkSpeed(getNaturalWalkSpeed())
            else
                applyWalkSpeed(n)
            end
        end,
    })

    jumpPowerCtrl = moveSection:Slider({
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

    local _noclipEnabled = false
    local noclipConn = nil
    moveSection:Toggle({
        Title = "Noclip",
        Flag = "Move_Noclip",
        Value = false,
        Callback = function(val)
            _noclipEnabled = val
            if noclipConn then pcall(function() noclipConn:Disconnect() end) ;noclipConn = nil end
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
        if walkSpeedCtrl and walkSpeedCtrl.Value and tonumber(walkSpeedCtrl.Value) and tonumber(walkSpeedCtrl.Value) > 16 then
            hum.WalkSpeed = tonumber(walkSpeedCtrl.Value)
        else
            hum.WalkSpeed = getNaturalWalkSpeed()
        end
        if jumpPowerCtrl and jumpPowerCtrl.Value then
            local jp = tonumber(type(jumpPowerCtrl.Value) == "table" and (jumpPowerCtrl.Value.Default or jumpPowerCtrl.Value.Value) or jumpPowerCtrl.Value)
            if jp then hum.JumpPower = jp end
        end
    end)

    LhEnv.LH_SAE_MovementCleanup = function()
        if noclipConn then pcall(function() noclipConn:Disconnect() end) ;noclipConn = nil end
        if infJumpConn then pcall(function() infJumpConn:Disconnect() end) end
        if charAddedConn then pcall(function() charAddedConn:Disconnect() end) end
        applyWalkSpeed(getNaturalWalkSpeed())
        applyJumpPower(50)
        LhEnv.LH_SAE_MovementCleanup = nil
    end
    task.wait(UI_BUILD_DELAY)
end

do
    local miscSection = MiscTab:Section({ Title = "Miscellaneous", Icon = "wrench", Box = true, BoxBorder = true, Opened = true })

    local antiAfkEnabled = false
    local antiAfkConn = nil

    local function startAntiAfk()
        if antiAfkConn then pcall(function() antiAfkConn:Disconnect() end) ;antiAfkConn = nil end
        local VirtualUser = game:GetService("VirtualUser")
        antiAfkConn = Players.LocalPlayer.Idled:Connect(function()
            pcall(function() VirtualUser:CaptureController() ;VirtualUser:ClickButton2(Vector2.new()) end)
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
                if antiAfkConn then pcall(function() antiAfkConn:Disconnect() end) ;antiAfkConn = nil end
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
        if antiAfkConn then pcall(function() antiAfkConn:Disconnect() end) ;antiAfkConn = nil end
        LhEnv.LH_SAE_MiscCleanup = nil
    end
    task.wait(UI_BUILD_DELAY)
end

do
    local ConfigSection = SettingsTab:Section({ Title = "Configuration", Icon = "file-text", Box = true, BoxBorder = true, Opened = true })
    local configNameInput = ""
    local selectedConfig = ""
    local configDropdown = nil
    local autoLoadToggle = nil
    local _autoSaveToggle = nil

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

LhEnv.LH_SAE_WindowCleanup = function()
    ScriptRunning = false
    statsClosed = true
    releaseAllMovementKeys()
    pcall(function() Window:Destroy() end)
    LhEnv.LH_SAE_WindowCleanup = nil
end

Window:OnDestroy(function()
    ScriptRunning = false
    statsClosed = true
    if LhEnv.LH_SAE_RunToken == entryToken then
        LhEnv.LH_SAE_Running = false
    end
    releaseAllMovementKeys()
end)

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
