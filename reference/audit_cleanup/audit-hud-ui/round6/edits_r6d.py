# audit-hud-ui round 6 item 0, the real fix (the lead 02:1xZ, after audit-server's check: no server hold; the leave window
# is tiny: FFA respawn 3 s + AutoGrace 5 = 8 s, the lock 5 s, the respawn cover ~+7 s): the LEAVE QUEUE + LobbyBack.
#  SplattedScreenV2.LeaveQueue (default ON; the user's "Yes, fix it"; OFF = before): a LOBBY / L / Y press inside the lock
#  queues the leave (LOBBY keeps its look; its key line counts "LEAVING IN n"); it goes out by itself QueueMargin s after
#  the lock (one request); a server "InCombat" (a match server's lock the card cannot see) queues ONE retry for the round's
#  lock end (DeathInfo.LeaveLockAt); a second press cancels (UiBack), SPAWN respawns and cancels; a press while a respawn
#  is under way plays UiError (no more silent presses). While a leave is queued or out the card holds the respawn
#  (HoldsRespawn): MatchHud passes HoldTimer and RespawnFlow's timer cover waits.
#  SplattedScreenV2.LobbyBack (default ON): when the respawn that dried LOBBY away does not come, LOBBY comes back.
import os, re, json
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x
def between(text, start, end_marker):
    a = text.index(start)
    b = text.index(end_marker, a) + len(end_marker)
    return text[a:b]

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController."
CARD = U + "MatchHud.Screens.SplattedScreenV2"
HUD = U + "MatchHud"
FLOW = U + "MatchHud.RespawnFlow"
SPEC = "ServerStorage.Tests.Audit.Hud.LeaveTiming.spec"
SRC = {
    CARD: (1204899497, os.path.join(ROOT, "after", CARD + ".lua")),
    HUD: (1988730972, os.path.join(ROOT, "after", HUD + ".lua")),
    FLOW: (2131018033, os.path.join(ROOT, "dead_specs", "autosave10", FLOW + ".lua")),
    SPEC: (1433845710, os.path.join(HERE, "LeaveTiming.spec.lua")),
}
texts = {}
for path, (base, p) in SRC.items():
    b = open(p, "rb").read()
    assert h(b) == base, (path, h(b))
    texts[path] = b.decode("utf8")
card = texts[CARD]

old_tryleave = between(card, "function DeathScreenV2.TryLeave(self: DeathScreen, now: number?): boolean\n", "\tUiFx.PlaySound(UiFx.Sounds.Confirm)\n\treturn true\nend\n")
new_tryleave = '''-- (2026-11-14, round 6 item 0) The leave request itself (a press, or a queued leave whose time came): sent -> LEAVING...
local function sendLeave(self: DeathScreen, at: number): boolean
	local request = self._host.RequestLeave
	local sent = false
	if request ~= nil then
		local ok, result = pcall(request)
		if not ok then
			warn("[UIController] LOBBY leave request failed: " .. tostring(result))
		end
		sent = ok and result == true
	end
	if not sent then
		refuseLeave(self, FinalMotion.Texts.CantNow, "NotSent", at)
		return false
	end
	self._queueTries += 1
	self._leavingAt = at
	self._refusal = nil
	addImpact(self, at)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	return true
end

function DeathScreenV2.TryLeave(self: DeathScreen, now: number?): boolean
	local view = self._view
	local info = self._info
	if view == nil or view.Lobby == nil or info == nil or info.LobbyAllowed == false then
		return false
	end
	local queue = DeathScreenV2.LeaveQueue == true
	local at = now or self._lastNow
	if queue and self._queueUntil ~= nil then
		-- (2026-11-14, LeaveQueue) a second press cancels the queued leave
		self._queueUntil = nil
		self._lobbyPressAt = at
		UiFx.PlaySound(UiFx.Sounds.Back)
		return false
	end
	if self._leavingAt ~= nil or self._lobbyGoneAt ~= nil or self._pendingAt ~= nil or self._respawning then
		if queue and self._leavingAt == nil then
			UiFx.PlaySound(UiFx.Sounds.Error) -- (2026-11-14) a respawn is under way: refused, not silently
		end
		return false
	end
	self._lobbyPressAt = at
	local lockUntil = FinalMotion.lockUntil(info :: any)
	if lockUntil ~= nil and at + self._serverOffset < lockUntil then
		if queue then
			-- (2026-11-14, LeaveQueue) queued: it goes out by itself once the lock is over
			self._queueUntil = lockUntil + DeathScreenV2.QueueMargin
			self._refusal = nil
			addImpact(self, at)
			UiFx.PlaySound(UiFx.Sounds.Confirm)
			return false
		end
		refuseLeave(self, FinalMotion.Texts.InCombat, "InCombat", at)
		return false
	end
	return sendLeave(self, at)
end

-- (2026-11-14, round 6 item 0) Whether this card holds the respawn: a leave queued or out while LeaveQueue is on (MatchHud
-- passes it to RespawnFlow as HoldTimer: the timer's cover waits, so a queued press is never lost under it).
function DeathScreenV2.HoldsRespawn(self: DeathScreen): boolean
	return DeathScreenV2.LeaveQueue == true and self._info ~= nil and (self._queueUntil ~= nil or self._leavingAt ~= nil)
end
'''

