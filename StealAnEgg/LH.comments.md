# LH.lua — inline notes

Every comment that used to live inside `LH.lua` was moved here, so the
script itself stays clean. The Lua source keeps only the functional `--!mv:*`
directives.

**How to read this file.** Line numbers refer to the cleaned `LH.lua`.
The *code anchor* column is the line each note describes — search for that snippet
in the source to jump straight to the block. Regions and sub-sections follow the
order of the script.

> **Every hub line number in this file was re-resolved against the source** after
> the `--!mv:vm skid` pass (see *MoonVeil VM policy* below), and each one was
> checked to land on the code it names. Anchors that point at a `ui/*.luau` module
> keep *that module's* line numbers, and are marked as such in their section.

## MoonVeil VM policy — `fox` only where the code is the product

The hub is compiled with MoonVeil at the project default, which is the heavy
**`fox`** VM. Only the genuinely unique technique code is left on `fox`; everything
else carries an explicit `--!mv:vm skid` comment directive so it is virtualised by
the lighter `skid` architecture instead. `skid` is still protected — `fox` is
simply the stronger of the two.

**Kept on `fox` (no directive)** — the crown jewels:

- the delivery engine: analyzer, tuning, hop pacing, line drop, carry plan;
- the Instant-TP engine and the steal loop;
- the remote-protocol layer (`invokeRemote` / `onRemote` / `dispatch*` …);
- the Dr Scramble / secret cave / drone-hunt / lab trade-in feature family;
- the anticheat bypass: anti-AFK, teleport-upvalue patching, the invisibility rig,
  the anti-ragdoll suite, trap disabling, the prompt watcher, guard-wall
  navigation, and the aura combat suite;
- the Anti-Guard carry profiles and the disguise.

**Marked `--!mv:vm skid`** — everything else: the Airflow adapter, config /
persistence, formatting and parsing helpers, save-data accessors, the
place / hatch / equip / sell / fuse / favorite automation, the treadmill, the
auto-buy workers, server hop, the optimizer, the overlay, and the egg / fuse card
rendering.

Two constraints, both from `silly-little-docs/moonveil_macros_documentation.md`:

1. A comment directive must sit **directly above** a `local function NAME(` or
   `function NAME(` declaration. It cannot be attached to `x = function(...)`,
   and it must **never** go above a colon method (`function T:M()`) — the
   plaintext emission loses the implicit `self`.
2. Functions declared as an anonymous assignment (`saeApi.PostClone = function()`)
   therefore cannot be demoted and keep `fox`. Hoisting one to
   `local function nameImpl(...) end` + `name = nameImpl` is the only way to move
   it, and it is not worth doing wholesale.

### `--!mv:omit` — the per-frame loops

`omit` is the strongest of the three settings: the function is emitted as
plaintext and skipped by every obfuscation pass, which is exactly what a loop
that runs 60+ times a second wants. It is used only where the body is **timing
or interface work** — never where the body is the product:

| Function | Why it is omitted |
| --- | --- |
| `resolveLoadstring` | bootstrap; everything else needs it before the VM is up |
| `fetchRemoteSource` / `usable` | the single fetch primitive — must survive a broken environment |
| `fetchRemoteModule` / `loadUI` | module loading, same reason |
| `onFpsFrame` | `RenderStepped`; only accumulates `dt` and publishes `RefFps` |
| `afNote` | called once per queued Airflow control during the build |
| `buildDock` | one-shot interface construction |
| `flushUiQueue` | `Heartbeat`; drains `saeApi.UiQueue` |
| `runSchedulerBeat` | `Heartbeat`; the dispatch loop every worker runs through — the hottest loop in the hub. Contains only gap/idle timing and `pcall(loopTask.Run, loopTask)`. |
| `updateFpsOverlay` | `RenderStepped`; the FPS / ping readout. Only touches two labels. |

`runSchedulerBeat` and `updateFpsOverlay` both used to be anonymous callbacks
passed straight to `:Connect(...)`, which a comment directive cannot attach to.
Each was hoisted to a named `local function` declared immediately above its
`Connect` and capturing the same upvalues, so the change is behaviour-neutral.

Deliberately **not** omitted, even though they also run every frame — the
sensitive loops stay on `fox`: the teleport driver (`startTeleport`), the
step-move and post-run hold loops, `flyPath`, the heal / anti-ragdoll /
invisibility rigs, the combat steer and UI loops, the decoy `RenderStepped`
re-pin, and the Anti-Guard `renderAntiGuard`.

The pass is reproducible: `python random/mv_skid_pass.py apply` (dry-run first)
re-derives the directives from the `FOX` line set at the top of that script, and
`python random/mv_skid_comments.py apply` re-resolves the anchors in this file.

## Source of truth — read before touching any UI

The hub builds **no** interface of its own any more. Every hand-made surface was
extracted into six standalone modules; the hub only *fetches and loads* them. The
canonical, editable source for all of that code is:

```
1linkhive/StealAnEgg/ui/
├── Linkhive_UI.luau           (240 lines)   palette `C` + drawing primitives
├── Linkhive_Overlays.luau     (161 lines)   Notify / Banner / RiskBadge / Splash
├── Linkhive_Dock.luau         (107 lines)   floating Speed / Lock dock
├── Linkhive_StealPanel.luau   (2,279 lines) Steal Panel tool window + compat chrome
├── Linkhive_AntiGuard.luau    (547 lines)   Anti-Guard floating pill
├── Linkhive_ESP.luau          (2,464 lines) espModule primitives + world tags
└── Linkhive_Updates.luau      (73 lines)    the changelog feed the Updates tab reads
```

Six of these are *modules*: each is `return function(ctx) -> table` and is loaded
through `lib.LoadUI`. **`Linkhive_Updates.luau` is not one of them** — it is a data
feed, fetched as raw text by the Updates tab and turned into a table (see
*Updates tab and the changelog feed* below). It lives in the same folder only so the
same `LH_UI_BASE` prefix reaches it; it is never named in `LH_UI_FILES` and never
goes through `loadUI`.

