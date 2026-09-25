# Linkhive — Ride A Pet Automation Knowledge Base

## Game Overview
- **Game Name**: Ride A Pet
- **Place ID**: `124216119978534`
- **Brand**: Linkhive
- **Primary Script**: `LH.lua`
- **UI Theme**: Beeswarm (Amber / Yellow Bee Theme)
- **Config Storage**: `Linkhive_RideAPet/` and `LinkhiveCache/`

---

## Game Architecture & Hierarchy

### 1. Plots & Base System
All plots exist under `workspace.Plots`.
Each plot model contains:
- `Data` (Folder)
  - `Owner` (`ObjectValue` pointing to the owning `Player` instance)
- `Eggs` (Folder containing active placed egg models)
- `Pets` (Folder containing placed pet models)
- `Nests` (Folder containing nest platforms)
- `Baseplate` (`Part` representing the plot's ground plate)
- `HatchUpgrade` (Model)
- `Fence` (Model)

### 2. World Eggs (`workspace.RenderedEggs` & `ReplicatedStorage.ServerData.ActiveEggs`)
Spawned eggs across the world exist client-side under `workspace.RenderedEggs`.
- Server metadata tracks eggs under `ReplicatedStorage.ServerData.ActiveEggs` keyed by UUID with attributes: `Egg` (type name), `Position` (`Vector3`), `Cycle`, `Weight`, `Area`.
- In-world models under `workspace.RenderedEggs` contain:
  - `EggBase` / `Handle` (`Part`): Root physical parts
  - `ProximityPrompt:Pickup`: Prompt used to collect the egg
  - `BillboardGui:EggLuck`: Luck multiplier indicator
- Tracking: In-game egg counts and luck values are tracked in `PlayerGui.Main.EggTracker.EggsHolder`.

### 3. Egg Model Structure on Plots
Located under `plot.Eggs` for each plot:
- Model Name: Name of the egg type (e.g. `Soul Egg`, `Cherub Egg`, `Blackhole Egg`)
- `Handle` (`Part`): Root physical part of the egg
- `MeshPart`: Visual mesh
- `BillboardGui:HatchingUI`: Contains `Timer` (TextLabel) and `EggName`
- `BillboardGui:EggLuck`: Contains luck labels
- **Attributes**:
  - `OwnerUserId` (number): UserId of the plot owner
  - `EggKey` (string): UUID tracking the specific egg instance
- **Values**:
  - `PlaceTime` (`NumberValue`)
  - `Weight` (`NumberValue`)
  - `SizeMultiplier` (`NumberValue`)
- **ProximityPrompts** on `Handle`:
  - `Hatch`: Triggers hatching when timer is complete or ready
  - `SkipGrowth`: Skips growth stage (**CRITICAL: REQUIRES ROBUX**)
  - `SkipGrowthAll`: Skips growth for all (**CRITICAL: REQUIRES ROBUX**)

---

## Critical Note on Skip Growth
`SkipGrowth` and `RegisterSkipTarget` require **Robux purchases**.
Do not configure automatic free loops to trigger `SkipGrowth` or prompt `SkipGrowth` prompts, as it prompts the user with Robux purchase modals.
Free automated progression relies on:
1. Auto picking up world eggs (`workspace.RenderedEggs`).
2. Waiting for growth timer or normal passive progress.
3. Auto-hatching when `Hatch` prompt is ready.
4. Auto-collecting pet earnings.

---

## Key Remotes (`ReplicatedStorage.Remotes.Game`)
- `EggPickup` (`RemoteEvent`): Fires when an egg is collected (passes egg UUID or name)
- `EggPlaced` (`RemoteEvent`): Fires when an egg is placed on a plot nest or baseplate (`{ PlantPosition = Vector3 }`)
- `BasketDrop` (`RemoteEvent`): Drops egg from basket
- `Hatch` (`RemoteEvent`): Hatches an egg when ready
- `PetCollect` (`RemoteEvent`): Collects passive cash from pets
- `OfflineEarnings` (`RemoteEvent`): Collects offline earnings
- `ClaimIndexReward` (`RemoteEvent`): Claims index/codex unlock rewards
- `TeleportToPlot` (`RemoteEvent`): Teleports player to their home plot
- `OpenEggTracker` (`RemoteEvent`): Requests refreshed egg tracking data from server
- `PlacePet` / `PickupPet` (`RemoteEvent`): Moves pets on plot
- `PetFed` / `FeedPet` (`RemoteEvent`): Feeds pets
- `Plot.Upgrades` (`RemoteEvent`): Purchases plot tier upgrades
- `Plot.Nests` (`RemoteEvent`): Purchases additional nests

---

## Core Automation Features

### Auto Pick Up Eggs
1. Scans `workspace.RenderedEggs` for candidate eggs matching filter (or closest available).
2. Teleports player to egg position.
3. Fires `ProximityPrompt` (`HoldDuration = 0; fireproximityprompt(prompt)`) and matches UUID in `ReplicatedStorage.ServerData.ActiveEggs` to call `EggPickup:FireServer(eggKey)`.
4. Waits for egg tool to appear in character/inventory.
5. Teleports back to player's home plot baseplate (`findOwnPlot().Baseplate`).
6. Fires `EggPlaced:FireServer({ PlantPosition = baseplate.Position + Vector3.new(0, 2, 0) })`.

### Auto Hatch Eggs
1. Scan `myPlot.Eggs:GetChildren()`.
2. Inspect `Handle.Hatch` (`ProximityPrompt`).
3. If ready (or timer <= 0), trigger `fireproximityprompt(hatchPrompt)` or fire `Hatch` remote.

### Auto Collect
1. Periodically fire `PetCollect` on own plot pets.
2. Periodically fire `OfflineEarnings` and `ClaimIndexReward`.

### Movement & Speed
- WalkSpeed slider directly manages `Humanoid.WalkSpeed` with `CharacterAdded` persistence.
- Smooth fly mechanics with `BodyVelocity` and `BodyGyro`.
- Instant proximity prompts across workspace.

### UI Orchestration
- Tab and Section creation use an explicit sequential loading cadence with ~80ms (`task.wait(UI_BUILD_DELAY)`) yields placed between tabs and after fully populating each section.
- Section creation and child element registration (buttons, toggles, sliders, paragraphs) occur synchronously on the same frame, ensuring WindUI's internal deferred height calculation accurately sizes the section and keeps `Content.Visible = true`.

---

## Environment & Lifecycle Guards
- Global state: `LH_Running` and `LH_RunToken`.
- Cleanup hooks stored under `LH_*Cleanup` functions on the global environment (`getgenv()`).
- Re-executing clears previous loops, connections, and UI instances.
