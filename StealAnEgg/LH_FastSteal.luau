--!strict
-- Linkhive -- Steal An Egg v6
-- Safe getconnections-based anticheat suppression (no player death at any speed)
-- with enhanced v4-style egg delivery mechanism
--
-- Key approach: Uses getconnections to directly disable anticheat handlers
--   (Kernel, PushBack, Anti, Obby, Teleport) on RunService signals during
--   each tween, then re-enables them after. This is the v4 approach that
--   never caused player death, unlike v5's Workspace attribute approach.
--
-- Enhanced delivery (v5 improvements retained):
--   - postCrossHold for server position sync after crossing boundary
--   - holdPosition with PlatformStand to prevent physics drift
--   - CFrame re-assertion in tweenTo cleanup
--   - restoreHumanoidState helper for consistent state restoration
--   - tweenPathAndWait with raycast-based wall avoidance
--
-- Sequence: tween to egg (wall-aware) -> hold -> carry -> tween to doorstep
--   -> settle -> drop -> re-grab -> cross boundary -> hold for server sync
--   -> (optional) place on plot -> restore humanoid state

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

-- ── Module requires ──────────────────────────────────────────────────
local ok_EggState, EggState       = pcall(require, ReplicatedStorage.Client.EggState)
local ok_PlotState, PlotState     = pcall(require, ReplicatedStorage.Client.PlotState)
local ok_Save, Save               = pcall(require, ReplicatedStorage.Shared.Save)
local ok_Treadmill, TreadmillUtil = pcall(require, ReplicatedStorage.Shared.Util.TreadmillUtil)

local ok_Rarity, Rarity           = pcall(require, ReplicatedStorage.Data.Rarity)
local ok_Areas, Areas             = pcall(require, ReplicatedStorage.Data.Areas)

-- ── Rarity / Area data (dynamic, no hardcoding) ──────────────────────
local RarityList, RarityLookup = {}, {}
if ok_Rarity and Rarity and type(Rarity.Rarities) == "table" then
    for id, data in pairs(Rarity.Rarities) do
        if type(data) == "table" then
            local entry = { id = id, displayName = data.DisplayName or id, rank = tonumber(data.Rank) or 0 }
            table.insert(RarityList, entry)
            RarityLookup[id] = entry
        end
    end
    table.sort(RarityList, function(a, b) return a.rank < b.rank end)
end

local AreaList, AreaLookup = {}, {}
if ok_Areas and Areas and type(Areas.Directory) == "table" then
    for id, data in pairs(Areas.Directory) do
        if type(data) == "table" then
            local rarityId, rarityRank = nil, 0
            if data.Rarity and type(data.Rarity) == "table" then
                rarityId = data.Rarity._id
                rarityRank = tonumber(data.Rarity.Rank) or 0
            end
            local entry = { id = id, displayName = data.DisplayName or id, rarityId = rarityId, rarityRank = rarityRank }
            table.insert(AreaList, entry)
            AreaLookup[id] = entry
        end
    end
    table.sort(AreaList, function(a, b) return (a.rarityRank or 0) < (b.rarityRank or 0) end)
end

-- ── Remote discovery ─────────────────────────────────────────────────
local Networking = ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networking")

local function findRemote(fullName)
    for _, desc in ipairs(Networking:GetDescendants()) do
        if (desc:IsA("RemoteFunction") or desc:IsA("RemoteEvent")) and desc.Name == fullName then
            return desc
        end
    end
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
    Remotes.AskFieldEggCarry    = findRemote("RF/EggWorld/AskFieldEggCarry")
    Remotes.AskFieldEggDrop     = findRemote("RF/EggWorld/AskFieldEggDrop")
    Remotes.AskPlaceEgg         = findRemote("RF/EggWorld/AskPlaceEgg")
    Remotes.AskHatch            = findRemote("RF/EggWorld/AskHatch")
    Remotes.AskFinishHatch      = findRemote("RF/EggWorld/AskFinishHatch")
    Remotes.AskSlowToggleSet    = findRemote("RF/Treadmill/AskSlowToggleSet")
    Remotes.AskFieldEggSnapshot = findRemote("RF/EggWorld/AskFieldEggSnapshot")
end
initRemotes()

-- ── Config ───────────────────────────────────────────────────────────
-- v6: Reverts to v4-style getconnections anticheat suppression (no death
--   at any speed). Speeds kept conservative like v4 (400/750/400) since
--   the v4 suppression is per-tween, not a global attribute toggle.
--   Keeps v5 enhancements: postCrossHold for server position sync,
--   tweenPathAndWait for wall avoidance, holdPosition with PlatformStand,
--   CFrame re-assertion in cleanup, restoreHumanoidState helper.
local Config = {
    autoSteal         = false,
    -- Speed: moderate speeds proven safe in v4 (no death at any speed)
    outboundSpeed     = 400,    -- to egg
    returnSpeed       = 750,    -- to doorstep
    crossingSpeed     = 400,    -- into safe zone
    -- Settle at doorstep for server position sync
    settleDelay       = 0.45,  -- v4 value — enough for server replication
    -- Position re-sync hold after crossing into safe zone
    postCrossHold     = 0.30,   -- v5 enhancement — prevents egg desync
    -- Max distance from dropped egg for server carry validation
    regrabProximity   = 12,
    -- Max seconds to attempt re-grab
    regrabTimeout     = 3.0,    -- v4 value — more generous
    -- Auto-place the egg on your plot after crossing
    autoPlace         = true,
    debugMode         = false,
    selectedAreas     = {},
    selectedRarities  = {},
    minRarityRank     = 0,
    sortMode          = "distance",
    skipOwnEggs       = true,
}

local loopRunning  = false
local currentTween = nil
local lastStats    = { total = 0, filtered = 0 }

-- ── SafeZone geometry ────────────────────────────────────────────────
local SafeZone = nil
local SafeZoneBounds = nil

