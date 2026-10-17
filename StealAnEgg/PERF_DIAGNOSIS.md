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

## 8. Second pass — measured against `25ms_obf (4).lua`

The build the user reported on is **1,156,027 chars on one line**, of which a **single encrypted
payload literal is 732,925 chars (63 % of the file)**. Everything else — 767 lifted closures,
631 string literals — fits in the remaining 37 %.

### 8a. The whole script is inside the payload

Spot checks for strings that live in *plain* top-level code (`"Field wall up, %ds"`,
`"Night over, waiting for the field to reset"`, `"STRONGEST EGG"`, `"Auto Steal"`,
`"Delivery Stop"`, `"Steal Panel"`) all return **0 hits** in the obfuscated file. If only the
`--!mv:vm` functions were virtualized, those top-level literals would be plaintext. They are not.

Conclusion: the build uses **`options.compileType = "vm"`**, so the *root chunk* — all ~21 k lines,
including every top-level `do … end` block that builds the UI — is virtualized and packed into the
payload. That is why per-function `--!mv:omit` only moved the payload 783 K → 733 K between builds:
~94 % of the payload is root-chunk bytecode, not function bytecode.

Payload decode is linear at ~13 ns/char on desktop Luau (measured in §2b), so 733 K chars ≈ **9.5 s
of uninterrupted CPU** here and roughly **15–19 s in the Roblox client**. No source edit can make that
loop faster — the only lever is payload size.

### 8b. The one setting that actually fixes the freeze

| Setting | Now | Change to | Effect |
|---|---|---|---|
| `options.compileType` | `"vm"` | **`"cff"`** (or `"safeEnv"`) | Root chunk stops being VM bytecode → the 733 K payload collapses to the size of the `--!mv:vm` functions only |
| `options.vmType` | `"skid"` | keep `"skid"` | lightest VM |
| `options.compress` | off | keep off | a decompressor wrapper adds startup work |
| `cff.decompose` / `cff.mangleCfPercent` | — | `false` / `0` | fake branches multiply dispatch cost |

With `compileType = "cff"` the payload is bounded by the virtualized functions alone. This session cut
those from **223 functions / 4,786 lines → 4 functions / 130 lines (−97 %)**, so the post-change
payload is a few KB and decodes in milliseconds instead of ~10 s.

### 8c. What was virtualized and what is now plaintext

Only **four** functions still carry `--!mv:vm skid` (130 lines total): the remote-name resolver
(`find`) and the webhook transport (`httpPostJson`, `webhookSend`, `webhookTick`). Those are the only
pieces that encode protocol knowledge worth hiding.

Everything else — the egg/inventory/place/fuse/favorite/sell/treadmill logic, hop
(`serverHop`, `fetchServerList`, `readJobId`, `rejoinServer`), heal/shield/speed-boost, the four
auto-workers, the optimizer, the rift bookkeeping, the formatting/config/UI layer and the delivery
helpers — is `--!mv:omit`, i.e. plaintext, by explicit product decision (this logic is not secret).

Note: the delivery/steal **engine** (`instantTP`, `runHome`, `grab`, the scheduler tasks) was never
directive-marked — it lives in the root chunk, so it is virtualized only when `compileType` is `"vm"`.
With `compileType: "cff"` it becomes flattened plaintext as well.

All 247 directives verified to sit **directly above `local function NAME(` / `function NAME(`**
(0 misplaced).

### 8d. Frame drops during auto steal

Per-frame callbacks were already `MV_OMIT`'d in the previous pass, so the remaining cost was
**allocation inside the per-Heartbeat steal/delivery loops**:

- `pcall(function() … end)` inside 19 hot loops allocated a fresh closure *every frame*. Replaced with
  seven shared plaintext helpers (`zeroPartVelocity`, `drivePartVelocity`, `placePart`,
  `setPartVelocityXZ`, `runHumanoid`, `standHumanoid`, `jumpHumanoid`, `moveHumanoidTo`,
  `setPromptHold`, `pivotPosition`, `boundsOf`) called as `pcall(helper, obj, …)` — zero closures.
- `teleportCharacterTo` / `snapPartsToRoot` ran `character:GetDescendants()` + one closure per BasePart
  per frame while ragdolled → now one indexed walk and no closures.
