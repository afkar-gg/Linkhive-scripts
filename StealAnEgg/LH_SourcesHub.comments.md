# LH_SourcesHub.lua — inline notes

Every comment that used to live inside `LH_SourcesHub.lua` was moved here, so the
script itself stays clean. The Lua source keeps only the functional `--!mv:*`
directives.

**How to read this file.** Line numbers refer to the cleaned `LH_SourcesHub.lua`.
The *code anchor* column is the line each note describes — search for that snippet
in the source to jump straight to the block. Regions and sub-sections follow the
order of the script.

## Contents

- [Header, anti-tamper and loader](#header-antitamper-and-loader)
- [UI adapter — the Airflow bridge](#ui-adapter--the-airflow-bridge)
- [Globals, services and remote bindings](#globals-services-and-remote-bindings)
- [Delivery engine — modes, safe carry, analyzer and tuning](#delivery-engine--modes-safe-carry-analyzer-and-tuning)
- [Instant-TP engine and the steal loop](#instanttp-engine-and-the-steal-loop)
- [Steal Panel UI (Moon window)](#steal-panel-ui-moon-window)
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

The hand-drawn UI library that used to live inside this file has been removed. The interface is now rendered by Airflow-UI: https://github.com/PookiePepelsss/Airflow-UI fetched once from its raw GitHub source and cached to disk afterwards. Everything below is an adapter. It keeps the exact API the Linkhive logic was written against (CreateWindow / CreateTab / CreateSection / CreateToggle / CreateSlider / CreateDropdown / CreateMultiDropdown / CreateText / CreateButton / CreateInput / CreateState / CreateExclusiveGroup / Notify / Finalize) and forwards it to Airflow, wearing the Linkhive (Steal An Egg) "Beeswarm" branding and palette. No network access beyond the one-off library fetch.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 45 | `mainWindow = nil,` | fields assigned further down (declared here so the whole adapter shares one shape) |

### persistence (local config file, same keys as before)

### Linkhive "Beeswarm" palette.

The window itself is painted the logo's own yellow, rgb(255,199,0), so the chrome is BRIGHT and every foreground is dark. Surfaces are steps of that same hue: pale cream for panels and rows, deeper amber for insets and tracks. The accent is a dark amber rather than yellow, because a yellow accent would vanish against a yellow window. Nothing drifts blue or grey.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 100 | `BG       = Color3.fromHex("#FFC700"),` | surfaces: one hue, brightest at the window, lighter/darker steps around it |
| 100 | `BG       = Color3.fromHex("#FFC700"),` | window / panel base = the icon yellow |
| 102 | `ROW      = Color3.fromHex("#FFF0C4"),` | list rows (pale cream) |
| 103 | `OFF_BG   = Color3.fromHex("#F2B900"),` | untoggled track (deeper amber) |
| 104 | `ON_BG    = Color3.fromHex("#5C4200"),` | toggled-on track (dark on yellow) |
| 105 | `BORDER   = Color3.fromHex("#C79400"),` | strokes |
| 106 | `TEXT     = Color3.fromHex("#2B1F00"),` | foreground (dark: the chrome is bright now) |
| 106 | `TEXT     = Color3.fromHex("#2B1F00"),` | primary text / icons |
| 107 | `WHITE    = Color3.fromHex("#FFFFFF"),` | literal white (knobs, badges) |
| 108 | `SILVER   = Color3.fromHex("#7A5F00"),` | secondary text |
| 110 | `MOONTEXT = Color3.fromHex("#FFE9A8"),` | text drawn on top of the accent |
| 111 | `DIM      = Color3.fromHex("#9A7B00"),` | tertiary text |
| 112 | `MOON     = Color3.fromHex("#5C4200"),` | accent: dark amber, so active states read against the yellow |
| 117 | `RED      = c3(179, 38, 30),` | semantic (kept off-hue so states stay readable on yellow) |
| 119 | `DEEP1    = Color3.fromHex("#FFF6DC"),` | panel fills + gradient stops used by liveGrad / addLivingStroke |
| 119 | `DEEP1    = Color3.fromHex("#FFF6DC"),` | inset / field fills |

### small drawing helpers, kept only for the hub's own overlay panels

(LinkhiveLib.UI.*). The main interface is Airflow's.

| Line | Code anchor | Note |
| ---: | --- | --- |
| 173 | `g.Color = ColorSequence.new({` | amber <-> dark amber: on the bright window a cream-on-cream stroke would be invisible, so the "living" shimmer runs in the dark steps. |
| 236 | `local gui = Instance.new("ScreenGui")` | overlay container (banners, badges, the steal panel, the dock) |

### Airflow-UI: fetch once, cache, load

| Line | Code anchor | Note |
| ---: | --- | --- |
| 251 | `local AIRFLOW_ICON = "rbxassetid://95796400321273"` | Linkhive icon |
| 255 | `pcall(function()` | drop any previous Airflow window (the ScreenGui carries the window name) |
| 293 | `local ok, res = pcall(function() return ls(src)() end)` | loadstring returns the chunk; it has to be called to get the table |
| 302 | `if Airflow then` | register the Linkhive theme and make it the active one |
| 304 | `Airflow:AddTheme("Linkhive", {` | Same scheme as the `C` palette above, in Airflow's vocabulary. `Background` is the logo yellow, so the window reads bright; the panels/rows are pale cream on top of it, all text is dark, and the accent is dark amber (a yellow accent would disappear on yellow). |

### theme hooks kept as no-ops (Airflow owns the palette now)

### sound

### toasts / badges (Airflow toasts for notifications, overlay for the rest)

| Line | Code anchor | Note |
| ---: | --- | --- |
| 458 | `f.BackgroundColor3 = C.BG; f.BorderSizePixel = 0; f.ZIndex = 950` | Same chrome as the main window: the logo-yellow card, the same 10px radius Airflow gives the window body, a dark living stroke, and the dark-amber accent for the progress ticks. |

### guide flags

### FPS watcher: keeps LinkhiveLib.RefFps / OnRefFps alive

### controls

| Line | Code anchor | Note |
| ---: | --- | --- |
| 516 | `local airflowSections = {}` | The hub creates its sections up front but fills them in whatever order the logic happens to run (e.g. "Dr Scramble" is declared first yet its controls are built last). The original library gave every section its own frame, so that never mattered; Airflow appends by creation order, so building eagerly would detach controls from their heading. Every Airflow control is therefore queued on its section and flushed at Finalize, section by section. |
| 533 | `h._wantVisible = h._wantVisible ~= false` | an element shows only when its section is open AND its SubOf parent is on |
| 564 | `local function compatRow(section, cfg, height)` | ---- compat row (only used by the hub's own tool panels) ---- |
| 601 | `h._controller = {GetValue = function() return value end}` | The hub reads toggle state through saeApi.Toggle / espModule.ReadToggle, which look at `_controller.GetValue` FIRST and return `false` (a boolean, so it short-circuits) when the controller is missing. Without this the whole Auto Steal / treadmill / place-egg logic believes every toggle is off. |

### tabs / sections

Airflow has no collapsible group, so a section is built at Finalize as a heading plus its queued controls, and a transparent button over the heading row toggles the whole group (the original library's Expanded behaviour). Every section starts expanded no matter what `Expanded` flag it was declared with -- several sections used to open collapsed on the first run. Clicking a heading still collapses/expands it at runtime.

### tool windows (the Steal Panel): floating Linkhive-styled panel

### window API

| Line | Code anchor | Note |
| ---: | --- | --- |
| 1264 | `if afWin then` | Airflow paints every icon with the theme accent (ImageColor3 = Accent). That is right for its monochrome lucide glyphs, but the Linkhive logo is full-colour artwork: a tint multiplied into the logo's own amber background turns the whole icon muddy orange and the white bee all but disappears. Restore the logo's true colours on every ImageLabel Airflow renders it into (topbar logo, loading mark, open button) and keep it that way if Airflow re-tints it on a theme change. |
| 1296 | `for _, d in ipairs({0.4, 1.5, 3.0}) do` | the loading overlay and open button can be built a beat later |
| 1357 | `lib._finalized = false` | a fresh window starts a fresh (deferred) build |

### config sharing + dock (unchanged behaviour, rebuilt on the new API)

## Globals, services and remote bindings

| Line | Code anchor | Note |
| ---: | --- | --- |
| 1491 | `for _, sec in ipairs(airflowSections) do pcall(function() sec:_afBuild() end) end` | flush every Airflow section in creation order so each heading is followed by its own controls (see airflowSections above) |
| 1545 | `local function find(name)` | two remote names in the reference source are damaged ("...Finishaide"): fall back to the remote of the same family whose name has "Finish" |

## Delivery engine — modes, safe carry, analyzer and tuning

| Line | Code anchor | Note |
| ---: | --- | --- |
| 4048 | `saeApi.GoMethod = {` | three delivery modes. The mode is the only switch for the hops: Instant TP hops home the moment the egg is in hand, Delivery Stop does the same with stops on the way, Normal walks (Anti Guard is its own option). Go Method: how the character reaches the egg (Fly = the hub's tween above the ground, Run = on the ground) |
| 4069 | `saeApi.SafeCarry.Cap = function(ratio)` | one speed ceiling for the whole delivery, in every mode: 115% (hop distance is not a speed and keeps its own ratio) |
| 4205 | `saeApi.PostClone = function()` | clone left where the egg was taken (client side, removed when the delivery ends) |
| 4236 | `saeApi.ClearClones = function()` | removes every client-side copy of the player (Anti Guard's copy and the one left at the egg) |
| 4254 | `saeApi.SafeCarry.CarryFps = 35` | FPS dip while the delivery is running (restores the FPS Cap slider value afterwards) |
| 4265 | `cap.Gen = (cap.Gen or 0) + 1` | 60 / 30 FPS battle: the cap keeps flipping between the two values while it is on |
| 4306 | `LinkhiveLib.OnRefFps = function(ref)` | screen-aware default: 35 FPS on a 60 FPS screen, 70 on 120, and so on (only while the slider is untouched) |
| 4321 | `do` | ===== analyzer: records every delivery and copies a report to the clipboard ===== |
| 4380 | `A.GuardObjects = function()` | guards can live in several containers: look in all of them |
| 4639 | `A.Queues = { report = { Parts = {}, Next = 1, N = 4 }, scan = { Parts = {}, Next = 1,...` | reports are sent in 4 parts: each press copies the next one and says which it is two separate queues: the delivery report and the game scan never overwrite each other |
| 4647 | `text = string.gsub(text, "[^\n\32-\126]", "?")` | plain ASCII only (a cut in the middle of a multi-byte character makes setclipboard fail), parts are cut on line boundaries |
| 4717 | `local function hook(name, fn)` | server signals: everything that can explain a cancelled delivery |
| 4773 | `saeApi.MethodStats = {}` | ===== delivery tuning: the hop pacing and the walk speed go back a step after every server rejection and ===== return to their defaults after clean deliveries ===== |
| 4836 | `if saeApi.AntiGuard.Enabled and not saeApi.MethodApplying and saeApi.Method and saeApi.Method...` | Anti Guard only runs in Normal mode: while Instant TP / Delivery Stop is selected it switches itself back off |
| 6704 | `if saeApi.SafeCarry.Teleport then` | Instant TP: also send the take request itself, both ways at once |
| 7128 | `local runHeight = (str3 == "safe" and safeCarry.Teleport) and 0 or safeCarry.RunHeight` | Instant TP only: the way back from the base side is always on the ground, in run |
| 7486 | `saeApi.SafeCarry.Regrab = function(arg, uid, force)` | Instant TP without Anti Guard: the server let go of the egg on the way. Take it straight back, teleporting onto it when it is far and running to it when it is close |
| 7652 | `local crossCheckpoint = Vector3.new(x - 7, lineDropHome.Y, lineLaneZ)` | same arrival as Normal mode: first the checkpoint 7 studs past the line, then the base |
| 7661 | `if lineDropRoot.Position.X < x - 2 then` | Anti Guard already put us in the safe zone (past the line): do not jump back in front of it |
| 7723 | `if safeCarry.Teleport and landRoot.Position.X <= vector.X + 1 and landRoot.Position.Y...` | Instant TP: never jump backwards, if we are already closer to the line than the landing spot, stay |
| 7757 | `pcall(saeApi.PostClone)` | a clone stays where the egg was taken, the lag starts here |
| 7796 | `local checkRoot = saeApi.Root()` | failure detection: the server pulled us back (Relocate) or the body is far behind the hop target |
| 7862 | `pcall(function()` | go down to the ground, drop the egg, take it back, climb back to the lane |
| 7916 | `local held = 0` | nothing solid below (water / void): only a short pause, the egg is not dropped here |
| 7981 | `saeApi.ClearClones()` | arrived in front of the line: no copy of us may stay behind |
| 8005 | `if safeCarry.Teleport and not steal.Carrying then` | Instant TP: egg is down -> let go of everything (camera, clones, speed) and force the grab right away |
| 8022 | `if not saeApi.AntiGuard.Enabled then` | no Anti Guard: egg is back in the hands, go straight to the safe zone (line checkpoint, then home) |
| 8203 | `if safeCarry.Teleport and flag3 then` | Instant TP: if the server pulled us back while retaking the egg, go straight back to where it lies |
| 8424 | `homeStepSpeed, homeStepLane = 1, 0` | Instant TP without Anti Guard: straight line at full carry speed, no human slow-downs or zigzag |

## Instant-TP engine and the steal loop

| Line | Code anchor | Note |
| ---: | --- | --- |
| 8526 | `local InstantEngine = (function()` | Instant TP (the standalone's method, from the first hop to the safe zone). Used whenever Anti Guard is off; with Anti Guard on, the hub's own line-drop route below still runs. |
| 8540 | `SpeedCap = 1.15,` | never above 115% of the walk speed |
| 8541 | `HopRatio = 1.515,` | hop distance = walk speed * ratio (a distance, not a speed) |
| 8543 | `HopGap = 0.06,` | seconds between two hops (learned: grows after a pull-back, shrinks after a clean hop) |
| 8547 | `HopLift = 42,` | height of the hops above the start |
| 8548 | `LandOffset = 14,` | landing spot in front of the line |
| 8552 | `RegrabFar = 40,` | egg further than this: teleport onto it, otherwise run to it |
| 8553 | `Height = 70,` | the safe-zone run starts above the base and comes down (same as the hub) |
| 8589 | `pcall(function()` | the server pulling us back ("Relocate") is noted so the hop is simply repeated |
| 8609 | `local function promptNear(position, radius)` | the prompt of the egg itself (nearest egg prompt to the egg's position), never one of another egg |
| 8625 | `local function heldByMe(uid)` | the carried egg is welded to the character: used to catch a missed carry signal (same check as the hub) |
| 8735 | `local stealClone = nil` | a still copy of the player stays where the egg was taken during the flight; removed on arrival |
| 8812 | `local dangerCache, dangerAt = {}, 0` | portals / arenas / teleporters are walked around (same list as the hub) |
| 8868 | `local function avoid(from, to)` | if the straight line crosses a danger zone, aim at the corner of it instead |
| 8908 | `local function eggNow(uid, cache)` | current position of an egg lying in the world (cheap), with the snapshot as fallback |
| 8928 | `local function grab(uid, timeout)` | take the egg that lies next to us (also used to take it back after the drop): follow it, fire its prompt and send the request |
| 9005 | `local function carrySpeed(distance)` | safe zone: same route as the Normal mode: checkpoint 7 studs past the line, then the base. Speed = the hub's carry plan (never above 115% of the walk speed), the run starts above the base and comes down. |
| 9008 | `local fast = base * 1.5` | SpeedRatio |
| 9009 | `local excess = 5.5 * base` | ExcessSeconds |
| 9030 | `local r = root()` | rise above the base first (no horizontal move), like the hub |
| 9039 | `local start = root()` | the speed is planned once, at the start, from the distance still to go (the hub does the same) |
| 9086 | `if state.Carrying and state.Delivered < started and not state.Cancel then` | still in the hands at home: put it down so the base takes it |
| 9107 | `local hopStep = math.max(walkSpeed() * CFG.HopRatio, CFG.HopMin)` | hops towards the line; a pull-back repeats the same hop with a longer pause (the pause is learned) |
| 9118 | `if not regrab(uid) then` | the server let go of the egg on the way: take it back right away |
| 9157 | `status("Instant TP: landing next to the line")` | landing in front of the line |
| 9161 | `if current and current.Position.X <= landing.X + 1 and current.Position.Y > landing.Y...` | never jump backwards: if we are already closer to the line than the landing spot, stay |
| 9185 | `if state.Carrying and not state.Cancel then` | drop at the line, take it back |
| 9203 | `releaseCamera()` | egg is down: let go of the camera and the copy, then take it back |
| 9215 | `local ok = false` | straight to the safe zone |
| 9375 | `if saeApi.SafeCarry.Teleport then` | the egg was left on the ground (Anti Guard) and we walked back to it, so finish like the Normal mode does |
| 9514 | `local function deliverAttempt(arg)` | delivery with analyzer; learns from the server's answer (see Tune) |
| 9521 | `if sc.Teleport and not saeApi.AntiGuard.Enabled then` | Instant TP without Anti Guard: nothing to wait for, so hop faster and trust the direct margin more |
| 9627 | `if saeApi.SafeCarry.Teleport and saeApi.SafeCarry.TpFpsCap ~= false then` | Instant TP: the 60 / 30 FPS battle from the very start of the steal, released when the steal is over |

## Steal Panel UI (Moon window)

| Line | Code anchor | Note |
| ---: | --- | --- |
| 24114 | `local UC = LinkhiveLib.UI.C` | Same control language as the main window's Airflow widgets: idle controls sit on the pale cream surface with dark text, an active control flips to the dark-amber accent with cream text, and Cancel keeps the semantic red on the same bright chrome. Nothing here is allowed to go black or purple. |
| 24828 | `local function mkBtn(parent, text, size, pos, anchor, style)` | Moon-style gradient pill button (same wrapper shape as the reference: Button/Gradient/Stroke/Label) with press feedback and a pulse played whenever its style changes (activation animation) |
| 25278 | `local function buildStealPanel()` | Steal Panel built on the same Moon window + widgets as the Events window |
| 25292 | `local page = tab.page` | pinned toolbar: the three things used all the time |
| 25302 | `local hero = Instance.new("Frame")` | hero card: picture of the strongest egg on the field right now |
| 25370 | `local modeBadge = Instance.new("Frame")` | small guide badge: shows the current mode and says it is edited with the Mode button next to it |
| 25405 | `local helpButton = mkBtn(bar, "?", UDim2.fromOffset(24, 22), UDim2.new(1, -32, 0, 35)...` | "?" stays available for everyone and opens a short explanation of the delivery system |
| 25490 | `local branch = nil` | Mode opens a small card of option chips: "Deliver" (how the egg gets home) and "Go" (how you reach it) |
| 25605 | `local strip = Instance.new("Frame")` | trip strip: what the delivery is doing right now |
| 25932 | `task.spawn(function()` | the panel only works while it is open; a closed panel costs nothing |

## Anti-Guard floating window and guard hooks

| Line | Code anchor | Note |
| ---: | --- | --- |
| 29890 | `colorPalette = {` | Anti-Guard floating window. Same bright yellow scheme as the main window -- the card is the logo yellow, the text is dark, and the accents are dark amber. |
| 30056 | `createInstance("ImageLabel", Frame3, {` | Linkhive logo |
| 30515 | `if not arg or not currentCamera or carryState.Disguise or not saeApi.SafeCarry.Teleport then` | the camera lock of Anti Guard only exists in Instant TP |
| 30729 | `if saeApi.SafeCarry.LineDrop then` | Instant TP / Delivery Stop: Anti Guard stops in front of the line and stays there (no return to the start), then the delivery takes over from there |
| 30767 | `if saeApi.SafeCarry.Teleport and type(optionsCopy.Steps) == "table" then` | Instant TP: the guard run is squeezed to half the time so the guard has no time to hit us |
| 31087 | `antiGuard.Fire = function()` | lets the delivery start the guard run again at every stop on the way home |
