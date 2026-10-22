# Break and Steal an Egg (place 114326934417838) recon

Plain RemoteEvents in `ReplicatedStorage` (no Knit). Client controllers live in
`PlayerScripts.Client.Controllers`, shared config in `ReplicatedStorage.Shared`.
Everything below was verified live on 2026-10-22 unless marked *unverified*.

## Core loop
| Step | How | Notes |
|---|---|---|
| Break egg | `require(Controllers.PickaxeController).Swing(egg)` with the Pickaxe equipped | Raw `EggHitRequest:FireServer(egg, id)` was rejected every time; the controller's swing is accepted. Server answers `EggHitConfirmed(egg, id, health)` / `EggHitRejected(egg, id)`. Every zone accepts hits regardless of SpeedPower; damage (`PickaxeConfig.GetDamage(tier)`) is the real limit. |
| Eggs | `CollectionService:GetTagged("BreakableEgg")`, BaseParts under `Workspace.Build.ZoneBuilds.ZoneN.Eggs.<slot>: <type>.Egg` | Attributes `Health`, `MaxHealth`, `EggType`, `ZoneIndex`, `WeightKg`, `Broken`, `Hatching`, `Despawning`. Hit range 8 studs (surface distance). |
| Drop | Broken egg spawns a model tagged `AnimalPickup` in `Workspace.AnimalPickups` | Attributes `AnimalName`, `Rarity`, `WeightKg`, `ZoneId`, `DespawnAtServerTime`. Anyone can take anyone's drop. |
| Grab | `fireproximityprompt` on its `StealPrompt` | `SurfacePrompt.Attach` reparents the prompt to a client `Workspace.PromptAnchor` part that follows the model, so match prompt to pickup by distance. Hold 0.35 s, range 10. Sets player attrs `Carrying`, `CarryingRarity`, `CarryingKg`, `CarryCount`, `BeingChased`. |
| Guards | Server-run chase while `BeingChased` | Standing still with a carry gets you caught in ~2.3 s: carry dropped and you are flung. Hop home right after the grab. |
| Carry home | Move at most ~2x walk speed while `Carrying` | The server drops the carry on fast movement: a 313-stud teleport lost it after 1.4 s, 3x walk speed lost it on arrival, 1x and 1.6x banked. Empty-handed teleports/hops are fine. |
| Bank | Reach own plot `Hitbox` or a `SafeZone` part while carrying (`SafeZoneQuery.IsBankable`) | Server fires `AnimalBankedRemote({{Name, Count}})`. Banked animal becomes an `AnimalTool` (equipped). |
| Place | `PlaceAnimalRemote:FireServer(tool, floorPoint, seq)` | Point must be inside plot `Hitbox` and within 50 studs. Rejection comes back as `PlaceAnimalRemote(tool, seq)`. Capacity: plot attrs `AnimalsPlaced` / `MaxAnimals`. |

Own plot: `Workspace.Plots.*` with attribute `OwnerUserId == LocalPlayer.UserId`.
Satchel: `SatchelCapacity` / `SatchelTier` player attrs (how to buy tiers is *unverified*, no station found).

## Treadmill
- Start: walk onto the plot's `* Treadmill` model `Hitbox` (`Humanoid:MoveTo`). Teleporting onto it does not start a session.
- In session the HRP is anchored and `SpeedPower` climbs. Leave with `TreadmillSessionRemote:FireServer()` (what the jump handler sends).
- `UnlockTreadmillRequest` (cost 100), `UpgradeTreadmillRequest` (`TreadmillUpgradeConfig.UpgradeCost(level)`, plot attr `TreadmillLevel`).

## Other remotes (from decompiled callers, *unverified* live)
- `UpgradePlotRequest:FireServer()` (`PlotUpgradeConfig.UpgradeCost(PlotLevel)`)
- `PickaxeShopRequest:FireServer("Buy"|"Equip", tier)`, `TrailShopRequest:FireServer("Buy"|"Equip", id)`
- `PetsInventoryRemote:FireServer("EquipBest", nil)` / `("Unequip", model)`
- `BackpackSellRemote:InvokeServer({tools})` (RemoteFunction, max 200 per request)
- `IndexRemote:FireServer("ClaimAll", nil)`, `OfflineRewardRemote:FireServer("Claim")`, `GroupRewardRemote:FireServer("Claim")`
- `MergeMachineRemote:FireServer("HatchEgg", EggId)` for owned `MergeEggPlaced` models with `Ready == true`
- `DropCarriedRemote:FireServer()`
- `AntiAfkRejoinRemote:FireServer()` is sent by the game's own AntiAfkController after 18 min without input and moves you to another server.

