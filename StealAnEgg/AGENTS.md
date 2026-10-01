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

## Core Automation Mechanics

### 1. Movement & Steal Methods
- **Server Validation & Elimination of CFrame Exploits**:
  - The game server enforces strict authoritative movement validation. Direct CFrame translation (`Instant Teleport`), ungrounded `PlatformStand` interpolation (`Tween` / `Glide`), and long-distance carrying relocations (`Nest Transport`) trigger server-side "invalid move" detections that immediately kill the player (`Humanoid.Health = 0`).
  - All synthetic CFrame manipulation methods have been removed. Automation exclusively uses the server-validated **Legit** pathfinding engine.
- **Overhauled Legit Pathfinding Engine**:
  - **Unthrottled Natural Speed**: Unthrottles player speed via `AskSlowToggleSet(false)` (throttled every 15s) and continuously enforces the player's earned natural progression walk speed (`TreadmillUtil.SpeedPowerToWalkSpeed(Save.Peek().SpeedPower)`).
  - **Dynamic High-Speed Pacing**: Dynamically calculates waypoint reach radius as `math.clamp(walkSpeed * 0.075, 4.0, 14.0)` instead of fixed radii. At high treadmill walk speeds (100–300+ studs/s), the character transitions smoothly between waypoints without decelerating, overshooting, or orbiting in circles.
  - **Raycast Shortcut Smoothing (String-Pulling)**: Performs line-of-sight raycasts to forward waypoints (e.g. `i+2` and `i+1`), cutting out robotic 90-degree zig-zags and taking human-like straight paths across open ground while still steering around solid colliders.
  - **Gateway Corridor Alignment**: Enforces a dedicated 4-checkpoint straight corridor along `Z = -364.5` through the gateway opening (`570.0 <-> 552.5 <-> 530.0 <-> 508.0`), eliminating snagging or scraping against the gateway frame walls.
  - **Multi-Vector Unstuck & Anti-Stall**: Continuously monitors displacement over 0.35s intervals. If stalled (< 1.2 studs), the engine dismounts any treadmill (`escapeTreadmill()`), triggers a jump, and applies a lateral perpendicular steering bias to step around posts and rocks. If stalled for > 1.2s, it automatically advances or recalculates the path.
  - **Reactivity & Aborts**: Automatically halts transit and yields control immediately if the target egg is taken, dropped, or if the night cycle reset triggers.

### 2. Authoritative Carry State Detection
- Always check `EggState.ReadCarryState()` (`state.IsCarrying == true`) and `EggState.CarryChanged` to determine if the player is carrying a field egg.
- Never treat equipped `Tool` instances in `LocalPlayer.Character` as carried field eggs, because players frequently hold owned inventory `AssetEgg` tools in their hand.

### 3. Plot Target Coordinates (`getPlotTargetPos`)
- Target `CenterPoint` (`X ≈ 464.7`), `GridCenter` (`X ≈ 485.4`), or `SpawnPoint` (`X ≈ 491.7`) in the unlocked front/center of the player's plot.
- Do not target `PetArea.Position` (`X ≈ 427.7`), which lies behind locked base-upgrade barrier walls (`X ≈ 436.7`) unless all plot tiers are unlocked.

### 4. Guard Avoidance & Recovery
- When `GuardAvoidance` is enabled, `Remotes.GuardPatrol.ForestStrike` is replaced with a no-op `{ FireServer = function() end }` while Auto Steal is active, preventing forest guards from client-striking the player.
- If a carried egg is dropped in the arena before reaching the safe zone, `routeToLegit` and `returnCarriedEggToPlot` immediately attempt to re-grab the same `Uid` and abort the return trip if lost so the main loop can re-acquire the egg without walking empty-handed to the plot.

### 5. Anti-Ragdoll & Player Defense
- Dedicated "Anti-Ragdoll & Defense" UI section on Main tab.
- Hooks `Ragdoll` and `RagdollJoints` modules (`Bind`, `ApplyClientRagdoll`, `TimedRagdoll`, `Ragdoll`), prevents humanoid state transition to `Physics`, `Ragdoll`, or `FallingDown`, and immediately re-enforces `GettingUp`.
- Protects Motor6D motor integrity and destroys client-side ragdoll constraints/attachments.
- Includes a standalone toggle to block mother/guard `ForestStrike` client reports.
