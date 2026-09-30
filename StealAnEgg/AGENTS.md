# AGENTS.md

## What this is

Roblox Luau automation script hub for "Steal An Egg" (Linkhive SAE). Designed to run client-side in Roblox executor environments (such as Potassium), not standard Lua/Luau.

---

## Files

- `LH.lua` — Main monolithic automation hub (WindUI based). Contains egg database extraction, auto steal with legit keyboard-driven movement, lane routing, guard avoidance, auto place on plot, auto hatch, and speed bypass.

---

## Game Information

- **Place Name:** Steal An Egg
- **PlaceId:** `107778070777162`
- **PlaceVersion:** 559+
- **Creator:** and Collect Rare Pets (Group `825735094`)
- **Key Modules in ReplicatedStorage:**
  - `Data.Assets` (`Assets.Directory`): 171 asset records, 10 rarity tiers (`Common` through `Divine`), 154 unique egg types.
  - `Data.Guards` (`Guards.Directory`): Biome guard definitions, walk speeds (98–245 studs/s), hit distances.
  - `Client.EggState`: Client field egg snapshot cache (`ReadFieldEggs()`, `CarryFieldEgg()`, `DropFieldEgg()`, `ReadOwnedEggs()`).
  - `Client.SmartProximityPrompt`: Attaches runtime `ProximityPrompt` ("CarryAreaEgg") onto `Workspace.SmartPromptPart`.
  - `Shared.Remotes` / `Packages.Networking`:
    - `RF/EggWorld/AskFieldEggCarry` (requires `{ Uid = string, FirstAreaSlotKey = optional string }`)
    - `RF/EggWorld/AskFieldEggDrop` (requires `{ Reason = "PlayerRequest" }`)
    - `RF/EggWorld/AskPlaceEgg` (requires `{ Uid = string, LocalCFrame = CFrame }`)
    - `RF/EggWorld/AskHatch` / `RF/EggWorld/AskFinishHatch`
    - `RF/Treadmill/AskSlowToggle` / `RF/Treadmill/AskSlowToggleSet` (Slow toggle unthrottling)

---

## CRITICAL ANTI-CHEAT & METATABLE WARNING

> [!CAUTION]
> **HEAVILY MONITORED METAMETHOD HOOKS**:
> The game runs aggressive client-side integrity loops (`ClientCharacter: IntegrityHeartbeat` / `RuntimePulse`).
>
> 1. **DO NOT HOOK `__namecall` OR `__index`**:
>    Hooking `__namecall` or `__index` on the game metatable (`getrawmetatable(game)`) creates severe execution stalls and deadlocks in the Luau hook chain. Any delay in replying to the server's heartbeat pulse results in an immediate `IntegrityViolation` kick/ban.
> 2. **ALWAYS CALL REMOTES DIRECTLY**:
>    Invoke remote functions and events directly on their instances via `RemoteFunction:InvokeServer(...)` and `RemoteEvent:FireServer(...)`. Do not intercept via metamethod hooking.
> 3. **DO NOT POLLUTE `getgenv()` WITH KNOWN SPY NAMES**:
>    The game scans `getgenv()` and `CoreGui` for common spy tools (`SimpleSpy`, `Hydroxide`, `Cobalt`, `Dex`).
> 4. **HUMANOID CLONE BYPASS & NAMETAG**:
>    Cloning the `Humanoid` (`humanoid:Clone()`, destroying the old one, and parenting the clone to character) breaks the game's walkspeed governor and pushback scripts. As a side effect, Roblox core scripts treat the character as external and instantiate the overhead `Billboard_UI` nametag. The script explicitly suppresses this by destroying `BillboardUIReparent` and disabling `PlayerGui.Billboard_UI`.

---

## Core Automation Mechanics

### 1. Movement & Steal Methods
- **Legit (Primary & Default)**:
  - Modifies player speed (unthrottles via `AskSlowToggleSet(false)` and applies Legit WalkSpeed).
  - Uses simulated keyboard input (`VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.W, ...)`), camera orientation, and `Humanoid:MoveTo()` to move the character physically.
  - Detects obstacles/terrain elevation and triggers simulated jump (`Space`).
  - Navigates through the gateway into the egg arena, approaches the target egg, fires the egg's `CarryAreaEgg` proximity prompt via `fireproximityprompt(prompt, 0)`, and carries the egg back to the player's plot.
  - Automatically releases all held movement keys when stopped or cleaned up.
- **Tween**: Linear platform-standing tween following safe gateway lane waypoints.
- **Instant Teleport**: Direct CFrame placement.

### 2. Proximity Prompt Execution
- Wild eggs register a `CarryAreaEgg` `ProximityPrompt` (Action: `"Steal"`, Object: `"Egg"`, MaxActivationDistance: 8).
- The script detects the matching prompt attached to `SmartPromptPart`, verifies its proximity, and triggers it via `fireproximityprompt(prompt, 0)` with fallback to `AskFieldEggCarry` and `EggState.CarryFieldEgg`.

### 3. Gateway & Lane Routing
- The map is physically partitioned into the **Plot/Safe Zone** (`X < 550`) and the **Wild Egg Arena** (`X > 555`).
- The boundary crossing is the **Gateway** at `(X ≈ 553, Z ≈ -364.5)` (`Workspace.World.Areas.SeparationLine`).
- Straight-line teleportation or flying across outer borders triggers `AreaEggResetWall` death barriers. All transit must route through the gateway lane.

### 4. Guard ("Mother") Avoidance (Drop & Regrab)
- Active guards in `Workspace._Guards` sprint at high speeds (up to 245 studs/s) and attack players carrying eggs.
- **Guards only target players with `Carrying == true`**.
- When carrying an egg back to base, if any guard approaches within ~22 studs:
  1. The script drops the egg via `AskFieldEggDrop({ Reason = "PlayerRequest" })`.
  2. The guard immediately drops aggro and turns toward retrieving the egg (`GuardEggRetrievalComponent`).
  3. The player advances past the guard and immediately re-grabs the egg with `fireproximityprompt` / `AskFieldEggCarry({ Uid = uid })`.
  4. This drop-and-regrab cycle repeats until safely crossing the gateway into the safe zone.

### 5. FirstAreaSlotKey Requirement
- Eggs spawned in the first area (`FirstAreaEgg_...`) require `FirstAreaSlotKey` in the carry request payload. Without this key, the server rejects the pickup.
