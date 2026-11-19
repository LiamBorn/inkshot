-- audit-hud-ui round 6 item 0, step B: the leave queue + LobbyBack (SplattedScreenV2), MatchHud (LeaveLockAt, the row's
-- reason, HoldTimer), RespawnFlow (HoldTimer). Every check before any write; rollback copies made when missing.
local DRY = false
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV2, Base = 1204899497, After = 3954081616, Swaps = {
	{ [==[DeathScreenV2.Glints = GLINTS
]==], [==[DeathScreenV2.Glints = GLINTS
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
]==] },
	{ [==[	LobbyAllowed: boolean?, -- (2026-10-21, Final) false: no LOBBY (no way out from here); default true
]==], [==[	LobbyAllowed: boolean?, -- (2026-10-21, Final) false: no LOBBY (no way out from here); default true
	-- (2026-11-14, round 6) the round's lock end on the server's side (set on a match server too, where LobbyLockUntil is
	-- nil): when a queued leave the server refused "InCombat" goes out again (LeaveQueue)
	LeaveLockAt: number?,
]==] },
	{ [==[	SetLeave: (self: DeathScreen, text: string?, tone: string?) -> (),
	TryLeave: (self: DeathScreen, now: number?) -> boolean,
]==], [==[	SetLeave: (self: DeathScreen, text: string?, tone: string?, reason: string?) -> (),
	TryLeave: (self: DeathScreen, now: number?) -> boolean,
	HoldsRespawn: (self: DeathScreen) -> boolean, -- (2026-11-14) a leave queued or out (LeaveQueue)
]==] },
	{ [==[	_refusal: { Text: string, Reason: string, At: number }?, -- the card's own refusal (the lock, nothing sent)
]==], [==[	_refusal: { Text: string, Reason: string, At: number }?, -- the card's own refusal (the lock, nothing sent)
	_queueUntil: number?, -- (2026-11-14, LeaveQueue) a queued leave goes out at this server time
	_queueTries: number, -- (2026-11-14) requests this death's LOBBY sent (a retry only while under 2)
]==] },
	{ [==[	self._refusal = nil
	self._lobbyGoneAt = nil
	self._lobbyLocked = nil
]==], [==[	self._refusal = nil
	self._queueUntil = nil
	self._queueTries = 0
	self._lobbyGoneAt = nil
	self._lobbyLocked = nil
]==] },
	{ [==[		_refusal = nil,
		_lobbyGoneAt = nil,
]==], [==[		_refusal = nil,
		_queueUntil = nil,
		_queueTries = 0,
		_lobbyGoneAt = nil,
]==] },
	{ [==[		TryLeave = DeathScreenV2.TryLeave,
]==], [==[		TryLeave = DeathScreenV2.TryLeave,
		HoldsRespawn = DeathScreenV2.HoldsRespawn,
]==] },
	{ [==[function DeathScreenV2.SetLeave(self: DeathScreen, text: string?, tone: string?)
]==], [==[function DeathScreenV2.SetLeave(self: DeathScreen, text: string?, tone: string?, reason: string?)
]==] },
	{ [==[		if self._leavingAt ~= nil then
			self._leavingAt = nil -- the leave was refused: SPAWN comes back
			self._spawnBackAt = now
		end
]==], [==[		if self._leavingAt ~= nil then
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
]==] },
	{ [==[function DeathScreenV2.TryLeave(self: DeathScreen, now: number?): boolean
	local view = self._view
	local info = self._info
	if view == nil or view.Lobby == nil or info == nil or info.LobbyAllowed == false then
		return false
	end
	if self._leavingAt ~= nil or self._lobbyGoneAt ~= nil or self._pendingAt ~= nil or self._respawning then
		return false
	end
	local at = now or self._lastNow
	self._lobbyPressAt = at
	local lockUntil = FinalMotion.lockUntil(info :: any)
	if lockUntil ~= nil and at + self._serverOffset < lockUntil then
		refuseLeave(self, FinalMotion.Texts.InCombat, "InCombat", at)
		return false
	end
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
	self._leavingAt = at
	self._refusal = nil
	addImpact(self, at)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	return true
end
]==], [==[-- (2026-11-14, round 6 item 0) The leave request itself (a press, or a queued leave whose time came): sent -> LEAVING...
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
]==] },
	{ [==[	if self._leavingAt ~= nil then
		return false -- (2026-10-21, Final) LOBBY was pressed: SPAWN stood down
	end
	self._pendingAt = at
]==], [==[	if self._leavingAt ~= nil then
		return false -- (2026-10-21, Final) LOBBY was pressed: SPAWN stood down
	end
	self._queueUntil = nil -- (2026-11-14, LeaveQueue) SPAWN wins: a queued leave is cancelled
	self._pendingAt = at
]==] },
	{ [==[	-- the cover started without a leave of ours (the automatic respawn): LOBBY dries away
	if self._lobbyGoneAt == nil and self._leavingAt == nil and self._respawning then
		self._lobbyGoneAt = now
	end
	-- the refusal on the key line: MatchHud's row first (SetLeave), else the card's own (2 s)
	local refusal: string? = nil
	local reason: string? = nil
	local refusedAt: number? = nil
	if self._leaveTone == "refused" then
		refusal = if self._leaveText ~= "" then self._leaveText else texts.CantNow
		reason, refusedAt = "Leave", self._leaveRefusedAt
	else
		local own = self._refusal
		if own ~= nil and now - own.At < FinalMotion.Refused.Hold then
			refusal, reason, refusedAt = own.Text, own.Reason, own.At
		end
	end
	local state = if info.LobbyAllowed == false
		then "Hidden"
		elseif self._lobbyGoneAt ~= nil then "Gone"
		elseif self._leavingAt ~= nil then "Leaving"
		elseif refusal ~= nil then "Refused"
		elseif locked then "Locked"
		else "Lit"
	self._lobbyState = state
	self._lobbyReason = if state == "Refused" then reason else nil
	self._lobbyKeyText = if state == "Refused"
		then refusal :: string
		elseif state == "Leaving" or state == "Hidden" then ""
		else FinalMotion.keyLine(self._lobbyKey)
]==], [==[	-- (2026-11-14, LeaveQueue) a queued leave goes out once its time comes (one request; a 2nd press or SPAWN cancels it)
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
	-- the refusal on the key line: MatchHud's row first (SetLeave), else the card's own (2 s)
	local refusal: string? = nil
	local reason: string? = nil
	local refusedAt: number? = nil
	if self._leaveTone == "refused" then
		refusal = if self._leaveText ~= "" then self._leaveText else texts.CantNow
		reason, refusedAt = "Leave", self._leaveRefusedAt
	else
		local own = self._refusal
		if own ~= nil and now - own.At < FinalMotion.Refused.Hold then
			refusal, reason, refusedAt = own.Text, own.Reason, own.At
		end
	end
	local queued = self._queueUntil ~= nil -- (2026-11-14, LeaveQueue) its countdown replaces a refusal on the key line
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
]==] },
	{ [==[				Reason = self._lobbyReason,
				Hover = math.floor(self._lobbyHover * 1000 + 0.5) / 1000,
]==], [==[				Reason = self._lobbyReason,
				Queued = self._queueUntil ~= nil, -- (2026-11-14, LeaveQueue)
				Hover = math.floor(self._lobbyHover * 1000 + 0.5) / 1000,
]==] },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud, Base = 1988730972, After = 28609225, Swaps = {
	{ [==[		LobbyAllowed = QuitModel.request(if matchId ~= nil then matchId else store.Match.MatchId, store.Match.Phase) ~= nil,
	}
]==], [==[		LobbyAllowed = QuitModel.request(if matchId ~= nil then matchId else store.Match.MatchId, store.Match.Phase) ~= nil,
		-- (2026-11-14, round 6 item 0) the round's lock end as the server counts it, also on a match server (a queued leave's
		-- retry after "InCombat"; the card's LeaveQueue)
		LeaveLockAt = diedAt + quitCombatLock(),
	}
]==] },
	{ [==[				setLeave(splatted, if tone == "Idle" then nil else text, if tone == "Busy" then "busy" elseif tone == "Refused" then "refused" else nil)
]==], [==[				-- (2026-11-14, round 6 item 0) + the row's reason: a queued leave tries once more after a server "InCombat"
				setLeave(splatted, if tone == "Idle" then nil else text, if tone == "Busy" then "busy" elseif tone == "Refused" then "refused" else nil, if tone == "Refused" then leave.Reason else nil)
]==] },
	{ [==[		LeaveRefused = self._lobbyLeave.Stage ~= "Sending" and self._lobbyLeave.Stage ~= "Left",
	})
end
]==], [==[		LeaveRefused = self._lobbyLeave.Stage ~= "Sending" and self._lobbyLeave.Stage ~= "Left",
		-- (2026-11-14, round 6 item 0) the card holds the respawn while a leave is queued or out (its LeaveQueue): the timer's
		-- cover waits, so the press is not lost under it
		HoldTimer = splatted ~= nil and type((splatted :: any).HoldsRespawn) == "function" and (splatted :: any):HoldsRespawn(),
	})
