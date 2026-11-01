-- yslemEgg | Instant TP
-- Pick a pet (icon + value), press Steal.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local localPlayer = Players.LocalPlayer

local CFG = {
	SpeedCap = 1.15,
	HopRatio = 1.515,
	HopMin = 40,
	HopGap = 0.06,
	HopGapMin = 0.06,
	HopGapMax = 0.2,
	BaseGapMin = 0.06,
	BaseGapMax = 0.2,
	BaseSettle = 0.08,
	HopRetries = 6,
	HopLift = 42,
	DimStep = 40,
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

local RELAY_SAFE = Vector3.new(542.93, 71.5, -405.58)
local PRE_GRAB_DELAY = 1.5
local RUN_RATIO = 1.05
local FIRST_HIT_WAIT = 1.4
local DODGE_LANE_Z = -382
local DODGE_Y = 152
local DODGE_DROP_POINT = Vector3.new(659.17, 70.83, -419.78)
local DODGE_BURST_STUDS = 855
local DODGE_BURST_SPEED = 5500
local DODGE_CRUISE_SPEED = 2200
local DODGE_DESCENT_STUDS = 120
local DODGE_DROP_WAIT = 0.2
local DODGE_MIN_DROP = 2.5
local DODGE_REGRAB_WAIT = 1.04
local DODGE_BASE = Vector3.new(540.4, 70.8, -383.3)
local DODGE_TRIP = Vector3.new(5846.0, 17010.1, 15699.4)
local DODGE_TRIP_HOLD = 0.15
local DODGE_R1_WAIT = 1.2
local DODGE_R2_WAIT = 1.6
local DODGE_PICK_DELAY = 0.35
local MAX_ATTEMPTS = 3

local function safeRequire(getter)
	local ok, result = pcall(function()
		return require(getter())
	end)
	return ok and result or nil
end

local networkingFolder = ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networking")
local EggState = safeRequire(function() return ReplicatedStorage.Client.EggState end)
local Assets = safeRequire(function() return ReplicatedStorage.Data.Assets end)
local Mutations = safeRequire(function() return ReplicatedStorage.Shared.Modules.Mutations end)
local AreaEggSlotIdentity = safeRequire(function() return ReplicatedStorage.Shared.Identity.AreaEggSlotIdentity end)
local TreadmillUtil = safeRequire(function() return ReplicatedStorage.Shared.Util.TreadmillUtil end)

local function remote(name)
	return networkingFolder:FindFirstChild(name)
end

local function root()
	local character = localPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local shield = { Original = nil, Clone = nil, Links = {}, Connection = nil, Added = nil }

local function shieldControls(humanoid)
	pcall(function()
		local scripts = localPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local controls = require(module):GetControls()
			if type(controls) == "table" then
				controls.humanoid = humanoid
			end
		end
	end)
end

local function shieldAnimate(character)
	local animate = character and character:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		task.spawn(function()
			animate.Enabled = false
			task.wait()
			animate.Enabled = true
		end)
	end
end

local function shieldUnlink()
	for _, link in ipairs(shield.Links) do
		pcall(function()
			link:Disconnect()
		end)
	end
	table.clear(shield.Links)
end

local groundedStates = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
}

local function grounded(humanoid)
	if not humanoid or humanoid.Health <= 0 or humanoid.FloorMaterial == Enum.Material.Air then
		return false
	end
	return groundedStates[humanoid:GetState()] == true
end

local function shieldSwap()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if shield.Clone and shield.Clone.Parent == character then
		return
	end
	if not grounded(humanoid) then
		return
	end

	local clone = humanoid:Clone()
	humanoid.Parent = nil
	clone.Parent = character
	workspace.CurrentCamera.CameraSubject = clone
	shieldControls(clone)
	shieldAnimate(character)
	shield.Original = humanoid
	shield.Clone = clone

	table.insert(shield.Links, humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if clone.Parent ~= nil then
			clone.WalkSpeed = humanoid.WalkSpeed
		end
	end))

	local animator = humanoid:FindFirstChildOfClass("Animator")
	local animator2 = clone:FindFirstChildOfClass("Animator")
	if animator and animator2 then
		table.insert(shield.Links, animator.AnimationPlayed:Connect(function(played)
			local animation = played.Animation
			if not animation or clone.Parent == nil then
				return
			end
			local ok, track = pcall(function()
				return animator2:LoadAnimation(animation)
			end)
			if not ok or not track then
				return
			end
			pcall(function()
				track.Priority = played.Priority
				track.Looped = played.Looped
				track:Play(0.05, math.max(played.WeightTarget, 0.01), played.Speed)
			end)
			local stopped
			stopped = played.Stopped:Connect(function()
				stopped:Disconnect()
				pcall(function()
					track:Stop(0.1)
				end)
			end)
		end))
	end

	table.insert(shield.Links, clone.Died:Connect(function()
		shieldUnlink()
		shield.Original, shield.Clone = nil, nil
		local current = localPlayer.Character
		if current and humanoid.Parent == nil then
			humanoid.Parent = current
			workspace.CurrentCamera.CameraSubject = humanoid
			shieldControls(humanoid)
		end
		pcall(function()
			clone:Destroy()
		end)
		humanoid.Health = 0
	end))
end

local function shieldUndo()
	shieldUnlink()
	local character = localPlayer.Character
	local original, clone = shield.Original, shield.Clone
	shield.Original, shield.Clone = nil, nil
	if original and clone and character and original.Parent == nil and clone.Parent == character then
		original.Parent = character
		workspace.CurrentCamera.CameraSubject = original
		shieldControls(original)
		pcall(function()
			clone:Destroy()
		end)
		shieldAnimate(character)
	end
end

local function shieldStart()
	shieldSwap()
	local n = 0
	shield.Connection = RunService.Heartbeat:Connect(function(dt)
		n += dt
		local character = localPlayer.Character
		local missing = not (shield.Clone and character and shield.Clone.Parent == character)
		if (missing and 0.25 or 3) <= n then
			n = 0
			shieldSwap()
		end
	end)
	shield.Added = localPlayer.CharacterAdded:Connect(function(character)
		shieldUnlink()
		shield.Original, shield.Clone = nil, nil
		task.spawn(function()
			character:WaitForChild("Humanoid", 10)
			task.wait(1)
			if shield.Connection and localPlayer.Character == character then
				shieldSwap()
			end
		end)
	end)
end

local function shieldStop()
	if shield.Connection then
		shield.Connection:Disconnect()
		shield.Connection = nil
	end
	if shield.Added then
		shield.Added:Disconnect()
		shield.Added = nil
	end
	shieldUndo()
end

local alive = true
local state = { Carrying = false, Uid = nil, Delivered = 0, Busy = false, Cancel = false, Mult = 1, PulledAt = 0, HeldSeen = 0, GuessedDrop = false, RelocPos = nil, WakeReq = 0, CarryAt = nil, Ragdoll = false }
local semi = { Dodge = true, DodgeGo = true, TakeFirstHit = true, WakeWait = 2.8, Frozen = false, Home = nil, Kind = nil, AtDrop = false, SlowRun = false, Fails = 0, ResetDone = false, Rotate = nil, ExitPath = nil, Log = {} }

local function progress(frac, text)
	local f = state.Progress
	if f then
		f(frac, text)
	end
end

local function swapped()
	return shield.Clone ~= nil and shield.Original ~= nil
end

local function walkSpeed()
	local ok, result = pcall(function()
		local leaderstats = localPlayer:FindFirstChild("leaderstats")
		leaderstats = leaderstats and leaderstats:FindFirstChild("Speed")
		return leaderstats and TreadmillUtil and TreadmillUtil.SpeedPowerToWalkSpeed(leaderstats.Value) or nil
	end)
	if ok and tonumber(result) and result > 0 then
		return result
	end
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local speed = humanoid and humanoid.WalkSpeed or 16
	if shield.Original and shield.Original.Health > 0 then
		speed = math.max(speed, shield.Original.WalkSpeed)
	end
	return math.max(speed, 16)
end

local function netPing()
	local ping = 0.1
	pcall(function()
		local stats = game:GetService("Stats")
		local item = stats.Network.ServerStatsItem["Data Ping"]
		ping = item:GetValue() / 1000
	end)
	if ping == 0.1 then
		pcall(function()
			ping = localPlayer:GetNetworkPing()
		end)
	end
	return math.clamp(tonumber(ping) or 0.1, 0.02, 1.5)
end

local function applyLag()
	local lag = netPing()
	CFG.HopGapMin = CFG.BaseGapMin + lag * 0.5
	CFG.HopGapMax = math.max(CFG.BaseGapMax, CFG.HopGapMin + 0.14)
	CFG.LandSettle = CFG.BaseSettle + lag * 0.6
	CFG.HopGap = math.max(CFG.HopGap, CFG.HopGapMin)
	return lag
end