old_state = between(card, "\t-- the cover started without a leave of ours (the automatic respawn): LOBBY dries away\n", "\t\telse FinalMotion.keyLine(self._lobbyKey)\n")
assert "\tif self._lobbyGoneAt == nil and self._leavingAt == nil and self._respawning then\n" in old_state
mid = old_state[old_state.index("\t-- the refusal on the key line"):old_state.index("\tlocal state = if info.LobbyAllowed == false\n")]
new_state = ('''	-- (2026-11-14, LeaveQueue) a queued leave goes out once its time comes (one request; a 2nd press or SPAWN cancels it)
	local queueUntil = self._queueUntil
	if queueUntil ~= nil and serverNow >= queueUntil then
		self._queueUntil = nil
		if self._leavingAt == nil and self._lobbyGoneAt == nil and self._pendingAt == nil and not self._respawning then
			sendLeave(self, now)
		end
	end
	-- the cover started without a leave of ours (the automatic respawn): LOBBY dries away
	if self._lobbyGoneAt == nil and self._leavingAt == nil and self._respawning then
		self._lobbyGoneAt = now
		self._queueUntil = nil
	elseif DeathScreenV2.LobbyBack == true and self._lobbyGoneAt ~= nil and self._leavingAt == nil and not self._respawning then
		-- (2026-11-14, round 6 item 0) no respawn came and the player is still splatted: LOBBY comes back
		self._lobbyGoneAt = nil
		self._lobbyFreeAt = now -- it pops in again
	end
''' + mid + '''	local queued = self._queueUntil ~= nil -- (2026-11-14, LeaveQueue) its countdown replaces a refusal on the key line
	local state = if info.LobbyAllowed == false
		then "Hidden"
		elseif self._lobbyGoneAt ~= nil then "Gone"
		elseif self._leavingAt ~= nil then "Leaving"
		elseif refusal ~= nil and not queued then "Refused"
		elseif locked then "Locked"
		else "Lit"
	self._lobbyState = state
	self._lobbyReason = if state == "Refused" then reason else nil
	self._lobbyKeyText = if state == "Refused"
		then refusal :: string
		elseif state == "Leaving" or state == "Hidden" then ""
		elseif queued then string.format(DeathScreenV2.QueueText, math.max(1, math.ceil((self._queueUntil :: number) - serverNow)))
		else FinalMotion.keyLine(self._lobbyKey)
''')