These `ui/` files are the **working source** (edited and version-controlled together
with the hub). The **runtime** fetches them from the published mirror
[`afkar-gg/lhui`](https://github.com/afkar-gg/lhui) — `ui/*.luau` on `main`. A UI change
therefore has to land in **both** places to take effect in-game: edit here, then publish
to `lhui` (see rule 8).

`LH.lua` names them and loads them; it never contains their bodies:

| Hub symbol | Line | Role |
| --- | ---: | --- |
| `LH_UI_BASE` | 259 | raw-URL prefix the modules are fetched from — `https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/` |
| `LH_UI_FILES` | 260 | module name → file name (the six files above) |
| `LH_UI_CACHE_PREFIX` | 268 | disk-cache key prefix (`Linkhive_UI_`) |
| `fetchRemoteSource` | 187 | network-first fetch: `game:HttpGet` wins, the disk cache is only the offline fallback, and the cache is rewritten whenever the source changed |
| `fetchRemoteModule` | 272 | `fetchRemoteSource → loadstring → call` |
| `loadUI(name, ctx)` | 285 | memoised; exposed as `lib.LoadUI`; returns `nil` + warns on failure |

Load sites: `loadUI("UI", uiCtx)` L326 · `loadUI("Overlays", …)` L359 ·
`loadUI("Dock", …)` L1231 · `lib.LoadUI("StealPanel", …)` L907 & L17506 ·
`lib.LoadUI("ESP", …)` L17493 · `lib.LoadUI("AntiGuard", …)` L19393.

### Rules for every AI agent / assistant

1. **`ui/*.luau` is the single source of truth for UI.** Do not re-inline a surface
   back into `LH.lua`, and do not "fix" a UI bug only inside the hub — the
   hub has no UI body left to fix.
2. **Edit the module, then keep every reference consistent and up to date.** A UI
   change is not finished until all of these agree:
   - the module file in `ui/`;
   - its ctx contract (the header block lists every `ctx.*` key it reads);
   - the hub call site that builds that ctx (`uiCtx` L316, `espCtx` L17472,
     `stealPanelCtx` L17496, `antiGuardUiCtx` L19370, and the inline Overlays / Dock ctxs);
   - this document (the *UI modules* table, the per-surface sections, the line anchors);
   - `AGENTS.md` when the change alters an architecture-level fact.
3. **Renaming or adding a module is a three-point edit:** the file in `ui/`, the
   `LH_UI_FILES` entry (L260), and the matching `loadUI(...)` call site.
4. **Every module stays `return function(ctx) -> table`.** All outer-scope
   dependencies are injected through `ctx`; a module must never reference a hub local
   by name — it runs in a different chunk and cannot see them.
5. **Preserve the `--!mv:omit` directives** on extracted functions — dropping one
   re-obfuscates code that must stay plaintext. The directive must sit directly above
   a `local function` / `function name()`; never on an assignment whose right-hand side
   is an anonymous function, and never on a colon-method (`function T:M()`), because the
   plaintext emission loses the implicit `self`.
6. **Keep the two palettes in sync.** The `C` table (now in `Linkhive_UI.luau`) and the
   Airflow theme table in the hub (L233) describe the same "Beeswarm" scheme in two
   vocabularies; a colour change has to land in both.
7. **Re-verify after any edit:** `luau-compile --binary` (exit 0) on the edited module
   *and* on `LH.lua`, then regenerate + run the adapter smoke test
   (`tests/gen_adapter_smoke.py` → `tests/adapter_smoke.luau`).
8. **Publish every UI change to `afkar-gg/lhui`.** The hub fetches the modules from
   that repo's raw URL, so a module edited only in `ui/` changes nothing in-game. After
   editing, commit `ui/*.luau` to `lhui` (`main`, path `ui/`) as well as to this repo,
   and keep the two copies byte-identical.

## UI modules — every hand-built surface is fetched remotely

The hub no longer builds any of its own interface. Each surface is its own file in
a UI repository, fetched at runtime exactly the way Airflow-UI's `Source.luau` is:
`game:HttpGet(url)` → `loadstring` → call, with the disk cache used **only** when the
network fetch fails (and refreshed whenever the fetched source changed). `LH_UI_BASE`
(the raw URL of the `afkar-gg/lhui` repo) plus `LH_UI_FILES` name the six modules, and
`lib.LoadUI(name, ctx)` memoises them. A failed fetch or a failed build returns `nil`
(and warns) instead of throwing, so a network problem degrades the interface rather
than killing the script.

| Module | File | What it owns |
| --- | --- | --- |
| `UI` | `Linkhive_UI.luau` | the "Beeswarm" palette `C` and the drawing primitives (`corner`, `stroke`, `label`, `liveGrad`, `addLivingStroke`, `makeSwitch`, `compatRow`, `drag`, `newSignalList`) |
| `Overlays` | `Linkhive_Overlays.luau` | `Notify` / `Banner` / `RiskBadge` / `Splash` |
| `Dock` | `Linkhive_Dock.luau` | the floating Speed / Lock dock |
| `StealPanel` | `Linkhive_StealPanel.luau` | the Steal Panel tool window, its compat Tab/Section chrome and the panel body |
| `AntiGuard` | `Linkhive_AntiGuard.luau` | the Anti-Guard floating pill (instance tree, `render`, flash request) |
| `ESP` | `Linkhive_ESP.luau` | the `espModule` primitives and the world tags (billboards + highlights) |

Every module is `return function(ctx) -> table`. The hub hands over the shared
tables it already owns, so mutations are visible in both directions, and rebinds the
few values the logic still reads. Contracts worth remembering:

- **`espModule` is shared by reference.** The ESP module only *fills members* on the
  table the hub created; it never rebinds an upvalue, so `espModule.ReadToggle(...)`
  and `espModule.Sequence(...)` keep working in the hub afterwards.
- **`antiGuard` is shared by reference too.** The Anti-Guard module sets
  `antiGuard.Render` / `antiGuard.ShowPanel`; the hub's carry watch drives them and
  the teardown clears them.
- **`flag4` is a mutable hub latch**, so it is handed over as `ctx.isGuardArmed`
  (a getter) rather than by value — the module has to see the teardown flip it false.
- **`lib.stealPanelCtx`** is published by the hub once its own locals exist;
  `lib.NewToolWindow` forwards to the Steal Panel module through it.
- **The Steal Panel's compat section exposes `CreateSlider` only.** The panel is its
  sole consumer (and `lib.NewToolWindow` has no other caller), so the wider control
  set lives on the Airflow path alone.

## Contents

- [MoonVeil VM policy — `fox` only where the code is the product](#moonveil-vm-policy--fox-only-where-the-code-is-the-product)
- [Source of truth — read before touching any UI](#source-of-truth--read-before-touching-any-ui)
- [UI modules — every hand-built surface is fetched remotely](#ui-modules--every-hand-built-surface-is-fetched-remotely)
- [Header, anti-tamper and loader](#header-antitamper-and-loader)
- [UI adapter — the Airflow bridge](#ui-adapter--the-airflow-bridge)
- [Globals, services and remote bindings](#globals-services-and-remote-bindings)
- [Delivery engine — modes, safe carry, analyzer and tuning](#delivery-engine--modes-safe-carry-analyzer-and-tuning)
- [Instant-TP engine and the steal loop](#instanttp-engine-and-the-steal-loop)
- [Steal Panel UI (Moon window)](#steal-panel-ui-moon-window)
- [ESP world tags](#esp-world-tags)
- [Tabs — the sidebar, in creation order](#tabs--the-sidebar-in-creation-order)
- [Home tab — the front page](#home-tab--the-front-page)
- [Events tab — Rally Race and Event Shop](#events-tab--rally-race-and-event-shop)
- [Webhook tab — Discord config and sender](#webhook-tab--discord-config-and-sender)
- [Developer tab](#developer-tab)
- [Updates tab and the changelog feed](#updates-tab-and-the-changelog-feed)
- [Anti-Guard floating window and guard hooks](#antiguard-floating-window-and-guard-hooks)
- [Verification](#verification)

---

## Header, anti-tamper and loader

| Line | Code anchor | Note |
| ---: | --- | --- |
| 40 | `LinkhiveAD.cr = (typeof(cloneref) == "function") and cloneref or function(x) return x...` | Layer 1 — cloneref |
| 41 | `LinkhiveAD.ncc = (typeof(newcclosure) == "function") and newcclosure or function(f) r...` | Layer 2 — newcclosure |
| 42 | `local names = {"Handle","Weld","Attachment","Joint","Motor","Bone","RootConstraint","...` | Layer 3 — pseudo-legit part names |
| 46 | `function LinkhiveAD.jitter(base, amp)` | Layer 6 — jitter helper |
| 50 | `pcall(function()` | Layer 7 — script-source evasion |
| 64 | `pcall(function() local o = game:GetService("CoreGui"):FindFirstChild("LinkhiveGui"); ...` | clean relaunch: drop any previous Linkhive interface |
| 71 | `local getconnections, queue_on_teleport, queueonteleport, WebSocket, syn, fluxus = nil, nil,...` | Not available to the script (nothing may load remote code, open sockets, queue itself on teleport or disable the game's own connections) |
| 150 | `pcall(function()` | the stale-interface sweep, run **before** the hub's own `ScreenGui` is created. It matches by name, so running it afterwards found `gui` itself and destroyed it — the Dock, Overlays, Steal Panel, Anti-Guard pill and ESP tags all build into that ScreenGui, so they vanished while the Airflow window (which owns a separate ScreenGui) survived. That was the "Steal Panel never shows" bug |

## UI adapter — the Airflow bridge

### LINKHIVE — UI layer.

Two layers. The **main window** is Airflow-UI
(https://github.com/PookiePepelsss/Airflow-UI), fetched from its raw GitHub
source on every run — the disk cache is only an offline fallback. Everything below is an adapter: it keeps the
exact API the Linkhive logic was written against (CreateWindow / CreateTab /
CreateSection / CreateToggle / CreateSlider / CreateDropdown / CreateMultiDropdown /
CreateText / CreateButton / CreateInput / CreateState / CreateExclusiveGroup /
Notify / Finalize) and forwards it to Airflow, wearing the Linkhive (Steal An Egg)
"Beeswarm" branding.

The **custom surfaces** — the toolkit/palette, the overlays, the dock, the Steal
Panel, the Anti-Guard pill and the ESP tags — are not Airflow's and never were. They
now live in their own files in a UI repo and are fetched by the same
`HttpGet → loadstring` path, cache only as an offline fallback (see *UI modules* above). The hub no longer
builds any interface of its own: it creates the overlay `ScreenGui`, loads the
modules and keeps only the adapter plus the game logic.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 77 | `mainWindow = nil,` | fields assigned further down (declared here so the whole adapter shares one shape) |

### persistence (local config file, same keys as before)

### Linkhive "Beeswarm" palette — now in `ui/Linkhive_UI.luau`

The window is painted the logo's own yellow, rgb(255,199,0), so the chrome is BRIGHT
and every foreground is dark. Surfaces are steps of that same hue: pale cream for
panels and rows, deeper amber for insets and tracks. The accent is a dark amber
rather than yellow, because a yellow accent would vanish against a yellow window.
Nothing drifts blue or grey.

The palette (`C`) and the drawing primitives now live in `Linkhive_UI.luau`, fetched
by the hub and re-exposed as `lib.UI`. The scheme is still written twice, and the two
copies must stay in sync: this palette, and the Airflow theme table further down
(Airflow speaks its own vocabulary — `Background`, `Accent`, …).

### small drawing helpers — now in `ui/Linkhive_UI.luau`

`corner` / `stroke` / `label` / `liveGrad` / `addLivingStroke` / `makeSwitch` /
`compatRow` / `drag` / `newSignalList` are exported by the toolkit module and read
back as `lib.UI.*`. The main interface itself is Airflow's.

| Line | Code anchor | Note |
| ---: | --- | --- |
| — | `g.Color = ColorSequence.new({` | (in `Linkhive_UI.luau`) amber <-> dark amber: on the bright window a cream-on-cream stroke would be invisible, so the "living" shimmer runs in the dark steps. |
| 162 | `local gui = Instance.new("ScreenGui")` | the one overlay container the hub still builds itself (banners, badges, the steal panel, the dock) |

### UI modules: fetch, cache only as a fallback, load

| Line | Code anchor | Note |
| ---: | --- | --- |
| 187 | `local fetchRemoteSource = MV_OMIT(function(url, cacheName, minLength, validate)` | the single fetch primitive: tries `game:HttpGet` first and accepts the result only when it passes `minLength` + `validate`, rewrites the disk cache when the source changed, and falls back to `readfile` only when the network result is unusable. Network-first is deliberate — a cache-first read pinned the hub to a stale module forever (the Steal Panel fix shipped but the runtime kept loading the pre-fix copy). |
| 259 | `local LH_UI_BASE = "https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/"` | the raw URL prefix the six modules are fetched from; `LH_UI_FILES` names them appended to it |
| 272 | `local fetchRemoteModule = MV_OMIT(function(fileName)` | `fetchRemoteSource` → `loadstring` → call — the same shape as the Airflow fetch below |
| 285 | `local loadUI = MV_OMIT(function(name, ctx)` | memoised per name; returns `nil` (and warns) when the fetch or the build fails, so the hub degrades instead of throwing |
| 314 | `lib.stealPanelCtx = false` | the Steal Panel's ctx slot, declared empty up front. `lib.NewToolWindow` refuses to build until the real ctx is published (L17505), because `LoadUI` memoises per name — a build against this empty table would be cached forever |

### Airflow-UI: fetch, cache only as a fallback, load

| Line | Code anchor | Note |
| ---: | --- | --- |
| 174 | `local AIRFLOW_ICON = "rbxassetid://95796400321273"` | Linkhive icon |
| — | `pcall(function()` | drop any previous Airflow window (the ScreenGui carries the window name) |
| — | `local ok, res = pcall(function() return ls(src)() end)` | loadstring returns the chunk; it has to be called to get the table |
| — | `if Airflow then` | register the Linkhive theme and make it the active one |
| 233 | `Airflow:AddTheme("Linkhive", {` | Same scheme as the `C` palette above, in Airflow's vocabulary. `Background` is the logo yellow, so the window reads bright; the panels/rows are pale cream on top of it, all text is dark, and the accent is dark amber (a yellow accent would disappear on yellow). |

### theme hooks kept as no-ops (Airflow owns the palette now)

### sound

### toasts / badges — now in `ui/Linkhive_Overlays.luau`

`Notify` / `Banner` / `RiskBadge` / `Splash` moved out of the hub. It rebinds them
from the module (`lib.Notify = Overlays.Notify or function() end`, and so on), so
every call site is unchanged.

| Line | Code anchor | Note |
| ---: | --- | --- |
| — | `f.BackgroundColor3 = C.BG; f.BorderSizePixel = 0; f.ZIndex = 950` | (in `Linkhive_Overlays.luau`) Same chrome as the main window: the logo-yellow card, the same 10px radius Airflow gives the window body, a dark living stroke, and the dark-amber accent for the progress ticks. |

### guide flags

### FPS watcher: keeps LinkhiveLib.RefFps / OnRefFps alive

### controls

| Line | Code anchor | Note |
| ---: | --- | --- |
| 401 | `local airflowSections = {}` | The hub creates its sections up front but fills them in whatever order the logic happens to run (e.g. "Dr Scramble" is declared first yet its controls are built last). The original library gave every section its own frame, so that never mattered; Airflow appends by creation order, so building eagerly would detach controls from their heading. Every Airflow control is therefore queued on its section and flushed at Finalize, section by section. |
| 422 | `h._wantVisible = h._wantVisible ~= false` | an element shows only when its section is open AND its SubOf parent is on |
| — | `local function compatRow(section, cfg, height)` | (now in `Linkhive_UI.luau`) the hand-drawn row the tool panels use. The hub's own `Section:Create*` are Airflow-only now, so nothing in the hub calls it any more. |
| 468 | `h._controller = {GetValue = function() return value end}` | The hub reads toggle state through saeApi.Toggle / espModule.ReadToggle, which look at `_controller.GetValue` FIRST and return `false` (a boolean, so it short-circuits) when the controller is missing. Without this the whole Auto Steal / treadmill / place-egg logic believes every toggle is off. |
| 476 | `h._refreshSubs = function()` | reveals the sub-controls a toggle owns. The reveal is **staggered over frames** (`task.spawn` + one `task.wait(UI_BUILD_DELAY)` per sub-control, re-reading `value` each step so switching the toggle back off mid-reveal stops it) instead of flipping every sub-control visible at once — one big `Visible` sweep forces a single large layout pass on the parent `ScrollingFrame`, which is the hitch felt when enabling a toggle with a lot of sub-UI (ESP, auto sell, auto fuse, …). Same pacing as the window build. |

### tabs / sections

Airflow has no collapsible group, so a section is built at Finalize as a heading plus its queued controls, and a transparent button over the heading row toggles the whole group (the original library's Expanded behaviour). Every section starts expanded no matter what `Expanded` flag it was declared with -- several sections used to open collapsed on the first run. Clicking a heading still collapses/expands it at runtime.

The old hand-drawn fallback (`mode == "compat"`) was removed from the hub: every `Section:Create*` method now bails out with `if not self.afTab then return end`, and the only surviving compat layer is the slider-only one inside `Linkhive_StealPanel.luau`.

**Build pacing.** `lib:Finalize` no longer flushes every queued control in a single
frame. `Section:_afBuild(onStep)` runs its queue one entry at a time and calls
`onStep` after each; Finalize passes a `stepYield` that does
`task.wait(UI_BUILD_DELAY)` (`UI_BUILD_DELAY = 0.01`, L399). With ~116 controls that
spreads the build over ~116 frames instead of one long hitch — same UI, just streamed.
The delay is deliberately far below RideAPet/LH.lua's `0.08` because this hub has many
more controls; `0.01` is already one frame, so raise it for a gentler build and lower
it (or `0`) to make loading snappier. `onStep` is only supplied by Finalize — the
post-finalize `Tab:CreateSection` path calls `_afBuild()` with no argument and stays
synchronous.

### tool windows (the Steal Panel) — now in `ui/Linkhive_StealPanel.luau`

The floating panel and its chrome moved out of the hub. `lib.NewToolWindow` is a thin
delegate that forwards to the module through `lib.stealPanelCtx`, which the hub
publishes at line 17505 once its own locals exist (the ctx needs `saeApi`,
`espModule`, `stealPriority`, … so it cannot be built any earlier).

### window API

| Line | Code anchor | Note |
| ---: | --- | --- |
| 941 | `if afWin then` | Airflow paints every icon with the theme accent (ImageColor3 = Accent). That is right for its monochrome lucide glyphs, but the Linkhive logo is full-colour artwork: a tint multiplied into the logo's own amber background turns the whole icon muddy orange and the white bee all but disappears. Restore the logo's true colours on every ImageLabel Airflow renders it into (topbar logo, loading mark, open button) and keep it that way if Airflow re-tints it on a theme change. |
| 978 | `for _, d in ipairs({0.4, 1.5, 3.0}) do` | the loading overlay and open button can be built a beat later |
| 905 | `local function newToolWindowImpl(cfg)` | `lib.NewToolWindow` — a thin delegate to the Steal Panel module. It returns `nil` (building nothing) until `lib.stealPanelCtx` is a table, so the memoised `LoadUI("StealPanel", …)` is never called against the placeholder. |
| 1160 | `lib._finalized = false` | a fresh window starts a fresh (deferred) build |
| 1064 | `local function fastToggle(winSelf, on)` | replaces Airflow's `h:Toggle`. The stock one tweens the **window-wide `UIScale`** for 0.4 s on open and 0.2 s on close, which invalidates layout for the whole ~166-control subtree on every frame — the minimise/expand stutter. This version only flips `Root.Visible` and fades `Shadow` (an `ImageLabel`, so it costs no layout); the `UIScale` is left to `_fitToScreen`. |

### config sharing + dock — dock now in `ui/Linkhive_Dock.luau`

The floating Speed / Lock dock moved out of the hub. The hub keeps `lib.UIConfig`
(`store` / `setStored` / `pathKey`) so the dock and the Steal Panel persist their
values under the same keys as before.

## Globals, services and remote bindings

| Line | Code anchor | Note |
| ---: | --- | --- |
| 894 | `if lib._finalized then sec:_afBuild() end` | flush a section the moment it is created if Finalize already ran, otherwise defer it (see airflowSections above) |
| 1368 | `local function find(name)` | two remote names in the reference source are damaged ("...Finishaide"): fall back to the remote of the same family whose name has "Finish" |

## Delivery engine — modes, safe carry, analyzer and tuning

| Line | Code anchor | Note |
| ---: | --- | --- |
| 3931 | `saeApi.GoMethod = {` | four delivery modes. Instant TP and Instant Steal are standalone routes that never touch the SafeCarry plan (see *Instant-TP engine* below): Instant TP runs to the egg, takes it and hops home, Instant Steal adds the decoy and the treadmill. Delivery Stop hops home with stops on the way, Normal walks (Anti Guard is its own option). Go Method: how the character reaches the egg (Fly = the hub's tween above the ground, Run = on the ground) |
| 3952 | `saeApi.SafeCarry.Cap = function(ratio)` | one speed ceiling for the whole delivery, in every mode: 115% (hop distance is not a speed and keeps its own ratio) |
| 4078 | `saeApi.PostClone = function()` | clone left where the egg was taken (client side, removed when the delivery ends) |
| 4109 | `saeApi.ClearClones = function()` | removes every client-side copy of the player (Anti Guard's copy and the one left at the egg) |
| 4127 | `saeApi.SafeCarry.CarryFps = 35` | FPS dip while the delivery is running (restores the FPS Cap slider value afterwards) |
| 4138 | `cap.Gen = (cap.Gen or 0) + 1` | 60 / 30 FPS battle: the cap keeps flipping between the two values while it is on |
| 4179 | `LinkhiveLib.OnRefFps = function(ref)` | screen-aware default: 35 FPS on a 60 FPS screen, 70 on 120, and so on (only while the slider is untouched) |
| 4194 | `do` | ===== analyzer: records every delivery and copies a report to the clipboard ===== |
| 4253 | `A.GuardObjects = function()` | guards can live in several containers: look in all of them |
| 4513 | `A.Queues = { report = { Parts = {}, Next = 1, N = 4 }, scan = { Parts = {}, Next = 1,...` | reports are sent in 4 parts: each press copies the next one and says which it is two separate queues: the delivery report and the game scan never overwrite each other |
| 4521 | `text = string.gsub(text, "[^\n\32-\126]", "?")` | plain ASCII only (a cut in the middle of a multi-byte character makes setclipboard fail), parts are cut on line boundaries |
| 4591 | `local function hook(name, fn)` | server signals: everything that can explain a cancelled delivery |
| 4647 | `saeApi.MethodStats = {}` | ===== delivery tuning: the hop pacing and the walk speed go back a step after every server rejection and ===== return to their defaults after clean deliveries ===== |
| 4707 | `if saeApi.AntiGuard.Enabled and not saeApi.MethodApplying and saeApi.Method and saeApi.Method...` | Anti Guard only runs in Normal mode: selecting any other method (Instant TP / Delivery Stop / Instant Steal) switches it back off |
| 6583 | `if saeApi.SafeCarry.Teleport then` | Instant TP: also send the take request itself, both ways at once |
| 7007 | `local runHeight = (str3 == "safe" and safeCarry.Teleport) and 0 or safeCarry.RunHeight` | Instant TP only: the way back from the base side is always on the ground, in run |
| 7365 | `saeApi.SafeCarry.Regrab = function(regrabPlayer, uid, force)` | Instant TP without Anti Guard: the server let go of the egg on the way. Take it straight back, teleporting onto it when it is far and running to it when it is close |
| 7531 | `local crossCheckpoint = Vector3.new(x - 7, lineDropHome.Y, lineLaneZ)` | same arrival as Normal mode: first the checkpoint 7 studs past the line, then the base |
| 7540 | `if lineDropRoot.Position.X < x - 2 then` | Anti Guard already put us in the safe zone (past the line): do not jump back in front of it |
| 7602 | `if safeCarry.Teleport and landRoot.Position.X <= vector.X + 1 and landRoot.Position.Y...` | Instant TP: never jump backwards, if we are already closer to the line than the landing spot, stay |
| 7636 | `pcall(saeApi.PostClone)` | a clone stays where the egg was taken, the lag starts here |
| 7675 | `local checkRoot = saeApi.Root()` | failure detection: the server pulled us back (Relocate) or the body is far behind the hop target |
| 7741 | `pcall(function()` | go down to the ground, drop the egg, take it back, climb back to the lane |
| 7795 | `local held = 0` | nothing solid below (water / void): only a short pause, the egg is not dropped here |
| 7860 | `saeApi.ClearClones()` | arrived in front of the line: no copy of us may stay behind |
| 7884 | `if safeCarry.Teleport and not steal.Carrying then` | Instant TP: egg is down -> let go of everything (camera, clones, speed) and force the grab right away |
| 7901 | `if not saeApi.AntiGuard.Enabled then` | no Anti Guard: egg is back in the hands, go straight to the safe zone (line checkpoint, then home) |
| 8082 | `if safeCarry.Teleport and flag3 then` | Instant TP: if the server pulled us back while retaking the egg, go straight back to where it lies |
| 8303 | `homeStepSpeed, homeStepLane = 1, 0` | Instant TP without Anti Guard: straight line at full carry speed, no human slow-downs or zigzag |

## Instant-TP engine and the steal loop

| Line | Code anchor | Note |
| ---: | --- | --- |
| 8405 | `local InstantEngine = (function()` | the standalone's own engine. `E.deliver` is the instantTP hop-home routine on its own; `runStandalone` is the body the two standalone delivery methods share, and `E.instantTPRun` / `E.instantSteal` are the thin wrappers the hub calls. |
| 8419 | `SpeedCap = 1.15,` | never above 115% of the walk speed |
| 8420 | `HopRatio = 1.515,` | hop distance = walk speed * ratio (a distance, not a speed) |
| 8422 | `HopGap = 0.06,` | seconds between two hops (learned: grows after a pull-back, shrinks after a clean hop) |
| 8426 | `HopLift = 42,` | height of the hops above the start |
| 8427 | `LandOffset = 14,` | landing spot in front of the line |
| 8431 | `RegrabFar = 40,` | egg further than this: teleport onto it, otherwise run to it |
| 8432 | `Height = 70,` | the safe-zone run starts above the base and comes down (same as the hub) |
| 8468 | `pcall(function()` | the server pulling us back ("Relocate") is noted so the hop is simply repeated |
| 8488 | `local function promptNear(position, radius)` | the prompt of the egg itself (nearest egg prompt to the egg's position), never one of another egg |
| 8504 | `local function heldByMe(uid)` | the carried egg is welded to the character: used to catch a missed carry signal (same check as the hub) |
| 8614 | `local stealClone = nil` | a still copy of the player stays where the egg was taken during the flight; removed on arrival. The copy keeps its **Humanoid** (frozen, not destroyed) — the engine renders Shirt / Pants through it, so removing it left the copy naked — while its scripts, Animator and sounds are dropped |
| 8702 | `local dangerCache, dangerAt = {}, 0` | portals / arenas / teleporters are walked around (same list as the hub) |
| 8758 | `local function avoid(from, to)` | if the straight line crosses a danger zone, aim at the corner of it instead |
| 8798 | `local function eggNow(uid, cache)` | current position of an egg lying in the world (cheap), with the snapshot as fallback |
| 8818 | `local function grab(uid, timeout)` | take the egg that lies next to us (also used to take it back after the drop): follow it, fire its prompt and send the request |
| 8895 | `local function carrySpeed(distance)` | safe zone: same route as the Normal mode: checkpoint 7 studs past the line, then the base. Speed = the hub's carry plan (never above 115% of the walk speed), the run starts above the base and comes down. |
| 8898 | `local fast = base * 1.5` | SpeedRatio |
| 8899 | `local excess = 5.5 * base` | ExcessSeconds |
| 8920 | `local r = root()` | rise above the base first (no horizontal move), like the hub |
| 8929 | `local start = root()` | the speed is planned once, at the start, from the distance still to go (the hub does the same) |
| 8976 | `if state.Carrying and state.Delivered < started and not state.Cancel then` | still in the hands at home: put it down so the base takes it |
| 8997 | `local hopStep = math.max(walkSpeed() * CFG.HopRatio, CFG.HopMin)` | hops towards the line; a pull-back repeats the same hop with a longer pause (the pause is learned) |
| 9008 | `if not regrab(uid) then` | the server let go of the egg on the way: take it back right away |
| 9047 | `status("Instant TP: landing next to the line")` | landing in front of the line |
| 9051 | `if current and current.Position.X <= landing.X + 1 and current.Position.Y > landing.Y...` | never jump backwards: if we are already closer to the line than the landing spot, stay |
| 9075 | `if state.Carrying and not state.Cancel then` | drop at the line, take it back |
| 9093 | `releaseCamera()` | egg is down: let go of the camera and the copy, then take it back |
| 9105 | `local ok = false` | straight to the safe zone |
| 9151 | `local function dropDecoy()` | the standalone block. `runStandalone` is the body both standalone routes share — it never touches the SafeCarry plan: it hides the character behind a frozen decoy (Instant Steal only), runs to the egg, takes it, hops home with instantTP (egg put down at the line and taken straight back) and, for Instant Steal, walks to the treadmill for the next run. `E.instantTPRun` is Instant TP (no decoy, no treadmill), `E.instantSteal` is Instant Steal. Only ever entered from the Delivery Method dropdown; nothing else calls into this block. |
| 9169 | `local function spawnDecoy()` | clone the character, **keep the Humanoid but freeze it** (the engine draws Shirt / Pants through the Humanoid — destroying it left the decoy naked), strip the copy of scripts / Animator / sounds / decals, anchor it at a fixed CFrame and aim the camera at it, then hide every part of the real character (`LocalTransparencyModifier = 1`). A RenderStepped connection re-pins the clone and re-hides the character every frame, so the copy never drifts and the real body stays invisible. |
| 9243 | `local function restoreAfterDecoy()` | hand the camera back to our own Humanoid (or whatever it was looking at), un-hide the character and drop the clone. Called on every exit path — including the InstantEngine cleanup — so a cancelled steal can never leave the player invisible. |
| 9282 | `local function goToTreadmill()` | walk back to the treadmill once the egg is delivered so the next run starts from the speed machine. Looks the machine up under `World/Machines` and `__OBJECTS/Machines` with a hard-coded fallback position, drives with `AssemblyLinearVelocity` + `Humanoid:Move` for at most 25 s, and stops inside a 5-stud radius. |
| 9329 | `local function runToEgg(uid, egg)` | the outbound leg. If we spawn on the wrong side of the line it crosses to the safe side first (`stage = "safe"`), then runs at the egg: re-issues `takeEgg` every 0.1 s inside 9 studs, jumps when it stalls, and gives up after 120 s or on `state.Cancel`. Returns true once the egg is carried, or when we end up within 6 studs of it. |
| 9477 | `local function runStandalone(uid, cancelFn, useDecoy, toTreadmill)` | the body the two standalone delivery routes share. `useDecoy` hides the character behind a frozen clone for the whole run, `toTreadmill` walks back to the speed machine once the egg is delivered. Everything else is identical for both: drop a different egg we may already be carrying → `fpsOn` → `runToEgg` → `grab` → `instantTP` for the trip home, plus the cancel-poller task and the unconditional `fpsOff` / `dropClone` / `ReleaseCamera` teardown. Returns `ok and delivered`. |
| 9568 | `function E.instantTPRun(uid, cancelFn)` | Instant TP: `runStandalone(uid, cancelFn, false, false)` — no decoy, no treadmill. |
| 9572 | `function E.instantSteal(uid, cancelFn)` | the whole attempt: `spawnDecoy` → drop a different egg we may already be carrying → `fpsOn` → `runToEgg` → `grab` → `instantTP` for the trip home → `goToTreadmill` for the reset. Mirrors `E.deliver`'s shape, including the cancel-poller task and the unconditional `restoreAfterDecoy` / `fpsOff` / `dropClone` / `ReleaseCamera` teardown. Returns `ok and delivered`. |
| 9599 | `saeApi.SafeCarry.InstantTPRun = function(instantEgg, instantGen)` | the hub-facing entry point for Instant TP: reads the egg record's `Uid` and forwards to `InstantEngine.instantTPRun` with the standard `shouldCancelSteal` poller. Returns false for anything that is not a UID-carrying record. |
| 9609 | `saeApi.SafeCarry.InstantStealRun = function(instantEgg, instantGen)` | the hub-facing entry point for Instant Steal: reads the egg record's `Uid` and forwards to `InstantEngine.instantSteal` with the standard `shouldCancelSteal` poller. Returns false for anything that is not a UID-carrying record. |
| 9717 | `if saeApi.SafeCarry.Teleport then` | the egg was left on the ground (Anti Guard) and we walked back to it, so finish like the Normal mode does |
| 9856 | `local function deliverAttempt(deliveryEgg)` | delivery with analyzer; learns from the server's answer (see Tune) |
| 9863 | `if sc.Teleport and not saeApi.AntiGuard.Enabled then` | Instant TP without Anti Guard: nothing to wait for, so hop faster and trust the direct margin more |
| 9970 | `if saeApi.SafeCarry.Teleport and saeApi.SafeCarry.TpFpsCap ~= false then` | Instant TP: the 60 / 30 FPS battle from the very start of the steal, released when the steal is over |
| 10036 | `local isInstantSteal = saeApi.SafeCarry.InstantSteal == true` | one branch now covers both standalone routes: it picks `InstantStealRun` or `InstantTPRun` and calls it inside a `pcall`. The route runs itself to completion and the loop's own bookkeeping (`stopTeleport`, `Steal.Active = false`, `LastFinishedAt`) is done right here so the caller still sees a normally finished attempt. |
| 10035 | `if saeApi.SafeCarry.Teleport or saeApi.SafeCarry.InstantSteal then` | the steal loop's early exit for both standalone methods. It sits deliberately after `HoldBelt` (the belt is still held) and before `finishSteal`, so `flyAndGrabEgg` / `deliverAttempt` — and with them the whole SafeCarry plan — are never even built. |

## Steal Panel UI (Moon window) — now in `ui/Linkhive_StealPanel.luau`

The whole panel moved into its own module: the chrome, the pinned toolbar, the hero
card, the mode chips, the trip strip and the `ensureStealPanel` driver. **The line
numbers in this section are lines of `Linkhive_StealPanel.luau`.** The hub keeps only
`lib.stealPanelCtx` and the `lib.LoadUI("StealPanel", …)` call.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 354 | `local UC = ui.C` | Same control language as the main window's Airflow widgets: idle controls sit on the pale cream surface with dark text, an active control flips to the dark-amber accent with cream text, and Cancel keeps the semantic red on the same bright chrome. Nothing here is allowed to go black or purple. |
| 1062 | `local function mkBtn(parent, text, size, pos, anchor, style)` | Moon-style gradient pill button (same wrapper shape as the reference: Button/Gradient/Stroke/Label) with press feedback and a pulse played whenever its style changes (activation animation) |
| 1513 | `local function buildStealPanel()` | Steal Panel built on the same Moon window + widgets as the Events window |
| 1527 | `local page = tab.page` | pinned toolbar: the three things used all the time |
| 1537 | `local hero = Instance.new("Frame")` | hero card: picture of the strongest egg on the field right now |
| 1604 | `local modeBadge = Instance.new("Frame")` | small guide badge: shows the current mode and says it is edited with the Mode button next to it |
| — | `local helpButton = mkBtn(bar, "?", UDim2.fromOffset(24, 22), UDim2.new(1, -32, 0, 35)...` | "?" stays available for everyone and opens a short explanation of the delivery system |
| 1720 | `local branch = nil` | Mode opens a small card of option chips: "Deliver" (how the egg gets home) and "Go" (how you reach it) |
| 1833 | `local strip = Instance.new("Frame")` | trip strip: what the delivery is doing right now |
| 1947 | `local speed = tab:CreateSection({ Name = "Speed", Expanded = false })` | the panel's only compat section, and the reason the module's compat layer is slider-only: it drops sliders in and nothing else |
| — | `task.spawn(function()` | the panel only works while it is open; a closed panel costs nothing |

## ESP world tags — now in `ui/Linkhive_ESP.luau`

The whole ESP `do` block moved into its own module: the `espModule` primitives plus
the per-frame driver that billboards eggs, guards, players and lost parts. The hub
still owns the table (`espModule = { … }` at line 17472) and reads
`espModule.ReadToggle` / `espModule.Sequence` back off it, which is why the module
only *fills members* and never returns a replacement table.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 136 | `espModule.CreateTag = function(parent, maxDistance)` | one BillboardGui + frame per tracked object |
| 286 | `espModule.WatchGuards = function(guardEventCallback)` | re-scans the guard containers and re-tags as they respawn |
| 501 | `paletteForCategory = function(assetCategory)` | per-category colour, cached in `paletteCache` |
| 574 | `local applyTagSize, requestTagUpdate, resizeAllTags, espControls, normalizeInfoSet` | the tag sizing / visibility plumbing shared by every tag kind |

## Tabs — the sidebar, in creation order

Airflow appends a tab to the sidebar the moment `main.AddTab` is called, so the
tab order **is** the order of the `AddTab` calls. There is no reorder step and no
`Index` field: to move a tab, move its `AddTab`.

| # | Tab | Created at | Notes |
| ---: | --- | ---: | --- |
| 1 | **Home** | L957 | front page — greeting, account summary, live field egg stats |
| 2 | **Developer** | L957 | the team list |
| 3 | **Updates** | L957 | changelog feed |
| 4 | *Farm* (the default tab) | L962 | `cfg.DefaultTab`, the whole auto-steal / place / hatch / sell / fuse / favorite set |
| 5 | **Events** | L963 | parked: a Coming Soon notice only |
| 6 | Player | L14299 | ESP, movement, character, combat |
| 7 | Progress | L17264 | auto progression workers |
| 8 | Server | L17602 | hop, job id, rejoin |
| 9 | Misc | L18198 | performance + utility |
| 10 | Config | L999 | `buildConfigTab`, run at Finalize |
| 11 | **Webhook** | L20351 | Discord webhook config + sender — the only `lib.pendingTabs` entry |

The first three are listed in `lib.earlyTabs` (L49) and created by `lib:CreateWindow`
(L957) **before** the default tab, because they are the three the user should meet
first. Their section bodies are still built much later (L20039 onwards), which is why
the handles are kept in `lib.tabHandles` (L50) instead of being re-created: the
builder just looks the handle up. `lib.homeTab` and `lib.eventsTab` remain as
convenience aliases.

`Webhook` is the only late tab left. It is pushed onto `lib.pendingTabs` and created
by `Finalize` (L1057) right after `buildConfigTab()`, because its builder needs
locals that only exist once the main window is up. The loop reuses an existing
handle when there is one:

```lua
for _, lateTab in ipairs(lib.pendingTabs) do
    local late = lib.tabHandles[lateTab.name] or main:AddTab(lateTab.name, false, lateTab.name)
    lib.tabHandles[lateTab.name] = late
    if lateTab.build then pcall(lateTab.build, late) end
end
```

### Why the sidebar overflows — and what `revealTabs` does

Airflow's tab list is a `ScrollingFrame` sized `UDim2.new(1, 0, 1, -116)` inside the
window body, i.e. 364px tall at the default 640x480. Each tab button is 38px plus 4px
of `UIListLayout` padding, so **about eight tabs fit**. The hub used to have exactly
eight; adding three pushed the list past the fold, and because Airflow ships that
scroller with `ScrollBarThickness = 0` there was no visual hint that more tabs
existed. That is why Home / Developer / Updates "did not show up" in-game while a
mock run reported all eleven.

`revealTabs()` (L1034, `--!mv:vm skid`) is the guard. `Finalize` calls it once
immediately and once after a three-second delay (L1073–L1074), and it:

1. forces `Visible = true` on every `_button` in `afWin.Tabs`, so Airflow's intro
   stagger cannot leave a tab hidden. `_playIntro` hides each button and re-shows it
   on a `task.delay`, and that callback bails out early when `_button.Parent` is nil —
   a hidden tab button is otherwise unreachable;
2. raises `TabList.ScrollBarThickness` from 0 to 4 the first time it runs, so the
   tabs past the fold are both reachable and discoverable.

`main.AddTab` (L891) also reports rather than swallows a failure now: if
`afWin:CreateTab` throws, or returns nothing, the tab still registers in
`main.tabs` / `main.order` but `warn`s with the tab's label (L899 / L902). A tab that
is silently missing from the sidebar therefore names itself in the console.

Keep the sidebar list short, or keep anything important inside the first eight.

### The Predictor tab is gone

The old Predictor tab was deleted, not hidden, and `Webhook` took its slot. If you
are looking for predictor code, there is none left in the hub.

## Home tab — the front page

Built at L20038–L20133. Two sections, both `Expanded`:

- **Welcome** — three lines: the greeting, the account line, the session line.
- **Live Egg Stats** — what is on the field right now, plus a **Refresh stats** button.

Helpers, all `--!mv:vm skid`, declared just above:

| Line | Symbol | Role |
| ---: | --- | --- |
| L19890 | `eggDirectory()` | `tbl.Assets.Directory`, or `nil` when it is not a table |
| L19898 | `countKeys(value)` | `#`-safe key count (the tables here are dictionaries) |
| L19907 | `rarityChoices()` | rebuilds the rarity list **and** a name → number map from the directory, with the same ten-name fallback the hub uses; returns `RARE_OPTIONS, RARE_NUMBER_BY_NAME` |
| L19956 | `describeEgg(assetId)` | `assetId` → `displayName, rarityNumber, rarityName` |
| L19980 | `fieldRecords()` | `EggState.ReadFieldEggs().Records`, or `nil` |
| L19993 | `ownedEggCount()` | size of `Save.Get().Inventory` |
| L20002 | `formatClock(seconds)` | `1h 02m` / `2m 05s` / `9s` |
| L20012 | `formatBreakdown(counts, limit)` | `"Legendary (4), Rare (2), +3 more"` |
| L20031 | `greetingForHour(hour)` | "Still awake" / "Good morning" / "Good afternoon" / "Good evening" |

`rarityChoices()` exists because the hub's own `minRarityOptions` /
`rarityNumberByName` are declared in a block that closes long before this point
(see the `LocalShadow` note in *Verification*), so they are not in scope here.

**Refresh pacing.** `refreshHome(force)` (L20055) self-throttles: it returns
immediately unless `force == true` or two seconds have passed. It is called once
eagerly at build time (L20126), again by the button (`force = true`), and then on
every scheduler tick — where the two-second gate makes the tick nearly free. The
field read is `pcall`-wrapped, so a round that has not started yet shows a friendly
line instead of erroring.

The greeting reads `localPlayer.DisplayName or localPlayer.Name` and coerces with
a `type(...) == "string"` check before formatting. `DisplayName` is a plain string
in the real client, but the mock environment hands back a table, and a
`string.format("%s", <table>)` throws.

## Events tab — Rally Race and Event Shop

The Dr Scramble Lab & Mech section, its trade-in driver, the mutation controls, the
drone-hunt scheduler, the `EVENT_SECTIONS` redirect in `Tab:CreateSection` and the
`scrambleLabSection` handle were all removed by line range (~3,100 lines). What
replaced them is two sections, built at L20404–L20417 and owned by `lib.eventsTab`
(created at L1170).

**Rally Race.** A `Status` line (L20407), **Auto Rally Race** (L20557), **Auto Join
Race** (L20570) and a race-speed slider (L20579).

**Event Shop.** A `Status` line (L20414), **Auto Buy** (L20591), an offer dropdown
(L20600) and a button (L20609). `eventOffers` starts as a hardcoded list but is
replaced by `ReplicatedStorage.Data.RaceRally.OrderedOffers()` when that is
readable, so the dropdown tracks the live rotation.

**Race detection.** The scheduler never guesses whether an event is on — it reads
the game's own state. Blindly flying into the race map while no rally is running
was the bug this replaced, so the gate is explicit:

| Line | Symbol | Role |
| ---: | --- | --- |
| L20432 | `racePhase()` | `workspace.RaceTrack:GetAttribute("RacePhase")` — `Joining` / `Countdown` / `Racing` / `Results` |
| L20438 | `raceLive()` | true when `LocalPlayer:GetAttribute("RaceId")` is set, or a phase exists, or `workspace:GetAttribute("RaceRallyRunning")` is true |
| L20445 | `raceJoined()` | `LocalPlayer:GetAttribute("RaceId") ~= nil` — the server set it, so we are actually entered |
| L20450 | `raceStage()` | `"Racing"` once joined, else the phase, else `"Idle"`; this is what the `Status` line shows |

The scheduler body (registered at L20618) bails with
`"Waiting for a rally event to start"` and releases the `"rally"` movement owner
while `raceLive()` is false (L20631), so nothing tweens into the map early.
Joining goes through the `RaceRallyPortal` `ProximityPrompt` — which only exists
while the join window is open — rather than walking the track (L20648), and
navigation only starts once `raceJoined()` is true (L20706).

Behaviour is unchanged for every remaining section: the `EVENT_SECTIONS` redirect
only ever fired for sections that no longer exist.

## Webhook tab — Discord config and sender

Built at L20351–L20424; the sender machinery is L20212–L20350. It replaced the
Predictor tab and is now the last tab in the sidebar.

**What the user sees.** A `Discord Webhook` section (URL input, bot-name input, an
**Enable webhook** toggle), an `Events` section (**Steal success**, **Steal failed**,
**Rare egg** toggles plus a **Rare from** dropdown), and a `Test` section (a status
line, **Send test message**, **Clear status**).

**How it posts.** `webhookTick` (L20293) is registered on the scheduler (L20346)
and never touches the steal engine — it is a read-only watcher:

| Line | Symbol | Role |
| ---: | --- | --- |
| L20181 | `webhookState` | the last carried egg + the last `LastFinishedAt` it acted on |
| L20195 | `categoryForCarry(carryUid)` | `saeApi.SafeCarry.Category`, else a scan of `fieldRecords()` for the matching `Uid` |
| L20212 | `httpPostJson(url, body)` | resolves `request` / `http_request` / `getgenv().request` / `getgenv().http.request`, `pcall`s it, and treats a non-2xx `StatusCode` as a failure |
| L20248 | `webhookColour(kind)` | success `0x2E7D32` (green), failure `0xB3261E` (red), rare `0xFFC700` (the Linkhive yellow) |
| L20260 | `webhookSend(title, description, colour)` | builds the embed, rate-limits to one post per two seconds, then calls `httpPostJson` |
| L20293 | `webhookTick()` | the watcher — see below |

`webhookTick` watches `saeApi.Steal.CarryUid` while `Carrying` is true to remember
what was picked up, then watches `saeApi.Steal.LastFinishedAt` for a change. On a
change it posts the success or failure embed (per the toggles) and, if the egg's
rarity number is at or above the dropdown threshold, a second "rare egg" embed.
It only reads `saeApi` state and calls `saeApi.Toggle` — it never writes to the
steal engine.

**Safety.** Every read of a toggle goes through `saeApi.Toggle(handle, fallback)`,
so before the tab is built the handles are `nil` and `Toggle` returns the fallback
(`false` for the master switch) — nothing can post before the interface exists.
`webhookSend` refuses an empty URL, and the whole HTTP call is `pcall`ed.

## Developer tab

Built at L20146–L20179. One `Team` section: an intro paragraph, two **Placeholder
Developer** buttons and a credits line.

Both buttons use the same icon, `DEV_AVATAR` (L19887):

```lua
local DEV_AVATAR = "rbxasset://textures/ui/GuiImagePlaceholder.png"
```

`rbxasset://` is used (not `rbxassetid://`) because it needs no asset upload — it
is the built-in placeholder texture. Swap each to `rbxassetid://<id>` when the real
profile pictures exist. Airflow resolves icons from lucide names, a `lucide:`
prefix, `rbxassetid://`, `rbxasset://`, an `http` URL, or a sprite table.

## Updates tab and the changelog feed

Built at L20474–L20517; the fetch/parse pair is L20426–L20472.

**The feed.** `UPDATES_URL` (L20426) is `LH_UI_BASE .. "Linkhive_Updates.luau"`, i.e.

```
https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/Linkhive_Updates.luau
```

The file is the working example of the fetch, and lives in **both** repos like the
modules — `1linkhive/StealAnEgg/ui/Linkhive_Updates.luau` and `ui/` on
`afkar-gg/lhui`. It is fetched as raw text, cached to
`Linkhive/StealAnEgg/Linkhive_Updates.luau`, and parsed.

**Two accepted shapes.** `parseUpdateFeed` (L20430) tries `loadstring` first —
`lib.resolveLoadstring` is exposed for exactly this — and falls back to
`HttpService:JSONDecode`. So the feed may be either a Luau chunk that returns a
table (what the shipped file is) or a plain JSON document:

```lua
return { Version = "3.4.0", Released = "2026-02-14", Changes = { ... } }
-- or, equivalently:
{ "Version": "3.4.0", "Released": "2026-02-14", "Changes": [ ... ] }
```

**Contract.** `Version` (string), optional `Released`, and `Changes` — a list whose
entries are either plain strings or `{ Type = "...", Text = "..." }`. `Type` is
rendered in brackets, e.g. `3. [Added] Home tab: greeting, ...`. Both key spellings
(`Changes` / `changes`, `Version` / `version`, …) are accepted.

**Fetch order** (`fetchUpdateFeed`, L20446): read the disk cache → `game:HttpGet`
the URL → if the remote text differs from the cache, rewrite the cache → parse the
remote → parse the cache only if the remote was unusable. Network-first, same
policy as `fetchRemoteSource`.

**Rendering.** The section shows a version line, the numbered change list, the
source URL, and a **Check for updates** button that re-runs `loadFeed()`. The feed
is loaded once when the tab is built, so the changelog ships without a client
update — bump `Version` and prepend a `Changes` entry in `Linkhive_Updates.luau`.

## Anti-Guard floating window and guard hooks

The window itself moved into `ui/Linkhive_AntiGuard.luau`; the guard *logic* — the
carry watch, the disguise, the options, `antiGuard.Fire` — stayed in the hub. Lines
marked *(hub)* are `LH.lua`; the rest are the module.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 19308 *(hub)* | `colorPalette = {` | Anti-Guard floating window. Same bright yellow scheme as the main window -- the card is the logo yellow, the text is dark, and the accents are dark amber. Kept in the hub and handed over as `ctx.colorPalette`, because the theme hook mutates it in place. |
| 118 | `local ImageLabel = createInstance("ImageLabel", Frame3, {` | Linkhive logo |
| 235 | `setFlashRequest = function(flashColor, flashHold)` | one-shot flash on the border; the module hands it back so the hub's carry watch can signal good / bad / work |
| 406 | `local function repositionPanel()` | keeps the pill clear of the hotbar / backpack by measuring the tracked PlayerGui objects |
| 455 | `local function renderAntiGuard(deltaTime)` | per-frame driver; its connection goes into the shared `guardConnections` sink |
| 481 | `antiGuard.ShowPanel = function(panelShown)` | the hub's "Anti Guard Panel" toggle drives this |
| 19481 *(hub)* | `if not disguiseCharacter or not currentCamera or carryState.Disguise or not saeApi.SafeCarry.Teleport then` | the camera lock of Anti Guard only exists in Instant TP |
| 19695 *(hub)* | `if saeApi.SafeCarry.LineDrop then` | Instant TP / Delivery Stop: Anti Guard stops in front of the line and stays there (no return to the start), then the delivery takes over from there |
| — *(hub)* | `if saeApi.SafeCarry.Teleport and type(optionsCopy.Steps) == "table" then` | Instant TP: the guard run is squeezed to half the time so the guard has no time to hit us |
| 20053 *(hub)* | `antiGuard.Fire = function()` | lets the delivery start the guard run again at every stop on the way home |

## Startup cost, window toggle, Steal Panel mount and the rally lap

Four fixes that landed together. The line numbers are hub lines in the cleaned
`LH.lua`.

### Parallel remote-source prefetch

The Airflow library plus the six `ui/Linkhive_*.luau` modules are ~250 KB and used
to be fetched one `game:HttpGet` after another, which cost ~3s of every cold start.
`game:HttpGet` *yields*, so firing all seven requests at once genuinely overlaps the
round trips (measured in-client: 6 modules sequential 2.42s vs parallel 0.41s).
Semantics are unchanged — the network still wins over the disk cache, so an update
still takes effect on the next launch. `fetchRemoteSource` now prefers the
prefetched body and only falls back to its own request when the URL was never
queued.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 198 | `local prefetched = {}` | URL -> body map filled by the background fetches; `false` means "in flight" |
| 200 | `local function prefetchStart(url)` | kicks one non-blocking fetch; idempotent per URL |
| 211 | `local function prefetchWait()` | barrier — `prefetchWait()` sits at the top of the Airflow block, and the six UI modules are queued right after `LH_UI_FILES` is declared, so all seven overlap |
| 214 | `prefetchStart(AIRFLOW_URL)` | the Airflow library is queued before the UI module list exists |
| 215 | `for _, uiFileName in pairs(LH_UI_FILES) do` | queues the six UI modules; they are only *started* here, nothing waits yet |

### Frame-budgeted UI construction

Airflow's own build pass called `task.wait(UI_BUILD_DELAY)` after **every** element,
and `task.wait(0.01)` is one whole frame (~16ms). With 25 sections and ~166 controls
that is where most of the startup time went — the build spent the frame asleep
instead of building. `uiBuildYield()` now only yields once the frame's budget
(`UI_BUILD_BUDGET`) is actually spent, so the client keeps rendering while the build
finishes several times sooner. Measured live: `Finalize`'s primary-tab pass 5.73s ->
4.27s, the deferred remaining-sections pass 4.80s -> 3.20s.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 425 | `local UI_BUILD_BUDGET = 0.014` | per-frame build budget; ~84% duty cycle against a 60 FPS frame |
| 427 | `local function uiBuildYield()` | yields only when the budget is gone; also resets the frame stamp after the wait |
| 1349 | `for _, sec in ipairs(primarySections) do` | the old "yield after the first 5 items" special case is gone — with a budget those 5 cost well under one frame |
| 21211 | `task.delay(0.6, function() pcall(loadFeed) end)` | the changelog fetch is a network round trip the window does not need; it used to stall the synchronous pending-tab pass for 0.85s |

### Main-window minimise / expand animation

`fastToggle` used to only flip `Root.Visible`, so the window popped in and out with
no animation at all. Airflow's native `h:Toggle` is not an option: it tweens the
window-wide `UIScale`, which re-measures and re-lays out all ~11k descendants every
frame — that is the hitch. The replacement animates **Position only** (a 36px slide)
plus the `Shadow` ImageLabel's opacity. A Position change never alters a size, so no
layout is invalidated. In-flight tweens are cancelled on every toggle so a rapid
minimise/expand cannot leave the window stranded off its home position, and the home
position is re-captured on close (so dragging still works). Measured live: frame time
during the animation 37.9ms avg vs 39.9ms idle — i.e. no measurable cost.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 1111 | `local SLIDE = 36` | horizontal travel of the slide, in pixels |
| 1149 | `afWin.Toggle = fastToggle` | also written onto the metatable so `meta.Toggle` resolves to the animated version |

### Steal Panel never appeared — `gui` was out of scope

The Steal Panel frame was created with **no parent**. `stealPanelCtx` was built at
the bottom of the file but passed `gui = gui`, and that `gui` was the local declared
inside the big loader `do` block — which closes at line 1326. Everything after it
therefore read the *global* `gui`, which is `nil`. `newToolWindow` does
`Instance.new("Frame", gui)`, so the frame was orphaned: built, populated, and never
rendered. The module itself was fine (`lib.LoadUI("StealPanel", …)` returned both
exports) — which is why the mock suite passed and why executing the raw module by
hand changed nothing. `lib.Gui` is the surviving handle.

The same block boundary is worth remembering: `store`, `setStored`, `pathKey`,
`UIS`, `TweenService` and friends are all out of scope after line 1326. The ctx
survives only because it reads them back through `lib.UIConfig` / `lib.uiCtx`.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 17545 | `ui = lib.UI, gui = lib.Gui, services = lib.uiCtx and lib.uiCtx.services,` | `lib.Gui` (set at the top of the loader) instead of the dead local `gui` |

### Auto Rally flew back and forth

`ClaimMovement(owner)` returns `true` when the owner is *already* that owner, so on
every scheduler tick the rally callback re-claimed movement, bumped `rallyGen`,
cancelled the lap in flight and restarted it from checkpoint 1. The rally task is
re-woken by any other worker's `scheduler.Wake()` (gap 0.35s) or after 5s idle, so
the character was yanked back to the start of the track over and over — the
back-and-forth tweening. One lap now runs at a time (`rallyRun`), a finished or
failed lap sets a short cooldown before the next one, and a checkpoint that cannot be
reached breaks the loop instead of blasting through the remaining 75.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 20778 | `if rallyRun then` | one lap at a time; `lapCooldownUntil` gates the restart after a lap |
| 20817 | `local lapFailed = false` | `FlyDirect`/`FlyTo` now return whether the checkpoint was reached; a miss breaks the lap and sets a longer cooldown |
| 20846 | `rallyRun = false` | cleared on every exit path — the lap end here, the empty-spline branch at 20811, and the `not raceLive()` reset at 20686 — so the guard cannot wedge |
| 20684 | `if not raceLive() then` | resets `rallyRun` / `joinRun` / the cooldown so the next event starts promptly |
| 20737 | `if joinRun then` | the join flight gets the same treatment — it used to re-spawn `FlyDirect` on every tick |

## Verification

Every change to the hub is checked with the same four gates before it is committed.
All four must be clean.

| Gate | Command | Pass condition |
| --- | --- | --- |
| Parse | `random/luau-compile.exe --binary 1linkhive/StealAnEgg/LH.lua` | exit 0 |
| Types / lints | `random/luau-analyze.exe <file>` | see below |
| Adapter smoke | `python tests/gen_adapter_smoke.py && cd tests && ../random/luau.exe adapter_smoke.luau` | `154 passed, 0 failed` / `SMOKE OK` |
| Whole hub | `node tests/run_test.js 1linkhive/StealAnEgg/LH.lua` | no `MOCK ERROR`, and the tab list matches the expected order |

**The analyzer is diffed by message, never by line.** Line numbers move with every
insertion, so the comparison strips them
(`sed -E 's/^.*\.lua\([0-9]+,[0-9]+\): //' | sort | uniq -c`) and diffs the two
histograms. An edit is rejected if it adds a new `UnknownGlobal`, `LocalShadow`,
`GlobalUsedAsLocal` or `UninitializedLocal`. Everything else is pre-existing noise
and is left alone.

Two entries in that noise are worth naming, because both are false positives:

- **`CommentDirective: … placed after the first non-comment token`** — one per
  `--!mv:*` directive. That is Luau's own file-directive lint (`--!strict`,
  `--!nocheck`); it does not know about MoonVeil. At runtime the line is just a
  comment, and MoonVeil consumes it before Luau ever sees it.
- **`LocalShadow` on `gui` / `CoreGui`, `LocalUnused` on `WebSocket` / `C` /
  `restored` / `teleportDeadline`** — all pre-date this work.

The `LocalShadow` warning is also the reason the Home tab has its own
`rarityChoices()` helper: the hub's `minRarityOptions` and `rarityNumberByName` are
declared inside a block that spans roughly L1089–L17220, so a new local of the same
name further down would shadow a global and trip the analyzer. Rebuilding the list
from `tbl.Assets.Directory` avoids the clash and keeps the two definitions
independent.

**The mock environment is not the client.** `tests/mock_env.luau` is a stand-in, and
it differs from Roblox in places — notably `LocalPlayer.DisplayName`, which is a
table there and a string in game. Treat a mock failure as a lead, not a verdict:
check whether the line can actually throw in the real client before "fixing" it.

### The Steal Panel mirror

`ui/Linkhive_StealPanel.luau` had drifted: commit `41a2a97` changed the panel in
this repo (a `pcall` around `Method.Apply`, `openStealPanel(true)` on the restore
path, comments stripped) but the `lhui` mirror was never updated, and the runtime
fetches from `lhui` — so the game was still serving the older panel. Both copies are
now byte-identical again. Check this after **every** UI commit:

```bash
for f in Linkhive_UI Linkhive_Overlays Linkhive_Dock Linkhive_StealPanel \
         Linkhive_AntiGuard Linkhive_ESP Linkhive_Updates; do
  cmp -s "1linkhive/StealAnEgg/ui/$f.luau" "$TEMP/lhui/ui/$f.luau" \
    && echo "OK   $f" || echo "DIFF $f"
done
```

## Blatant delivery — the yslem relay (`relayFlow`, LH.lua ~11390)

`plantClown` (LH.lua ~11375) and `relayFlow` (~11390) are the port of the standalone
`yslemEgg_InstantTP_Standalone.lua` steal method. `instantTP` (~11805) hands the whole
delivery to `relayFlow` when `SafeCarry.Yslem` is set (Method = Blatant), right after
`fpsOn()`; everything else keeps the hop chain.

Why the port exists: the `DODGE_*` ladder at ~9806–9821 was declared in the hub but
never referenced — `relayFlow` had been dropped on the way in, so Blatant was only the
cover UI plus an AntiGuard bypass on top of the plain `instantTP` hop chain. That chain
writes one `place()` per `HopGap` with a ~24-stud gap, and ends with a 70-stud
`PivotTo` rise inside `runHome`. The server reads that as a teleport and refuses the
claim, which is what surfaces as *"delivery failed"*.

The relay never jumps. Every frame it writes the body to
`startX + dir * travelled` with `travelled += speed * dt` — 5500 studs/s for the first
`DODGE_BURST_STUDS` (855), 2200 after that, descending over the last
`DODGE_DESCENT_STUDS` to `DODGE_DROP_POINT` (659.17, 70.83, -419.78) on lane
`DODGE_LANE_Z` (-382) at height `DODGE_Y` (152). Then:

1. hold at the drop spot until `firstPick + DODGE_MIN_DROP` (2.5 s) — the run-back gate;
2. `DropFieldEgg`, then poll `eggNow` for up to 1.2 s (a return to the nest aborts);
3. `plantClown` at the drop spot, `treadmillReset(budget)`;
4. re-place on the clown, wait `max(droppedAt + DODGE_REGRAB_WAIT, resetDoneAt)`, `burst()` the egg back;
5. tween to `bank` — `semi.Home` (the frozen player's spot) or `RELAY_SAFE`
   (542.93, 71.5, -405.58) — at `DODGE_CRUISE_SPEED`, and wait up to 8 s for
   `FieldEggRedeemVerdict`.

The bank sits ~9 studs inside the separation line (X = 552.20), so the claim fires on a
carry that has been moving the whole way. `runHome` stays as the last-resort fallback
when the safe-zone deposit never arrives.

### Why Blatant's regrab used to be slower than Delivery Stop's

Delivery Stop regrabs inside `LineDropHome` (~8701 `SafeCarry.Regrab`) with no belt
reset at all, so its drop→regrab gap is just `chaseAndGrabEgg`. Blatant has to run
`treadmillReset` in that same gap, and that block had drifted a long way from the
standalone it was ported from:

| | standalone `yslemEgg` | hub before | hub now |
| --- | --- | --- | --- |
| mount confirm window | `0.7 s` | `max(2.5, 5·ping)` | `min(budget, max(0.7, 4·ping))` |
| doff confirm window | `0.7 s` | `max(2.0, 4·ping)` | `min(budget, max(0.7, 4·ping))` |
| whole block | uncapped | uncapped | `budget` = `DODGE_REGRAB_WAIT + 0.6` |
| `place(stand)` per loop pass | no | yes | no |
| snapshot probe before the wear | no | yes | no |

`244f6dc` ("Sync Blatant steal method in LinkHive with yslem.luau") is the commit that
raised both windows, so the worst case went from `0.7 + 0.25 + 0.7` to
`2.5 + 0.25 + 2.0` = **4.75 s** — measured live at 1.72 s on a refused wear, and that
whole stall sits between the drop and the regrab, i.e. in the one window where the egg
can snap back to its nest.

Two more things were serialised into that window: the post-drop `eggNow` poll ran on
`wait(0.1)` for up to 3 s (now `Heartbeat` for 1.2 s), and the fixed `DODGE_REGRAB_WAIT`
was an absolute deadline, so an overrunning reset silently *shortened* the mandatory
floor instead of extending the gap. It is now
`max(droppedAt + DODGE_REGRAB_WAIT, resetDoneAt)`: never earlier than the floor, never
waiting twice when the reset already ate it.

**The wear is refused during a real trip.** Live runs log
`treadmill reset: worn=false, taken off=true` — the server declines `AskWearStill` for
the body mid-relay (hidden rig, frozen camera, post-`postClone`), and the delivery banks
anyway. So the block is dead time in practice: the reset now gives up after one
confirmation attempt instead of re-asking until the window expires, skips the doff loop
when nothing was mounted, and sets `state.BeltRefused` so later attempts in the same
trip skip it outright. `runTrip` clears that flag at entry.

**One wear call, not a poll loop.** The mount loop used to re-send the wear after every
inconclusive answer *and* call `treadmillMounted()` inside the loop as a snapshot probe.
On this server a round trip is ~0.32 s (`AskWearStill` 319 ms, `AskRenderSnapshot`
283 ms, `AskDoff` 165 ms at 41–49 ms ping), so the probe alone could spend the whole
window before the second wear ever left — measured live at 1.33 s for a block whose two
windows are 0.7 s each. The shape is now: one wear call; a plain refusal is the server
answering, not a lost packet, so only an inconclusive reply (`nil` or a thrown call) is
worth a second try; the snapshot probe is a last resort outside the loop. The refusal
log carries the actual reply so the next live run says which branch the server took.

**What is left in the gap.** `DODGE_REGRAB_WAIT` is 1.04 s, so a reset that finishes in
under that is free — it overlaps the mandatory floor. Post-drop the measured split is
roughly `0.3 s` (one `eggNow`) + `0.9 s` (reset: `place(stand)`, `0.12` settle, one wear
round trip) ≈ 1.2 s, which overruns the floor by only ~0.2 s. The remaining cost is the
`place(stand)` / `place(back)` pair itself: two large positional jumps between the drop
and the regrab that Delivery Stop never makes. Removing them would need to know whether
the server grants the wear from wherever the body already is, which the logged reply will
answer before anyone touches the code.

**Live answer: the reply is `false`, and the block is skipped for 60 s.** Measured
`refused the wear after 0.42 s (reply false)`, `0.32 s`, `0.62 s` — a conclusive
answer, so neither the retry loop nor the snapshot probe earns its keep. But shrinking
the block further would buy nothing, because it already lands inside the 1.04 s floor.
What *does* cost something is `place(stand)`: one large unexplained teleport in the
window where the server is already reclaiming the egg. So the refusal memo became a
timed backoff — `state.BeltRetryAt = os.clock() + BELT_RETRY_AFTER` (60 s) — instead of
a per-trip boolean, and `runTrip` no longer clears it. On a server that refuses the
wear, the stand trip now happens about once a minute instead of once per trip. On a
server that grants it, the first trip after the window still pays the full reset, so
the baseline-adoption behaviour is preserved.


## Retry after a refused Blatant delivery

`runStandalone` was split into two functions (LH.lua ~13501, body `runTrip` ~13159):

* `runTrip` — the old body, still `--!mv:vm skid`, with the `state.Busy` check and both
  `state.Busy` writes removed.
* `runStandalone` — a thin `--!mv:omit` wrapper that owns `state.Busy`:

```lua
state.Busy = true
local okRun, delivered = pcall(runTrip, uid, cancelFn, useDecoy, toTreadmill)
state.Busy = false
```

`state.Busy = false` used to be the last statement of the function, so any throw outside
the per-attempt `pcall` left it `true` forever. `runStandalone` then returned `false` on
every later call and the hub stopped stealing for the rest of the session — which reads
as "it does not steal again after the first try". The wrapper makes the latch impossible
and turns a crash into a normal failed attempt.

The retry gate (`willRetry`, ~13371) no longer treats *"egg disappeared from field"* as
fatal. That string is produced when `eggPosition(uid)` misses, and right after a refused
delivery the egg can sit off the snapshot for a moment while the server re-slots it. The
standalone (`stealAndDeliver`, yslemEgg ~3812) never had that early-out. Now the hub
waits up to 1.2 s in 0.4 s steps for the egg to reappear, and only then gives up. The
heavy "treadmill then retry" restart is skipped in that case, because the body has not
moved and the belt is not involved.

`slog` prints one `retry gate: …` line per attempt (delivered / cancel / died / gone /
attempt / verdict), so a live run says exactly which condition stopped the retry.

Two smaller retake fixes, taken from the upstream `7c6d0da` "long-distance steal retake"
commit:

* `regrab` (~10928) asks `promptNear(r.Position, 16)` first and only falls back to
  `eggNow` / `eggPosition`; a stale far position no longer aborts the retake.
* `grab` (~10856) and `relayFlow`'s `burst` (~11464) fire the prompt at 16 studs instead
  of 10. The egg is re-taken right after a drop, when it is still settling.

## Per-frame pcall closures

The project rule is that a per-Heartbeat loop never builds `pcall(function() … end)`.
Three sites still did, and all three are now hoisted:

| site | was | now |
| --- | --- | --- |
| `burst` (~11464) | closure per frame re-reading the Humanoid and setting the 45-stud hop | `hopHumanoid(part, humanoid)` (~2001) |
| `relayFlow` ragdoll guard (~11444) | closure per frame zeroing both velocities | `zeroPartVelocity` (~1940) |
| `ragdollWait` (~10828) | same | same |

`burst` also hoists `Vector3.new(0, 3.2, 0)` and `Vector3.new(0, 3, 0)` out of the loop.

## MoonVeil directive audit

`random/mv_audit.py <file>` checks every `--!mv:*` against the placement rule (a
directive must sit directly above `local function N(` / `function N(` /
`local N = function(`; dotted assignments, `T:M()` and bare `x = function()` are
flagged). Current state of `LH.lua`: 534 directives — 413 `--!mv:omit`, 121
`--!mv:vm skid`, 0 misplaced except two inert leftovers that predate this pass:

* ~3971 `--!mv:omit` above `local ISLANDS = {` — a table literal, so the directive
  cannot attach to a function and is ignored by the obfuscator.
* ~4715 `--!mv:omit` above `local stealCoverStage = 1` — same.

Both are left alone on purpose: they are inert, and deleting them changes the
obfuscator's output for no gain. Every function that runs a Heartbeat loop is already
`--!mv:omit` (`instantTP`, `relayFlow`, `runHome`, `runToEgg`, `grab`, `dodgeRoute`,
`goToTreadmill`, …), so the hot path pays no VM cost.
