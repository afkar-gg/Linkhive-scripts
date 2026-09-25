# agent.md

See [AGENTS.md](file:///c:/Users/Ren/AppData/Local/Potassium/scripts/1linkhive/StealAnEgg/AGENTS.md) for full documentation.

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
