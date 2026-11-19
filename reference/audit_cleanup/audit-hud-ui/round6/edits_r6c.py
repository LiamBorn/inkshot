# audit-hud-ui round 6 item 0 follow-up (the lead 02:0xZ: "if you see a cheap guard for a silently dropped press, add it"):
# SplattedScreenV2.LobbyBack. The card's LOBBY dries away for the rest of a death once a respawn is under way
# (_lobbyGoneAt: a SPAWN press, or RespawnFlow's cover). When that cover goes WITHOUT a respawn (the timer's cover gives up
# after TimerWait while the server holds the player dead; a refused RESPAWN NOW), the player is still splatted, but LOBBY
# stayed gone and TryLeave ignored L / Y / clicks without a sound. The lead's run: respawned at ~+24 s, not +10.5 s, and
# L at +20 s did nothing. LobbyBack (default true: the user's "Yes, fix it") brings LOBBY back (it pops in, lit once the
# lock is over) as soon as no respawn is under way and no leave is out; false = before. + a LeaveTiming case.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

CARD = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV2"
SPEC = "ServerStorage.Tests.Audit.Hud.LeaveTiming.spec"
EDITS = {}
EDITS[CARD] = (1204899497, os.path.join(HERE, "..", "after", CARD + ".lua"), [
("""DeathScreenV2.Glints = GLINTS
""",
"""DeathScreenV2.Glints = GLINTS
-- (2026-11-14, round 6 item 0: the user's mid-round leave; DECISIONS_OVERNIGHT Round 6) true: when the respawn that dried
-- LOBBY away does not come (RespawnFlow's timer cover gave up while the server holds the player, a refused RESPAWN NOW),
-- LOBBY comes back (it pops in; lit once the lock is over); false = before 11-14: it stays gone for the rest of that
-- death and every press on it is ignored without a sound
DeathScreenV2.LobbyBack = true
"""),
("""	if self._lobbyGoneAt == nil and self._leavingAt == nil and self._respawning then
		self._lobbyGoneAt = now
	end
""",
"""	if self._lobbyGoneAt == nil and self._leavingAt == nil and self._respawning then
		self._lobbyGoneAt = now
	elseif DeathScreenV2.LobbyBack == true and self._lobbyGoneAt ~= nil and self._leavingAt == nil and not self._respawning then
		-- (2026-11-14, round 6 item 0) no respawn came and the player is still splatted: LOBBY comes back
		self._lobbyGoneAt = nil
		self._lobbyFreeAt = now -- it pops in again
	end
"""),
])
EDITS[SPEC] = (1433845710, os.path.join(HERE, "LeaveTiming.spec.lua"), [
("""-- detached copies of the DeathScreenFinal template and an empty EquipScreen; the place is only read.
""",
"""-- detached copies of the DeathScreenFinal template and an empty EquipScreen; the place is only read. (Later on 11-14) +
-- a player held dead past the automatic respawn: SplattedScreenV2.LobbyBack brings LOBBY back once the cover gives up.
"""),
("""local Ui = require(MatchHudFolder.Ui)
""",
"""local Ui = require(MatchHudFolder.Ui)
local RespawnFlow = require(MatchHudFolder.RespawnFlow)
local CardV2 = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
"""),
("""			cleanup(r)
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
""",
"""			cleanup(r)
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("held dead past the automatic respawn: when the timer cover gives up, LOBBY comes back and a press sends (off: it stays gone, the press is ignored)", function()
			for _, back in { true, false } do
				local was = CardV2.LobbyBack
				CardV2.LobbyBack = back
				local r = rig()
				t.expect(r).never.toBeNil()
				if r == nil then
					CardV2.LobbyBack = was
					return
				end
				local ok, problem = pcall(function()
					-- a gun splat whose lock is long over; the automatic respawn is due now, but none comes (the server holds the
					-- player)
					local now = Workspace:GetServerTimeNow()
					r.Events:Fire("CombatantEliminated", {
						VictimId = 1,
						KillerId = 2,
						KillerName = "Bot",
						WeaponId = "InkSniper",
						SourceKind = "Weapon",
						ServerTime = now - 20,
					})
					r.Me:SetAttribute(ATTR.Alive, false)
					r.Me:SetAttribute(ATTR.RespawnReadyAt, now - 4)
					r.Me:SetAttribute(ATTR.RespawnAt, now + 0.1)
					for _ = 1, 30 do
						frame(r)
					end
					t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Covered") -- the timer's cover (no splatter on a preview source)
					t.expect(lobbyOf(r).State).toBe("Gone")
					for _ = 1, math.ceil((RespawnFlow.TimerWait + 0.3) * 60) do
						frame(r)
					end
					t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Dead") -- it gave up: still splatted
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					if back then
						t.expect(sent(r)).toBe(1)
						frame(r)
						t.expect(lobbyOf(r).State).toBe("Leaving")
					else
						t.expect(lobbyOf(r).State).toBe("Gone") -- before 11-14: gone for the rest of that death
						t.expect(sent(r)).toBe(0) -- and the press ignored
					end
				end)
				cleanup(r)
				CardV2.LobbyBack = was
				if not ok then
					error(problem, 0)
				end
			end
			t.expect(CardV2.LobbyBack).toBe(true) -- the default: on (the user's \"fix it\")
		end)
	end)
end
"""),
])

out_dir = os.path.join(HERE, "after_c")
os.makedirs(out_dir, exist_ok=True)
plan = []
for path, (base, src_path, swaps) in EDITS.items():
    src = open(src_path, "rb").read()
    assert h(src) == base, (path, h(src))
    t = src.decode("utf8")
    for o, n in swaps:
        assert t.count(o) == 1, (path, t.count(o), o[:70])
        t = t.replace(o, n)
    for o, n in swaps:  # the inserted code only: a statement line starting with "(" is a Luau ambiguity
        for line in n.split("\n"):
            assert not line.lstrip().startswith("("), (path, line)
    out = t.encode("utf8")
    open(os.path.join(out_dir, path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], base, h(out), len(src), len(out)))
json.dump(plan, open(os.path.join(HERE, "plan_r6c.json"), "w"), indent=1)
