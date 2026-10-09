--[[
    Linkhive Steal An Egg — Fast Auto Steal v2
    Built using WindUI + Potassium Executor API.

    v2 Improvements:
      - FIXED: Egg finding now uses EggState.ReadFieldEggs().Records (65 entries with UIDs)
        instead of relying on disabled ProximityPrompts that fireproximityprompt can't fire.
      - FIXED: Carry uses EggState.CarryFieldEgg(uid) or direct remote — no prompt dependency.
      - Dynamic rarity & area sorting from game modules (Rarity.Rarities, Areas.Directory).
        No hardcoded lists — all data fetched at runtime.
      - SmartSafeZone: nests through Workspace.World.Areas.EggCarryBounds.SafeZone.
      - Anticheat-safe: ragdoll/PlatformStand during tween, speed capped under thresholds.
      - Skip-own-eggs filter via UID pattern match.
      - Area & rarity filter UI with multi-select dropdowns.
      - Improved status display with live egg count, filtered count, and target info.
]]

-- ======================= BOOTSTRAP =======================

local WindUI = loadstring(game:HttpGet(
    "https://github.com/Footagesus/WindUI/releases/download/1.6.66/main.lua"
))()

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService       = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

-- ======================= GAME MODULES =======================

local ok_EggState, EggState       = pcall(require, ReplicatedStorage.Client.EggState)
local ok_PlotState, PlotState     = pcall(require, ReplicatedStorage.Client.PlotState)
local ok_Save, Save               = pcall(require, ReplicatedStorage.Shared.Save)
local ok_Treadmill, TreadmillUtil = pcall(require, ReplicatedStorage.Shared.Util.TreadmillUtil)

-- Dynamic rarity & area data (no hardcoding)
local ok_Rarity, Rarity           = pcall(require, ReplicatedStorage.Data.Rarity)
local ok_Areas, Areas             = pcall(require, ReplicatedStorage.Data.Areas)

-- ======================= DYNAMIC RARITY / AREA DATA =======================

-- Build sorted rarity list from Rarity.Rarities (sorted by Rank)
local RarityList = {}
local RarityLookup = {}  -- id -> {id, displayName, rank}
if ok_Rarity and Rarity and type(Rarity.Rarities) == "table" then
    for id, data in pairs(Rarity.Rarities) do
        if type(data) == "table" then
            local entry = {
                id = id,
                displayName = data.DisplayName or id,
                rank = tonumber(data.Rank) or 0,
            }
            table.insert(RarityList, entry)
            RarityLookup[id] = entry
        end
    end
    table.sort(RarityList, function(a, b) return a.rank < b.rank end)
end

-- Build area list from Areas.Directory
local AreaList = {}
local AreaLookup = {}  -- id -> {id, displayName, rarityId, rarityRank}
if ok_Areas and Areas and type(Areas.Directory) == "table" then
    for id, data in pairs(Areas.Directory) do
        if type(data) == "table" then
            local rarityId = nil
            local rarityRank = 0
            if data.Rarity and type(data.Rarity) == "table" then
                rarityId = data.Rarity._id
                rarityRank = tonumber(data.Rarity.Rank) or 0
            end
            local entry = {
                id = id,
                displayName = data.DisplayName or id,
                rarityId = rarityId,
                rarityRank = rarityRank,
            }
            table.insert(AreaList, entry)
            AreaLookup[id] = entry
        end
    end
    table.sort(AreaList, function(a, b) return (a.rarityRank or 0) < (b.rarityRank or 0) end)
end

-- ======================= REMOTE RESOLUTION =======================

local Networking = ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networking")

local function findRemote(fullName)
    -- 1) exact name match
    for _, desc in ipairs(Networking:GetDescendants()) do
        if (desc:IsA("RemoteFunction") or desc:IsA("RemoteEvent")) and desc.Name == fullName then
            return desc
        end
    end
    -- 2) last-segment match inside nested folders
    local last = fullName:match("([^/]+)$")
    for _, desc in ipairs(Networking:GetDescendants()) do
        if (desc:IsA("RemoteFunction") or desc:IsA("RemoteEvent")) and desc.Name == last then
            local path = desc:GetFullName()
            local pattern = fullName:gsub("[/]", ".")
            if path:find(pattern, 1, true) or path:find(fullName, 1, true) then
                return desc
            end
        end
    end
    return nil
end

local Remotes = {}
local function initRemotes()
    Remotes.AskFieldEggCarry   = findRemote("RF/EggWorld/AskFieldEggCarry")
    Remotes.AskFieldEggDrop    = findRemote("RF/EggWorld/AskFieldEggDrop")
    Remotes.AskPlaceEgg        = findRemote("RF/EggWorld/AskPlaceEgg")
    Remotes.AskHatch           = findRemote("RF/EggWorld/AskHatch")
    Remotes.AskFinishHatch     = findRemote("RF/EggWorld/AskFinishHatch")
    Remotes.AskSlowToggleSet   = findRemote("RF/Treadmill/AskSlowToggleSet")
    Remotes.AskFieldEggSnapshot = findRemote("RF/EggWorld/AskFieldEggSnapshot")
end
initRemotes()

-- ======================= STATE =======================

local Config = {
    autoSteal        = false,
    adaptiveSpeed    = 400,
    fastSpeed        = 8000,
    settleDelay      = 0.45,
    regrabTimeout    = 3.0,
    autoPlace        = true,
    debugMode        = false,
    selectedAreas    = {},
    selectedRarities = {},
    minRarityRank    = 0,
    sortMode         = "distance",
    skipOwnEggs      = true,
}

local loopRunning = false
local currentTween = nil  -- {conn = RBXScriptConnection}
local lastStats = { total = 0, filtered = 0 }