## Travel methods tested (2026-10-23)
| Method | Result |
|---|---|
| Respawn teleport: `Humanoid.Health = 0`, then pivot the new character to the target during its first 0.4 s | Server keeps it there and accepts hits. Reliable, ~2 s at any distance. Dying drops a carry, so outbound only. |
| Plain teleport, empty-handed | Accepted on a fresh server (300 studs); after many violations the server starts pulling you back. |
| Carry, teleport to the safe-zone edge | ~130-160 studs: banked 3/4 (and 2/4 earlier). ~430 studs: 0/2. |
| Carry, chained 120-stud jumps / glide to 150 then jump | 0/3 each from zone 4. |
| Carry, glide (velocity zeroed) | Zone 2: mixed at every speed. Zone 4: 2x walk 1/2, 3x 0/1. A guard close at grab time made it fail more often. |
| Carry, hover 60 studs up | Caught after 1.5 s, guard catch distance is flat (XZ). |
| Anchored root / PlatformStand / Physics state during a jump | No change. |
| Guards | One server-owned guard per zone (`Build.ZoneBuilds.ZoneN.<Guard>`), not network owned by the client. Bat only targets players. |
| Speed | Walk speed comes from `SpeedConfig.SpeedPowerToWalkSpeed` (72 at 14M power); x1.25 WalkSpeed potion is Robux or Candy Corn only. |

A failed escape always shows the same signature: the carry is lost ~2.3 s after the grab, the time a guard needs to
reach a player standing still, so on a miss the server never accepted the move.

## Server movement check
At 43 walk speed (from `SpeedConfig.SpeedPowerToWalkSpeed(SpeedPower)`): continuous movement at 80 st/s passed,
150 st/s was pulled back part way, 300 st/s reverted; instant jumps of 60 studs passed, 120 reverted.
After a burst of long hops the server kept pulling the character back to one spot and refused or ignored egg hits.
The hub glides at ~1.7x walk speed by default.

## What the Lumin hub does (observed 2026-10-23)
Lumin (Obsidian UI, `getgenv().Toggles/Options`, `LuminAntiTamper`) steals reliably with `StealMovement = "Instant Steal"`:
1. Respawn teleport to the target zone (old character dies at home, new one appears at the egg).
2. Breaks an egg there (~6 s at pickaxe tier 8 in zone 4).
3. A listener on `LocalPlayer:GetAttributeChangedSignal("Carrying")` (executor closure, 34 upvalues) teleports
   the character to `plot.SpawnPoint.Position + (-2, 3, -13.5)` as soon as the carry starts. It banks 0.4-0.5 s later
   from ~480 studs. When the server pulls the character back, it re-teleports a few times; that run was still caught.

Our code with Lumin's listener disabled, from zone 4: Lumin's exact spot banked 2/2 at 469 studs; the safe-zone edge
(465), `SpawnPoint + (0,3,0)` (494, 531) and the plot hitbox centre (547) failed. Small sample, and the session was
kicked by the anti-cheat right after (many respawn teleports within a few minutes).

Slow retest on a fresh server without Lumin (one trial per ~70 s, zone 4, pickaxe tier 12):

| Target | Trials | Banked |
|---|---|---|
| Lumin's spot (`SpawnPoint + (-2, 3, -13.5)`), 474-488 studs | 4 | 1, after 3.2 s |
| Safe-zone edge, 424 studs | 1 | 0 |

The spot is not what makes Lumin work. Every miss lost the carry 2.6-3.3 s after the jump; the one hit banked 3.2 s
after it, about 150 st/s over 485 studs (~2x the 72 walk speed). That fits a server copy of the position that walks
toward the client at a capped speed: it banks if that copy reaches the safe zone before the guard reaches it.
Lumin's carries banked 0.4-0.5 s after the jump, so its jump is accepted outright by something not yet identified.
No hidden client anti-cheat scripts were running (25 normal scripts, no actors).

