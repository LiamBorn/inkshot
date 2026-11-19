-- 2026-10-28 live hit-marker / kill-streak check, round 2 (PASSED 12:33-12:35Z), as run through MCP execute_luau.
-- One block per MCP call, in order; edit the enemy ids in step 6 from step 4's output. Not a runnable script.
-- Round 1's count-up (second 45 Body) and headshot (min(30, HP - 12) Head) steps are the same shape as step 6/8.

-- ===== 1. [Client] CLIENT: install _G.PT helpers + Deploy + press the TDM card =====
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
local tBoot = os.clock()
while P.PlayerGui:GetAttribute("LoadingDoneAt") == nil and os.clock() - tBoot < 22 do task.wait(0.25) end
local function now() return workspace:GetServerTimeNow() end
local function clean(v, d)
	d = d or 0
	local t = typeof(v)
	if t == "number" then return if v ~= v or math.abs(v) == math.huge then tostring(v) else math.round(v * 1000) / 1000 end
	if v == nil or t == "string" or t == "boolean" then return v end
	if t == "Vector2" then return { math.round(v.X * 10) / 10, math.round(v.Y * 10) / 10 } end
	if t == "Color3" then return "#" .. v:ToHex() end
	if t ~= "table" then return tostring(v) end
	if d > 5 then return "..." end
	local arr = true
	for k in v do
		if type(k) ~= "number" then arr = false break end
	end
	local o = {}
	for k, x in v do o[if arr then k else tostring(k)] = clean(x, d + 1) end
	return o
end
local function J(v) local ok, s = pcall(Http.JSONEncode, Http, clean(v)) return if ok then s else "JSON error " .. tostring(s) end
local function I() local ok, v = pcall(UI.Invoke, UI, "Inspect") return if ok then v else nil end
local function stamp(text)
	local g = P.PlayerGui:FindFirstChild("PT_Timer")
	if g == nil then
		g = Instance.new("ScreenGui")
		g.Name, g.Archivable, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "PT_Timer", false, false, true, 9999
		local l = Instance.new("TextLabel")
		l.Name, l.AnchorPoint, l.Position, l.Size = "L", Vector2.new(0, 1), UDim2.new(0, 6, 1, -4), UDim2.fromOffset(660, 20)
		l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.3, Color3.fromRGB(255, 255, 120)
		l.Font, l.TextSize, l.TextXAlignment = Enum.Font.Code, 15, Enum.TextXAlignment.Left
		l.Parent = g
		g.Parent = P.PlayerGui
	end
	g.L.Text = string.format("%s  @%.2f", text, now() % 1000)
end
local function lineOf(i, kind)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) == "table" and type(f.Lines) == "table" then
		for _, l in f.Lines do
			if l.Kind == kind and type(l.At) == "number" then return l end
		end
	end
	return nil
end
local function freezeAtLine(kind, age, limit)
	local t0 = os.clock()
	while os.clock() - t0 < limit do
		local i = I()
		local l, hud = lineOf(i, kind), i and i.Motion and i.Motion.Now
		if l ~= nil and type(hud) == "number" then
			local left = l.At + age - hud
			if left < 0.35 then
				local w0 = os.clock()
				while os.clock() - w0 < left do Run.RenderStepped:Wait() end
				UI:Invoke("Freeze", true)
				return I(), math.max(0, -left)
			end
		end
		task.wait(0.03)
	end
	return nil, nil
end
-- freeze once CombatText shows `pred` after server time `from` (+ `extra` s)
local function freezeCT(from, pred, extra, limit)
	while now() < from do Run.RenderStepped:Wait() end
	local t0, how = os.clock(), "timeout"
	while os.clock() - t0 < (limit or 1.5) do
		local i = I()
		local ct = i and i.CombatText
		if type(ct) == "table" and pred(ct) then how = "seen" break end
		Run.RenderStepped:Wait()
	end
	local w0 = os.clock()
	while os.clock() - w0 < (extra or 0) do Run.RenderStepped:Wait() end
	UI:Invoke("Freeze", true)
	return I(), how
