# Steal An Egg — Hub Fixes & Step Tracker

## Overview
This document tracks the execution steps for refactoring, fixing, and verifying `1linkhive/StealAnEgg/LH.lua`.

---

## Step 1: UI Creation Stagger & Startup Lag Optimization
- [x] Remove `BUILTIN_UPDATES` and `UPDATES_CACHE` from `LH.lua`. Always fetch directly from `UPDATES_URL` via `game:HttpGet(UPDATES_URL)` without cache.
- [x] Optimize UI construction loop in `lib:Finalize`:
  - Open window (`main:SetOpen(true)`) and select initial tab immediately.
  - Prioritize building the first tab (`defaultTab` / Farm / Main) sections and initial controls first so the UI is visible and interactive right away.
  - Build remaining sections with staggered yields (`task.wait(0.01)` or `task.wait()`), restoring the visual progressive pop-in from 2-3 commits ago without freezing the Roblox main thread.

## Step 2: Developer Icons & Steal Panel Fixes
- [x] In `Developer` tab:
  - Fix `Linkhive.lol` developer icon to reliably display `AIRFLOW_ICON` (`rbxassetid://95796400321273`) with proper untinting (`Color3.fromRGB(255, 255, 255)`), ensuring ImageLabel assignment and sizing.
  - Update `afkar.lol` avatar to `rbxassetid://77873955243924`.
- [x] Fix Steal Panel not appearing:
  - Verify and update `1linkhive/StealAnEgg/ui/Linkhive_StealPanel.luau` so `openStealPanel(true)` forcefully shows `win.frame` and exports `saeApi.OpenStealPanel`.
  - Fix toggle hookup in `LH.lua` to store handle and call `saeApi.OpenStealPanel`.
  - Synchronize and push `Linkhive_StealPanel.luau` and `Linkhive_Updates.luau` to `afkar-gg/lhui` repository so remote runtime fetches match local files.
  - Clean up `LinkhiveGui` on script start.

## Step 3: Event Tab Verification & Real Remotes Integration
- [x] Replace placeholder Event Shop options with confirmed items from `ReplicatedStorage.Data.RaceRally`:
  - `MutationToken`, `CashBooster`, `SpeedBoost`, `TreadmillBoost`, `RacingBat`.
- [x] Wire Event Shop purchase to `networking["RF/RaceRally/AskBuy"]`.
- [x] Update Rally Area search to look for `RaceRallyPortal` and `PromptAnchor.Prompt`.

## Step 4: Renaming, Markdown Reference Updates & Git Push
- [x] Remove obsolete `1linkhive/StealAnEgg/LH.lua`.
- [x] Rename `LH_SourcesHub.lua` -> `LH.lua`.
- [x] Rename `LH_SourcesHub.comments.md` -> `LH.comments.md`.
- [x] Update documentation references in `AGENTS.md`, `RALLY_EVENT_STEPS.md`, `LH.comments.md`, and `ui/` headers.
- [x] Commit and push inside `afkar-gg/lhui`.
- [x] Commit and push inside `1linkhive` submodule.
- [x] Stage submodule bump and commit in parent repo, push parent repo.

## Step 5: Steal Panel, UI Lag, Rally Detection, Toggle Reveal
- [x] **Steal Panel never showed** — see `ARRANGEMENTS_RUNBOOK.md` §3A. Three
  causes: the stale-interface sweep destroyed the hub's own `ScreenGui` (moved
  before `gui` is created); `LoadUI` memoisation cached the module against an
  empty ctx (`lib.stealPanelCtx = false` + a guard in `newToolWindowImpl`); and
  `RunService` / `ReplicatedStorage` were nil inside the module chunk (bound to
  locals in `ui/Linkhive_StealPanel.luau`).
- [x] **Main UI lag on minimise/expand** — Airflow's `h:Toggle` tweens the
  window-wide `UIScale`; replaced with `fastToggle` (visibility + Shadow fade).
- [x] **Rally race detection** — the Events scheduler gates on
  `RaceRallyRunning` / `RaceTrack.RacePhase` / `LocalPlayer.RaceId` instead of
  flying blind; joining goes through the `RaceRallyPortal` ProximityPrompt.
- [x] **`UI_BUILD_DELAY` on toggles** — `h._refreshSubs` staggers the
  sub-control reveal instead of flipping them all visible in one layout pass.
- [x] `LH.lua` keeps only `--!mv:*` comments; the prose moved to
  `LH.comments.md` and all 106 hub + 18 module anchors were re-resolved
  (`random/mv_skid_comments.py`, 0 guesses, idempotent).
