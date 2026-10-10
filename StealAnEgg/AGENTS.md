# AGENTS.md

## What this is

Roblox Luau automation script hub for "Steal An Egg" (Linkhive SAE). Designed to run client-side in Roblox executor environments (such as Potassium), not standard Lua/Luau.

---

## Files

- `LH.lua` — Main monolithic automation hub (WindUI based). Contains anti-cheat bypass, egg database extraction, auto steal with `PathfindingService` + `Humanoid:MoveTo` legit movement, safe gateway routing, guard strike blocking, auto place on plot, and auto hatch.

---

## Game Information

- **Place Name:** Steal An Egg
- **PlaceId:** `107778070777162`
- **PlaceVersion:** 559+
- **Creator:** and Collect Rare Pets (Group `825735094`)
- **Key Modules in ReplicatedStorage:**
  - `Data.Assets` (`Assets.Directory`): 171 asset records, 10 rarity tiers (`Common` through `Divine`), 154 unique egg types.
  - `Data.Guards` (`Guards.Directory`): Biome guard definitions, walk speeds (98–245 studs/s), hit distances.
  - `Client.EggState`: Client field egg snapshot cache (`ReadFieldEggs()`, `ReadCarryState()`, `CarryFieldEgg()`, `DropFieldEgg()`, `ReadOwnedEggs()`).
  - `Client.PlotState`: Local plot resolver (`ResolvePlot()`, `ContainsLocalPoint()`).
  - `Shared.Save`: Player save data (`Save.Peek()`, `Save.Get()`, including `SpeedPower` and `EggInventory`).
  - `Shared.Util.TreadmillUtil`: Converts `SpeedPower` to natural walk speed via `TreadmillUtil.SpeedPowerToWalkSpeed(speedPower)`.
  - `Shared.Remotes` / `Packages.Networking`:
    - `RF/EggWorld/AskFieldEggCarry` (requires `{ Uid = string, FirstAreaSlotKey = optional string }`)
    - `RF/EggWorld/AskFieldEggDrop` (requires `{ Reason = "PlayerRequest" }`)
    - `RF/EggWorld/AskPlaceEgg` (requires `{ Uid = string, LocalCFrame = CFrame }`)
    - `RF/EggWorld/AskHatch` / `RF/EggWorld/AskFinishHatch`
    - `RF/Treadmill/AskSlowToggle` / `RF/Treadmill/AskSlowToggleSet` (Slow toggle unthrottling)
    - `RE/GuardPatrol/ForestStrike` (Client-reported guard strike remote)

---

## CRITICAL ANTI-CHEAT & METATABLE WARNING

> [!CAUTION]
> **CLIENT ANTI-CHEAT (`ReplicatedFirst.LocalScript` — `CODE BAC-75110`)**:
>
> 1. **DO NOT HOOK `__namecall` OR `__index`**:
>    Hooking `__namecall` or `__index` on `getrawmetatable(game)` triggers metatable integrity checks or stalls heartbeat responses, resulting in a kick (`CODE BAC-75110`).
> 2. **LOCK ANTI-CHEAT QUEUE UPVALUES WITHOUT `table.clear`**:
>    `installAntiCheatBypass()` scans `filtergc("function", { Constants = { "gmatch", "GetFullName" } })` and sets `setrawmetatable(uv, { __newindex = function() end })` on upvalue tables without calling `table.clear(uv)`.
> 3. **NEVER ALLOW UNCAUGHT ERRORS (`LogService.MessageOut` / `ScriptContext.Error`)**:
>    `ReplicatedFirst.LocalScript` listens to `LogService.MessageOut` and `ScriptContext.Error` and reports any uncaught Lua error (`MessageType == 3`) to the server, causing an immediate `CODE BAC-75110` kick. Always wrap background loops and live MCP probes (`get-data-by-code`) in `pcall` / `xpcall`.
> 4. **PRESERVE SERVER-REPLICATED `Humanoid`**:
>    Do not destroy and replace `Character.Humanoid` with a client clone during normal operation. Keeping the server-replicated `Humanoid` intact ensures `Humanoid:MoveTo()` and `SlowToggleController` work natively without desync or custom instance attributes.

---

## Decompiled Anticheat Reference

When verifying detection vectors, thresholds, or remote telemetry, inspect the decompiled game anticheat dump located at [`anticheat_dump/StealAnEgg/`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg):

- **Movement & Physics Validation Engine**: [`Hidden/nil_Runtime.lua`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg/Hidden/nil_Runtime.lua)
  - `createEvidence()` tracks `Speed`, `Teleport`, and `Flight` counters.
  - `createVerticalSegmentDecision()` models vertical trajectory based on `JumpPower`, `JumpHeight`, `Gravity`, and `AllowedDistance`.
- **Surface & Boundary Checks**: [`Hidden/nil_Surface.lua`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg/Hidden/nil_Surface.lua) and [`Hidden/nil_Validate.lua`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg/Hidden/nil_Validate.lua)
  - Validates ground raycast support (`IsStrictlySupported`, `Bind`) and finite numeric arguments.