### Frame captures of Lumin (no hooks, 2026-10-23)
Two grabs: Lumin grabs from where it stands, then one teleport of 740-890 studs to the plot entrance (-16, 4, -38 on
Base_1), banked 0.9-1.3 s after `Carrying`. No anchoring, humanoid state, ownership or velocity change. The client
produced no frames for 0.3-0.4 s right after `Carrying` in both captures.

### Trials replicating it (zone 4, Lumin not loaded) - all lost
| Variant | Distance |
|---|---|
| Teleport on `CarryCount`/`BeingChased` (on our grabs all three attributes arrive in the same frame) | 414, 424 |
| Guard 101 studs away at grab | 595 |
| Real prompt hold (`InputHoldBegin`, HoldBegan -> Triggered after 0.33 s) | 1564 |
| Teleport then 0.35 s Lua stall / 0.35 s stall then teleport | 434, 437 |

Fast Flags for physics/network replication read as stock values. Lumin's long jump is accepted by something these
client-side variants don't reproduce; packet-level manipulation would fit but was out of scope (no RakNet).

### Lumin's escape on a fresh account (181 speed power)
Lumin loaded with AutoSteal off still escapes for any grab. One observed grab of a zone 4 drop (~520 studs):
`Carrying` at 2.65 s, jump to (-16, 4, -14) at 2.95 s as `CarryCount`/`BeingChased` arrived, carry lost at 3.68 s with
no bank, then Lumin reset the character. The client showed 0.15-0.38 s frame gaps throughout, so the "freeze" in the
earlier captures was most likely just low FPS. Lumin's long jumps banked at 35M power and failed here at 181 power
(zone 4 requires 750K); our own jumps at 35M power failed too, so speed power is not the whole explanation.

### The real trick: hold after teleport
Lumin's Instant Steal has a "Hold after teleport" slider (default 6 s): "Seconds to wait after a teleport before grabbing
the pet. Lower is faster but riskier. Warning: lowering the hold below 6 s can get you kicked or banned by the
anti-cheat." It also only breaks and steals in zones the account can handle, and places / equips best afterwards.
On the fresh account: grab 0.9 s after a respawn teleport, Lumin's jump home lost the carry; grab 15.8 s after
arriving (zone 2 egg, ~280 studs), the same jump banked 0.36 s later. Every failed escape in our trials grabbed within
~0.3-3 s of arriving. The hub now waits `Hold after teleport` (default 6 s) before grabbing and teleports home.

### Anti-cheat ban
Right after these trials the account got "Banned for 1 day by the anti-cheat for repeated cheating". The server
counts violations over time; rejected long jumps with a carry and frequent respawn teleports are the likely
contributors. Any hub mode that teleports carries far, or respawns every trip, should be treated as ban-risky.
Lumin's own `AntiTamper` also kicks the client when another script calls `getnamecallmethod` ("AntiTamper:
getnamecallmethod was called"), so never hook namecall while Lumin is loaded.

## Open issue (likely explained)
The disappearing `PlayerScripts` seen earlier lines up with anti-cheat kicks: on the last occurrence the user saw a
kick screen. A kicked client keeps the window but tears down its scripts, so egg hits and grabs get no reply.
Three times, after the hub had been farming with long hops, `LocalPlayer.PlayerScripts` disappeared (the game's
client folder ended up parented to nil, `getloadedmodules()` no longer held `PickaxeController`) and egg hits got
no server reply at all. Not reproduced with the hub idle, nor with manual break/grab/bank. Cause unknown; the hub
caches the controller table and pauses egg breaking for 5 minutes after three eggs get no hit replies.

## Zones (along -X from the plots)
Zone1 Common -128, Zone2 Uncommon -245, Zone3 Rare -390, Zone4 Epic -578, Zone5 Legendary -828,
Zone6 Mythic -1137, Zone7 Divine -1566, Zone8 Cosmic -2085, Zone9 Secret -2607, Zone10 Celestial -3180
(X of `Workspace.Build.ZoneHitboxes.<n>`). Hops of 150 studs every 0.05 s crossed zones without issue.
