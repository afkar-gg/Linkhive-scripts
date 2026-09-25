-- Standalone Test Script: Ride A Pet Real In-Game Basket & Claim Mechanism
-- Verified working:
-- 1. Move to egg -> fire ProximityPrompt
-- 2. Egg goes into your equipped basket (Character.Wooden.DisplayEgg)
-- 3. Return to ranch Baseplate
-- 4. Fire EggArrivalClaim:FireServer() -> transfers egg from basket to Backpack Tool
-- 5. Equip Tool -> Fire EggPlaced:FireServer() -> planted on ranch!

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local fireproximityprompt = fireproximityprompt or function() end

local function printLog(...)
    print("[TEST PICKUP]", ...)
end

local function getCharacterParts()
    local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local root = char:WaitForChild("HumanoidRootPart", 5)
    local hum = char:WaitForChild("Humanoid", 5)
    return char, root, hum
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

local function findBasket(char)
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Model") and (child:FindFirstChild("EggSpawn") or child.Name:lower():find("basket") or child.Name == "Wooden") then
            return child
        end
    end
    return nil
end

local function testPickupAndPlant()
    printLog("Starting verified Basket + Claim + Plant test...")

    local char, root, hum = getCharacterParts()
    if not root or not hum then
        warn("[TEST PICKUP] Character parts not found!")
        return
    end

    local ownPlot = findOwnPlot()
    if not ownPlot then
        warn("[TEST PICKUP] Own plot not found!")
        return
    end

    local ownBaseplate = ownPlot:FindFirstChild("Baseplate")
    if not ownBaseplate then
        warn("[TEST PICKUP] Own plot baseplate not found!")
        return
    end

    local re = Workspace:FindFirstChild("RenderedEggs")
    if not re or #re:GetChildren() == 0 then
        warn("[TEST PICKUP] No eggs found in workspace.RenderedEggs!")
        return
    end

    -- 1. Find closest world egg
    local closestEgg, closestPart = nil, nil
    local closestDist = math.huge

    for _, egg in ipairs(re:GetChildren()) do
        local part = egg:FindFirstChild("Handle") or egg:FindFirstChild("EggBase") or egg:FindFirstChildWhichIsA("BasePart")
        if part then
            local dist = (part.Position - root.Position).Magnitude
            if dist < closestDist then
                closestDist = dist
                closestEgg = egg
                closestPart = part
            end
        end
    end

    if not closestEgg or not closestPart then
        warn("[TEST PICKUP] No valid target egg part located!")
        return
    end

    local eggName = closestEgg.Name
    printLog(string.format("Target: %s (Distance: %.1f studs)", eggName, closestDist))

    -- 2. Move near egg
    printLog("Moving to target egg...")
    hum.Sit = false
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    root.CFrame = CFrame.new(closestPart.Position + Vector3.new(0, 3, 0))
    task.wait(0.2)

    -- 3. Fire ProximityPrompt
    local prompt = closestEgg:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not prompt then
        warn("[TEST PICKUP] No ProximityPrompt found in egg model!")
        return
    end
    task.wait(0.5)
    printLog("Firing ProximityPrompt...")
    prompt.HoldDuration = 0
    pcall(fireproximityprompt, prompt)

    -- 4. Check if egg appeared in basket (DisplayEgg)
    local basket = findBasket(char)
    local gotInBasket = false
    local deadline = os.clock() + 3

    while os.clock() < deadline do
        if basket and basket:FindFirstChild("DisplayEgg") then
            gotInBasket = true
            break
        end
        task.wait(0.1)
    end

    if gotInBasket then
        printLog("Success: Egg is securely in your basket (DisplayEgg)!")
    else
        printLog("Note: DisplayEgg not detected in basket model, proceeding with arrival claim...")
    end

    -- 5. Return to ranch Baseplate
    printLog("Returning to ranch Baseplate...")
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    root.CFrame = CFrame.new(ownBaseplate.Position + Vector3.new(0, 5, 0))
    task.wait(0.25)

    -- 6. Claim egg from basket into inventory
    printLog("Firing EggArrivalClaim to claim egg from basket into inventory...")
    local remotes = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Game")
    local claimRemote = remotes and remotes:FindFirstChild("EggArrivalClaim")
    if claimRemote then
        claimRemote:FireServer()
    else
        warn("[TEST PICKUP] EggArrivalClaim remote not found!")
    end

    -- 7. Wait for egg Tool to appear in Backpack/Character
    local eggTool = nil
    deadline = os.clock() + 3
    while os.clock() < deadline do
        local bp = LocalPlayer:FindFirstChild("Backpack")
        local c = LocalPlayer.Character
        if bp then
            eggTool = bp:FindFirstChild(eggName)
            if eggTool then break end
        end
        if c then
            eggTool = c:FindFirstChild(eggName)
            if eggTool then break end
        end
        task.wait(0.1)
    end

    if not eggTool then
        warn("[TEST PICKUP] Egg tool was not found in inventory after claim.")
        return
    end

    printLog("Egg tool claimed into inventory:", eggTool.Name)

    -- 8. Equip Tool & Plant on Ranch
    local currentHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if currentHum and eggTool.Parent ~= LocalPlayer.Character then
        printLog("Equipping egg tool...")
        currentHum:EquipTool(eggTool)
        task.wait(0.2)
    end

    local eggsFolder = ownPlot:FindFirstChild("Eggs")
    local countBefore = eggsFolder and #eggsFolder:GetChildren() or 0

    local eggPlacedRemote = remotes and remotes:FindFirstChild("EggPlaced")
    if eggPlacedRemote then
        printLog("Planting egg on ranch...")
        eggPlacedRemote:FireServer({ PlantPosition = ownBaseplate.Position + Vector3.new(0, 2, 0) })
        task.wait(0.5)

        local countAfter = eggsFolder and #eggsFolder:GetChildren() or 0
        if countAfter > countBefore then
            printLog(string.format("SUCCESS! Ranch egg count increased from %d to %d!", countBefore, countAfter))
        else
            printLog("EggPlaced sent! Verify ranch nest.")
        end
    end
end

testPickupAndPlant()
