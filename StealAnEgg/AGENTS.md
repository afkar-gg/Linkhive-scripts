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

- **Airflow dropdown rows are built lazily.** The loader in `LinkHive.lua` patches Airflow's minified source so option rows are created on first open (a MultiDropdown with 263 options cost ~0.5 s and ~1.5k instances at startup, now none). The patterns match the current minified names and the patch is skipped unless both anchors match; if an Airflow update changes them, startup silently goes back to eager rows.

Full details, per-module contracts and line anchors live in [`LH.comments.md`](LH.comments.md) (see its *Source of truth* and *UI modules* sections).

---

## Obfuscator placement policy (`omit` / `skid` / `fox`)

`LinkHive.lua` is compiled with MoonVeil; `LinkHive_Centurion.lua` is generated from it. Three tiers:

- **Plaintext (`--!mv:omit` or `MV_OMIT(function ... end)`; Centurion `CTN_NO_VIRTUALIZE`)** - everything that runs
  per frame or in a frame-wait loop, plus everything those call: every `Heartbeat` / `PreSimulation` /
  `RenderStepped` / `BindToRenderStep` callback, the steal / chase / grab / carry / instant-TP / delivery engine,
  anti-ragdoll, invisibility, heal / shield / speed-boost, combat, the optimizer, the Halloween movement helpers, the
  steal scheduler task and the whole Airflow adapter (`lib:CreateWindow`, `Section:Create*`, `Tab:CreateSection`,
  `makeMainWindow`, the config / dock builders). VM dispatch on these made Auto Steal and the toggles stutter.
- **`skid` (`--!mv:vm skid`; Centurion `CTN_JIT`)** - cold helpers: server hop, webhooks, save-data accessors, formatting.
  The Default-tab workers (place / hatch / sell / fuse / favorite / treadmill) are plaintext too: the virtualized
  auto-place loop froze the game in the obfuscated build.
- **Default (`fox`)** - the rest of the root chunk and anonymous closures that nothing hot reaches.

Rules:

1. A directive must sit **directly above** a `local function NAME(` / `function NAME(` declaration. Anything else
   (`x = function`, `local x = function`, anonymous callbacks) uses the call form `MV_OMIT(function ... end)`. Colon and
   dot methods (`function T:M()`, `function T.M()`) are rewritten as `T.M = MV_OMIT(function(self, ...) ... end)`;
   a directive above a method loses `self`.
2. **The plaintext set must be closed under calls.** A plaintext function that calls a still-virtualized *local*
   function hits the MoonVeil upvalue-patch miss (`attempt to index nil with number` / `attempt to call a nil value`
   every frame). When you mark a function plaintext, mark every local function it references (directly or through
   nested closures) too. Virtualized code calling plaintext is fine. A function nested in a plaintext function carries
   no directive of its own.
3. Do not add `MV_OMIT` / `--!mv:vm` to anything new without checking rule 2. The AST check used for this pass
   (`luau-ast` -> function table -> reference closure) found 0 violations; redo it after large edits.
   A plaintext function must also never call a local that is forward-declared (`local f` / `local f = nil`) and assigned later;
   the upvalue is patched when the closure is created and stays nil. Hold such late-bound functions in a table slot
   (`hooks.f = MV_OMIT(function ... end)`, called as `hooks.f()`).
4. The six `ui/*.luau` modules stay on `--!mv:omit` (plaintext) on purpose.
5. `LinkHive_Centurion.lua` is generated from `LinkHive.lua` and must never be hand-edited: the MoonVeil shim becomes the
   `CTN_` shim, `--!mv:vm skid` local functions become `local f = CTN_JIT(function ... end)`, `--!mv:omit` and
   `MV_OMIT(function ... end)` become `CTN_NO_VIRTUALIZE(function ... end)` (`local f; f = ...` when recursive).
   Centurion forbids macros inside a `CTN_NO_VIRTUALIZE` body, so anything nested in a wrapped function stays unwrapped.
6. Inside a plaintext function never define a method with a `function X.Y()` statement if its body reads an upvalue of
   that plaintext function. MoonVeil patches upvalues in function expressions and `local function`, but leaves them
   unpatched inside nested `function X.Y` statements, so they resolve to a nil global (`Tab` in `makeMainWindow`
   built metatable-less tabs and `defaultTab:CreateSection` threw `attempt to call a nil value`; `setStored` in the
   `Set` methods of Input, MultiDropdown and State had the same miss). Write `X.Y = function(...) ... end` instead.
   `lh_tiers.py check` reports it, plus skid or explicit-omit directives nested inside a plaintext function.

### Agent protocol for `LinkHive.lua` (read first, update after)

Every AI agent that touches `LinkHive.lua` or `LinkHive_Centurion.lua` must follow this, in this order:

1. **Read** this whole section before editing. Do not read the 25k-line file whole; locate code by symbol.
2. **Place every new or moved function deliberately.** Anything that runs per frame, in a frame-wait loop, or is called
   by such code is plaintext (`--!mv:omit` / `MV_OMIT`). Cold one-shot helpers are `--!mv:vm skid`. Never leave a hot
   function undirected: the default tier is the full VM and is what made Auto Steal stutter.
3. **Check the invariant** (rule 2) after every edit that adds, renames, moves or re-tiers a function:
   ```bash
   python 1linkhive/StealAnEgg/tools/lh_tiers.py check
   ```
   It must print `OK`. Fix every listed line by marking the callee plaintext too, never by un-marking the caller
   unless the caller is genuinely cold.
4. **Regenerate Centurion in the same commit** as any `LinkHive.lua` change, even a one-line string edit:
   ```bash
   python 1linkhive/StealAnEgg/tools/lh_tiers.py centurion
   ```
   Commit `LinkHive.lua` and `LinkHive_Centurion.lua` together; a commit that changes only one of them is a bug
   (`c993c6f` shipped a source edit without the resync).
5. **Verify**: `luau-compile --binary` on both files and `node tests/run_test.js` on both; output must match.
6. **Update the docs you changed the truth of.** If you change the tiering policy, the rules above, the tools, or move
   a whole subsystem between tiers, edit this section in the same commit. Keep it short and factual; no changelog.
   To name the function behind an obfuscated-only error, run `python 1linkhive/StealAnEgg/tools/lh_tag.py <build> <tagged>`,
   execute the tagged copy and read the `[LIFT n]` id in the console; `lh_tag.py <build> --show n` prints that function.
   An unresolved upvalue shows up there as a bare global name in the body (the `Tab`/`setStored` miss).
7. Graphify cannot map this file: its Lua grammar rejects Luau (`+=`, `continue`, type annotations) and extracts about
   10% of the functions. Use `tools/lh_tiers.py` (backed by `luau-ast`) for call-graph questions. If you want a graphify
   view, export the `luau-ast` call graph to a graphify extraction JSON instead of pointing graphify at the `.lua`.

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