end
-- enemy bots on screen, nearest the screen centre first (their Combatants record id + screen point)
local function onScreenEnemies()
	local cam = workspace.CurrentCamera
	local myId = P:GetAttribute("CombatantId")
	local recs = RS:FindFirstChild("Combatants")
	local myRec = recs and recs:FindFirstChild(tostring(myId))
	local myTeam = myRec and myRec:GetAttribute("TeamId")
	local out = {}
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") then
			local id = m:GetAttribute("CombatantId")
			local head = m:FindFirstChild("Head")
			if type(id) == "number" and id ~= myId and head ~= nil and head:IsA("BasePart") then
				local rec = recs and recs:FindFirstChild(tostring(id))
				if rec ~= nil and rec:GetAttribute("TeamId") ~= myTeam and rec:GetAttribute("Alive") == true then
					local p, on = cam:WorldToViewportPoint(head.Position)
					if on and p.Z > 0 then
						local vp = cam.ViewportSize
						table.insert(out, { Id = id, X = p.X, Y = p.Y, Dist = p.Z, Off = (Vector2.new(p.X, p.Y) - vp / 2).Magnitude,
							Hp = rec:GetAttribute("HP"), SP = rec:GetAttribute("SpawnProtected") })
					end
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.Off < b.Off end)
	return out
end
_G.PT = { RS = RS, Run = Run, Http = Http, P = P, CC = CC, UI = UI, now = now, clean = clean, J = J, I = I, stamp = stamp,
	lineOf = lineOf, freezeAtLine = freezeAtLine, freezeCT = freezeCT, onScreenEnemies = onScreenEnemies }
local Lobby = CC:WaitForChild("LobbyController", 10):WaitForChild("DevBridge", 10)
local Modes = CC:WaitForChild("GamemodesController", 10):WaitForChild("DevBridge", 10)
task.spawn(function() Lobby:Invoke("Action", "Deploy") end)
local t0, st = os.clock(), nil
repeat
	task.wait(0.2)
	st = Modes:Invoke("State")
until (st.Shown and st.Bound) or os.clock() - t0 > 6
local answer = nil
if st.Shown and st.Bound then
	task.spawn(function() answer = Modes:Invoke("Press", "TeamDeathmatchCard") end)
else
	task.spawn(function() answer = Modes:Invoke("Queue", "QuickTeamDeathmatch") end)
end
task.wait(0.6)
return J({ BootS = os.clock() - tBoot, PT = _G.PT ~= nil, GamemodesShown = st.Shown,
	Answer = if type(answer) == "table" then { Ok = answer.Ok, Reason = answer.Reason } else "pending", ServerRole = RS:GetAttribute("ServerRole") })

-- ===== 2. [Client] CLIENT: wait for Playing (Look / Spike / KillStreak read back) =====
local PT = _G.PT
local RS, P, I, J = PT.RS, PT.P, PT.I, PT.J
local t0, i = os.clock(), nil
while os.clock() - t0 < 26 do
	i = I()
	if P:GetAttribute("Deployed") == true and i and i.HudAllowed and i.Phase == "Playing" then break end
	task.wait(0.25)
end
local ct = i and i.CombatText
local fin = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
return J({ WaitedS = os.clock() - t0, HudAllowed = i and i.HudAllowed, Phase = i and i.Phase, ServerRole = RS:GetAttribute("ServerRole"),
	CombatTextLook = ct and ct.Look, Spike = ct and ct.Spike, KillStreak = fin and fin.XPFeed and fin.XPFeed.KillStreak })

