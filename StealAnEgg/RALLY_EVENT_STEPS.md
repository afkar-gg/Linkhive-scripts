# Rally Event & Event Shop — Live Inspection & Verification Runbook

## Overview
This runbook guides subagents and developers through the live inspection, verification, and fine-tuning of the **Auto Rally Event** and **Event Shop** in Steal An Egg (`LH_SourcesHub.lua`).

> [!CAUTION]
> **Read-Only Inspection Mandate:**
> Treat the live Roblox client as strictly **read-only**.
> - Do **not** execute scripts via `roblox-mcp` that move the player character or manipulate player state during analysis.
> - Wrap all live inspection code (`get-data-by-code`, `execute`) in `pcall`/`xpcall` to prevent uncaught exceptions from triggering `BAC-75110` client kicks.
> - Do **not** hook `__namecall` or `__index` on the live client.

---

## Step 1: Client Verification
Verify that a live Roblox client is running Steal An Egg and attached to `roblox-executor-mcp`:

```bash
# Call roblox-executor-mcp tools
list-clients
get-game-info
```

Ensure:
- PlaceId is `107778070777162` (Steal An Egg).
- Client status is active and responsive.

---

## Step 2: Workspace Hierarchy & Race Area Discovery
Locate the physical Rally/Race zone, race track model, prompts, and checkpoints:

1. **Search for Rally Instances:**
   Run `search-instances` with queries:
   - `Rally`
   - `RaceArea`
   - `Race`
   - `Course`
   - `Checkpoint`

2. **Inspect Children and ProximityPrompts via `get-data-by-code`:**
   ```lua
   return pcall(function()
       local found = {}
       for _, name in ipairs({"Rally", "RallyEvent", "RaceArea", "Course", "Track", "Race"}) do
           local inst = workspace:FindFirstChild(name) or (workspace:FindFirstChild("Events") and workspace.Events:FindFirstChild(name))
           if inst then
               local prompts = {}
               for _, p in ipairs(inst:GetDescendants()) do
                   if p:IsA("ProximityPrompt") then
                       table.insert(prompts, { Name = p.Name, Action = p.ActionText, Object = p.ObjectText, Distance = p.MaxActivationDistance })
                   end
               end
               table.insert(found, { Name = inst.Name, Class = inst.ClassName, Prompts = prompts, ChildCount = #inst:GetChildren() })
           end
       end
       return found
   end)
   ```

3. **Log Checkpoint Structure:**
   Identify whether checkpoints are ordered numerically (`CP1`, `CP2`, etc.) or hierarchically (`Checkpoints` folder).

---

## Step 3: Remote Network Surface Analysis
Enumerate all remotes under `ReplicatedStorage.Packages.Networking` associated with the event:

1. **Query Remote Names via `get-data-by-code`:**
   ```lua
   return pcall(function()
       local net = game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Networking")
       local remotes = {}
       for _, child in ipairs(net:GetChildren()) do
           local l = child.Name:lower()
           if l:find("rally") or l:find("race") or l:find("event") or l:find("shop") then
               table.insert(remotes, { Name = child.Name, Class = child.ClassName })
           end
       end
       return remotes
   end)
   ```

2. **Inspect Expected Remote Function Signatures:**
   Identify the exact names for:
   - Race entry: e.g. `RF/Rally/AskJoin`, `RF/Race/Enter`
   - Checkpoint completion (if server-notified): e.g. `RE/Rally/Checkpoint`
   - Shop purchase: e.g. `RF/RallyShop/AskBuy`, `RF/EventShop/PurchaseItem`

---

## Step 4: Client Script Inspection & Decompilation
Locate client controllers handling the Rally UI and event state:

1. **Locate Client Controllers:**
   Use `script-grep` with query `"Rally"` or `"RaceArea"`.
2. **Read Script Logic:**
   Call `get-script-content` on relevant LocalScripts/ModuleScripts (e.g. `StarterPlayer.StarterPlayerScripts.Client.Controllers...`) to confirm:
   - Event currency name/attribute (e.g. `Save.Get().RallyCoins` or `EventCurrency`).
   - Shop catalogue structure (item IDs, costs, limited item flags).
   - Race start/finish signals.

---

## Step 5: Hub Fine-Tuning
Once exact remote names and checkpoint names are confirmed:
1. Update `findRallyArea()`, `getCheckpoints()`, and `findEventRemotes()` in `1linkhive/StealAnEgg/LH_SourcesHub.lua` if specific names diverge from the generic patterns.
2. In `eventShopSection`, update `Options` in the `Target Item` dropdown to match the real limited items available in the shop catalogue.
3. Test locally in pure Luau mock harness (`tests/run_test.js`) to assert clean loading and no syntax errors.

---

## Step 6: Git Commit & Push Policy
Follow mandatory repository protocol:
1. Commit and push inside submodule `1linkhive` first.
2. Stage and commit submodule pointer in the parent repository.
3. Push parent repository.