- `waitForStand` walked the whole character every frame looking for `RagdollConstraint`; now every 4th
  frame (`isRagdolled()` still runs every frame).
- `avoid()` allocated two nested tables per danger per frame → unrolled to scalars (no allocation).
- `dangers()` bounding-box probe now uses a shared `boundsOf` helper and a 1.5 s TTL.

### 8e. Steal Panel colour

`ui/Linkhive_StealPanel.luau` mapped the active/selected styles onto the dark accent
(`Steal` = `#5C4200` fill, `PriorityOn` = `#3A2A00` fill with `#3A2A00` ink — unreadable). Active
states now use a warm amber fill (`#FFD02E`) with dark ink (`#2B1F00`) and a brown accent border;
secondary emphasis (`PriorityOn`) uses `#FFE9A8` with `#5C4200` ink. Mirrored byte-identically into
`afkar-gg/lhui`.

### 8f. Unresolved: `attempt to index nil with number`

Not reproducible statically. In the obf, an omitted/lifted function receives its upvalues as the
array `a` and reads them as `a[N][1][a[N][2]]`, so **this exact message means an upvalue cell was nil
at call time** — i.e. a MoonVeil upvalue-patching miss, not a nil table in the hub source. Needs the
console traceback from a live client (the mangled function names in the trace are still enough to
bisect against the `--!mv:*` layout).

---

## 9. Commits

- Submodule `afkar-gg/Linkhive-scripts` `7bf9bc8` on `main` (pushed `6426b11..7bf9bc8`)
- Parent `afkar-gg/pvsc` `1572426` on `main` (pushed `d35c21f..1572426`) — submodule pointer bump

Files touched in the first pass: `1linkhive/StealAnEgg/LH.lua` only.
Files touched in the second pass: `1linkhive/StealAnEgg/LH.lua`,
`1linkhive/StealAnEgg/ui/Linkhive_StealPanel.luau` (+ `afkar-gg/lhui` mirror).


### 8g. `attempt to call a nil value` in the `25ms_obf (4)` build

Sibling of §8f, and the same root class: a MoonVeil upvalue/VM boundary miss, not a nil table in the
hub source.

What the build actually is: `25ms_obf (4).lua` was produced with **`options.compileType = "vm"`**, so the
whole root chunk is virtualized. Parsing the generated literal gives **940 lifted entries — 592 VM,
253 plaintext (the `--!mv:omit` set), 95 helpers/decoders**. The traceback's `he` frame is the MoonVeil
**VM entry** (`he=function(d,e,c,...)` is the last field of that table, invoked as `(...):he({names})`),
so every frame under it is VM dispatch: the nil call happens inside VM bytecode, not in plaintext hub
code.

**The mock harness cannot be used as an oracle for this class of bug.** Build `25ms_obf (3)` fails in
`tests/run_test.js` with the identical message at the identical depth, and the mock dies inside the
Player tab (line ~14639) before the Home block (line ~20280) is ever reached — `refreshHome` provably
never runs there. Its nil is the mock's own missing `SafeCarry.Cap`, i.e. an environment gap.

The only source delta between the last functional build and this one is commit `0776f50`
(71 × `--!mv:vm skid` → `--!mv:omit`, directives only, zero code changes). That conversion created
three **new plaintext → virtualized** local calls, which is the one structural hazard the pass had not
had before:

| plaintext caller (newly omitted) | virtualized callee |
|---|---|
| `runPlaceEgg` | `invokeRemoteFn` |
| `tryRideTreadmill` | `invokeTreadmillRemote` |
| `runFuseStep` | `callRemoteFunction` |

**Invariant now enforced:** a `--!mv:omit` (plaintext) function must not call a local that is still
virtualized — the callee has to be plaintext too, otherwise the caller resolves it through an upvalue
cell that MoonVeil patches across the VM/plaintext boundary. The three callees above are now
`--!mv:omit` (246 omit / 4 vm). They are thin `networking:FindFirstChild` + `InvokeServer` wrappers;
the protocol knowledge stays in `find`, which is still `--!mv:vm skid`.

If a future build still reports `attempt to call a nil value`, rebuild with
**`options.compileType = "cff"`** instead of `"vm"` — with the root chunk flattened there is no
VM/plaintext boundary left for the upvalue patcher to get wrong, and the startup cost that motivated
the conversion pass disappears with it.