-- ===== 3. [Server] SERVER: load PT_PolishRunner from tools/snippets.lua (port 8894) + Status =====
local SSS, RS, Http = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("HttpService")
local ok, all = pcall(Http.GetAsync, Http, "http://127.0.0.1:8894/tools/snippets.lua?t=" .. os.clock(), true)
if not ok then return "GET failed: " .. tostring(all) end
local open = "m.Source = [==[\n"
local a = string.find(all, open, 1, true)
local b = a and string.find(all, "]==]", a, true)
if not (a and b) then return "runner source not found" end
local src = string.sub(all, a + #open, b - 1)
local old = SSS:FindFirstChild("PT_PolishRunner")
if old ~= nil then old:Destroy() end
local m = Instance.new("ModuleScript")
m.Name = "PT_PolishRunner"
m.Archivable = false
m.Source = src
m.Parent = SSS
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Status") script:Destroy()'
s.Parent = SSS
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 6 do task.wait(0.1) end
return "runner " .. #src .. " | " .. tostring(RS:GetAttribute("PT_Result"))

-- ===== 4. [Client] CLIENT: enemies on screen (ids for the first hit) =====
local PT = _G.PT
local t0, list = os.clock(), {}
repeat
	list = PT.onScreenEnemies()
	if #list == 0 then task.wait(0.5) end
until #list > 0 or os.clock() - t0 > 20
return PT.J({ WaitedS = os.clock() - t0, Me = PT.P:GetAttribute("CombatantId"), OnScreen = list })

-- ===== 5. [Client] CLIENT: freeze the HUD before the first hit =====
_G.PT.UI:Invoke("Freeze", true)
_G.PT.stamp("waiting for an enemy to leave its base (HUD frozen until the hit lands)")
return "frozen"

-- ===== 6. [Server] SERVER: first on-screen enemy out of its base -> anchor -> 45 Body (retry while Blocked) =====
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
RS:SetAttribute("PT_Result", nil)
RS:SetAttribute("PT_Victim", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = [==[
local R = require(script.Parent.PT_PolishRunner)
local Http = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CharacterService = require(game:GetService("ServerScriptService").Server.Services.CharacterService)
local _, my = R.me()
local wanted = { 28, 24, 26, 22 }
local e, w0 = nil, os.clock()
while e == nil and os.clock() - w0 < 25 do
	for _, id in wanted do
		if R.why(id) == nil then e = id break end
	end
	if e == nil then task.wait(0.1) end
end
local out = { Step = 1, Victim = e, WaitedS = os.clock() - w0, Tries = 0 }
if e == nil then
	local why = {}
	for _, id in wanted do why[tostring(id)] = R.why(id) end
	out.Error, out.Why = "no on-screen enemy left its base in 25 s", why
else
	local ok, part = pcall(CharacterService.GetRootPart, CharacterService, e)
	if ok and part ~= nil then part.Anchored = true out.Anchored = true end
	RS:SetAttribute("PT_Victim", e)
	local t1 = os.clock()
	repeat
		out.Tries += 1
		out.Hit = R.hit(e, my, 45, "Body")
		if out.Hit.Blocked then task.wait(0.3) end
	until not out.Hit.Blocked or os.clock() - t1 > 4
end
RS:SetAttribute("PT_Result", Http:JSONEncode(out))
script:Destroy()
]==]
s.Parent = SSS
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 32 do task.wait(0.05) end
return tostring(RS:GetAttribute("PT_Result"))

-- ===== 7. [Client] CLIENT: unfreeze -> freeze on the body shards =====
local PT = _G.PT
local UI, J, stamp, freezeCT = PT.UI, PT.J, PT.stamp, PT.freezeCT
UI:Invoke("Freeze", false)
local i, how = freezeCT(0, function(ct) return ct.ShardLast == "Body" and (ct.Shards or 0) >= 3 and #ct.Numbers >= 1 end, 0.05, 2.5)
local ct = i.CombatText
stamp("body hit 45 FROZEN (" .. how .. "); the splat comes next")
return J({ How = how, Numbers = ct.Numbers, Scales = ct.NumberScales, Shards = ct.Shards, Last = ct.ShardLast })

-- ===== 8. [Server] SERVER: the splat: ceil(HP) + 15 Head (the HP attribute trails regen), retry while Blocked =====
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = [==[
local R = require(script.Parent.PT_PolishRunner)
local Http = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local _, my = R.me()
local e = RS:GetAttribute("PT_Victim")
local out = { Step = 4, Victim = e, Tries = 0 }
local w0 = os.clock()
while type(e) == "number" and os.clock() - w0 < 4 do
	out.Why = R.why(e)
	if out.Why == nil then
		local rec = RS.Combatants:FindFirstChild(tostring(e))
		local hp = (rec and rec:GetAttribute("HP")) or 200
		out.HpBefore, out.Tries = hp, out.Tries + 1
		out.Hit = R.hit(e, my, math.ceil(hp) + 15, "Head") -- the splat (+15: the HP attribute lags the regen)
		if not out.Hit.Blocked then break end
	end
	task.wait(0.3)
end
RS:SetAttribute("PT_Result", Http:JSONEncode(out))
script:Destroy()
]==]
s.Parent = SSS
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 8 do task.wait(0.05) end
return tostring(RS:GetAttribute("PT_Result"))

-- ===== 9. [Client] CLIENT: unfreeze -> freeze on the Kill shards (capture ink_live_04_splat) =====
local PT = _G.PT
local UI, J, stamp, freezeCT = PT.UI, PT.J, PT.stamp, PT.freezeCT
UI:Invoke("Freeze", false)
local i, how = freezeCT(0, function(ct) return ct.ShardLast == "Kill" end, 0.06, 2.5)
local ct = i.CombatText
stamp("INK-4 the splat: 5 long ink shards, the number punched FROZEN (" .. how .. ")")
return J({ How = how, Numbers = ct.Numbers, Scales = ct.NumberScales, Shards = ct.Shards, Last = ct.ShardLast })

-- ===== 10. [Client] CLIENT: unfreeze -> freeze the XP Feed Splat line at age 0.12 (capture ink_live_05_kill_streak) =====
local PT = _G.PT
local UI, J, stamp, freezeAtLine, lineOf = PT.UI, PT.J, PT.stamp, PT.freezeAtLine, PT.lineOf
UI:Invoke("Freeze", false)
local i, late = freezeAtLine("Splat", 0.12, 4)
if i == nil then UI:Invoke("Freeze", true) return "no Splat line in 4 s" end
local l = lineOf(i, "Splat")
stamp(string.format("INK-5 the XP Feed kill line's goo streak (age 0.12) FROZEN (late %.2f)", late))
return J({ Late = late, Words = l.Words, Streak = l.Streak, StreakCore = l.StreakCore, Wide = l.StreakWide, High = l.StreakHigh, Ink = l.Ink, Numbers = i.CombatText.Numbers, Scales = i.CombatText.NumberScales })

-- ===== 11. [Client] CLIENT: unfreeze -> freeze once the number is <= 60 % (capture ink_live_06_linger) =====
local PT = _G.PT
local UI, J, stamp, freezeCT, lineOf = PT.UI, PT.J, PT.stamp, PT.freezeCT, PT.lineOf
UI:Invoke("Freeze", false)
local i, how = freezeCT(0, function(ct) return #ct.NumberScales >= 1 and ct.NumberScales[1] <= 0.65 end, 0.15, 2)
local ct = i.CombatText
local l = lineOf(i, "Splat")
stamp("INK-6 after the splat: the number shrunk to 60 %, lingering; the streak drying FROZEN (" .. how .. ")")
return J({ How = how, Numbers = ct.Numbers, Scales = ct.NumberScales, Streak = l and l.Streak, High = l and l.StreakHigh })

-- ===== 12. [Client] CLIENT: clean up =====
local PT = _G.PT
pcall(function() PT.UI:Invoke("Freeze", false) end)
local g = PT.P.PlayerGui:FindFirstChild("PT_Timer")
if g then g:Destroy() end
_G.PT = nil
return "client clean"

-- ===== 13. [Server] SERVER: clean up =====
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
local removed = 0
for _, child in SSS:GetChildren() do
	if child.Name == "PT_PolishRunner" or child.Name == "PT_Run" then
		child:Destroy()
		removed += 1
	end
end
for _, a in { "PT_Plan", "PT_Result", "PT_Victim" } do RS:SetAttribute(a, nil) end
return "removed " .. removed .. " (runner / PT_Run); PT attributes cleared"
