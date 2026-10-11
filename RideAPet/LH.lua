local MV_OBFUSCATED = false
if not MV_OBFUSCATED then
    if type(getgenv) == "function" then
        getgenv()["MV_OMIT"] = function(f) return f end
    end
    MV_OMIT = function(f) return f end
end
local LhEnv = getgenv and getgenv() or _G

if LhEnv.LH_Loading and (os.clock() - (LhEnv.LH_LoadStartTime or 0) < 20) then
    warn("[Linkhive] Script is already loading, skipping duplicate execution.")
    return
end
LhEnv.LH_Loading = true
LhEnv.LH_LoadStartTime = os.clock()

local entryToken = os.clock()

if LhEnv.LH_Running then
    if type(LhEnv.LH_LocalMovementCleanup) == "function" then pcall(LhEnv.LH_LocalMovementCleanup) end
    if type(LhEnv.LH_AutoPickupCleanup) == "function" then pcall(LhEnv.LH_AutoPickupCleanup) end
    if type(LhEnv.LH_AutoStealCleanup) == "function" then pcall(LhEnv.LH_AutoStealCleanup) end
    if type(LhEnv.LH_ServerHopCleanup) == "function" then pcall(LhEnv.LH_ServerHopCleanup) end
    if type(LhEnv.LH_GameStatsCleanup) == "function" then pcall(LhEnv.LH_GameStatsCleanup) end
    if type(LhEnv.LH_AutoHatchCleanup) == "function" then pcall(LhEnv.LH_AutoHatchCleanup) end
    if type(LhEnv.LH_AutoCollectCleanup) == "function" then pcall(LhEnv.LH_AutoCollectCleanup) end
    if type(LhEnv.LH_AutoPlaceEggCleanup) == "function" then pcall(LhEnv.LH_AutoPlaceEggCleanup) end
    if type(LhEnv.LH_AutoShopCleanup) == "function" then pcall(LhEnv.LH_AutoShopCleanup) end
    if type(LhEnv.LH_AutoFeedCleanup) == "function" then pcall(LhEnv.LH_AutoFeedCleanup) end
    if type(LhEnv.LH_AutoRebirthCleanup) == "function" then pcall(LhEnv.LH_AutoRebirthCleanup) end
    if type(LhEnv.LH_AutoSellCleanup) == "function" then pcall(LhEnv.LH_AutoSellCleanup) end
    if type(LhEnv.LH_AutoPlotCleanup) == "function" then pcall(LhEnv.LH_AutoPlotCleanup) end
    if type(LhEnv.LH_ESPCleanup) == "function" then pcall(LhEnv.LH_ESPCleanup) end
    if type(LhEnv.LH_PerformanceCleanup) == "function" then pcall(LhEnv.LH_PerformanceCleanup) end
    if type(LhEnv.LH_AntiCleanup) == "function" then pcall(LhEnv.LH_AntiCleanup) end
    if type(LhEnv.LH_MiscCleanup) == "function" then pcall(LhEnv.LH_MiscCleanup) end
    if type(LhEnv.LH_WebhookCleanup) == "function" then pcall(LhEnv.LH_WebhookCleanup) end
    if type(LhEnv.LH_WindowCleanup) == "function" then pcall(LhEnv.LH_WindowCleanup) end
end
LhEnv.LH_Running = true
LhEnv.LH_RunToken = entryToken

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer

local isfile = type(isfile) == "function" and isfile or function() return false end
local readfile = type(readfile) == "function" and readfile or function() return "" end
local writefile = type(writefile) == "function" and writefile or function() end
local isfolder = type(isfolder) == "function" and isfolder or function() return false end
local makefolder = type(makefolder) == "function" and makefolder or function() end
local fireproximityprompt = type(fireproximityprompt) == "function" and fireproximityprompt or function() end
local setclipboard = type(setclipboard) == "function" and setclipboard or function() end
local queueonteleport = type(queueonteleport) == "function" and queueonteleport or (type(queue_on_teleport) == "function" and queue_on_teleport or nil)
local httpRequest = type(request) == "function" and request or (type(http_request) == "function" and http_request or (syn and type(syn.request) == "function" and syn.request or nil))

local autoExecuteOnTeleport = true
local teleportQueued = false

local function queueScriptExecution()
    if not autoExecuteOnTeleport or not queueonteleport or teleportQueued then return end
    teleportQueued = true
    pcall(queueonteleport, 'if not getgenv().LH_TeleportExecuted then getgenv().LH_TeleportExecuted = true; loadstring(game:HttpGet("https://raw.githubusercontent.com/afkar-gg/sc/refs/heads/main/Linkhive/RideAPet.lua"))() end')
    -- pcall(queueonteleport, 'if not getgenv().LH_TeleportExecuted then getgenv().LH_TeleportExecuted = true; loadstring(game:HttpGet("https://afkar.lol/script/ridepet"))() end')
end

local function resetTeleportQueue()
    teleportQueued = false
end

local WINDOW_FOLDER = "RideAPet"
local DATA_FOLDER = "Linkhive_RideAPet"
local CONFIG_FOLDER = "WindUI/RideAPet"
local AUTOSAVE_CONFIG_NAME = "__autosave"
local AUTOSAVE_STATE_FILE = "WindUI/RideAPet/autosave-state.json"
local AUTOLOAD_STATE_FILE = "WindUI/RideAPet/autoload-state.json"
local AUTOSAVE_FLAGS_FILE = "WindUI/RideAPet/autosave-flags.json"
local WINDOW_PREFS_FILE = "Linkhive_RideAPet/WindowPrefs.json"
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
        pcall(function()
            writefile(WINDUI_CACHE_FILE, res)
        end)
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
    Name = "Mid Summer",
    Accent = Color3.fromHex("#FF5722"),
    Dialog = Color3.fromHex("#1E100D"),
    Outline = Color3.fromHex("#8D3C1B"),
    Surface = Color3.fromHex("#2D1612"),
    Background = Color3.fromHex("#170B08"),
    Text = Color3.fromHex("#FFEBE6"),
    Placeholder = Color3.fromHex("#CC7052"),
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

WindUI:AddTheme({
    Name = "Lunar Abyss",
    Accent = Color3.fromHex("#00D2FF"),
    Dialog = Color3.fromHex("#050B14"),
    Outline = Color3.fromHex("#0A3A60"),
    Surface = Color3.fromHex("#08182B"),
    Background = Color3.fromHex("#02060D"),
    Text = Color3.fromHex("#00aeff"),
    Placeholder = Color3.fromHex("#3A789E"),
})

WindUI:AddTheme({
    Name = "Lunar Eclipse",
    Accent = Color3.fromHex("#FF2A55"),
    Dialog = Color3.fromHex("#15050A"),
    Outline = Color3.fromHex("#600A20"),
    Surface = Color3.fromHex("#220A12"),
    Background = Color3.fromHex("#0D0206"),
    Text = Color3.fromHex("#FFE5EC"),
    Placeholder = Color3.fromHex("#9E3A54"),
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
    "Linkhive - Ride A Pet",
    Color3.fromHex("#777777"),
    Color3.fromHex("#000000")
)

local KEYS_URL = "https://raw.githubusercontent.com/afkar-gg/sc/refs/heads/main/hi/a"

local function fetchRemoteKeys()
    local raw = ""
    local ok, res = pcall(function()
        return game:HttpGet(KEYS_URL)
    end)
    if ok and type(res) == "string" and #res > 0 then
        raw = res
    elseif httpRequest then
        local reqOk, reqRes = pcall(httpRequest, {
            Url = KEYS_URL,
            Method = "GET",
        })
        if reqOk and type(reqRes) == "table" and type(reqRes.Body) == "string" then
            raw = reqRes.Body
        end
    end

    local keys = {}
    if type(raw) == "string" then
        for part in string.gmatch(raw, "[^,\r\n]+") do
            local clean = string.match(part, "^%s*(.-)%s*$")
            if clean and #clean > 0 then
                table.insert(keys, clean)
            end
        end
    end
    return keys
end

local validKeys = fetchRemoteKeys()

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
    KeySystem = {
        Title = "Linkhive - Key System",
        Note = "Enter key to continue.",
        URL = "https://discord.gg/linkhive",
        SaveKey = true,
        KeyValidator = function(enteredKey)
            local trimmed = string.match(tostring(enteredKey or ""), "^%s*(.-)%s*$")
            if not trimmed or #trimmed == 0 then return false end
            local lowerKey = string.lower(trimmed)
            for _, k in ipairs(validKeys) do
                if string.lower(k) == lowerKey then
                    return true
                end
            end
            local refreshed = fetchRemoteKeys()
            for _, k in ipairs(refreshed) do
                if string.lower(k) == lowerKey then
                    validKeys = refreshed
                    return true
                end
            end
            return false
        end,
    },
})

local UI_BUILD_DELAY = 0.08