- **Obby Anti-Teleport Controller**: [`ReplicatedStorage.Controllers.Game.ObbyAntiTPClientController.lua`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg/ReplicatedStorage.Controllers.Game.ObbyAntiTPClientController.lua)
  - Tracks `WalkSpeed`, `JumpPower`, `PlatformStand`, `Velocity`, and `Heartbeat` ticks; checks `Workspace:GetAttribute("AnticheatSuspendedRegion")`.
- **Virtualized Security Handlers**: [`luraph_obfuscated/`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg/luraph_obfuscated)
  - Contains 8 VM-flattened modules (`Exchange.lua`, `Blend.lua`, `Token.lua`, `ContentCatalog.lua`, `PhaseGate.lua`, `Playback.lua`, `Restore.lua`, `RigDriver.lua`) in `.lua` (UTF-8), `.bytecode.lua`, and `.luau.bin`.
- **Remote Telemetry Catalog**: [`_remotes.txt`](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/anticheat_dump/StealAnEgg/_remotes.txt)
  - Full inventory of all 363 remotes including `RigSync/*`, `IdleRescue/*`, and `Telemetry/*`.

---

## Core Automation Mechanics

### 1. Movement & Steal Methods
- **Movement Modes**:
  - **Legit (Server-Validated)**: Natural pathfinding movement using `PathfindingService` and `Humanoid:MoveTo` with unthrottled natural progression speed, dynamic pacing, string-pulling smoothing, and corridor gateway alignment.
  - **Ragdoll Bypass (Fast Tween)**: Exploits anti-cheat suspension during guard-induced ragdoll states to rapidly tween directly to target eggs and relocate them safely.
- **Ragdoll Bypass & Anti-Cheat Suspension**:
  - Server movement anticheat (`RigSync/CorrectionBegan` / `RigSync/AskRigWipe`) temporarily suspends position enforcement when the character is knocked down or ragdolled (`RagdollModule.IsRagdolled` or `RagdollEndTime` active).
  - The script provokes the closest Forest guard by briefly interacting with a nearby Forest egg, gets ragdolled, drops the trigger egg, and executes a high-speed noclip tween directly to the target egg.
- **Mother Area Isolation & Forest Nest Relocation**:
  - Biome guards/mothers (`ForestGuardRuntime`, etc.) only register and retrieve eggs within their designated area footprint (`_isOwnedForestRecord`, `IsWithinFootprint`).
  - When an outer egg (Volcano, Dark, Cosmic, etc.) is brought into another area, its mother cannot leave her area boundary to retrieve it.
  - After picking up the target egg, the script relocates it to the closest nest from the safe zone (Forest nest at `X ≈ 605, Z ≈ -326.5`), outside the home mother's reach. From there, the short 50-stud transit through the gateway into the safe zone is completed smoothly.
- **Overhauled Legit Pathfinding Engine**:
  - **Unthrottled Natural Speed**: Unthrottles player speed via `AskSlowToggleSet(false)` (throttled every 15s) and continuously enforces the player's earned natural progression walk speed (`TreadmillUtil.SpeedPowerToWalkSpeed(Save.Peek().SpeedPower)`).
  - **Dynamic High-Speed Pacing**: Dynamically calculates waypoint reach radius as `math.clamp(walkSpeed * 0.075, 4.0, 14.0)` instead of fixed radii.
  - **Raycast Shortcut Smoothing (String-Pulling)**: Performs line-of-sight raycasts to forward waypoints, cutting out zig-zags across open ground.
  - **Gateway Corridor Alignment**: Enforces a dedicated straight corridor along `Z = -364.5` through the gateway opening (`570.0 <-> 552.5 <-> 530.0 <-> 508.0`).
  - **Multi-Vector Unstuck & Anti-Stall**: Monitors displacement over 0.35s intervals, dismounting treadmills, jumping, and applying lateral bias if stalled.

### 2. Authoritative Carry State Detection
- Always check `EggState.ReadCarryState()` (`state.IsCarrying == true`) and `EggState.CarryChanged` to determine if the player is carrying a field egg.
- Never treat equipped `Tool` instances in `LocalPlayer.Character` as carried field eggs, because players frequently hold owned inventory `AssetEgg` tools in their hand.

### 3. Plot Target Coordinates (`getPlotTargetPos`)
- Target `CenterPoint` (`X ≈ 464.7`), `GridCenter` (`X ≈ 485.4`), or `SpawnPoint` (`X ≈ 491.7`) in the unlocked front/center of the player's plot.
- Do not target `PetArea.Position` (`X ≈ 427.7`), which lies behind locked base-upgrade barrier walls (`X ≈ 436.7`) unless all plot tiers are unlocked.

### 4. Anti-Ragdoll & Player Defense
- Dedicated "Anti-Ragdoll & Defense" UI section on Main tab.
- Hooks `Ragdoll` and `RagdollJoints` modules (`Bind`, `ApplyClientRagdoll`, `TimedRagdoll`, `Ragdoll`), prevents humanoid state transition to `Physics`, `Ragdoll`, or `FallingDown`, and immediately re-enforces `GettingUp`.
- Protects Motor6D motor integrity and destroys client-side ragdoll constraints/attachments.
- Includes a standalone toggle to block mother/guard `ForestStrike` client reports. Note: when using "Ragdoll Bypass" mode, guard strikes are intentionally unblocked during the provoke phase so the character can enter ragdoll.
