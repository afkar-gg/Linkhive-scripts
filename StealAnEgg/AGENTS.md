# AGENTS.md

## What this is

Roblox Luau automation script hub for "Steal An Egg" (Linkhive SAE). Designed to run client-side in Roblox executor environments (such as Potassium), not standard Lua/Luau.

---

## Files

- `LH.lua` — Main monolithic automation hub (Airflow UI based). Contains anti-cheat bypass, egg database extraction, auto steal with `PathfindingService` + `Humanoid:MoveTo` legit movement, safe gateway routing, guard strike blocking, auto place on plot, and auto hatch.

---

## UI source of truth (remote-fetched modules)

`LH.lua` builds **no** UI of its own. Every hand-made interface surface was extracted into a standalone module and is fetched at runtime (`HttpGet → disk cache → loadstring → call`), exactly like Airflow-UI's `Source.luau`. The canonical, editable source is:

```
1linkhive/StealAnEgg/ui/
├── Linkhive_UI.luau           palette `C` + drawing primitives
├── Linkhive_Overlays.luau     Notify / Banner / RiskBadge / Splash
├── Linkhive_Dock.luau         floating Speed / Lock dock
├── Linkhive_StealPanel.luau   Steal Panel tool window + compat chrome
├── Linkhive_AntiGuard.luau    Anti-Guard floating pill
└── Linkhive_ESP.luau          espModule primitives + world tags
```

The hub only *names and loads* them, via `LH_UI_BASE` + `LH_UI_FILES` (near the top of `LH.lua`, ~L205) and `lib.LoadUI(name, ctx)`. `LH_UI_BASE` points at the raw URL of the **`afkar-gg/lhui`** repo (`https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/`), where these six files are hosted; `lib.LoadUI` fetches, caches and loads them at runtime. The `ui/` files above are the working source; `lhui` is the published mirror the runtime actually fetches, so **both must be updated** for a change to take effect in-game.

**Every AI agent / assistant must treat `ui/*.luau` as the source of truth and keep all references in sync.** When you change a UI behaviour:

1. Edit the module file in `ui/` — never re-inline UI into `LH.lua`, and never "fix" a UI bug only inside the hub (it has no UI body left).
2. Keep the module's `ctx` contract, the hub call site that builds its ctx (`uiCtx`, `espCtx`, `stealPanelCtx`, `antiGuardUiCtx`, the Overlays / Dock ctxs), this file, and `LH.comments.md` all consistent.
3. Adding or renaming a module is a three-point edit: the file in `ui/`, the `LH_UI_FILES` entry, and the matching `loadUI(...)` call site.
4. Every module stays `return function(ctx) -> table`; dependencies arrive only through `ctx` (a module runs in a different chunk and cannot see hub locals).
5. Preserve the `--!mv:omit` directives on extracted functions.
6. Re-verify with `luau-compile --binary` (exit 0) on the module and on `LH.lua`, plus the adapter smoke test.
7. Publish the change to **`afkar-gg/lhui`** (`ui/*.luau` on `main`) — the runtime fetches from there, so an edit that only lands in this repo does nothing in-game. Keep the two copies byte-identical.

Three traps that have each already cost a debugging session:

- **The stale-interface sweep must run *before* the hub creates its own `ScreenGui`.** It matches leftovers **by name** (`LinkhiveGui`), so running it after `gui` is parented finds `gui` itself and destroys it. `Instance:Destroy()` leaves `Parent` non-nil on the dead instance and children reparent into it happily, so the Dock, Overlays, Steal Panel, Anti-Guard pill and ESP tags all get built into an invisible subtree with no error. Only the Airflow window survives, because it owns a separate `ScreenGui`.
- **A module chunk inherits only `workspace`, `game`, `Enum` and `Instance`.** Bare service globals (`RunService`, `ReplicatedStorage`, `TweenService`, …) are `nil` inside `ui/*.luau`, and the failure is usually swallowed by a surrounding `pcall`, leaving a panel that renders but stays empty. Always bind `local X = (ctx.services and ctx.services.X) or game:GetService("X")`.
- **Airflow's `h:Toggle` is overridden by `fastToggle`.** The stock one tweens the window-wide `UIScale` (0.4 s open / 0.2 s close), which invalidates layout for the whole ~166-control subtree every frame. `fastToggle` only flips `Root.Visible` and fades `Shadow`. Keep Airflow's `_introDone` guard when touching it.

Full details, per-module contracts and line anchors live in [`LH.comments.md`](LH.comments.md) (see its *Source of truth* and *UI modules* sections).

---

## MoonVeil VM policy (`fox` vs `skid`)

`LH.lua` is compiled with MoonVeil at the project default, which is the
heavy **`fox`** VM. Only the code that *is* the product keeps `fox`; everything else
carries an explicit `--!mv:vm skid` comment directive and is virtualised by the
lighter `skid` architecture. `skid` is still protected — `fox` is just stronger.

- **`fox` (no directive):** the delivery engine (analyzer, tuning, hop pacing, line
  drop, carry plan), the Instant-TP engine and steal loop — including the standalone
  *Instant Steal* route (decoy, `runToEgg`, `goToTreadmill`) that the Delivery Method
  dropdown adds as a fourth mode — the remote-protocol layer
  (`invokeRemote` / `onRemote` / `dispatch*`), the Dr Scramble / secret cave /
  drone-hunt / lab trade-in family, the anticheat bypass (anti-AFK, teleport-upvalue
  patching, invisibility rig, anti-ragdoll, trap disabling, prompt watcher,
  guard-wall navigation, aura combat), and the Anti-Guard carry profiles + disguise.
- **`skid`:** the Airflow adapter, config / persistence, formatting helpers,
  save-data accessors, place / hatch / equip / sell / fuse / favorite automation,
  treadmill, auto-buy workers, server hop, optimizer, overlay, and card rendering.

Rules:

1. A directive must sit **directly above** a `local function NAME(` / `function NAME(`
   declaration. It cannot attach to `x = function(...)`, and it must **never** go
   above a colon method (`function T:M()`) — the plaintext emission loses `self`.
   Functions declared as anonymous assignments therefore stay on `fox`.
2. Do not blanket-add `fox` back, and do not delete the `skid` directives: the
   split is deliberate.
3. The pass is reproducible — `python random/mv_skid_pass.py apply` (dry-run first)
   re-derives the directives from the `FOX` line set at the top of that script;
   `python random/mv_skid_comments.py apply` re-resolves `LH.comments.md`'s
   line anchors afterwards (inserting lines shifts them).
4. The six `ui/*.luau` modules stay on `--!mv:omit` (plaintext) on purpose — they are
   UI/hot-loop code. Preserve those directives.
5. `LinkHive.lua` has no `MV_OMIT` closures. Per-frame `Heartbeat` / `PreSimulation` /
   `RenderStepped` callbacks are named `--!mv:vm skid` local functions (`healBeat`,
   `stepBeat`, `guardBeat`, ...). A plaintext closure that calls a virtualized local hits the
   MoonVeil upvalue-patch miss (`attempt to index nil with number` on every frame), so do not
   re-add `MV_OMIT(function ...)` around callbacks that touch hub locals.
6. `LinkHive_Centurion.lua` is generated from `LinkHive.lua`: the MoonVeil shim becomes the
   `CTN_` shim and every `--!mv:vm skid` local function becomes `local f = CTN_JIT(function ... end)`
   (`local f; f = CTN_JIT(...)` when recursive, plain when nested in another wrapped function).
   Edit `LinkHive.lua` first, then regenerate; never hand-edit the Centurion copy.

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