-- ======================= SAFEZONE =======================

local SafeZone = nil
local SafeZoneBounds = nil

-- Deep search for SafeZone (it's nested in Workspace.World.Areas.EggCarryBounds.SafeZone)
local function findSafeZone()
    -- Try direct child first
    local sz = Workspace:FindFirstChild("SafeZone")
    if sz and sz:IsA("BasePart") then return sz end
    -- Deep search
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj.Name == "SafeZone" and obj:IsA("BasePart") then
            return obj
        end
    end
    return nil
end

local function computeSafeZoneBounds()
    SafeZone = findSafeZone()
    if not SafeZone then return nil end
    local cf = SafeZone.CFrame
    local sz = SafeZone.Size
    local halfX, halfZ = sz.X / 2, sz.Z / 2
    return {
        center   = cf.Position,
        minX     = cf.X - halfX,
        maxX     = cf.X + halfX,
        minZ     = cf.Z - halfZ,
        maxZ     = cf.Z + halfZ,
        y        = cf.Y,
    }
end

SafeZoneBounds = computeSafeZoneBounds()

local function isInSafeZone(pos)
    if not SafeZoneBounds then return false end
    return pos.X >= SafeZoneBounds.minX and pos.X <= SafeZoneBounds.maxX
       and pos.Z >= SafeZoneBounds.minZ and pos.Z <= SafeZoneBounds.maxZ
end

-- Returns doorstep outside safe zone, inside point, and separation X
local function getSafeZoneDoorstep()
    local gx, gz, gy = 552.2, -364.5, 68.5
    local areas = Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Areas")
    local sep = areas and areas:FindFirstChild("SeparationLine")
    if sep and sep:IsA("BasePart") then
        gx = sep.Position.X
        gz = sep.Position.Z
        gy = sep.Position.Y + 0.8
    elseif SafeZoneBounds then
        gx = SafeZoneBounds.maxX
        gz = SafeZoneBounds.center.Z
        gy = SafeZoneBounds.y + 1.4
    end
    local doorstepPos = Vector3.new(gx + 12, gy, gz)
    local insideSafePos = Vector3.new(gx - 12, gy, gz)
    return doorstepPos, insideSafePos, gx
end

-- ======================= SPEED =======================

local function getWalkSpeed()
    if ok_Treadmill and TreadmillUtil and ok_Save and Save then
        local s, peek = pcall(function() return Save.Peek() end)
        if s and type(peek) == "table" then
            local sp = peek.SpeedPower or 0
            local s2, ws = pcall(TreadmillUtil.SpeedPowerToWalkSpeed, sp)
            if s2 and type(ws) == "number" then return ws end
        end
    end
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then return hum.WalkSpeed end
    end
    return 16
end

-- ======================= TWEEN ENGINE =======================

local function suppressMovementAnticheat()
    local disabled = {}
    if type(getconnections) == "function" then
        local ok, conns = pcall(getconnections, RunService.PostSimulation)
        if ok and type(conns) == "table" then
            for _, c in ipairs(conns) do
                if c.Enabled and not c.ForeignState and c.LuaConnection then
                    local sName = c.Script and c.Script.Name or ""
                    if sName:find("Kernel") or sName:find("PushBack") or sName:find("Anti") then
                        pcall(function()
                            c:Disable()
                            table.insert(disabled, c)
                        end)
                    end
                end
            end
        end
    end
    return function()
        for _, c in ipairs(disabled) do
            pcall(function() c:Enable() end)
        end
    end
end

local function cancelTween()
    if currentTween then
        if currentTween.conn then
            currentTween.conn:Disconnect()
            currentTween.conn = nil
        end
        if currentTween.cleanup then
            currentTween.cleanup()
            currentTween.cleanup = nil
        end
    end
    currentTween = nil
end

local function tweenTo(targetPos, speed, onDone)
    cancelTween()

    local char = LocalPlayer.Character
    if not char then if onDone then onDone(false) end return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then if onDone then onDone(false) end return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then if onDone then onDone(false) end return end

    local startPos = hrp.Position
    local delta = targetPos - startPos
    local distance = delta.Magnitude
    if distance < 2 then if onDone then onDone(true) end return end

    local duration = distance / speed
    local startTime = os.clock()

    local wasPlatformStand = hum.PlatformStand
    local wasAutoRotate = hum.AutoRotate
    hum.PlatformStand = true
    hum.AutoRotate = false

    local restoreAnticheat = nil
    if speed >= 450 then
        restoreAnticheat = suppressMovementAnticheat()
    end

    local parts = {}
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
            p.CanCollide = false
            table.insert(parts, p)
        end
    end

    local finished = false
    local conn
    local lookDir = (targetPos - startPos)
    local lookUnit = lookDir.Magnitude > 0.1 and lookDir.Unit or Vector3.new(0, 0, 1)

    local function cleanup()
        for _, p in ipairs(parts) do
            if p and p.Parent then p.CanCollide = true end
        end
        local c = LocalPlayer.Character
        local hum2 = c and c:FindFirstChildOfClass("Humanoid")
        if hum2 then
            hum2.PlatformStand = wasPlatformStand
            hum2.AutoRotate = wasAutoRotate
        end
        local hrp2 = c and c:FindFirstChild("HumanoidRootPart")
        if hrp2 then
            hrp2.CFrame = CFrame.new(targetPos, targetPos + lookUnit)
            hrp2.AssemblyLinearVelocity = Vector3.zero
            hrp2.AssemblyAngularVelocity = Vector3.zero
        end
        if restoreAnticheat then
            restoreAnticheat()
            restoreAnticheat = nil
        end
    end

    conn = RunService.Heartbeat:Connect(function()
        if finished then return end
        local char2 = LocalPlayer.Character
        if not char2 then finished = true; conn:Disconnect(); cleanup(); return end
        local hrp2 = char2:FindFirstChild("HumanoidRootPart")
        if not hrp2 then finished = true; conn:Disconnect(); cleanup(); return end

        local elapsed = os.clock() - startTime
        local alpha = math.clamp(elapsed / duration, 0, 1)

        if alpha >= 1 then
            finished = true
            conn:Disconnect()
            hrp2.CFrame = CFrame.new(targetPos, targetPos + lookUnit)
            hrp2.AssemblyLinearVelocity = Vector3.zero
            hrp2.AssemblyAngularVelocity = Vector3.zero
            cleanup()
            currentTween = nil
            if onDone then onDone(true) end
            return
        end

        local newPos = startPos:Lerp(targetPos, alpha)
        hrp2.CFrame = CFrame.new(newPos, newPos + lookUnit)
        hrp2.AssemblyLinearVelocity = Vector3.zero
        hrp2.AssemblyAngularVelocity = Vector3.zero
    end)

    currentTween = { conn = conn, cleanup = cleanup }
end

local function tweenAndWait(targetPos, speed)
    local be = Instance.new("BindableEvent")
    local result = false
    tweenTo(targetPos, speed, function(ok)
        result = ok
        be:Fire()
    end)
    be.Event:Wait()
    be:Destroy()
    return result
end

-- ======================= EGG DATA SYSTEM =======================

-- Get the field egg snapshot from EggState.
-- Returns { Records = { [1]=record, [2]=record, ... }, ServerTime = number }
-- Each record: { Uid, AreaId, NestId, State, AssetCategory, HasParasite, ... }
local function getFieldSnapshot()
    if ok_EggState and EggState then
        local s, snap = pcall(function() return EggState.ReadFieldEggs() end)
        if s and type(snap) == "table" and snap.Records then
            return snap
        end
    end
    return nil
end

local function getCarryState()
    if ok_EggState and EggState then
        local s, state = pcall(function() return EggState.ReadCarryState() end)
        if s and type(state) == "table" then
            return state.IsCarrying == true, state.Uid, state.SpeedMultiplier
        end
    end
    return false, nil, nil
end

-- Build a UID -> position lookup from AreaEggSlotsClient.
-- Slot names ARE the UIDs (e.g. "FirstAreaEgg_<uid>_<id>_Forest:Slot_001" or hash GUIDs).
local function buildSlotPositionMap()
    local map = {}
    local aes = Workspace:FindFirstChild("AreaEggSlotsClient")
    if not aes then return map end
    for _, slot in ipairs(aes:GetChildren()) do
        local pos
        if slot:IsA("Model") then
            pos = slot:GetPivot().Position
        elseif slot:IsA("BasePart") then
            pos = slot.Position
        end
        if pos then
            map[slot.Name] = pos  -- slot.Name is the UID
        end
    end
    return map
end

-- Build a UID -> prompt lookup by matching SmartPromptPart positions to slot positions.
-- SmartPromptParts are direct children of Workspace and correspond to CarryAreaEgg prompts.
local function buildPromptUidMap(slotPosMap)
    local map = {}  -- uid -> ProximityPrompt
    for _, d in ipairs(Workspace:GetChildren()) do
        if d.Name == "SmartPromptPart" and d:IsA("BasePart") then
            local pp = d:FindFirstChildWhichIsA("ProximityPrompt")
            if pp and pp.Name == "CarryAreaEgg" then
                -- Match this prompt to the nearest slot UID
                local bestUid = nil
                local bestDist = math.huge
                for uid, slotPos in pairs(slotPosMap) do
                    local dist = (slotPos - d.Position).Magnitude
                    if dist < bestDist and dist < 15 then
                        bestDist = dist
                        bestUid = uid
                    end
                end
                if bestUid then
                    map[bestUid] = pp
                end
            end
        end
    end
    return map
end

-- Get the rarity rank for an area ID from the AreaLookup
local function getAreaRarityRank(areaId)
    if not areaId then return 0 end
    local area = AreaLookup[areaId]
    if area then return area.rarityRank or 0 end
    return 0
end

local function getAreaRarityId(areaId)
    if not areaId then return nil end
    local area = AreaLookup[areaId]
    if area then return area.rarityId end
    return nil
end

-- Collect all stealeable eggs from field snapshot + slot positions.
-- Returns a list of egg entries:
--   { uid, pos, areaId, rarityId, rarityRank, assetCategory, isOwn, prompt }
local function collectEggs()
    local snap = getFieldSnapshot()
    if not snap or not snap.Records then return {} end

    local slotPosMap = buildSlotPositionMap()
    local promptUidMap = buildPromptUidMap(slotPosMap)

    local myUid = tostring(LocalPlayer.UserId)
    local eggs = {}

    -- NOTE: snap.Records is an ARRAY (numeric indices), not a UID-keyed dictionary.
    for _, record in ipairs(snap.Records) do
        if type(record) == "table" and type(record.Uid) == "string" then
            local uid = record.Uid

            -- Primary: position from slot map (UID matches slot name directly)
            local pos = slotPosMap[uid]

            -- Fallback: search AreaEggSlotsClient by UID name
            if not pos then
                local aes = Workspace:FindFirstChild("AreaEggSlotsClient")
                if aes then
                    local slot = aes:FindFirstChild(uid)
                    if slot then
                        if slot:IsA("Model") then
                            pos = slot:GetPivot().Position
                        elseif slot:IsA("BasePart") then
                            pos = slot.Position
                        end
                    end
                end
            end

            if pos then
                local areaId = record.AreaId
                local rarityId = getAreaRarityId(areaId)
                local rarityRank = getAreaRarityRank(areaId)
                local isOwn = string.find(uid, "FirstAreaEgg_" .. myUid .. "_", 1, true) ~= nil

                table.insert(eggs, {
                    uid = uid,
                    pos = pos,
                    areaId = areaId or "Unknown",
                    rarityId = rarityId,
                    rarityRank = rarityRank or 0,
                    assetCategory = record.AssetCategory or "Unknown",
                    isOwn = isOwn,
                    prompt = promptUidMap[uid],
                })
            end
        end
    end

    return eggs
end

-- Filter eggs based on Config settings (areas, rarities, minRank, skipOwn)
local function filterEggs(eggs)
    local filtered = {}
    for _, egg in ipairs(eggs) do
        -- Skip own eggs if configured
        if Config.skipOwnEggs and egg.isOwn then
            -- skip
        else
            -- Area filter
            local areaOk = true
            if next(Config.selectedAreas) ~= nil then
                areaOk = Config.selectedAreas[egg.areaId] == true
            end

            -- Rarity filter
            local rarityOk = true
            if next(Config.selectedRarities) ~= nil and egg.rarityId then
                rarityOk = Config.selectedRarities[egg.rarityId] == true
            end

            -- Min rarity rank filter
            local rankOk = (egg.rarityRank or 0) >= Config.minRarityRank

            if areaOk and rarityOk and rankOk then
                table.insert(filtered, egg)
            end
        end
    end
    return filtered
end

-- Sort eggs based on Config.sortMode and player position
local function sortEggs(eggs, fromPos)
    local mode = Config.sortMode
    if mode == "rarity_desc" then
        table.sort(eggs, function(a, b) return a.rarityRank > b.rarityRank end)
    elseif mode == "rarity_asc" then
        table.sort(eggs, function(a, b) return a.rarityRank < b.rarityRank end)
    elseif mode == "area" then
        table.sort(eggs, function(a, b)
            if a.areaId ~= b.areaId then return a.areaId < b.areaId end
            return (fromPos and (a.pos - fromPos).Magnitude or 0) < (fromPos and (b.pos - fromPos).Magnitude or 0)
        end)
    else -- "distance" (default)
        table.sort(eggs, function(a, b)
            local da = fromPos and (a.pos - fromPos).Magnitude or 0
            local db = fromPos and (b.pos - fromPos).Magnitude or 0
            return da < db
        end)
    end
end

-- Find the best egg to steal based on filters and sort mode
local function findBestEgg()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local myPos = hrp.Position

    local allEggs = collectEggs()
    lastStats.total = #allEggs

    local filtered = filterEggs(allEggs)
    lastStats.filtered = #filtered

    if #filtered == 0 then return nil end

    sortEggs(filtered, myPos)
    return filtered[1]
end

-- ======================= EGG OPERATIONS =======================

local function carryEgg(uid)
    if not uid then return false end

    -- Method 1: EggState.CarryFieldEgg (module's own carry function)
    if ok_EggState and EggState and EggState.CarryFieldEgg then
        local s, res = pcall(EggState.CarryFieldEgg, uid)
        if Config.debugMode then
            print("[LH] carryEgg CarryFieldEgg:", s, tostring(res))
        end
        if s then return true end
    end

    -- Method 2: direct remote call
    if Remotes.AskFieldEggCarry then
        local s, res = pcall(function()
            return Remotes.AskFieldEggCarry:InvokeServer({ Uid = uid })
        end)
        if Config.debugMode then
            print("[LH] carryEgg remote:", s, tostring(res))
        end
        if s and res ~= false then return true end
    end

    return false
end

local function dropEgg()
    local dropped = false
    if ok_EggState and EggState and EggState.DropFieldEgg then
        local s = pcall(EggState.DropFieldEgg)
        if s then dropped = true end
    end
    if Remotes.AskFieldEggDrop then
        local s = pcall(function()
            Remotes.AskFieldEggDrop:InvokeServer({ Reason = "PlayerRequest" })
        end)
        if s then dropped = true end
    end
    if Config.debugMode then print("[LH] dropEgg:", dropped) end
    return dropped
end

local function placeEgg(uid, cframe)
    if not uid or not cframe then return false end
    if ok_EggState and EggState and EggState.PlantEgg then
        local s, res = pcall(EggState.PlantEgg, uid, cframe)
        if s and res then return true end
    end
    if Remotes.AskPlaceEgg then
        local s = pcall(function()
            Remotes.AskPlaceEgg:InvokeServer({ Uid = uid, LocalCFrame = cframe })
        end)
        if Config.debugMode then print("[LH] placeEgg:", s) end
        return s
    end
    return false
end

local function regrabDoorstepEgg(targetUid, doorstepPos, timeout)
    local deadline = os.clock() + (timeout or Config.regrabTimeout or 3.0)
    local reCarried = false
    local newUid = targetUid

    while os.clock() < deadline and (loopRunning or Config.autoSteal) do
        local isCarry, curUid = getCarryState()
        if isCarry then
            reCarried = true
            newUid = curUid or targetUid
            break
        end

        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local droppedEggPos = nil
        local bestEggUid = nil

        local snap = getFieldSnapshot()
        if snap and snap.Records then
            local closestDist = math.huge
            for _, r in ipairs(snap.Records) do
                if r.State == "Dropped" and r.Uid then
                    local pos = nil
                    if typeof(r.BottomCFrame) == "CFrame" then
                        pos = r.BottomCFrame.Position
                    elseif typeof(r.BoundsCFrame) == "CFrame" then
                        pos = r.BoundsCFrame.Position
                    end

                    if r.Uid == targetUid and pos then
                        droppedEggPos = pos
                        bestEggUid = r.Uid
                        break
                    elseif pos then
                        local d = (pos - doorstepPos).Magnitude
                        if d < closestDist and d < 120 then
                            closestDist = d
                            droppedEggPos = pos
                            bestEggUid = r.Uid
                        end
                    end
                end
            end
        end

        if not droppedEggPos then
            local closestDist = math.huge
            for _, d in ipairs(Workspace:GetChildren()) do
                if d.Name == "SmartPromptPart" and d:IsA("BasePart") then
                    local dist = (d.Position - doorstepPos).Magnitude
                    if dist < closestDist and dist < 120 then
                        local pp = d:FindFirstChildWhichIsA("ProximityPrompt")
                        if pp and pp.Name == "CarryAreaEgg" then
                            closestDist = dist
                            droppedEggPos = d.Position
                        end
                    end
                end
            end
        end

        if hrp and droppedEggPos then
            local distToEgg = (droppedEggPos - hrp.Position).Magnitude
            if distToEgg > 3 then
                tweenAndWait(droppedEggPos, math.clamp(Config.fastSpeed, 400, 1200))
                if hrp and hrp.Parent then
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end

        if bestEggUid then
            carryEgg(bestEggUid)
        elseif targetUid then
            carryEgg(targetUid)
        end

        if fireproximityprompt then
            local checkPos = droppedEggPos or doorstepPos
            for _, d in ipairs(Workspace:GetChildren()) do
                if d.Name == "SmartPromptPart" and d:IsA("BasePart") then
                    if (d.Position - checkPos).Magnitude < 30 then
                        local pp = d:FindFirstChildWhichIsA("ProximityPrompt")
                        if pp then
                            pcall(function()
                                pp.Enabled = true
                                pp.RequiresLineOfSight = false
                                pp.MaxActivationDistance = 50
                                if type(setproximitypromptduration) == "function" then
                                    setproximitypromptduration(pp, 0)
                                else
                                    pp.HoldDuration = 0
                                end
                            end)
                            pcall(fireproximityprompt, pp)
                        end
                    end
                end
            end
        end

        task.wait(0.08)
    end

    return reCarried, newUid
end

-- ======================= PLOT RESOLVER =======================

local function getPlotPosition()
    -- Method 1: PlotState.ResolvePlot() returns { Slot = "N" } where N is the plot name
    if ok_PlotState and PlotState then
        local s, plot = pcall(function() return PlotState.ResolvePlot() end)
        if s and plot and type(plot) == "table" and plot.Slot then
            local plotsFolder = Workspace:FindFirstChild("Plots")
            if plotsFolder then
                local plotModel = plotsFolder:FindFirstChild(tostring(plot.Slot))
                if plotModel and plotModel:IsA("Model") then
                    return plotModel:GetPivot().Position
                end
            end
        end
    end

    -- Method 2: ResolveFolder returns the Plots folder, find by owner
    if ok_PlotState and PlotState then
        local s2, folder = pcall(function() return PlotState.ResolveFolder() end)
        if s2 and typeof(folder) == "Instance" then
            local myName = LocalPlayer.Name
            for _, plot in ipairs(folder:GetChildren()) do
                if plot.Name == myName or plot:FindFirstChild(myName) then
                    if plot:IsA("Model") then
                        return plot:GetPivot().Position
                    end
                end
            end
        end
    end

    -- Fallback: scan Plots folder for the player's plot by name
    local plotsFolder = Workspace:FindFirstChild("Plots")
    if plotsFolder then
        local myName = LocalPlayer.Name
        for _, plot in ipairs(plotsFolder:GetChildren()) do
            if plot.Name == myName or plot:FindFirstChild(myName) then
                if plot:IsA("Model") then
                    return plot:GetPivot().Position
                end
            end
        end
        -- If no match, use the first plot's position
        for _, plot in ipairs(plotsFolder:GetChildren()) do
            if plot:IsA("Model") then
                local cf = plot:GetPivot()
                return cf.Position
            end
        end
    end
    return nil
end

-- ======================= SLOW TOGGLE UNTHROTTLE =======================

local lastSlowToggle = 0
local function unthrottleSpeed()
    if os.clock() - lastSlowToggle < 14 then return end
    lastSlowToggle = os.clock()
    if Remotes.AskSlowToggleSet then
        pcall(function()
            Remotes.AskSlowToggleSet:InvokeServer(false)
        end)
    end
    -- Enforce natural walk speed
    if ok_Treadmill and TreadmillUtil and ok_Save and Save then
        pcall(function()
            local peek = Save.Peek()
            if peek then
                local ws = TreadmillUtil.SpeedPowerToWalkSpeed(peek.SpeedPower or 0)
                local char = LocalPlayer.Character
                if char then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum then hum.WalkSpeed = ws end
                end
            end
        end)
    end
end

-- ======================= AUTO-STEAL FLOW =======================

local function notify(title, content)
    pcall(function()
        WindUI:Notify({ Title = title, Content = content, Duration = 3, Icon = "solar:check-circle-bold" })
    end)
end
local function deliverCarriedEgg(carriedUid)
    local char = LocalPlayer.Character
    if not char then return false end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local doorstepPos, insideSafePos, gx = getSafeZoneDoorstep()

    if hrp.Position.X < (gx - 2) then
        if Config.debugMode then print("[LH] Already inside safe zone") end
    else
        if Config.debugMode then print("[LH] Fast return to doorstep, speed:", Config.fastSpeed) end
        notify("Auto Steal", "Returning to safe zone doorstep...")
        local okDoorstep = tweenAndWait(doorstepPos, Config.fastSpeed)
        if not okDoorstep then return false end

        notify("Auto Steal", "Syncing position with server...")
        local syncStart = os.clock()
        local syncDuration = Config.settleDelay or 0.45
        while (os.clock() - syncStart) < syncDuration do
            local c = LocalPlayer.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            if h then
                h.CFrame = CFrame.new(doorstepPos)
                h.AssemblyLinearVelocity = Vector3.zero
                h.AssemblyAngularVelocity = Vector3.zero
            end
            RunService.Heartbeat:Wait()
        end

        notify("Auto Steal", "Dropping egg at boundary...")
        local dropDeadline = os.clock() + 2.0
        while getCarryState() and os.clock() < dropDeadline do
            local c = LocalPlayer.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            if h then
                h.CFrame = CFrame.new(doorstepPos)
                h.AssemblyLinearVelocity = Vector3.zero
                h.AssemblyAngularVelocity = Vector3.zero
            end
            dropEgg()
            task.wait(0.08)
        end
        task.wait(0.12)

        local c = LocalPlayer.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if h then
            h.AssemblyLinearVelocity = Vector3.zero
            h.AssemblyAngularVelocity = Vector3.zero
        end

        notify("Auto Steal", "Re-grabbing egg...")
        local reGrabbed, newUid = regrabDoorstepEgg(carriedUid, doorstepPos, Config.regrabTimeout)
        if not reGrabbed then
            notify("Auto Steal", "Failed to re-grab egg at doorstep")
            task.wait(0.5)
            return false
        end
        carriedUid = newUid or carriedUid

        notify("Auto Steal", "Crossing safe zone boundary...")
        local okCross = tweenAndWait(insideSafePos, Config.adaptiveSpeed)
        if not okCross then return false end

        task.wait(0.15)
    end

    if Config.autoPlace and carriedUid then
        local plotPos = getPlotPosition()
        if plotPos then
            notify("Auto Steal", "Delivering to plot...")
            local targetPos = plotPos + Vector3.new(0, 3, 0)
            local placeCFrame = CFrame.new(targetPos)
            task.wait(0.15)
            tweenAndWait(targetPos, Config.fastSpeed)
            task.wait(0.15)
            placeEgg(carriedUid, placeCFrame)
            task.wait(0.2)
        end
    end

    notify("Auto Steal", "Egg delivered safely!")
    return true
end

-- Runs one steal attempt: find egg -> tween -> grab -> deliver.
local function singleStealIteration()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then
        task.wait(0.5)
        return
    end

    local carrying, carriedUid = getCarryState()
    if carrying then
        deliverCarriedEgg(carriedUid)
        return
    end

    local egg = findBestEgg()
    if not egg then
        if Config.debugMode then
            print(string.format("[LH] No eggs found (total=%d, filtered=%d), waiting...",
                lastStats.total, lastStats.filtered))
        end
        task.wait(1.5)
        return
    end

    local eggPos = egg.pos
    if not eggPos then
        task.wait(0.5)
        return
    end

    unthrottleSpeed()

    if Config.debugMode then
        print(string.format("[LH] Targeting egg: uid=%s area=%s rarity=%s(rank=%d) dist=%.1f",
            egg.uid, egg.areaId, egg.rarityId or "?", egg.rarityRank,
            (eggPos - char.HumanoidRootPart.Position).Magnitude))
    end
    notify("Auto Steal", string.format("Stealing: %s (%s)", egg.assetCategory, egg.areaId))

    local ok = tweenAndWait(eggPos, Config.adaptiveSpeed)
    if not ok then return end

    -- Optimize proximity prompt for instant activation
    local prompt = egg.prompt
    if prompt then
        pcall(function()
            prompt.Enabled = true
            prompt.RequiresLineOfSight = false
            prompt.MaxActivationDistance = 50
            if type(setproximitypromptduration) == "function" then
                setproximitypromptduration(prompt, 0)
            else
                prompt.HoldDuration = 0
            end
        end)
    end

    -- Trigger both remote and prompt immediately
    carryEgg(egg.uid)
    if prompt and fireproximityprompt then
        pcall(fireproximityprompt, prompt)
    end

    -- Reactive acquisition check: poll every 0.03s instead of hardcoded wait
    local grabDeadline = os.clock() + 2.5
    local acquired = false
    local acquiredUid = egg.uid
    local lastRetry = os.clock()

    while os.clock() < grabDeadline do
        local isCarrying, curUid = getCarryState()
        if isCarrying then
            acquired = true
            acquiredUid = curUid or egg.uid
            break
        end

        if os.clock() - lastRetry >= 0.25 then
            lastRetry = os.clock()
            carryEgg(egg.uid)
            if prompt and fireproximityprompt then
                pcall(fireproximityprompt, prompt)
            end
        end

        task.wait(0.03)
    end

    -- Immediately proceed to return as soon as the egg is acquired
    if acquired then
        if Config.debugMode then print("[LH] Egg acquired instantly, initiating return") end
        deliverCarriedEgg(acquiredUid)
    else
        if Config.debugMode then print("[LH] Failed to acquire egg within timeout") end
    end
end

local function autoStealCycle()
    if loopRunning then return end
    loopRunning = true
    while Config.autoSteal do
        singleStealIteration()
    end
    cancelTween()
    loopRunning = false
end

-- ======================= WINDUI =======================

local Window = WindUI:CreateWindow({
    Title    = "Linkhive — Steal An Egg v2",
    Author   = "Fast Auto Steal",
    Folder   = "LH_StealAnEgg",
    Icon     = "solar:eggs-bold-duotone",
    Theme    = "Dark",
    Size     = UDim2.fromOffset(580, 520),
    Transparent = true,
    ToggleKey = Enum.KeyCode.G,
})

-- ===== Main Tab =====
local MainTab = Window:Tab({ Title = "Main", Icon = "solar:play-bold" })

MainTab:Toggle({
    Title = "Auto Steal",
    Desc  = "Automatically find, grab, and deliver eggs",
    Value = false,
    Flag  = "auto_steal",
    Callback = function(state)
        Config.autoSteal = state
        if state then
            notify("Auto Steal", "Started")
            task.spawn(autoStealCycle)
        else
            cancelTween()
            notify("Auto Steal", "Stopped")
        end
    end,
})

MainTab:Button({
    Title = "Steal Once",
    Desc  = "Run a single steal cycle now",
    Icon  = "solar:bolt-bold",
    Callback = function()
        if loopRunning then
            notify("Auto Steal", "Loop is already running — stop it first")
            return
        end
        task.spawn(function()
            loopRunning = true
            notify("Auto Steal", "Running single steal cycle...")
            singleStealIteration()
            loopRunning = false
            notify("Auto Steal", "Single cycle complete")
        end)
    end,
})

MainTab:Button({
    Title = "Cancel Tween",
    Desc  = "Stop the current tween immediately",
    Icon  = "solar:close-circle-bold",
    Callback = function()
        cancelTween()
    end,
})

MainTab:Button({
    Title = "Refresh SafeZone",
    Desc  = "Re-scan workspace for SafeZone bounds",
    Icon  = "solar:refresh-bold",
    Callback = function()
        SafeZoneBounds = computeSafeZoneBounds()
        if SafeZoneBounds then
            notify("SafeZone", "Found and bounds updated")
        else
            notify("SafeZone", "Not found in workspace")
        end
    end,
})

MainTab:Divider()

-- Status display
local statusLabel = MainTab:Paragraph({
    Title = "Status",
    Desc  = "Idle",
    Image = "solar:info-circle-bold",
})

local function updateStatus()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local pos = hrp and string.format("(%.0f, %.0f, %.0f)", hrp.Position.X, hrp.Position.Y, hrp.Position.Z) or "N/A"
    local carrying, uid = getCarryState()
    local ws = getWalkSpeed()
    local inSafe = hrp and isInSafeZone(hrp.Position) or false
    local desc = string.format(
        "Pos: %s | WS: %.0f | Carry: %s | Safe: %s\nEggs: %d total / %d filtered",
        pos, ws, carrying and "Yes" or "No", inSafe and "Yes" or "No",
        lastStats.total, lastStats.filtered
    )
    pcall(function()
        statusLabel:SetDesc(desc)
    end)
end

-- Update status every 2 seconds
task.spawn(function()
    while true do
        updateStatus()
        task.wait(2)
    end
end)

-- ===== Filter Tab =====
local FilterTab = Window:Tab({ Title = "Filter", Icon = "solar:filter-bold" })

-- Sort mode selector
local sortValues = {
    "Nearest First",
    "Highest Rarity First",
    "Lowest Rarity First",
    "By Area",
}
local sortValueMap = {
    ["Nearest First"] = "distance",
    ["Highest Rarity First"] = "rarity_desc",
    ["Lowest Rarity First"] = "rarity_asc",
    ["By Area"] = "area",
}

FilterTab:Dropdown({
    Title = "Sort Mode",
    Desc  = "How to prioritize eggs for stealing",
    Values = sortValues,
    Value = "Nearest First",
    Callback = function(selected)
        Config.sortMode = sortValueMap[selected] or "distance"
    end,
})

FilterTab:Divider()

-- Min rarity rank slider
FilterTab:Slider({
    Title = "Min Rarity Rank",
    Desc  = "Only steal eggs from areas with this rarity rank or higher (0 = all)",
    Value = { Min = 0, Max = 12, Default = 0 },
    Step = 1,
    Flag = "min_rarity",
    Callback = function(v)
        Config.minRarityRank = v
    end,
})

FilterTab:Divider()

-- Area multi-select dropdown (dynamically built from game data)
-- Build display strings that include the area name and its rarity
local areaDisplayToId = {}  -- display string -> area id
local areaValues = {}
for _, area in ipairs(AreaList) do
    local rarityName = area.rarityId and (RarityLookup[area.rarityId] and RarityLookup[area.rarityId].displayName or area.rarityId) or "?"
    local display = string.format("%s [%s]", area.displayName, rarityName)
    areaDisplayToId[display] = area.id
    table.insert(areaValues, display)
end

if #areaValues > 0 then
    FilterTab:Dropdown({
        Title = "Target Areas",
        Desc  = "Select specific areas to steal from (empty = all areas)",
        Values = areaValues,
        Multi = true,
        AllowNone = true,
        Callback = function(selected)
            Config.selectedAreas = {}
            if type(selected) == "table" then
                for _, display in ipairs(selected) do
                    local areaId = areaDisplayToId[display]
                    if areaId then
                        Config.selectedAreas[areaId] = true
                    end
                end
            end
        end,
    })
end

FilterTab:Divider()

-- Rarity multi-select dropdown (dynamically built from game data)
local rarityDisplayToId = {}  -- display string -> rarity id
local rarityValues = {}
for _, rarity in ipairs(RarityList) do
    local display = string.format("%s (Rank %d)", rarity.displayName, rarity.rank)
    rarityDisplayToId[display] = rarity.id
    table.insert(rarityValues, display)
end

if #rarityValues > 0 then
    FilterTab:Dropdown({
        Title = "Target Rarities",
        Desc  = "Select specific rarities to steal from (empty = all rarities)",
        Values = rarityValues,
        Multi = true,
        AllowNone = true,
        Callback = function(selected)
            Config.selectedRarities = {}
            if type(selected) == "table" then
                for _, display in ipairs(selected) do
                    local rarityId = rarityDisplayToId[display]
                    if rarityId then
                        Config.selectedRarities[rarityId] = true
                    end
                end
            end
        end,
    })
end

FilterTab:Toggle({
    Title = "Skip Own Eggs",
    Desc  = "Don't steal eggs that belong to you",
    Value = true,
    Flag  = "skip_own",
    Callback = function(state)
        Config.skipOwnEggs = state
    end,
})

-- ===== Settings Tab =====
local SettingsTab = Window:Tab({ Title = "Settings", Icon = "solar:settings-bold" })

SettingsTab:Slider({
    Title = "Adaptive Speed (outbound / crossing)",
    Desc  = "Speed for outbound travel and safe zone crossing (studs/s)",
    Value = { Min = 100, Max = 1000, Default = 400 },
    Step = 25,
    Flag = "adaptive_speed",
    Callback = function(v)
        Config.adaptiveSpeed = v
    end,
})

SettingsTab:Slider({
    Title = "Fast Speed (return)",
    Desc  = "Tween speed returning to safe zone doorstep (studs/s)",
    Value = { Min = 200, Max = 20000, Default = 8000 },
    Step = 100,
    Flag = "fast_speed",
    Callback = function(v)
        Config.fastSpeed = v
    end,
})

SettingsTab:Slider({
    Title = "Doorstep Settle Delay",
    Desc  = "Seconds to wait at doorstep for server position sync",
    Value = { Min = 0.15, Max = 1.2, Default = 0.45 },
    Step = 0.05,
    Flag = "settle_delay",
    Callback = function(v)
        Config.settleDelay = v
    end,
})

SettingsTab:Slider({
    Title = "Doorstep Re-grab Timeout",
    Desc  = "Max seconds to attempt re-grabbing dropped egg",
    Value = { Min = 1.0, Max = 6.0, Default = 3.0 },
    Step = 0.5,
    Flag = "regrab_timeout",
    Callback = function(v)
        Config.regrabTimeout = v
    end,
})

SettingsTab:Toggle({
    Title = "Auto Place on Plot",
    Desc  = "Automatically place the stolen egg on your plot",
    Value = true,
    Flag  = "auto_place",
    Callback = function(state)
        Config.autoPlace = state
    end,
})

SettingsTab:Toggle({
    Title = "Debug Mode",
    Desc  = "Print detailed logs to console",
    Value = false,
    Flag  = "debug_mode",
    Callback = function(state)
        Config.debugMode = state
    end,
})

-- ===== Info Tab =====
local InfoTab = Window:Tab({ Title = "Info", Icon = "solar:document-bold" })

local function getRemoteStatus()
    local lines = {}
    for name, remote in pairs(Remotes) do
        table.insert(lines, string.format("%s: %s", name, remote and "Found" or "Missing"))
    end
    return table.concat(lines, "\n")
end

local function getModuleStatus()
    local lines = {}
    table.insert(lines, "EggState: " .. (ok_EggState and "Loaded" or "Failed"))
    table.insert(lines, "PlotState: " .. (ok_PlotState and "Loaded" or "Failed"))
    table.insert(lines, "Save: " .. (ok_Save and "Loaded" or "Failed"))
    table.insert(lines, "TreadmillUtil: " .. (ok_Treadmill and "Loaded" or "Failed"))
    table.insert(lines, "Rarity: " .. (ok_Rarity and string.format("Loaded (%d rarities)", #RarityList) or "Failed"))
    table.insert(lines, "Areas: " .. (ok_Areas and string.format("Loaded (%d areas)", #AreaList) or "Failed"))
    return table.concat(lines, "\n")
end

local function getSafeZoneInfo()
    if not SafeZoneBounds then return "SafeZone not found" end
    local b = SafeZoneBounds
    return string.format(
        "Center: (%.1f, %.1f, %.1f)\nX: %.1f to %.1f\nZ: %.1f to %.1f",
        b.center.X, b.center.Y, b.center.Z,
        b.minX, b.maxX,
        b.minZ, b.maxZ
    )
end

local function getEggListInfo()
    local allEggs = collectEggs()
    local filtered = filterEggs(allEggs)
    local areaCounts = {}
    for _, egg in ipairs(allEggs) do
        local key = egg.areaId or "Unknown"
        areaCounts[key] = (areaCounts[key] or 0) + 1
    end
    local lines = {}
    table.insert(lines, string.format("Total eggs: %d | Filtered: %d", #allEggs, #filtered))
    for _, area in ipairs(AreaList) do
        local count = areaCounts[area.id] or 0
        if count > 0 then
            local rarityName = area.rarityId and (RarityLookup[area.rarityId] and RarityLookup[area.rarityId].displayName or area.rarityId) or "?"
            table.insert(lines, string.format("  %s [%s]: %d eggs", area.displayName, rarityName, count))
        end
    end
    return table.concat(lines, "\n")
end

InfoTab:Paragraph({
    Title = "Modules",
    Desc  = getModuleStatus(),
    Image = "solar:server-bold",
})

InfoTab:Paragraph({
    Title = "Remotes",
    Desc  = getRemoteStatus(),
    Image = "solar:wi-router-bold",
})

InfoTab:Paragraph({
    Title = "Safe Zone",
    Desc  = getSafeZoneInfo(),
    Image = "solar:shield-check-bold",
})

InfoTab:Paragraph({
    Title = "Walk Speed",
    Desc  = string.format("Current natural walk speed: %.2f studs/s", getWalkSpeed()),
    Image = "solar:gauge-bold",
})

local eggInfoLabel = InfoTab:Paragraph({
    Title = "Egg Census",
    Desc  = "Scanning...",
    Image = "solar:eggs-bold",
})

-- Refresh egg census periodically
task.spawn(function()
    while true do
        local info = getEggListInfo()
        pcall(function() eggInfoLabel:SetDesc(info) end)
        task.wait(5)
    end
end)

-- ===== Initialize =====
notify("Linkhive v2", "Steal An Egg loaded. Ready.")
if Config.autoSteal then
    task.spawn(autoStealCycle)
end
