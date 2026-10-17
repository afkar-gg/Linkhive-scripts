# LH.lua obfuscated build — freeze & frame-drop diagnosis + optimizations

**Subject:** `1linkhive/StealAnEgg/LH.lua` frozen ~20 s on execute (obfuscated `25ms_obf (4).lua`) and frame-dropping during gameplay/automation, while the source build is smooth.
**Obfuscator:** MoonVeil 2.1.0
**Date:** 2026-10-17

---

## 1. What the obfuscated file actually is

`25ms_obf (4).lua` = **2,291,787 bytes on one code line** (line 2). Structure, measured by direct inspection:

| Metric | Value |
|---|---|
| Total chars | 2,291,787 |
| VM-flattened closures (`function(k) return function(...) ... end end`) | **699** |
| `while true do` dispatch loops (CFF state machines) | 369 |
| `repeat … until false` blocks | 363 |
| String literals | 1,650 |
| Largest single string literal (encrypted payload) | **783,264 chars** |
| `k:Un` / `k:Sn` lazy constant-decoder call sites | 1,325 |
| `loadstring` / `getfenv` (bootstrap) | 3 / 3 |
| `bit32` sites | 10 |

The big 783 KB literal is the **packed bytecode of every virtualized function**; it is unpacked at runtime with `string.unpack` inside a VM-flattened loop, and the resulting instruction stream is interpreted by the 699 closures.

---

## 2. Where the 20-second freeze goes (measured)