EDITS = {}
EDITS[CARD] = [
("""DeathScreenV2.Glints = GLINTS
""",
"""DeathScreenV2.Glints = GLINTS
-- (2026-11-14, round 6 item 0: the user's mid-round leave, "Yes, fix it"; DECISIONS_OVERNIGHT Round 6)
-- LeaveQueue: a LOBBY press (click / tap, L, pad Y) inside the leave lock queues the leave: LOBBY keeps its look, its key
-- line counts QueueText, and the request goes out by itself QueueMargin s after the lock (one request; a server
-- "InCombat" answer queues ONE retry for the round's lock end, DeathInfo.LeaveLockAt). A second press cancels it, SPAWN
-- respawns and cancels it, a press while a respawn is under way plays the error cue, and the respawn's timer cover
-- waits while a leave is queued or out (HoldsRespawn). false = before 11-14: refused (IN COMBAT), nothing kept.
-- LobbyBack: when the respawn that dried LOBBY away does not come (RespawnFlow's cover gave up, a refused RESPAWN NOW),
-- LOBBY comes back (it pops in). false = before 11-14: gone for the rest of that death, every press ignored.
DeathScreenV2.LeaveQueue = true
DeathScreenV2.QueueMargin = 0.2 -- s after the lock (the server's clock) a queued leave goes out
DeathScreenV2.QueueText = "LEAVING IN %d"
DeathScreenV2.LobbyBack = true
"""),
("""	LobbyAllowed: boolean?, -- (2026-10-21, Final) false: no LOBBY (no way out from here); default true
""",
"""	LobbyAllowed: boolean?, -- (2026-10-21, Final) false: no LOBBY (no way out from here); default true
	-- (2026-11-14, round 6) the round's lock end on the server's side (set on a match server too, where LobbyLockUntil is
	-- nil): when a queued leave the server refused "InCombat" goes out again (LeaveQueue)
	LeaveLockAt: number?,
"""),
("""	SetLeave: (self: DeathScreen, text: string?, tone: string?) -> (),
	TryLeave: (self: DeathScreen, now: number?) -> boolean,
""",
"""	SetLeave: (self: DeathScreen, text: string?, tone: string?, reason: string?) -> (),
	TryLeave: (self: DeathScreen, now: number?) -> boolean,
	HoldsRespawn: (self: DeathScreen) -> boolean, -- (2026-11-14) a leave queued or out (LeaveQueue)
"""),
("""	_refusal: { Text: string, Reason: string, At: number }?, -- the card's own refusal (the lock, nothing sent)
""",
"""	_refusal: { Text: string, Reason: string, At: number }?, -- the card's own refusal (the lock, nothing sent)
	_queueUntil: number?, -- (2026-11-14, LeaveQueue) a queued leave goes out at this server time
	_queueTries: number, -- (2026-11-14) requests this death's LOBBY sent (a retry only while under 2)
"""),
("""	self._refusal = nil
	self._lobbyGoneAt = nil
	self._lobbyLocked = nil
""",
"""	self._refusal = nil
	self._queueUntil = nil
	self._queueTries = 0
	self._lobbyGoneAt = nil
	self._lobbyLocked = nil
"""),
("""		_refusal = nil,
		_lobbyGoneAt = nil,
""",
"""		_refusal = nil,
		_queueUntil = nil,
		_queueTries = 0,
		_lobbyGoneAt = nil,
"""),
("""		TryLeave = DeathScreenV2.TryLeave,
""",
"""		TryLeave = DeathScreenV2.TryLeave,
		HoldsRespawn = DeathScreenV2.HoldsRespawn,
"""),
("""function DeathScreenV2.SetLeave(self: DeathScreen, text: string?, tone: string?)
""",
"""function DeathScreenV2.SetLeave(self: DeathScreen, text: string?, tone: string?, reason: string?)
"""),
("""		if self._leavingAt ~= nil then
			self._leavingAt = nil -- the leave was refused: SPAWN comes back
			self._spawnBackAt = now
		end
""",
"""		if self._leavingAt ~= nil then
			self._leavingAt = nil -- the leave was refused: SPAWN comes back
			self._spawnBackAt = now
			-- (2026-11-14, LeaveQueue) refused "InCombat" (a lock the card cannot see: a match server's): ONE more try once the
			-- round's lock is over
			local info = self._info
			if DeathScreenV2.LeaveQueue == true and reason == "InCombat" and self._queueTries < 2 and info ~= nil then
				local serverNow = now + self._serverOffset
				local lockAt = info.LeaveLockAt
				self._queueUntil = math.max(serverNow + 1, (if type(lockAt) == "number" then lockAt else serverNow) + DeathScreenV2.QueueMargin)
			end
		end
"""),
(old_tryleave, new_tryleave),
("""	if self._leavingAt ~= nil then
		return false -- (2026-10-21, Final) LOBBY was pressed: SPAWN stood down
	end
	self._pendingAt = at
""",
"""	if self._leavingAt ~= nil then
		return false -- (2026-10-21, Final) LOBBY was pressed: SPAWN stood down
	end
	self._queueUntil = nil -- (2026-11-14, LeaveQueue) SPAWN wins: a queued leave is cancelled
	self._pendingAt = at
"""),
(old_state, new_state),
("""				Reason = self._lobbyReason,
				Hover = math.floor(self._lobbyHover * 1000 + 0.5) / 1000,
""",
"""				Reason = self._lobbyReason,
				Queued = self._queueUntil ~= nil, -- (2026-11-14, LeaveQueue)
				Hover = math.floor(self._lobbyHover * 1000 + 0.5) / 1000,
"""),
]
EDITS[HUD] = [
("""		LobbyAllowed = QuitModel.request(if matchId ~= nil then matchId else store.Match.MatchId, store.Match.Phase) ~= nil,
	}
""",
"""		LobbyAllowed = QuitModel.request(if matchId ~= nil then matchId else store.Match.MatchId, store.Match.Phase) ~= nil,
		-- (2026-11-14, round 6 item 0) the round's lock end as the server counts it, also on a match server (a queued leave's
		-- retry after "InCombat"; the card's LeaveQueue)
		LeaveLockAt = diedAt + quitCombatLock(),
	}
"""),
("""				setLeave(splatted, if tone == "Idle" then nil else text, if tone == "Busy" then "busy" elseif tone == "Refused" then "refused" else nil)
""",
"""				-- (2026-11-14, round 6 item 0) + the row's reason: a queued leave tries once more after a server "InCombat"
				setLeave(splatted, if tone == "Idle" then nil else text, if tone == "Busy" then "busy" elseif tone == "Refused" then "refused" else nil, if tone == "Refused" then leave.Reason else nil)
"""),
("""		LeaveRefused = self._lobbyLeave.Stage ~= "Sending" and self._lobbyLeave.Stage ~= "Left",
	})
end
""",
"""		LeaveRefused = self._lobbyLeave.Stage ~= "Sending" and self._lobbyLeave.Stage ~= "Left",
		-- (2026-11-14, round 6 item 0) the card holds the respawn while a leave is queued or out (its LeaveQueue): the timer's
		-- cover waits, so the press is not lost under it
		HoldTimer = splatted ~= nil and type((splatted :: any).HoldsRespawn) == "function" and (splatted :: any):HoldsRespawn(),
	})
end
"""),
]
EDITS[FLOW] = [
("""	LeaveRefused: boolean?, -- (2026-10-21) the leave request was refused or timed out (no request out, no Ok)
}
""",
"""	LeaveRefused: boolean?, -- (2026-10-21) the leave request was refused or timed out (no request out, no Ok)
	HoldTimer: boolean?, -- (2026-11-14, round 6 item 0) a leave is queued or out on the death screen: the timer's cover waits
}
"""),
("""		elseif not facts.Alive
			and self._timerFor ~= facts.RespawnAt
""",
"""		elseif not facts.Alive
			and facts.HoldTimer ~= true
			and self._timerFor ~= facts.RespawnAt
"""),
]
EDITS[SPEC] = [(texts[SPEC], open(os.path.join(HERE, "LeaveTiming.v2.spec.lua"), encoding="utf8").read())]

out_dir = os.path.join(HERE, "after_d")
os.makedirs(out_dir, exist_ok=True)
plan = []
for path in (CARD, HUD, FLOW, SPEC):
    base = SRC[path][0]
    t = texts[path]
    swaps = EDITS[path]
    for o, n in swaps:
        assert t.count(o) == 1, (path, t.count(o), o[:80])
        t = t.replace(o, n)
        if path != SPEC:
            for line in n.split("\n"):
                assert not line.lstrip().startswith("("), (path, line)
    out = t.encode("utf8")
    open(os.path.join(out_dir, path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base, "After": h(out), "Bytes": len(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], base, h(out), len(texts[path].encode()), len(out)))
json.dump(plan, open(os.path.join(HERE, "plan_r6d.json"), "w"), indent=1)
