# Review fixes: outcome per finding (2026-10-14)

**Who and when**
- Writer: admin-code-review. It owns the commands helper's files: AdminService `startPowers`, PowerEffects,
  PowerCommand, the Commands modules and their specs.
- Pushed under the playtest lock at 20:14–20:18 EDT.

**Records**
- `agents/commands/CHANGES.md` § "Review fixes (2026-10-14)": checksums, before/after copies, hunks.
- Playtest evidence: `repro_log.txt`, made with `repro_playtest.lua`.

**Result**
- Admin specs: 605 passed / 0 failed / 1 skipped.
- Live checksums:

| Script | Checksum |
|---|---|
| AdminService | 1332876533 |
| PowerEffects | 1766566060 |
| weapon | 268111374 |
| unweapon | 1874739745 |
| PowerEffects.spec | 1363202846 |
| PowerCommands.spec | 194349499 |
| PlayerCommands.spec | 3091007380 |

## Per finding

| # | Outcome | Notes |
|---|---|---|
| 1 | **Fixed (commands side)** | PowerEffects `PlayerLeft` (Players.PlayerRemoving): when the last IsAdmin player leaves, it resumes a paused clock, unfreezes bots and turns rounds back on. Each call is guarded, with one `[Admin]` line. Verified live: sole admin + `freezebots on` → released "bots moving". The 600 s MaxClockPause cap is admin-match-live's (landed in MatchMachine). **Not done:** gating rewards for splats on frozen bots (match owners). |
| 2 | **Not fixed: not my file** (DashModel, coordinator) | Suggested hunk below (§A). |
| 3 | **Fixed (Option A)** | Speed / Jump exempt only an IsAdmin player or a bot, and only above 1x (Apply + Respawned). A slow-down never exempts. Verified live: 0.5x → not exempt, 2x → exempt, 1x → not exempt. admin-movement-live should re-check its 1e row (0.5x is no longer exempt, by design). |
| 4 | **Fixed (command side)** | `weapon <lobby player> <gun>` with the default `spawn` arms one life only ("for one life · starts when you deploy"); the deploy's spawn equips it and clears AdminWeapon. Only an explicit `changed` keeps it. Verified live. Reward gating is the coordinator's Powers.UsedThisRound change. |
| 5 | Not fixed: not my file (AdminDashboardConfig, coordinator) | Default the Players page target to "", or make group-targeted Give/Splat Confirm rows. |
| 6 | **Fixed** | `startPowers`: Powers.Start first, then PowerEffects.Start, each in its own pcall with its own warning. |
| 7 | Not fixed: not my file (DashView, coordinator) | |
| 8 | Not fixed: not my file (AdminController, coordinator) | |
| 9 | Not fixed: not my file (AdminDashboardConfig, coordinator) | Store `length = "1d"` by default, or refuse "Pick a ban length" locally. |
| 10 | **Fixed (clear on leave)** | Any player leaving clears Spectate on every admin watching them (PowerEffects `PlayerLeft`; spec-tested, not checked live: it needs 2 players). Excluding Spectate from UsedThisRound is the coordinator's (Powers). |
| 11 | **Fixed** | (a) `changed` now writes the power after the equip. **Correction to FINDINGS:** the double equip didn't really happen, because Powers.Changed is deferred in this place and `equipWeapon(skipIfHeld)` found the gun held. The new order is just safe in both signal modes. (b) `spawn` on a player who holds a `changed` gun clears that power. (c) The automatic re-equip (Apply, Respawned) follows `ownLoadoutsAllowed`, so Gun Game / fixed weapon modes keep their weapons. |
| 12 | Not fixed: not my files | Powers.track (coordinator), DashView / HudEntry (coordinator), AdminTuning.watchBlasts (weapons). |
| 13 | Not fixed: not my file (DashView / controller, coordinator) | |
| i | Not fixed: coordinator's Drafts | Move `StarterGui.UI.Drafts.AdminDashboardScreen_Import` to ServerStorage if D1 should hold literally. |

## Items from the coordinator's list

**7. `respawn me` twice sent the player to the lobby: not reproduced; no change.**
- In my playtest the player did five `respawn me` in a row: deploy, in place ×2, Lobby L (`MatchService:LeaveMatch`)
  → re-deploy, then in place again. They stayed Deployed true and alive every time.
