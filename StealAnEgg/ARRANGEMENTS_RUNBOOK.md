# Steal An Egg — LH.lua Arrangements & Fix Runbook

## Overview
This runbook documents the exact root causes, research findings, and step-by-step implementation plan for `1linkhive/StealAnEgg/LH.lua` and its extracted UI modules.

---

## 1. Root Cause Analysis

### A. Obfuscated Freeze (20s) & "attempt to index nil with a number" in `25ms_obf (3).lua`
1. **20-Second Screen Freeze**:
   - `fetchRemoteSource` / `fetchRemoteModule` runs compile-time `validate` closures that call `pcall(ls, text)` on both cached and downloaded files for all 6 external modules (~250 KB total) plus the ~50 KB Airflow library.
   - Under MoonVeil's default heavy `fox` VM, interpreting nested `pcall`/`loadstring` on massive Luau chunks introduces extreme bytecode interpretation latency (~20 seconds of main thread freeze).
2. **"attempt to index nil with a number"**:
   - Under MoonVeil, string table accesses and upvalues are transformed into numeric indices (e.g. `t[0x123]`).
   - The repository's `mv_skid_pass.py` line numbers were mapped against the legacy `LH_SourcesHub.lua` (which had 26,000+ lines). In the current 20,971-line `LH.lua`, `--!mv:vm skid` directives were placed on mismatched functions.
   - When a `fox` VM closure captures upvalues from a `skid` VM closure (or vice versa), the upvalue register structures mismatch and evaluate to `nil`, resulting in `nil[num]` (`attempt to index nil with a number`).
3. **External Scripts (Steal Panel) Not Loading**:
   - `lib.LoadUI("StealPanel", stealPanelCtx)` is called at line 17,441.
   - Because the script crashes with `attempt to index nil with a number` before line 17,441, the Steal Panel initialization was never reached. The Airflow UI was already shown (created at line 1,291), so Airflow appeared to work while external modules failed to load.

### B. Auto Race Tweening Outside the Map
1. **Wrong Race Track Discovery**:
   - `findRallyArea()` searched for `RaceRallyPortal`, `Track`, etc., returning `RaceRallyPortal` located at the main lobby (`X ≈ 500, Z ≈ -350`).
   - The actual race track in `Workspace` is named `RaceTrack` (`Workspace.RaceTrack`), located at `(-3399.7, 191.4, 9566.1)`.
2. **Missing Checkpoint Detection**:
   - `getCheckpoints()` looked for a folder named `Checkpoints` or `Gates`.
   - `Workspace.RaceTrack` actually uses `AttachmentTrack` with attachments `1..76` (`AttachmentTrack["1"]`, `AttachmentTrack["2"]`, etc.) defining the race spline.
   - Since 0 checkpoints were found, the loop fell back to flying to `centerPart` of the lobby portal.