local function findSafeZone()
    local sz = Workspace:FindFirstChild("SafeZone")
    if sz and sz:IsA("BasePart") then return sz end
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
        center = cf.Position,
        minX   = cf.X - halfX,
        maxX   = cf.X + halfX,
        minZ   = cf.Z - halfZ,
        maxZ   = cf.Z + halfZ,
        y      = cf.Y,
    }
end

SafeZoneBounds = computeSafeZoneBounds()

local function isInSafeZone(pos)
    if not SafeZoneBounds then return false end
    return pos.X >= SafeZoneBounds.minX and pos.X <= SafeZoneBounds.maxX
       and pos.Z >= SafeZoneBounds.minZ and pos.Z <= SafeZoneBounds.maxZ
end

-- Doorstep: just outside the SeparationLine (X > 552.2), at safe zone height.
-- Inside: just inside the safe zone (X < 552.2).
local function getSafeZoneDoorstep()
    -- Try SeparationLine from the live workspace
    local areas = Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Areas")
    local sep = areas and areas:FindFirstChild("SeparationLine")
    local gx, gz, gy = 552.2, -364.5, 68.5

    if sep and sep:IsA("BasePart") then
        gx = sep.Position.X
        gz = sep.Position.Z
        gy = sep.Position.Y + 1.0
    elseif SafeZoneBounds then
        gx = SafeZoneBounds.maxX
        gz = SafeZoneBounds.center.Z
        gy = SafeZoneBounds.y + 1.4
    end

    -- Doorstep: ~10 studs outside the boundary (server sees us just outside safe zone)
    local doorstepPos  = Vector3.new(gx + 10, gy, gz)
    -- Inside: ~10 studs inside the safe zone
    local insideSafePos = Vector3.new(gx - 12, gy, gz)
    return doorstepPos, insideSafePos, gx
end

-- ── WalkSpeed ────────────────────────────────────────────────────────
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

-- ── Anticheat suppression (v4 approach — no death at any speed) ─────
-- v4 used getconnections-based suppression: it finds and disables the
-- specific anticheat connection handlers (Kernel, PushBack, Anti) on
-- RunService.PostSimulation during tweens, then re-enables them after.
-- This approach never caused player death because it directly prevents
-- the anticheat code from running, rather than relying on a Workspace
-- attribute that may be overridden server-side.
--
-- The v5 attribute approach (Workspace:SetAttribute("ClientObbyAntiTp",
-- false)) was found to cause player death at high speeds — the server
-- can re-set the attribute or the controller can re-arm mid-tween.
-- We revert to the proven v4 getconnections approach.

local function suppressMovementAnticheat()
    local disabled = {}
    if type(getconnections) == "function" then
        -- Disable connections on PostSimulation (the main heartbeat-like
        -- signal where anticheat checks run)
        for _, signal in ipairs({
            RunService.PostSimulation,
            RunService.PreSimulation,
            RunService.Heartbeat,
        }) do
            local ok, conns = pcall(getconnections, signal)
            if ok and type(conns) == "table" then
                for _, c in ipairs(conns) do
                    if c.Enabled and not c.ForeignState and c.LuaConnection then
                        local sName = c.Script and c.Script.Name or ""
                        if sName:find("Kernel") or sName:find("PushBack")
                           or sName:find("Anti") or sName:find("Obby")
                           or sName:find("Teleport") then
                            pcall(function()
                                c:Disable()
                                table.insert(disabled, c)
                            end)
                        end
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

-- ── Death detection (safety only, not a lock) ───────────────────────
-- With v4-style getconnections anticheat suppression, the player should
-- never be killed by the anticheat at any speed. We keep a lightweight
-- death detection so that if the character somehow dies (e.g. another
-- player kills them), in-flight tweens abort cleanly and auto-steal
-- stops until manually restarted. But unlike v5, we do NOT permanently
-- lock the toggle — the user can simply restart after respawning.
local characterDied = false
local autoStealToggleRef = nil   -- forward decl, captured at UI section below

local function cancelTween()
    if currentTween then
        if currentTween.conn then
            pcall(function() currentTween.conn:Disconnect() end)
            currentTween.conn = nil
        end
        if currentTween.cleanup then
            pcall(currentTween.cleanup)
            currentTween.cleanup = nil
        end
    end
    currentTween = nil
end

local function onCharacterDeath()
    characterDied = true
    cancelTween()
    Config.autoSteal = false
    if autoStealToggleRef then
        pcall(function() autoStealToggleRef:Set(false, false, false) end)
    end
    task.spawn(function()
        notify("Auto Steal", "Character died — auto-steal stopped. Restart after respawn.")
    end)
end

local function hookHumanoid(humanoid)
    if not humanoid then return end
    humanoid.Died:Once(function()
        onCharacterDeath()
    end)
end

local function hookCharacter(char)
    if not char then return end
    characterDied = false
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then hookHumanoid(hum) end
    char.ChildAdded:Connect(function(child)
        if child:IsA("Humanoid") then hookHumanoid(child) end
    end)
end

-- Hook the current character and any future respawned character.
LocalPlayer.CharacterAdded:Connect(hookCharacter)
if LocalPlayer.Character then hookCharacter(LocalPlayer.Character) end