- [x] Tests: `tests/run_test.js` clean (11 tabs / 166 entries / 0 hidden sidebar
  buttons); `tests/gui_cleanup_order.luau` 7 PASS; `tests/ui_modules_smoke.luau`
  21 PASS. `tests/adapter_smoke.luau` now **loads** (the generator prepends the
  MoonVeil shim block); its 3 remaining FAILs and the `RunHandle` mock error
  pre-date this change and reproduce identically on the previous revision.

## Step 6: Git Push (submodule first, then parent pointer)
- [x] Commit and push inside the `1linkhive` submodule (`c34d0f7..a3f8cd2`).
- [x] Stage the submodule bump and commit in the parent repo, then push.
  The parent had diverged (remote `bb189ca` bumped the pointer to `c34d0f7`),
  so the two local commits were rebased onto it first — clean, no conflicts —
  and the pointer ended at `a3f8cd2` (`bb189ca..bf2c457`).

## Step 7: Steal Panel mount, rally lap, window animation, startup cost

Live-verified against `roblox-mcp` (place `107778070777162`). Details and line
anchors live in `LH.comments.md` → *Startup cost, window toggle, Steal Panel mount
and the rally lap*.

- [x] **Steal Panel never appeared — real root cause found.** `stealPanelCtx` passed
  `gui = gui`, but that local belongs to the loader `do` block, which closes at
  line 1326; everything after it read the global `gui` = `nil`, so
  `newToolWindow`'s `Instance.new("Frame", gui)` produced an orphan frame. The
  module itself was always fine (it returned both exports), which is why the mock
  suite passed and why executing the raw `Linkhive_StealPanel.luau` by hand changed
  nothing. Now `gui = lib.Gui`. Live: `LinkhiveSteal` present under `LinkhiveGui`,
  visible, 3592 descendants. **No `ui/*.luau` change was needed — no `lhui` push.**
- [x] **Auto Rally flew back and forth.** `ClaimMovement(owner)` returns `true` when
  the owner is *already* that owner, so every scheduler tick (re-woken by other
  workers' `Wake()` ~0.35s apart, or 5s idle) re-claimed movement, bumped
  `rallyGen`, cancelled the lap in flight and restarted it at checkpoint 1. One lap
  now runs at a time (`rallyRun`), a finished/failed lap sets a short cooldown, and
  an unreachable checkpoint breaks the loop instead of racing through the rest.
  The join flight got the same `joinRun` guard.
- [x] **Minimise / expand now animates.** `fastToggle` previously only flipped
  `Root.Visible` (no animation at all). Airflow's native `h:Toggle` tweens the
  window-wide `UIScale` — the hitch — so the replacement animates **Position only**
  (36px slide) plus the `Shadow` ImageLabel. No size changes, so no layout is
  invalidated. In-flight tweens are cancelled per toggle and the home position is
  re-captured on close. Live: 37.9ms avg frame vs 39.9ms idle → no measurable cost;
  positions observed 0 → 36 (hidden) → 11 → 0 (visible).
- [x] **Startup cost.** Three changes: (1) the Airflow library and the six UI
  modules are now prefetched **concurrently** instead of serially
  (`game:HttpGet` yields; in-client 6 modules 2.42s → 0.41s); (2) the UI build
  yields on a **frame budget** instead of `task.wait(0.01)` after every single
  element — `Finalize`'s primary pass 5.73s → 4.27s, remaining sections 4.80s →
  3.20s, pending-tab pass 0.85s → 0.00s; (3) the Updates changelog fetch moved off
  the synchronous path. End-to-end, same harness back-to-back: **13.30s → 11.36s**.
- [x] Gates: `luau-compile` exit 0; hub mock 11 tabs / 166 entries / 0 hidden
  sidebar buttons / `ScrollBarThickness=4`; `ui_modules_smoke` 0 failures;
  `gui_cleanup_order` 0 failures; `--!mv:vm skid` directives 223 before and after
  with 0 misplaced; every new `LH.comments.md` anchor machine-checked against the
  source (0 mismatches). `LH.lua` again carries **zero** prose comments.

> [!WARNING]
> `random/mv_skid_pass.py` and `random/resync_mv_fox.py` are **stale**: their `FOX`
> set is still keyed to the pre-rename ~26k-line `LH_SourcesHub.lua` (it contains
> line numbers up to 26261 against a 21k-line file), so `resync_mv_fox.py` aborts
> with "FOX entries with no HEAD declaration" and `mv_skid_pass.py apply` must
> **not** be run — it would rewrite the directive set incorrectly. The directives
> actually in `LH.lua` are correct; verify them with a placement audit (every
> `--!mv:vm skid` must sit directly above a `local function` / `function name(`)
> rather than with that pass.