All numbers are **real CPU** on desktop Luau (faster than Roblox's client for this kind of loop; in-game multiply by ~1.5–2×).

### 2a. Parse + compile the 2.29 MB chunk
```
loadstring(2.29MB)  =  0.39 s … 0.82 s   (re-runs each load)
```
Luau's compiler is fine here — this is **not** the dominant cost.

### 2b. Encrypted-payload decode (the killer)
Truncation experiment on the 783,264-char literal (everything else identical; the run errors at the first short `unpack`, but the time-to-error is the decode work already done):

| Literal length | Time to first error |
|---|---|
| 1,000 chars | 0.013 s |
| 10,000 chars | 0.252 s |
| 100,000 chars | 1.283 s |
| **783,264 chars (full)** | **11.06 s** |

**Linear in payload length, ~13 ns/byte.** The full payload decode ≈ **11 s of uninterrupted CPU** on desktop Luau, scaling to **~15–18 s in the Roblox client**. This is the bulk of the 20 s freeze.

### 2c. Whole startup through VM dispatch
With **zero** `MV_OMIT` directives on the per-frame/startup path, the hub's ~11,149-GUI-instance construction, ~25 sections, ~166 controls all run inside the VM's `while true do if n<X then … end end` dispatcher. On top of that, every per-frame callback is a VM function.

### 2d. Total
≈ 1 s parse + 11–18 s payload decode + a few seconds of VM-dispatched startup ≈ **20 s**, with **no yields** anywhere in the decode path → the client appears frozen.

---

## 3. Why frame drops happen in gameplay & automation (only in the obf build)

1. **Every per-frame callback was virtualized.** `RunService.Heartbeat` / `RenderStepped` / `PreSimulation` callbacks for heal, shield, teleport, step-move, chase/fly, hold/wait, speed boost, invisibility, combat steer, combat aura, optimizer drain, and the guard heartbeat were all VM functions. Each frame pays VM dispatch for what should be a handful of native instructions.

2. **Per-frame closure allocation.** Several callbacks wrapped their work in `pcall(function() … end)` *inside* the Heartbeat body — a new closure object is created **every frame**, then immediately garbage. Classic GC-pressure frame stutter.

3. **`hideCharacterVisuals` on `RenderStepped` (worst offender).** Called every render frame during decoy / Instant-Steal / Instant-TP mode:
   - `character:GetDescendants()` — allocates a fresh table of the whole character hierarchy **every frame**;
   - for each of ~30–60 descendants, a `pcall(function() … end)` — **~50 closure allocations per frame**;
   - at 60 fps that is ~3,000 closure allocations + ~3,000 `pcall` invocations **per second**, all of it garbage.
   Under the VM this is ~10× worse. This is the direct cause of the "frame drops during automation" symptom.

4. **`buildGuardOptions()` called twice per Heartbeat** while the guard is busy — each call builds a fresh options table. More GC churn on a hot path.

5. **`applyHiddenParts` bound to `BindToRenderStep`** (render priority Last+1) — same per-frame `pcall(function() … end)` closure-per-part pattern.

The source build is smooth because none of this pays the VM multiplier and the per-frame allocations, while still present, are cheap natively.

---

## 4. Optimizations applied to `LH.lua` (committed)

All changes are **MoonVeil-legal** and **verified**.

### A. `MV_OMIT` on every per-frame loop (18 callbacks)
Per the MoonVeil docs, `MV_OMIT` is *"Essential for high-frequency runtime loops (RunService.Heartbeat, RenderStepped, animation ticks)."* These were not omitted. Now they are:

heal · shield · teleport (Heartbeat + PreSimulation) · step-move (both) · chase/fly follow · hold/wait · speed boost · invisibility (×2) · heal · combat steer · combat aura · optimizer drain · guard heartbeat.

Call-style `MV_OMIT(function(...) ... end)` (the form already proven in this file): **13 → 31 sites**.

### B. Hoisted per-frame `pcall` closures into named `--!mv:omit` locals
`applyTeleportPose`, `applyStepPose`, `applyHoldPose`, `pivotDecoy`, `hideDisguisePart`, `applyDisguiseCamera`, `applyHiddenParts`. No more closure allocation per frame; `pcall(fn, arg)` is used instead of `pcall(function() fn(arg) end)`.

### C. Rebuilt the RenderStepped invisibility pass (`hideCharacterVisuals` / `restoreCharacterVisuals`)
Now `applyVisuals(hidden)`:
- caches the descendant list (refreshed on character change **or every 8 frames**);
- stores `BasePart` and `Decal`/`Texture` in two parallel arrays (no per-frame `IsA`, no per-frame table alloc);
- equality-guards every property write (`if part.LocalTransparencyModifier ~= hidden then …`) so steady-state frames do **zero** property writes and **zero** allocations.

This removes the ~3,000-closures-per-second GC churn entirely.

### D. Cached `buildGuardOptions()` behind `cachedGuardOptions()` (1 s TTL)
The guard Heartbeat now reads the cached table instead of rebuilding it twice per frame.

### E. Dropped redundant `pcall` wrappers where the guarded op cannot fail
(e.g. `humanoid.PlatformStand = false` on a just-`FindFirstChildOfClass`-validated Humanoid).

### Directive placement (MoonVeil rule compliance)
Every new `--!mv:omit` comment directive sits **directly above `local function NAME(`** — the only legal form. No directives on `function T:M()` or on `x = function(...)` assignments (those would lose `self` / abort the build). 12 new comment directives; all verified by `grep -A1`.

---

## 5. Verification

| Check | Result |
|---|---|
| `luau-compile --binary LH.lua` | exit 0 |
| `node tests/run_test.js LH.lua` | tabs=11, entries=166, hidden=0, ScrollBarThickness=4 — **identical to baseline** |
| `luau-analyze` diff vs `git show HEAD:LH.lua` | only `CommentDirective` 223→235 (the 12 new `--!mv:omit`) + line-number drift on pre-existing warnings; **zero new** `UnknownGlobal` / `LocalShadow` / `GlobalUsedAsLocal` / `UninitializedLocal` |
| New comment-directive placement | all directly above `local function NAME(` |
| `MV_OMIT(function(...))` call-style sites | 13 → 31 |

---

## 6. Expected impact after re-obfuscation

- **Freeze:** every function marked `MV_OMIT` is emitted as plaintext and **removed from the 783 KB packed payload**, shortening the linear `string.unpack` decode proportionally. The per-frame callbacks are small, so the payload shrink is modest; the bigger lever for the freeze is the obfuscator config (see §7).
- **Frame drops:** per-frame VM dispatch is **eliminated** on every Heartbeat / RenderStepped / PreSimulation callback — they now run as native Luau. Combined with killing the per-frame closure/table allocations, the obf build should match the source build's frame behavior.
- **Startup:** unchanged in structure (still ~11 k instances), but the build path's per-control helpers are no longer VM-dispatched where omitted.

---

## 7. What the source cannot fix — obfuscator config recommendations

The residual freeze is the encrypted-payload decode, which is fixed by **how much code is VM'd** and **which VM**. To cut it further, when re-running MoonVeil:

1. **`MV_OMIT` more of the non-sensitive startup/UI code.** The entire UI adapter (`Section:Create*`, `_afBuild`, `makeMainWindow`, `revealTabs`, …) and the formatting/config helpers are **not IP-sensitive** — and the actual UI modules are *already plaintext* over HTTP (`ui/*.luau` from `afkar-gg/lhui`). Obfuscating the adapter protects nothing and bloats the payload. (Methods `function Section:Create*(cfg)` can't take a comment directive; convert to `Section.CreateX = MV_OMIT(function(self, cfg) … end)` — call-style is legal on assignments.)
2. **Prefer `vmType: "skid"` for the bulk**; reserve `"fox"` for the genuinely sensitive delivery/anticheat code. `skid` is lighter → smaller payload → faster decode + faster per-call dispatch.
3. **Avoid `options.compress: true`** for this script — it wraps the output in a loadstring decompressor that adds startup work on top of the payload decode.
4. **Do not** raise `cff.mangleCfPercent` for hot paths — fake branches multiply VM dispatch cost.
5. If MoonVeil exposes a "string-encryption off" or "payload-chunking" option, use it for the build path only.

The combination of the committed source changes + a lighter obfuscator profile should bring the freeze from ~20 s into the low single-digit seconds and eliminate the automation frame drops.

---

## 8. Commits

- Submodule `afkar-gg/Linkhive-scripts` `7bf9bc8` on `main` (pushed `6426b11..7bf9bc8`)
- Parent `afkar-gg/pvsc` `1572426` on `main` (pushed `d35c21f..1572426`) — submodule pointer bump

Files touched this session: `1linkhive/StealAnEgg/LH.lua` only.
