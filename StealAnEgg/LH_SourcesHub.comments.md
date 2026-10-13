# LH_SourcesHub.lua — inline notes

Every comment that used to live inside `LH_SourcesHub.lua` was moved here, so the
script itself stays clean. The Lua source keeps only the functional `--!mv:*`
directives.

**How to read this file.** Line numbers refer to the cleaned `LH_SourcesHub.lua`.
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
└── Linkhive_ESP.luau          (2,464 lines) espModule primitives + world tags
```

These `ui/` files are the **working source** (edited and version-controlled together
with the hub). The **runtime** fetches them from the published mirror
[`afkar-gg/lhui`](https://github.com/afkar-gg/lhui) — `ui/*.luau` on `main`. A UI change
therefore has to land in **both** places to take effect in-game: edit here, then publish
to `lhui` (see rule 8).

`LH_SourcesHub.lua` names them and loads them; it never contains their bodies:

| Hub symbol | Line | Role |
| --- | ---: | --- |
| `LH_UI_BASE` | 233 | raw-URL prefix the modules are fetched from — `https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/` |
| `LH_UI_FILES` | 234 | module name → file name (the six files above) |
| `LH_UI_CACHE_PREFIX` | 242 | disk-cache key prefix (`Linkhive_UI_`) |
| `fetchRemoteSource` | 155 | network-first fetch: `game:HttpGet` wins, the disk cache is only the offline fallback, and the cache is rewritten whenever the source changed |
| `fetchRemoteModule` | 247 | `fetchRemoteSource → loadstring → call` |
| `loadUI(name, ctx)` | 265 | memoised; exposed as `lib.LoadUI`; returns `nil` + warns on failure |

Load sites: `loadUI("UI", uiCtx)` L305 · `loadUI("Overlays", …)` L339 ·
`loadUI("Dock", …)` L1011 · `lib.LoadUI("StealPanel", …)` L814 & L21812 ·
`lib.LoadUI("ESP", …)` L21799 · `lib.LoadUI("AntiGuard", …)` L25873.

### Rules for every AI agent / assistant

1. **`ui/*.luau` is the single source of truth for UI.** Do not re-inline a surface
   back into `LH_SourcesHub.lua`, and do not "fix" a UI bug only inside the hub — the
   hub has no UI body left to fix.
2. **Edit the module, then keep every reference consistent and up to date.** A UI
   change is not finished until all of these agree:
   - the module file in `ui/`;
   - its ctx contract (the header block lists every `ctx.*` key it reads);
   - the hub call site that builds that ctx (`uiCtx` L295, `espCtx` L21778,
     `stealPanelCtx` L21803, `antiGuardUiCtx` L25850, and the inline Overlays / Dock ctxs);
   - this document (the *UI modules* table, the per-surface sections, the line anchors);
   - `AGENTS.md` when the change alters an architecture-level fact.
3. **Renaming or adding a module is a three-point edit:** the file in `ui/`, the
   `LH_UI_FILES` entry (L234), and the matching `loadUI(...)` call site.
4. **Every module stays `return function(ctx) -> table`.** All outer-scope
   dependencies are injected through `ctx`; a module must never reference a hub local
   by name — it runs in a different chunk and cannot see them.
5. **Preserve the `--!mv:omit` directives** on extracted functions — dropping one
   re-obfuscates code that must stay plaintext. The directive must sit directly above
   a `local function` / `function name()`; never on an assignment whose right-hand side
   is an anonymous function, and never on a colon-method (`function T:M()`), because the
   plaintext emission loses the implicit `self`.
6. **Keep the two palettes in sync.** The `C` table (now in `Linkhive_UI.luau`) and the
   Airflow theme table in the hub (L201) describe the same "Beeswarm" scheme in two
   vocabularies; a colour change has to land in both.
7. **Re-verify after any edit:** `luau-compile --binary` (exit 0) on the edited module
   *and* on `LH_SourcesHub.lua`, then regenerate + run the adapter smoke test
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
- [Anti-Guard floating window and guard hooks](#antiguard-floating-window-and-guard-hooks)

---

## Header, anti-tamper and loader

| Line | Code anchor | Note |
| ---: | --- | --- |
| 8 | `LinkhiveAD.cr = (typeof(cloneref) == "function") and cloneref or function(x) return x...` | Layer 1 — cloneref |
| 9 | `LinkhiveAD.ncc = (typeof(newcclosure) == "function") and newcclosure or function(f) r...` | Layer 2 — newcclosure |
| 10 | `local names = {"Handle","Weld","Attachment","Joint","Motor","Bone","RootConstraint","...` | Layer 3 — pseudo-legit part names |
| 14 | `function LinkhiveAD.jitter(base, amp)` | Layer 6 — jitter helper |
| 18 | `pcall(function()` | Layer 7 — script-source evasion |
| 32 | `pcall(function() local o = game:GetService("CoreGui"):FindFirstChild("LinkhiveGui"); ...` | clean relaunch: drop any previous Linkhive interface |
| 39 | `local getconnections, queue_on_teleport, queueonteleport, loadstring, WebSocket, syn,...` | Not available to the script (nothing may load remote code, open sockets, queue itself on teleport or disable the game's own connections) |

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
| 45 | `mainWindow = nil,` | fields assigned further down (declared here so the whole adapter shares one shape) |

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
| 111 | `local gui = Instance.new("ScreenGui")` | the one overlay container the hub still builds itself (banners, badges, the steal panel, the dock) |

### UI modules: fetch, cache only as a fallback, load

| Line | Code anchor | Note |
| ---: | --- | --- |
| 155 | `local function fetchRemoteSource(url, cacheName, minLength, validate)` | the single fetch primitive: tries `game:HttpGet` first and accepts the result only when it passes `minLength` + `validate`, rewrites the disk cache when the source changed, and falls back to `readfile` only when the network result is unusable. Network-first is deliberate — a cache-first read pinned the hub to a stale module forever (the Steal Panel fix shipped but the runtime kept loading the pre-fix copy). |
| 233 | `local LH_UI_BASE = "https://raw.githubusercontent.com/afkar-gg/lhui/refs/heads/main/ui/"` | the raw URL prefix the six modules are fetched from; `LH_UI_FILES` names them appended to it |
| 247 | `local function fetchRemoteModule(fileName)` | `fetchRemoteSource` → `loadstring` → call — the same shape as the Airflow fetch below |
| 265 | `local function loadUI(name, ctx)` | memoised per name; returns `nil` (and warns) when the fetch or the build fails, so the hub degrades instead of throwing |

### Airflow-UI: fetch, cache only as a fallback, load

| Line | Code anchor | Note |
| ---: | --- | --- |
| 123 | `local AIRFLOW_ICON = "rbxassetid://95796400321273"` | Linkhive icon |
| — | `pcall(function()` | drop any previous Airflow window (the ScreenGui carries the window name) |
| — | `local ok, res = pcall(function() return ls(src)() end)` | loadstring returns the chunk; it has to be called to get the table |
| — | `if Airflow then` | register the Linkhive theme and make it the active one |
| 201 | `Airflow:AddTheme("Linkhive", {` | Same scheme as the `C` palette above, in Airflow's vocabulary. `Background` is the logo yellow, so the window reads bright; the panels/rows are pale cream on top of it, all text is dark, and the accent is dark amber (a yellow accent would disappear on yellow). |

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
| 385 | `local airflowSections = {}` | The hub creates its sections up front but fills them in whatever order the logic happens to run (e.g. "Dr Scramble" is declared first yet its controls are built last). The original library gave every section its own frame, so that never mattered; Airflow appends by creation order, so building eagerly would detach controls from their heading. Every Airflow control is therefore queued on its section and flushed at Finalize, section by section. |
| 408 | `h._wantVisible = h._wantVisible ~= false` | an element shows only when its section is open AND its SubOf parent is on |
| — | `local function compatRow(section, cfg, height)` | (now in `Linkhive_UI.luau`) the hand-drawn row the tool panels use. The hub's own `Section:Create*` are Airflow-only now, so nothing in the hub calls it any more. |
| 455 | `h._controller = {GetValue = function() return value end}` | The hub reads toggle state through saeApi.Toggle / espModule.ReadToggle, which look at `_controller.GetValue` FIRST and return `false` (a boolean, so it short-circuits) when the controller is missing. Without this the whole Auto Steal / treadmill / place-egg logic believes every toggle is off. |

### tabs / sections

Airflow has no collapsible group, so a section is built at Finalize as a heading plus its queued controls, and a transparent button over the heading row toggles the whole group (the original library's Expanded behaviour). Every section starts expanded no matter what `Expanded` flag it was declared with -- several sections used to open collapsed on the first run. Clicking a heading still collapses/expands it at runtime.

The old hand-drawn fallback (`mode == "compat"`) was removed from the hub: every `Section:Create*` method now bails out with `if not self.afTab then return end`, and the only surviving compat layer is the slider-only one inside `Linkhive_StealPanel.luau`.

**Build pacing.** `lib:Finalize` no longer flushes every queued control in a single
frame. `Section:_afBuild(onStep)` runs its queue one entry at a time and calls
`onStep` after each; Finalize passes a `stepYield` that does
`task.wait(UI_BUILD_DELAY)` (`UI_BUILD_DELAY = 0.01`, L383). With ~116 controls that
spreads the build over ~116 frames instead of one long hitch — same UI, just streamed.
The delay is deliberately far below RideAPet/LH.lua's `0.08` because this hub has many
more controls; `0.01` is already one frame, so raise it for a gentler build and lower
it (or `0`) to make loading snappier. `onStep` is only supplied by Finalize — the
post-finalize `Tab:CreateSection` path calls `_afBuild()` with no argument and stays
synchronous.

### tool windows (the Steal Panel) — now in `ui/Linkhive_StealPanel.luau`

The floating panel and its chrome moved out of the hub. `lib.NewToolWindow` is a thin
delegate that forwards to the module through `lib.stealPanelCtx`, which the hub
publishes at line 21811 once its own locals exist (the ctx needs `saeApi`,
`espModule`, `stealPriority`, … so it cannot be built any earlier).

### window API

| Line | Code anchor | Note |
| ---: | --- | --- |
| 848 | `if afWin then` | Airflow paints every icon with the theme accent (ImageColor3 = Accent). That is right for its monochrome lucide glyphs, but the Linkhive logo is full-colour artwork: a tint multiplied into the logo's own amber background turns the whole icon muddy orange and the white bee all but disappears. Restore the logo's true colours on every ImageLabel Airflow renders it into (topbar logo, loading mark, open button) and keep it that way if Airflow re-tints it on a theme change. |
| 884 | `for _, d in ipairs({0.4, 1.5, 3.0}) do` | the loading overlay and open button can be built a beat later |
| 945 | `lib._finalized = false` | a fresh window starts a fresh (deferred) build |

### config sharing + dock — dock now in `ui/Linkhive_Dock.luau`

The floating Speed / Lock dock moved out of the hub. The hub keeps `lib.UIConfig`
(`store` / `setStored` / `pathKey`) so the dock and the Steal Panel persist their
values under the same keys as before.

## Globals, services and remote bindings

| Line | Code anchor | Note |
| ---: | --- | --- |
| 801 | `if lib._finalized then sec:_afBuild() end` | flush a section the moment it is created if Finalize already ran, otherwise defer it (see airflowSections above) |
| 1087 | `local function find(name)` | two remote names in the reference source are damaged ("...Finishaide"): fall back to the remote of the same family whose name has "Finish" |

## Delivery engine — modes, safe carry, analyzer and tuning

| Line | Code anchor | Note |
| ---: | --- | --- |
| 3630 | `saeApi.GoMethod = {` | four delivery modes. Instant TP and Instant Steal are standalone routes that never touch the SafeCarry plan (see *Instant-TP engine* below): Instant TP runs to the egg, takes it and hops home, Instant Steal adds the decoy and the treadmill. Delivery Stop hops home with stops on the way, Normal walks (Anti Guard is its own option). Go Method: how the character reaches the egg (Fly = the hub's tween above the ground, Run = on the ground) |
| 3651 | `saeApi.SafeCarry.Cap = function(ratio)` | one speed ceiling for the whole delivery, in every mode: 115% (hop distance is not a speed and keeps its own ratio) |
| 3792 | `saeApi.PostClone = function()` | clone left where the egg was taken (client side, removed when the delivery ends) |
| 3823 | `saeApi.ClearClones = function()` | removes every client-side copy of the player (Anti Guard's copy and the one left at the egg) |
| 3841 | `saeApi.SafeCarry.CarryFps = 35` | FPS dip while the delivery is running (restores the FPS Cap slider value afterwards) |
| 3852 | `cap.Gen = (cap.Gen or 0) + 1` | 60 / 30 FPS battle: the cap keeps flipping between the two values while it is on |
| 3893 | `LinkhiveLib.OnRefFps = function(ref)` | screen-aware default: 35 FPS on a 60 FPS screen, 70 on 120, and so on (only while the slider is untouched) |
| 3908 | `do` | ===== analyzer: records every delivery and copies a report to the clipboard ===== |
| 3967 | `A.GuardObjects = function()` | guards can live in several containers: look in all of them |
| 4227 | `A.Queues = { report = { Parts = {}, Next = 1, N = 4 }, scan = { Parts = {}, Next = 1,...` | reports are sent in 4 parts: each press copies the next one and says which it is two separate queues: the delivery report and the game scan never overwrite each other |
| 4235 | `text = string.gsub(text, "[^\n\32-\126]", "?")` | plain ASCII only (a cut in the middle of a multi-byte character makes setclipboard fail), parts are cut on line boundaries |
| 4305 | `local function hook(name, fn)` | server signals: everything that can explain a cancelled delivery |
| 4361 | `saeApi.MethodStats = {}` | ===== delivery tuning: the hop pacing and the walk speed go back a step after every server rejection and ===== return to their defaults after clean deliveries ===== |
| 4424 | `if saeApi.AntiGuard.Enabled and not saeApi.MethodApplying and saeApi.Method and saeApi.Method...` | Anti Guard only runs in Normal mode: selecting any other method (Instant TP / Delivery Stop / Instant Steal) switches it back off |
| 6297 | `if saeApi.SafeCarry.Teleport then` | Instant TP: also send the take request itself, both ways at once |
| 6721 | `local runHeight = (str3 == "safe" and safeCarry.Teleport) and 0 or safeCarry.RunHeight` | Instant TP only: the way back from the base side is always on the ground, in run |
| 7079 | `saeApi.SafeCarry.Regrab = function(regrabPlayer, uid, force)` | Instant TP without Anti Guard: the server let go of the egg on the way. Take it straight back, teleporting onto it when it is far and running to it when it is close |
| 7245 | `local crossCheckpoint = Vector3.new(x - 7, lineDropHome.Y, lineLaneZ)` | same arrival as Normal mode: first the checkpoint 7 studs past the line, then the base |
| 7254 | `if lineDropRoot.Position.X < x - 2 then` | Anti Guard already put us in the safe zone (past the line): do not jump back in front of it |
| 7316 | `if safeCarry.Teleport and landRoot.Position.X <= vector.X + 1 and landRoot.Position.Y...` | Instant TP: never jump backwards, if we are already closer to the line than the landing spot, stay |
| 7350 | `pcall(saeApi.PostClone)` | a clone stays where the egg was taken, the lag starts here |
| 7389 | `local checkRoot = saeApi.Root()` | failure detection: the server pulled us back (Relocate) or the body is far behind the hop target |
| 7455 | `pcall(function()` | go down to the ground, drop the egg, take it back, climb back to the lane |
| 7509 | `local held = 0` | nothing solid below (water / void): only a short pause, the egg is not dropped here |
| 7574 | `saeApi.ClearClones()` | arrived in front of the line: no copy of us may stay behind |
| 7598 | `if safeCarry.Teleport and not steal.Carrying then` | Instant TP: egg is down -> let go of everything (camera, clones, speed) and force the grab right away |
| 7615 | `if not saeApi.AntiGuard.Enabled then` | no Anti Guard: egg is back in the hands, go straight to the safe zone (line checkpoint, then home) |
| 7796 | `if safeCarry.Teleport and flag3 then` | Instant TP: if the server pulled us back while retaking the egg, go straight back to where it lies |
| 8017 | `homeStepSpeed, homeStepLane = 1, 0` | Instant TP without Anti Guard: straight line at full carry speed, no human slow-downs or zigzag |

## Instant-TP engine and the steal loop

| Line | Code anchor | Note |
| ---: | --- | --- |
| 8119 | `local InstantEngine = (function()` | the standalone's own engine. `E.deliver` is the instantTP hop-home routine on its own; `runStandalone` is the body the two standalone delivery methods share, and `E.instantTPRun` / `E.instantSteal` are the thin wrappers the hub calls. |
| 8133 | `SpeedCap = 1.15,` | never above 115% of the walk speed |
| 8134 | `HopRatio = 1.515,` | hop distance = walk speed * ratio (a distance, not a speed) |
| 8136 | `HopGap = 0.06,` | seconds between two hops (learned: grows after a pull-back, shrinks after a clean hop) |
| 8140 | `HopLift = 42,` | height of the hops above the start |
| 8141 | `LandOffset = 14,` | landing spot in front of the line |
| 8145 | `RegrabFar = 40,` | egg further than this: teleport onto it, otherwise run to it |
| 8146 | `Height = 70,` | the safe-zone run starts above the base and comes down (same as the hub) |
| 8182 | `pcall(function()` | the server pulling us back ("Relocate") is noted so the hop is simply repeated |
| 8202 | `local function promptNear(position, radius)` | the prompt of the egg itself (nearest egg prompt to the egg's position), never one of another egg |
| 8218 | `local function heldByMe(uid)` | the carried egg is welded to the character: used to catch a missed carry signal (same check as the hub) |
| 8328 | `local stealClone = nil` | a still copy of the player stays where the egg was taken during the flight; removed on arrival. The copy keeps its **Humanoid** (frozen, not destroyed) — the engine renders Shirt / Pants through it, so removing it left the copy naked — while its scripts, Animator and sounds are dropped |
| 8420 | `local dangerCache, dangerAt = {}, 0` | portals / arenas / teleporters are walked around (same list as the hub) |
| 8476 | `local function avoid(from, to)` | if the straight line crosses a danger zone, aim at the corner of it instead |
| 8516 | `local function eggNow(uid, cache)` | current position of an egg lying in the world (cheap), with the snapshot as fallback |
| 8536 | `local function grab(uid, timeout)` | take the egg that lies next to us (also used to take it back after the drop): follow it, fire its prompt and send the request |
| 8613 | `local function carrySpeed(distance)` | safe zone: same route as the Normal mode: checkpoint 7 studs past the line, then the base. Speed = the hub's carry plan (never above 115% of the walk speed), the run starts above the base and comes down. |
| 8616 | `local fast = base * 1.5` | SpeedRatio |
| 8617 | `local excess = 5.5 * base` | ExcessSeconds |
| 8638 | `local r = root()` | rise above the base first (no horizontal move), like the hub |
| 8647 | `local start = root()` | the speed is planned once, at the start, from the distance still to go (the hub does the same) |
| 8694 | `if state.Carrying and state.Delivered < started and not state.Cancel then` | still in the hands at home: put it down so the base takes it |
| 8715 | `local hopStep = math.max(walkSpeed() * CFG.HopRatio, CFG.HopMin)` | hops towards the line; a pull-back repeats the same hop with a longer pause (the pause is learned) |
| 8726 | `if not regrab(uid) then` | the server let go of the egg on the way: take it back right away |
| 8765 | `status("Instant TP: landing next to the line")` | landing in front of the line |
| 8769 | `if current and current.Position.X <= landing.X + 1 and current.Position.Y > landing.Y...` | never jump backwards: if we are already closer to the line than the landing spot, stay |
| 8793 | `if state.Carrying and not state.Cancel then` | drop at the line, take it back |
| 8821 | `releaseCamera()` | egg is down: let go of the camera and the copy, then take it back |
| 8823 | `local ok = false` | straight to the safe zone |
| 8831 | `-- ── Instant Steal:` | the standalone block. `runStandalone` is the body both standalone routes share — it never touches the SafeCarry plan: it hides the character behind a frozen decoy (Instant Steal only), runs to the egg, takes it, hops home with instantTP (egg put down at the line and taken straight back) and, for Instant Steal, walks to the treadmill for the next run. `E.instantTPRun` is Instant TP (no decoy, no treadmill), `E.instantSteal` is Instant Steal. Only ever entered from the Delivery Method dropdown; nothing else calls into this block. |
| 8892 | `local function spawnDecoy()` | clone the character, **keep the Humanoid but freeze it** (the engine draws Shirt / Pants through the Humanoid — destroying it left the decoy naked), strip the copy of scripts / Animator / sounds / decals, anchor it at a fixed CFrame and aim the camera at it, then hide every part of the real character (`LocalTransparencyModifier = 1`). A RenderStepped connection re-pins the clone and re-hides the character every frame, so the copy never drifts and the real body stays invisible. |
| 8968 | `local function restoreAfterDecoy()` | hand the camera back to our own Humanoid (or whatever it was looking at), un-hide the character and drop the clone. Called on every exit path — including the InstantEngine cleanup — so a cancelled steal can never leave the player invisible. |
| 9007 | `local function goToTreadmill()` | walk back to the treadmill once the egg is delivered so the next run starts from the speed machine. Looks the machine up under `World/Machines` and `__OBJECTS/Machines` with a hard-coded fallback position, drives with `AssemblyLinearVelocity` + `Humanoid:Move` for at most 25 s, and stops inside a 5-stud radius. |
| 9054 | `local function runToEgg(uid, egg)` | the outbound leg. If we spawn on the wrong side of the line it crosses to the safe side first (`stage = "safe"`), then runs at the egg: re-issues `takeEgg` every 0.1 s inside 9 studs, jumps when it stalls, and gives up after 120 s or on `state.Cancel`. Returns true once the egg is carried, or when we end up within 6 studs of it. |
| 9174 | `local function runStandalone(uid, cancelFn, useDecoy, toTreadmill)` | the body the two standalone delivery routes share. `useDecoy` hides the character behind a frozen clone for the whole run, `toTreadmill` walks back to the speed machine once the egg is delivered. Everything else is identical for both: drop a different egg we may already be carrying → `fpsOn` → `runToEgg` → `grab` → `instantTP` for the trip home, plus the cancel-poller task and the unconditional `fpsOff` / `dropClone` / `ReleaseCamera` teardown. Returns `ok and delivered`. |
| 9263 | `function E.instantTPRun(uid, cancelFn)` | Instant TP: `runStandalone(uid, cancelFn, false, false)` — no decoy, no treadmill. |
| 9270 | `function E.instantSteal(uid, cancelFn)` | the whole attempt: `spawnDecoy` → drop a different egg we may already be carrying → `fpsOn` → `runToEgg` → `grab` → `instantTP` for the trip home → `goToTreadmill` for the reset. Mirrors `E.deliver`'s shape, including the cancel-poller task and the unconditional `restoreAfterDecoy` / `fpsOff` / `dropClone` / `ReleaseCamera` teardown. Returns `ok and delivered`. |
| 9299 | `saeApi.SafeCarry.InstantTPRun = function(instantEgg, instantGen)` | the hub-facing entry point for Instant TP: reads the egg record's `Uid` and forwards to `InstantEngine.instantTPRun` with the standard `shouldCancelSteal` poller. Returns false for anything that is not a UID-carrying record. |
| 9311 | `saeApi.SafeCarry.InstantStealRun = function(instantEgg, instantGen)` | the hub-facing entry point for Instant Steal: reads the egg record's `Uid` and forwards to `InstantEngine.instantSteal` with the standard `shouldCancelSteal` poller. Returns false for anything that is not a UID-carrying record. |
| 9419 | `if saeApi.SafeCarry.Teleport then` | the egg was left on the ground (Anti Guard) and we walked back to it, so finish like the Normal mode does |
| 9558 | `local function deliverAttempt(deliveryEgg)` | delivery with analyzer; learns from the server's answer (see Tune) |
| 9565 | `if sc.Teleport and not saeApi.AntiGuard.Enabled then` | Instant TP without Anti Guard: nothing to wait for, so hop faster and trust the direct margin more |
| 9672 | `if saeApi.SafeCarry.Teleport and saeApi.SafeCarry.TpFpsCap ~= false then` | Instant TP: the 60 / 30 FPS battle from the very start of the steal, released when the steal is over |
| 9743 | `pcall(saeApi.SafeCarry.InstantTPRun, targetEgg, stealGen)` | the steal loop's early exit for Instant TP, mirroring the Instant Steal branch directly below it. The route runs itself to completion and the loop's own bookkeeping (`stopTeleport`, `Steal.Active = false`, `LastFinishedAt`) is done right here so the caller still sees a normally finished attempt. |
| 9758 | `if saeApi.SafeCarry.InstantSteal then` | the steal loop's early exit for Instant Steal. Both standalone methods are deliberately placed after `HoldBelt` (the belt is still held) and before `finishSteal`, so `flyAndGrabEgg` / `deliverAttempt` — and with them the whole SafeCarry plan — are never even built. |

## Steal Panel UI (Moon window) — now in `ui/Linkhive_StealPanel.luau`

The whole panel moved into its own module: the chrome, the pinned toolbar, the hero
card, the mode chips, the trip strip and the `ensureStealPanel` driver. **The line
numbers in this section are lines of `Linkhive_StealPanel.luau`.** The hub keeps only
`lib.stealPanelCtx` and the `lib.LoadUI("StealPanel", …)` call.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 389 | `local UC = ui.C` | Same control language as the main window's Airflow widgets: idle controls sit on the pale cream surface with dark text, an active control flips to the dark-amber accent with cream text, and Cancel keeps the semantic red on the same bright chrome. Nothing here is allowed to go black or purple. |
| 1103 | `local function mkBtn(parent, text, size, pos, anchor, style)` | Moon-style gradient pill button (same wrapper shape as the reference: Button/Gradient/Stroke/Label) with press feedback and a pulse played whenever its style changes (activation animation) |
| 1553 | `local function buildStealPanel()` | Steal Panel built on the same Moon window + widgets as the Events window |
| 1567 | `local page = tab.page` | pinned toolbar: the three things used all the time |
| 1577 | `local hero = Instance.new("Frame")` | hero card: picture of the strongest egg on the field right now |
| 1645 | `local modeBadge = Instance.new("Frame")` | small guide badge: shows the current mode and says it is edited with the Mode button next to it |
| — | `local helpButton = mkBtn(bar, "?", UDim2.fromOffset(24, 22), UDim2.new(1, -32, 0, 35)...` | "?" stays available for everyone and opens a short explanation of the delivery system |
| 1765 | `local branch = nil` | Mode opens a small card of option chips: "Deliver" (how the egg gets home) and "Go" (how you reach it) |
| 1880 | `local strip = Instance.new("Frame")` | trip strip: what the delivery is doing right now |
| 1995 | `local speed = tab:CreateSection({ Name = "Speed", Expanded = false })` | the panel's only compat section, and the reason the module's compat layer is slider-only: it drops sliders in and nothing else |
| — | `task.spawn(function()` | the panel only works while it is open; a closed panel costs nothing |

## ESP world tags — now in `ui/Linkhive_ESP.luau`

The whole ESP `do` block moved into its own module: the `espModule` primitives plus
the per-frame driver that billboards eggs, guards, players and lost parts. The hub
still owns the table (`espModule = { … }` at line 21681) and reads
`espModule.ReadToggle` / `espModule.Sequence` back off it, which is why the module
only *fills members* and never returns a replacement table.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 175 | `espModule.CreateTag = function(parent, maxDistance)` | one BillboardGui + frame per tracked object |
| 325 | `espModule.WatchGuards = function(guardEventCallback)` | re-scans the guard containers and re-tags as they respawn |
| 540 | `paletteForCategory = function(assetCategory)` | per-category colour, cached in `paletteCache` |
| 613 | `local applyTagSize, requestTagUpdate, resizeAllTags, espControls, normalizeInfoSet` | the tag sizing / visibility plumbing shared by every tag kind |

## Anti-Guard floating window and guard hooks

The window itself moved into `ui/Linkhive_AntiGuard.luau`; the guard *logic* — the
carry watch, the disguise, the options, `antiGuard.Fire` — stayed in the hub. Lines
marked *(hub)* are `LH_SourcesHub.lua`; the rest are the module.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 25782 *(hub)* | `colorPalette = {` | Anti-Guard floating window. Same bright yellow scheme as the main window -- the card is the logo yellow, the text is dark, and the accents are dark amber. Kept in the hub and handed over as `ctx.colorPalette`, because the theme hook mutates it in place. |
| 150 | `createInstance("ImageLabel", Frame3, {` | Linkhive logo |
| 268 | `setFlashRequest = function(flashColor, flashHold)` | one-shot flash on the border; the module hands it back so the hub's carry watch can signal good / bad / work |
| 447 | `local function repositionPanel()` | keeps the pill clear of the hotbar / backpack by measuring the tracked PlayerGui objects |
| 497 | `local function renderAntiGuard(deltaTime)` | per-frame driver; its connection goes into the shared `guardConnections` sink |
| 523 | `antiGuard.ShowPanel = function(panelShown)` | the hub's "Anti Guard Panel" toggle drives this |
| 25961 *(hub)* | `if not disguiseCharacter or not currentCamera or carryState.Disguise or not saeApi.SafeCarry.Teleport then` | the camera lock of Anti Guard only exists in Instant TP |
| 26175 *(hub)* | `if saeApi.SafeCarry.LineDrop then` | Instant TP / Delivery Stop: Anti Guard stops in front of the line and stays there (no return to the start), then the delivery takes over from there |
| — *(hub)* | `if saeApi.SafeCarry.Teleport and type(optionsCopy.Steps) == "table" then` | Instant TP: the guard run is squeezed to half the time so the guard has no time to hit us |
| 26533 *(hub)* | `antiGuard.Fire = function()` | lets the delivery start the guard run again at every stop on the way home |