-- ── Anticheat-safe tween engine ──────────────────────────────────────
-- v4 approach: suppress anticheat connections per-tween via getconnections.
-- This directly disables the anticheat handlers during the tween and
-- re-enables them in cleanup. PlatformStand + AutoRotate = false provides
-- a secondary safety net. Collisions disabled to avoid physics issues.
-- Velocity zeroed every frame as belt-and-suspenders.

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

    -- Save humanoid state
    local wasPlatformStand = hum.PlatformStand
    local wasAutoRotate    = hum.AutoRotate
    hum.PlatformStand = true
    hum.AutoRotate    = false

    -- v4-style anticheat suppression: disable connections for the tween duration
    local restoreAnticheatFn = suppressMovementAnticheat()

    -- Disable collisions (prevents physics issues at speed)
    local parts = {}
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
            p.CanCollide = false
            table.insert(parts, p)
        end
    end

    local finished = false
    local conn
    local origChar = char
    local lookUnit = delta.Magnitude > 0.1 and delta.Unit or Vector3.new(0, 0, 1)

    local function cleanup()
        -- Restore collisions
        for _, p in ipairs(parts) do
            if p and p.Parent then p.CanCollide = true end
        end
        -- Restore humanoid state — only if the humanoid is still alive and
        -- still belongs to OUR original character.
        local ok2, c2 = pcall(function() return LocalPlayer.Character end)
        if ok2 and c2 and c2 == origChar then
            -- Snap to target and zero all velocity FIRST
            local sHrp2, hrp2 = pcall(function() return c2:FindFirstChild("HumanoidRootPart") end)
            if sHrp2 and hrp2 and hrp2.Parent then
                pcall(function()
                    hrp2.CFrame = CFrame.new(targetPos, targetPos + lookUnit)
                    hrp2.AssemblyLinearVelocity = Vector3.zero
                    hrp2.AssemblyAngularVelocity = Vector3.zero
                end)
            end
            -- THEN restore humanoid state
            local sHum, hum2 = pcall(function() return c2:FindFirstChildOfClass("Humanoid") end)
            if sHum and hum2 and hum2.Parent and typeof(hum2.Health) == "number" and hum2.Health > 0 then
                pcall(function() hum2.PlatformStand = wasPlatformStand end)
                pcall(function() hum2.AutoRotate    = wasAutoRotate    end)
                -- Re-set CFrame after PlatformStand restore to prevent drift
                if sHrp2 and hrp2 and hrp2.Parent then
                    pcall(function()
                        hrp2.CFrame = CFrame.new(targetPos, targetPos + lookUnit)
                        hrp2.AssemblyLinearVelocity = Vector3.zero
                        hrp2.AssemblyAngularVelocity = Vector3.zero
                    end)
                end
            end
        end
        -- Restore anticheat connections
        restoreAnticheatFn()
    end

    conn = RunService.Heartbeat:Connect(function()
        if finished then return end

        -- If the character died mid-tween, abort gracefully.
        local humAlive = true
        if hum and hum.Parent and typeof(hum.Health) == "number" then
            humAlive = hum.Health > 0
        elseif hum == nil or hum.Parent == nil then
            humAlive = false
        end
        if not humAlive then
            finished = true
            conn:Disconnect()
            cleanup()
            currentTween = nil
            if onDone then onDone(false) end
            return
        end

        local elapsed = os.clock() - startTime
        local alpha = math.clamp(elapsed / duration, 0, 1)

        -- Verify HRP is still valid
        if not hrp or not hrp.Parent then
            local c = LocalPlayer.Character
            hrp = c and c:FindFirstChild("HumanoidRootPart")
            if not hrp then
                finished = true
                conn:Disconnect()
                cleanup()
                currentTween = nil
                if onDone then onDone(false) end
                return
            end
        end

        if alpha >= 1 then
            finished = true
            conn:Disconnect()
            hrp.CFrame = CFrame.new(targetPos, targetPos + lookUnit)
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            cleanup()
            -- Re-assert CFrame after cleanup
            if hrp and hrp.Parent then
                hrp.CFrame = CFrame.new(targetPos, targetPos + lookUnit)
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end
            currentTween = nil
            if onDone then onDone(true) end
            return
        end

        local newPos = startPos:Lerp(targetPos, alpha)
        hrp.CFrame = CFrame.new(newPos, newPos + lookUnit)
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
    end)

    currentTween = { conn = conn, cleanup = cleanup }
end

-- Blocking wrapper around tweenTo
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

-- ── Wall-aware pathfinding ──────────────────────────────────────────
-- PathfindingService is not always available in exploit executors, so we
-- implement an iterative raycast-based waypoint extractor. It casts a ray
-- from the current position toward the target; if the ray hits a wall we
-- sample detour candidates (over / left / right / diagonal) and pick the
-- candidate whose forward raycast clears the most distance to the target.
-- This produces a piecewise-linear path that visibly navigates around
-- structures instead of teleporting straight through them.
--
-- Returns an array of Vector3 waypoints. The first entry is always the
-- supplied start position; the last entry is always the target position.

local _pathRayParams = nil
local function getPathRayParams()
    if _pathRayParams == nil then
        _pathRayParams = RaycastParams.new()
        _pathRayParams.FilterType = Enum.RaycastFilterType.Exclude
    end
    local char = LocalPlayer.Character
    if char then
        _pathRayParams.FilterDescendantsInstances = { char }
    end
    return _pathRayParams
end

local PATH_STEP_HEIGHT  = 2   -- raise ray start to avoid floor noise
local PATH_DETOUR_RAD   = 7   -- how far around an obstacle to detour
local PATH_MAX_ITER     = 10  -- max recursive waypoints
local PATH_MIN_DETOUR   = 4   -- close-enough threshold

