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
- **Legit (Primary & Default)**:
  - Unthrottles player speed via `AskSlowToggleSet(false)` (throttled every 15s) and maintains the player's natural progression walk speed (`TreadmillUtil.SpeedPowerToWalkSpeed(Save.Peek().SpeedPower)`).
  - Computes obstacle-aware paths using `PathfindingService:CreatePath` and drives the server-replicated `Humanoid` along waypoints via `Humanoid:MoveTo(wpPos)`.
  -Note that `Humanoid:Move(dir, false)` on `Heartbeat` is overwritten by `PlayerModule.ControlModule` on `RenderStepped`; always use `Humanoid:MoveTo(wpPos)` for legit pathfinding.
  - Routes through the safe gateway (`X ≈ 553, Z ≈ -364.5`), approaches the target egg, grabs it via `EggState.CarryFieldEgg` / `AskFieldEggCarry` / `fireproximityprompt`, returns to the safe zone (`X ≈ 508, Z ≈ -364.5`) until the egg deposits into `EggInventory`, and then pathfinds into the player's own plot (`CenterPoint` / `GridCenter` / `SpawnPoint`).
- **Tween**: Linear platform-standing tween following safe gateway lane waypoints.
- **Instant Teleport**: Direct CFrame placement.
- **Glide**: Aerial high-speed flight mode traversing overhead (altitude Y ≈ 78–82) above ground-level obstacles, player traps, and guard hitboxes. Dips down to pickup elevation, secures the egg, and flies directly back through the gateway into the safezone. Configurable via `Glide Speed (studs/sec)`.
- **Nest Transport**: Collects the target egg (even from faraway biomes like Cosmic or Volcano) and immediately transports/relays the egg directly to the Forest nests situated right beside the safezone gateway (`X ≈ 595, Z ≈ -330`). Strands the distant biome mother thousands of studs behind, allowing the player to safely cross the final ~40-stud gap into the safezone.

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