local function slog(msg)
	local r = root()
	local entry = string.format("%.1f %s | y=%s", os.clock() % 1000, msg, r and string.format("%.0f", r.Position.Y) or "nil")
	local list = semi.Log
	list[#list + 1] = entry
	if #list > 300 then
		table.remove(list, 1)
	end
end

pcall(function()
	if typeof(getgenv) == "function" then
		getgenv().YslemSemiReport = function()
			return table.concat(semi.Log, "\n")
		end
	end
end)

if type(EggState) == "table" and type(EggState.CarryChanged) == "table" and type(EggState.CarryChanged.Connect) == "function" then
	EggState.CarryChanged:Connect(function(carryPayload)
		local carrying = type(carryPayload) == "table" and carryPayload.IsCarrying == true
		if carrying and carryPayload.GuardDisabled == true then
			carrying = false
		end
		state.GuessedDrop = false
		if carrying then
			state.HeldSeen = os.clock()
			if not state.Carrying then
				state.CarryAt = os.clock()
				state.CarryLogged = false
			end
			state.WakeReq = carryPayload.RunBackWakeDelayRequired
		else
			state.CarryAt = nil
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
	remote("RE/EggWorld/FieldEggRedeemVerdict").OnClientEvent:Connect(function()
		state.Delivered = os.clock()
	end)
end)

pcall(function()
	remote("RE/Alerts/Raise").OnClientEvent:Connect(function(arg)
		if type(arg) == "table" and type(arg.Text) == "string" and string.find(string.lower(arg.Text), "delivery failed", 1, true) then
			state.DeliveryFailedAt = os.clock()
		end
	end)
end)

pcall(function()
	remote("RE/RigSync/Refresh").OnClientEvent:Connect(function(rigRefreshAction)
		if type(rigRefreshAction) == "string" then
			local ok, decoded = pcall(function()
				return game:GetService("HttpService"):JSONDecode(rigRefreshAction)
			end)
			rigRefreshAction = ok and decoded or nil
		end
		if type(rigRefreshAction) ~= "table" then
			return
		end
		if rigRefreshAction.Action == "Relocate" then
			state.PulledAt = os.clock()
			local a = rigRefreshAction.Arguments
			if type(a) == "table" and tonumber(a[1]) and tonumber(a[2]) and tonumber(a[3]) then
				state.RelocPos = Vector3.new(tonumber(a[1]), tonumber(a[2]), tonumber(a[3]))
			else
				state.RelocPos = nil
			end
		elseif rigRefreshAction.Action == "BeginRagdoll" then
			state.Ragdoll = true
			state.RagdollAt = os.clock()
			state.RagdollArgs = type(rigRefreshAction.Arguments) == "table" and rigRefreshAction.Arguments or nil
			local r = root()
			if r then
				pcall(function()
					r.AssemblyLinearVelocity = Vector3.zero
				end)
			end
			pcall(function()
				local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.PlatformStand = false
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end)
		elseif rigRefreshAction.Action == "EndRagdoll" then
			state.Ragdoll = false
			state.RagdollEnd = os.clock()
		end
	end)
end)

local function takeEgg(uid)
	if type(uid) == "string" then
		if type(EggState) == "table" and type(EggState.CarryFieldEgg) == "function" then
			pcall(EggState.CarryFieldEgg, uid)
		end
		local rf = remote("RF/EggWorld/AskFieldEggCarry")
		if rf and typeof(rf) == "Instance" and rf:IsA("RemoteFunction") then
			pcall(rf.InvokeServer, rf, { Uid = uid })
		end
	end
end

local function dropEgg()
	if type(EggState) == "table" and type(EggState.DropFieldEgg) == "function" then
		pcall(EggState.DropFieldEgg, "PlayerRequest")
	end
	local rf = remote("RF/EggWorld/AskFieldEggDrop")
	if rf and typeof(rf) == "Instance" and rf:IsA("RemoteFunction") then
		pcall(rf.InvokeServer, rf, { Reason = "PlayerRequest" })
	end
end

local function promptNear(position, radius)
	local best, bestDistance = nil, radius
	for _, child in ipairs(workspace:GetChildren()) do
		if child.Name == "SmartPromptPart" and child:IsA("BasePart") then
			local prompt = child:FindFirstChild("CarryAreaEgg") or child:FindFirstChildWhichIsA("ProximityPrompt")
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
	if not character then
		return false
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Model") and child.Name == uid then
			return true
		end
	end
	return false
end

local function snapshot()
	if type(EggState) == "table" and type(EggState.ReadFieldEggs) == "function" then
		local ok, result = pcall(EggState.ReadFieldEggs)
		if ok and type(result) == "table" and type(result.Records) == "table" then
			return result.Records
		end
	end
	return {}
end

local function eggPart(uid)
	local node = workspace:FindFirstChild(uid)
	local slots = workspace:FindFirstChild("AreaEggSlotsClient")
	node = node or (slots and slots:FindFirstChild(uid))
	if not node then
		return nil
	end
	if node:IsA("BasePart") then
		return node
	end
	return node:FindFirstChild("Hitbox", true) or node:FindFirstChildWhichIsA("BasePart", true)
end

local function eggPos(uid)
	if type(AreaEggSlotIdentity) == "table" and type(AreaEggSlotIdentity.FromUid) == "function" then
		local ok, area, index = pcall(AreaEggSlotIdentity.FromUid, uid)
		if ok and area and index then
			local areas = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
			areas = areas and areas:FindFirstChild("Areas")
			local targetArea = areas and areas:FindFirstChild(area)
			local eggSlots = targetArea and targetArea:FindFirstChild("EggSlots")
			local slot = eggSlots and eggSlots:FindFirstChild(index)
			if slot and slot:IsA("BasePart") then
				return slot.Position, slot
			end
		end
	end
	return nil, nil
end

local function eggPosition(uid)
	local eggPartInst = eggPart(uid)
	if eggPartInst then
		return eggPartInst.Position
	end
	local fromArea, _ = eggPos(uid)
	if fromArea then
		return fromArea
	end
	return nil
end

local function describe(record)
	local directory = type(Assets) == "table" and Assets.Directory or nil
	local entry = type(directory) == "table" and directory[tostring(record.AssetCategory)] or nil
	local info = { Uid = record.Uid, Category = tostring(record.AssetCategory), Name = tostring(record.AssetCategory), Icon = "", Rarity = 0, Value = 0 }

	if type(entry) == "table" then
		info.Name = tostring(entry.DisplayName or record.AssetCategory)
		local icon = entry.Icon
		if icon ~= nil and tostring(icon) ~= "" then
			icon = tostring(icon)
			info.Icon = tonumber(icon) and ("rbxassetid://" .. icon) or icon
		end
		if type(entry.Rarity) == "table" then
			info.Rarity = tonumber(entry.Rarity.RarityNumber or entry.Rarity.Rank) or 0
		end

		local scale = tonumber(record.AssetScale) or 1
		local factor = scale > 5 and (scale / 5) ^ 1.2 * 19.637875755794113 or scale ^ 1.85
		local mutation = 1
		if type(Mutations) == "table" and type(Mutations.EarningsFor) == "function" then
			local okM, resM = pcall(Mutations.EarningsFor, type(record.Mutations) == "table" and record.Mutations or {})
			if okM and type(resM) == "number" then
				mutation = resM
			end
		end
		info.Value = (tonumber(entry.EarningRate) or 0) * factor * mutation
	end

	return info
end

local function money(value)
	local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in ipairs(units) do
		if value >= u[1] then
			return string.format("$%.2f%s/s", value / u[1], u[2])
		end
	end
	return string.format("$%d/s", math.floor(value + 0.5))
end

local status = function(text) end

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

local userFps = 60
pcall(function()
	if typeof(getfpscap) == "function" then
		local cap = getfpscap()
		if cap and (cap == 0 or cap >= 60) then
			userFps = cap
		end
	end
end)

local function restoreFps()
	if typeof(setfpscap) == "function" then
		pcall(setfpscap, math.clamp(math.floor(userFps), 0, 1000))
	end
end

local function dipInterval()
	local ping = 0
	local ok, value = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok then
		ping = tonumber(value) or 0
	end
	if ping <= 200 then
		return 0.2
	end
	return math.clamp(ping / 1000, 0.2, 1)
end

local fpsGen = 0
local function fpsOn()
	if typeof(setfpscap) ~= "function" then
		return
	end
	fpsGen += 1
	local mine = fpsGen
	task.spawn(function()
		local high = true
		local step = dipInterval()
		local started = os.clock()
		while fpsGen == mine and os.clock() - started < 60 do
			pcall(setfpscap, high and 50 or 40)
			high = not high
			task.wait(step)
		end
		if fpsGen == mine then
			restoreFps()
		end
	end)
end

local function fpsOff()
	fpsGen += 1
	restoreFps()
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
			if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("AnimationController") or d:IsA("Sound") then
				pcall(function()
					d:Destroy()
				end)
			elseif d:IsA("Humanoid") then
				pcall(function()
					d.PlatformStand = true
					d.AutoRotate = false
					d.WalkSpeed = 0
					d.JumpPower = 0
					d.JumpHeight = 0
					d.BreakJointsOnDeath = false
					d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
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

local function randomName()
	return string.format("%08x", math.random(0, 2147483647))
end

local clone = { At = nil }
local function plantclone(pos)
	pcall(postClone)
	local copy = stealClone
	local r = root()
	if copy and r then
		pcall(function()
			copy.Name = randomName()
			copy:PivotTo(CFrame.new(pos) * r.CFrame.Rotation)
		end)
	end
	clone.At = pos
	slog(string.format("clone planted at %.1f %.1f %.1f", pos.X, pos.Y, pos.Z))
end

local viewState = nil

local function cloneModel(model, parent)
	local map = {}
	for _, d in ipairs(model:GetDescendants()) do
		map[d] = d.Archivable
		pcall(function()
			d.Archivable = true
		end)
	end
	local was = model.Archivable
	model.Archivable = true
	local ok, result = pcall(function()
		return model:Clone()
	end)
	model.Archivable = was
	for inst, value in pairs(map) do
		pcall(function()
			inst.Archivable = value
		end)
	end
	if not ok or not result then
		return nil
	end
	result.Name = randomName()
	for _, d in ipairs(result:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("AnimationController") or d:IsA("Sound") then
			pcall(function()
				d:Destroy()
			end)
		elseif d:IsA("Humanoid") then
			pcall(function()
				d.PlatformStand = true
				d.AutoRotate = false
				d.WalkSpeed = 0
				d.JumpPower = 0
				d.JumpHeight = 0
				d.BreakJointsOnDeath = false
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			end)
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	result.Parent = parent or workspace
	return result
end

local promptSaved = nil
local function hidePrompts(hide)
	if hide and not promptSaved then
		promptSaved = {}
		pcall(function()
			for _, d in ipairs(workspace:GetDescendants()) do
				if d:IsA("ProximityPrompt") and d.Enabled then
					promptSaved[d] = true
					d.Enabled = false
				end
			end
		end)
		local added
		added = workspace.DescendantAdded:Connect(function(d)
			if promptSaved and d:IsA("ProximityPrompt") and d.Enabled then
				promptSaved[d] = true
				d.Enabled = false
			end
		end)
		promptSaved._conn = added
	elseif not hide and promptSaved then
		if promptSaved._conn then
			pcall(function()
				promptSaved._conn:Disconnect()
			end)
		end
		for p in pairs(promptSaved) do
			if p ~= "_conn" and typeof(p) == "Instance" and p.Parent ~= nil then
				pcall(function()
					p.Enabled = true
				end)
			end
		end
		promptSaved = nil
	end
end

local sinkName = nil
local touchSaved = nil
local function sinkInput(on)
	local ContextActionService = game:GetService("ContextActionService")
	if on and not sinkName then
		sinkName = "SemiSink_" .. randomName()
		ContextActionService:BindActionAtPriority(sinkName, function()
			return Enum.ContextActionResult.Sink
		end, false, 3000,
			Enum.PlayerActions.CharacterForward,
			Enum.PlayerActions.CharacterBackward,
			Enum.PlayerActions.CharacterLeft,
			Enum.PlayerActions.CharacterRight,
			Enum.PlayerActions.CharacterJump
		)
		pcall(function()
			local guiService = game:GetService("GuiService")
			touchSaved = guiService.TouchControlsEnabled
			guiService.TouchControlsEnabled = false
		end)
	elseif not on and sinkName then
		ContextActionService:UnbindAction(sinkName)
		sinkName = nil
		pcall(function()
			if touchSaved ~= nil then
				game:GetService("GuiService").TouchControlsEnabled = touchSaved
			end
		end)
		touchSaved = nil
	end
end

local function viewControls(on)
	local scripts = localPlayer:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module then
		local ok, loaded = pcall(require, module)
		if ok and type(loaded) == "table" and type(loaded.GetControls) == "function" then
			local controls = loaded:GetControls()
			if type(controls) == "table" then
				if on and type(controls.Enable) == "function" then
					pcall(controls.Enable, controls)
				elseif not on and type(controls.Disable) == "function" then
					pcall(controls.Disable, controls)
				end
			end
		end
	end
end

local function releaseView()
	local view = viewState
	viewState = nil
	if not view then
		return
	end
	if view.Link then
		pcall(function()
			view.Link:Disconnect()
		end)
	end
	if view.TouchLink then
		pcall(function()
			view.TouchLink:Disconnect()
		end)
	end
	if view.Copy then
		pcall(function()
			view.Copy:Destroy()
		end)
	end
	local camera = workspace.CurrentCamera
	if camera then
		pcall(function()
			camera.CameraType = view.OldCamType or Enum.CameraType.Custom
			camera.CameraSubject = view.OldSubject
		end)
	end
	hidePrompts(false)
	sinkInput(false)
	viewControls(true)
	pcall(function()
		local scripts = localPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local camMod = require(module):GetCameras()
			if camMod and type(camMod.activeCameraController) == "table" then
				local controller = camMod.activeCameraController
				if type(controller.Reset) == "function" then
					controller:Reset()
				end
			end
		end
	end)
	slog("frozen view off")
end

local function freezeView(character, offset, cameraCFrame, forced)
	if viewState then
		return true
	end
	local camera = workspace.CurrentCamera
	if not camera or not character then
		return false
	end
	local copy = cloneModel(character)
	if not copy then
		return false
	end
	local view = { Character = character, Copy = copy, OldCamType = camera.CameraType, OldSubject = camera.CameraSubject, Offset = offset or Vector3.zero, FixedCamCF = cameraCFrame or camera.CFrame }
	viewState = view
	view.Forced = forced == true
	view.Follow = (typeof(getgenv) == "function" and getgenv().YslemCamFollow ~= false) or true
	if not view.Forced then
		task.delay(120, function()
			if viewState == view then
				releaseView()
			end
		end)
	end

	pcall(function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view.FixedCamCF
		camera.CameraSubject = copy:FindFirstChild("Humanoid") or copy:FindFirstChild("HumanoidRootPart") or copy:FindFirstChild("Head")
	end)
	sinkInput(true)
	viewControls(false)
	hidePrompts(true)

	local r = character:FindFirstChild("HumanoidRootPart")
	local cr = copy:FindFirstChild("HumanoidRootPart")
	if r and cr then
		cr.CFrame = r.CFrame
	end

	local function scanExtras(rootPart)
		local list = {}
		for _, name in ipairs({ "BodyVelocity", "BodyPosition", "BodyGyro", "LinearVelocity", "VectorForce", "AlignPosition", "AlignOrientation" }) do
			local obj = rootPart:FindFirstChild(name)
			if obj then
				list[#list + 1] = obj
			end
		end
		return list
	end

	local function tick()
		if not viewState or viewState ~= view then
			return
		end
		local current = localPlayer.Character
		if not current then
			return
		end
		local curR = current:FindFirstChild("HumanoidRootPart")
		if curR then
			for _, obj in ipairs(scanExtras(curR)) do
				pcall(function()
					obj.Enabled = false
				end)
			end
		end
		local cam = workspace.CurrentCamera
		if cam then
			pcall(function()
				cam.CameraType = Enum.CameraType.Scriptable
				if view.Follow and curR then
					local targetPos = curR.Position
					local eye = view.FixedCamCF.Position
					cam.CFrame = CFrame.lookAt(eye, targetPos)
				else
					cam.CFrame = view.FixedCamCF
				end
			end)
		end
	end

	view.Link = RunService.RenderStepped:Connect(tick)
	pcall(function()
		local UserInputService2 = game:GetService("UserInputService")
		view.TouchLink = UserInputService2.TouchStarted:Connect(function()
			pcall(function()
				game:GetService("GuiService").TouchControlsEnabled = false
			end)
		end)
	end)
	slog("frozen view on")
	return true
end

local function releaseBackHome(home)
	local r = root()
	local homeFlat = Vector3.new(home.X, 0, home.Z)
	local lineX = lineInfo()
	local function placeAt(p)
		if r then
			pcall(function()
				r.CFrame = CFrame.new(p) * r.CFrame.Rotation
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
	if r and r.Position.X > lineX + 10 then
		local startPos = r.Position
		local targetPos = Vector3.new(home.X, math.max(r.Position.Y, home.Y + 3), home.Z)
		local speed = math.max(walkSpeed() * (CFG.SpeedCap or 1.15) * 1.5, 40)
		local dist = (Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)).Magnitude
		local moved = 0
		local lastT = os.clock()
		while moved < dist and not state.Cancel do
			local now = os.clock()
			local dt = math.min(now - lastT, 0.1)
			lastT = now
			moved = math.min(moved + speed * dt, dist)
			local frac = dist > 0 and (moved / dist) or 1
			placeAt(startPos:Lerp(targetPos, frac))
			RunService.Heartbeat:Wait()
		end
	end
	if r then
		placeAt(Vector3.new(home.X, home.Y + 3, home.Z))
		task.wait(0.1)
	end
	releaseView()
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

local function boundsOf(instance)
	if instance:IsA("Model") then
		return instance:GetBoundingBox()
	elseif instance:IsA("BasePart") then
		return instance.CFrame, instance.Size
	end
end

local dangerCache, dangerAt = {}, 0
local function dangers()
	if os.clock() - dangerAt < 5 then
		return dangerCache
	end
	dangerAt = os.clock()
	local list = {}
	local function add(inst)
		local ok, cf, size = pcall(boundsOf, inst)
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
	local list = dangers()
	for i = 1, #list do
		local d = list[i]
		local x0, x1, z0, z1 = d.MinX - 12, d.MaxX + 12, d.MinZ - 12, d.MaxZ + 12
		local inside = from.X >= x0 and from.X <= x1 and from.Z >= z0 and from.Z <= z1
		if not inside then
			local t0, t1, hit = 0, 1, true
			local pos, delta = from.X, to.X - from.X
			if math.abs(delta) < 1e-6 then
				if pos < x0 or pos > x1 then
					hit = false
				end
			else
				local ta, tb = (x0 - pos) / delta, (x1 - pos) / delta
				if ta > tb then
					ta, tb = tb, ta
				end
				t0, t1 = math.max(t0, ta), math.min(t1, tb)
				if t0 > t1 then
					hit = false
				end
			end
			if hit then
				pos, delta = from.Z, to.Z - from.Z
				if math.abs(delta) < 1e-6 then
					if pos < z0 or pos > z1 then
						hit = false
					end
				else
					local ta, tb = (z0 - pos) / delta, (z1 - pos) / delta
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

local function holdStill()
	local function zero()
		local r = root()
		if r then
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
	zero()
	local link
	pcall(function()
		if RunService.Stepped then
			link = RunService.Stepped:Connect(zero)
		end
	end)
	return function()
		if link then
			pcall(function()
				link:Disconnect()
			end)
		end
	end
end

local function ragdollWait()
	local seen = state.RagdollAt
	if not (state.Ragdoll and seen and os.clock() - seen < 12) then
		return false
	end
	state.Hits = (state.Hits or 0) + 1
	status("Knocked down, staying still")
	local kb = state.RagdollArgs
	slog(string.format("hit by the guard (%d this trip): staying still until the ragdoll ends, knock-back %s", state.Hits, kb and string.format("%.0f,%.0f,%.0f", tonumber(kb[2]) or 0, tonumber(kb[3]) or 0, tonumber(kb[4]) or 0) or "?"))
	local release = holdStill()
	local stop = os.clock() + 8
	while state.Ragdoll and os.clock() < stop and not state.Cancel do
		RunService.Heartbeat:Wait()
		local r = root()
		if r then
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.zero
				r.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
	release()
	state.Ragdoll = false
	local calm = 0
	while calm < 0.15 and not state.Cancel do
		calm += RunService.Heartbeat:Wait()
	end
	return true
end

local function grab(uid, timeout)
	local cache = { At = 0 }
	local started, lastPrompt = os.clock(), 0
	while os.clock() - started < (timeout or 3) and not state.Cancel do
		if state.Carrying and state.Uid == uid then
			return true
		end
		if heldByMe(uid) then
			state.Carrying, state.Uid = true, uid
			return true
		end
		local r = root()
		local egg = eggNow(uid, cache)
		if not r or not egg then
			return false
		end
		local flat = Vector3.new(r.Position.X - egg.X, 0, r.Position.Z - egg.Z)
		if flat.Magnitude > 14 then
			return false
		end
		if os.clock() - lastPrompt >= CFG.GrabInterval then
			lastPrompt = os.clock()
			local prompt = promptNear(egg, 14)
			if prompt then
				pcall(function()
					prompt.HoldDuration = 0
				end)
				pcall(fireproximityprompt, prompt)
			end
			task.spawn(takeEgg, uid)
		end
		RunService.Heartbeat:Wait()
	end
	return state.Carrying and state.Uid == uid
end

local function eggTooFar(uid, known)
	local r = root()
	if not r then
		return false
	end
	local pos = eggNow(uid, { At = 0, Pos = known })
	if not pos then
		return false
	end
	return Vector3.new(pos.X - r.Position.X, 0, pos.Z - r.Position.Z).Magnitude > 250
end

local function regrab(uid)
	if state.Carrying then
		return true
	end
	local r = root()
	local egg = eggNow(uid, { At = 0 })
	local gap = r and egg and Vector3.new(r.Position.X - egg.X, 0, r.Position.Z - egg.Z).Magnitude or 0
	if gap > 1500 then
		slog(string.format("the egg is %.0f studs away: no teleport that long to take it back", gap))
		status("The egg is too far to take back")
		return false
	end
	if r and egg and gap > CFG.RegrabFar then
		status("The egg fell far behind, taking it back")
		local startPos = r.Position
		local targetPos = egg + Vector3.new(0, 3, 0)
		local speed = math.max(walkSpeed() * (CFG.SpeedCap or 1.15) * (state.Mult or 1), 24)
		local dist = (Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)).Magnitude
		local moved = 0
		local lastT = os.clock()
		while moved < dist and not state.Cancel do
			local now = os.clock()
			local dt = math.min(now - lastT, 0.1)
			lastT = now
			moved = math.min(moved + speed * dt, dist)
			local frac = dist > 0 and (moved / dist) or 1
			place(startPos:Lerp(targetPos, frac))
			RunService.Heartbeat:Wait()
		end
		place(targetPos)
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
		params.RespectCanCollide = true
		local hit = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
		if hit and hit.Material ~= Enum.Material.Water and math.abs(hit.Position.Y - fallback) < 40 then
			y = hit.Position.Y + 3.5
		end
	end)
	return y
end

local function carrySpeed(distance)
	local ws = walkSpeed()
	if semi.SlowRun then
		return math.max(ws * 0.8 * state.Mult, 8)
	end
	local base = ws * math.min(CFG.CarryRatio, CFG.SpeedCap) * state.Mult
	local fast = base * 1.5
	local excess = 5.5 * base
	local limit = fast
	if distance and distance > excess then
		limit = math.min(fast, base * distance / (distance - excess))
	end
	return math.min(math.max(math.min(base * CFG.EasyRatio, limit), base), math.max(ws * CFG.SpeedCap, base))
end

local function tpHome(lineX, laneZ, started)
	local home = homePoint()
	local steps = { Vector3.new(lineX - 7, home.Y, laneZ), home }
	status("Safe zone: teleporting")
	for _, target in ipairs(steps) do
		local tries = 0
		while state.Carrying and state.Delivered < started and not state.Cancel and tries < 3 do
			tries += 1
			local pulledBefore = state.PulledAt
			local held = 0
			while held < math.max(CFG.HopGap, 0.1) do
				place(target)
				held += RunService.Heartbeat:Wait()
			end
			local check = root()
			local pulled = state.PulledAt > pulledBefore or (check ~= nil and Vector3.new(check.Position.X - target.X, 0, check.Position.Z - target.Z).Magnitude > 10)
			if not pulled then
				break
			end
		end
	end
	local waited = 0
	while state.Carrying and state.Delivered < started and not state.Cancel and waited < 1 do
		waited += RunService.Heartbeat:Wait()
	end
	if state.Carrying and state.Delivered < started and not state.Cancel then
		local at = root()
		if at and Vector3.new(at.Position.X - home.X, 0, at.Position.Z - home.Z).Magnitude > 6 then
			place(home)
			RunService.Heartbeat:Wait()
		end
		status("Safe zone: dropping the egg on the base")
		dropEgg()
		local confirm = 0
		while state.Delivered < started and confirm < 1 and not state.Cancel do
			confirm += RunService.Heartbeat:Wait()
		end
	end
	return state.Delivered >= started
end

local function runHome(lineX, laneZ)
	local started = os.clock()
	local home = homePoint()
	local checkpoint = lineX - 7
	local height = semi.SlowRun and 0 or CFG.Height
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

local function treadmillMounted()
	local snap = remote("RF/Treadmill/AskRenderSnapshot")
	if not snap or not snap:IsA("RemoteFunction") then
		return nil
	end
	local ok, ids = pcall(snap.InvokeServer, snap)
	if not ok or type(ids) ~= "table" then
		return nil
	end
	local me = localPlayer.UserId
	for _, id in ipairs(ids) do
		if id == me then
			return true
		end
	end
	return false
end

local function treadmillStand()
	local standAt = nil
	local ok = pcall(function()
		local base = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
		local treadmill = base and base:FindFirstChild("Machines") and base.Machines:FindFirstChild("Treadmill")
		local stand = treadmill and treadmill:FindFirstChild("Stand")
		if stand and stand:IsA("BasePart") then
			standAt = stand.Position + Vector3.new(0, 3, 0)
		end
	end)
	return ok and standAt or nil
end

local function treadmillReset()
	local wear = remote("RF/Treadmill/AskWearStill")
	local doff = remote("RF/Treadmill/AskDoff")
	local stand = treadmillStand()
	if not (wear and doff and stand) or state.Cancel then
		slog("treadmill reset: not available (remote or stand missing)")
		return false
	end
	place(stand)
	local function pause(t)
		local w = 0
		while w < t and not state.Cancel do
			w += RunService.Heartbeat:Wait()
		end
	end
	pause(0.15)
	local mounted = treadmillMounted() == true
	local mountBy = os.clock() + math.max(2.5, 5 * netPing())
	while not state.Cancel and not mounted and os.clock() < mountBy do
		place(stand)
		local ok, res = pcall(wear.InvokeServer, wear)
		if ok and (res == true or tostring(res):find("Already")) then
			mounted = true
			break
		end
		pause(0.08)
		if treadmillMounted() == true then
			mounted = true
			break
		end
	end
	if mounted then
		pause(0.25)
	end
	local released = false
	local releaseBy = os.clock() + math.max(2.0, 4 * netPing())
	while not state.Cancel and os.clock() < releaseBy do
		place(stand)
		local ok, res = pcall(doff.InvokeServer, doff)
		if ok and (res == true or tostring(res):find("Not")) then
			released = true
			break
		end
		pause(0.08)
		if treadmillMounted() == false then
			released = true
			break
		end
	end
	slog(string.format("treadmill reset: worn=%s, taken off=%s", tostring(mounted), tostring(released)))
	return mounted and released
end

local function getOffTreadmill()
	for _ = 1, 3 do
		local r = root()
		if not r or not r.Anchored or state.Cancel then
			return true
		end
		local askDoff = remote("RF/Treadmill/AskDoff")
		if askDoff and askDoff:IsA("RemoteFunction") then
			pcall(askDoff.InvokeServer, askDoff)
		end
		local heldWait, limit = 0, 1.5 + netPing()
		while heldWait < limit and not state.Cancel do
			local rr = root()
			if not rr or not rr.Anchored then
				return true
			end
			heldWait += RunService.Heartbeat:Wait()
		end
	end
	local r = root()
	return not (r and r.Anchored)
end

local groundSkip, groundSkipAt = nil, 0
local function groundAt(pos, from)
	local found = nil
	pcall(function()
		if not groundSkip or os.clock() - groundSkipAt > 1 then
			groundSkip = { stealClone }
			groundSkipAt = os.clock()
			local slots = workspace:FindFirstChild("AreaEggSlotsClient")
			if slots then
				groundSkip[#groundSkip + 1] = slots
			end
			for _, child in ipairs(workspace:GetChildren()) do
				if child:IsA("Model") and #child.Name == 32 and child:FindFirstChild("Hitbox") then
					groundSkip[#groundSkip + 1] = child
				end
			end
		end
		local list = { localPlayer.Character }
		for _, v in ipairs(groundSkip) do
			list[#list + 1] = v
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = list
		params.IgnoreWater = true
		pcall(function()
			params.RespectCanCollide = true
		end)
		local origin = Vector3.new(pos.X, from, pos.Z)
		for _ = 1, 4 do
			local hit = workspace:Raycast(origin, Vector3.new(0, -400, 0), params)
			if not hit then
				break
			end
			if hit.Material ~= Enum.Material.Water and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
				found = hit.Position
				break
			end
			origin = hit.Position - Vector3.new(0, 0.05, 0)
		end
	end)
	return found
end

local function standHeight()
	local h = 3
	pcall(function()
		local character = localPlayer.Character
		local r = root()
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if character and r then
			local box, boxSize = character:GetBoundingBox()
			local value = r.Position.Y - (box.Position.Y - boxSize.Y / 2)
			if value > 1 and value < 12 then
				h = value
			end
			if hum and hum.HipHeight > 0.2 then
				local exact = hum.HipHeight + r.Size.Y / 2
				if exact > 1 and exact < 12 then
					h = exact
				end
			end
		end
	end)
	return h + 0.05
end

local function landFor(at, uid, approachDir, high)
	if not at then
		return nil
	end
	local dir = approachDir
	if not dir then
		local r = root()
		if r then
			local flat = Vector3.new(r.Position.X - at.X, 0, r.Position.Z - at.Z)
			if flat.Magnitude > 1 then
				dir = flat.Unit
			end
		end
	end
	dir = dir or Vector3.new(-1, 0, 0)
	local stand = 2.5
	if uid then
		pcall(function()
			local part = eggPart(uid)
			if part and part.CanCollide then
				stand = math.clamp(math.sqrt(part.Size.X ^ 2 + part.Size.Z ^ 2) / 2 + 2.2, 2.5, 7)
			end
		end)
	end
	local base = Vector3.new(at.X + dir.X * stand, at.Y + 3, at.Z + dir.Z * stand)
	if high then
		local top = groundAt(base, at.Y + 160)
		if top and math.abs(top.Y - at.Y) < 150 then
			return Vector3.new(base.X, top.Y + standHeight(), base.Z)
		end
		return nil
	end
	local hit = groundAt(base, at.Y + 6)
	if hit and math.abs(hit.Y - at.Y) < 12 then
		return Vector3.new(base.X, hit.Y + standHeight(), base.Z)
	end
	hit = groundAt(base, at.Y + 40)
	if hit and math.abs(hit.Y - at.Y) < 40 then
		return Vector3.new(base.X, hit.Y + standHeight(), base.Z)
	end
	return base
end

local function instantTP(uid)
	local started = os.clock()
	applyLag()
	local lineX, lineY = lineInfo()
	local r = root()
	if not r then
		return false
	end
	local viewFrozen = viewState ~= nil
	local extSemiFrozen = false
	local semiFrozen = viewFrozen or extSemiFrozen
	local landing = DODGE_DROP_POINT
	local laneZ = landing.Z
	local hopZ = math.clamp(r.Position.Z, -425, -300)
	local semiKind = viewFrozen and semi.Kind or nil
	local semiPlain = viewFrozen and semi.Plain or false
	local semiSlowRun = viewFrozen and semi.SlowRun or false
	local semiAtDrop = viewFrozen and semi.AtDrop or false
	local semiOnly = semiFrozen and semiKind ~= "decoy" and not semiPlain
	local semiEnd = (semiFrozen and not semiPlain) or semiSlowRun == true

	local hopStep = math.max(walkSpeed() * CFG.HopRatio * (semiOnly and 0.85 or 1), CFG.HopMin)
	local hopY = r.Position.Y + CFG.HopLift
	local x = r.Position.X
	local retries = 0
	local shrinks = 0
	local releaseCamera = semiFrozen and function() end or frozenCamera()
	state.ReleaseCamera = releaseCamera
	if not semiFrozen then
		pcall(postClone)
	end
	if not semi.Dodge then
		fpsOn()
	end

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
		local gy = groundY(Vector3.new(nextX, 70, hopZ), 70)
		local thisHopY = math.max(gy + CFG.HopLift, hopY)
		local held = 0
		while held < CFG.HopGap do
			place(Vector3.new(nextX, thisHopY, hopZ))
			held += RunService.Heartbeat:Wait()
		end

		local check = root()
		local pulled = state.PulledAt > pulledBefore or (check ~= nil and (check.Position.X - nextX > 10 or check.AssemblyLinearVelocity.Magnitude > 150))
		if pulled and state.Carrying and not state.Cancel then
			retries += 1
			CFG.HopGap = math.min(CFG.HopGapMax, CFG.HopGap + 0.02)
			if retries > CFG.HopRetries then
				shrinks += 1
				retries = 0
				if shrinks > 4 then
					break
				end
				hopStep = math.max(hopStep * 0.7, CFG.HopMin * 0.5)
				CFG.HopGap = math.min(CFG.HopGapMax, CFG.HopGap + 0.02)
				status(string.format("Instant TP: pulled back too often, shorter hops (%d/4)", shrinks))
			end
			status(string.format("Instant TP: pulled back, retry %d/%d", retries, CFG.HopRetries))
			local settle = 0
			while settle < 0.12 and not state.Cancel do
				place(Vector3.new(x, thisHopY, hopZ))
				settle += RunService.Heartbeat:Wait()
			end
		else
			x = nextX
			CFG.HopGap = math.max(CFG.HopGapMin, CFG.HopGap - 0.01)
		end
	end

	if shrinks > 4 and x > landing.X + hopStep then
		slog(string.format("Instant TP: could not finish hopping, stopped at X=%.0f (landing=%.0f)", x, landing.X))
		return false
	end

	status("Instant TP: landing at the drop spot")
	landing = Vector3.new(landing.X, groundY(landing, landing.Y), landing.Z)
	local function onSpot()
		local current = root()
		return current ~= nil and (Vector3.new(current.Position.X - landing.X, 0, current.Position.Z - landing.Z)).Magnitude <= 12 and math.abs(current.Position.Y - landing.Y) <= 10
	end
	local function land()
		local current = root()
		if current and (Vector3.new(current.Position.X - landing.X, 0, current.Position.Z - landing.Z)).Magnitude <= 3 and math.abs(current.Position.Y - landing.Y) <= 10 then
			pcall(function()
				current.AssemblyLinearVelocity = Vector3.zero
			end)
			return
		end
		place(landing)
	end
	land()
	for attempt = 1, 5 do
		local settle = 0
		while settle < CFG.LandSettle and not state.Cancel do
			settle += RunService.Heartbeat:Wait()
		end
		if state.Carrying and not onSpot() then
			status("Instant TP: landing retry " .. attempt)
			land()
		else
			break
		end
	end
	dropClone()

	if state.Carrying and not state.Cancel then
		local ping = netPing()
		local validateDelay = math.max(0.25, ping * 2.5 + 0.1)
		status(string.format("Instant TP: validating safe zone (%.0f ms)", validateDelay * 1000))
		local holdUntil = os.clock() + validateDelay
		while os.clock() < holdUntil and state.Carrying and not state.Cancel do
			place(landing)
			RunService.Heartbeat:Wait()
		end
		if state.Carrying and not state.Cancel and not onSpot() then
			land()
			local settle = 0
			while settle < CFG.LandSettle and not state.Cancel do
				settle += RunService.Heartbeat:Wait()
			end
		end
		if not state.Carrying or state.Cancel then
		elseif not onSpot() then
			status("Instant TP: not on the drop spot, going home with the egg")
		else
			status("Instant TP: dropping the egg")
			if semiFrozen then
				local at = root()
				if at then
					slog(string.format("Instant TP: the clone drops the egg at x=%.0f z=%.0f (line %+.0f)", at.Position.X, at.Position.Z, at.Position.X - lineX))
				end
			end
			for attempt = 1, 3 do
				if attempt > 1 then
					local retryWait = os.clock() + math.max(0.15, ping * 2)
					while os.clock() < retryWait and state.Carrying and not state.Cancel do
						place(landing)
						RunService.Heartbeat:Wait()
					end
				end
				dropEgg()
				local waited = 0
				while state.Carrying and waited < 0.8 and not state.Cancel do
					waited += RunService.Heartbeat:Wait()
				end
				if not state.Carrying or state.Cancel then
					break
				end
				status("Instant TP: the drop was not confirmed, trying again")
				if not onSpot() then
					land()
				end
			end
			local current = root()
			if current then
				pcall(function()
					current.AssemblyLinearVelocity = Vector3.zero
					current.AssemblyAngularVelocity = Vector3.zero
				end)
			end
			local dropSpot = root()
			if dropSpot and not state.Cancel then
				local looked = 0
				while looked < 0.25 and not state.Cancel do
					looked += RunService.Heartbeat:Wait()
				end
				local lies = eggNow(uid, { At = 0 })
				if lies then
					local away = (lies - dropSpot.Position).Magnitude
					slog(string.format("timeline: the egg lies %.0f studs from the drop spot %.2f s after the drop", away, looked))
					if away > 120 then
						state.NestBack = true
						slog("the egg went back to its nest after the drop")
						releaseCamera()
						if viewFrozen then
							releaseView()
						end
						dropClone()
						fpsOff()
						status("The egg went back to its nest")
						return false
					end
				end
			end
			releaseCamera()
			if viewFrozen and semiAtDrop == true then
				releaseView()
			end
			dropClone()
			local restealDelay = math.max(0.05, ping * 1.5)
			local waitStart = os.clock()
			while os.clock() - waitStart < restealDelay and not state.Cancel do
				RunService.Heartbeat:Wait()
			end
			status("Instant TP: taking the egg back")
			local tookBack = grab(uid, 3) or regrab(uid)
			for _ = 1, 3 do
				if tookBack or state.Cancel then
					break
				end
				status("Instant TP: the egg is not in the hands yet, trying again")
				tookBack = regrab(uid) or grab(uid, 2)
			end
			if not tookBack then
				fpsOff()
				status("Could not take the egg back")
				return false
			end
			dropClone()
		end
	end
	releaseCamera()

	local ok = false
	local function goHome()
		if semiEnd then
			for round = 1, 2 do
				if tpHome(lineX, laneZ, started) then
					return true
				end
				if not state.Carrying or state.Cancel then
					return state.Delivered >= started
				end
				status(string.format("Instant TP: teleport home again (%d/2)", round))
			end
		end
		return runHome(lineX, laneZ)
	end
	if state.Carrying then
		ok = goHome()
	end
	local again = 0
	while not ok and state.Delivered < started and not state.Cancel and again < 2 do
		again += 1
		status(string.format("Instant TP: not delivered yet, going home again (%d/2)", again))
		if not state.Carrying and not regrab(uid) then
			break
		end
		local current = root()
		if current and current.Position.X > lineX + 8 then
			place(Vector3.new(lineX + 8, math.max(current.Position.Y, lineY + 3.35), current.Position.Z))
			RunService.Heartbeat:Wait()
		end
		ok = goHome()
	end
	fpsOff()
	return ok or state.Delivered >= started
end

local function inBiome()
	local r = root()
	return r ~= nil and r.Position.Y > 5000
end

local function jumpNow()
	local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum and not hum.PlatformStand then
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			hum.Jump = true
		end)
	end
end

local function zoneRoots()
	local out = {}
	local base = workspace:FindFirstChild("World") or workspace:FindFirstChild("__OBJECTS")
	base = base and base:FindFirstChild("Build")
	for _, name in ipairs({ "FuseBiomeZone", "EnchantedTreeInterior" }) do
		local node = base and base:FindFirstChild(name)
		if node then
			out[#out + 1] = node
		end
	end
	return out
end

local function zoneExits()
	local list, all = {}, {}
	for _, zone in ipairs(zoneRoots()) do
		for _, d in ipairs(zone:GetDescendants()) do
			all[#all + 1] = d
		end
	end
	local good = { "exit", "leave", "return", "back", "home", "portal", "gate", "door", "out", "teleport", "warp", "spawn", "lobby", "world", "main" }
	local bad = { "fusion", "shrine", "pad", "place", "sell", "buy", "shop", "lion", "whale" }
	local function score(inst, extra)
		local label = string.lower(inst.Name .. " " .. (inst.Parent and inst.Parent.Name or "") .. " " .. (extra or ""))
		for _, w in ipairs(bad) do
			if string.find(label, w, 1, true) then
				return 0
			end
		end
		for _, w in ipairs(good) do
			if string.find(label, w, 1, true) then
				return 1
			end
		end
		return 0
	end
	pcall(function()
		for _, d in ipairs(all) do
			if d:IsA("ProximityPrompt") and score(d, d.ActionText .. " " .. d.ObjectText) > 0 then
				list[#list + 1] = d
			elseif d:IsA("BasePart") and d.Size.Magnitude < 250 and score(d) > 0 then
				list[#list + 1] = d
			end
		end
	end)
	return list
end

local function leaveByExits()
	local list = zoneExits()
	if #list == 0 then
		return false
	end
	local startPos = root() and root().Position or Vector3.zero
	local function posOf(inst)
		if inst:IsA("BasePart") then
			return inst.Position
		elseif inst:IsA("ProximityPrompt") and inst.Parent and inst.Parent:IsA("BasePart") then
			return inst.Parent.Position
		end
		return nil
	end
	table.sort(list, function(a, b)
		local pa, pb = posOf(a), posOf(b)
		if not pa or not pb then
			return pa ~= nil
		end
		return (pa - startPos).Magnitude < (pb - startPos).Magnitude
	end)
	for _, target in ipairs(list) do
		if not inBiome() or state.Cancel then
			return true
		end
		local pos = posOf(target)
		if pos then
			local arrived = false
			local r = root()
			if r and (r.Position - pos).Magnitude <= 10 then
				arrived = true
			else
				local currentPos = r and r.Position or pos
				local dist = (Vector3.new(pos.X - currentPos.X, 0, pos.Z - currentPos.Z)).Magnitude
				local speed = math.max(walkSpeed() * CFG.SpeedCap, 24)
				local moved = 0
				local lastT = os.clock()
				while moved < dist and not state.Cancel do
					local now = os.clock()
					local dt = math.min(now - lastT, 0.1)
					lastT = now
					moved = math.min(moved + speed * dt, dist)
					local frac = dist > 0 and (moved / dist) or 1
					place(currentPos:Lerp(pos, frac))
					RunService.Heartbeat:Wait()
				end
				place(pos)
				local waitPos = 0
				while waitPos < 0.2 and not state.Cancel do
					waitPos += RunService.Heartbeat:Wait()
				end
				arrived = true
			end
			if arrived then
				if target:IsA("ProximityPrompt") then
					pcall(function()
						target.HoldDuration = 0
					end)
					pcall(fireproximityprompt, target)
				end
				local waitOut = 0
				while waitOut < 1.5 and inBiome() and not state.Cancel do
					jumpNow()
					waitOut += RunService.Heartbeat:Wait()
				end
				if not inBiome() then
					return true
				end
			end
		end
	end
	return not inBiome()
end

local function walkOut()
	status("Semi TP: waiting for the return")
	local started = os.clock()
	while inBiome() and os.clock() - started < 8 and not state.Cancel do
		jumpNow()
		RunService.Heartbeat:Wait()
	end
	if inBiome() and not state.Cancel then
		status("Semi TP: taking the exit")
		if leaveByExits() then
			local calm = 0
			while calm < 0.3 and not state.Cancel do
				calm += RunService.Heartbeat:Wait()
			end
		end
	end
	if inBiome() and not state.Cancel then
		status("Semi TP: leaving the zone")
		local r = root()
		local cur = r and r.Position or Vector3.new(0, 5000, 0)
		local exitPos = cur - Vector3.new(0, 400, 0)
		local dist = 400
		local speed = math.max(walkSpeed() * CFG.SpeedCap, 32)
		local moved = 0
		local lastT = os.clock()
		while moved < dist and not state.Cancel do
			local now = os.clock()
			local dt = math.min(now - lastT, 0.1)
			lastT = now
			moved = math.min(moved + speed * dt, dist)
			local frac = dist > 0 and (moved / dist) or 1
			place(cur:Lerp(exitPos, frac))
			RunService.Heartbeat:Wait()
		end
		local waitDrop = 0
		while waitDrop < 3 and inBiome() and not state.Cancel do
			jumpNow()
			waitDrop += RunService.Heartbeat:Wait()
		end
	end
	local arrival = nil
	local waitGround = 0
	while waitGround < 4 and not state.Cancel do
		local r = root()
		if r and r.Position.Y < 5000 then
			arrival = r.Position
			break
		end
		waitGround += RunService.Heartbeat:Wait()
	end
	if arrival and root() then
		place(arrival)
	end
end

local function returnFront(cancelFn)
	local function cancelled()
		return alive == false or state.Cancel or (type(cancelFn) == "function" and cancelFn() == true)
	end
	local reached = false
	pcall(function()
		if inBiome() then
			walkOut()
		end
		local waited = 0
		while root() and root().Position.Y > 5000 and waited < 8 and not cancelled() do
			waited += RunService.Heartbeat:Wait()
		end
		local r = root()
		if not r or cancelled() then
			return
		end
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
		end
		local lineX = lineInfo()
		local home = homePoint()
		local hopZ = math.clamp(r.Position.Z, -425, -300)
		local frontX = lineX - 7
		local hopStep = math.max(walkSpeed() * CFG.HopRatio * 0.85, CFG.HopMin)
		local hopY = r.Position.Y + CFG.HopLift
		local x = r.Position.X
		local gap = CFG.HopGap
		local retries, shrinks = 0, 0
		status("Going back to the front")
		while x - frontX > hopStep and not cancelled() do
			local nextX = x - hopStep
			local pulledBefore = state.PulledAt
			local held = 0
			while held < gap and not cancelled() do
				place(Vector3.new(nextX, hopY, hopZ))
				held += RunService.Heartbeat:Wait()
			end
			local check = root()
			local pulled = state.PulledAt > pulledBefore or (check ~= nil and check.Position.X - nextX > 10)
			if pulled then
				retries += 1
				gap = math.min(CFG.HopGapMax, gap + 0.02)
				if retries > CFG.HopRetries then
					if shrinks >= 2 then
						break
					end
					shrinks += 1
					retries = 0
					hopStep = math.max(hopStep * 0.6, CFG.HopMin * 0.5)
				end
				local settle = 0
				while settle < 0.12 and not cancelled() do
					place(Vector3.new(x, hopY, hopZ))
					settle += RunService.Heartbeat:Wait()
				end
			else
				x = nextX
			end
		end
		if cancelled() then
			return
		end
		for _, target in ipairs({ Vector3.new(frontX, home.Y, hopZ), home }) do
			local held = 0
			while held < math.max(gap, 0.1) and not cancelled() do
				place(target)
				held += RunService.Heartbeat:Wait()
			end
		end
		local settle = 0
		while settle < 0.4 and not cancelled() do
			settle += RunService.Heartbeat:Wait()
		end
		local at = root()
		reached = at ~= nil and at.Position.X <= lineX and (at.Position - home).Magnitude <= 40
	end)
	return reached
end

local function runHumanoid(humanoid, part, vx, vz, direction)
	part.AssemblyLinearVelocity = Vector3.new(vx, part.AssemblyLinearVelocity.Y, vz)
	if humanoid and direction then
		humanoid:Move(direction, false)
	end
end

local function runToEgg(uid, egg, opts)
	opts = opts or {}
	local ratio = math.min(opts.Ratio or CFG.SpeedCap, CFG.SpeedCap)
	local height = opts.Height or 0
	local lineX = lineInfo()
	local home = homePoint()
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

	local r = root()
	if not r then
		return false
	end
	local stage = "field"
	if not opts.Field and r.Position.X < lineX - 2 and Vector3.new(r.Position.X - home.X, 0, r.Position.Z - home.Z).Magnitude > 20 then
		stage = "safe"
	end

	local runY = egg.Y + 3
	local function snapToHeight(target)
		local at = root()
		local current = localPlayer.Character
		if not at or not current or math.abs(at.Position.Y - target) < 1 or math.abs(at.Position.Y - target) > 90 then
			return false
		end
		pcall(function()
			current:PivotTo(CFrame.new(Vector3.new(at.Position.X, target, at.Position.Z)) * at.CFrame.Rotation)
			at.AssemblyLinearVelocity = Vector3.new(at.AssemblyLinearVelocity.X, 0, at.AssemblyLinearVelocity.Z)
		end)
		return true
	end
	if stage == "field" and height > 0.5 then
		snapToHeight(runY + height)
	end

	local started, lastCheck, lastPos, lastTake = os.clock(), os.clock(), r.Position, 0
	while os.clock() - started < 120 and not state.Cancel do
		if ragdollWait() then
			started += 1
		end
		r = root()
		if not r then
			return false
		end
		if state.Carrying and state.Uid == uid then
			return true
		end
		local flatEgg = Vector3.new(egg.X - r.Position.X, 0, egg.Z - r.Position.Z)
		if stage == "field" and flatEgg.Magnitude <= 4 then
			break
		end

		local target = egg
		if stage == "safe" then
			local safePoint = Vector3.new(RELAY_SAFE.X, egg.Y, RELAY_SAFE.Z)
			if (Vector3.new(r.Position.X - safePoint.X, 0, r.Position.Z - safePoint.Z)).Magnitude <= 6 then
				stage = "field"
				if height > 0.5 then
					snapToHeight(runY + height)
				end
			else
				target = safePoint
			end
		end

		local aim = avoid(r.Position, target)
		local flat = Vector3.new(aim.X - r.Position.X, 0, aim.Z - r.Position.Z)
		local unit = flat.Magnitude > 0.01 and flat.Unit or Vector3.zero
		local speed = math.max(walkSpeed() * ratio, 8)

		if stage == "field" and height > 0.5 then
			local wantY = flatEgg.Magnitude <= 3 and runY or (runY + height)
			if math.abs(wantY - r.Position.Y) > 2 and snapToHeight(wantY) then
				continue
			end
			local vy = math.clamp((wantY - r.Position.Y) / 0.12, -speed * 0.5, speed * 0.5)
			local horizontal = unit * math.min(math.sqrt(math.max(speed * speed - vy * vy, 0)), flat.Magnitude / 0.05)
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(horizontal.X, vy, horizontal.Z)
			end)
		else
			local v = unit * math.min(speed, flat.Magnitude / 0.05)
			pcall(function()
				r.AssemblyLinearVelocity = Vector3.new(v.X, r.AssemblyLinearVelocity.Y, v.Z)
				if humanoid and unit.Magnitude > 0 then
					humanoid:Move(unit, false)
				end
			end)
		end

		if os.clock() - lastCheck >= 1.5 then
			if (r.Position - lastPos).Magnitude < 3 and humanoid and flatEgg.Magnitude > 15 then
				pcall(function()
					humanoid.Jump = true
				end)
			end
			lastPos, lastCheck = r.Position, os.clock()
		end

		if stage == "field" and flatEgg.Magnitude <= 9 and os.clock() - lastTake > 0.1 then
			lastTake = os.clock()
			task.spawn(takeEgg, uid)
		end
		RunService.Heartbeat:Wait()
	end

	r = root()
	if r then
		pcall(function()
			r.AssemblyLinearVelocity = Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
			if humanoid then
				humanoid:Move(Vector3.zero, false)
			end
		end)
	end
	return state.Carrying or (r ~= nil and Vector3.new(egg.X - r.Position.X, 0, egg.Z - r.Position.Z).Magnitude <= 6)
end

local function dodgeRoute(ctx)
	local function held()
		if type(EggState) == "table" and type(EggState.ReadCarryState) == "function" then
			local ok, cs = pcall(EggState.ReadCarryState)
			if ok and type(cs) == "table" then
				if cs.IsCarrying == true then
					if not ctx.Uid or not cs.Uid or cs.Uid == ctx.Uid then
						state.Carrying, state.Uid, state.HeldSeen = true, cs.Uid or ctx.Uid, os.clock()
						return true
					end
				else
					return false
				end
			end
		end
		return state.Carrying and (not ctx.Uid or not state.Uid or state.Uid == ctx.Uid)
	end
	local function near(a, b, d)
		return a and b and (Vector3.new(a.X - b.X, 0, a.Z - b.Z)).Magnitude <= d
	end
	local function pinFor(point, t, stopWhen)
		local w = 0
		while w < t and not state.Cancel do
			if stopWhen and stopWhen() then
				return true
			end
			local r = root()
			if r and (r.Position - point).Magnitude > 1 then
				place(point)
			end
			w += RunService.Heartbeat:Wait()
		end
		return stopWhen ~= nil and stopWhen() or false
	end
	if not root() then
		return false
	end
	getOffTreadmill()
	local eggPos = ctx.EggPos()
	local at = ctx.LandFor(eggPos)
	if not at then
		slog("Dodge route: no ground next to the egg")
		return false
	end
	local from = DODGE_BASE
	place(DODGE_BASE)
	pinFor(DODGE_BASE, 0.15)
	local ping = netPing()
	local r1Wait = math.max(2.4, DODGE_R1_WAIT + ping * 3)
	local r2Wait = math.max(3.2, DODGE_R2_WAIT + ping * 3)
	local pickDelay = math.max(DODGE_PICK_DELAY, ping * 2.5)
	local before = state.PulledAt
	local jumpAt = os.clock()
	place(at)
	progress(0.15, "Jumping onto the egg")
	slog(string.format("Dodge route: jump of %.0f studs from %.0f %.0f %.0f to %.1f %.1f %.1f", (at - from).Magnitude, from.X, from.Y, from.Z, at.X, at.Y, at.Z))
	local r1 = pinFor(at, r1Wait, function()
		return state.PulledAt > before
	end)
	local r1At = r1 and state.PulledAt or nil
	local r2At = nil
	if r1At then
		local toStart = state.RelocPos and near(state.RelocPos, at, 25) and "the arrival" or (state.RelocPos and string.format("%.0f %.0f %.0f", state.RelocPos.X, state.RelocPos.Y, state.RelocPos.Z) or "?")
		slog(string.format("Dodge route: R1 %.2f s after the jump, target %s", r1At - jumpAt, toStart))
		if state.RelocPos and near(state.RelocPos, at, 25) then
			r2At = r1At
		else
			local tripStart = os.clock()
			pinFor(DODGE_TRIP, DODGE_TRIP_HOLD)
			place(at)
			slog(string.format("Dodge route: round trip held %.2f s, back on the arrival", os.clock() - tripStart))
			local mark = state.PulledAt
			pinFor(at, r2Wait, function()
				if state.PulledAt > mark then
					mark = state.PulledAt
					if state.RelocPos and near(state.RelocPos, at, 25) then
						r2At = state.PulledAt
						return true
					end
				end
				return false
			end)
		end
	else
		slog(string.format("Dodge route: no Relocate within %.2f s after the jump (ping %.0f ms)", r1Wait, ping * 1000))
	end
	if r2At then
		slog(string.format("Dodge route: R2 to the arrival %.2f s after R1", r2At - (r1At or r2At)))
	elseif r1At then
		slog("Dodge route: no R2 to the arrival: the server did not accept the jump, back to the base")
		place(DODGE_BASE)
		return false
	end
	progress(0.3, "Jump accepted")
	plantclone(at)
	pinFor(at, math.max(0, (r2At or os.clock()) + pickDelay - os.clock()))
	local since, waited = 1, 0
	local grabLimit = math.max(4.5, 6 * ping)
	while not held() and waited < grabLimit and not state.Cancel do
		local r = root()
		local egg = ctx.EggPos() or eggPos
		if r and (r.Position - at).Magnitude > 1.5 then
			place(at)
		end
		local dt = RunService.Heartbeat:Wait()
		waited += dt
		since += dt
		if since >= CFG.GrabInterval then
			since = 0
			local prompt = promptNear(egg, 12)
			if prompt and typeof(fireproximityprompt) == "function" then
				pcall(function()
					prompt.HoldDuration = 0
				end)
				pcall(fireproximityprompt, prompt)
			end
			task.spawn(takeEgg, ctx.Uid)
		end
	end
	if not held() and not state.Cancel then
		ctx.Grab(ctx.Uid, 1)
		local grace = 0
		while not held() and grace < math.max(1.5, 3 * ping) and not state.Cancel do
			grace += RunService.Heartbeat:Wait()
		end
	end
	if held() then
		progress(0.4, "Egg taken")
	end
	slog(string.format("Dodge route: carrying=%s %.2f s after the jump", tostring(held()), os.clock() - jumpAt))
	if not held() then
		place(DODGE_BASE)
		return false
	end
	return "near"
end

semi.DodgeRoute = dodgeRoute

local function semiGo(uid, egg)
	if inBiome() then
		walkOut()
		if state.Cancel then
			return false, "cancelled"
		end
	end
	local startRoot = root()
	if not startRoot then
		return false, "Semi TP: no character yet"
	end
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local startCF = startRoot.CFrame
	local cache = { At = 0, Pos = egg }
	local function eggPos()
		return eggNow(uid, cache) or egg
	end

	local camera = workspace.CurrentCamera
	local camOffset = camera and (camera.CFrame.Position - startRoot.Position) or Vector3.new(0, 8, 14)
	local camRot = camera and camera.CFrame.Rotation or CFrame.new()

	semi.Kind, semi.AtDrop, semi.Home, semi.Plain = nil, false, nil, false
	slog(string.format("Semi TP from %.0f,%.0f,%.0f to the egg %.0f,%.0f,%.0f", startRoot.Position.X, startRoot.Position.Y, startRoot.Position.Z, egg.X, egg.Y, egg.Z))

	if Vector3.new(egg.X - startRoot.Position.X, 0, egg.Z - startRoot.Position.Z).Magnitude <= 60 then
		semi.Kind = "decoy"
		semi.AtDrop = true
		local spotAt = startRoot.Position
		local okFreeze = freezeView(character, Vector3.zero, nil)
		semi.Home = okFreeze and spotAt or nil
		slog("egg close: decoy at home, frozen=" .. tostring(okFreeze))
		return true, { Decoy = true }
	end

	semi.Kind = "semi"
	semi.AtDrop = true
	for _ = 1, 3 do
		RunService.Heartbeat:Wait()
	end
	local shieldSince = os.clock()
	while not swapped() and os.clock() - shieldSince < 5 and not state.Cancel do
		pcall(function()
			local r0 = root()
			if r0 then
				r0.AssemblyLinearVelocity = Vector3.zero
			end
			if humanoid then
				humanoid:Move(Vector3.zero, false)
			end
		end)
		RunService.Heartbeat:Wait()
	end
	slog(string.format("shield=%s after %.2f s", tostring(swapped()), os.clock() - shieldSince))
	local safeStand = Vector3.new(RELAY_SAFE.X, groundY(RELAY_SAFE, RELAY_SAFE.Y), RELAY_SAFE.Z)
	local atNow = root()
	local lineNow = lineInfo()
	local needMove = atNow and Vector3.new(atNow.Position.X - safeStand.X, 0, atNow.Position.Z - safeStand.Z).Magnitude > 3
	if needMove then
		if atNow.Position.X > lineNow + 100 then
			status("Semi TP: hopping back to the base first")
			returnFront()
			if state.Cancel then
				return false, "cancelled"
			end
		end
		status("Semi TP: going to the safe-zone point")
		place(safeStand)
		for _ = 1, 8 do
			RunService.Heartbeat:Wait()
		end
		pcall(function()
			local r1 = root()
			if r1 then
				r1.AssemblyLinearVelocity = Vector3.zero
				r1.AssemblyAngularVelocity = Vector3.zero
			end
		end)
	end
	local freezeAt = root()
	local freezeSpot = freezeAt and freezeAt.Position or safeStand
	local function freezeNow()
		return freezeView(character, Vector3.zero, CFrame.new(freezeSpot + camOffset) * camRot)
	end
	local okFreeze = freezeNow()
	if not okFreeze then
		releaseView()
		okFreeze = freezeNow()
	end
	semi.Home = okFreeze and freezeSpot or nil
	slog("player frozen at the safe-zone point = " .. tostring(okFreeze))
	for _ = 1, 6 do
		RunService.Heartbeat:Wait()
	end
	pcall(function()
		local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			semi.Rotate = { Hum = hum, Old = hum.AutoRotate }
			hum.AutoRotate = false
		end
	end)

	local approachDir = nil
	pcall(function()
		local flat = Vector3.new(startRoot.Position.X - egg.X, 0, startRoot.Position.Z - egg.Z)
		if flat.Magnitude > 1 then
			approachDir = flat.Unit
		end
	end)
	local function landForAt(at, high)
		return landFor(at, uid, approachDir, high)
	end
	semi.LandFor = landForAt

	status("Dodge: jump to the egg")
	local touchWon = dodgeRoute({ Uid = uid, EggPos = eggPos, LandFor = landForAt, Grab = grab })
	slog("Dodge route: " .. tostring(touchWon))
	if not touchWon then
		releaseView()
		fpsOff()
		place(safeStand)
		return false, "dodge route failed"
	end
	return true, { Arrived = touchWon == "near" }
end

local blackout = { Enabled = true, Gui = nil, Sounds = {}, Links = {}, MasterOld = nil }

function blackout.mute(sound)
	if not sound:IsA("Sound") or blackout.Sounds[sound] ~= nil then
		return
	end
	blackout.Sounds[sound] = sound.Volume
	pcall(function()
		sound.Volume = 0
	end)
	blackout.Links[#blackout.Links + 1] = sound:GetPropertyChangedSignal("Volume"):Connect(function()
		if blackout.Gui and sound.Volume ~= 0 then
			sound.Volume = 0
		end
	end)
end

function blackout.setPet(name, icon, value)
	blackout.Pet = { Name = name, Icon = icon, Value = value }
	local ui = blackout.Ui
	if blackout.Gui and ui then
		ui.Name.Text = name or ""
		ui.Icon.Image = icon or ""
		ui.Icon.Visible = icon ~= nil and icon ~= ""
		ui.Value.Text = value and money(value) or ""
	end
end

function blackout.set(frac, text)
	local ui = blackout.Ui
	if not (blackout.Gui and ui) then
		return
	end
	if frac <= 0 then
		blackout.Frac = 0
	else
		blackout.Frac = math.max(blackout.Frac or 0, frac)
	end
	ui.Fill.Size = UDim2.fromScale(blackout.Frac, 1)
	ui.Pct.Text = string.format("%d%%", math.floor(blackout.Frac * 100 + 0.5))
end

state.Progress = function(frac, text)
	blackout.set(frac, text)
end

function blackout.on()
	if not blackout.Enabled or blackout.Gui then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "yslemBlackout"
	screen.DisplayOrder = 1000000
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.new(0, 0, 0)
	bg.BorderSizePixel = 0
	bg.Parent = screen

	local function label(props)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamMedium
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextSize = 14
		for k, v in pairs(props or {}) do
			l[k] = v
		end
		return l
	end

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(360, 200)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.BackgroundTransparency = 1
	card.Parent = bg

	local icon = Instance.new("ImageLabel")
	icon.Size = UDim2.fromOffset(64, 64)
	icon.Position = UDim2.fromOffset(0, 0)
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = card

	local nameLabel = label({ Size = UDim2.new(1, -74, 0, 26), Position = UDim2.fromOffset(74, 6), Font = Enum.Font.GothamBold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	nameLabel.Parent = card

	local valueLabel = label({ Size = UDim2.new(1, -74, 0, 20), Position = UDim2.fromOffset(74, 34), TextSize = 14, TextColor3 = Color3.fromRGB(255, 215, 0), TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	valueLabel.Parent = card

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 0, 8)
	bar.Position = UDim2.fromOffset(0, 80)
	bar.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
	bar.BorderSizePixel = 0
	bar.Parent = card
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = bar

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local pctLabel = label({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 94), TextSize = 11, TextColor3 = Color3.fromRGB(150, 150, 150), TextXAlignment = Enum.TextXAlignment.Right, Text = "0%" })
	pctLabel.Parent = card

	blackout.Ui = { Icon = icon, Name = nameLabel, Value = valueLabel, Fill = fill, Pct = pctLabel }
	blackout.Frac = 0
	if blackout.Pet then
		blackout.setPet(blackout.Pet.Name, blackout.Pet.Icon, blackout.Pet.Value)
	end
	blackout.set(0, "Starting")

	local halo = Instance.new("Frame")
	halo.Size = UDim2.fromOffset(460, 460)
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.BackgroundTransparency = 1
	halo.Parent = bg

	local function bandSeq(r, g, b, edgeAlpha)
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(r, g, b)),
			ColorSequenceKeypoint.new(0.6, Color3.new(r, g, b)),
			ColorSequenceKeypoint.new(1, Color3.new(0, 0, 0)),
		})
	end

	local function ring(size, rotSpeed)
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(size, size)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.BackgroundTransparency = 1
		f.Parent = halo
		local st = Instance.new("UIStroke")
		st.Thickness = 1
		st.Color = Color3.fromRGB(255, 255, 255)
		st.Transparency = 0.85
		st.Parent = f
		Instance.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
		local grad = Instance.new("UIGradient")
		grad.Color = bandSeq(1, 1, 1)
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.5, 0.85),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = st
		return grad, rotSpeed
	end

	local function shine(size, delay)
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(size, size)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		dot.BorderSizePixel = 0
		dot.Parent = halo
		Instance.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
		return dot, delay
	end

	local spins = { ring(380, 18), ring(290, -28), ring(210, 42) }
	local dots = {
		shine(3, 0), shine(2, 0.8), shine(3, 1.7), shine(2, 2.5),
		shine(3, 3.4), shine(2, 4.1), shine(4, 5.0), shine(2, 5.9),
	}
	for i, entry in ipairs(dots) do
		local angle = (i / #dots) * math.pi * 2
		local radius = 170 + (i % 3) * 25
		entry[1].Position = UDim2.new(0.5, math.cos(angle) * radius, 0.5, math.sin(angle) * radius)
	end

	local t = 0
	blackout.Links[#blackout.Links + 1] = RunService.Heartbeat:Connect(function(dt)
		t += dt
		for _, sp in ipairs(spins) do
			sp[1].Rotation = (sp[1].Rotation + sp[2] * dt) % 360
		end
		for _, entry in ipairs(dots) do
			local d = entry[1]
			local phase = (t + entry[2]) % 2.4
			local a
			if phase < 0.4 then
				a = phase / 0.4
			elseif phase < 1.2 then
				a = 1 - (phase - 0.4) / 0.8 * 0.7
			elseif phase < 1.6 then
				a = 0.3 + (phase - 1.2) / 0.4 * 0.7
			else
				a = 1 - (phase - 1.6) / 0.8
			end
			d.BackgroundTransparency = 1 - a * 0.75
		end
	end)

	local targetParent
	if typeof(gethui) == "function" then
		local ok, result = pcall(gethui)
		if ok and typeof(result) == "Instance" then
			targetParent = result
		end
	end
	if not targetParent then
		local ok, core = pcall(function() return game:GetService("CoreGui") end)
		if ok and core then
			targetParent = core
		end
	end
	if not targetParent then
		targetParent = localPlayer:FindFirstChildOfClass("PlayerGui")
	end
	screen.Parent = targetParent
	blackout.Gui = screen

	local okSettings, settingsService = pcall(function()
		return UserSettings():GetService("UserGameSettings")
	end)
	if okSettings and settingsService then
		pcall(function()
			blackout.MasterOld = settingsService.MasterVolume
			settingsService.MasterVolume = 0
		end)
	end
	local SoundService = game:GetService("SoundService")
	for _, sound in ipairs(SoundService:GetDescendants()) do
		blackout.mute(sound)
	end
	blackout.Links[#blackout.Links + 1] = SoundService.DescendantAdded:Connect(function(d)
		blackout.mute(d)
	end)
	for _, scope in ipairs({ workspace, CoreGui, localPlayer:FindFirstChildOfClass("PlayerGui") }) do
		if scope then
			pcall(function()
				for _, d in ipairs(scope:GetDescendants()) do
					if d:IsA("Sound") then
						blackout.mute(d)
					end
				end
			end)
			pcall(function()
				blackout.Links[#blackout.Links + 1] = scope.DescendantAdded:Connect(function(d)
					if d:IsA("Sound") then
						blackout.mute(d)
					end
				end)
			end)
		end
	end

	slog("blackout on")
	screen.Destroying:Connect(function()
		if blackout.Gui == screen then
			blackout.off()
		end
	end)
end

function blackout.off()
	local screen = blackout.Gui
	if not screen then
		return
	end
	blackout.Gui = nil
	blackout.Ui = nil
	for _, link in ipairs(blackout.Links) do
		pcall(function()
			link:Disconnect()
		end)
	end
	blackout.Links = {}
	for sound, volume in pairs(blackout.Sounds) do
		pcall(function()
			sound.Volume = volume
		end)
	end
	blackout.Sounds = {}
	pcall(function()
		if blackout.MasterOld ~= nil then
			UserSettings():GetService("UserGameSettings").MasterVolume = blackout.MasterOld
		end
	end)
	blackout.MasterOld = nil
	pcall(function()
		screen:Destroy()
	end)
	slog("blackout off")
end

local function stealAndDeliver(uid)
	if state.Busy then
		return
	end
	state.Busy = true
	state.Cancel = false
	state.Died = false
	state.Uid = uid
	worldResetTime, lastResetCheck = 0, 0
	progress(0, "Starting")
	state.Hits = 0
	state.Ragdoll = false
	blackout.on()

	local running = true
	local tripChar = localPlayer.Character
	task.spawn(function()
		while running and alive do
			local nowChar = localPlayer.Character
			local hum = tripChar and tripChar:FindFirstChildOfClass("Humanoid")
			if nowChar ~= tripChar or not tripChar or (hum and hum.Health <= 0) then
				if not state.Cancel then
					state.Died = true
					state.Cancel = true
					status("Died: stopped, waiting for the respawn")
					slog("the body died, the trip is stopped and nothing moves the new body")
				end
				return
			end
			task.wait(0.05)
		end
	end)

	local delivered = false
	pcall(function()
		for _, record in ipairs(snapshot()) do
			if record.Uid == uid then
				local info = describe(record)
				blackout.setPet(info.Name, info.Icon, info.Value)
				break
			end
		end
	end)

	for attempt = 1, MAX_ATTEMPTS do
		if state.Cancel or state.Died then
			break
		end
		state.Hits = 0
		state.Ragdoll = false
		state.NestBack = false
		local failReason = nil
		local ok, err = pcall(function()
			status("Looking for the egg")
			progress(0.04, "Looking for the egg")
			local egg = eggPosition(uid)
			if not egg then
				failReason = "egg disappeared from field"
				status("That egg is gone")
				return
			end
			if state.Carrying and state.Uid ~= uid then
				dropEgg()
				local waited = 0
				while state.Carrying and waited < 1 do
					waited += RunService.Heartbeat:Wait()
				end
			end
			state.NestBack = false
			if inBiome() then
				walkOut()
			end
			local r1 = root()
			local lineX1 = lineInfo()
			if r1 and r1.Position.Y < 5000 and r1.Position.X > lineX1 + 800 and (egg - r1.Position).Magnitude > 100 then
				slog(string.format("Semi TP: the body stands %.0f studs past the line, hopping back to the base first", r1.Position.X - lineX1))
				status("Semi TP: hopping back to the base first")
				returnFront()
				if state.Cancel then
					return
				end
			end
			status("Going to the egg")
			progress(0.08, "Going to the egg")
			local reached = false
			local okSemi, info = semiGo(uid, egg)
			if okSemi then
				semi.SlowRun = not (info.Plain or semi.Plain)
				local inHand = state.Carrying and state.Uid == uid
				local current = egg
				if not inHand then
					current = eggNow(uid, { At = 0, Pos = egg }) or egg
				end
				if info.Arrived or inHand then
					reached = true
				elseif info.Plain then
					reached = runToEgg(uid, current)
				elseif info.Decoy then
					reached = runToEgg(uid, current, { Field = true, Ratio = 1 })
				else
					reached = runToEgg(uid, current, { Field = true, Ratio = info.Ratio or 1.1, Height = 50 })
				end
			else
				slog("Semi TP failed (" .. tostring(info) .. "), falling back to run")
				status("Running to the egg")
				reached = runToEgg(uid, egg)
			end
			if not reached then
				failReason = failReason or "could not reach the egg"
				status("Could not reach the egg")
				return
			end
			local inHandNow = state.Carrying and state.Uid == uid
			if not inHandNow then
				status("Taking the egg")
			end
			if not inHandNow and not grab(uid, 4) then
				local taken = false
				if not state.Cancel then
					slog("the egg would not come free: back to the safe zone, treadmill reset, one more try")
					local safeAt = Vector3.new(RELAY_SAFE.X, groundY(RELAY_SAFE, RELAY_SAFE.Y), RELAY_SAFE.Z)
					local here = root()
					if here and here.Position.X > lineInfo() + 100 then
						returnFront()
					end
					if not state.Cancel then
						place(safeAt)
						local calm = 0
						while calm < 0.15 and not state.Cancel do
							calm += RunService.Heartbeat:Wait()
						end
						treadmillReset()
						place(safeAt)
						calm = 0
						while calm < 0.15 and not state.Cancel do
							calm += RunService.Heartbeat:Wait()
						end
						local current = eggNow(uid, { At = 0, Pos = egg }) or egg
						if runToEgg(uid, current, { Field = true, Ratio = RUN_RATIO }) then
							taken = grab(uid, 4)
						end
					end
				end
				if not taken then
					failReason = "the egg would not come free"
					status("The egg would not come free")
					return
				end
			end
			progress(0.6, "Hopping home")
			delivered = instantTP(uid)
			if not delivered then
				failReason = state.NestBack and "the egg went back to its nest after the drop" or "delivery failed"
			end
			status(delivered and "Delivered" or "Delivery failed")
			if delivered then
				progress(1, "Delivered")
			end
		end)
		fpsOff()
		dropClone()
		if state.ReleaseCamera then
			pcall(state.ReleaseCamera)
			state.ReleaseCamera = nil
		end
		semi.SlowRun = false
		semi.AtDrop = false
		semi.Plain = false
		if state.Died then
			local from = os.clock()
			while os.clock() - from < 15 and (localPlayer.Character == tripChar or not root()) do
				task.wait(0.1)
			end
			local calm = os.clock()
			while os.clock() - calm < 2.5 and not (swapped() and os.clock() - calm > 1.5) do
				task.wait(0.1)
			end
			if viewState then
				releaseView()
			end
		elseif viewState and viewState.Forced then
			slog("H-Claim: the view stays frozen (forced)")
		elseif viewState then
			if state.Cancel and semi.Home then
				releaseBackHome(semi.Home)
			else
				releaseView()
			end
		end
		semi.Kind, semi.Home = nil, nil
		if semi.Rotate then
			local info = semi.Rotate
			semi.Rotate = nil
			pcall(function()
				info.Hum.AutoRotate = info.Old
			end)
		end
		if not ok then
			failReason = failReason or tostring(err)
			status("Error: " .. tostring(err))
		end
		slog("delivery " .. (delivered and "DONE" or "NOT done") .. ", " .. tostring(failReason or ""))

		local why0 = tostring(failReason or "")
		local eggGone = string.find(why0, "egg disappeared", 1, true) ~= nil
		local willRetry = not delivered and not state.Cancel and not state.Died and not eggGone and attempt < MAX_ATTEMPTS and not string.find(why0, "no character", 1, true)
		if willRetry then
			status("Delivery failed, treadmill then retry")
			slog(string.format("attempt %d/%d failed (%s): clean restart through the treadmill", attempt, MAX_ATTEMPTS, why0))
			local function waitBeat(t)
				local w = 0
				while w < t and not state.Cancel do
					w += RunService.Heartbeat:Wait()
				end
			end
			if state.Carrying then
				dropEgg()
				local w = 0
				while state.Carrying and w < 1 and not state.Cancel do
					w += RunService.Heartbeat:Wait()
				end
			end
			waitBeat(0.6)
			local here = root()
			if here and here.Position.X > lineInfo() + 100 and not state.Cancel then
				returnFront()
			end
			if not state.Cancel then
				treadmillReset()
				waitBeat(0.4)
			end
			willRetry = not state.Cancel and not state.Died and root() ~= nil
		end
		if willRetry then
			semi.Fails = semi.Fails + 1
		else
			if not delivered then
				semi.Fails = semi.Fails + 1
				if state.Carrying then
					dropEgg()
					local w = 0
					while state.Carrying and w < 1 do
						w += RunService.Heartbeat:Wait()
					end
				end
				local w = 0
				while w < 0.6 and not state.Cancel do
					w += RunService.Heartbeat:Wait()
				end
				if not state.Cancel and not state.Died then
					local here = root()
					local lineX = lineInfo()
					if here and here.Position.X > lineX + 10 then
						slog("Semi TP failed, hopping back to the front of the base")
						returnFront()
					end
				end
			else
				semi.Fails = 0
				semi.ResetDone = false
			end
			break
		end
	end

	running = false
	blackout.off()
	fpsOff()
	dropClone()
	if viewState then
		releaseView()
	end
	if state.ReleaseCamera then
		pcall(state.ReleaseCamera)
		state.ReleaseCamera = nil
	end
	if not delivered then
		local rStuck = root()
		local needUnstick = rStuck ~= nil and rStuck.Anchored == true
		if not needUnstick then
			local okM, mNow = pcall(treadmillMounted)
			needUnstick = okM and mNow == true
		end
		if needUnstick then
			local doffClean = remote("RF/Treadmill/AskDoff")
			local homePos = homePoint()
			local unstickEnd = os.clock() + 3.5
			while os.clock() < unstickEnd do
				if doffClean then pcall(doffClean.InvokeServer, doffClean) end
				if homePos then place(homePos) end
				rStuck = root()
				local freeNow = rStuck ~= nil and rStuck.Anchored ~= true
					and (homePos == nil or (rStuck.Position - homePos).Magnitude <= 14)
				local okM2, mNow2 = pcall(treadmillMounted)
				if freeNow and not (okM2 and mNow2 == true) then
					break
				end
				RunService.Heartbeat:Wait()
			end
		end
	end
	state.Busy = false
	return delivered == true
end

local BG = Color3.fromRGB(15, 15, 18)
local PANEL = Color3.fromRGB(24, 24, 28)
local STEEL = Color3.fromRGB(45, 45, 52)
local WHITE = Color3.fromRGB(255, 255, 255)
local SILVER = Color3.fromRGB(180, 180, 190)

local RARITY_COLORS = {
	Color3.fromRGB(190, 190, 190), Color3.fromRGB(110, 210, 110), Color3.fromRGB(90, 160, 255),
	Color3.fromRGB(190, 110, 255), Color3.fromRGB(255, 170, 50), Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 90, 200), Color3.fromRGB(80, 235, 235),
}

local function parentGui()
	if typeof(gethui) == "function" then
		local ok, result = pcall(gethui)
		if ok and typeof(result) == "Instance" then
			return result
		end
	end
	return CoreGui
end

local function make(class, props)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	return inst
end

local function corner(parent, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 6) }).Parent = parent
end

local function stroke(parent, thickness, bright)
	local s = make("UIStroke", { Thickness = thickness or 1, Color = bright and SILVER or STEEL, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	s.Parent = parent
	return s
end

local function text(parent, props)
	props.BackgroundTransparency = 1
	props.TextColor3 = props.TextColor3 or WHITE
	local l = make("TextLabel", props)
	l.Parent = parent
	return l
end

local old = parentGui():FindFirstChild("yslemEgg")
if old then
	old:Destroy()
end

local gui = make("ScreenGui", { Name = "yslemEgg", DisplayOrder = 200000, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true })
gui.Parent = parentGui()

local W, H, HEADER = 150, 214, 20
local window = make("Frame", { Size = UDim2.fromOffset(W, H), Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2), BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = false })
window.Parent = gui
corner(window, 18)
stroke(window, 1, true)

local header = make("Frame", { Size = UDim2.new(1, -8, 0, HEADER - 4), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = WHITE, BorderSizePixel = 0 })
header.Parent = window
corner(header, 10)
text(header, {
	Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(6, 0), Font = Enum.Font.GothamBlack, TextSize = 10,
	TextColor3 = Color3.new(0, 0, 0), TextXAlignment = Enum.TextXAlignment.Left, Text = "yslemEgg",
})

local function headerButton(label, offset)
	local b = make("TextButton", { Size = UDim2.fromOffset(17, 14), Position = UDim2.new(1, offset, 0.5, -7), BackgroundColor3 = BG, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = WHITE, Text = label, AutoButtonColor = true })
	b.Parent = header
	corner(b, 7)
	stroke(b, 1, true)
	return b
end
local minimize = headerButton("-", -39)
local close = headerButton("x", -20)

local body = make("Frame", { Size = UDim2.new(1, -10, 1, -(HEADER + 10)), Position = UDim2.fromOffset(5, HEADER + 4), BackgroundTransparency = 1 })
body.Parent = window
make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Vertical }).Parent = body

local list = make("ScrollingFrame", {
	Size = UDim2.new(1, 0, 0, 118), LayoutOrder = 1, BackgroundColor3 = BG, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = SILVER,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
list.Parent = body
corner(list, 12)
stroke(list, 1, false)
make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = list
make("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 6) }).Parent = list

local statusLabel = text(body, {
	Size = UDim2.new(1, 0, 0, 12), LayoutOrder = 2, Font = Enum.Font.Gotham, TextSize = 9,
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "Pick a pet",
})

local PUBLIC = { ["Pick a pet"] = true, ["That egg is gone"] = true, ["Delivered"] = true, ["Delivery failed"] = true, ["Delivery failed, treadmill then retry"] = true, ["Cancelling"] = true }
status = function(msg)
	msg = tostring(msg)
	if PUBLIC[msg] or string.sub(msg, 1, 9) == "Selected:" then
		statusLabel.Text = msg
	elseif string.sub(msg, 1, 5) == "Error" then
		statusLabel.Text = "Something went wrong"
	elseif state.Busy then
		statusLabel.Text = "Delivering"
	end
end

local function bigButton(parent, label, position, size)
	local b = make("TextButton", { Size = size, Position = position, BackgroundColor3 = BG, Font = Enum.Font.GothamBlack, TextSize = 12, TextColor3 = WHITE, Text = label, AutoButtonColor = true })
	b.Parent = parent
	corner(b, 14)
	stroke(b, 1, true)
	return b
end

local BLACKOUT_CODE = "YXSAE"
local blackRow = make("Frame", { Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 3, BackgroundTransparency = 1 })
blackRow.Parent = body
local blackButton = make("TextButton", { Size = UDim2.new(0.58, -2, 1, 0), BackgroundColor3 = BG, Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = WHITE, Text = "Blackout: ON", AutoButtonColor = true })
blackButton.Parent = blackRow
corner(blackButton, 8)
stroke(blackButton, 1, true)
local codeBox = make("TextBox", { Size = UDim2.new(0.42, -2, 1, 0), Position = UDim2.new(0.58, 2, 0, 0), BackgroundColor3 = BG, Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = WHITE, PlaceholderText = "code", PlaceholderColor3 = SILVER, Text = "", ClearTextOnFocus = true })
codeBox.Parent = blackRow
corner(codeBox, 8)
stroke(codeBox, 1, false)
blackout.Locked = true
codeBox.FocusLost:Connect(function()
	local typed = string.upper((string.gsub(codeBox.Text, "%s", "")))
	if typed == BLACKOUT_CODE then
		blackout.Locked = false
		codeBox.Visible = false
		blackButton.Size = UDim2.new(1, 0, 1, 0)
	else
		codeBox.Text = ""
		if typed ~= "" then
			codeBox.PlaceholderText = "wrong"
		end
	end
end)
blackButton.MouseButton1Click:Connect(function()
	if state.Busy then
		return
	end
	if blackout.Enabled and blackout.Locked then
		codeBox.PlaceholderText = "code needed"
		return
	end
	blackout.Enabled = not blackout.Enabled
	blackButton.Text = "Blackout: " .. (blackout.Enabled and "ON" or "OFF")
end)
local buttonRow = make("Frame", { Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 4, BackgroundTransparency = 1 })
buttonRow.Parent = body
local refreshButton = bigButton(buttonRow, "Refresh", UDim2.new(0, 0, 0, 0), UDim2.new(0.4, -2, 1, 0))
local stealButton = bigButton(buttonRow, "Steal", UDim2.new(0.4, 2, 0, 0), UDim2.new(0.6, -2, 1, 0))

local selectedUid = nil
local rows = {}

local function setSelected(uid)
	selectedUid = uid
	for rowUid, row in pairs(rows) do
		local on = rowUid == uid
		row.Stroke.Thickness = on and 1.5 or 1
		row.Stroke.Color = on and WHITE or STEEL
	end
end

local listSig = nil
local function rebuild(force)
	local infos = {}
	for _, record in ipairs(snapshot()) do
		infos[#infos + 1] = describe(record)
	end
	table.sort(infos, function(a, b)
		return a.Value > b.Value
	end)
	local parts = {}
	for i, info in ipairs(infos) do
		parts[i] = tostring(info.Uid) .. ":" .. tostring(info.Value)
	end
	local sig = table.concat(parts, ",")
	if not force and sig == listSig then
		return
	end
	listSig = sig
	for _, row in pairs(rows) do
		row.Frame:Destroy()
	end
	table.clear(rows)
	local still = false
	for index, info in ipairs(infos) do
		still = still or info.Uid == selectedUid
		local frame = make("TextButton", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = BG, LayoutOrder = index, Text = "", AutoButtonColor = true })
		frame.Parent = list
		corner(frame, 10)
		local rowStroke = stroke(frame, 1, false)

		make("ImageLabel", { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(3, 3), BackgroundTransparency = 1, Image = info.Icon, ScaleType = Enum.ScaleType.Fit }).Parent = frame
		text(frame, {
			Size = UDim2.new(1, -30, 0, 13), Position = UDim2.fromOffset(28, 2), Font = Enum.Font.GothamBold, TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = info.Name,
			TextColor3 = RARITY_COLORS[math.clamp(info.Rarity, 1, #RARITY_COLORS)] or WHITE,
		})
		text(frame, {
			Size = UDim2.new(1, -30, 0, 11), Position = UDim2.fromOffset(28, 15), Font = Enum.Font.GothamMedium, TextSize = 9,
			TextXAlignment = Enum.TextXAlignment.Left, Text = money(info.Value),
		})

		rows[info.Uid] = { Frame = frame, Stroke = rowStroke }
		frame.MouseButton1Click:Connect(function()
			setSelected(info.Uid)
			status("Selected: " .. info.Name)
		end)
	end

	setSelected(still and selectedUid or nil)
	if #infos == 0 then
		status("Pick a pet")
	end
end

refreshButton.MouseButton1Click:Connect(function()
	if viewState and viewState.Forced then
		releaseView()
		semi.Kind, semi.Home = nil, nil
		return
	end
	if not state.Busy then
		rebuild(true)
	end
end)
pcall(function()
	getgenv().YslemUnfreeze = function()
		releaseView()
		semi.Kind, semi.Home = nil, nil
	end
end)

stealButton.MouseButton1Click:Connect(function()
	if state.Busy then
		state.Cancel = true
		status("Cancelling")
		return
	end
	if not selectedUid then
		status("Pick a pet")
		return
	end
	stealAndDeliver(selectedUid)
end)

task.spawn(function()
	while gui.Parent do
		task.wait(0.25)
		local st = state.Busy and "Cancel" or "Steal"
		if stealButton.Text ~= st then
			stealButton.Text = st
		end
		local rt = (viewState and viewState.Forced) and "Unfreeze" or "Refresh"
		if refreshButton.Text ~= rt then
			refreshButton.Text = rt
		end
	end
end)

do
	local dragging, startPos, startInput
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, startPos, startInput = true, window.Position, input.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - startInput
			window.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

local minimized = false
minimize.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	window.Size = minimized and UDim2.fromOffset(W, HEADER + 4) or UDim2.fromOffset(W, H)
end)

close.MouseButton1Click:Connect(function()
	state.Cancel = true
	alive = false
	fpsOff()
	releaseView()
	pcall(function()
		getgenv().YslemSemiReport = nil
		getgenv().YslemUnfreeze = nil
	end)
	blackout.off()
	shieldStop()
	gui:Destroy()
end)

rebuild()
task.spawn(function()
	while gui.Parent do
		task.wait(4)
		if not state.Busy and body.Visible then
			rebuild()
		end
	end
end)

shieldStart()
