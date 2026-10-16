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