Window:Tag({
    Title = "Keyless",
    Color = Color3.fromHex("#ffa600"),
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
local MainTab = FeaturesSection:Tab({ Title = "Main", Icon = "terminal", Box = true })
task.wait(UI_BUILD_DELAY)
local AutoTab = FeaturesSection:Tab({ Title = "Auto", Icon = "zap", Box = true })
task.wait(UI_BUILD_DELAY)
local MiscTab = FeaturesSection:Tab({ Title = "Misc", Icon = "boxes" })
task.wait(UI_BUILD_DELAY)
local LocalPlayerTab = FeaturesSection:Tab({ Title = "Local", Icon = "user" })
task.wait(UI_BUILD_DELAY)
local WebhookTab = FeaturesSection:Tab({ Title = "Webhook", Icon = "bell" })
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

local EggsSection = GameStatsTab:Section({ Title = "Egg Tracker Data", Icon = "egg", Box = true, BoxBorder = true, Opened = true })

local function getTrackedEggsData()
    local eggs = {}
    local totalCount = 0
    local holder = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        and LocalPlayer.PlayerGui:FindFirstChild("Main")
        and LocalPlayer.PlayerGui.Main:FindFirstChild("EggTracker")
        and LocalPlayer.PlayerGui.Main.EggTracker:FindFirstChild("EggsHolder")

    if holder then
        for _, frame in ipairs(holder:GetChildren()) do
            if frame:IsA("Frame") then
                local countLabel = frame:FindFirstChild("Count", true)
                local luckLabel = frame:FindFirstChild("Luck", true)
                local countText = countLabel and countLabel.Text or "x0"
                local luckText = luckLabel and luckLabel.Text or "0"
                local num = tonumber(countText:match("%d+")) or 0
                if num > 0 then
                    totalCount = totalCount + num
                    table.insert(eggs, {
                        name = frame.Name,
                        count = countText,
                        num = num,
                        luck = luckText,
                        order = frame.LayoutOrder or 0
                    })
                end
            end
        end
    end

    if #eggs == 0 then
        local re = Workspace:FindFirstChild("RenderedEggs")
        if re then
            local map = {}
            for _, egg in ipairs(re:GetChildren()) do
                map[egg.Name] = (map[egg.Name] or 0) + 1
                totalCount = totalCount + 1
            end
            for name, cnt in pairs(map) do
                table.insert(eggs, {
                    name = name,
                    count = "x" .. tostring(cnt),
                    num = cnt,
                    luck = "-",
                    order = 0
                })
            end
        end
    end

    table.sort(eggs, function(a, b)
        if a.order ~= b.order and a.order > 0 and b.order > 0 then return a.order < b.order end
        return a.num > b.num
    end)
    return eggs, totalCount
end

local eggSummaryPara = EggsSection:Paragraph({
    Title = "Active World Eggs",
    Desc = "Scanning eggs in game...",
    Image = "egg",
    ImageSize = 28,
})

local eggListPara = EggsSection:Paragraph({
    Title = "Egg Distribution",
    Desc = "Loading...",
})

local function updateEggStats()
    local eggs, totalCount = getTrackedEggsData()
    pcall(function()
        eggSummaryPara:SetTitle("Active World Eggs: " .. tostring(totalCount))
        eggSummaryPara:SetDesc("Unique Egg Types: " .. tostring(#eggs))
    end)

    local lines = {}
    for _, item in ipairs(eggs) do
        table.insert(lines, string.format("• %s: %s (Luck: %s)", item.name, item.count, item.luck))
    end
    local text = #lines > 0 and table.concat(lines, "\n") or "No eggs currently tracked."
    pcall(function()
        eggListPara:SetDesc(text)
    end)
end

EggsSection:Button({
    Title = "Refresh Eggs Data",
    Icon = "rotate-cw",
    Callback = function()
        pcall(function()
            local rem = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game") and ReplicatedStorage.Remotes.Game:FindFirstChild("OpenEggTracker")
            if rem then rem:FireServer() end
        end)
        task.wait(0.2)
        updateEggStats()
        Notify("Game Stats", "Egg tracker data refreshed!", "check", 2)
    end,
})
task.wait(UI_BUILD_DELAY)

local ServerSection = GameStatsTab:Section({ Title = "Server & Game Info", Icon = "server", Box = true, BoxBorder = true, Opened = true })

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

local serverInfoPara = ServerSection:Paragraph({
    Title = "Server Details",
    Desc = string.format("Job ID: %s\nGame Version: %s\nServer Uptime: %s", game.JobId, tostring(game.PlaceVersion), formatUptime(Workspace.DistributedGameTime)),
    Image = "activity",
    ImageSize = 28,
})

ServerSection:Button({
    Title = "Copy Job ID",
    Icon = "copy",
    Callback = function()
        setclipboard(game.JobId)
        Notify("Server Info", "Job ID copied to clipboard!", "check", 3)
    end,
})
task.wait(UI_BUILD_DELAY)

local statsClosed = false
task.spawn(function()
    updateEggStats()
    local tickCounter = 0
    while not statsClosed do
        task.wait(1)
        tickCounter = tickCounter + 1
        pcall(function()
            serverInfoPara:SetDesc(string.format("Job ID: %s\nGame Version: %s\nServer Uptime: %s", game.JobId, tostring(game.PlaceVersion), formatUptime(Workspace.DistributedGameTime)))
        end)
        if tickCounter % 3 == 0 then
            pcall(updateEggStats)
        end
    end
end)

LhEnv.LH_GameStatsCleanup = function()
    statsClosed = true
    if LhEnv.LH_GameStatsCleanup then LhEnv.LH_GameStatsCleanup = nil end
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
                if valueType == "string" or valueType == "number" or valueType == "boolean" then
                    return value
                end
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
                        if not configLoading then
                            QueueAutoSave()
                        end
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
EnableTabConfigTracking(AutoTab)
EnableTabConfigTracking(MiscTab)
EnableTabConfigTracking(LocalPlayerTab)
EnableTabConfigTracking(SettingsTab)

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
    local configDir = "WindUI/RideAPet/config"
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
    if #list == 0 then
        list = { "No config found" }
    end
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
                for k, v in pairs(Window.PendingFlags) do
                    cfg:Register(k, v)
                end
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
                for k, v in pairs(Window.PendingFlags) do
                    cfg:Register(k, v)
                end
            end
            local ok, err = pcall(function() cfg:Load() end)
            task.delay(0.5, function()
                configLoading = false
                QueueAutoSave()
            end)
            if ok then
                Notify("Config", "Config loaded: " .. target, "check", 3)
            else
                Notify("Config", "Failed to load config: " .. tostring(err or target), "triangle-alert", 3)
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
            if target == configNameInput then configNameInput = "" end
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
            if not configLoading then
                Notify("Config", "Select a config before enabling Auto Load", "triangle-alert", 3)
            end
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
        if autoSaveEnabled and not configLoading then
            SaveAutoSnapshot()
        end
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
    Values = { "Beeswarm", "Beeswarm Dark", "Mid Summer", "Lunar Moon", "Winter Frost", "Elegant Night", "Lunar Abyss", "Lunar Eclipse" },
    Value = SelectedTheme,
    Callback = function(val)
        SelectedTheme = val
        windowPrefs.Theme = val
        WriteJson(WINDOW_PREFS_FILE, windowPrefs)
        Window:SetTheme(val)
    end,
})

AppearanceSection:Slider({
    Title = "Background Transparency",
    Step = 0.05,
    Value = { Min = 0, Max = 1, Default = SelectedBackgroundTransparency },
    Callback = function(val)
        SelectedBackgroundTransparency = val
        windowPrefs.Transparency = val
        WriteJson(WINDOW_PREFS_FILE, windowPrefs)
    end,
})
task.wait(UI_BUILD_DELAY)

local function getCharacterParts()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    return char, char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
end

local function formatCurrency(n)
    local num = tonumber(n) or 0
    local abs = math.abs(num)
    local suffixes = {
        { 1e33, "Dc" },
        { 1e30, "No" },
        { 1e27, "Oc" },
        { 1e24, "Sp" },
        { 1e21, "Sx" },
        { 1e18, "Qi" },
        { 1e15, "Qa" },
        { 1e12, "T" },
        { 1e9, "B" },
        { 1e6, "M" },
        { 1e3, "K" },
    }
    for _, s in ipairs(suffixes) do
        if abs >= s[1] then
            local scaled = num / s[1]
            local formatted = string.format("%.2f", scaled)
            formatted = formatted:gsub("%.?0+$", "")
            return formatted .. s[2]
        end
    end
    return tostring(math.floor(num))
end

local function parseCurrency(str)
    if type(str) == "number" then return str end
    if type(str) ~= "string" then return 0 end
    local s = str:gsub(",", ""):gsub("%$", ""):gsub("%s+", ""):upper()
    local val, suffix = s:match("^([%d%.]+)%s*([A-Z]*)$")
    local num = tonumber(val) or 0
    local mults = {
        K = 1e3,
        M = 1e6,
        B = 1e9,
        T = 1e12,
        QA = 1e15,
        QI = 1e18,
        SX = 1e21,
        SP = 1e24,
        OC = 1e27,
        NO = 1e30,
        DC = 1e33,
    }
    if suffix and mults[suffix] then
        return num * mults[suffix]
    end
    return tonumber(s) or 0
end


local function findOwnPlot()
    local plots = Workspace:FindFirstChild("Plots")
    if not plots then return nil end
    for _, plot in ipairs(plots:GetChildren()) do
        local data = plot:FindFirstChild("Data")
        local owner = data and data:FindFirstChild("Owner")
        if owner and owner.Value == LocalPlayer then
            return plot
        end
    end
    return nil
end

local function teleportToPlot()
    local rem = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game") and ReplicatedStorage.Remotes.Game:FindFirstChild("TeleportToPlot")
    if rem then
        pcall(function() rem:FireServer() end)
        return true
    end
    local basket = LocalPlayer:FindFirstChild("Basket")
    if basket and #basket:GetChildren() > 0 then
        return false
    end
    local myPlot = findOwnPlot()
    if not myPlot then return false end
    local baseplate = myPlot:FindFirstChild("Baseplate")
    local _, root, hum = getCharacterParts()
    if root and baseplate then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = CFrame.new(baseplate.Position + Vector3.new(0, 3.5, 0))
        if hum then hum.Sit = false end
        return true
    end
    return false
end

local function getEnemyPlots()
    local plots = Workspace:FindFirstChild("Plots")
    local list = {}
    if not plots then return list end
    for _, plot in ipairs(plots:GetChildren()) do
        local data = plot:FindFirstChild("Data")
        local owner = data and data:FindFirstChild("Owner")
        if owner and owner.Value ~= nil and owner.Value ~= LocalPlayer then
            table.insert(list, plot)
        end
    end
    return list
end

local function getOnlinePlayerNames()
    local names = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            table.insert(names, p.Name)
        end
    end
    return names
end

local eggRarities = {
    "All Rarities",
    "Common",
    "Rare",
    "Epic",
    "Legendary",
    "Mythic",
    "Divine",
    "Ethereal",
}

local petRarities = {
    "Common",
    "Rare",
    "Epic",
    "Legendary",
    "Mythic",
    "Divine",
    "Ethereal",
}

local eggRarityRank = {}
for i, rarityName in ipairs(eggRarities) do
    if rarityName ~= "All Rarities" then
        eggRarityRank[rarityName] = i
        eggRarityRank[string.lower(rarityName)] = i
    end
end

local eggRarityMap = {}
local eggLuckMap = {}
local eggTypes = { "All Eggs" }
local eggTypeIndex = {}

local function rebuildEggDatabase()
    local fetched = {}
    local seen = {}

    pcall(function()
        local gameData = ReplicatedStorage:FindFirstChild("GameData") or ReplicatedStorage:WaitForChild("GameData", 5)
        local eggsMod = gameData and (gameData:FindFirstChild("Eggs") or gameData:WaitForChild("Eggs", 5))
        local gEggs = eggsMod and require(eggsMod)
        if type(gEggs) == "table" then
            for name, data in pairs(gEggs) do
                if type(name) == "string" and type(data) == "table" then
                    local rarity = type(data.Rarity) == "string" and data.Rarity or "Common"
                    eggRarityMap[name] = rarity
                    if not eggRarityRank[rarity] then
                        table.insert(eggRarities, rarity)
                        local rankIdx = #eggRarities
                        eggRarityRank[rarity] = rankIdx
                        eggRarityRank[string.lower(rarity)] = rankIdx
                    end
                    local luck = tonumber(data.Luck)
                    eggLuckMap[name] = luck or 0
                    seen[name] = true
                    table.insert(fetched, {
                        name = name,
                        rRank = eggRarityRank[rarity] or 99,
                        premium = data.Premium == true,
                        luck = luck or math.huge,
                    })
                end
            end
        end
    end)

    pcall(function()
        local assets = ReplicatedStorage:FindFirstChild("Assets")
        local eggAssets = assets and assets:FindFirstChild("Eggs")
        if eggAssets then
            for _, child in ipairs(eggAssets:GetChildren()) do
                if not seen[child.Name] then
                    seen[child.Name] = true
                    local rarity = eggRarityMap[child.Name] or "Common"
                    eggRarityMap[child.Name] = rarity
                    table.insert(fetched, {
                        name = child.Name,
                        rRank = eggRarityRank[rarity] or 99,
                        premium = false,
                        luck = eggLuckMap[child.Name] or math.huge,
                    })
                end
            end
        end
    end)

    table.sort(fetched, function(a, b)
        if a.rRank ~= b.rRank then
            return a.rRank < b.rRank
        end
        if a.premium ~= b.premium then
            return not a.premium
        end
        if a.luck ~= b.luck then
            return a.luck < b.luck
        end
        return a.name < b.name
    end)

    table.clear(eggTypes)
    table.clear(eggTypeIndex)
    table.insert(eggTypes, "All Eggs")
    for _, entry in ipairs(fetched) do
        table.insert(eggTypes, entry.name)
        eggTypeIndex[entry.name] = #eggTypes
    end
end

rebuildEggDatabase()

local petRarityMap = {}
local petSpeedMap = {}
local petSampleMap = {}
pcall(function()
    local gPets = require(ReplicatedStorage.GameData.Pets)
    for name, data in pairs(gPets) do
        if type(data) == "table" then
            if data.Rarity then
                petRarityMap[name] = data.Rarity
            end
            if data.Speed then
                petSpeedMap[name] = data.Speed
            end
            if data.SampleSize then
                petSampleMap[name] = data.SampleSize
            end
        end
    end
end)

local function getPingSeconds()
    local ping = 0.05
    local ok, p = pcall(function()
        if LocalPlayer and LocalPlayer.GetNetworkPing then
            return LocalPlayer:GetNetworkPing()
        end
        local stats = game:GetService("Stats")
        local net = stats and stats:FindFirstChild("Network")
        local item = net and net:FindFirstChild("ServerStatsItem")
        local dp = item and item:FindFirstChild("Data Ping")
        if dp then
            return dp:GetValue() / 1000
        end
        return nil
    end)
    if ok and type(p) == "number" and p > 0 then
        ping = p
    end
    return ping
end

local function getEggRarityRank(egg)
    if not egg then return 0 end
    local eggName = type(egg) == "string" and egg or egg.Name
    local r = (type(egg) ~= "string" and egg:GetAttribute("Rarity")) or eggRarityMap[eggName]
    if not r and type(egg) ~= "string" then
        local rObj = egg:FindFirstChild("Rarity")
        if rObj then
            r = rObj:IsA("ValueBase") and rObj.Value or rObj.Name
        end
    end
    local typeIdx = eggTypeIndex[eggName] or 0
    if type(r) == "number" then
        return (r * 100) + typeIdx
    end
    if type(r) == "string" then
        local num = tonumber(r)
        if num then return (num * 100) + typeIdx end
        local rank = eggRarityRank[r] or eggRarityRank[string.lower(r)]
        if rank then return (rank * 100) + typeIdx end
    end
    return typeIdx
end

do
    local movement = {
        WalkSpeed = 20,
        JumpPower = 73,
        FlyEnabled = false,
        FlySpeed = 100,
        NoclipEnabled = false,
        InfiniteJump = false,
        FlyVelocity = nil,
        FlyGyro = nil,
        FlyHumanoid = nil,
        PreviousPlatformStand = false,
        Closed = false,
        InstantPrompt = false,
        Input = { Forward = 0, Back = 0, Left = 0, Right = 0, Up = 0, Down = 0 },
        PetTrack = nil,
        PetTrackName = nil,
        PetInstance = nil,
    }

    local function getRiddenPet()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local joint = hrp and hrp:FindFirstChild("PetMountJoint")
        if joint and joint:IsA("Motor6D") and joint.Part1 then
            return joint.Part1.Parent
        end
        return nil
    end

    local function stopPetTrack()
        if movement.PetTrack then
            pcall(function()
                movement.PetTrack:Stop(0.2)
                movement.PetTrack:Destroy()
            end)
            movement.PetTrack = nil
            movement.PetTrackName = nil
            movement.PetInstance = nil
        end
    end

    local function updatePetFlightAnimation(pet, isMoving, flySpeed)
        if not pet or not pet.Parent then
            stopPetTrack()
            return
        end

        local animController = pet:FindFirstChildOfClass("AnimationController")
        local animator = animController and animController:FindFirstChildOfClass("Animator")
        if not animator then
            stopPetTrack()
            return
        end

        if not isMoving then
            if movement.PetTrack and movement.PetTrack.IsPlaying then
                movement.PetTrack:Stop(0.2)
            end
            return
        end

        local anims = pet:FindFirstChild("Animations")
        local moveAnim = anims and (anims:FindFirstChild("Fly") or anims:FindFirstChild("Run") or anims:FindFirstChild("Walk"))
        if not moveAnim then
            stopPetTrack()
            return
        end

        if movement.PetInstance ~= pet or movement.PetTrackName ~= moveAnim.Name or not movement.PetTrack then
            stopPetTrack()
            local ok, track = pcall(function()
                return animator:LoadAnimation(moveAnim)
            end)
            if ok and track then
                track.Priority = Enum.AnimationPriority.Action4
                track.Looped = true
                movement.PetTrack = track
                movement.PetTrackName = moveAnim.Name
                movement.PetInstance = pet
            end
        end

        if movement.PetTrack then
            if not movement.PetTrack.IsPlaying then
                movement.PetTrack:Play(0.15)
            end
            local speedMult = math.clamp(flySpeed / 60, 0.8, 3.5)
            movement.PetTrack:AdjustSpeed(speedMult)
        end
    end

    local function destroyFlyBodies(restorePlatformStand)
        if movement.FlyVelocity then pcall(function() movement.FlyVelocity:Destroy() end) end
        if movement.FlyGyro then pcall(function() movement.FlyGyro:Destroy() end) end
        stopPetTrack()
        if restorePlatformStand and movement.FlyHumanoid and movement.FlyHumanoid.Parent then
            local isRiding = LocalPlayer:GetAttribute("IsRiding") == true
            if isRiding then
                movement.FlyHumanoid.PlatformStand = false
                pcall(function() movement.FlyHumanoid:ChangeState(Enum.HumanoidStateType.Running) end)
            else
                movement.FlyHumanoid.PlatformStand = movement.PreviousPlatformStand == true
                if not movement.FlyHumanoid.PlatformStand then
                    pcall(function() movement.FlyHumanoid:ChangeState(Enum.HumanoidStateType.Running) end)
                end
            end
        end
        movement.FlyVelocity = nil
        movement.FlyGyro = nil
        movement.FlyHumanoid = nil
    end

    local function ensureFlyBodies(root, humanoid)
        if movement.FlyHumanoid ~= humanoid
            or not movement.FlyVelocity or movement.FlyVelocity.Parent ~= root
            or not movement.FlyGyro or movement.FlyGyro.Parent ~= root
        then
            destroyFlyBodies(true)
            movement.FlyHumanoid = humanoid
            movement.PreviousPlatformStand = humanoid.PlatformStand

            local velocity = Instance.new("BodyVelocity")
            velocity.Name = "LhFlyVelocity"
            velocity.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            velocity.P = 1250
            velocity.Velocity = Vector3.zero
            velocity.Parent = root

            local gyro = Instance.new("BodyGyro")
            gyro.Name = "LhFlyGyro"
            gyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            gyro.P = 1000
            gyro.D = 50
            gyro.CFrame = root.CFrame
            gyro.Parent = root

            movement.FlyVelocity = velocity
            movement.FlyGyro = gyro
        end

        local isRiding = LocalPlayer:GetAttribute("IsRiding") == true
        if isRiding then
            humanoid.PlatformStand = false
            humanoid.Sit = false
            if humanoid:GetState() ~= Enum.HumanoidStateType.Running then
                pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Running) end)
            end
        else
            humanoid.Sit = false
            humanoid.PlatformStand = true
        end

        return movement.FlyVelocity, movement.FlyGyro
    end

    local function setInput(keyCode, pressed)
        local value = pressed and 1 or 0
        if keyCode == Enum.KeyCode.W then movement.Input.Forward = value
        elseif keyCode == Enum.KeyCode.S then movement.Input.Back = value
        elseif keyCode == Enum.KeyCode.A then movement.Input.Left = value
        elseif keyCode == Enum.KeyCode.D then movement.Input.Right = value
        elseif keyCode == Enum.KeyCode.Space then movement.Input.Up = value
        elseif keyCode == Enum.KeyCode.LeftControl or keyCode == Enum.KeyCode.RightControl then
            movement.Input.Down = value
        end
    end

    movement.InputBegan = UserInputService.InputBegan:Connect(function(input, processed)
        if not processed then setInput(input.KeyCode, true) end
    end)
    movement.InputEnded = UserInputService.InputEnded:Connect(function(input)
        setInput(input.KeyCode, false)
    end)

    movement.StepConnection = RunService.RenderStepped:Connect(function(deltaTime)
        if movement.Closed then return end
        local _, root, humanoid = getCharacterParts()
        if not root or not humanoid then
            destroyFlyBodies(false)
            return
        end

        local autoPickup = LhEnv.LH_AutoPickup or LhEnv.LH_AutoSteal
        if type(autoPickup) == "table" and (autoPickup.ActiveTween ~= nil or autoPickup.Busy or autoPickup.SingleCycleRunning) then
            destroyFlyBodies(true)
            return
        end

        if movement.FlyEnabled then
            local velocity, gyro = ensureFlyBodies(root, humanoid)
            local camera = Workspace.CurrentCamera
            if not camera then return end

            local input = movement.Input
            local keyboardMoving = (input.Forward ~= 0 or input.Back ~= 0 or input.Left ~= 0 or input.Right ~= 0)

            local forward, sideways, vertical
            if keyboardMoving then
                forward = input.Forward - input.Back
                sideways = input.Right - input.Left
                vertical = input.Up - input.Down
            else
                local moveDir = humanoid.MoveDirection
                vertical = input.Up - input.Down
                if moveDir.Magnitude > 0.05 then
                    local camLook = camera.CFrame.LookVector
                    local camRight = camera.CFrame.RightVector
                    local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
                    flatLook = flatLook.Magnitude > 0.001 and flatLook.Unit or Vector3.zAxis
                    local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
                    flatRight = flatRight.Magnitude > 0.001 and flatRight.Unit or Vector3.xAxis

                    forward = moveDir:Dot(flatLook)
                    sideways = moveDir:Dot(flatRight)
                else
                    forward = 0
                    sideways = 0
                end
            end

            local direction = (camera.CFrame.LookVector * forward)
                + (camera.CFrame.RightVector * sideways)
                + (Vector3.yAxis * vertical)

            local isMoving = direction.Magnitude > 0.05
            velocity.Velocity = isMoving and direction.Unit * movement.FlySpeed or Vector3.zero
            gyro.CFrame = CFrame.lookAt(root.Position, root.Position + camera.CFrame.LookVector)

            local riddenPet = getRiddenPet()
            if riddenPet then
                updatePetFlightAnimation(riddenPet, isMoving, movement.FlySpeed)
            else
                stopPetTrack()
            end
            return
        end

        stopPetTrack()
        destroyFlyBodies(true)
        local isRiding = LocalPlayer:GetAttribute("IsRiding") == true
        if movement.WalkSpeed and movement.WalkSpeed > 20 and (not isRiding or movement.WalkSpeed > humanoid.WalkSpeed) and humanoid.WalkSpeed ~= movement.WalkSpeed then
            humanoid.WalkSpeed = movement.WalkSpeed
        end
        if movement.JumpPower and movement.JumpPower ~= 73 and not isRiding and humanoid.JumpPower ~= movement.JumpPower then
            humanoid.UseJumpPower = true
            humanoid.JumpPower = movement.JumpPower
        end
    end)

    movement.NoclipConnection = RunService.Stepped:Connect(function()
        if movement.Closed or not movement.NoclipEnabled then return end
        local char = LocalPlayer.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
        end
        local pet = getRiddenPet()
        if pet then
            for _, p in ipairs(pet:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
        end
    end)

    movement.JumpRequestConnection = UserInputService.JumpRequest:Connect(function()
        if movement.InfiniteJump and not movement.Closed then
            local _, _, hum = getCharacterParts()
            if hum then
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end
    end)

    local charConn = LocalPlayer.CharacterAdded:Connect(function(newChar)
        local hum = newChar:WaitForChild("Humanoid", 5)
        if hum then
            task.wait(0.1)
            if movement.WalkSpeed and movement.WalkSpeed > 20 then hum.WalkSpeed = movement.WalkSpeed end
            if movement.JumpPower and movement.JumpPower ~= 73 then
                hum.UseJumpPower = true
                hum.JumpPower = movement.JumpPower
            end
        end
    end)

    local promptConnection = Workspace.DescendantAdded:Connect(function(descendant)
        if movement.InstantPrompt and descendant:IsA("ProximityPrompt") then
            descendant.HoldDuration = 0
        end
    end)

    local moveSection = LocalPlayerTab:Section({ Title = "Movement", Icon = "move-3d", Box = true, BoxBorder = true, Opened = true })

    moveSection:Slider({
        Title = "WalkSpeed",
        Flag = "Move_WalkSpeed",
        Step = 1,
        Value = { Min = 16, Max = 800, Default = 20 },
        Callback = function(val)
            movement.WalkSpeed = val
            if val == 20 and not movement.WalkSpeedModified then return end
            movement.WalkSpeedModified = (val ~= 20)
            local _, _, hum = getCharacterParts()
            local isRiding = LocalPlayer:GetAttribute("IsRiding") == true
            if hum and (not isRiding or val > hum.WalkSpeed) then
                hum.WalkSpeed = val
            end
        end,
    })

    moveSection:Slider({
        Title = "Jump Power",
        Flag = "Move_JumpPower",
        Step = 1,
        Value = { Min = 50, Max = 500, Default = 73 },
        Callback = function(val)
            movement.JumpPower = val
            if val == 73 and not movement.JumpPowerModified then return end
            movement.JumpPowerModified = (val ~= 73)
            local _, _, hum = getCharacterParts()
            if hum then
                hum.UseJumpPower = true
                hum.JumpPower = val
            end
        end,
    })

    moveSection:Slider({
        Title = "Fly Speed",
        Flag = "Move_FlySpeed",
        Step = 1,
        Value = { Min = 10, Max = 500, Default = 100 },
        Callback = function(val) movement.FlySpeed = val end,
    })

    moveSection:Toggle({
        Title = "Fly",
        Flag = "Move_Fly",
        Value = false,
        Callback = function(val)
            movement.FlyEnabled = val
            if not val then destroyFlyBodies(true) end
        end,
    })

    moveSection:Toggle({
        Title = "Noclip",
        Desc = "Walk through walls and obstacles",
        Flag = "Move_Noclip",
        Value = false,
        Callback = function(val)
            movement.NoclipEnabled = val
        end,
    })

    moveSection:Toggle({
        Title = "Infinite Jump",
        Desc = "Jump continuously in the air",
        Flag = "Move_InfiniteJump",
        Value = false,
        Callback = function(val)
            movement.InfiniteJump = val
        end,
    })

    moveSection:Toggle({
        Title = "Instant Proximity Prompt",
        Flag = "Move_InstantPrompt",
        Value = false,
        Callback = function(val)
            movement.InstantPrompt = val
            if val then
                for _, p in ipairs(Workspace:GetDescendants()) do
                    if p:IsA("ProximityPrompt") then
                        p.HoldDuration = 0
                    end
                end
            end
        end,
    })

    LhEnv.LH_LocalMovement = movement
    LhEnv.LH_LocalMovementCleanup = function()
        movement.Closed = true
        movement.FlyEnabled = false
        movement.NoclipEnabled = false
        movement.InfiniteJump = false
        if movement.StepConnection then pcall(function() movement.StepConnection:Disconnect() end) end
        if movement.NoclipConnection then pcall(function() movement.NoclipConnection:Disconnect() end) end
        if movement.JumpRequestConnection then pcall(function() movement.JumpRequestConnection:Disconnect() end) end
        if movement.InputBegan then pcall(function() movement.InputBegan:Disconnect() end) end
        if movement.InputEnded then pcall(function() movement.InputEnded:Disconnect() end) end
        if charConn then pcall(function() charConn:Disconnect() end) end
        if promptConnection then pcall(function() promptConnection:Disconnect() end) end
        destroyFlyBodies(true)
        local _, _, hum = getCharacterParts()
        local isRiding = LocalPlayer:GetAttribute("IsRiding") == true
        if hum and not isRiding then
            pcall(function()
                if movement.WalkSpeedModified then hum.WalkSpeed = 20 end
                if movement.JumpPowerModified then hum.JumpPower = 73 end
            end)
        end
        if LhEnv.LH_LocalMovement == movement then LhEnv.LH_LocalMovement = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local esp = {
        Closed = false,
        Eggs = false,
        UsedEggs = false,
        EggFilter = { ["All Eggs"] = true },
        UsedEggFilter = { ["All Eggs"] = true },
        OwnEggs = false,
        Players = false,
        Container = nil,
        Cache = {},
    }

    local container = Instance.new("Folder")
    container.Name = "LinkhiveESP"
    pcall(function() container.Parent = CoreGui end)
    if not container.Parent then container.Parent = Workspace end
    esp.Container = container

    local function removeEsp(key)
        local existing = esp.Cache[key]
        if existing then
            pcall(function() existing:Destroy() end)
            esp.Cache[key] = nil
        end
    end

    local function createEggEsp(egg, isOwn, ownerName)
        local handle = egg:FindFirstChild("Handle") or egg:FindFirstChildWhichIsA("BasePart")
        if not handle then return end

        local key = "Egg_" .. tostring(egg:GetAttribute("EggKey") or (pcall(function() return egg:GetDebugId() end) and egg:GetDebugId()) or tostring(egg))
        if esp.Cache[key] and esp.Cache[key].Parent == esp.Container then return end
        removeEsp(key)

        local bb = Instance.new("BillboardGui")
        bb.Name = key
        bb.Adornee = handle
        bb.AlwaysOnTop = true
        bb.Size = UDim2.new(0, 140, 0, 40)
        bb.StudsOffset = Vector3.new(0, 2.5, 0)

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 0.5, 0)
        label.BackgroundTransparency = 1
        label.TextSize = 13
        label.Font = Enum.Font.GothamBold
        label.TextColor3 = isOwn and Color3.fromRGB(100, 255, 100) or Color3.fromRGB(255, 200, 50)
        label.TextStrokeTransparency = 0.2
        if isOwn then
            label.Text = egg.Name .. " [Own]"
        elseif ownerName and ownerName ~= "" and ownerName ~= "Unknown" then
            label.Text = egg.Name .. " [" .. ownerName .. "]"
        else
            label.Text = egg.Name
        end
        label.Parent = bb

        local distLabel = Instance.new("TextLabel")
        distLabel.Size = UDim2.new(1, 0, 0.5, 0)
        distLabel.Position = UDim2.new(0, 0, 0.5, 0)
        distLabel.BackgroundTransparency = 1
        distLabel.TextSize = 11
        distLabel.Font = Enum.Font.Gotham
        distLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        distLabel.TextStrokeTransparency = 0.3
        distLabel.Text = "..."
        distLabel.Parent = bb

        local highlight = Instance.new("Highlight")
        highlight.Adornee = egg
        highlight.FillColor = isOwn and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(255, 180, 20)
        highlight.FillTransparency = 0.6
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.OutlineTransparency = 0.2
        highlight.Parent = bb

        bb.Parent = esp.Container
        esp.Cache[key] = bb

        task.spawn(function()
            while bb.Parent == esp.Container and egg.Parent and not esp.Closed do
                local _, myRoot = getCharacterParts()
                if myRoot and handle.Parent then
                    local dist = math.floor((handle.Position - myRoot.Position).Magnitude)
                    distLabel.Text = tostring(dist) .. " studs"
                end
                task.wait(0.5)
            end
            removeEsp(key)
        end)
    end

    local function createPlayerEsp(plr)
        if plr == LocalPlayer then return end
        local key = "Plr_" .. plr.Name
        removeEsp(key)

        local char = plr.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return end

        local bb = Instance.new("BillboardGui")
        bb.Name = key
        bb.Adornee = root
        bb.AlwaysOnTop = true
        bb.Size = UDim2.new(0, 140, 0, 30)
        bb.StudsOffset = Vector3.new(0, 3, 0)

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.TextSize = 12
        label.Font = Enum.Font.GothamBold
        label.TextColor3 = Color3.fromRGB(255, 80, 80)
        label.TextStrokeTransparency = 0.2
        label.Text = plr.Name
        label.Parent = bb

        local hl = Instance.new("Highlight")
        hl.Adornee = char
        hl.FillColor = Color3.fromRGB(255, 50, 50)
        hl.FillTransparency = 0.7
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.OutlineTransparency = 0.3
        hl.Parent = bb

        bb.Parent = esp.Container
        esp.Cache[key] = bb

        task.spawn(function()
            while bb.Parent == esp.Container and plr.Parent and char.Parent and not esp.Closed do
                local _, myRoot = getCharacterParts()
                if myRoot and root.Parent then
                    local dist = math.floor((root.Position - myRoot.Position).Magnitude)
                    label.Text = plr.Name .. " (" .. tostring(dist) .. "m)"
                end
                task.wait(0.4)
            end
            removeEsp(key)
        end)
    end

    local function isEggAllowed(eggName)
        local filter = esp.EggFilter or esp.UsedEggFilter
        if not filter or next(filter) == nil or filter["All Eggs"] then
            return true
        end
        return filter[eggName] == true
    end
    local isUsedEggAllowed = isEggAllowed

    local function refreshEsp()
        if esp.Closed then return end
        local isEggsOn = esp.Eggs or esp.UsedEggs

        local plots = Workspace:FindFirstChild("Plots")
        if plots then
            for _, plot in ipairs(plots:GetChildren()) do
                local data = plot:FindFirstChild("Data")
                local owner = data and data:FindFirstChild("Owner")
                local isOwn = owner and owner.Value == LocalPlayer
                local ownerName = owner and owner.Value and owner.Value.Name or "Unknown"
                local eggs = plot:FindFirstChild("Eggs")
                if eggs then
                    for _, egg in ipairs(eggs:GetChildren()) do
                        local eggKey = "Egg_" .. tostring(egg:GetAttribute("EggKey") or (pcall(function() return egg:GetDebugId() end) and egg:GetDebugId()) or tostring(egg))
                        if isOwn and esp.OwnEggs then
                            createEggEsp(egg, true, ownerName)
                        elseif isEggsOn and isEggAllowed(egg.Name) then
                            createEggEsp(egg, isOwn, ownerName)
                        else
                            removeEsp(eggKey)
                        end
                    end
                end
            end
        end

        local renderedEggs = Workspace:FindFirstChild("RenderedEggs")
        if renderedEggs then
            for _, egg in ipairs(renderedEggs:GetChildren()) do
                local eggKey = "Egg_" .. tostring(egg:GetAttribute("EggKey") or (pcall(function() return egg:GetDebugId() end) and egg:GetDebugId()) or tostring(egg))
                if isEggsOn and isEggAllowed(egg.Name) then
                    createEggEsp(egg, false, nil)
                else
                    removeEsp(eggKey)
                end
            end
        end

        local worldEggs = Workspace:FindFirstChild("Eggs")
        if worldEggs then
            for _, egg in ipairs(worldEggs:GetChildren()) do
                local eggKey = "Egg_" .. tostring(egg:GetAttribute("EggKey") or (pcall(function() return egg:GetDebugId() end) and egg:GetDebugId()) or tostring(egg))
                if isEggsOn and isEggAllowed(egg.Name) then
                    createEggEsp(egg, false, nil)
                else
                    removeEsp(eggKey)
                end
            end
        end

        for _, specialName in ipairs({ "AsteroidEgg", "AdminEgg" }) do
            local special = Workspace:FindFirstChild(specialName)
            if special and special:IsA("Model") and (special:FindFirstChild("Handle") or special:FindFirstChildWhichIsA("BasePart")) then
                local eggKey = "Egg_" .. tostring(special:GetAttribute("EggKey") or (pcall(function() return special:GetDebugId() end) and special:GetDebugId()) or special.Name)
                if isEggsOn and isEggAllowed(special.Name) then
                    createEggEsp(special, false, nil)
                else
                    removeEsp(eggKey)
                end
            end
        end

        if esp.Players then
            for _, p in ipairs(Players:GetPlayers()) do
                createPlayerEsp(p)
            end
        else
            for _, p in ipairs(Players:GetPlayers()) do
                removeEsp("Plr_" .. p.Name)
            end
        end
    end

    task.spawn(function()
        while not esp.Closed do
            if esp.Eggs or esp.UsedEggs or esp.OwnEggs or esp.Players then
                pcall(refreshEsp)
            end
            task.wait(2)
        end
    end)

    local espSection = LocalPlayerTab:Section({ Title = "ESP Visuals", Icon = "eye", Box = true, BoxBorder = true, Opened = true })

    espSection:Toggle({
        Title = "Eggs ESP",
        Flag = "ESP_Eggs",
        Value = false,
        Callback = function(val)
            esp.Eggs = val
            esp.UsedEggs = val
            if not val then
                for k in pairs(esp.Cache) do
                    if k:find("^Egg_") and not esp.OwnEggs then removeEsp(k) end
                end
            end
            pcall(refreshEsp)
        end,
    })

    espSection:Dropdown({
        Title = "Eggs Filter",
        Flag = "ESP_EggFilter",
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
            esp.EggFilter = map
            esp.UsedEggFilter = map
            pcall(refreshEsp)
        end,
    })

    espSection:Toggle({
        Title = "Own Eggs ESP",
        Flag = "ESP_OwnEggs",
        Value = false,
        Callback = function(val)
            esp.OwnEggs = val
            if not val then
                for k in pairs(esp.Cache) do
                    if k:find("^Egg_") and not (esp.Eggs or esp.UsedEggs) then removeEsp(k) end
                end
            end
            pcall(refreshEsp)
        end,
    })

    espSection:Toggle({
        Title = "Player ESP",
        Flag = "ESP_Players",
        Value = false,
        Callback = function(val)
            esp.Players = val
            if not val then
                for k in pairs(esp.Cache) do
                    if k:find("^Plr_") then removeEsp(k) end
                end
            else
                pcall(refreshEsp)
            end
        end,
    })

    LhEnv.LH_ESP = esp
    LhEnv.LH_ESPCleanup = function()
        esp.Closed = true
        for k in pairs(esp.Cache) do
            removeEsp(k)
        end
        if esp.Container then pcall(function() esp.Container:Destroy() end) end
        if LhEnv.LH_ESP == esp then LhEnv.LH_ESP = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local anti = {
        Closed = false,
        AntiTrap = false,
        AntiRagdoll = false,
        Connections = {},
    }

    local function clearTraps()
        local debris = Workspace:FindFirstChild("__DEBRIS")
        if debris then
            for _, item in ipairs(debris:GetChildren()) do
                if item.Name:lower():find("trap") then
                    local hb = item:FindFirstChild("Hitbox")
                    if hb then pcall(function() hb:Destroy() end) end
                end
            end
        end
    end

    local function enforceHumanoidState()
        local _, root, humanoid = getCharacterParts()
        if not root or not humanoid then return end
        local state = humanoid:GetState()
        if state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Ragdoll or state == Enum.HumanoidStateType.Physics then
            humanoid.Sit = false
            humanoid.PlatformStand = false
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end)
            pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Running) end)
        end
    end

    table.insert(anti.Connections, RunService.Heartbeat:Connect(function()
        if anti.Closed then return end
        if anti.AntiRagdoll then
            enforceHumanoidState()
        end
    end))

    table.insert(anti.Connections, Workspace.DescendantAdded:Connect(function(inst)
        if anti.Closed or not anti.AntiTrap then return end
        if inst.Name == "Hitbox" and inst.Parent and inst.Parent.Name:lower():find("trap") then
            task.defer(function() pcall(function() inst:Destroy() end) end)
        end
    end))

    LhEnv.LH_Anti = anti
    LhEnv.LH_AntiCleanup = function()
        anti.Closed = true
        for _, conn in ipairs(anti.Connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(anti.Connections)
        if LhEnv.LH_Anti == anti then LhEnv.LH_Anti = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local misc = {
        Closed = false,
        AntiAfkEnabled = true,
        AutoRejoinEnabled = true,
        RejoinDelay = 5,
        AutoExecuteEnabled = true,
        Connections = {},
    }

    local function performRejoin()
        queueScriptExecution()
        local ok = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
        end)
        if not ok then
            pcall(function()
                TeleportService:Teleport(game.PlaceId, LocalPlayer)
            end)
        end
    end

    local function performServerHop()
        queueScriptExecution()
        local placeId = game.PlaceId
        local currentJob = game.JobId
        local url = string.format("https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100", tostring(placeId))
        local candidateServers = {}
        pcall(function()
            local raw = nil
            if httpRequest then
                local res = httpRequest({ Url = url, Method = "GET" })
                if res and res.Body then raw = res.Body end
            elseif type(httpget) == "function" then
                raw = httpget(game, url)
            elseif game.HttpGet then
                raw = game:HttpGet(url)
            end
            if raw then
                local data = HttpService:JSONDecode(raw)
                if data and data.data then
                    for _, s in ipairs(data.data) do
                        if s.id ~= currentJob and s.playing and s.maxPlayers and s.playing < s.maxPlayers then
                            table.insert(candidateServers, s.id)
                        end
                    end
                end
            end
        end)
        if #candidateServers > 0 then
            local target = candidateServers[math.random(1, #candidateServers)]
            TeleportService:TeleportToPlaceInstance(placeId, target, LocalPlayer)
        else
            TeleportService:Teleport(placeId, LocalPlayer)
        end
    end

    local function applyAntiAfk(enabled)
        local getcons = type(getconnections) == "function" and getconnections or (type(get_signal_cons) == "function" and get_signal_cons or nil)
        if not getcons then return end
        pcall(function()
            for _, conn in ipairs(getcons(LocalPlayer.Idled)) do
                if enabled then
                    if conn.Disable then conn:Disable() end
                else
                    if conn.Enable then conn:Enable() end
                end
            end
        end)
    end
    applyAntiAfk(misc.AntiAfkEnabled)

    local isRejoining = false
    local function handleKick()
        if isRejoining or not misc.AutoRejoinEnabled or misc.Closed then return end
        local msg = ""
        pcall(function() msg = GuiService:GetErrorMessage() end)
        if type(msg) == "string" and #msg == 0 then return end
        isRejoining = true
        Notify("Auto Rejoin", string.format("Disconnected/Kicked. Rejoining in %d seconds...", misc.RejoinDelay), "rotate-cw", misc.RejoinDelay)
        task.wait(misc.RejoinDelay)
        if not misc.Closed then
            performRejoin()
        end
    end

    local errorMsgConn = GuiService.ErrorMessageChanged:Connect(function()
        task.defer(handleKick)
    end)
    table.insert(misc.Connections, errorMsgConn)

    pcall(function()
        local promptOverlay = CoreGui:FindFirstChild("RobloxPromptGui") and CoreGui.RobloxPromptGui:FindFirstChild("promptOverlay")
        if promptOverlay then
            local promptConn = promptOverlay.ChildAdded:Connect(function(child)
                if child.Name == "ErrorPrompt" then
                    task.defer(handleKick)
                end
            end)
            table.insert(misc.Connections, promptConn)
        end
    end)

    local teleportConn = LocalPlayer.OnTeleport:Connect(function(teleportState)
        if teleportState == Enum.TeleportState.Started then
            queueScriptExecution()
        elseif teleportState == Enum.TeleportState.Failed then
            resetTeleportQueue()
        end
    end)
    table.insert(misc.Connections, teleportConn)

    local miscSection = MiscTab:Section({
        Title = "Miscellaneous",
        Icon = "wrench",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    miscSection:Toggle({
        Title = "Anti AFK",
        Desc = "Prevents 20-minute idle disconnection",
        Flag = "Misc_AntiAFK",
        Value = true,
        Callback = function(val)
            misc.AntiAfkEnabled = val
            applyAntiAfk(val)
        end,
    })

    miscSection:Toggle({
        Title = "Auto Rejoin When Kicked",
        Desc = "Automatically reconnects if kicked or disconnected",
        Flag = "Misc_AutoRejoin",
        Value = true,
        Callback = function(val)
            misc.AutoRejoinEnabled = val
        end,
    })

    miscSection:Slider({
        Title = "Rejoin Delay (s)",
        Flag = "Misc_RejoinDelay",
        Step = 1,
        Value = { Min = 1, Max = 30, Default = 5 },
        Callback = function(val)
            misc.RejoinDelay = val
        end,
    })

    miscSection:Toggle({
        Title = "Auto Execute On Teleport",
        Desc = "Executes script again after teleport",
        Flag = "Misc_AutoExecute",
        Value = true,
        Callback = function(val)
            misc.AutoExecuteEnabled = val
            autoExecuteOnTeleport = val
        end,
    })

    miscSection:Button({
        Title = "Rejoin Current Server",
        Icon = "rotate-cw",
        Callback = function()
            Notify("Rejoin", "Rejoining current server...", "rotate-cw", 3)
            task.spawn(performRejoin)
        end,
    })

    miscSection:Button({
        Title = "Server Hop (Random)",
        Icon = "shuffle",
        Callback = function()
            Notify("Server Hop", "Finding public server...", "shuffle", 3)
            task.spawn(performServerHop)
        end,
    })

    miscSection:Button({
        Title = "Copy Server Join Script",
        Icon = "clipboard",
        Callback = function()
            local code = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%s, "%s", game.Players.LocalPlayer)', tostring(game.PlaceId), tostring(game.JobId))
            pcall(setclipboard, code)
            Notify("Clipboard", "Copied join code to clipboard.", "clipboard", 3)
        end,
    })

    miscSection:Button({
        Title = "Copy Place & Job ID",
        Icon = "copy",
        Callback = function()
            local info = string.format("PlaceId: %s | JobId: %s", tostring(game.PlaceId), tostring(game.JobId))
            pcall(setclipboard, info)
            Notify("Clipboard", "Copied server info to clipboard.", "copy", 3)
        end,
    })

    LhEnv.LH_Misc = misc
    LhEnv.LH_MiscCleanup = function()
        misc.Closed = true
        applyAntiAfk(false)
        for _, conn in ipairs(misc.Connections) do
            pcall(function() conn:Disconnect() end)
        end
        if LhEnv.LH_Misc == misc then LhEnv.LH_Misc = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local perf = {
        Closed = false,
        NoTextures = false,
        NoFx = false,
        NoLights = false,
        HidePets = false,
        HideMapDetail = false,
        HidePlayers = false,
        NoAccessories = false,
        LowLighting = false,
        LowWater = false,
        LowQuality = false,
        MuteSounds = false,
        FpsCap = 0,
    }

    local ESP_FOLDER_NAME = "LinkhiveESP"

    local PET_RENDER_NAMES = {
        ClientRenderedAssets = true,
        PlacedEggRenders = true,
        PetRenders = true,
    }

    local PROTECTED_NAMES = {
        Plots = true,
        __OBJECTS = true,
        __DEBRIS = true,
        AreaEggSlotsClient = true,
        Terrain = true,
        Camera = true,
        [ESP_FOLDER_NAME] = true,
    }

    local function isDecorativeName(name)
        return name:find("Sakura") ~= nil
            or name:find("Bloomed") ~= nil
            or name:find("Crystals") ~= nil
            or name:find("FXHost") ~= nil
    end

    local function insideEsp(instance)
        local current = instance
        while current and current ~= Workspace do
            if current.Name == ESP_FOLDER_NAME then return true end
            current = current.Parent
        end
        return false
    end

    local function newGroup()
        return { Hidden = {}, Props = {}, Connections = {} }
    end

    local function hideInstance(group, instance)
        if not instance or group.Hidden[instance] ~= nil then return end
        local parent = instance.Parent
        if not parent then return end
        group.Hidden[instance] = parent
        pcall(function() instance.Parent = nil end)
    end

    local function setProp(group, instance, prop, value)
        if not instance then return end
        local ok, old = pcall(function() return instance[prop] end)
        if not ok then return end
        local map = group.Props[instance]
        if not map then
            map = {}
            group.Props[instance] = map
        end
        if map[prop] == nil then map[prop] = old end
        pcall(function() instance[prop] = value end)
    end

    local function restoreGroup(group)
        for _, connection in ipairs(group.Connections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(group.Connections)
        for instance, parent in pairs(group.Hidden) do
            pcall(function() instance.Parent = parent end)
        end
        table.clear(group.Hidden)
        for instance, map in pairs(group.Props) do
            for prop, old in pairs(map) do
                pcall(function() instance[prop] = old end)
            end
        end
        table.clear(group.Props)
    end

    local function batchProcess(items, workerFn, chunkSize, cancelFn)
        chunkSize = chunkSize or 150
        local total = #items
        for i = 1, total, chunkSize do
            if cancelFn and cancelFn() then break end
            local maxIdx = math.min(i + chunkSize - 1, total)
            for j = i, maxIdx do
                workerFn(items[j])
            end
            task.wait()
        end
    end

    local groups = {
        Textures = newGroup(),
        Fx = newGroup(),
        Lights = newGroup(),
        Pets = newGroup(),
        MapDetail = newGroup(),
        Players = newGroup(),
        Accessories = newGroup(),
        Lighting = newGroup(),
        Water = newGroup(),
        Quality = newGroup(),
        Sounds = newGroup(),
    }

    local function stripTexture(instance)
        if insideEsp(instance) then return end
        if instance:IsA("Decal") or instance:IsA("Texture") then
            setProp(groups.Textures, instance, "Transparency", 1)
        elseif instance:IsA("SurfaceAppearance") then
            hideInstance(groups.Textures, instance)
        elseif instance:IsA("MeshPart") then
            if instance.TextureID ~= "" then
                setProp(groups.Textures, instance, "TextureID", "")
            end
            setProp(groups.Textures, instance, "Material", Enum.Material.SmoothPlastic)
        elseif instance:IsA("BasePart") then
            setProp(groups.Textures, instance, "Material", Enum.Material.SmoothPlastic)
            setProp(groups.Textures, instance, "Reflectance", 0)
        end
    end

    local function applyNoTextures(enabled)
        perf.NoTextures = enabled == true
        if not perf.NoTextures then
            restoreGroup(groups.Textures)
            return
        end
        task.spawn(function()
            batchProcess(Workspace:GetDescendants(), stripTexture, 150, function()
                return perf.Closed or not perf.NoTextures
            end)
        end)
        table.insert(groups.Textures.Connections, Workspace.DescendantAdded:Connect(function(instance)
            if perf.Closed or not perf.NoTextures then return end
            task.defer(function()
                if perf.NoTextures and instance.Parent then stripTexture(instance) end
            end)
        end))
    end

    local function isFxClass(instance)
        return instance:IsA("ParticleEmitter")
            or instance:IsA("Trail")
            or instance:IsA("Beam")
            or instance:IsA("Smoke")
            or instance:IsA("Fire")
            or instance:IsA("Sparkles")
    end

    local function stripFx(instance)
        if insideEsp(instance) then return end
        if isFxClass(instance) then
            setProp(groups.Fx, instance, "Enabled", false)
        end
    end

    local function applyNoFx(enabled)
        perf.NoFx = enabled == true
        if not perf.NoFx then
            restoreGroup(groups.Fx)
            return
        end
        task.spawn(function()
            batchProcess(Workspace:GetDescendants(), stripFx, 150, function()
                return perf.Closed or not perf.NoFx
            end)
            if perf.NoFx and not perf.Closed then
                batchProcess(Lighting:GetDescendants(), stripFx, 150, function()
                    return perf.Closed or not perf.NoFx
                end)
            end
        end)
        table.insert(groups.Fx.Connections, Workspace.DescendantAdded:Connect(function(instance)
            if perf.Closed or not perf.NoFx then return end
            task.defer(function()
                if perf.NoFx and instance.Parent then stripFx(instance) end
            end)
        end))
    end

    local function stripLight(instance)
        if insideEsp(instance) then return end
        if instance:IsA("Light") then
            setProp(groups.Lights, instance, "Enabled", false)
        end
    end

    local function applyNoLights(enabled)
        perf.NoLights = enabled == true
        if not perf.NoLights then
            restoreGroup(groups.Lights)
            return
        end
        task.spawn(function()
            batchProcess(Workspace:GetDescendants(), stripLight, 150, function()
                return perf.Closed or not perf.NoLights
            end)
        end)
        table.insert(groups.Lights.Connections, Workspace.DescendantAdded:Connect(function(instance)
            if perf.Closed or not perf.NoLights then return end
            task.defer(function()
                if perf.NoLights and instance.Parent then stripLight(instance) end
            end)
        end))
    end

    local function hideVisualTree(group, rootInst, skipMountedPet)
        local mountedModel = nil
        if skipMountedPet then
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local joint = hrp and hrp:FindFirstChild("PetMountJoint")
            mountedModel = joint and joint.Part1 and joint.Part1.Parent
        end
        for _, desc in ipairs(rootInst:GetDescendants()) do
            if not (mountedModel and desc:IsDescendantOf(mountedModel)) then
                if desc:IsA("BasePart") then
                    setProp(group, desc, "LocalTransparencyModifier", 1)
                elseif desc:IsA("Decal") or desc:IsA("Texture") then
                    setProp(group, desc, "Transparency", 1)
                end
            end
        end
    end

    local function applyHidePets(enabled)
        perf.HidePets = enabled == true
        if not perf.HidePets then
            restoreGroup(groups.Pets)
            return
        end
        for _, child in ipairs(Workspace:GetChildren()) do
            if PET_RENDER_NAMES[child.Name] then
                hideVisualTree(groups.Pets, child, true)
                table.insert(groups.Pets.Connections, child.DescendantAdded:Connect(function(desc)
                    if perf.Closed or not perf.HidePets then return end
                    local char = LocalPlayer.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    local joint = hrp and hrp:FindFirstChild("PetMountJoint")
                    local mountedModel = joint and joint.Part1 and joint.Part1.Parent
                    if mountedModel and desc:IsDescendantOf(mountedModel) then return end
                    if desc:IsA("BasePart") then
                        setProp(groups.Pets, desc, "LocalTransparencyModifier", 1)
                    elseif desc:IsA("Decal") or desc:IsA("Texture") then
                        setProp(groups.Pets, desc, "Transparency", 1)
                    end
                end))
            end
        end
    end

    local function applyHideMapDetail(enabled)
        perf.HideMapDetail = enabled == true
        if not perf.HideMapDetail then
            restoreGroup(groups.MapDetail)
            return
        end
        for _, child in ipairs(Workspace:GetChildren()) do
            if not PROTECTED_NAMES[child.Name] and isDecorativeName(child.Name) then
                hideVisualTree(groups.MapDetail, child, false)
            end
        end
        local objects = Workspace:FindFirstChild("__OBJECTS")
        if objects then
            for _, child in ipairs(objects:GetChildren()) do
                if isDecorativeName(child.Name) then
                    hideVisualTree(groups.MapDetail, child, false)
                end
            end
        end
    end

    local function isOtherCharacter(model)
        local player = Players:GetPlayerFromCharacter(model)
        return player ~= nil and player ~= LocalPlayer
    end

    local function fadeCharacter(character)
        if not character then return end
        for _, instance in ipairs(character:GetDescendants()) do
            if instance:IsA("BasePart") then
                setProp(groups.Players, instance, "LocalTransparencyModifier", 1)
            elseif instance:IsA("Decal") then
                setProp(groups.Players, instance, "Transparency", 1)
            elseif instance:IsA("BillboardGui") then
                setProp(groups.Players, instance, "Enabled", false)
            end
        end
    end

    local function applyHidePlayers(enabled)
        perf.HidePlayers = enabled == true
        if not perf.HidePlayers then
            restoreGroup(groups.Players)
            return
        end
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                fadeCharacter(player.Character)
                table.insert(groups.Players.Connections, player.CharacterAdded:Connect(function(character)
                    if perf.Closed or not perf.HidePlayers then return end
                    task.wait(0.5)
                    if perf.HidePlayers then fadeCharacter(character) end
                end))
            end
        end
        table.insert(groups.Players.Connections, Players.PlayerAdded:Connect(function(player)
            if perf.Closed or not perf.HidePlayers then return end
            table.insert(groups.Players.Connections, player.CharacterAdded:Connect(function(character)
                if perf.Closed or not perf.HidePlayers then return end
                task.wait(0.5)
                if perf.HidePlayers then fadeCharacter(character) end
            end))
        end))

        task.spawn(function()
            while not perf.Closed and perf.HidePlayers do
                for _, player in ipairs(Players:GetPlayers()) do
                    if player ~= LocalPlayer then fadeCharacter(player.Character) end
                end
                task.wait(3)
            end
        end)
    end

    local function stripAccessories(character)
        if not character then return end
        for _, instance in ipairs(character:GetChildren()) do
            if instance:IsA("Accessory") or instance:IsA("Hat") then
                hideInstance(groups.Accessories, instance)
            end
        end
    end

    local function applyNoAccessories(enabled)
        perf.NoAccessories = enabled == true
        if not perf.NoAccessories then
            restoreGroup(groups.Accessories)
            return
        end
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then stripAccessories(player.Character) end
        end
        table.insert(groups.Accessories.Connections, Workspace.ChildAdded:Connect(function(child)
            if perf.Closed or not perf.NoAccessories then return end
            task.defer(function()
                if perf.NoAccessories and isOtherCharacter(child) then
                    task.wait(0.5)
                    stripAccessories(child)
                end
            end)
        end))
    end

    local function applyLowLighting(enabled)
        perf.LowLighting = enabled == true
        if not perf.LowLighting then
            restoreGroup(groups.Lighting)
            return
        end
        setProp(groups.Lighting, Lighting, "GlobalShadows", false)
        setProp(groups.Lighting, Lighting, "Brightness", 1)
        setProp(groups.Lighting, Lighting, "EnvironmentDiffuseScale", 0)
        setProp(groups.Lighting, Lighting, "EnvironmentSpecularScale", 0)
        for _, child in ipairs(Lighting:GetChildren()) do
            if child:IsA("PostEffect") then
                setProp(groups.Lighting, child, "Enabled", false)
            elseif child:IsA("Atmosphere") then
                hideInstance(groups.Lighting, child)
            end
        end
    end

    local function applyLowWater(enabled)
        perf.LowWater = enabled == true
        if not perf.LowWater then
            restoreGroup(groups.Water)
            return
        end
        local terrain = Workspace.Terrain
        setProp(groups.Water, terrain, "WaterWaveSize", 0)
        setProp(groups.Water, terrain, "WaterWaveSpeed", 0)
        setProp(groups.Water, terrain, "WaterReflectance", 0)
        setProp(groups.Water, terrain, "WaterTransparency", 0)
    end

    local function applyLowQuality(enabled)
        perf.LowQuality = enabled == true
        if not perf.LowQuality then
            restoreGroup(groups.Quality)
            return
        end
        pcall(function()
            setProp(groups.Quality, settings().Rendering, "QualityLevel", Enum.QualityLevel.Level01)
        end)
    end

    local function muteSound(instance)
        if instance:IsA("Sound") then
            setProp(groups.Sounds, instance, "Volume", 0)
        end
    end

    local function applyMuteSounds(enabled)
        perf.MuteSounds = enabled == true
        if not perf.MuteSounds then
            restoreGroup(groups.Sounds)
            return
        end
        task.spawn(function()
            batchProcess(Workspace:GetDescendants(), muteSound, 150, function()
                return perf.Closed or not perf.MuteSounds
            end)
            if perf.MuteSounds and not perf.Closed then
                batchProcess(SoundService:GetDescendants(), muteSound, 150, function()
                    return perf.Closed or not perf.MuteSounds
                end)
            end
        end)
        table.insert(groups.Sounds.Connections, Workspace.DescendantAdded:Connect(function(instance)
            if perf.Closed or not perf.MuteSounds then return end
            task.defer(function()
                if perf.MuteSounds and instance.Parent then muteSound(instance) end
            end)
        end))
    end

    local originalFpsCap = nil
    local function applyFpsCap(value)
        local cap = math.floor(tonumber(value) or 0)
        perf.FpsCap = cap
        if type(setfpscap) ~= "function" then return end
        if originalFpsCap == nil and type(getfpscap) == "function" then
            local ok, current = pcall(getfpscap)
            originalFpsCap = ok and tonumber(current) or 60
        end

        pcall(setfpscap, cap <= 0 and (originalFpsCap or 60) or cap)
    end

    local perfSection = MiscTab:Section({
        Title = "Performance / Reduce Lag",
        Icon = "gauge",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    local fpsParagraph = perfSection:Paragraph({
        Title = "FPS Monitor",
        Desc = "Measuring...",
        Image = "activity",
        ImageSize = 26,
    })

    local noTexturesToggle, noFxToggle, noLightsToggle, hidePetsToggle
    local hideMapToggle, hidePlayersToggle, noAccessoriesToggle
    local lowLightingToggle, lowWaterToggle, lowQualityToggle

    local boostBusy = false
    local function setToggle(toggle, value)
        if not toggle then return end
        pcall(function() toggle:Set(value) end)
    end

    perfSection:Toggle({
        Title = "Boost FPS (All Optimizations)",
        Desc = "Turns on every render optimization below at once.",
        Flag = "Misc_PerfBoost",
        Value = false,
        Callback = function(value)
            if boostBusy then return end
            boostBusy = true
            local on = value == true
            task.spawn(function()
                setToggle(noTexturesToggle, on)
                task.wait(0.06)
                setToggle(noFxToggle, on)
                task.wait(0.06)
                setToggle(noLightsToggle, on)
                task.wait(0.06)
                setToggle(hidePetsToggle, on)
                task.wait(0.06)
                setToggle(hideMapToggle, on)
                task.wait(0.06)
                setToggle(noAccessoriesToggle, on)
                task.wait(0.06)
                setToggle(lowLightingToggle, on)
                task.wait(0.06)
                setToggle(lowWaterToggle, on)
                task.wait(0.06)
                setToggle(lowQualityToggle, on)
                boostBusy = false
            end)
        end,
    })

    perfSection:Divider()

    noTexturesToggle = perfSection:Toggle({
        Title = "Remove Textures & Decals",
        Desc = "Clears MeshPart textures, decals and surface appearances.",
        Flag = "Misc_PerfNoTextures",
        Value = false,
        Callback = applyNoTextures,
    })

    noFxToggle = perfSection:Toggle({
        Title = "Disable Particles & Trails",
        Flag = "Misc_PerfNoFx",
        Value = false,
        Callback = applyNoFx,
    })

    noLightsToggle = perfSection:Toggle({
        Title = "Disable Dynamic Lights",
        Flag = "Misc_PerfNoLights",
        Value = false,
        Callback = applyNoLights,
    })

    hidePetsToggle = perfSection:Toggle({
        Title = "Hide Pet / Egg Renders",
        Desc = "Hides pet and placed-egg render folders (client visuals only).",
        Flag = "Misc_PerfHidePets",
        Value = false,
        Callback = applyHidePets,
    })

    hideMapToggle = perfSection:Toggle({
        Title = "Hide Map Decoration",
        Desc = "Hides trees, crystals and other cosmetic map props.",
        Flag = "Misc_PerfHideMapDetail",
        Value = false,
        Callback = applyHideMapDetail,
    })

    hidePlayersToggle = perfSection:Toggle({
        Title = "Hide Other Players",
        Flag = "Misc_PerfHidePlayers",
        Value = false,
        Callback = applyHidePlayers,
    })

    noAccessoriesToggle = perfSection:Toggle({
        Title = "Remove Player Accessories",
        Flag = "Misc_PerfNoAccessories",
        Value = false,
        Callback = applyNoAccessories,
    })

    perfSection:Divider()

    lowLightingToggle = perfSection:Toggle({
        Title = "No Shadows / No Post FX",
        Flag = "Misc_PerfLowLighting",
        Value = false,
        Callback = applyLowLighting,
    })

    lowWaterToggle = perfSection:Toggle({
        Title = "Flat Water",
        Flag = "Misc_PerfLowWater",
        Value = false,
        Callback = applyLowWater,
    })

    lowQualityToggle = perfSection:Toggle({
        Title = "Lowest Graphics Quality",
        Flag = "Misc_PerfLowQuality",
        Value = false,
        Callback = applyLowQuality,
    })

    perfSection:Toggle({
        Title = "Mute Game Sounds",
        Flag = "Misc_PerfMuteSounds",
        Value = false,
        Callback = applyMuteSounds,
    })

    perfSection:Slider({
        Title = "FPS Cap (0 = executor default)",
        Flag = "Misc_PerfFpsCap",
        Step = 5,
        Value = { Min = 0, Max = 360, Default = 0 },
        Callback = applyFpsCap,
    })

    perfSection:Button({
        Title = "Restore Everything",
        Icon = "rotate-ccw",
        Callback = function()
            setToggle(noTexturesToggle, false)
            setToggle(noFxToggle, false)
            setToggle(noLightsToggle, false)
            setToggle(hidePetsToggle, false)
            setToggle(hideMapToggle, false)
            setToggle(hidePlayersToggle, false)
            setToggle(noAccessoriesToggle, false)
            setToggle(lowLightingToggle, false)
            setToggle(lowWaterToggle, false)
            setToggle(lowQualityToggle, false)
            for _, group in pairs(groups) do
                restoreGroup(group)
            end
            applyFpsCap(0)
            Notify("Performance", "All render tweaks reverted.", "rotate-ccw", 4)
        end,
    })

    local fpsConnection = nil
    task.spawn(function()
        local frames = 0
        fpsConnection = RunService.RenderStepped:Connect(function()
            frames += 1
        end)
        while not perf.Closed do
            local start = os.clock()
            frames = 0
            task.wait(1)
            local elapsed = math.max(os.clock() - start, 0.001)
            local fps = math.floor(frames / elapsed + 0.5)
            local active = {}
            if perf.NoTextures then table.insert(active, "textures") end
            if perf.NoFx then table.insert(active, "fx") end
            if perf.NoLights then table.insert(active, "lights") end
            if perf.HidePets then table.insert(active, "pets") end
            if perf.HideMapDetail then table.insert(active, "map") end
            if perf.HidePlayers then table.insert(active, "players") end
            if perf.NoAccessories then table.insert(active, "accessories") end
            if perf.LowLighting then table.insert(active, "shadows") end
            if perf.LowWater then table.insert(active, "water") end
            if perf.LowQuality then table.insert(active, "quality") end
            if perf.MuteSounds then table.insert(active, "sounds") end
            pcall(function()
                fpsParagraph:SetDesc(string.format(
                    "FPS: %d | Cap: %s\nOptimizations: %s",
                    fps,
                    perf.FpsCap > 0 and tostring(perf.FpsCap) or "default",
                    #active > 0 and table.concat(active, ", ") or "none"
                ))
            end)
        end
        pcall(function()
            if fpsConnection then fpsConnection:Disconnect() end
        end)
    end)

    LhEnv.LH_Performance = perf
    LhEnv.LH_PerformanceCleanup = function()
        perf.Closed = true
        pcall(function()
            if fpsConnection then fpsConnection:Disconnect() end
        end)
        for _, group in pairs(groups) do
            restoreGroup(group)
        end
        if originalFpsCap ~= nil and type(setfpscap) == "function" then
            pcall(setfpscap, originalFpsCap)
        end
        if LhEnv.LH_Performance == perf then LhEnv.LH_Performance = nil end
    end
end
task.wait(UI_BUILD_DELAY)


local function isServerEggAvailable(egg)
    if not egg then return false end
    local privateTo = egg:GetAttribute("PrivateTo")
    if privateTo and privateTo ~= LocalPlayer.UserId then
        return false
    end
    if egg:GetAttribute("AdminSpawn") == true then
        local adminEggId = egg:GetAttribute("AdminEggId")
        local collectedAdmin = LocalPlayer:GetAttribute("CollectedAdminEggs")
        if type(adminEggId) == "string" and type(collectedAdmin) == "string" then
            if string.find(collectedAdmin, "," .. adminEggId .. ",", 1, true) ~= nil then
                return false
            end
        end
        return true
    end
    local eggName = egg:GetAttribute("Egg")
    local cycle = tonumber(egg:GetAttribute("Cycle"))
    if eggName and cycle then
        local rawCycles = LocalPlayer:GetAttribute("CollectedEggCycles")
        if type(rawCycles) == "string" and #rawCycles > 0 then
            local ok, decoded = pcall(HttpService.JSONDecode, HttpService, rawCycles)
            if ok and type(decoded) == "table" then
                local claimedCycle = tonumber(decoded[eggName])
                if claimedCycle and cycle <= claimedCycle then
                    return false
                end
            end
        end
    end
    local collected = LocalPlayer:GetAttribute("CollectedEggs")
    if type(collected) == "string" and #collected > 0 and eggName then
        for collectedName in string.gmatch(collected, "([^,]+)") do
            if collectedName == eggName then
                return false
            end
        end
    end
    return true
end

do
    local pickup = {
        Enabled = false,
        Busy = false,
        Closed = false,
        CycleDelay = 0.5,
        TargetEggRarities = { ["All Rarities"] = true },
        TargetEggTypes = { ["All Eggs"] = true },
        MovementMode = "Instant Teleport",
        TweenSpeed = 240,
        AutoMountPet = true,
        ActiveTween = nil,
        SingleCycleRunning = false,
        Status = "Idle",
        StatusLabel = nil,
        EggsPickedUp = 0,
        SortOrder = "Rarest First",
        WeightCondition = "Any Weight",
        TargetWeight = 1.0,
        ReturningToRanch = false,
        -- v3 delivery-validation guards (server returns eggs carried too far from the plot)
        MaxDeliverDistance = 120,   -- horizontal studs from own plot; beyond this the server returns the egg
        OnlyNearestPlot = false,    -- if true, only target eggs whose nearest plot is yours (Voronoi cell)
        BlacklistReturned = true,   -- remember spots the server returned and skip them
    }

    local petAgingMod = nil
    local mutationsMod = nil
    local edrOrigContains = nil
    local unreachableEggs = {}
    -- v3: spots (quantised world positions) where the server returned a carried egg.
    -- The new delivery validation rejects eggs carried too far from the player's plot,
    -- so we remember those spots and stop re-targeting them.
    local returnedSpots = {}
    local RETURNED_SPOT_TTL = 600
    local RETURNED_SPOT_GRID = 40

    local function spotKey(pos)
        if not pos then return nil end
        return string.format("%d_%d", math.floor(pos.X / RETURNED_SPOT_GRID), math.floor(pos.Z / RETURNED_SPOT_GRID))
    end

    local function isReturnedSpot(pos)
        local k = spotKey(pos)
        if not k then return false end
        local t = returnedSpots[k]
        if t and os.clock() >= t then returnedSpots[k] = nil; t = nil end
        return t ~= nil
    end

    local function markReturnedSpot(pos)
        local k = spotKey(pos)
        if k then returnedSpots[k] = os.clock() + RETURNED_SPOT_TTL end
    end

    -- Own-plot territory test: true when the player's plot is the nearest plot to pos.
    local plotCentersCache = nil
    local plotCentersCacheAt = 0
    local function getPlotCenters()
        if plotCentersCache and os.clock() - plotCentersCacheAt < 5 then return plotCentersCache end
        local list = {}
        local plots = Workspace:FindFirstChild("Plots")
        if plots then
            for _, p in ipairs(plots:GetChildren()) do
                local base = p:FindFirstChild("Baseplate")
                local data = p:FindFirstChild("Data")
                local owner = data and data:FindFirstChild("Owner")
                if base then
                    list[#list + 1] = {
                        center = base.CFrame:PointToWorldSpace(Vector3.new(0, 0, 0)),
                        isOwn = (owner and owner.Value == LocalPlayer) or false,
                    }
                end
            end
        end
        plotCentersCache = list
        plotCentersCacheAt = os.clock()
        return list
    end

    local function ownPlotIsNearest(pos)
        if not pos then return true end
        local list = getPlotCenters()
        local own
        for _, pl in ipairs(list) do if pl.isOwn then own = pl end end
        if not own then return true end
        local ownD = ((pos - own.center) * Vector3.new(1, 0, 1)).Magnitude
        for _, pl in ipairs(list) do
            if not pl.isOwn then
                local d = ((pos - pl.center) * Vector3.new(1, 0, 1)).Magnitude
                if d < ownD - 0.001 then return false end
            end
        end
        return true
    end
    local eggBreakTimers = {
        Common = 20,
        Rare = 20,
        Epic = 20,
        Legendary = 20,
        Mythic = 20,
        Mythical = 20,
        Divine = 20,
        Ethereal = 38,
        Secret = 20,
        Robux = 20,
        ["Volcanic Egg"] = 20,
    }

    pcall(function()
        local gs = ReplicatedStorage:FindFirstChild("GameServices")
        if gs and gs:FindFirstChild("PetAging") then
            petAgingMod = require(gs.PetAging)
        end
    end)

    pcall(function()
        local gd = ReplicatedStorage:FindFirstChild("GameData")
        if gd and gd:FindFirstChild("Mutations") then
            mutationsMod = require(gd.Mutations)
        end
        local gen = gd and gd:FindFirstChild("General") and require(gd.General)
        if type(gen) == "table" and type(gen.EggBreakTimer) == "table" then
            for k, v in pairs(gen.EggBreakTimer) do
                if type(v) == "number" then
                    eggBreakTimers[k] = v
                end
            end
        end
    end)

    local collisionGuardHooked = false
    local function patchRideCollisionGuard()
        if collisionGuardHooked then return end
        pcall(function()
            local gs = ReplicatedStorage:FindFirstChild("GameServices")
            local rcgMod = gs and gs:FindFirstChild("RideCollisionGuard")
            local rcg = rcgMod and require(rcgMod)
            if type(rcg) == "table" then
                if type(isreadonly) == "function" and type(setreadonly) == "function" and isreadonly(rcg) then
                    pcall(setreadonly, rcg, false)
                end
                if type(rcg.Attach) == "function" then
                    if not rcg._lhOrigAttach then
                        rcg._lhOrigAttach = rcg.Attach
                    end
                    rcg.Attach = function(...)
                        local p = LhEnv.LH_AutoPickup
                        if p and not p.Closed and (p.Enabled or p.Busy or p.SingleCycleRunning) then
                            return { Disconnect = function() end }
                        end
                        return rcg._lhOrigAttach(...)
                    end
                end
                if type(rcg.RemoveIntoSurface) == "function" then
                    if not rcg._lhOrigRemoveIntoSurface then
                        rcg._lhOrigRemoveIntoSurface = rcg.RemoveIntoSurface
                    end
                    rcg.RemoveIntoSurface = function(...)
                        local p = LhEnv.LH_AutoPickup
                        if p and not p.Closed and (p.Enabled or p.Busy or p.SingleCycleRunning) then
                            return
                        end
                        return rcg._lhOrigRemoveIntoSurface(...)
                    end
                end
                collisionGuardHooked = true
            end
        end)
        pcall(function()
            local gs = ReplicatedStorage:FindFirstChild("GameServices")
            local edrMod = gs and gs:FindFirstChild("EggDeliveryRules")
            local edr = edrMod and require(edrMod)
            if type(edr) == "table" and type(edr.Contains) == "function" then
                if type(isreadonly) == "function" and type(setreadonly) == "function" and isreadonly(edr) then
                    pcall(setreadonly, edr, false)
                end
                if not edr._lhOrigContains then
                    edr._lhOrigContains = edr.Contains
                end
                edrOrigContains = edr._lhOrigContains
                edr.Contains = function(baseplate, pos)
                    local p = LhEnv.LH_AutoPickup
                    if p and not p.Closed and p.ReturningToRanch then
                        return false
                    end
                    return edr._lhOrigContains(baseplate, pos)
                end
            end
        end)
    end

    patchRideCollisionGuard()

    local function getMutationSpeedMult(mutationName)
        if type(mutationName) == "string" and type(mutationsMod) == "table" then
            local mInfo = mutationsMod[mutationName]
            if type(mInfo) == "table" then
                return tonumber(mInfo.SpeedMultiplier or mInfo.Multiplier) or 1
            end
        end
        return 1
    end

    local function getPetRealSpeed(tool)
        if not tool or not tool:IsA("Tool") then return 0 end
        local isPet = false
        pcall(function() isPet = tool:HasTag("Pet") end)
        if not isPet and not tool:GetAttribute("PetKey") then return 0 end

        local petName = tool:GetAttribute("PetName") or tool.Name:match("^(.-)%s*%[") or tool.Name
        local baseSpeed = tonumber(petSpeedMap[petName]) or 0
        local weight = tonumber(tool:GetAttribute("Weight")) or 10
        local mutMult = getMutationSpeedMult(tool:GetAttribute("Mutation"))

        if petAgingMod and type(petAgingMod.RealSpeedFor) == "function" then
            local ok, spd = pcall(petAgingMod.RealSpeedFor, baseSpeed, weight, mutMult)
            if ok and type(spd) == "number" and spd > 0 then
                return spd
            end
        end
        return baseSpeed
    end

    local function findFastestPetTool()
        local bestTool = nil
        local bestSpeed = 0
        local bestKey = nil

        local function scan(container)
            if not container then return end
            for _, item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") then
                    local spd = getPetRealSpeed(item)
                    if spd > bestSpeed then
                        bestSpeed = spd
                        bestTool = item
                        bestKey = item:GetAttribute("PetKey")
                    end
                end
            end
        end

        scan(LocalPlayer.Character)
        scan(LocalPlayer:FindFirstChild("Backpack"))
        return bestTool, bestSpeed, bestKey
    end

    local guardRemountedOnce = false
    local function ensureMountedFastestPet()
        if not pickup.AutoMountPet then return end
        patchRideCollisionGuard()

        local char, root, humanoid = getCharacterParts()
        if not char or not root or not humanoid then return end

        local bestTool, bestSpeed, bestKey = findFastestPetTool()
        if not bestTool or bestSpeed <= 20 then return end

        local remotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        local mountRemote = remotes and remotes:FindFirstChild("Mounting")
        local dismountRemote = remotes and remotes:FindFirstChild("PetDismount")
        if not mountRemote then return end

        local isRiding = LocalPlayer:GetAttribute("IsRiding") == true
        local joint = root:FindFirstChild("PetMountJoint")
        local mountedRig = joint and joint.Part1 and joint.Part1.Parent
        local riddenKey = mountedRig and mountedRig:GetAttribute("PetKey")

        if isRiding and not guardRemountedOnce and dismountRemote then
            guardRemountedOnce = true
            pcall(function() dismountRemote:FireServer() end)
            local t0 = os.clock()
            while LocalPlayer:GetAttribute("IsRiding") == true and os.clock() - t0 < 1.0 do
                task.wait(0.05)
            end
            isRiding = LocalPlayer:GetAttribute("IsRiding") == true
        elseif isRiding and bestKey and riddenKey and riddenKey ~= bestKey and humanoid.WalkSpeed + 10 < bestSpeed and dismountRemote then
            pcall(function() dismountRemote:FireServer() end)
            local t0 = os.clock()
            while LocalPlayer:GetAttribute("IsRiding") == true and os.clock() - t0 < 1.0 do
                task.wait(0.05)
            end
            isRiding = LocalPlayer:GetAttribute("IsRiding") == true
        end

        if not isRiding or humanoid.WalkSpeed <= 25 then
            for _ = 1, 4 do
                if pickup.Closed or (not pickup.Enabled and not pickup.SingleCycleRunning) then break end
                char, root, humanoid = getCharacterParts()
                if not char or not humanoid then break end
                if bestTool.Parent ~= char then
                    pcall(function() humanoid:EquipTool(bestTool) end)
                    task.wait(0.1)
                end
                guardRemountedOnce = true
                pcall(function() mountRemote:FireServer() end)
                local t0 = os.clock()
                while (LocalPlayer:GetAttribute("IsRiding") ~= true or humanoid.WalkSpeed <= 25) and os.clock() - t0 < 0.65 do
                    task.wait(0.05)
                end
                if LocalPlayer:GetAttribute("IsRiding") == true and humanoid.WalkSpeed > 25 then
                    break
                end
            end
        end
    end

    local function getBasketFolder()
        return LocalPlayer:FindFirstChild("Basket")
    end

    local function getCarriedEggCount()
        local b = getBasketFolder()
        return b and #b:GetChildren() or 0
    end

    local function walkToTarget(targetPos, arrivalRadius)
        ensureMountedFastestPet()
        local _, root, humanoid = getCharacterParts()
        if not root or not humanoid then return false end

        local radius = tonumber(arrivalRadius) or 6.5
        local activeControl = { Cancelled = false }
        function activeControl:Cancel()
            self.Cancelled = true
        end
        pickup.ActiveTween = activeControl

        local initialFlatDist = ((targetPos - root.Position) * Vector3.new(1, 0, 1)).Magnitude
        local spd = math.max(humanoid.WalkSpeed or 20, 20)
        local maxDuration = math.clamp((initialFlatDist / math.max(spd * 0.5, 18)) + 5, 6, 35)

        local startClock = os.clock()
        local lastJumpCheckTime = startClock
        local lastJumpCheckPos = root.Position
        local bestRemainingDist = initialFlatDist
        local lastBestDistTime = startClock
        local reached = false

        while not activeControl.Cancelled and not pickup.Closed and (pickup.Enabled or pickup.SingleCycleRunning) do
            _, root, humanoid = getCharacterParts()
            if not root or not humanoid or humanoid.Health <= 0 then
                break
            end

            local now = os.clock()
            if now - startClock > maxDuration then
                break
            end

            local curPos = root.Position
            local flatDelta = Vector3.new(targetPos.X - curPos.X, 0, targetPos.Z - curPos.Z)
            local flatDist = flatDelta.Magnitude
            local vertDiff = math.abs(targetPos.Y - curPos.Y)

            if flatDist <= radius and vertDiff <= 18 then
                reached = true
                break
            end

            if flatDist < bestRemainingDist - 1.5 then
                bestRemainingDist = flatDist
                lastBestDistTime = now
            elseif now - lastBestDistTime > 2.4 then
                break
            end

            if now - lastJumpCheckTime >= 0.35 then
                local moved = ((curPos - lastJumpCheckPos) * Vector3.new(1, 0, 1)).Magnitude
                if moved < 2.5 and flatDist > radius then
                    humanoid.Jump = true
                end
                lastJumpCheckPos = curPos
                lastJumpCheckTime = now
            end

            humanoid:MoveTo(targetPos)
            task.wait(0.05)
        end

        if humanoid and humanoid.Parent then
            pcall(function()
                humanoid:Move(Vector3.zero, false)
            end)
        end

        if pickup.ActiveTween == activeControl then
            pickup.ActiveTween = nil
        end

        return reached
    end

    local function tweenTo(targetPos, speed, arrivalRadius)
        ensureMountedFastestPet()
        local _, root, humanoid = getCharacterParts()
        if not root or not humanoid or humanoid.Health <= 0 then return false end

        local radius = tonumber(arrivalRadius) or 6.5
        local dest = targetPos + Vector3.new(0, 3, 0)
        local startPos = root.Position
        local totalDist = (dest - startPos).Magnitude

        if totalDist <= radius then
            return true
        end

        local spd = tonumber(speed) or tonumber(pickup.TweenSpeed) or 240
        spd = math.clamp(spd, 40, 500)
        local duration = math.max(totalDist / spd, 0.1)

        local activeControl = { Cancelled = false }
        function activeControl:Cancel()
            self.Cancelled = true
        end
        pickup.ActiveTween = activeControl

        local noclipConn = nil
        noclipConn = RunService.Stepped:Connect(function()
            local c = LocalPlayer.Character
            if c then
                for _, part in ipairs(c:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end)

        local startTime = os.clock()
        local reached = false

        while not activeControl.Cancelled and not pickup.Closed and (pickup.Enabled or pickup.SingleCycleRunning) do
            _, root, humanoid = getCharacterParts()
            if not root or not humanoid or humanoid.Health <= 0 then
                break
            end

            local elapsed = os.clock() - startTime
            local alpha = math.clamp(elapsed / duration, 0, 1)

            local currentPos = startPos:Lerp(dest, alpha)
            local joint = root:FindFirstChild("PetMountJoint")
            local petSeat = joint and joint.Part1
            local pet = petSeat and petSeat.Parent
            local petRoot = pet and pet:FindFirstChild("RootPart")

            if petRoot then
                local offset = currentPos - root.Position
                petRoot.CFrame = petRoot.CFrame + offset
                pcall(function()
                    petRoot.AssemblyLinearVelocity = Vector3.zero
                    petRoot.AssemblyAngularVelocity = Vector3.zero
                end)
            else
                root.CFrame = CFrame.new(currentPos)
                pcall(function()
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end)
            end

            if (root.Position - dest).Magnitude <= radius or alpha >= 1 then
                reached = true
                break
            end

            RunService.Heartbeat:Wait()
        end

        if noclipConn then
            noclipConn:Disconnect()
            noclipConn = nil
        end

        if root then
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end)
        end

        if pickup.ActiveTween == activeControl then
            pickup.ActiveTween = nil
        end

        return reached
    end

    local function teleportTo(pos, arrivalRadius)
        ensureMountedFastestPet()
        local _, root, humanoid = getCharacterParts()
        if not root or not humanoid or humanoid.Health <= 0 then return false end

        local radius = tonumber(arrivalRadius) or 6.5
        local dest = pos + Vector3.new(0, 3, 0)

        local joint = root:FindFirstChild("PetMountJoint")
        local petSeat = joint and joint.Part1
        local pet = petSeat and petSeat.Parent
        local petRoot = pet and pet:FindFirstChild("RootPart")

        if petRoot then
            local offset = dest - root.Position
            petRoot.CFrame = petRoot.CFrame + offset
            pcall(function()
                petRoot.AssemblyLinearVelocity = Vector3.zero
                petRoot.AssemblyAngularVelocity = Vector3.zero
            end)
        else
            root.CFrame = CFrame.new(dest)
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end)
        end

        task.wait(0.4)

        _, root, humanoid = getCharacterParts()
        if root then
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end)
            return (root.Position - dest).Magnitude <= math.max(radius, 14)
        end
        return false
    end

    local function moveTo(pos, arrivalRadius)
        local mode = pickup.MovementMode or "Tween"
        if mode == "Instant Teleport" then
            return teleportTo(pos, arrivalRadius)
        elseif mode == "Tween" then
            return tweenTo(pos, pickup.TweenSpeed, arrivalRadius)
        else
            return walkToTarget(pos, arrivalRadius)
        end
    end

    local function isVolcanicEgg(name)
        if not name then return false end
        local lower = string.lower(tostring(name))
        return lower:find("volcan", 1, true) ~= nil or lower:find("volkaris", 1, true) ~= nil
    end

    local function getVolcanoPortalParts()
        local v = Workspace:FindFirstChild("Volcano")
        local entPart = v and v:FindFirstChild("VolcanoEntrance")
        local valPart = v and v:FindFirstChild("VolcanoValidate")
        return entPart, valPart
    end

    local function getVolcanoEnterWaypoints()
        local entPart, valPart = getVolcanoPortalParts()
        local entCF = (entPart and entPart.CFrame) or CFrame.new(-4939.836, 41284.703, -3679.983)
        local valCF = (valPart and valPart.CFrame) or CFrame.new(-4966.714, 41282.770, -3656.444)
        return {
            entCF * CFrame.new(0, 0, -20),
            entCF * CFrame.new(0, 0, -5),
            entCF * CFrame.new(0, 0, 5),
            entCF * CFrame.new(0, 0, 15),
            valCF * CFrame.new(0, 0, -5),
            valCF * CFrame.new(0, 0, 5),
            valCF * CFrame.new(0, 0, 20),
        }
    end

    local function getVolcanoExitWaypoints()
        local entPart, valPart = getVolcanoPortalParts()
        local entCF = (entPart and entPart.CFrame) or CFrame.new(-4939.836, 41284.703, -3679.983)
        local valCF = (valPart and valPart.CFrame) or CFrame.new(-4966.714, 41282.770, -3656.444)
        return {
            valCF * CFrame.new(0, 0, 20),
            valCF * CFrame.new(0, 0, 5),
            valCF * CFrame.new(0, 0, -5),
            entCF * CFrame.new(0, 0, 15),
            entCF * CFrame.new(0, 0, 5),
            entCF * CFrame.new(0, 0, -5),
            entCF * CFrame.new(0, 0, -20),
        }
    end

    local function traverseVolcanoPortal(waypoints, isEntering)
        local _, root = getCharacterParts()
        if not root then return false end
        ensureMountedFastestPet()
        _, root = getCharacterParts()
        local stepWait = 0.25

        for _, destCF in ipairs(waypoints) do
            if pickup.Closed or (not pickup.Enabled and not pickup.SingleCycleRunning) then
                return false
            end
            local joint = root:FindFirstChild("PetMountJoint")
            local petSeat = joint and joint.Part1
            local pet = petSeat and petSeat.Parent
            local petRoot = pet and pet:FindFirstChild("RootPart")

            if petRoot then
                local offset = destCF.Position - root.Position
                petRoot.CFrame = petRoot.CFrame + offset
                pcall(function()
                    petRoot.AssemblyLinearVelocity = destCF.LookVector * (isEntering and -18 or 18)
                    petRoot.AssemblyAngularVelocity = Vector3.zero
                end)
            else
                root.CFrame = destCF
                pcall(function()
                    root.AssemblyLinearVelocity = destCF.LookVector * (isEntering and -18 or 18)
                    root.AssemblyAngularVelocity = Vector3.zero
                end)
            end
            task.wait(stepWait)
        end

        if root then
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end)
        end

        if isEntering then
            local deadline = os.clock() + 3.0
            while os.clock() < deadline and not pickup.Closed and (pickup.Enabled or pickup.SingleCycleRunning) do
                if LocalPlayer:GetAttribute("InVolcano") == true or LocalPlayer:GetAttribute("VolcanoValidated") == true then
                    return true
                end
                task.wait(0.1)
            end
            return LocalPlayer:GetAttribute("InVolcano") == true or LocalPlayer:GetAttribute("VolcanoValidated") == true
        end
        return true
    end

    local function getValidationDelay()
        local pingSec = 0.1
        pcall(function()
            local stats = game:GetService("Stats")
            local pingItem = stats and stats.Network and stats.Network.ServerStatsItem and stats.Network.ServerStatsItem:FindFirstChild("Data Ping")
            if pingItem then
                pingSec = pingItem:GetValue() / 1000
            end
        end)
        return math.clamp(pingSec + 0.20, 0.35, 1.2)
    end

    local function parseEggPos(posVal)
        if typeof(posVal) == "Vector3" then return posVal end
        if type(posVal) ~= "string" then return nil end
        local x, y, z = posVal:match("([^,]+),%s*([^,]+),%s*([^,]+)")
        if x and y and z then
            return Vector3.new(tonumber(x), tonumber(y), tonumber(z))
        end
        return nil
    end

    local function findActiveEggEntry(eggModel, targetPart)
        local activeEggs = ReplicatedStorage:FindFirstChild("ServerData") and ReplicatedStorage.ServerData:FindFirstChild("ActiveEggs")
        if not activeEggs or not targetPart then return nil, 1.0 end
        local closestDist = math.huge
        local closestActive = nil
        local closestWeight = 1.0
        local now = os.clock()
        for _, active in ipairs(activeEggs:GetChildren()) do
            local expireAt = unreachableEggs[active.Name]
            if not expireAt or now >= expireAt then
                local eggName = active:GetAttribute("Egg")
                if eggName == eggModel.Name and isServerEggAvailable(active) then
                    local pos = parseEggPos(active:GetAttribute("Position"))
                    if pos then
                        local d = (targetPart.Position - pos).Magnitude
                        if d < closestDist then
                            closestDist = d
                            closestActive = active
                            closestWeight = tonumber(active:GetAttribute("Weight")) or 1.0
                        end
                    end
                end
            end
        end
        if closestDist <= 25 then
            return closestActive, closestWeight
        end
        return nil, 1.0
    end

    local function matchesEggFilter(eggName, targetPart, eggModel, activeEntry, weightVal)
        if pickup.TargetEggRarities and next(pickup.TargetEggRarities) ~= nil and not pickup.TargetEggRarities["All Rarities"] then
            local r = eggRarityMap[eggName]
            if not r or not pickup.TargetEggRarities[r] then
                return false
            end
        end
        if pickup.TargetEggTypes and next(pickup.TargetEggTypes) ~= nil and not pickup.TargetEggTypes["All Eggs"] then
            if not pickup.TargetEggTypes[eggName] then
                return false
            end
        end
        if pickup.WeightCondition and pickup.WeightCondition ~= "Any Weight" and targetPart and eggModel then
            local w = weightVal or 1.0
            local tw = tonumber(pickup.TargetWeight) or 1.0
            if pickup.WeightCondition == "At least (>=)" then
                if w < tw - 0.01 then return false end
            elseif pickup.WeightCondition == "At most (<=)" then
                if w > tw + 0.01 then return false end
            end
        end
        return true
    end

    local function getClosestPointOnBaseplate(baseplate, fromPos)
        if not baseplate then return Vector3.zero end
        local localPos = baseplate.CFrame:PointToObjectSpace(fromPos)
        local halfX = math.max((baseplate.Size.X / 2) - 4, 2)
        local halfZ = math.max((baseplate.Size.Z / 2) - 4, 2)
        local clampedX = math.clamp(localPos.X, -halfX, halfX)
        local clampedZ = math.clamp(localPos.Z, -halfZ, halfZ)
        local worldPos = baseplate.CFrame:PointToWorldSpace(Vector3.new(clampedX, 0, clampedZ))
        return Vector3.new(worldPos.X, baseplate.Position.Y + 3.0, worldPos.Z)
    end

    local function canDeliverBeforeBreak(eggName, eggPos, ownBaseplate, precalculatedSpeed)
        if not ownBaseplate or not eggPos then return true end
        local isVolcano = isVolcanicEgg(eggName)
        local vertAbovePlot = eggPos.Y - ownBaseplate.Position.Y
        if isVolcano then
            if vertAbovePlot > 1500 or vertAbovePlot < -200 then
                return false
            end
        else
            if vertAbovePlot > 250 or vertAbovePlot < -100 then
                return false
            end
        end
        local rarity = eggRarityMap[eggName] or "Common"
        local breakSec = eggBreakTimers[eggName] or (isVolcano and 20) or eggBreakTimers[rarity] or 20
        local returnDest = getClosestPointOnBaseplate(ownBaseplate, eggPos)
        local returnDist = ((eggPos - returnDest) * Vector3.new(1, 0, 1)).Magnitude

        -- v3: the server now returns any egg carried beyond the deliverable radius of the
        -- player's plot, regardless of movement method or speed. Skip those eggs, plus any
        -- spot the server has already returned this session, so cycles are not wasted.
        if pickup.BlacklistReturned and isReturnedSpot(eggPos) then
            return false
        end
        if pickup.OnlyNearestPlot and not ownPlotIsNearest(eggPos) then
            return false
        end
        if returnDist > (pickup.MaxDeliverDistance or 120) then
            return false
        end

        local effectiveSpd
        if precalculatedSpeed then
            effectiveSpd = precalculatedSpeed
        else
            local _, _, hum = getCharacterParts()
            local currentSpd = (hum and hum.WalkSpeed) or 20
            local _, bestPetSpd = findFastestPetTool()
            effectiveSpd = math.max(currentSpd, pickup.AutoMountPet and bestPetSpd or 20, 20)
        end

        local mode = pickup.MovementMode or "Tween"
        local travelSpd = 240
        if mode == "Instant Teleport" then
            travelSpd = 500
        elseif mode == "Tween" then
            local baseSpeed = math.max(pickup.TweenSpeed or 240, effectiveSpd)
            travelSpd = isVolcano and math.max(baseSpeed, 450) or baseSpeed
        else
            travelSpd = effectiveSpd * 0.88
        end
        local neededSec = returnDist / math.max(travelSpd, 18)
        return neededSec <= (breakSec - 1.5)
    end

    local function getTargetEgg(ownBaseplate)
        local re = Workspace:FindFirstChild("RenderedEggs")
        if not re then return nil, nil, nil end
        local eggs = re:GetChildren()
        if #eggs == 0 then return nil, nil, nil end

        local _, root, hum = getCharacterParts()
        local candidates = {}
        local activeEggsFolder = ReplicatedStorage:FindFirstChild("ServerData") and ReplicatedStorage.ServerData:FindFirstChild("ActiveEggs")
        local now = os.clock()

        local _, bestPetSpd = findFastestPetTool()
        local currentSpd = (hum and hum.WalkSpeed) or 20
        local precomputedSpeed = math.max(currentSpd, pickup.AutoMountPet and bestPetSpd or 20, 20)

        local activeByEggName = nil
        if activeEggsFolder then
            activeByEggName = {}
            for _, active in ipairs(activeEggsFolder:GetChildren()) do
                local expireAt = unreachableEggs[active.Name]
                if not expireAt or now >= expireAt then
                    if isServerEggAvailable(active) then
                        local eggName = active:GetAttribute("Egg")
                        if eggName then
                            local pos = parseEggPos(active:GetAttribute("Position"))
                            if pos then
                                local list = activeByEggName[eggName]
                                if not list then
                                    list = {}
                                    activeByEggName[eggName] = list
                                end
                                table.insert(list, {
                                    active = active,
                                    pos = pos,
                                    weight = tonumber(active:GetAttribute("Weight")) or 1.0,
                                })
                            end
                        end
                    end
                end
            end
        end

        for _, egg in ipairs(eggs) do
            local expireEgg = unreachableEggs[egg]
            if not expireEgg or now >= expireEgg then
                local part = egg:FindFirstChild("Handle") or egg:FindFirstChild("Sphere.002") or egg:FindFirstChild("EggBase") or egg:FindFirstChildWhichIsA("BasePart")
                if part then
                    local eggName = egg.Name
                    local activeEntry = nil
                    local weight = 1.0
                    local pos = part.Position

                    if activeByEggName then
                        local activeList = activeByEggName[eggName]
                        if activeList then
                            local closestDist = math.huge
                            local partPos = part.Position
                            for _, item in ipairs(activeList) do
                                local d = (partPos - item.pos).Magnitude
                                if d < closestDist then
                                    closestDist = d
                                    activeEntry = item.active
                                    weight = item.weight
                                    pos = item.pos
                                    if d <= 2 then break end
                                end
                            end
                            if closestDist > 25 then
                                activeEntry = nil
                                pos = part.Position
                            end
                        end
                    end

                    if (not activeEggsFolder or activeEntry ~= nil) and matchesEggFilter(eggName, part, egg, activeEntry, weight) then
                        if canDeliverBeforeBreak(eggName, pos, ownBaseplate, precomputedSpeed) then
                            table.insert(candidates, {
                                egg = egg,
                                part = part,
                                active = activeEntry,
                                pos = pos,
                                rank = getEggRarityRank(egg),
                            })
                        end
                    end
                end
            end
        end

        if #candidates > 0 then
            table.sort(candidates, function(a, b)
                if pickup.SortOrder == "Closest Distance" then
                    if root then
                        return (a.pos - root.Position).Magnitude < (b.pos - root.Position).Magnitude
                    end
                    return false
                end
                if a.rank ~= b.rank then
                    return a.rank > b.rank
                end
                if root then
                    return (a.pos - root.Position).Magnitude < (b.pos - root.Position).Magnitude
                end
                return false
            end)
            return candidates[1].egg, candidates[1].part, candidates[1].active
        end

        return nil, nil, nil
    end

    local function snapshotEggInventoryIds()
        local ids = {}
        local function scan(container)
            if not container then return end
            for _, item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") then
                    local invId = item:GetAttribute("EggInventoryId")
                    if invId then
                        ids[invId] = item
                    end
                end
            end
        end
        scan(LocalPlayer:FindFirstChild("Backpack"))
        scan(LocalPlayer.Character)
        return ids
    end

    local function findNewClaimedEggTool(beforeIds, eggName)
        local function scan(container)
            if not container then return nil end
            for _, item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") then
                    local invId = item:GetAttribute("EggInventoryId")
                    if invId and not beforeIds[invId] then
                        return item
                    end
                end
            end
            return nil
        end
        return scan(LocalPlayer:FindFirstChild("Backpack")) or scan(LocalPlayer.Character)
    end

    local function executePickupCycle(forceOnce)
        if pickup.Busy or pickup.Closed then return end
        if not pickup.Enabled and not forceOnce then return end
        pickup.Busy = true
        if forceOnce then pickup.SingleCycleRunning = true end

        local ownPlot = findOwnPlot()
        if not ownPlot then
            pickup.Status = "Error: Own plot not found"
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
            pickup.Busy = false
            pickup.SingleCycleRunning = false
            return
        end

        local ownBaseplate = ownPlot:FindFirstChild("Baseplate")
        if not ownBaseplate then
            pickup.Status = "Error: Own plot baseplate not found"
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
            pickup.Busy = false
            pickup.SingleCycleRunning = false
            return
        end

        ensureMountedFastestPet()

        local remotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        local claimRemote = remotes and remotes:FindFirstChild("EggArrivalClaim")
        local pickupRemote = remotes and remotes:FindFirstChild("EggPickup")
        local reusableRemotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Reusable")
        local gameMessageRemote = reusableRemotes and reusableRemotes:FindFirstChild("GameMessage")

        local targetEggName = nil
        local targetSpawnPos = nil
        if getCarriedEggCount() == 0 then
            pickup.Status = "Searching for world eggs..."
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end

            local targetEgg, targetPart, activeEntry = getTargetEgg(ownBaseplate)
            if not targetEgg or not targetPart then
                pickup.Status = "No matching eggs found"
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
                task.wait(1)
                pickup.Busy = false
                pickup.SingleCycleRunning = false
                return
            end

            local eggName = targetEgg.Name
            targetEggName = eggName
            local isVolcano = isVolcanicEgg(eggName)
            local destPos = (activeEntry and parseEggPos(activeEntry:GetAttribute("Position"))) or targetPart.Position
            targetSpawnPos = destPos
            local reached = false

            if isVolcano then
                pickup.Status = "Mimicking volcanic entrance..."
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end

                local entered = traverseVolcanoPortal(getVolcanoEnterWaypoints(), true)
                if not entered then
                    entered = traverseVolcanoPortal(getVolcanoEnterWaypoints(), true)
                end

                pickup.Status = "Moving to egg: " .. eggName
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
                reached = moveTo(destPos, 6.5)
                task.wait(getValidationDelay())
            else
                pickup.Status = "Moving to egg: " .. eggName
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
                reached = moveTo(destPos, 6.5)
            end
            if not reached then
                if activeEntry then
                    unreachableEggs[activeEntry.Name] = os.clock() + 45
                end
                unreachableEggs[targetEgg] = os.clock() + 45
                pickup.Status = "Egg unreachable, skipping..."
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
                pickup.Busy = false
                pickup.SingleCycleRunning = false
                return
            end
            if pickup.Closed or (not pickup.Enabled and not forceOnce) then
                pickup.Busy = false
                pickup.SingleCycleRunning = false
                return
            end

            if activeEntry then
                local dropEndsAt = tonumber(activeEntry:GetAttribute("DropEndsAt")) or 0
                local waitDropStart = os.clock()
                while dropEndsAt > Workspace:GetServerTimeNow() and os.clock() - waitDropStart < 2.5 and not pickup.Closed do
                    task.wait(0.05)
                end
            end

            task.wait(0.35)

            pickup.Status = "Picking up: " .. eggName
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end

            local taken = false
            local abortedReason = nil
            local holdWaitUntil = 0
            local farRefusals = 0
            local lastNudge = 0
            local pickupConn = nil

            if pickupRemote then
                pickupConn = pickupRemote.OnClientEvent:Connect(function(status, reason)
                    if status == "PickedUp" or status == "BasketFull" then
                        taken = true
                    elseif status == "Refused" then
                        local rStr = tostring(reason or ""):lower()
                        if rStr:find("spawn point", 1, true) or rStr:find("too far", 1, true) then
                            farRefusals = farRefusals + 1
                            holdWaitUntil = os.clock() + 0.25
                        elseif rStr:find("hold", 1, true) or rStr:find("wait", 1, true) then
                            holdWaitUntil = os.clock() + 1.1
                        elseif rStr:find("gone", 1, true) or rStr:find("claimed", 1, true) then
                            abortedReason = tostring(reason)
                        end
                    end
                end)
            end

            local pickupDeadline = os.clock() + 8.0
            while os.clock() < pickupDeadline and not pickup.Closed and (pickup.Enabled or forceOnce) do
                if taken or getCarriedEggCount() > 0 then
                    taken = true
                    break
                end
                if abortedReason or (activeEntry and activeEntry.Parent == nil) or targetEgg.Parent == nil then
                    if getCarriedEggCount() > 0 then
                        taken = true
                    end
                    break
                end

                if os.clock() >= holdWaitUntil then
                    if pickupRemote and activeEntry and activeEntry.Parent then
                        local _, curR = getCharacterParts()
                        local hDist = curR and ((destPos - curR.Position) * Vector3.new(1, 0, 1)).Magnitude or 999
                        if hDist > 14 then
                            moveTo(destPos, 6.0)
                            _, curR = getCharacterParts()
                            hDist = curR and ((destPos - curR.Position) * Vector3.new(1, 0, 1)).Magnitude or 999
                        elseif farRefusals > 0 and curR and os.clock() - lastNudge > 1.0 then
                            lastNudge = os.clock()
                            curR.CFrame = CFrame.new(destPos + Vector3.new(0, 2 + (farRefusals % 3), 0))
                            pcall(function()
                                curR.AssemblyLinearVelocity = Vector3.zero
                                curR.AssemblyAngularVelocity = Vector3.zero
                            end)
                        end
                        local dropEnds = tonumber(activeEntry:GetAttribute("DropEndsAt")) or 0
                        if hDist <= 14 and Workspace:GetServerTimeNow() >= dropEnds then
                            local prompt
                            for _, d in ipairs(targetEgg:GetDescendants()) do
                                if d:IsA("ProximityPrompt") then prompt = d; break end
                            end
                            if prompt and type(fireproximityprompt) == "function" then
                                pcall(fireproximityprompt, prompt)
                            end
                            pcall(function()
                                pickupRemote:FireServer(activeEntry.Name)
                            end)
                        end
                    end
                    holdWaitUntil = os.clock() + 0.4
                end
                task.wait(0.08)
            end

            if pickupConn then pickupConn:Disconnect() end

            if not taken and getCarriedEggCount() > 0 then
                taken = true
            end

            if not taken then
                if activeEntry then
                    unreachableEggs[activeEntry.Name] = os.clock() + 30
                end
                unreachableEggs[targetEgg] = os.clock() + 30
                pickup.Status = "Failed to take " .. eggName
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
                task.wait(0.3)
                pickup.Busy = false
                pickup.SingleCycleRunning = false
                return
            end
        end

        if pickup.Closed or (not pickup.Enabled and not forceOnce) then
            pickup.Busy = false
            pickup.SingleCycleRunning = false
            return
        end

        local basketFolder = getBasketFolder()
        local firstCarried = basketFolder and basketFolder:GetChildren()[1]
        local carriedEggName = (firstCarried and firstCarried:GetAttribute("Egg")) or "Egg"

        local beforeInvIds = snapshotEggInventoryIds()
        local depositedByServer = false
        local serverReturnedEgg = false

        local depConn = nil
        if pickupRemote then
            depConn = pickupRemote.OnClientEvent:Connect(function(status)
                if status == "Deposited" then
                    depositedByServer = true
                end
            end)
        end

        local msgConn = nil
        if gameMessageRemote then
            msgConn = gameMessageRemote.OnClientEvent:Connect(function(msgText)
                local lowerMsg = tostring(msgText or ""):lower()
                if lowerMsg:find("returned", 1, true) then
                    serverReturnedEgg = true
                    if pickup.BlacklistReturned then
                        markReturnedSpot(targetSpawnPos)
                    end
                end
            end)
        end

        local isCarryingVolcano = isVolcanicEgg(carriedEggName) or isVolcanicEgg(targetEggName)
        if isCarryingVolcano then
            pickup.Status = "Mimicking volcanic exit door..."
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end

            traverseVolcanoPortal(getVolcanoExitWaypoints(), false)
        end

        pickup.Status = "Returning to ranch..."
        if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end

        local baseplateCenter = ownBaseplate.CFrame:PointToWorldSpace(Vector3.new(0, 0, 0))
        local returnPos = Vector3.new(baseplateCenter.X, ownBaseplate.Position.Y + 3.0, baseplateCenter.Z)
        pickup.ReturningToRanch = true
        local returnSpeed = isCarryingVolcano and math.max(pickup.TweenSpeed or 240, 450) or pickup.TweenSpeed
        local returned = (pickup.MovementMode == "Tween" and tweenTo(returnPos, returnSpeed, 3.5)) or moveTo(returnPos, 3.5)
        if not returned or pickup.Closed or (not pickup.Enabled and not forceOnce) then
            pickup.ReturningToRanch = false
            if depConn then depConn:Disconnect() end
            if msgConn then msgConn:Disconnect() end
            pickup.Busy = false
            pickup.SingleCycleRunning = false
            return
        end

        task.wait(0.35)
        pickup.ReturningToRanch = false

        pickup.Status = "Claiming egg from basket..."
        if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end

        local claimedTool = nil
        local claimDeadline = os.clock() + 6.0
        local lastClaimFire = os.clock() - 0.4
        local lastRepositionTime = 0

        while os.clock() < claimDeadline and not pickup.Closed and (pickup.Enabled or forceOnce) do
            claimedTool = findNewClaimedEggTool(beforeInvIds, carriedEggName)
            if claimedTool or depositedByServer then
                break
            end
            if serverReturnedEgg then
                break
            end

            local bFolder = getBasketFolder()
            local bChildren = bFolder and bFolder:GetChildren() or {}
            if #bChildren == 0 then
                task.wait(0.2)
                claimedTool = findNewClaimedEggTool(beforeInvIds, carriedEggName)
                break
            end

            if claimRemote and os.clock() - lastClaimFire >= 1.0 then
                local _, rPart = getCharacterParts()
                if rPart then
                    local distToCenter = (Vector3.new(rPart.Position.X, returnPos.Y, rPart.Position.Z) - returnPos).Magnitude
                    if distToCenter > 4.5 and os.clock() - lastRepositionTime > 1.0 then
                        lastRepositionTime = os.clock()
                        moveTo(returnPos, 3.5)
                        task.wait(0.2)
                        _, rPart = getCharacterParts()
                    end
                    if rPart and (not edrOrigContains or edrOrigContains(ownBaseplate, rPart.Position)) then
                        local ids = {}
                        for _, item in ipairs(bChildren) do
                            if not item:GetAttribute("Delivering") then
                                table.insert(ids, item.Name)
                            end
                        end
                        if #ids > 0 then
                            lastClaimFire = os.clock()
                            pcall(function()
                                claimRemote:FireServer(Workspace:GetServerTimeNow(), rPart.Position, ids)
                            end)
                        end
                    end
                end
            end
            task.wait(0.1)
        end

        if depConn then depConn:Disconnect() end
        if msgConn then msgConn:Disconnect() end

        if (claimedTool or depositedByServer or (getCarriedEggCount() == 0 and not serverReturnedEgg)) and not pickup.Closed and (pickup.Enabled or forceOnce) then
            pickup.EggsPickedUp = pickup.EggsPickedUp + 1
            pickup.Status = "Delivered " .. carriedEggName .. "!"
            if pickup.StatusLabel then
                pickup.StatusLabel:SetTitle("Status: " .. pickup.Status)
                pickup.StatusLabel:SetDesc("Eggs Picked Up: " .. tostring(pickup.EggsPickedUp))
            end
        elseif serverReturnedEgg then
            if pickup.BlacklistReturned then
                markReturnedSpot(targetSpawnPos)
            end
            pickup.Status = "Server returned " .. carriedEggName .. " (out of delivery range)"
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
        else
            pickup.Status = "Claim failed / egg not found"
            if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: " .. pickup.Status) end
        end

        task.wait(pickup.CycleDelay)
        pickup.Busy = false
        pickup.SingleCycleRunning = false
    end

    task.spawn(function()
        while not pickup.Closed do
            if pickup.Enabled and not pickup.Busy then
                pcall(function() executePickupCycle(false) end)
            end
            task.wait(0.1)
        end
    end)

    local pickupSection = MainTab:Section({ Title = "Auto Pick Up Egg", Icon = "egg", Box = true, BoxBorder = true, Opened = true })

    pickup.StatusLabel = pickupSection:Paragraph({
        Title = "Status: Idle",
        Desc = "Eggs Picked Up: 0",
        Image = "activity",
        ImageSize = 28,
    })

    pickupSection:Toggle({
        Title = "Auto Pick Up Eggs",
        Flag = "Pickup_AutoPickup",
        Value = false,
        Callback = function(val)
            pickup.Enabled = val
            if not val then
                pickup.Status = "Stopped"
                if pickup.StatusLabel then pickup.StatusLabel:SetTitle("Status: Stopped") end
                if pickup.ActiveTween then
                    pcall(function() pickup.ActiveTween:Cancel() end)
                    pickup.ActiveTween = nil
                end
            end
        end,
    })

    pickupSection:Toggle({
        Title = "Auto Mount Best Pet",
        Desc = "Mounts your fastest pet automatically for safe anti-teleport speed",
        Flag = "Pickup_AutoMountPet",
        Value = true,
        Callback = function(val)
            pickup.AutoMountPet = val
        end,
    })

    pickupSection:Dropdown({
        Title = "Target Egg Rarity",
        Flag = "Pickup_TargetEggRarity",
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
            pickup.TargetEggRarities = map
        end,
    })

    pickupSection:Dropdown({
        Title = "Target Egg Type",
        Flag = "Pickup_TargetEggType",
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
            pickup.TargetEggTypes = map
        end,
    })

    pickupSection:Dropdown({
        Title = "Egg Weight Condition",
        Flag = "Pickup_WeightCondition",
        Values = { "Any Weight", "At least (>=)", "At most (<=)" },
        Value = "Any Weight",
        Callback = function(val)
            pickup.WeightCondition = val
        end,
    })

    pickupSection:Slider({
        Title = "Target Egg Weight",
        Flag = "Pickup_TargetWeight",
        Step = 0.05,
        Value = { Min = 0.5, Max = 3.0, Default = 1.0 },
        Callback = function(val)
            pickup.TargetWeight = tonumber(val) or 1.0
        end,
    })

    pickupSection:Dropdown({
        Title = "Priority Mode",
        Flag = "Pickup_PriorityMode",
        Values = { "Rarest First", "Closest Distance" },
        Value = "Rarest First",
        Callback = function(val)
            pickup.SortOrder = val
        end,
    })

    pickupSection:Dropdown({
        Title = "Movement Method",
        Flag = "Pickup_MovementMethod",
        Values = { "Instant Teleport", "Tween" },
        Value = "Instant Teleport",
        Callback = function(val)
            pickup.MovementMode = val
        end,
    })

    pickupSection:Slider({
        Title = "Tween Speed",
        Flag = "Pickup_TweenSpeed",
        Step = 10,
        Value = { Min = 80, Max = 400, Default = 240 },
        Callback = function(val)
            pickup.TweenSpeed = val
        end,
    })

    pickupSection:Slider({
        Title = "Cycle Delay",
        Flag = "Pickup_CycleDelay",
        Step = 0.1,
        Value = { Min = 0.1, Max = 3.0, Default = 0.5 },
        Callback = function(val) pickup.CycleDelay = val end,
    })

    pickupSection:Slider({
        Title = "Max Deliver Distance",
        Desc = "Studs from your plot; the server returns eggs carried further than this",
        Flag = "Pickup_MaxDeliverDistance",
        Step = 10,
        Value = { Min = 50, Max = 3000, Default = 120 },
        Callback = function(val) pickup.MaxDeliverDistance = tonumber(val) or 120 end,
    })

    pickupSection:Toggle({
        Title = "Only My Plot's Territory",
        Desc = "Skip eggs whose nearest plot belongs to another player",
        Flag = "Pickup_OnlyNearestPlot",
        Value = false,
        Callback = function(val) pickup.OnlyNearestPlot = val end,
    })

    pickupSection:Toggle({
        Title = "Skip Returned Spots",
        Desc = "Remember egg spots the server rejected and stop re-targeting them",
        Flag = "Pickup_BlacklistReturned",
        Value = true,
        Callback = function(val) pickup.BlacklistReturned = val end,
    })

    pickupSection:Button({
        Title = "Pick Up Once Now",
        Icon = "crosshair",
        Callback = function()
            if pickup.Busy then
                Notify("Auto Pickup", "Pickup cycle already in progress", "triangle-alert", 2)
                return
            end
            task.spawn(function()
                executePickupCycle(true)
            end)
        end,
    })

    LhEnv.LH_AutoPickup = pickup
    LhEnv.LH_AutoSteal = pickup
    LhEnv.LH_AutoPickupCleanup = function()
        pickup.Closed = true
        pickup.Enabled = false
        if pickup.ActiveTween then
            pcall(function() pickup.ActiveTween:Cancel() end)
            pickup.ActiveTween = nil
        end
        if LhEnv.LH_AutoPickup == pickup then LhEnv.LH_AutoPickup = nil end
        if LhEnv.LH_AutoSteal == pickup then LhEnv.LH_AutoSteal = nil end
    end
    LhEnv.LH_AutoStealCleanup = LhEnv.LH_AutoPickupCleanup
end
task.wait(UI_BUILD_DELAY)

do
    local hop = {
        Enabled = false,
        Closed = false,
        Busy = false,
        ScanDelay = 6,
        WaitForPickup = true,
        Status = "Idle",
        StatusLabel = nil,
    }

    local isEggAvailable = isServerEggAvailable

    local function getActiveServerEggs()
        local found = {}
        local renderedCounts = {}
        local re = Workspace:FindFirstChild("RenderedEggs")
        if re then
            for _, egg in ipairs(re:GetChildren()) do
                renderedCounts[egg.Name] = (renderedCounts[egg.Name] or 0) + 1
            end
        end

        local sd = ReplicatedStorage:FindFirstChild("ServerData")
        local ae = sd and sd:FindFirstChild("ActiveEggs")
        if ae then
            for _, egg in ipairs(ae:GetChildren()) do
                if isEggAvailable(egg) then
                    local name = egg:GetAttribute("Egg")
                    local weight = tonumber(egg:GetAttribute("Weight")) or 1.0
                    if name and renderedCounts[name] and renderedCounts[name] > 0 then
                        renderedCounts[name] = renderedCounts[name] - 1
                        local r = eggRarityMap[name] or "Common"
                        table.insert(found, { Name = name, Rarity = r, Weight = weight })
                    end
                end
            end
        end
        if #found == 0 and re and not ae then
            for _, egg in ipairs(re:GetChildren()) do
                local name = egg.Name
                local r = eggRarityMap[name] or "Common"
                table.insert(found, { Name = name, Rarity = r, Weight = 1.0 })
            end
        end
        return found
    end

    local function checkMatchingEggs()
        local eggs = getActiveServerEggs()
        local matches = {}
        local p = LhEnv.LH_AutoPickup
        local rarities = p and p.TargetEggRarities or { ["All Rarities"] = true }
        local types = p and p.TargetEggTypes or { ["All Eggs"] = true }
        local weightCond = p and p.WeightCondition or "Any Weight"
        local targetWeight = p and tonumber(p.TargetWeight) or 1.0

        for _, entry in ipairs(eggs) do
            local rarityMatch = not rarities or rarities["All Rarities"] or rarities[entry.Rarity]
            local typeMatch = not types or types["All Eggs"] or types[entry.Name]
            local weightMatch = true
            if weightCond == "At least (>=)" then
                weightMatch = (entry.Weight >= targetWeight - 0.01)
            elseif weightCond == "At most (<=)" then
                weightMatch = (entry.Weight <= targetWeight + 0.01)
            end

            if rarityMatch and typeMatch and weightMatch then
                table.insert(matches, entry)
            end
        end
        return matches
    end

    local function executeServerHop()
        if hop.Busy then return end
        hop.Busy = true
        hop.Status = "Finding server..."
        if hop.StatusLabel then hop.StatusLabel:SetTitle("Status: " .. hop.Status) end

        queueScriptExecution()

        local placeId = game.PlaceId
        local currentJob = game.JobId
        local url = string.format("https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100", tostring(placeId))
        local candidateServers = {}

        pcall(function()
            local raw = nil
            if httpRequest then
                local res = httpRequest({ Url = url, Method = "GET" })
                if res and res.Body then raw = res.Body end
            elseif type(httpget) == "function" then
                raw = httpget(game, url)
            elseif game.HttpGet then
                raw = game:HttpGet(url)
            end
            if raw then
                local data = HttpService:JSONDecode(raw)
                if data and data.data then
                    for _, s in ipairs(data.data) do
                        if s.id ~= currentJob and s.playing and s.maxPlayers and s.playing < s.maxPlayers then
                            table.insert(candidateServers, s.id)
                        end
                    end
                end
            end
        end)

        if #candidateServers > 0 then
            local target = candidateServers[math.random(1, #candidateServers)]
            hop.Status = "Teleporting to " .. tostring(target):sub(1, 8) .. "..."
            if hop.StatusLabel then hop.StatusLabel:SetTitle("Status: " .. hop.Status) end
            TeleportService:TeleportToPlaceInstance(placeId, target, LocalPlayer)
        else
            hop.Status = "Teleporting (fallback)..."
            if hop.StatusLabel then hop.StatusLabel:SetTitle("Status: " .. hop.Status) end
            TeleportService:Teleport(placeId, LocalPlayer)
        end

        task.delay(10, function()
            hop.Busy = false
        end)
    end

    task.spawn(function()
        task.wait(hop.ScanDelay)
        while not hop.Closed do
            if hop.Enabled and not hop.Busy then
                local matches = checkMatchingEggs()
                if #matches > 0 then
                    local firstName = matches[1].Name
                    local firstRarity = matches[1].Rarity
                    hop.Status = string.format("Found %d target egg(s)! (%s - %s)", #matches, firstName, firstRarity)
                    if hop.StatusLabel then
                        hop.StatusLabel:SetTitle("Status: " .. hop.Status)
                        hop.StatusLabel:SetDesc("Target eggs present in server. Staying.")
                    end

                    if hop.WaitForPickup and LhEnv.LH_AutoPickup and LhEnv.LH_AutoPickup.Enabled then
                        local waitStart = os.clock()
                        local noMatchCount = 0
                        while hop.Enabled and not hop.Closed do
                            task.wait(2)
                            local curMatches = checkMatchingEggs()
                            if #curMatches == 0 then
                                hop.Status = "Target eggs collected! Preparing to hop..."
                                if hop.StatusLabel then hop.StatusLabel:SetTitle("Status: " .. hop.Status) end
                                task.wait(2)
                                executeServerHop()
                                break
                            end
                            if LhEnv.LH_AutoPickup.Status == "No matching eggs found" then
                                noMatchCount = noMatchCount + 1
                                if noMatchCount >= 3 then
                                    hop.Status = "No collectable eggs remaining. Hopping..."
                                    if hop.StatusLabel then hop.StatusLabel:SetTitle("Status: " .. hop.Status) end
                                    task.wait(1.5)
                                    executeServerHop()
                                    break
                                end
                            else
                                noMatchCount = 0
                            end
                            if os.clock() - waitStart > 45 then
                                hop.Status = "Wait timeout (45s). Hopping..."
                                if hop.StatusLabel then hop.StatusLabel:SetTitle("Status: " .. hop.Status) end
                                task.wait(1.5)
                                executeServerHop()
                                break
                            end
                        end
                    end
                else
                    hop.Status = "No target eggs found. Hopping..."
                    if hop.StatusLabel then
                        hop.StatusLabel:SetTitle("Status: " .. hop.Status)
                        hop.StatusLabel:SetDesc("Initiating server hop...")
                    end
                    task.wait(1.5)
                    if hop.Enabled and not hop.Closed then
                        executeServerHop()
                    end
                end
            end
            task.wait(3)
        end
    end)

    local hopSection = MainTab:Section({
        Title = "Server hop until egg",
        Icon = "globe",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    hop.StatusLabel = hopSection:Paragraph({
        Title = "Status: Idle",
        Desc = "Waiting for configuration...",
        Image = "globe",
        ImageSize = 28,
    })

    hopSection:Toggle({
        Title = "Server Hop Until Egg",
        Desc = "Hops servers until a desired egg is found in the server",
        Flag = "Hop_Enabled",
        Value = false,
        Callback = function(val)
            hop.Enabled = val
            if not val then
                hop.Status = "Stopped"
                if hop.StatusLabel then
                    hop.StatusLabel:SetTitle("Status: Stopped")
                    hop.StatusLabel:SetDesc("Hopping disabled.")
                end
            else
                hop.Status = "Scanning server..."
                if hop.StatusLabel then
                    hop.StatusLabel:SetTitle("Status: " .. hop.Status)
                    hop.StatusLabel:SetDesc("Scanning Eggs...")
                end
            end
        end,
    })

    hopSection:Paragraph({
        Title = "Targets Follow Auto Pickup",
        Desc = "Server Hop automatically scans for the Egg Rarities, Types, and Weights configured in Auto Pick Up Egg.",
        Image = "layers",
        ImageSize = 26,
    })

    hopSection:Slider({
        Title = "Initial Scan Delay (s)",
        Desc = "Wait time after joining for eggs to replicate",
        Flag = "Hop_ScanDelay",
        Step = 1,
        Value = { Min = 2, Max = 20, Default = 6 },
        Callback = function(val)
            hop.ScanDelay = val
        end,
    })

    hopSection:Toggle({
        Title = "Wait For Auto Pickup Before Hopping",
        Desc = "If target eggs are found, wait until picked up before hopping again",
        Flag = "Hop_WaitForPickup",
        Value = true,
        Callback = function(val)
            hop.WaitForPickup = val
        end,
    })

    hopSection:Button({
        Title = "Hop Server Now",
        Icon = "shuffle",
        Callback = function()
            Notify("Server Hop", "Hopping to another server...", "shuffle", 3)
            task.spawn(executeServerHop)
        end,
    })

    hopSection:Button({
        Title = "Check Server Eggs Now",
        Icon = "search",
        Callback = function()
            local matches = checkMatchingEggs()
            if #matches > 0 then
                Notify("Egg Check", string.format("Found %d matching egg(s) in this server!", #matches), "check", 4)
            else
                Notify("Egg Check", "No matching eggs found in this server.", "triangle-alert", 3)
            end
        end,
    })

    LhEnv.LH_ServerHop = hop
    LhEnv.LH_ServerHopCleanup = function()
        hop.Closed = true
        hop.Enabled = false
        if LhEnv.LH_ServerHop == hop then LhEnv.LH_ServerHop = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local hatch = {
        Enabled = false,
        Closed = false,
        HatchedCount = 0,
    }

    local function hatchReadyEggs()
        local ownPlot = findOwnPlot()
        if not ownPlot then return end
        local eggsFolder = ownPlot:FindFirstChild("Eggs")
        if not eggsFolder then return end

        for _, egg in ipairs(eggsFolder:GetChildren()) do
            local handle = egg:FindFirstChild("Handle")
            if handle then
                local hatchPrompt = handle:FindFirstChild("Hatch")
                if hatchPrompt and hatchPrompt:IsA("ProximityPrompt") then
                    pcall(fireproximityprompt, hatchPrompt)
                    pcall(function()
                        local gameRemotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
                        if gameRemotes and gameRemotes:FindFirstChild("Hatch") then
                            gameRemotes.Hatch:FireServer(egg:GetAttribute("EggKey"))
                        end
                    end)
                    hatch.HatchedCount = hatch.HatchedCount + 1
                    task.wait(0.15)
                end
            end
        end
    end

    task.spawn(function()
        while not hatch.Closed do
            if hatch.Enabled then
                pcall(hatchReadyEggs)
            end
            task.wait(2)
        end
    end)

    local hatchSection = MainTab:Section({ Title = "Hatch", Icon = "sparkles", Box = true, BoxBorder = true, Opened = true })

    hatchSection:Toggle({
        Title = "Auto Hatch Ready Eggs",
        Flag = "Hatch_AutoHatch",
        Value = false,
        Callback = function(val) hatch.Enabled = val end,
    })

    hatchSection:Button({
        Title = "Hatch All Ready Eggs Now",
        Icon = "egg",
        Callback = function()
            task.spawn(hatchReadyEggs)
            Notify("Hatch", "Attempted to hatch all ready eggs.", "sparkles", 3)
        end,
    })

    LhEnv.LH_AutoHatch = hatch
    LhEnv.LH_AutoHatchCleanup = function()
        hatch.Closed = true
        hatch.Enabled = false
        if LhEnv.LH_AutoHatch == hatch then LhEnv.LH_AutoHatch = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local place = {
        Enabled = false,
        Closed = false,
        Busy = false,
        Interval = 2,
        CustomMaxCapacity = 10,
        TargetEggRarities = { ["All Rarities"] = true },
        TargetEggTypes = { ["All Eggs"] = true },
        WeightCondition = "Any Weight",
        TargetWeight = 1.0,
        SortOrder = "Rarest First",
        EggsPlaced = 0,
        Status = "Idle",
        StatusLabel = nil,
    }

    local function getPlaceableEggTool()
        local char = LocalPlayer.Character
        local equippedTool = char and char:FindFirstChildOfClass("Tool")
        local candidates = {}

        local function checkTool(tool)
            if not (tool:IsA("Tool") and tool:GetAttribute("EggInventoryId")) then return end
            local rawName = tool:GetAttribute("EggName") or tool.Name
            local baseName = rawName:match("^(.-)%s*%[") or rawName
            baseName = baseName:gsub("%s*Egg$", "") .. " Egg"

            local rName = eggRarityMap and eggRarityMap[baseName] or "Common"
            if place.TargetEggRarities and not place.TargetEggRarities["All Rarities"] and not place.TargetEggRarities[rName] then
                return
            end
            if place.TargetEggTypes and not place.TargetEggTypes["All Eggs"] and not place.TargetEggTypes[baseName] and not place.TargetEggTypes[rawName] then
                return
            end

            local weight = tonumber(tool:GetAttribute("Weight")) or 1.0
            if place.WeightCondition == "At least (>=)" and weight < place.TargetWeight then
                return
            elseif place.WeightCondition == "At most (<=)" and weight > place.TargetWeight then
                return
            end

            local rank = eggRarityRank and eggRarityRank[rName] or 1
            table.insert(candidates, {
                tool = tool,
                rank = rank,
                weight = weight,
                name = baseName,
                equipped = (tool == equippedTool)
            })
        end

        if equippedTool then
            checkTool(equippedTool)
        end

        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then
            for _, tool in ipairs(bp:GetChildren()) do
                checkTool(tool)
            end
        end

        if #candidates == 0 then return nil end

        local sortOrder = place.SortOrder
        table.sort(candidates, function(a, b)
            if a.equipped ~= b.equipped then
                return a.equipped
            end
            if sortOrder == "Lightest First" then
                return a.weight < b.weight
            elseif sortOrder == "Heaviest First" then
                return a.weight > b.weight
            else
                if a.rank ~= b.rank then
                    return a.rank > b.rank
                end
                return a.weight > b.weight
            end
        end)

        return candidates[1].tool
    end

    local function executePlaceEggCycle()
        if place.Busy or place.Closed then return end
        place.Busy = true

        local ownPlot = findOwnPlot()
        if not ownPlot then
            place.Status = "Error: Ranch not found"
            if place.StatusLabel then place.StatusLabel:SetTitle("Status: " .. place.Status) end
            place.Busy = false
            return
        end

        local ownBaseplate = ownPlot:FindFirstChild("Baseplate")
        if not ownBaseplate then
            place.Status = "Error: Ranch baseplate not found"
            if place.StatusLabel then place.StatusLabel:SetTitle("Status: " .. place.Status) end
            place.Busy = false
            return
        end

        local capacity = 5
        local saved = LocalPlayer:FindFirstChild("SavedData")
        local rebirthsVal = saved and saved:FindFirstChild("Rebirths")
        local rebirthsCount = rebirthsVal and tonumber(rebirthsVal.Value) or 0
        capacity = math.max(capacity, (rebirthsCount + 1) * 5)

        local fence = ownPlot:FindFirstChild("Fence")
        local tier = fence and fence:GetAttribute("FenceTier")
        local tierBonus = {
            Wood = 5,
            Gold = 10,
            Diamond = 15,
            Ruby = 20,
            Crystal = 25,
            Sakura = 30,
            Draconic = 35,
        }
        if tier and tierBonus[tier] then
            capacity = math.max(capacity, tierBonus[tier])
        end

        local nestsFolder = ownPlot:FindFirstChild("Nests")
        if nestsFolder then
            local unlocked = 0
            for _, n in ipairs(nestsFolder:GetChildren()) do
                if n.Name == "1" or n:GetAttribute("Unlocked") == true then
                    unlocked = unlocked + 1
                end
            end
            capacity = math.max(capacity, unlocked)
        end

        if place.CustomMaxCapacity and place.CustomMaxCapacity > 0 then
            capacity = math.max(capacity, place.CustomMaxCapacity)
        end

        local eggsFolder = ownPlot:FindFirstChild("Eggs")
        local currentEggs = eggsFolder and #eggsFolder:GetChildren() or 0
        if currentEggs >= capacity then
            place.Status = string.format("Ranch capacity full (%d/%d)", currentEggs, capacity)
            if place.StatusLabel then place.StatusLabel:SetTitle("Status: " .. place.Status) end
            place.Busy = false
            return
        end

        local targetTool = getPlaceableEggTool()
        if not targetTool then
            place.Status = "No matching egg in hand/inventory"
            if place.StatusLabel then place.StatusLabel:SetTitle("Status: " .. place.Status) end
            place.Busy = false
            return
        end

        local char, _, hum = getCharacterParts()
        if not char or not hum then
            place.Busy = false
            return
        end

        if targetTool.Parent ~= char then
            hum:EquipTool(targetTool)
            task.wait(0.2)
        end

        local eggName = targetTool.Name
        place.Status = "Placing " .. eggName .. "..."
        if place.StatusLabel then place.StatusLabel:SetTitle("Status: " .. place.Status) end

        local beforeCount = eggsFolder and #eggsFolder:GetChildren() or 0
        local gameRemotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        local eggPlacedRemote = gameRemotes and gameRemotes:FindFirstChild("EggPlaced")
        if eggPlacedRemote then
            eggPlacedRemote:FireServer({ PlantPosition = ownBaseplate.Position + Vector3.new(0, 2, 0) })
            task.wait(0.35)
            local afterCount = eggsFolder and #eggsFolder:GetChildren() or beforeCount
            if afterCount > beforeCount then
                place.EggsPlaced = place.EggsPlaced + (afterCount - beforeCount)
                place.Status = "Placed: " .. eggName
                if place.StatusLabel then
                    place.StatusLabel:SetTitle("Status: " .. place.Status)
                    place.StatusLabel:SetDesc("Eggs Placed: " .. tostring(place.EggsPlaced))
                end
            else
                place.Status = string.format("Ranch capacity full (%d/%d)", afterCount, math.max(capacity, afterCount))
                if place.StatusLabel then
                    place.StatusLabel:SetTitle("Status: " .. place.Status)
                end
            end
        end

        place.Busy = false
    end

    task.spawn(function()
        while not place.Closed do
            if place.Enabled and not place.Busy then
                pcall(executePlaceEggCycle)
            end
            task.wait(place.Interval)
        end
    end)

    local placeSection = MainTab:Section({ Title = "Auto Place Egg", Icon = "egg", Box = true, BoxBorder = true, Opened = true })

    place.StatusLabel = placeSection:Paragraph({
        Title = "Status: Idle",
        Desc = "Eggs Placed: 0",
        Image = "activity",
        ImageSize = 28,
    })

    placeSection:Toggle({
        Title = "Auto Place Eggs to Ranch",
        Flag = "Place_AutoPlace",
        Value = false,
        Callback = function(val)
            place.Enabled = val
            if not val then
                place.Status = "Stopped"
                if place.StatusLabel then place.StatusLabel:SetTitle("Status: Stopped") end
            end
        end,
    })

    placeSection:Dropdown({
        Title = "Target Egg Rarity",
        Flag = "Place_TargetEggRarity",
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
            place.TargetEggRarities = map
        end,
    })

    placeSection:Dropdown({
        Title = "Target Egg Type",
        Flag = "Place_TargetEggType",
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
            place.TargetEggTypes = map
        end,
    })

    placeSection:Dropdown({
        Title = "Egg Weight Condition",
        Flag = "Place_WeightCondition",
        Values = { "Any Weight", "At least (>=)", "At most (<=)" },
        Value = "Any Weight",
        Callback = function(val)
            place.WeightCondition = val
        end,
    })

    placeSection:Slider({
        Title = "Target Egg Weight",
        Flag = "Place_TargetWeight",
        Step = 0.05,
        Value = { Min = 0.5, Max = 3.0, Default = 1.0 },
        Callback = function(val)
            place.TargetWeight = tonumber(val) or 1.0
        end,
    })

    placeSection:Dropdown({
        Title = "Priority Mode",
        Flag = "Place_PriorityMode",
        Values = { "Rarest First", "Lightest First", "Heaviest First" },
        Value = "Rarest First",
        Callback = function(val)
            place.SortOrder = val
        end,
    })

    placeSection:Slider({
        Title = "Max Ranch Capacity",
        Flag = "Place_MaxEggCapacity",
        Step = 1,
        Value = { Min = 5, Max = 50, Default = 10 },
        Callback = function(val)
            place.CustomMaxCapacity = tonumber(val) or 10
        end,
    })

    placeSection:Slider({
        Title = "Check Interval (s)",
        Flag = "Place_Interval",
        Step = 0.5,
        Value = { Min = 0.5, Max = 10, Default = 2 },
        Callback = function(val)
            place.Interval = val
        end,
    })

    placeSection:Button({
        Title = "Place Egg Once Now",
        Icon = "egg",
        Callback = function()
            task.spawn(executePlaceEggCycle)
            Notify("Place Egg", "Attempted to place matching egg to ranch.", "sparkles", 3)
        end,
    })

    LhEnv.LH_AutoPlaceEgg = place
    LhEnv.LH_AutoPlaceEggCleanup = function()
        place.Closed = true
        place.Enabled = false
        if LhEnv.LH_AutoPlaceEgg == place then LhEnv.LH_AutoPlaceEgg = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local collect = {
        Enabled = false,
        AutoOffline = false,
        AutoIndex = false,
        Closed = false,
    }

    local function collectPets()
        local ownPlot = findOwnPlot()
        if not ownPlot then return end
        local petsFolder = ownPlot:FindFirstChild("Pets")
        local gameRemotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        if not gameRemotes then return end

        if collect.Enabled and LocalPlayer:GetAttribute("AutoCollectCash") ~= true and gameRemotes:FindFirstChild("PetCollect") and petsFolder then
            local _, root = getCharacterParts()
            local baseplate = ownPlot:FindFirstChild("Baseplate")
            if root and baseplate and (root.Position - baseplate.Position).Magnitude <= 80 then
                for _, pet in ipairs(petsFolder:GetChildren()) do
                    local petKey = pet:GetAttribute("PetKey")
                    if type(petKey) == "string" and #petKey > 0 then
                        pcall(function()
                            gameRemotes.PetCollect:FireServer(petKey)
                        end)
                        task.wait(0.05)
                    end
                end
            end
        end

        if collect.AutoOffline and gameRemotes:FindFirstChild("OfflineEarnings") then
            pcall(function() gameRemotes.OfflineEarnings:FireServer() end)
        end

        if collect.AutoIndex and gameRemotes:FindFirstChild("ClaimIndexReward") then
            pcall(function() gameRemotes.ClaimIndexReward:FireServer() end)
        end
    end

    task.spawn(function()
        while not collect.Closed do
            if collect.Enabled or collect.AutoOffline or collect.AutoIndex then
                pcall(collectPets)
            end
            task.wait(3)
        end
    end)

    local collectSection = MainTab:Section({ Title = "Collection & Earnings", Icon = "coins", Box = true, BoxBorder = true, Opened = true })

    collectSection:Toggle({
        Title = "Auto Collect Pet Earnings",
        Flag = "Collect_AutoPetEarnings",
        Value = false,
        Callback = function(val) collect.Enabled = val end,
    })

    collectSection:Toggle({
        Title = "Auto Offline Earnings",
        Flag = "Collect_AutoOffline",
        Value = false,
        Callback = function(val) collect.AutoOffline = val end,
    })

    collectSection:Toggle({
        Title = "Auto Claim Index Rewards",
        Flag = "Collect_AutoIndexRewards",
        Value = false,
        Callback = function(val) collect.AutoIndex = val end,
    })

    LhEnv.LH_AutoCollect = collect
    LhEnv.LH_AutoCollectCleanup = function()
        collect.Closed = true
        collect.Enabled = false
        collect.AutoOffline = false
        collect.AutoIndex = false
        if LhEnv.LH_AutoCollect == collect then LhEnv.LH_AutoCollect = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local auto = {
        Closed = false,
        RebirthEnabled = false,
        RebirthInterval = 1,
        RebirthStatusLabel = nil,
        EquipBestEnabled = false,
        EquipBestInterval = 1,
        UpgradeHatchLuckEnabled = false,
        UpgradeHatchLuckInterval = 1,
        SellEnabled = false,
        SellInterval = 1,
        SellMode = "Specific Rarities",
        SellRarities = { ["Common"] = true, ["Rare"] = true },
        SellThresholdType = "Speed",
        SellCondition = "Less Than (<)",
        SellThresholdValue = 500,
        KeepRebirthPets = true,
        KeepEquipped = true,
        PetsSold = 0,
        SellStatus = "Idle",
        SellStatusLabel = nil,
        SingleSellRunning = false,
    }

    local REBIRTH_PETS = {
        Horse = true,
        Fox = true,
        Unicorn = true,
        Phoenix = true,
        Kitsune = true,
        Dragon = true,
    }

    local function checkPlayerHasPet(petName)
        if not petName or petName == "" then return false end
        local targetLower = petName:lower()

        local saved = LocalPlayer:FindFirstChild("SavedData")
        local ownedPets = saved and saved:FindFirstChild("OwnedPets")
        if ownedPets and type(ownedPets.Value) == "string" then
            for item in string.gmatch(ownedPets.Value, "[^,]+") do
                if item:lower() == targetLower then
                    return true
                end
            end
        end

        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then
            for _, tool in ipairs(bp:GetChildren()) do
                if tool:IsA("Tool") then
                    local tName = tool:GetAttribute("PetName") or tool.Name
                    tName = tName:match("^(.-)%s*%[") or tName
                    if tName:lower() == targetLower then return true end
                end
            end
        end

        local char = LocalPlayer.Character
        if char then
            for _, tool in ipairs(char:GetChildren()) do
                if tool:IsA("Tool") then
                    local tName = tool:GetAttribute("PetName") or tool.Name
                    tName = tName:match("^(.-)%s*%[") or tName
                    if tName:lower() == targetLower then return true end
                end
            end
        end

        local ownPlot = findOwnPlot()
        local petsFolder = ownPlot and ownPlot:FindFirstChild("Pets")
        if petsFolder then
            for _, pet in ipairs(petsFolder:GetChildren()) do
                local pName = pet:GetAttribute("PetName") or pet.Name
                pName = pName:match("^(.-)%s*%[") or pName
                if pName:lower() == targetLower then return true end
            end
        end

        return false
    end

    local function getRebirthInfo()
        local saved = LocalPlayer:FindFirstChild("SavedData")
        local rebirthsVal = saved and saved:FindFirstChild("Rebirths")
        local cashVal = saved and saved:FindFirstChild("Cash")
        local curRebirths = rebirthsVal and tonumber(rebirthsVal.Value) or 0
        local curCash = cashVal and tonumber(cashVal.Value) or 0

        local rData, gData
        pcall(function() rData = require(ReplicatedStorage.GameData.Rebirths) end)
        pcall(function() gData = require(ReplicatedStorage.GameData.General) end)

        local cap = rData and rData.Cap or 6
        if curRebirths >= cap then
            return {
                Maxed = true,
                CurrentRebirths = curRebirths,
                Cap = cap,
                Eligible = false,
                StatusText = string.format("Rebirths: %d/%d (MAX REACHED)", curRebirths, cap),
            }
        end

        local cost = 1000000
        if rData then
            if type(rData.GetCost) == "function" then
                cost = rData.GetCost(curRebirths)
            elseif rData.RiggedCost and rData.RiggedCost[curRebirths + 1] then
                cost = rData.RiggedCost[curRebirths + 1]
            end
        end

        local reqPet = nil
        if gData and gData.RebirthRequirements then
            reqPet = gData.RebirthRequirements[curRebirths + 1]
        end

        local hasPet = reqPet and checkPlayerHasPet(reqPet) or false
        local hasCash = curCash >= cost
        local eligible = hasCash and hasPet

        local statusText = string.format(
            "Rebirth: %d/%d\nNext Cost: $%s (Cash: $%s)\nRequired Pet: %s (%s)",
            curRebirths,
            cap,
            formatCurrency(cost),
            formatCurrency(curCash),
            tostring(reqPet or "None"),
            hasPet and "Owned" or "Missing"
        )

        return {
            Maxed = false,
            CurrentRebirths = curRebirths,
            NextRebirth = curRebirths + 1,
            Cap = cap,
            Cost = cost,
            Cash = curCash,
            RequiredPet = reqPet,
            HasPet = hasPet,
            HasCash = hasCash,
            Eligible = eligible,
            StatusText = statusText,
        }
    end

    local function executeRebirth()
        local info = getRebirthInfo()
        if auto.RebirthStatusLabel then
            auto.RebirthStatusLabel:SetDesc(info.StatusText)
        end
        if info.Maxed or not info.Eligible then
            return false, info.StatusText
        end

        local rem = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game") and ReplicatedStorage.Remotes.Game:FindFirstChild("Rebirth")
        if rem then
            rem:FireServer()
            return true, "Rebirth triggered!"
        end
        return false, "Rebirth remote not found"
    end

    task.spawn(function()
        while not auto.Closed do
            local info = getRebirthInfo()
            if auto.RebirthStatusLabel then
                auto.RebirthStatusLabel:SetDesc(info.StatusText)
            end
            if auto.RebirthEnabled and info.Eligible and not info.Maxed then
                local ok, res = pcall(executeRebirth)
                if ok and res then
                    Notify("Auto Rebirth", "Rebirth performed successfully!", "sparkles", 3)
                end
            end
            task.wait(auto.RebirthInterval)
        end
    end)

    local function getPetNumericValue(toolOrModel, valueType)
        if not toolOrModel then return 0 end
        local rawName = toolOrModel:GetAttribute("PetName") or toolOrModel.Name
        local baseName = rawName:match("^(.-)%s*%[") or rawName
        if valueType == "Speed" then
            local speedVal = toolOrModel:GetAttribute("Speed")
            if speedVal then return tonumber(speedVal) or 0 end
            local sp = toolOrModel:FindFirstChild("Speed")
            if sp and (sp:IsA("NumberValue") or sp:IsA("IntValue")) then return sp.Value end
            local name = toolOrModel.Name
            local matchSpeed = name:match("(%d+)%s*M/s") or name:match("(%d+)%s*m/s")
            if matchSpeed then return tonumber(matchSpeed) or 0 end
            if petSpeedMap and petSpeedMap[baseName] then return tonumber(petSpeedMap[baseName]) or 0 end
            return 0
        elseif valueType == "Rarity" then
            local rarityVal = toolOrModel:GetAttribute("Rarity")
            if rarityVal then return tonumber(rarityVal) or 0 end
            local rar = toolOrModel:FindFirstChild("Rarity")
            if rar and (rar:IsA("NumberValue") or rar:IsA("IntValue")) then return rar.Value end
            local name = toolOrModel.Name
            local matchRarity = name:match("1%s*in%s*(%d+)")
            if matchRarity then return tonumber(matchRarity) or 0 end
            if petSampleMap and petSampleMap[baseName] then return tonumber(petSampleMap[baseName]) or 0 end
            return 0
        end
        return 0
    end

    local function matchesCondition(val, threshold, condition)
        if condition == "Less Than (<)" then
            return val < threshold
        elseif condition == "Less or Equal (<=)" then
            return val <= threshold
        elseif condition == "Greater Than (>)" then
            return val > threshold
        elseif condition == "Greater or Equal (>=)" then
            return val >= threshold
        end
        return val < threshold
    end

    local function getSellablePets()
        local list = {}
        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then
            for _, item in ipairs(bp:GetChildren()) do
                if item:IsA("Tool") and item:GetAttribute("PetKey") and not item:GetAttribute("EggInventoryId") then
                    table.insert(list, item)
                end
            end
        end

        local char = LocalPlayer.Character
        if char and not auto.KeepEquipped then
            for _, item in ipairs(char:GetChildren()) do
                if item:IsA("Tool") and item:GetAttribute("PetKey") and not item:GetAttribute("EggInventoryId") then
                    table.insert(list, item)
                end
            end
        end

        local sellable = {}
        for _, item in ipairs(list) do
            local fav = item:GetAttribute("Favorited")
            if fav == true or tostring(fav) == "true" then
                continue
            end

            local rawName = item:GetAttribute("PetName") or item.Name
            local baseName = rawName:match("^(.-)%s*%[") or rawName

            if auto.KeepRebirthPets and REBIRTH_PETS[baseName] then
                continue
            end

            local petRarity = item:GetAttribute("Rarity")
            if not petRarity or type(petRarity) == "number" then
                petRarity = petRarityMap[baseName]
            end

            local shouldSell = false
            if auto.SellMode == "Sell All Pets" then
                shouldSell = true
            elseif auto.SellMode == "Specific Rarities" then
                if petRarity and auto.SellRarities and auto.SellRarities[petRarity] then
                    shouldSell = true
                end
            elseif auto.SellMode == "Stat Threshold" then
                local val = getPetNumericValue(item, auto.SellThresholdType)
                if matchesCondition(val, auto.SellThresholdValue, auto.SellCondition) then
                    shouldSell = true
                end
            end

            if shouldSell then
                table.insert(sellable, {
                    Tool = item,
                    Key = item:GetAttribute("PetKey"),
                    Name = baseName,
                    FullName = item.Name,
                    Rarity = petRarity or "Unknown",
                    Value = getPetNumericValue(item, "Speed"),
                })
            end
        end
        return sellable
    end

    local function executePetSell()
        local pickupState = LhEnv.LH_AutoPickup
        local basket = LocalPlayer:FindFirstChild("Basket")
        if (pickupState and (pickupState.Busy or pickupState.SingleCycleRunning)) or (basket and #basket:GetChildren() > 0) then
            return
        end

        local richie = Workspace:FindFirstChild("Stalls") and Workspace.Stalls:FindFirstChild("Sell") and Workspace.Stalls.Sell:FindFirstChild("Richie")
        local richieRoot = richie and richie:FindFirstChild("HumanoidRootPart")
        local prompt = richieRoot and richieRoot:FindFirstChildWhichIsA("ProximityPrompt")
        if not prompt or not richieRoot then return end

        local dialogueSelect = ReplicatedStorage:FindFirstChild("Dialogue")
            and ReplicatedStorage.Dialogue:FindFirstChild("Remotes")
            and ReplicatedStorage.Dialogue.Remotes:FindFirstChild("DialogueSelect")
        if not dialogueSelect then return end

        local _, originalRoot = getCharacterParts()
        local originalCF = originalRoot and originalRoot.CFrame or nil

        local function ensureNearRichie()
            local _, curR = getCharacterParts()
            if richieRoot and curR and (curR.Position - richieRoot.Position).Magnitude > 12 then
                pcall(function()
                    curR.AssemblyLinearVelocity = Vector3.zero
                    curR.AssemblyAngularVelocity = Vector3.zero
                    curR.CFrame = richieRoot.CFrame + richieRoot.CFrame.LookVector * 4 + Vector3.new(0, 2, 0)
                end)
                task.wait(0.3)
            end
        end

        if auto.SellMode == "Sell All Pets" then
            ensureNearRichie()

            prompt.HoldDuration = 0
            if type(fireproximityprompt) == "function" then
                pcall(fireproximityprompt, prompt)
            end
            task.wait(getPingSeconds() + 0.5)

            dialogueSelect:FireServer(richie, "I would like to sell my pets")
            task.wait(0.4)

            auto.SellStatus = "Sold all inventory pets"
            if auto.SellStatusLabel then
                auto.SellStatusLabel:SetTitle("Status: " .. auto.SellStatus)
            end
            task.wait(2)
        else
            local items = getSellablePets()
            if #items == 0 then return end

            ensureNearRichie()

            for _, petInfo in ipairs(items) do
                if not auto.SellEnabled and not auto.SingleSellRunning then break end

                local tool = petInfo.Tool
                if tool and tool.Parent then
                    local char = LocalPlayer.Character
                    local chHum = char and char:FindFirstChild("Humanoid")
                    if chHum and tool.Parent ~= char then
                        chHum:EquipTool(tool)
                        task.wait(0.25)
                    end

                    prompt.HoldDuration = 0
                    if type(fireproximityprompt) == "function" then
                        pcall(fireproximityprompt, prompt)
                    end
                    task.wait(getPingSeconds() + 0.5)

                    dialogueSelect:FireServer(richie, "I would like to sell this")
                    task.wait(1)

                    auto.PetsSold = auto.PetsSold + 1
                    auto.SellStatus = "Sold: " .. petInfo.Name .. " [" .. tostring(petInfo.Rarity) .. "]"
                    if auto.SellStatusLabel then
                        auto.SellStatusLabel:SetTitle("Status: " .. auto.SellStatus)
                        auto.SellStatusLabel:SetDesc("Pets Sold: " .. tostring(auto.PetsSold))
                    end

                    task.wait(2)
                end
            end
        end

        if originalCF then
            local _, curRoot = getCharacterParts()
            if curRoot and richieRoot and (curRoot.Position - richieRoot.Position).Magnitude <= 25 then
                pcall(function()
                    curRoot.AssemblyLinearVelocity = Vector3.zero
                    curRoot.AssemblyAngularVelocity = Vector3.zero
                    curRoot.CFrame = originalCF
                end)
            end
        end
    end

    local function equipBestPets()
        local pickupState = LhEnv.LH_AutoPickup
        local basket = LocalPlayer:FindFirstChild("Basket")
        if LocalPlayer:GetAttribute("IsRiding") == true or (pickupState and (pickupState.Enabled or pickupState.Busy or pickupState.SingleCycleRunning)) or (basket and #basket:GetChildren() > 0) then
            return false
        end
        local myPlot = findOwnPlot()
        local baseplate = myPlot and myPlot:FindFirstChild("Baseplate")
        local _, root = getCharacterParts()
        if not baseplate or not root or (root.Position - baseplate.Position).Magnitude > 60 then
            return false
        end
        local pt = LocalPlayer:FindFirstChild("PlayerGui")
            and LocalPlayer.PlayerGui:FindFirstChild("Main")
            and LocalPlayer.PlayerGui.Main:FindFirstChild("PetsTracker")
        local pb = pt and pt:FindFirstChild("PlaceBest")
        if pb then
            if type(firesignal) == "function" then
                pcall(firesignal, pb.Activated)
            else
                local cons = (getconnections or get_signal_cons)(pb.Activated)
                for _, c in ipairs(cons) do pcall(function() c:Fire() end) end
            end
            return true
        end
        return false
    end

    local function upgradeHatchLuck()
        local myPlot = findOwnPlot()
        if not myPlot then return false end
        local hu = myPlot:FindFirstChild("HatchUpgrade")
        local maxUp = hu and hu:FindFirstChild("MaxUpgrade")
        local screen = hu and hu:FindFirstChild("Screen")
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return false end

        local upgraded = false
        for _, sg in ipairs(pg:GetChildren()) do
            if sg:IsA("SurfaceGui") and (sg.Adornee == maxUp or sg.Adornee == screen) then
                local btn = sg:FindFirstChild("Purchase", true) or sg:FindFirstChild("UpgradeLuck", true)
                if btn then
                    if type(firesignal) == "function" then
                        pcall(firesignal, btn.Activated)
                        upgraded = true
                    else
                        local cons = (getconnections or get_signal_cons)(btn.Activated)
                        for _, c in ipairs(cons) do
                            pcall(function() c:Fire() end)
                            upgraded = true
                        end
                    end
                end
            end
        end
        return upgraded
    end

    task.spawn(function()
        while not auto.Closed do
            if auto.SellEnabled then
                pcall(executePetSell)
            end
            task.wait(auto.SellInterval)
        end
    end)

    task.spawn(function()
        while not auto.Closed do
            if auto.EquipBestEnabled then
                pcall(equipBestPets)
            end
            task.wait(auto.EquipBestInterval)
        end
    end)

    task.spawn(function()
        while not auto.Closed do
            if auto.UpgradeHatchLuckEnabled then
                pcall(upgradeHatchLuck)
            end
            task.wait(auto.UpgradeHatchLuckInterval)
        end
    end)

    local equipSection = AutoTab:Section({ Title = "Auto Equip Best Pet", Icon = "paw-print", Box = true, BoxBorder = true, Opened = true })

    equipSection:Toggle({
        Title = "Auto Equip Best Pet on Ranch",
        Flag = "Auto_EquipBestPet",
        Value = false,
        Callback = function(val)
            auto.EquipBestEnabled = val
        end,
    })

    equipSection:Slider({
        Title = "Check Interval (s)",
        Flag = "Auto_EquipBestInterval",
        Step = 1,
        Value = { Min = 1, Max = 15, Default = 5 },
        Callback = function(val)
            auto.EquipBestInterval = val
        end,
    })

    equipSection:Button({
        Title = "Equip Best Pets Now",
        Icon = "paw-print",
        Callback = function()
            local ok = equipBestPets()
            Notify("Equip Best", ok and "Triggered Place Best pets." or "Place Best button not found.", ok and "check" or "triangle-alert", 3)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local hatchLuckSection = AutoTab:Section({ Title = "Auto Upgrade Hatch Luck", Icon = "clover", Box = true, BoxBorder = true, Opened = true })

    hatchLuckSection:Toggle({
        Title = "Auto Upgrade Hatch Luck",
        Flag = "Auto_UpgradeHatchLuck",
        Value = false,
        Callback = function(val)
            auto.UpgradeHatchLuckEnabled = val
        end,
    })

    hatchLuckSection:Slider({
        Title = "Check Interval (s)",
        Flag = "Auto_UpgradeHatchLuckInterval",
        Step = 0.5,
        Value = { Min = 1, Max = 10, Default = 3 },
        Callback = function(val)
            auto.UpgradeHatchLuckInterval = val
        end,
    })

    hatchLuckSection:Button({
        Title = "Upgrade Hatch Luck Now",
        Icon = "sparkles",
        Callback = function()
            local ok = upgradeHatchLuck()
            Notify("Hatch Luck", ok and "Attempted hatch luck upgrade." or "Hatch upgrade station not found.", ok and "check" or "triangle-alert", 3)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local sellSection = AutoTab:Section({ Title = "Auto Sell Pets", Icon = "badge-dollar-sign", Box = true, BoxBorder = true, Opened = true })

    auto.SellStatusLabel = sellSection:Paragraph({
        Title = "Status: Idle",
        Desc = "Pets Sold: 0",
        Image = "badge-dollar-sign",
        ImageSize = 28,
    })

    sellSection:Toggle({
        Title = "Auto Sell Pets",
        Flag = "Auto_SellPets",
        Value = false,
        Callback = function(val)
            auto.SellEnabled = val
            if not val then
                auto.SellStatus = "Stopped"
                if auto.SellStatusLabel then auto.SellStatusLabel:SetTitle("Status: Stopped") end
            end
        end,
    })

    sellSection:Dropdown({
        Title = "Sell Mode",
        Flag = "Auto_SellMode",
        Values = { "Specific Rarities", "Sell All Pets", "Stat Threshold" },
        Value = "Specific Rarities",
        Callback = function(val)
            auto.SellMode = val
        end,
    })

    sellSection:Dropdown({
        Title = "Target Pet Rarities",
        Flag = "Auto_SellTargetRarities",
        Values = petRarities,
        Value = { "Common", "Rare" },
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            auto.SellRarities = map
        end,
    })

    sellSection:Dropdown({
        Title = "Threshold Type",
        Flag = "Auto_SellThresholdType",
        Values = { "Speed", "Rarity" },
        Value = "Speed",
        Callback = function(val)
            auto.SellThresholdType = val
        end,
    })

    sellSection:Dropdown({
        Title = "Comparison Condition",
        Flag = "Auto_SellCondition",
        Values = { "Less Than (<)", "Less or Equal (<=)", "Greater Than (>)", "Greater or Equal (>=)" },
        Value = "Less Than (<)",
        Callback = function(val)
            auto.SellCondition = val
        end,
    })

    sellSection:Input({
        Title = "Threshold Value",
        Placeholder = "Enter numeric value (e.g. 500, 1M, 5B)",
        Value = "500",
        Callback = function(val)
            local n = parseCurrency(val)
            if n then auto.SellThresholdValue = n end
        end,
    })

    sellSection:Toggle({
        Title = "Keep Rebirth Pets",
        Flag = "Auto_SellKeepRebirthPets",
        Desc = "Protects Horse, Fox, Unicorn, Phoenix, Kitsune, Dragon from being sold",
        Value = true,
        Callback = function(val)
            auto.KeepRebirthPets = val
        end,
    })

    sellSection:Toggle({
        Title = "Keep Equipped / Riding Pet",
        Flag = "Auto_SellKeepEquipped",
        Value = true,
        Callback = function(val)
            auto.KeepEquipped = val
        end,
    })

    sellSection:Slider({
        Title = "Sell Interval (s)",
        Flag = "Auto_SellInterval",
        Step = 0.5,
        Value = { Min = 1, Max = 15, Default = 3 },
        Callback = function(val)
            auto.SellInterval = val
        end,
    })

    sellSection:Button({
        Title = "Sell Matching Pets Now",
        Icon = "trash-2",
        Callback = function()
            auto.SingleSellRunning = true
            task.spawn(function()
                executePetSell()
                auto.SingleSellRunning = false
                Notify("Auto Sell", "Completed manual pet sell cycle.", "check", 3)
            end)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local rebirthSection = AutoTab:Section({ Title = "Auto Rebirth", Icon = "repeat", Box = true, BoxBorder = true, Opened = true })

    auto.RebirthStatusLabel = rebirthSection:Paragraph({
        Title = "Rebirth Requirements",
        Desc = "Loading requirements...",
        Image = "repeat",
        ImageSize = 28,
    })

    rebirthSection:Toggle({
        Title = "Auto Rebirth",
        Flag = "Auto_Rebirth",
        Value = false,
        Callback = function(val)
            auto.RebirthEnabled = val
        end,
    })

    rebirthSection:Slider({
        Title = "Check Interval (s)",
        Flag = "Auto_RebirthInterval",
        Step = 0.5,
        Value = { Min = 1, Max = 10, Default = 2 },
        Callback = function(val)
            auto.RebirthInterval = val
        end,
    })

    rebirthSection:Button({
        Title = "Rebirth Now",
        Icon = "zap",
        Callback = function()
            local ok, msg = executeRebirth()
            Notify("Rebirth", msg or (ok and "Rebirth initiated" or "Conditions not met"), ok and "check" or "triangle-alert", 3)
        end,
    })

    LhEnv.LH_AutoRebirth = auto
    LhEnv.LH_AutoSell = auto
    LhEnv.LH_AutoPlot = auto
    LhEnv.LH_AutoRebirthCleanup = function()
        auto.Closed = true
        auto.RebirthEnabled = false
        auto.SellEnabled = false
        auto.EquipBestEnabled = false
        auto.UpgradeHatchLuckEnabled = false
        if LhEnv.LH_AutoRebirth == auto then LhEnv.LH_AutoRebirth = nil end
        if LhEnv.LH_AutoSell == auto then LhEnv.LH_AutoSell = nil end
        if LhEnv.LH_AutoPlot == auto then LhEnv.LH_AutoPlot = nil end
    end
    LhEnv.LH_AutoSellCleanup = LhEnv.LH_AutoRebirthCleanup
    LhEnv.LH_AutoPlotCleanup = LhEnv.LH_AutoRebirthCleanup
end
task.wait(UI_BUILD_DELAY)

do
    local gearPrices = {
        ["Advanced Radar"] = 50,
        ["Jewel Radar"] = 3000,
        ["Royal Radar"] = 20000,
        ["Magic Radar"] = 300000,
        ["Angelic Radar"] = 7000000,
        ["Eternal Radar"] = 30000000,
    }
    local gearNames = {
        "Advanced Radar",
        "Jewel Radar",
        "Royal Radar",
        "Magic Radar",
        "Angelic Radar",
        "Eternal Radar",
    }
    local foodPrices = {
        ["Grass"] = 10,
        ["Bone"] = 1500,
        ["Meat"] = 30000,
        ["Magic Apple"] = 700000,
        ["Dragonfruit"] = 30000000,
    }
    local foodNames = {
        "Grass",
        "Bone",
        "Meat",
        "Magic Apple",
        "Dragonfruit",
    }

    local autoShop = {
        Closed = false,
        BuyGearsEnabled = false,
        BuyFoodsEnabled = false,
        SelectedGears = {},
        SelectedFoods = {},
        ReserveCash = 0,
        CheckInterval = 2,
        ItemsBought = 0,
        Status = "Idle",
        StatusLabel = nil,
    }

    local currentStock = { Gears = {}, Food = {} }
    local stockConn = nil
    pcall(function()
        local remotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        local restockRem = remotes and remotes:FindFirstChild("Restock")
        if restockRem then
            stockConn = restockRem.OnClientEvent:Connect(function(stockData)
                if type(stockData) == "table" then
                    if stockData.Gears then currentStock.Gears = stockData.Gears end
                    if stockData.Food then currentStock.Food = stockData.Food end
                end
            end)
        end
        local shopStockRemote = remotes and remotes:FindFirstChild("ShopStock")
        if shopStockRemote then
            shopStockRemote:FireServer()
        end
    end)

    local function getPlayerCash()
        local saved = LocalPlayer:FindFirstChild("SavedData")
        local cashVal = saved and saved:FindFirstChild("Cash")
        return cashVal and tonumber(cashVal.Value) or 0
    end

    local function purchaseItem(category, itemName, itemPrice)
        local cash = getPlayerCash()
        if cash < (itemPrice + autoShop.ReserveCash) then
            return false, "Insufficient cash"
        end

        local catStock = currentStock[category]
        local entry = catStock and catStock[itemName]
        local amt = type(entry) == "table" and tonumber(entry.Amount) or 0
        if not amt or amt <= 0 then
            return false, "Out of stock"
        end

        local remotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        local buyRemote = remotes and remotes:FindFirstChild("BuyWithCash")
        if buyRemote then
            buyRemote:FireServer(category, itemName)
            autoShop.ItemsBought = autoShop.ItemsBought + 1
            if catStock and catStock[itemName] and catStock[itemName].Amount then
                catStock[itemName].Amount = catStock[itemName].Amount - 1
            end
            return true, "Purchased " .. itemName
        end
        return false, "Buy remote not found"
    end

    local function runPurchaseCycle()
        local cash = getPlayerCash()
        if autoShop.BuyGearsEnabled then
            for gearName, enabled in pairs(autoShop.SelectedGears) do
                if enabled then
                    local price = gearPrices[gearName] or 999999999
                    if cash >= (price + autoShop.ReserveCash) then
                        local ok = purchaseItem("Gears", gearName, price)
                        if ok then
                            autoShop.Status = "Bought " .. gearName
                            if autoShop.StatusLabel then
                                autoShop.StatusLabel:SetTitle("Status: " .. autoShop.Status)
                                autoShop.StatusLabel:SetDesc(string.format("Total Bought: %d | Cash: $%s", autoShop.ItemsBought, formatCurrency(getPlayerCash())))
                            end
                            cash = getPlayerCash()
                            task.wait(0.15)
                        end
                    end
                end
            end
        end

        if autoShop.BuyFoodsEnabled then
            for foodName, enabled in pairs(autoShop.SelectedFoods) do
                if enabled then
                    local price = foodPrices[foodName] or 999999999
                    if cash >= (price + autoShop.ReserveCash) then
                        local ok = purchaseItem("Food", foodName, price)
                        if ok then
                            autoShop.Status = "Bought " .. foodName
                            if autoShop.StatusLabel then
                                autoShop.StatusLabel:SetTitle("Status: " .. autoShop.Status)
                                autoShop.StatusLabel:SetDesc(string.format("Total Bought: %d | Cash: $%s", autoShop.ItemsBought, formatCurrency(getPlayerCash())))
                            end
                            cash = getPlayerCash()
                            task.wait(0.15)
                        end
                    end
                end
            end
        end
    end

    task.spawn(function()
        while not autoShop.Closed do
            if autoShop.BuyGearsEnabled or autoShop.BuyFoodsEnabled then
                pcall(runPurchaseCycle)
            end
            task.wait(autoShop.CheckInterval)
        end
    end)

    local shopSection = AutoTab:Section({
        Title = "Auto Buy Gears & Foods",
        Icon = "shopping-cart",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    autoShop.StatusLabel = shopSection:Paragraph({
        Title = "Status: Idle",
        Desc = "Total Bought: 0",
        Image = "shopping-cart",
        ImageSize = 28,
    })

    shopSection:Toggle({
        Title = "Auto Buy Gears",
        Flag = "Auto_BuyGears",
        Value = false,
        Callback = function(val)
            autoShop.BuyGearsEnabled = val
            if not val and not autoShop.BuyFoodsEnabled then
                autoShop.Status = "Stopped"
                if autoShop.StatusLabel then autoShop.StatusLabel:SetTitle("Status: Stopped") end
            end
        end,
    })

    shopSection:Dropdown({
        Title = "Select Gears to Buy",
        Flag = "Auto_SelectedGears",
        Values = gearNames,
        Value = {},
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            autoShop.SelectedGears = map
        end,
    })

    shopSection:Toggle({
        Title = "Auto Buy Foods",
        Flag = "Auto_BuyFoods",
        Value = false,
        Callback = function(val)
            autoShop.BuyFoodsEnabled = val
            if not val and not autoShop.BuyGearsEnabled then
                autoShop.Status = "Stopped"
                if autoShop.StatusLabel then autoShop.StatusLabel:SetTitle("Status: Stopped") end
            end
        end,
    })

    shopSection:Dropdown({
        Title = "Select Foods to Buy",
        Flag = "Auto_SelectedFoods",
        Values = foodNames,
        Value = {},
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            autoShop.SelectedFoods = map
        end,
    })

    shopSection:Input({
        Title = "Reserve Cash ($)",
        Desc = "Minimum cash balance to preserve (supports K, M, B, T like 500K, 2.5M)",
        Placeholder = "0 (e.g. 500K, 2M)",
        Value = "0",
        Callback = function(val)
            autoShop.ReserveCash = parseCurrency(val)
        end,
    })

    shopSection:Slider({
        Title = "Check Interval (s)",
        Flag = "Auto_BuyCheckInterval",
        Step = 0.5,
        Value = { Min = 1, Max = 15, Default = 2 },
        Callback = function(val)
            autoShop.CheckInterval = val
        end,
    })

    shopSection:Button({
        Title = "Buy Selected Items Now",
        Icon = "shopping-bag",
        Callback = function()
            task.spawn(function()
                runPurchaseCycle()
                Notify("Auto Buy", "Completed purchase check.", "check", 3)
            end)
        end,
    })

    LhEnv.LH_AutoShop = autoShop
    LhEnv.LH_AutoShopCleanup = function()
        autoShop.Closed = true
        autoShop.BuyGearsEnabled = false
        autoShop.BuyFoodsEnabled = false
        if stockConn then pcall(function() stockConn:Disconnect() end) end
        if LhEnv.LH_AutoShop == autoShop then LhEnv.LH_AutoShop = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local FoodsData = {}
    pcall(function()
        local foodsMod = ReplicatedStorage:FindFirstChild("GameData") and ReplicatedStorage.GameData:FindFirstChild("Foods")
        if foodsMod then FoodsData = require(foodsMod) end
    end)

    local autoFeed = {
        Closed = false,
        Enabled = false,
        TargetMode = "All Plot Pets",
        AllowedFoods = { ["All Foods"] = true },
        FeedInterval = 1,
        PetsFed = 0,
        SingleFeedRunning = false,
        Status = "Idle",
        StatusLabel = nil,
    }

    local function getPlayerFoodTools()
        local tools = {}
        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then
            for _, item in ipairs(bp:GetChildren()) do
                if item:IsA("Tool") and (item:HasTag("Food") or FoodsData[item.Name]) then
                    if autoFeed.AllowedFoods["All Foods"] or autoFeed.AllowedFoods[item.Name] then
                        table.insert(tools, item)
                    end
                end
            end
        end
        local char = LocalPlayer.Character
        if char then
            for _, item in ipairs(char:GetChildren()) do
                if item:IsA("Tool") and (item:HasTag("Food") or FoodsData[item.Name]) then
                    if autoFeed.AllowedFoods["All Foods"] or autoFeed.AllowedFoods[item.Name] then
                        table.insert(tools, item)
                    end
                end
            end
        end
        return tools
    end

    local function getTargetPets()
        local targets = {}
        local myPlot = findOwnPlot()
        if autoFeed.TargetMode ~= "Equipped / Riding Pet Only" and myPlot and myPlot:FindFirstChild("Pets") then
            for _, pet in ipairs(myPlot.Pets:GetChildren()) do
                local petKey = pet:GetAttribute("PetKey")
                if petKey then
                    table.insert(targets, { Key = petKey, Name = pet.Name, Mounted = false })
                end
            end
        end
        if autoFeed.TargetMode ~= "All Plot Pets" then
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local joint = hrp and hrp:FindFirstChild("PetMountJoint")
            local mPart = joint and joint.Part1 and joint.Part1.Parent
            local mountedKey = mPart and mPart:GetAttribute("PetKey")
            if mountedKey then
                table.insert(targets, { Key = mountedKey, Name = mPart.Name, Mounted = true })
            end
        end
        return targets
    end

    local function executeFeedCycle()
        local pickupState = LhEnv.LH_AutoPickup
        local basket = LocalPlayer:FindFirstChild("Basket")
        if (pickupState and (pickupState.Busy or pickupState.SingleCycleRunning)) or (basket and #basket:GetChildren() > 0) then
            return false, "AutoPickup busy"
        end

        local foodTools = getPlayerFoodTools()
        if #foodTools == 0 then
            autoFeed.Status = "No foods in inventory"
            if autoFeed.StatusLabel then
                autoFeed.StatusLabel:SetTitle("Status: " .. autoFeed.Status)
                autoFeed.StatusLabel:SetDesc("Waiting for food in inventory...")
            end
            return false, "No foods"
        end

        local gameRemotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
        local feedRemote = gameRemotes and gameRemotes:FindFirstChild("FeedPet")
        if not feedRemote then return false, "Feed remote not found" end

        local myPlot = findOwnPlot()
        if not myPlot then return false, "Ranch not found" end

        local baseplate = myPlot:FindFirstChild("Baseplate")
        local _, root = getCharacterParts()
        if baseplate and root then
            local dist = (root.Position - baseplate.Position).Magnitude
            if dist > 45 then
                autoFeed.Status = "Teleporting to ranch..."
                if autoFeed.StatusLabel then autoFeed.StatusLabel:SetTitle("Status: " .. autoFeed.Status) end
                teleportToPlot()
                task.wait(0.25)
            end
        end

        local targets = getTargetPets()
        if #targets == 0 then
            autoFeed.Status = "No target pets found"
            if autoFeed.StatusLabel then
                autoFeed.StatusLabel:SetTitle("Status: " .. autoFeed.Status)
            end
            return false, "No target pets"
        end

        local fedCount = 0
        local foodIndex = 1
        local totalAvailableFoods = #foodTools

        for _, target in ipairs(targets) do
            if autoFeed.Closed or (not autoFeed.Enabled and not autoFeed.SingleFeedRunning) then break end
            if foodIndex > totalAvailableFoods then break end
            local foodTool = foodTools[foodIndex]
            if not (foodTool and foodTool.Parent) then
                foodTools = getPlayerFoodTools()
                totalAvailableFoods = #foodTools
                foodIndex = 1
                foodTool = foodTools[1]
                if not foodTool then break end
            end

            if target.Mounted then
                feedRemote:FireServer(target.Key, foodTool.Name, true)
            else
                feedRemote:FireServer(target.Key, foodTool.Name)
            end

            foodIndex = foodIndex + 1
            autoFeed.PetsFed = autoFeed.PetsFed + 1
            fedCount = fedCount + 1
            task.wait(0.08)
        end

        autoFeed.Status = string.format("Fed %d pets", fedCount)
        if autoFeed.StatusLabel then
            autoFeed.StatusLabel:SetTitle("Status: " .. autoFeed.Status)
            autoFeed.StatusLabel:SetDesc(string.format("Total Fed: %d | Remaining Foods: %d", autoFeed.PetsFed, math.max(0, totalAvailableFoods - fedCount)))
        end
        return true, string.format("Fed %d pets", fedCount)
    end

    task.spawn(function()
        while not autoFeed.Closed do
            if autoFeed.Enabled then
                pcall(executeFeedCycle)
            end
            task.wait(autoFeed.FeedInterval)
        end
    end)

    local feedSection = AutoTab:Section({
        Title = "Auto Feed Pets",
        Icon = "utensils",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    autoFeed.StatusLabel = feedSection:Paragraph({
        Title = "Status: Idle",
        Desc = "Total Pets Fed: 0",
        Image = "utensils",
        ImageSize = 28,
    })

    feedSection:Toggle({
        Title = "Auto Feed Pets",
        Desc = "Automatically feeds pets with food from player's inventory",
        Flag = "Auto_FeedPets",
        Value = false,
        Callback = function(val)
            autoFeed.Enabled = val
            if not val then
                autoFeed.Status = "Stopped"
                if autoFeed.StatusLabel then autoFeed.StatusLabel:SetTitle("Status: Stopped") end
            else
                autoFeed.Status = "Feeding..."
                if autoFeed.StatusLabel then autoFeed.StatusLabel:SetTitle("Status: Feeding...") end
            end
        end,
    })

    feedSection:Dropdown({
        Title = "Target Pets",
        Flag = "Auto_FeedTargetMode",
        Values = { "All Plot Pets", "Equipped / Riding Pet Only", "All Pets (Plot + Riding)" },
        Value = "All Plot Pets",
        Callback = function(val)
            autoFeed.TargetMode = val
        end,
    })

    feedSection:Dropdown({
        Title = "Allowed Foods",
        Flag = "Auto_FeedAllowedFoods",
        Values = { "All Foods", "Grass", "Bone", "Meat", "Magic Apple", "Dragonfruit" },
        Value = { "All Foods" },
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            if next(map) == nil then map["All Foods"] = true end
            autoFeed.AllowedFoods = map
        end,
    })

    feedSection:Slider({
        Title = "Feed Interval (s)",
        Flag = "Auto_FeedInterval",
        Step = 0.5,
        Value = { Min = 0.5, Max = 10, Default = 1 },
        Callback = function(val)
            autoFeed.FeedInterval = val
        end,
    })

    feedSection:Button({
        Title = "Feed Pets Once Now",
        Icon = "utensils",
        Callback = function()
            autoFeed.SingleFeedRunning = true
            task.spawn(function()
                local ok, msg = executeFeedCycle()
                autoFeed.SingleFeedRunning = false
                Notify("Auto Feed", ok and tostring(msg) or "Could not feed pets.", ok and "check" or "triangle-alert", 3)
            end)
        end,
    })

    LhEnv.LH_AutoFeed = autoFeed
    LhEnv.LH_AutoFeedCleanup = function()
        autoFeed.Closed = true
        autoFeed.Enabled = false
        if LhEnv.LH_AutoFeed == autoFeed then LhEnv.LH_AutoFeed = nil end
    end
end
task.wait(UI_BUILD_DELAY)

do
    local WEBHOOK_CONFIG_FILE = DATA_FOLDER .. "/WebhookConfig.json"

    local webhookState = {
        Enabled = false,
        Url = "",
        UserId = "",
        PingMode = "None",
        NotifyEggs = true,
        NotifyRadars = true,
        NotifyFoods = true,
        NotifyTools = true,
        SelectedEggs = { ["All Eggs"] = true },
        SelectedEggRarities = { ["All Rarities"] = true },
        SelectedRadars = { ["All Radars"] = true },
        SelectedFoods = { ["All Foods"] = true },
        MinEggWeight = 0,
    }

    local savedCfg = ReadJson(WEBHOOK_CONFIG_FILE, nil)
    if type(savedCfg) == "table" then
        for k, v in pairs(savedCfg) do
            webhookState[k] = v
        end
    end

    local function saveWebhookConfig()
        WriteJson(WEBHOOK_CONFIG_FILE, webhookState)
    end

    local radarNamesList = {
        "All Radars",
        "Advanced Radar",
        "Jewel Radar",
        "Royal Radar",
        "Magic Radar",
        "Angelic Radar",
        "Eternal Radar",
    }

    local foodNamesList = {
        "All Foods",
        "Grass",
        "Bone",
        "Meat",
        "Magic Apple",
        "Dragonfruit",
    }

    local sendDiscordWebhook = MV_OMIT(function(payload)
        local url = string.gsub(webhookState.Url or "", "^%s*(.-)%s*$", "%1")
        if url == "" then return false, "Webhook URL is empty" end
        if not (url:find("^https://.*discord.*%.com/api/webhooks/") or url:find("^https://discordapp%.com/api/webhooks/")) then
            return false, "Invalid Discord webhook URL"
        end
        if not httpRequest then return false, "HTTP request function unavailable" end

        local encOk, bodyStr = pcall(HttpService.JSONEncode, HttpService, payload)
        if not encOk or not bodyStr then return false, "JSON encode failed" end

        local reqOk, reqRes = pcall(httpRequest, {
            Url = url,
            Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = bodyStr,
        })
        if not reqOk then return false, "Request error: " .. tostring(reqRes) end
        local status = reqRes and (reqRes.StatusCode or reqRes.Status)
        if status and status >= 200 and status < 300 then
            return true, "Success"
        else
            return false, "Discord returned code " .. tostring(status)
        end
    end)

    local formatDiscordMessage = MV_OMIT(function(itemData)
        local pingContent = nil
        if webhookState.PingMode == "User ID" and webhookState.UserId and webhookState.UserId ~= "" then
            pingContent = string.format("<@%s>", webhookState.UserId)
        elseif webhookState.PingMode == "@here" then
            pingContent = "@here"
        elseif webhookState.PingMode == "@everyone" then
            pingContent = "@everyone"
        end

        local fields = {
            { name = "Item Name", value = string.format("`%s`", itemData.name or "Unknown"), inline = true },
            { name = "Category", value = string.format("`%s`", itemData.category or "Item"), inline = true },
        }

        if itemData.rarity then
            table.insert(fields, { name = "Rarity", value = string.format("`%s`", tostring(itemData.rarity)), inline = true })
        end
        if itemData.weight then
            table.insert(fields, { name = "Weight", value = string.format("`%.2f`", tonumber(itemData.weight) or 1.0), inline = true })
        end

        local playerName = LocalPlayer and LocalPlayer.Name or "Unknown"
        local playerDisplayName = LocalPlayer and LocalPlayer.DisplayName or playerName
        table.insert(fields, { name = "Player", value = string.format("%s (`%s`)", playerDisplayName, playerName), inline = false })

        local payload = {
            username = "Linkhive — Ride A Pet",
            avatar_url = "https://raw.githubusercontent.com/afkar-gg/sc/refs/heads/main/Linkhive/icon.png",
            embeds = {
                {
                    title = "Item Acquired!",
                    description = string.format("Acquired **%s** (%s)", itemData.name or "Item", itemData.category or "Item"),
                    color = 16429844,
                    fields = fields,
                    footer = {
                        text = "Linkhive Ride A Pet Automation",
                    },
                    timestamp = DateTime.now():ToIsoDate(),
                }
            }
        }
        if pingContent then
            payload.content = pingContent
        end
        return payload
    end)

    local dispatchItemWebhook = MV_OMIT(function(itemData)
        if not webhookState.Enabled then return end
        local payload = formatDiscordMessage(itemData)
        task.spawn(function()
            sendDiscordWebhook(payload)
        end)
    end)

    local seenItemInstances = setmetatable({}, { __mode = "k" })
    local isInitializing = true

    local categorizeTool = MV_OMIT(function(tool)
        if not (tool and tool:IsA("Tool")) then return nil end

        local rawName = tool.Name or ""
        local eggInvId = tool:GetAttribute("EggInventoryId")
        local eggAttr = tool:GetAttribute("EggName")

        if eggInvId or eggAttr or rawName:find("Egg", 1, true) then
            local eggName = eggAttr or rawName
            local baseName = eggName:match("^(.-)%s*%[") or eggName
            baseName = baseName:gsub("%s*Egg$", "") .. " Egg"
            local rarity = eggRarityMap and (eggRarityMap[baseName] or eggRarityMap[eggName]) or "Common"
            local weight = tonumber(tool:GetAttribute("Weight")) or 1.0
            return {
                category = "Egg",
                name = baseName,
                rawName = rawName,
                rarity = rarity,
                weight = weight,
            }
        end

        for _, radarName in ipairs(radarNamesList) do
            if radarName ~= "All Radars" and (rawName == radarName or rawName:find(radarName, 1, true)) then
                return {
                    category = "Radar",
                    name = rawName,
                }
            end
        end
        if rawName:find("Radar", 1, true) then
            return {
                category = "Radar",
                name = rawName,
            }
        end

        for _, foodName in ipairs(foodNamesList) do
            if foodName ~= "All Foods" and (rawName == foodName or rawName:find(foodName, 1, true)) then
                return {
                    category = "Food",
                    name = rawName,
                }
            end
        end
        if tool:HasTag("Food") or (FoodsData and FoodsData[rawName]) then
            return {
                category = "Food",
                name = rawName,
            }
        end

        return {
            category = "Tool",
            name = rawName,
        }
    end)

    local checkAndNotifyTool = MV_OMIT(function(tool)
        if not (tool and tool:IsA("Tool")) then return end
        if seenItemInstances[tool] then return end
        seenItemInstances[tool] = true

        if isInitializing then return end

        local itemData = categorizeTool(tool)
        if not itemData then return end

        if itemData.category == "Egg" then
            if not webhookState.NotifyEggs then return end
            if not webhookState.SelectedEggs["All Eggs"] and not webhookState.SelectedEggs[itemData.name] and not webhookState.SelectedEggs[itemData.rawName] then
                return
            end
            if not webhookState.SelectedEggRarities["All Rarities"] and not webhookState.SelectedEggRarities[itemData.rarity] then
                return
            end
            if (webhookState.MinEggWeight or 0) > 0 and (itemData.weight or 0) < webhookState.MinEggWeight then
                return
            end
            dispatchItemWebhook(itemData)
        elseif itemData.category == "Radar" then
            if not webhookState.NotifyRadars then return end
            if not webhookState.SelectedRadars["All Radars"] and not webhookState.SelectedRadars[itemData.name] then
                return
            end
            dispatchItemWebhook(itemData)
        elseif itemData.category == "Food" then
            if not webhookState.NotifyFoods then return end
            if not webhookState.SelectedFoods["All Foods"] and not webhookState.SelectedFoods[itemData.name] then
                return
            end
            dispatchItemWebhook(itemData)
        elseif itemData.category == "Tool" then
            if not webhookState.NotifyTools then return end
            dispatchItemWebhook(itemData)
        end
    end)

    local connections = {}

    local function bindContainer(container)
        if not container then return end
        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("Tool") then
                seenItemInstances[child] = true
            end
        end
        local conn = container.ChildAdded:Connect(function(child)
            task.defer(function()
                checkAndNotifyTool(child)
            end)
        end)
        table.insert(connections, conn)
    end

    local function setupInventoryListeners()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)

        local bp = LocalPlayer:FindFirstChild("Backpack")
        if bp then bindContainer(bp) end

        if LocalPlayer.Character then
            bindContainer(LocalPlayer.Character)
        end

        local charConn = LocalPlayer.CharacterAdded:Connect(function(char)
            task.wait(0.2)
            bindContainer(char)
            local freshBp = LocalPlayer:FindFirstChild("Backpack")
            if freshBp then bindContainer(freshBp) end
        end)
        table.insert(connections, charConn)
    end

    setupInventoryListeners()
    task.delay(1.5, function()
        isInitializing = false
    end)

    local settingsSection = WebhookTab:Section({
        Title = "Discord Webhook Settings",
        Icon = "settings",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    settingsSection:Input({
        Title = "Webhook URL",
        Placeholder = "https://discord.com/api/webhooks/...",
        Value = webhookState.Url or "",
        Callback = function(val)
            webhookState.Url = val or ""
            saveWebhookConfig()
        end,
    })

    settingsSection:Dropdown({
        Title = "Ping Mode",
        Values = { "None", "User ID", "@here", "@everyone" },
        Value = webhookState.PingMode or "None",
        Callback = function(val)
            webhookState.PingMode = val or "None"
            saveWebhookConfig()
        end,
    })

    settingsSection:Input({
        Title = "Discord User ID (Optional Ping)",
        Placeholder = "Enter Discord User ID for <@id>",
        Value = webhookState.UserId or "",
        Callback = function(val)
            webhookState.UserId = val or ""
            saveWebhookConfig()
        end,
    })

    settingsSection:Toggle({
        Title = "Enable Notifications",
        Value = webhookState.Enabled or false,
        Callback = function(val)
            webhookState.Enabled = val
            saveWebhookConfig()
        end,
    })

    settingsSection:Button({
        Title = "Test Webhook",
        Icon = "send",
        Callback = function()
            local testData = {
                category = "Test",
                name = "Test Notification",
                rarity = "Legendary",
                weight = 13.37,
            }
            local payload = formatDiscordMessage(testData)
            task.spawn(function()
                local ok, err = sendDiscordWebhook(payload)
                if ok then
                    Notify("Webhook", "Test webhook sent successfully!", "check", 4)
                else
                    Notify("Webhook", "Failed: " .. tostring(err), "triangle-alert", 5)
                end
            end)
        end,
    })
    task.wait(UI_BUILD_DELAY)

    local filterSection = WebhookTab:Section({
        Title = "Item Filters",
        Icon = "filter",
        Box = true,
        BoxBorder = true,
        Opened = true,
    })

    filterSection:Toggle({
        Title = "Notify on Eggs",
        Value = webhookState.NotifyEggs,
        Callback = function(val)
            webhookState.NotifyEggs = val
            saveWebhookConfig()
        end,
    })

    local initialEggSelection = {}
    for k, v in pairs(webhookState.SelectedEggs or {}) do
        if v then table.insert(initialEggSelection, k) end
    end
    if #initialEggSelection == 0 then initialEggSelection = { "All Eggs" } end

    filterSection:Dropdown({
        Title = "Egg Types Filter",
        Values = eggTypes,
        Value = initialEggSelection,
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
            webhookState.SelectedEggs = map
            saveWebhookConfig()
        end,
    })

    local initialRaritySelection = {}
    for k, v in pairs(webhookState.SelectedEggRarities or {}) do
        if v then table.insert(initialRaritySelection, k) end
    end
    if #initialRaritySelection == 0 then initialRaritySelection = { "All Rarities" } end

    filterSection:Dropdown({
        Title = "Egg Rarities Filter",
        Values = eggRarities,
        Value = initialRaritySelection,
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
            webhookState.SelectedEggRarities = map
            saveWebhookConfig()
        end,
    })

    filterSection:Slider({
        Title = "Min Egg Weight",
        Step = 1,
        Value = { Min = 0, Max = 100, Default = tonumber(webhookState.MinEggWeight) or 0 },
        Callback = function(val)
            webhookState.MinEggWeight = tonumber(val) or 0
            saveWebhookConfig()
        end,
    })

    filterSection:Toggle({
        Title = "Notify on Radars",
        Value = webhookState.NotifyRadars,
        Callback = function(val)
            webhookState.NotifyRadars = val
            saveWebhookConfig()
        end,
    })

    local initialRadarSelection = {}
    for k, v in pairs(webhookState.SelectedRadars or {}) do
        if v then table.insert(initialRadarSelection, k) end
    end
    if #initialRadarSelection == 0 then initialRadarSelection = { "All Radars" } end

    filterSection:Dropdown({
        Title = "Radar Filter",
        Values = radarNamesList,
        Value = initialRadarSelection,
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            if next(map) == nil then map["All Radars"] = true end
            webhookState.SelectedRadars = map
            saveWebhookConfig()
        end,
    })

    filterSection:Toggle({
        Title = "Notify on Foods",
        Value = webhookState.NotifyFoods,
        Callback = function(val)
            webhookState.NotifyFoods = val
            saveWebhookConfig()
        end,
    })

    local initialFoodSelection = {}
    for k, v in pairs(webhookState.SelectedFoods or {}) do
        if v then table.insert(initialFoodSelection, k) end
    end
    if #initialFoodSelection == 0 then initialFoodSelection = { "All Foods" } end

    filterSection:Dropdown({
        Title = "Food Filter",
        Values = foodNamesList,
        Value = initialFoodSelection,
        Multi = true,
        AllowNone = true,
        Callback = function(val)
            local map = {}
            if type(val) == "table" then
                for _, item in ipairs(val) do map[item] = true end
            elseif type(val) == "string" and val ~= "" then
                map[val] = true
            end
            if next(map) == nil then map["All Foods"] = true end
            webhookState.SelectedFoods = map
            saveWebhookConfig()
        end,
    })

    filterSection:Toggle({
        Title = "Notify on Other Tools",
        Value = webhookState.NotifyTools,
        Callback = function(val)
            webhookState.NotifyTools = val
            saveWebhookConfig()
        end,
    })

    LhEnv.LH_WebhookCleanup = function()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        table.clear(seenItemInstances)
    end
end
task.wait(UI_BUILD_DELAY)

LhEnv.LH_WindowCleanup = function()
    pcall(function() Window:Destroy() end)
    LhEnv.LH_Loading = false
end

task.spawn(function()
    task.wait(0.6)
    configLoading = true
    local restored = false
    if Window.PendingFlags and autoSaveConfig then
        for k, v in pairs(Window.PendingFlags) do
            autoSaveConfig:Register(k, v)
        end
    end
    if autoSaveEnabled and autoSaveConfig and isfile and autoSaveConfig.Path and isfile(autoSaveConfig.Path) then
        local ok = pcall(function() autoSaveConfig:Load() end)
        restored = ok
        if restored then
            Notify("Config", "Auto save restored", "check", 3)
        end
    end
    if not restored and ConfigManager and autoLoadState.enabled and autoLoadState.name and autoLoadState.name ~= "" then
        selectedConfig = autoLoadState.name
        configNameInput = autoLoadState.name
        local ok = pcall(function()
            local cfg = ConfigManager:CreateConfig(autoLoadState.name)
            if Window.PendingFlags then
                for k, v in pairs(Window.PendingFlags) do
                    cfg:Register(k, v)
                end
            end
            cfg:Load()
        end)
        if ok then
            Notify("Config", "Auto-loaded config: " .. autoLoadState.name, "check", 3)
        end
    end
    task.delay(0.5, function()
        configLoading = false
        SaveAutoSnapshot()
    end)
end)

Notify("Linkhive", "Script loaded successfully!", "check", 4)
LhEnv.LH_Loading = false
LhEnv.LH_Loaded = true