- The repro wraps `RespawnService.SetHeld` and watches `RotationService.DeployedChanged`. The only hold came from the
  Lobby L step, and its traceback ran through MatchService.Environment Bench → MatchMachine.LeaveMatch.
- The respawn command calls `RespawnService:SpawnNow` for a deployed player, and nothing in that path holds them.
- Most likely cause: the rotation round ended between the movement session's two respawns.
  `RotationMachine._closeRound` → `_sendEveryoneToLobby` holds every deployed player and sets Deployed false, which
  matches "Deployed false, dead".
- If it recurs, run `repro_playtest.lua` (or just its SetHeld wrapper). It names the caller.

**8. `fillink 1` refused: not changed, by design.**
- The Team wire is a number. `ArgTypes.Team.Encode("1")` → 1, so the `\` bar and the dashboard already send 1.
- The ArgTypes spec deliberately asserts `Team.Parse("1") == false` (strict server wire).
- The refusal only happens for a server-side `Dispatch(player, "fillink", { "1" })`; pass `{ 1 }`.

**Seen live, for the weapons / Equip owners (not commands).** After a one-life InkSniper had been equipped and its
power cleared, the player still held the InkSniper:
- after `respawn me` (SpawnNow in place);
- after Lobby L → re-deploy.

So in rotation rounds a spawn does not re-apply the player's own loadout. The pre-existing `weapon ... spawn` ("until
their next spawn") therefore lasts longer than it says. This may be the `InventoryService:GetSpawnLoadout` undeclared
`current` bug the commands helper reported earlier, or the Equip frame's RequestEquipLoadout, which only runs from the
client.

## §A. Suggested DashModel hunk for #2 (coordinator's file)

In `DashModel.resolve`, encode text through the argument's own ArgType, as the `\` bar does. A Span arg becomes
64-byte chunks; a plain text arg over 64 bytes is refused locally.

Replace:
```lua
				elseif key == "text" then
					local t = values.text
					if type(t) ~= "string" or t == "" then
						return nil, "Type something first"
					end
					table.insert(args, t)
				else
					local stored = (ctx.Stored or {})[key]
					if stored ~= nil and stored ~= "" then
						table.insert(args, stored)
					end -- an empty optional (reason) is left out
				end
```
with:
```lua
				elseif key == "text" then
					local t = values.text
					if type(t) ~= "string" or t == "" then
						return nil, "Type something first"
					end
					local why = pushText(name, args, t)
					if why ~= nil then
						return nil, why
					end
				else
					local stored = (ctx.Stored or {})[key]
					if type(stored) == "string" and stored ~= "" then
						local why = pushText(name, args, stored)
						if why ~= nil then
							return nil, why
						end
					elseif stored ~= nil and stored ~= "" then
						table.insert(args, stored)
					end -- an empty optional (reason) is left out
				end
```
And add, inside `resolve` before the `for _, s in sends(send) do` loop (it needs `ctx`):
```lua
	-- Text goes out as the argument's ArgType encodes it: a Span text in chunks of <= 64 bytes (the DebugCommand schema)
	local function pushText(name: string, args: { any }, text: string): string?
		local entry = DashModel.entry(ctx, name)
		local def = entry and entry.Args and entry.Args[#args + 1]
		local T = def and ctx.ArgTypes and ctx.ArgTypes[def.Type]
		if T ~= nil and type(T.Encode) == "function" then
			local ok, wire, why = pcall(T.Encode, text, def, 8 - #args)
			if not ok or wire == nil then
				return if type(why) == "string" then why else "That text is too long"
			end
			if type(wire) == "table" then
				for _, chunk in wire do
					table.insert(args, chunk)
				end
			else
				table.insert(args, wire)
			end
			return nil
		end
		if #text > 64 then
			return "That text is too long (64 bytes at most)"
		end
		table.insert(args, text)
		return nil
	end
```
Notes on the hunk:
- `entry.Args[#args + 1]` is the slot the text fills. This holds for kick (player, reason), ban (player, duration,
  reason) and announce (message).
- The Confirm `true` is still appended after, so the dispatcher's span ends at it.
- Check it against DashboardModel.spec, which may assert one text arg.