local function computePathWaypoints(startPos, targetPos)
    if not startPos or not targetPos then
        return { startPos or targetPos, targetPos or startPos }
    end
    local totalDist = (targetPos - startPos).Magnitude
    -- Skip pathfinding for very short hops; direct lerp is fine.
    if totalDist < 60 then
        return { startPos, targetPos }
    end

    local params   = getPathRayParams()
    local waypoints = { startPos }
    local current   = startPos
    local maxStep   = math.clamp(totalDist * 0.35, 200, 900)

    for _ = 1, PATH_MAX_ITER do
        local toTarget  = targetPos - current
        local remaining = toTarget.Magnitude
        if remaining < PATH_MIN_DETOUR then break end

        local dir     = toTarget.Unit
        local stepLen = math.min(remaining, maxStep)
        local rayFrom = current + Vector3.new(0, PATH_STEP_HEIGHT, 0)
        local hit     = workspace:Raycast(rayFrom, dir * stepLen, params)

        if not hit then
            -- Path is clear all the way to the end of this ray segment.
            if stepLen + PATH_MIN_DETOUR >= remaining then
                waypoints[#waypoints + 1] = targetPos
                break
            else
                local wp = current + dir * stepLen
                waypoints[#waypoints + 1] = wp
                current = wp
            end
        else
            -- Hit a wall. Pick a detour.
            local hitPoint  = hit.Position
            local hitNormal = hit.Normal
            local freeLen   = math.max(0, (hitPoint - rayFrom).Magnitude - 2)
            -- Choose a horizontal perpendicular direction
            local hPerp = Vector3.new(hitNormal.X, 0, hitNormal.Z)
            local perpDir
            if hPerp.Magnitude > 0.15 then
                perpDir = hPerp.Unit
            else
                -- Surface is mostly vertical/horizontal; pick a perp from travel dir
                perpDir = Vector3.new(-dir.Z, 0, dir.X)
                if perpDir.X * dir.X + perpDir.Z * dir.Z < 0 then
                    perpDir = -perpDir
                end
            end

            -- Candidate detour points to evaluate
            local candidates = {
                hitPoint + Vector3.new(0, 7, 0),                -- go up and over
                hitPoint + perpDir * PATH_DETOUR_RAD,           -- around one side
                hitPoint - perpDir * PATH_DETOUR_RAD,           -- around the other side
                hitPoint + perpDir * 4 + Vector3.new(0, 4, 0),   -- up + side combo
                hitPoint - perpDir * 4 + Vector3.new(0, 4, 0),   -- up + other side
            }

            local best, bestScore = nil, -1
            for _, cand in ipairs(candidates) do
                local cToTarget  = targetPos - cand
                local cRemaining = cToTarget.Magnitude
                if cRemaining < PATH_MIN_DETOUR then
                    best, bestScore = cand, math.huge
                    break
                end
                local cDir       = cToTarget.Unit
                local cRayFrom   = cand + Vector3.new(0, PATH_STEP_HEIGHT, 0)
                local cRayLen    = math.min(cRemaining, maxStep)
                local cHit       = workspace:Raycast(cRayFrom, cDir * cRayLen, params)
                local score      = cHit and (cHit.Position - cRayFrom).Magnitude or math.huge
                if score > bestScore then
                    bestScore = score
                    best      = cand
                end
            end

            if best and bestScore > 0 then
                waypoints[#waypoints + 1] = best
                current = best
            else
                -- Couldn't find a clear detour. Advance a fraction of the
                -- open distance toward the target so we keep making headway
                -- even in cramped geometry, then try again next iteration.
                local partial = current + dir * math.max(2, freeLen * 0.5)
                waypoints[#waypoints + 1] = partial
                current = partial
            end
        end
    end

    -- Always finish exactly on targetPos
    local last = waypoints[#waypoints]
    if last and (last - targetPos).Magnitude > 1 then
        waypoints[#waypoints + 1] = targetPos
    end

    return waypoints
end

-- Chain tweenTo through every waypoint produced by computePathWaypoints.
-- Behaves like tweenAndWait(targetPos, speed) but with obstacle avoidance.
local function tweenPathAndWait(targetPos, speed)
    if not targetPos then return false end
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return false end

    local waypoints = computePathWaypoints(char.HumanoidRootPart.Position, targetPos)
    if #waypoints <= 1 then
        return tweenAndWait(targetPos, speed)
    end

    local be = Instance.new("BindableEvent")
    local finalResult = true
    local index = 0

    local function advance()
        index = index + 1
        if index > #waypoints then
            be:Fire()
            return
        end
        local c = LocalPlayer.Character
        if not c or not c:FindFirstChild("HumanoidRootPart") then
            finalResult = false
            be:Fire()
            return
        end
        local hu = c:FindFirstChildOfClass("Humanoid")
        if characterDied or (hu and hu.Health <= 0) then
            finalResult = false
            be:Fire()
            return
        end
        local wp = waypoints[index]
        if (wp - c.HumanoidRootPart.Position).Magnitude < 4 then
            advance()
            return
        end
        tweenTo(wp, speed, function(ok)
            if not ok then finalResult = false end
            advance()
        end)
    end

    advance()
    be.Event:Wait()
    be:Destroy()
    return finalResult
end

-- ── Hold position for server sync ────────────────────────────────────
-- Repeatedly set CFrame + zero velocity for `duration` seconds so the
-- server's replicated position converges with our client position.
-- v4: With anticheat disabled, we need only ~1 replication tick (~0.1s)
-- v5: Keep PlatformStand = true during hold so the server's humanoid
--   physics controller doesn't fight our CFrame writes. Without this,
--   the server's physics simulation drifts the character back toward
--   the last server-known position (the doorstep), causing the desync.
local function restoreHumanoidState()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Parent and typeof(hum.Health) == "number" and hum.Health > 0 then
        pcall(function() hum.PlatformStand = false end)
        pcall(function() hum.AutoRotate = true end)
    end
end

local function holdPosition(pos, duration)
    local deadline = os.clock() + duration
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    -- Keep PlatformStand = true during the hold so the server's humanoid
    -- physics controller doesn't fight our CFrame writes. Without this,
    -- the server's physics simulation drifts the character back toward
    -- the last server-known position, causing the desync.
    if hum then
        hum.PlatformStand = true
        hum.AutoRotate = false
    end
    while os.clock() < deadline do
        local c = LocalPlayer.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if h then
            h.CFrame = CFrame.new(pos)
            h.AssemblyLinearVelocity = Vector3.zero
            h.AssemblyAngularVelocity = Vector3.zero
        end
        RunService.Heartbeat:Wait()
    end
    -- Leave PlatformStand = true after the hold. The caller handles the
    -- full restore via restoreHumanoidState(). We keep it on so the gap
    -- between hold and the next operation doesn't trigger physics drift.
end

-- ── EggState helpers ──────────────────────────────────────────────────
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

-- ── Slot/prompt position caching ─────────────────────────────────────
-- v4: Cache slot positions and prompt maps to avoid rebuilding every
-- collectEggs() call. Invalidate when auto-steal starts or on manual refresh.
local SlotMapCache = nil
local PromptMapCache = nil

local function buildSlotPositionMap()
    if SlotMapCache then return SlotMapCache end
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
            map[slot.Name] = pos
        end
    end
    SlotMapCache = map
    return map
end

local function buildPromptUidMap(slotPosMap)
    if PromptMapCache then return PromptMapCache end
    local map = {}
    for _, d in ipairs(Workspace:GetChildren()) do
        if d.Name == "SmartPromptPart" and d:IsA("BasePart") then
            local pp = d:FindFirstChildWhichIsA("ProximityPrompt")
            if pp and pp.Name == "CarryAreaEgg" then
                local bestUid, bestDist = nil, math.huge
                for uid, slotPos in pairs(slotPosMap) do
                    local dist = (slotPos - d.Position).Magnitude
                    if dist < bestDist and dist < 15 then
                        bestDist = dist
                        bestUid  = uid
                    end
                end
                if bestUid then
                    map[bestUid] = pp
                end
            end
        end
    end
    PromptMapCache = map
    return map
end

-- Invalidate caches (called on refresh or when auto-steal starts)
local function invalidateCaches()
    SlotMapCache = nil
    PromptMapCache = nil
end

local function getAreaRarityRank(areaId)
    if not areaId then return 0 end
    local area = AreaLookup[areaId]
    return area and (area.rarityRank or 0) or 0
end

local function getAreaRarityId(areaId)
    if not areaId then return nil end
    local area = AreaLookup[areaId]
    return area and area.rarityId or nil
end

-- ── Egg collection & filtering ───────────────────────────────────────
local function collectEggs()
    local snap = getFieldSnapshot()
    if not snap or not snap.Records then return {} end

    local slotPosMap  = buildSlotPositionMap()
    local promptUidMap = buildPromptUidMap(slotPosMap)
    local myUid = tostring(LocalPlayer.UserId)
    local eggs = {}

    for _, record in ipairs(snap.Records) do
        if type(record) == "table" and type(record.Uid) == "string" then
            local uid = record.Uid
            local pos = slotPosMap[uid]

            -- Fallback: direct lookup in AreaEggSlotsClient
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
                local areaId     = record.AreaId
                local rarityId   = getAreaRarityId(areaId)
                local rarityRank = getAreaRarityRank(areaId)
                local isOwn      = string.find(uid, "FirstAreaEgg_" .. myUid .. "_", 1, true) ~= nil

                table.insert(eggs, {
                    uid          = uid,
                    pos          = pos,
                    areaId       = areaId or "Unknown",
                    rarityId     = rarityId,
                    rarityRank   = rarityRank or 0,
                    assetCategory= record.AssetCategory or "Unknown",
                    isOwn        = isOwn,
                    prompt       = promptUidMap[uid],
                })
            end
        end
    end

    return eggs
end

local function filterEggs(eggs)
    local filtered = {}
    for _, egg in ipairs(eggs) do
        if not (Config.skipOwnEggs and egg.isOwn) then
            local areaOk = true
            if next(Config.selectedAreas) ~= nil then
                areaOk = Config.selectedAreas[egg.areaId] == true
            end

            local rarityOk = true
            if next(Config.selectedRarities) ~= nil and egg.rarityId then
                rarityOk = Config.selectedRarities[egg.rarityId] == true
            end

            local rankOk = (egg.rarityRank or 0) >= Config.minRarityRank

            if areaOk and rarityOk and rankOk then
                table.insert(filtered, egg)
            end
        end
    end
    return filtered
end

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
    else -- distance (nearest first)
        table.sort(eggs, function(a, b)
            local da = fromPos and (a.pos - fromPos).Magnitude or 0
            local db = fromPos and (b.pos - fromPos).Magnitude or 0
            return da < db
        end)
    end
end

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

-- ── Carry / Drop / Place operations ──────────────────────────────────
local function carryEgg(uid)
    if not uid then return false end

    -- Preferred: use the EggState client module (handles prompt + remote internally)
    if ok_EggState and EggState and EggState.CarryFieldEgg then
        local s, res = pcall(EggState.CarryFieldEgg, uid)
        if Config.debugMode then
            print("[LH] carryEgg CarryFieldEgg:", s, tostring(res))
        end
        if s then return true end
    end

    -- Fallback: invoke the server remote directly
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

-- Fire a proximity prompt (if executor supports it)
local function firePrompt(prompt)
    if not prompt then return end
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
    if fireproximityprompt then
        pcall(fireproximityprompt, prompt)
    end
end

-- ── Plot resolution ───────────────────────────────────────────────────
local function getPlotPosition()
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
        for _, plot in ipairs(plotsFolder:GetChildren()) do
            if plot:IsA("Model") then
                return plot:GetPivot().Position
            end
        end
    end
    return nil
end

-- ── Speed unthrottle ─────────────────────────────────────────────────
local lastSlowToggle = 0
local function unthrottleSpeed()
    if os.clock() - lastSlowToggle < 14 then return end
    lastSlowToggle = os.clock()
    if Remotes.AskSlowToggleSet then
        pcall(function()
            Remotes.AskSlowToggleSet:InvokeServer(false)
        end)
    end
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

local function notify(title, content)
    pcall(function()
        WindUI:Notify({ Title = title, Content = content, Duration = 3, Icon = "solar:check-circle-bold" })
    end)
end

-- ═════════════════════════════════════════════════════════════════════
--  CORE: Server-Validated Steal Sequence
-- ═════════════════════════════════════════════════════════════════════

-- Step 1: Travel to egg and pick it up
-- v6: Uses tweenPathAndWait for wall avoidance, holdPosition for server
-- sync, and v4-style per-tween anticheat suppression (no death risk).
local function acquireEgg(egg)
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return false end

    if Config.debugMode then
        print(string.format("[LH] Tweening to egg %s at %s, speed=%d",
            egg.uid, tostring(egg.pos), Config.outboundSpeed))
    end
    local ok = tweenPathAndWait(egg.pos, Config.outboundSpeed)
    if not ok then
        if Config.debugMode then print("[LH] Tween to egg failed") end
        restoreHumanoidState()
        return false
    end

    -- Hold position briefly for server sync before carrying
    holdPosition(egg.pos, 0.15)
    restoreHumanoidState()

    -- Activate prompt + remote to pick up the egg
    local prompt = egg.prompt
    if prompt then
        firePrompt(prompt)
    end
    carryEgg(egg.uid)

    -- Retry loop: confirm carry state
    local grabDeadline = os.clock() + 2.5
    local lastRetry     = os.clock()
    local acquired      = false
    local acquiredUid   = egg.uid

    while os.clock() < grabDeadline do
        local isCarrying, curUid = getCarryState()
        if isCarrying then
            acquired   = true
            acquiredUid = curUid or egg.uid
            break
        end

        if os.clock() - lastRetry >= 0.25 then
            lastRetry = os.clock()
            carryEgg(egg.uid)
            if prompt then
                firePrompt(prompt)
            end
        end

        task.wait(0.03)
    end

    if Config.debugMode then
        print("[LH] acquireEgg result:", acquired, "uid:", tostring(acquiredUid))
    end

    return acquired, acquiredUid
end

-- Re-grab the dropped egg near the doorstep.
-- v6: Extracted as standalone function (like v4's regrabDoorstepEgg).
-- Searches field snapshot for the original UID first, then falls back to
-- any dropped egg near the doorstep. Moves close enough for server
-- carry validation, then fires carry + prompt.
local function regrabDoorstepEgg(targetUid, doorstepPos, timeout)
    local deadline = os.clock() + (timeout or Config.regrabTimeout or 3.0)

    -- Quick first attempt: carry by original UID directly (remote-based)
    carryEgg(targetUid)
    task.wait(0.05)

    local isCarry, curUid = getCarryState()
    if isCarry then
        return true, curUid or targetUid
    end

    -- Fall back to position-based search
    while os.clock() < deadline and (loopRunning or Config.autoSteal) do
        local isCarry2, curUid2 = getCarryState()
        if isCarry2 then
            return true, curUid2 or targetUid
        end

        local char = LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local eggPos = nil
        local eggUid = nil

        -- Search field snapshot for our egg or any nearby dropped egg
        local snap = getFieldSnapshot()
        if snap and snap.Records then
            -- First: try exact UID match
            for _, r in ipairs(snap.Records) do
                if r.Uid == targetUid and (r.State == "Dropped" or r.State == "Slot") then
                    if typeof(r.BottomCFrame) == "CFrame" then
                        eggPos = r.BottomCFrame.Position
                        eggUid = r.Uid
                        break
                    elseif typeof(r.BoundsCFrame) == "CFrame" then
                        eggPos = r.BoundsCFrame.Position
                        eggUid = r.Uid
                        break
                    end
                end
            end

            -- Second: find closest dropped egg near doorstep
            if not eggPos then
                local closestDist = math.huge
                for _, r in ipairs(snap.Records) do
                    if r.State == "Dropped" and r.Uid then
                        local pos = nil
                        if typeof(r.BottomCFrame) == "CFrame" then
                            pos = r.BottomCFrame.Position
                        elseif typeof(r.BoundsCFrame) == "CFrame" then
                            pos = r.BoundsCFrame.Position
                        end
                        if pos then
                            local d = (pos - doorstepPos).Magnitude
                            if d < closestDist and d < 120 then
                                closestDist = d
                                eggPos = pos
                                eggUid  = r.Uid
                            end
                        end
                    end
                end
            end
        end

        -- Last resort: use SmartPromptPart positions
        if not eggPos then
            local closestDist = math.huge
            for _, d in ipairs(Workspace:GetChildren()) do
                if d.Name == "SmartPromptPart" and d:IsA("BasePart") then
                    local dist = (d.Position - doorstepPos).Magnitude
                    if dist < closestDist and dist < 120 then
                        local pp = d:FindFirstChildWhichIsA("ProximityPrompt")
                        if pp and pp.Name == "CarryAreaEgg" then
                            closestDist = dist
                            eggPos = d.Position
                        end
                    end
                end
            end
        end

        -- Move close to the egg if needed, then carry
        if hrp and eggPos then
            local distToEgg = (eggPos - hrp.Position).Magnitude
            if Config.debugMode then
                print(string.format("[LH] Distance to egg: %.1f (need < %d)", distToEgg, Config.regrabProximity))
            end
            if distToEgg > Config.regrabProximity then
                tweenPathAndWait(eggPos, Config.crossingSpeed)
                holdPosition(eggPos, 0.05)
                restoreHumanoidState()
                hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            end

            if hrp then
                local finalDist = (eggPos - hrp.Position).Magnitude
                if finalDist <= Config.regrabProximity then
                    if eggUid then
                        carryEgg(eggUid)
                    elseif targetUid then
                        carryEgg(targetUid)
                    end

                    if fireproximityprompt then
                        for _, d in ipairs(Workspace:GetChildren()) do
                            if d.Name == "SmartPromptPart" and d:IsA("BasePart") then
                                if (d.Position - eggPos).Magnitude < 30 then
                                    local pp = d:FindFirstChildWhichIsA("ProximityPrompt")
                                    if pp and pp.Name == "CarryAreaEgg" then
                                        firePrompt(pp)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        else
            if eggUid then
                carryEgg(eggUid)
            elseif targetUid then
                carryEgg(targetUid)
            end
        end

        task.wait(0.08)
    end

    return false, targetUid
end

-- Step 2: Deliver the carried egg to the safe zone
-- v6 sequence (v4 approach + v5 enhancements):
--   1. Tween to doorstep (per-tween anticheat suppression, wall avoidance)
--   2. Hold position at doorstep for server sync (settleDelay)
--   3. Drop egg while holding position
--   4. Re-grab egg via regrabDoorstepEgg (snapshot + prompt scanning)
--   5. Cross boundary into safe zone (tweenPathAndWait)
--   6. Hold inside safe zone for server sync (postCrossHold -- v5 enhancement)
--   7. (Optional) Place on plot
--   8. Restore humanoid state
--
-- Key difference from v5: NO global disableAnticheat/restoreAnticheat.
-- Each tween handles its own anticheat suppression via getconnections.
-- This is the v4 approach that never caused player death.
local function deliverCarriedEgg(carriedUid)
    local char = LocalPlayer.Character
    if not char then return false end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local doorstepPos, insideSafePos, boundaryX = getSafeZoneDoorstep()

    -- If already inside the safe zone, skip the doorstep dance
    if hrp.Position.X < (boundaryX - 2) then
        if Config.debugMode then print("[LH] Already inside safe zone") end
    else
        -- ── Phase 1: Fast tween to doorstep (just outside SeparationLine) ──
        if Config.debugMode then
            print(string.format("[LH] Phase 1: Tween to doorstep %s, speed=%d",
                tostring(doorstepPos), Config.returnSpeed))
        end
        notify("Auto Steal", "Returning to safe zone doorstep...")
        local okDoorstep = tweenPathAndWait(doorstepPos, Config.returnSpeed)
        if not okDoorstep then restoreHumanoidState(); return false end

        -- ── Phase 2: Settle at doorstep for server position sync ──
        if Config.debugMode then
            print(string.format("[LH] Phase 2: Settling at doorstep for %.2fs", Config.settleDelay))
        end
        notify("Auto Steal", "Syncing position with server...")
        holdPosition(doorstepPos, Config.settleDelay)
        restoreHumanoidState()

        -- ── Phase 3: Drop the egg ──
        if Config.debugMode then print("[LH] Phase 3: Dropping egg at doorstep") end
        notify("Auto Steal", "Dropping egg at boundary...")
        local dropDeadline = os.clock() + 2.0
        local dropped = false
        while os.clock() < dropDeadline do
            local carrying = getCarryState()
            if not carrying then
                dropped = true
                break
            end
            holdPosition(doorstepPos, 0.08)
            dropEgg()
            task.wait(0.08)
        end
        restoreHumanoidState()

        if not dropped then
            if Config.debugMode then print("[LH] Failed to drop egg at doorstep") end
            notify("Auto Steal", "Failed to drop egg — retrying")
            dropEgg()
            task.wait(0.1)
            local stillCarrying = getCarryState()
            if stillCarrying then
                restoreHumanoidState()
                return false
            end
        end

        task.wait(0.12)

        -- ── Phase 4: Re-grab the egg ──
        if Config.debugMode then print("[LH] Phase 4: Re-grabbing egg") end
        notify("Auto Steal", "Re-grabbing egg...")
        local reCarried, newUid = regrabDoorstepEgg(carriedUid, doorstepPos, Config.regrabTimeout)
        if not reCarried then
            notify("Auto Steal", "Failed to re-grab egg at doorstep")
            restoreHumanoidState()
            task.wait(0.5)
            return false
        end
        carriedUid = newUid or carriedUid
        restoreHumanoidState()

        -- ── Phase 5: Cross the safe zone boundary ──
        if Config.debugMode then
            print(string.format("[LH] Phase 5: Crossing into safe zone at %s, speed=%d",
                tostring(insideSafePos), Config.crossingSpeed))
        end
        notify("Auto Steal", "Crossing safe zone boundary...")
        local okCross = tweenPathAndWait(insideSafePos, Config.crossingSpeed)
        if not okCross then restoreHumanoidState(); return false end

        -- ── Phase 6: Hold inside safe zone for server sync ──
        -- v5 enhancement: Hold the inside-safe-zone position for enough
        -- replication ticks so the server's authoritative position
        -- converges with the client position.
        holdPosition(insideSafePos, Config.postCrossHold)
        restoreHumanoidState()
    end

    -- ── Phase 7: (Optional) Place egg on plot ──
    if Config.autoPlace and carriedUid then
        local plotPos = getPlotPosition()
        if plotPos then
            notify("Auto Steal", "Delivering to plot...")
            local targetPos   = plotPos + Vector3.new(0, 3, 0)
            local placeCFrame = CFrame.new(targetPos)
            task.wait(0.15)
            tweenPathAndWait(targetPos, Config.returnSpeed)
            holdPosition(targetPos, Config.postCrossHold)
            restoreHumanoidState()
            task.wait(0.15)
            placeEgg(carriedUid, placeCFrame)
            task.wait(0.2)
        end
    end

    -- Final restore of humanoid state
    restoreHumanoidState()

    notify("Auto Steal", "Egg delivered safely!")
    return true
end

-- Single steal iteration: find egg → acquire → deliver
local function singleStealIteration()
    -- Character death check: bail out if died, but don't permanently lock.
    if characterDied then return end

    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then
        task.wait(0.5)
        return
    end
    -- Abort if the humanoid is dead (e.g. died between iterations).
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        task.wait(0.5)
        return
    end

    -- If already carrying, skip to delivery
    local carrying, carriedUid = getCarryState()
    if carrying then
        deliverCarriedEgg(carriedUid)
        return
    end

    -- Find the best egg to steal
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

    -- Step 1: Acquire the egg
    local acquired, acquiredUid = acquireEgg(egg)

    -- Step 2: Deliver the egg to the safe zone
    if acquired then
        if Config.debugMode then print("[LH] Egg acquired, initiating delivery") end
        deliverCarriedEgg(acquiredUid)
    else
        if Config.debugMode then print("[LH] Failed to acquire egg within timeout") end
    end
end

local function autoStealCycle()
    if loopRunning then return end
    if characterDied then return end
    loopRunning = true
    while Config.autoSteal and not characterDied do
        singleStealIteration()
    end
    cancelTween()
    loopRunning = false
end

-- ═════════════════════════════════════════════════════════════════════
--  UI
-- ═════════════════════════════════════════════════════════════════════

local Window = WindUI:CreateWindow({
    Title     = "Linkhive -- Steal An Egg v6",
    Author    = "Safe getconnections anticheat + enhanced egg delivery",
    Folder    = "LH_StealAnEgg",
    Icon      = "solar:eggs-bold-duotone",
    Theme     = "Dark",
    Size      = UDim2.fromOffset(580, 580),
    Transparent = true,
    ToggleKey = Enum.KeyCode.G,
})

local MainTab = Window:Tab({ Title = "Main", Icon = "solar:play-bold" })

local _, autoStealToggleRef = MainTab:Toggle({
    Title = "Auto Steal",
    Desc  = "Automatically find, grab, and deliver eggs through the validated sequence",
    Value = false,
    Flag  = "auto_steal",
    Callback = function(state)
        -- If the character died, block until manually restarted after respawn.
        if characterDied and state then
            pcall(function() autoStealToggleRef:Set(false, false, false) end)
            notify("Auto Steal", "Character died. Please respawn then restart.")
            return
        end
        Config.autoSteal = state
        if state then
            invalidateCaches()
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
        if characterDied then
            notify("Auto Steal", "Cannot run — character died. Respawn and restart.")
            return
        end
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
    Desc  = "Re-scan workspace for SafeZone bounds and invalidate caches",
    Icon  = "solar:refresh-bold",
    Callback = function()
        SafeZoneBounds = computeSafeZoneBounds()
        invalidateCaches()
        if SafeZoneBounds then
            notify("SafeZone", "Found and bounds updated")
        else
            notify("SafeZone", "Not found in workspace")
        end
    end,
})

MainTab:Divider()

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

task.spawn(function()
    while true do
        updateStatus()
        task.wait(2)
    end
end)

-- ── Filter Tab ───────────────────────────────────────────────────────
local FilterTab = Window:Tab({ Title = "Filter", Icon = "solar:filter-bold" })

local sortValues = {
    "Nearest First",
    "Highest Rarity First",
    "Lowest Rarity First",
    "By Area",
}
local sortValueMap = {
    ["Nearest First"]      = "distance",
    ["Highest Rarity First"] = "rarity_desc",
    ["Lowest Rarity First"]  = "rarity_asc",
    ["By Area"]            = "area",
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

local areaDisplayToId = {}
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
        end
    })
end

FilterTab:Divider()

local rarityDisplayToId = {}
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
        end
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

-- ── Settings Tab ─────────────────────────────────────────────────────
local SettingsTab = Window:Tab({ Title = "Settings", Icon = "solar:settings-bold" })

SettingsTab:Slider({
    Title = "Outbound Speed (to egg)",
    Desc  = "Tween speed when traveling to the target egg (studs/s)",
    Value = { Min = 100, Max = 1000, Default = 400 },
    Step = 25,
    Flag = "outbound_speed",
    Callback = function(v)
        Config.outboundSpeed = v
    end,
})

SettingsTab:Slider({
    Title = "Return Speed (to doorstep)",
    Desc  = "Tween speed for returning to safe zone doorstep (studs/s)",
    Value = { Min = 400, Max = 1500, Default = 750 },
    Step = 25,
    Flag = "return_speed",
    Callback = function(v)
        Config.returnSpeed = v
    end,
})

SettingsTab:Slider({
    Title = "Crossing Speed (into safe zone)",
    Desc  = "Tween speed for crossing into the safe zone and re-grab approach (studs/s)",
    Value = { Min = 100, Max = 1000, Default = 400 },
    Step = 25,
    Flag = "crossing_speed",
    Callback = function(v)
        Config.crossingSpeed = v
    end,
})

SettingsTab:Slider({
    Title = "Doorstep Settle Delay",
    Desc  = "Seconds to hold position at doorstep for server position sync",
    Value = { Min = 0.15, Max = 1.2, Default = 0.45 },
    Step = 0.05,
    Flag = "settle_delay",
    Callback = function(v)
        Config.settleDelay = v
    end,
})

SettingsTab:Slider({
    Title = "Post-Cross Position Hold",
    Desc  = "Seconds to hold inside-safe-zone position for server sync (fixes egg desync)",
    Value = { Min = 0.10, Max = 1.0, Default = 0.30 },
    Step = 0.05,
    Flag = "post_cross_hold",
    Callback = function(v)
        Config.postCrossHold = v
    end,
})

SettingsTab:Slider({
    Title = "Re-grab Proximity",
    Desc  = "Max distance from the dropped egg for server carry validation (studs)",
    Value = { Min = 5, Max = 30, Default = 12 },
    Step = 1,
    Flag = "regrab_proximity",
    Callback = function(v)
        Config.regrabProximity = v
    end,
})

SettingsTab:Slider({
    Title = "Re-grab Timeout",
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

-- ── Info Tab ─────────────────────────────────────────────────────────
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

task.spawn(function()
    while true do
        local info = getEggListInfo()
        pcall(function() eggInfoLabel:SetDesc(info) end)
        task.wait(5)
    end
end)

notify("Linkhive v6", "Steal An Egg loaded. Safe getconnections anticheat + enhanced delivery ready.")
if Config.autoSteal then
    task.spawn(autoStealCycle)
end