end
]==] },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.RespawnFlow, Base = 2131018033, After = 1207854493, Swaps = {
	{ [==[	LeaveRefused: boolean?, -- (2026-10-21) the leave request was refused or timed out (no request out, no Ok)
}
]==], [==[	LeaveRefused: boolean?, -- (2026-10-21) the leave request was refused or timed out (no request out, no Ok)
	HoldTimer: boolean?, -- (2026-11-14, round 6 item 0) a leave is queued or out on the death screen: the timer's cover waits
}
]==] },
	{ [==[		elseif not facts.Alive
			and self._timerFor ~= facts.RespawnAt
]==], [==[		elseif not facts.Alive
			and facts.HoldTimer ~= true
			and self._timerFor ~= facts.RespawnAt
]==] },
} })
local ready = {}
for _, p in PLAN do
	if p.Inst == nil then
		return "REFUSED (nothing landed): a script is missing"
	end
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local a, b = string.find(text, swap[1], 1, true)
		if a == nil or string.find(text, swap[1], b + 1, true) ~= nil then
			return string.format("REFUSED (nothing landed): %s swap %d not unique", p.Inst:GetFullName(), i)
		end
		text = string.sub(text, 1, a - 1) .. swap[2] .. string.sub(text, b + 1)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local rollback = game.ServerStorage.AuditRollback.Hud
local copies = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copies[r] = c
		end
	end
	if copies[r] ~= nil and copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
if DRY then
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d (%d B) copy %s", r.Inst.Name, r.P.Base, r.P.After, #r.Text, if copies[r] ~= nil then "exists" else "to make"))
	end
	return "DRY ok, would land:\n" .. table.concat(names, "\n")
end
local out = {}
for _, r in ready do
	local copy = copies[r]
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = r.Inst.Name .. "_before"
		copy.Archivable = true
		copy.Source = r.Inst.Source
		copy:SetAttribute("Path", r.Inst:GetFullName())
		copy:SetAttribute("BeforeSum", sum(r.Inst.Source))
		copy.Parent = rollback
	end
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copy:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR6F", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/LeaveTiming > ", "Hud/DeathLeave > ", "Hud/SplattedScreenV2 > ", "Hud/DeathFlow > ", "Audit/Hud/SplattedParts > ", "Audit/Hud/SplatPayout > ", "Hud/InspectPill > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 8 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR6F", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
