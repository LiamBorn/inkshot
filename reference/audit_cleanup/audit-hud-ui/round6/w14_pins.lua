-- audit-hud-ui round 6 item 0 follow-up: Hud/DeathLeave (2 cases) + Hud/SplattedScreenV2 (1 case) pin LeaveQueue OFF (their
-- pre-queue IN COMBAT); every check before any write; rollback copies made for these existing specs. Result HudR6G.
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
table.insert(PLAN, { Inst = game.ServerStorage.Tests.Hud:FindFirstChild("DeathLeave.spec"), Base = 2360517928, After = 4151978499, Swaps = {
	{ [==[		t.it("the server's answer: a refusal shows on the card and holds while splatted (the cover clears back); Ok + out of the round swaps the lobby in under the cover", function()
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				splat(r, "Environment")
				t.expect(r.Hud:RequestLeave()).toBe(true)
				frame(r)
				reply(r, false, "InCombat")
				frame(r)
				frame(r)
				local lobby = r.Hud:Inspect().Lobby
				t.expect(lobby.Stage).toBe("Refused") -- not reset while the death screen shows
				t.expect(lobby.Reason).toBe("InCombat")
				t.expect(lobby.Leaving).toBe(false) -- the leave's cover cleared back to the death screen
				t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Dead")
				t.expect(r.Hud:Inspect().Splatted.Showing).toBe(true)
				t.expect(lobbyOf(r).State).toBe("Refused")
				t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
			-- Ok, then the rotation benches the player (Deployed = false): the lobby swaps in under the leave's cover
			local out = rig() :: Rig
			ok, problem = pcall(function()
				splat(out, "Environment")
				t.expect(out.Hud:RequestLeave()).toBe(true)
				frame(out)
				reply(out, true, nil)
				t.expect(out.Hud:Inspect().Lobby.Stage).toBe("Left")
				t.expect(lobbyOf(out).State).toBe("Leaving")
				out.Player:SetAttribute(Keys.PlayerAttributes.Deployed, false)
				frame(out)
				frame(out)
				t.expect(out.Hud:Inspect().Splatted.Showing).toBe(false)
				if not MatchHud.isMatchServer() then
					t.expect(history(out, "leave:swap")).toBe(true)
				end
			end)
			cleanup(out)
			if not ok then
				error(problem, 0)
			end
]==], [==[		t.it("the server's answer: a refusal shows on the card and holds while splatted (the cover clears back); Ok + out of the round swaps the lobby in under the cover", function()
			-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's
			local QueueCard = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
			local wasQueue = QueueCard.LeaveQueue
			QueueCard.LeaveQueue = false
			local okQueue, problemQueue = pcall(function()
				local r = rig()
				t.expect(r).never.toBeNil()
				if r == nil then
					return
				end
				local ok, problem = pcall(function()
					splat(r, "Environment")
					t.expect(r.Hud:RequestLeave()).toBe(true)
					frame(r)
					reply(r, false, "InCombat")
					frame(r)
					frame(r)
					local lobby = r.Hud:Inspect().Lobby
					t.expect(lobby.Stage).toBe("Refused") -- not reset while the death screen shows
					t.expect(lobby.Reason).toBe("InCombat")
					t.expect(lobby.Leaving).toBe(false) -- the leave's cover cleared back to the death screen
					t.expect(r.Hud:Inspect().Respawn.Phase).toBe("Dead")
					t.expect(r.Hud:Inspect().Splatted.Showing).toBe(true)
					t.expect(lobbyOf(r).State).toBe("Refused")
					t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
				-- Ok, then the rotation benches the player (Deployed = false): the lobby swaps in under the leave's cover
				local out = rig() :: Rig
				ok, problem = pcall(function()
					splat(out, "Environment")
					t.expect(out.Hud:RequestLeave()).toBe(true)
					frame(out)
					reply(out, true, nil)
					t.expect(out.Hud:Inspect().Lobby.Stage).toBe("Left")
					t.expect(lobbyOf(out).State).toBe("Leaving")
					out.Player:SetAttribute(Keys.PlayerAttributes.Deployed, false)
					frame(out)
					frame(out)
					t.expect(out.Hud:Inspect().Splatted.Showing).toBe(false)
					if not MatchHud.isMatchServer() then
						t.expect(history(out, "leave:swap")).toBe(true)
					end
				end)
				cleanup(out)
				if not ok then
					error(problem, 0)
				end
			end)
			QueueCard.LeaveQueue = wasQueue
			if not okQueue then
				error(problemQueue, 0)
			end
]==] },
	{ [==[		t.it("L / pad Y while splatted press the card's LOBBY (PressDeathLobby): locked = IN COMBAT on the card and nothing sent; lit = one request; no death screen = false", function()
			local r = rig()
			t.expect(r).never.toBeNil()
			if r == nil then
				return
			end
			local ok, problem = pcall(function()
				t.expect(r.Hud:PressDeathLobby()).toBe(false) -- not splatted: L presses the HUD's Lobby row as before
				local diedAt = splat(r, "Weapon")
				local lock = expectedLock()
				-- (lead 2026-10-21) under load the splat's frames can outlast the 5 s lock: check the locked press only
				-- while it still runs (1 s margin for the press and its frame)
				local stillLocked = lock ~= nil and Workspace:GetServerTimeNow() < diedAt + lock - 1
				t.expect(r.Hud:PressDeathLobby()).toBe(true)
				t.expect(history(r, "leave:key")).toBe(true)
				frame(r)
				if stillLocked then
					t.expect(r.Hud:Inspect().Lobby.Sent).toBe(0) -- answered by the card: nothing sent
					t.expect(lobbyOf(r).State).toBe("Refused")
					t.expect(lobbyOf(r).Reason).toBe("InCombat")
					t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
				elseif lock == nil then
					t.expect(r.Hud:Inspect().Lobby.Sent).toBe(1)
				else
					-- the lock ran out around the press (load): refused or sent are both right
					local sent = r.Hud:Inspect().Lobby.Sent
					t.expect(sent == 0 or sent == 1).toBe(true)
				end
			end)
			cleanup(r)
			if not ok then
				error(problem, 0)
			end
			local lit = rig() :: Rig
			ok, problem = pcall(function()
				splat(lit, "Environment")
				t.expect(lit.Hud:PressDeathLobby()).toBe(true)
				t.expect(lit.Hud:Inspect().Lobby.Sent).toBe(1)
				t.expect(lit.Hud:Inspect().Lobby.Stage).toBe("Sending")
				frame(lit)
				t.expect(lobbyOf(lit).State).toBe("Leaving")
				t.expect(lit.Hud:PressDeathLobby()).toBe(true) -- still the card's (it ignores it: a leave is out)
				t.expect(lit.Hud:Inspect().Lobby.Sent).toBe(1)
			end)
			cleanup(lit)
			if not ok then
				error(problem, 0)
			end
]==], [==[		t.it("L / pad Y while splatted press the card's LOBBY (PressDeathLobby): locked = IN COMBAT on the card and nothing sent; lit = one request; no death screen = false", function()
			-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's
			local QueueCard = require(MatchHudFolder.Screens.SplattedScreenV2) :: any
			local wasQueue = QueueCard.LeaveQueue
			QueueCard.LeaveQueue = false
			local okQueue, problemQueue = pcall(function()
				local r = rig()
				t.expect(r).never.toBeNil()
				if r == nil then
					return
				end
				local ok, problem = pcall(function()
					t.expect(r.Hud:PressDeathLobby()).toBe(false) -- not splatted: L presses the HUD's Lobby row as before
					local diedAt = splat(r, "Weapon")
					local lock = expectedLock()
					-- (lead 2026-10-21) under load the splat's frames can outlast the 5 s lock: check the locked press only
					-- while it still runs (1 s margin for the press and its frame)
					local stillLocked = lock ~= nil and Workspace:GetServerTimeNow() < diedAt + lock - 1
					t.expect(r.Hud:PressDeathLobby()).toBe(true)
					t.expect(history(r, "leave:key")).toBe(true)
					frame(r)
					if stillLocked then
						t.expect(r.Hud:Inspect().Lobby.Sent).toBe(0) -- answered by the card: nothing sent
						t.expect(lobbyOf(r).State).toBe("Refused")
						t.expect(lobbyOf(r).Reason).toBe("InCombat")
						t.expect(string.upper(tostring(lobbyOf(r).Key))).toBe("IN COMBAT")
					elseif lock == nil then
						t.expect(r.Hud:Inspect().Lobby.Sent).toBe(1)
					else
						-- the lock ran out around the press (load): refused or sent are both right
						local sent = r.Hud:Inspect().Lobby.Sent
						t.expect(sent == 0 or sent == 1).toBe(true)
					end
				end)
				cleanup(r)
				if not ok then
					error(problem, 0)
				end
				local lit = rig() :: Rig
				ok, problem = pcall(function()
					splat(lit, "Environment")
					t.expect(lit.Hud:PressDeathLobby()).toBe(true)
					t.expect(lit.Hud:Inspect().Lobby.Sent).toBe(1)
					t.expect(lit.Hud:Inspect().Lobby.Stage).toBe("Sending")
					frame(lit)
					t.expect(lobbyOf(lit).State).toBe("Leaving")
					t.expect(lit.Hud:PressDeathLobby()).toBe(true) -- still the card's (it ignores it: a leave is out)
					t.expect(lit.Hud:Inspect().Lobby.Sent).toBe(1)
				end)
				cleanup(lit)
				if not ok then
					error(problem, 0)
				end
			end)
			QueueCard.LeaveQueue = wasQueue
			if not okQueue then
				error(problemQueue, 0)
			end
]==] },
} })
table.insert(PLAN, { Inst = game.ServerStorage.Tests.Hud:FindFirstChild("SplattedScreenV2.spec"), Base = 3773995351, After = 3915526575, Swaps = {
	{ [==[		t.it("(2026-10-21) Final: a LOBBY press during the lock is refused: false, a shake, IN COMBAT in red for 2 s, nothing sent", function()
			local screen, host, log = rig()
			screen:Show(info({ LobbyLockUntil = DIED + DELAY }), 0)
			run(screen, 0, 3)
			local c = card(host)
			local button = node(c, "LobbyButton") :: GuiObject
			local key = node(c, "LobbyButton.Key") :: TextLabel
			local home = button.Position
			t.expect(screen:TryLeave(3)).toBe(false)
			t.expect(#log.Leaves).toBe(0)
			local most = 0
			for k = 1, 9 do
				at(screen, 3 + k / 30)
				most = math.max(most, math.abs(offsetX(button, home)))
			end
			t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT")
			t.expect(upper(key.Text)).toBe("IN COMBAT")
			t.expect(key.Visible).toBe(true)
			t.expect(key.TextColor3.R > 0.9 and key.TextColor3.G < 0.5).toBe(true) -- #FF5A5A
			t.expect((key:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled).toBe(true) -- its dark outline
			t.expect(most > 1).toBe(true) -- the shake (±6 px)
			run(screen, 3.3, 3.8)
			t.expect(math.abs(offsetX(button, home)) < 0.25).toBe(true) -- home again after 0.3 s
			t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT") -- for 2 s
			-- pressed again while locked: refused again, still nothing sent
			t.expect(screen:TryLeave(4)).toBe(false)
			t.expect(#log.Leaves).toBe(0)
			-- the line goes back to the key 2 s after the last refusal; the lock ended at 5 s
			run(screen, 4, 6.4)
			t.expect(lobbyOf(screen).State).toBe("Lit")
			t.expect(lobbyOf(screen).Key).toBe("[L]")
			t.expect(key.Text).toBe("[L]")
			t.expect((key:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled).toBe(false)
			t.expect(#log.Leaves).toBe(0)
			cleanup(screen, host)
]==], [==[		t.it("(2026-10-21) Final: a LOBBY press during the lock is refused: false, a shake, IN COMBAT in red for 2 s, nothing sent", function()
			-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's
			local QueueCard = V2 :: any
			local wasQueue = QueueCard.LeaveQueue
			QueueCard.LeaveQueue = false
			local okQueue, problemQueue = pcall(function()
				local screen, host, log = rig()
				screen:Show(info({ LobbyLockUntil = DIED + DELAY }), 0)
				run(screen, 0, 3)
				local c = card(host)
				local button = node(c, "LobbyButton") :: GuiObject
				local key = node(c, "LobbyButton.Key") :: TextLabel
				local home = button.Position
				t.expect(screen:TryLeave(3)).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				local most = 0
				for k = 1, 9 do
					at(screen, 3 + k / 30)
					most = math.max(most, math.abs(offsetX(button, home)))
				end
				t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT")
				t.expect(upper(key.Text)).toBe("IN COMBAT")
				t.expect(key.Visible).toBe(true)
				t.expect(key.TextColor3.R > 0.9 and key.TextColor3.G < 0.5).toBe(true) -- #FF5A5A
				t.expect((key:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled).toBe(true) -- its dark outline
				t.expect(most > 1).toBe(true) -- the shake (±6 px)
				run(screen, 3.3, 3.8)
				t.expect(math.abs(offsetX(button, home)) < 0.25).toBe(true) -- home again after 0.3 s
				t.expect(upper(lobbyOf(screen).Key)).toBe("IN COMBAT") -- for 2 s
				-- pressed again while locked: refused again, still nothing sent
				t.expect(screen:TryLeave(4)).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				-- the line goes back to the key 2 s after the last refusal; the lock ended at 5 s
				run(screen, 4, 6.4)
				t.expect(lobbyOf(screen).State).toBe("Lit")
				t.expect(lobbyOf(screen).Key).toBe("[L]")
				t.expect(key.Text).toBe("[L]")
				t.expect((key:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled).toBe(false)
				t.expect(#log.Leaves).toBe(0)
				cleanup(screen, host)
			end)
			QueueCard.LeaveQueue = wasQueue
			if not okQueue then
				error(problemQueue, 0)
			end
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
DevTools:SetAttribute("HudR6G", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Hud/DeathLeave > ", "Hud/SplattedScreenV2 > ", "Audit/Hud/LeaveTiming > " } do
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
	DevTools:SetAttribute("HudR6G", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