3. **Opposite Home Position Tweening (`oppositeHomePos`)**:
   - `saeApi.FlyTo` calls `flyToPoint`, which checks `oppositeHomePos`: because the player at `X = -3400` is on the opposite side of `separationLineX (552)` from the target, it flew the player to `StealHome` (the player's egg plot), completely outside the race track!

### C. Linkhive.lol Developer Icon Not Loading
- `local AIRFLOW_ICON = "rbxassetid://95796400321273"` was defined inside a local `do` block that ends at line 1,263.
- At line 20,606 (`section:CreateButton({ Name = "Linkhive.lol", Icon = AIRFLOW_ICON })`), `AIRFLOW_ICON` was completely out of scope, evaluating to `nil`.
- Meanwhile, `local AFKAR_AVATAR = "rbxassetid://77873955243924"` was declared at line 20,091 in the same `do` block as its button (line 20,618), so it was in scope and loaded successfully.

---

## 2. Step-by-Step Execution Plan

### Step 1: Fix Scope of Developer Icons
- Declare `AIRFLOW_ICON` and `AFKAR_AVATAR` at top-level module scope so all tabs and buttons access them reliably.
- Verify `Linkhive.lol` button receives `AIRFLOW_ICON` properly.

### Step 2: Fix Auto Race Engine
- Update `findRallyArea()` to detect `workspace:FindFirstChild("RaceTrack")` and `workspace.World:FindFirstChild("RaceRallyPortal")`.
- Update `getCheckpoints()` to read and sort `Workspace.RaceTrack.AttachmentTrack` attachments (`1` through `76`) by numeric order.
- Implement `saeApi.FlyDirect(pos, cancel, owner)` with `skipHome = true` so the race loop never invokes `oppositeHomePos` or flies to the egg plot.
- When `localPlayer:GetAttribute("RaceId") ~= nil`, seamlessly steer or fly through track attachment points.

### Step 3: Fix Obfuscation Freeze & Cross-VM Nil Indexing
- Wrap module loader compilation and `loadstring` in `MV_OMIT(function(...) ... end)` call-style macros so Luau parses and runs them natively in plaintext without VM overhead.
- Ensure all startup UI glue (`fetchRemoteSource`, `fetchRemoteModule`, `loadUI`) runs under `MV_OMIT` or consistent `skid` VM.
- Add standard MoonVeil development shim (`if not MV_OBFUSCATED then ... end`) at the top of `LH.lua`.

### Step 4: External Scripts & Macro Removal
- In `Linkhive_StealPanel.luau` and `LH.lua`, remove all macros and macro references from the UI as it is intended to be open-sourced.
- Remove redundant comments from external scripts and ensure any AI rules or operational constraints are documented in `AGENTS.md`.

### Step 5: Verification & Verification Gates
- Run syntax and mock checks locally.
- Validate via `roblox-executor-mcp` read-only queries on the live client.
- Commit and push to git (`1linkhive` submodule first, then parent pointer).

---

## 3. Root Cause Analysis — Steal Panel, UI lag, rally detection, toggle reveal

### A. The Steal Panel never appeared (three compounding causes)

1. **The stale-interface sweep destroyed the hub's own `ScreenGui` (primary).**
   The sweep that clears a previous run's leftovers matched `"LinkhiveGui"` **by
   name** and ran *after* `gui` had already been created and parented. It therefore
   found `gui` itself and called `Destroy()` on it. Roblox `Destroy()` leaves
   `Parent` non-nil on the destroyed instance and lets children reparent into it,
   so every subsequent `Instance.new(...)` + `Parent = gui` **silently succeeded
   into a dead subtree** — the Dock, Overlays, Steal Panel, Anti-Guard pill and ESP
   tags were all built and none of them ever rendered. The Airflow window survived
   because it owns a separate `ScreenGui`. Fixed by moving the sweep **before**
   `gui` is created.
2. **`LoadUI` memoises per name.** `lib.NewToolWindow` could call
   `lib.LoadUI("StealPanel", …)` before the real ctx existed, caching the module
   built against an empty table forever. `lib.stealPanelCtx = false` is now
   published up front and `newToolWindowImpl` returns `nil` until it is a table.
3. **Bare service globals are nil inside a module chunk.** `ui/*.luau` modules run
   in their own chunk, which inherits only `workspace`, `game`, `Enum` and
   `Instance`. `Linkhive_StealPanel.luau` used bare `RunService` and
   `ReplicatedStorage`, so `refreshRecords` and `buildEggStyle` threw inside their
   `pcall` wrappers — the panel was visible but permanently empty. Both are now
   bound to locals via `ctx.services.X or game:GetService("X")`.

### B. Main UI stuttered when minimising / expanding
Airflow's `h:Toggle` tweens the **window-wide `UIScale`** (`self.Scale`) for 0.4 s
on open and 0.2 s on close. A changing `UIScale` invalidates layout for the entire
subtree every frame, and this window carries ~166 controls across 11 tabs. Replaced
with `fastToggle`, which only flips `Root.Visible` and fades `Shadow` (an
`ImageLabel`, so it costs no layout); the `UIScale` is left to Airflow's own
`_fitToScreen`.

### C. The Events tab flew into the race map with no event running
The rally scheduler had no gate on real game state, so it navigated to whatever
`findRallyArea()` returned. It now reads the game's own attribute schema —
`workspace.RaceRallyRunning`, `workspace.RaceTrack.RacePhase`,
`LocalPlayer.RaceId` (`ReplicatedStorage.Data.RaceRally` defines the first two) —
and bails with *"Waiting for a rally event to start"* while nothing is live.
Joining is restricted to the `RaceRallyPortal` `ProximityPrompt`, which only exists
while the join window is open, and track navigation only starts once `RaceId` is
set by the server.

### D. Toggles that own sub-UI hitched on enable
Flipping every sub-control `Visible` at once forces one large layout pass on the
parent `ScrollingFrame` — the hitch felt with ESP, auto sell, auto fuse and
friends. `h._refreshSubs` now reveals them staggered, one
`task.wait(UI_BUILD_DELAY)` per row, re-reading the toggle's value each step so
switching it back off mid-reveal stops cleanly.

