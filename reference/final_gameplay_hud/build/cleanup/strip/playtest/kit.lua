-- HUD cleanup: the quick playtest after each strip stage (2026-10-28). Paste each block (marker to marker) into
-- execute_luau on the datamodel its marker names. Built on the polish playtest (build/polish/playtest/snippets.lua): C1,
-- C2 and C4 are those blocks unchanged (pasted from there); the server runner is that file's PT_PolishRunner, served by
-- tools/serve.py (:8897) as strip/playtest/PT_PolishRunner.lua. Client blocks install helpers in _G once (K1) and stay
-- short. Order: lock -> start play -> C1 -> C2 -> K1 -> K2 (wait for the HUD) -> C4 -> S0 -> K3 (bloom) -> S1 + S2 ->
-- K4 (XP lines + coins) -> S5 + K5b (ability cooldown; K5 = the old G-slot variant) -> K6 (Settings preview, capture) -> K7 -> (stage 2 on) S3 + K10
-- (the damage arrow, capture) -> S4 -> K11 -> (stage 3 on) S1 + K12 (the headshot gold flash) -> K13a-c (Ink Form tilt,
-- keys LeftShift + D / A) -> (stage 4 on) K14 / M / K14 / M / K14 (the map rule), S3 + K15 (the HP bar), Two + K16 /
-- One + K16 (the gun cards), S6 + K17 (splatted and back) -> (stage 5 on) K18 / G / K18, M + K18, M (the round map
-- and the key hints) -> (stage 6 on) K19 (the strip feed's rows) -> (stage 7 on) K20 (HudCallouts: call-outs, the feat
-- hand-off, KillBanner / SpecialPrompt hidden) -> (stage 8a on) K21a right after K1 (the KeyBar watcher, before the HUD
-- comes up), K21b after the intro and again after S6 + K17 (no V1 KeyBar landing: the user's "Drop it", 10-29) -> (stage 8b
-- on) K22a (the bind, a touch / pad round trip), Two / Three / One + K22b (the gun cards), S7 + K22e (a 150 hit: the HP bar
-- and the low-health edges), K22f (RELOAD), on a rotation round only S3 + K22c, keyPress L ~4 s after S3, K22d (the
-- in-combat refusal), K22g optional and last (the leave to the lobby; strip/stage8b/k22.lua, NOTES.md) -> K9 + S9 -> stop
-- -> unlock.
-- (2026-10-28) In a background Studio the HUD's Inspect costs ~0.37 s a call: frame-exact checks read the drawn parts.
-- FFA rounds: every combatant has TeamId 0; the runner counts everyone else as an enemy there.

--==[ K1 | Client | install the helpers in _G.STRIP ]==
local P = game:GetService("Players").LocalPlayer
local Http = game:GetService("HttpService")
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local K = {}
K.UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
K.W = CC:WaitForChild("WeaponController", 10):WaitForChild("DevBridge", 10)
K.SS = CC:WaitForChild("SubSpecialController", 10):WaitForChild("DevBridge", 10)
function K.clean(v, d)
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
	for k, x in v do o[if arr then k else tostring(k)] = K.clean(x, d + 1) end
	return o
end
function K.J(v) local ok, s = pcall(Http.JSONEncode, Http, K.clean(v)) return if ok then s else "JSON error " .. tostring(s) end
function K.I() local ok, v = pcall(K.UI.Invoke, K.UI, "Inspect") return if ok then v else nil end
function K.hud() local i = K.I() return i and i.GameplayNew end
function K.x() local i = K.I() return i and i.Gameplay and i.Gameplay.Crosshair end
function K.errors() local i = K.I() local e = i and i.Errors or {} local o = {} for k = math.max(1, #e - 4), #e do table.insert(o, e[k]) end return #e, o end
_G.STRIP = K
return "K1 installed: UI " .. tostring(K.UI ~= nil) .. ", Weapon " .. tostring(K.W ~= nil) .. ", SubSpecial " .. tostring(K.SS ~= nil)

--==[ K2 | Client | wait for the match HUD after the TDM join (<= 24 s) ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local t0 = os.clock()
local i
repeat
	task.wait(0.5)
	i = K.I()
until (P:GetAttribute("Deployed") == true and i and i.Visible and i.HudAllowed) or os.clock() - t0 > 24
local n, e = K.errors()
return K.J({ WaitedS = os.clock() - t0, Deployed = P:GetAttribute("Deployed"), Visible = i and i.Visible, HudAllowed = i and i.HudAllowed,
	Source = i and i.Source, ServerRole = RS:GetAttribute("ServerRole"), MatchPhase = RS:GetAttribute("MatchPhase"), Errors = n, LastErrors = e })

--==[ K3 | Client | the crosshair draws and blooms (Trigger held 1.6 s, then released) ]==
local K = _G.STRIP
local x0 = K.x()
local rest = x0 and x0.New and x0.New.Rest
local peak, shots0 = 0, (K.W:Invoke("State") or {}).Stats
K.W:Invoke("Trigger", true)
local t0 = os.clock()
while os.clock() - t0 < 1.6 do
	task.wait(0.05)
	local x = K.x()
	local k = x and x.New and x.New.K
	if type(k) == "number" and k > peak then peak = k end
end
K.W:Invoke("Trigger", nil)
task.wait(1.6)
local x1 = K.x()
local st = K.W:Invoke("State") or {}
return K.J({ Style = x0 and x0.Style, Weapon = x0 and x0.WeaponId, Visible = x0 and x0.Visible, NewOn = x0 and x0.New and x0.New.On,
	Rest = rest, PeakK = peak, Bloomed = type(rest) == "number" and peak > rest + 0.03, KAfter = x1 and x1.New and x1.New.K,
	Settled = x1 and x1.New and type(rest) == "number" and math.abs((x1.New.K or 0) - rest) < 0.03, Shots = st.Stats and st.Stats.Shots,
	ShotsBefore = shots0 and shots0.Shots, Gauge = x1 and x1.Gauge, Arc = x1 and x1.Arc })

--==[ K4 | Client | after S1 + S2: the XP lines and the coins (samples 22 s) ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local seen, kinds, coins0, coinsMax = {}, {}, nil, nil
local function currency()
	local h = K.hud()
	local fin = h and h.Final
	local c = fin and fin.Children and fin.Children.Coins
	if type(c) ~= "table" then
		return nil, c
	end
	return c.Balance, { Balance = c.Balance, Earned = c.Earned, InFlight = c.InFlight, Style = c.Style }
end
local t0 = os.clock()
while os.clock() - t0 < 22 do
	local h = K.hud()
	local fin = h and h.Final
	local xp = fin and fin.Children and fin.Children.XPFeed
	if type(xp) == "table" and type(xp.Lines) == "table" then
		for _, line in xp.Lines do
			local key = tostring(line.Kind or line.Text) .. "@" .. tostring(line.At)
			if not seen[key] then
				seen[key] = true
				table.insert(kinds, { Kind = line.Kind, Text = line.Text, Amount = line.Amount })
			end
		end
	end
	local c = currency()
	if type(c) == "number" then
		coins0 = coins0 or c
		coinsMax = math.max(coinsMax or c, c)
	end
	task.wait(0.15)
end
local _, coinView = currency()
local n, e = K.errors()
return K.J({ Lines = kinds, LineCount = #kinds, CoinsFirst = coins0, CoinsMax = coinsMax, CoinsView = coinView,
	PT_Result = RS:GetAttribute("PT_Result"), Errors = n, LastErrors = e, Kills = (RS.Combatants:FindFirstChild(tostring(P:GetAttribute("CombatantId"))) or P):GetAttribute("Kills") })

--==[ K5 | Client | the ability row cools down and comes back (a grenade throw, G: 10 s) ]==
local K = _G.STRIP
local function g() local h = K.hud() local a = h and h.Abilities return a and a.G end
local before = K.clean(g())
local okThrow, answer = pcall(K.SS.Invoke, K.SS, "Throw")
local locked, counts, t0 = nil, {}, os.clock()
while os.clock() - t0 < 12.5 do
	task.wait(0.25)
	local a = g()
	if type(a) == "table" then
		if a.Locked and locked == nil then locked = os.clock() - t0 end
		if a.Count ~= nil and counts[#counts] ~= a.Count then table.insert(counts, a.Count) end
		if locked ~= nil and not a.Locked then break end
	end
end
return K.J({ Before = before, Throw = { Ok = okThrow, Answer = answer }, LockedAfterS = locked, Counts = counts,
	BackAfterS = os.clock() - t0, After = g() })

--==[ K5b | Client | (after S5) the Special (X) used with a full charge: the ability row locks, counts down and comes back ]==
-- (stage 1 on: the G slot holds the Ink RPG, which the server never throttles, so K5 shows no cooldown there)
local K = _G.STRIP
local function x() local h = K.hud() local a = h and h.Abilities return a and a.X end
local before = K.clean(x())
local okUse, answer = pcall(K.SS.Invoke, K.SS, "UseSpecial")
local locked, counts, t0 = nil, {}, os.clock()
while os.clock() - t0 < 14 do
	task.wait(0.25)
	local a = x()
	if type(a) == "table" then
		if a.Locked and locked == nil then locked = os.clock() - t0 end
		if a.Count ~= nil and counts[#counts] ~= a.Count then table.insert(counts, a.Count) end
		if locked ~= nil and not a.Locked then break end
	end
end
return K.J({ Before = before, Use = { Ok = okUse, Answer = answer }, LockedAfterS = locked, Counts = counts,
	BackAfterS = os.clock() - t0, After = x() })

--==[ K6 | Client | open Settings on the CROSSHAIR tab: the preview's rig (capture after this block) ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local Menu = P.PlayerGui:WaitForChild("InkMenu", 5):WaitForChild("DevBridge", 5)
local opened = Menu:Invoke("Open", "Settings")
task.wait(1.2)
local s = P.PlayerGui:FindFirstChild("SettingsScreen")
local tabs = {}
local crossTab
if s then
	for _, d in s:GetDescendants() do
		if d:IsA("GuiButton") and (string.find(d.Name, "Tab") or string.find(d.Name, "Crosshair")) then
			table.insert(tabs, d:GetFullName())
			if string.find(string.lower(d.Name), "crosshair") then crossTab = d end
		end
	end
end
local pressed = if crossTab then Menu:Invoke("Press", crossTab.Name) else "no CROSSHAIR tab button found"
task.wait(1.2)
local host = s and s:FindFirstChild("CrosshairHost", true)
local rig = host and host:FindFirstChild("CrosshairRig", true)
local parts = {}
if host then
	for _, d in host:GetDescendants() do
		if d:IsA("GuiObject") and d.Visible and (string.sub(d.Name, 1, 3) == "New" or d.Name == "ArcTrack") then table.insert(parts, d.Name) end
	end
end
table.sort(parts)
return K.J({ Opened = opened and opened.Screen or opened, Tabs = tabs, Pressed = pressed, Host = host and host:GetFullName(),
	Rig = rig and rig:GetFullName(), NewParts = parts, Style = host and host:FindFirstChild("Crosshair", true) and host:FindFirstChild("Crosshair", true):GetAttribute("CrosshairStyle") })

--==[ K7 | Client | close Settings ]==
local P = game:GetService("Players").LocalPlayer
local Menu = P.PlayerGui:WaitForChild("InkMenu", 5):WaitForChild("DevBridge", 5)
local r = Menu:Invoke("Close")
return "closed: " .. tostring(r and r.Screen)

--==[ K8 | Client | the old V1 KeyBar landing on Final? (GameplayScreen's "Trythis"-only checks): UIScales on Screen.KeyBar ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local bar = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("KeyBar")
local scales = {}
if bar then
	for _, c in bar:GetChildren() do
		if c:IsA("UIScale") then table.insert(scales, { Name = c.Name, Scale = c.Scale }) end
	end
end
local i = K.I()
local aim = i and i.Gameplay and i.Gameplay.Aim
return K.J({ Design = gui and gui:GetAttribute("Design"), KeyBarScales = scales, AimParts = aim and aim.Parts, Motion = i and i.Motion })

--==[ K10 | Client | (stage 2) right after S3: wait for the damage arrow (<= 8 s), then its copies on screen (capture next) ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local t0 = os.clock()
local arcs
repeat
	task.wait(0.05)
	local i = K.I()
	arcs = i and i.Arcs
until (arcs and (arcs.Count or 0) > 0) or os.clock() - t0 > 8
local firstAt = os.clock() - t0
task.wait(0.3)
local i = K.I()
arcs = i and i.Arcs
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local layer = gui and gui:FindFirstChild("DamageArcs", true)
local copies = {}
if layer then
	for _, c in layer:GetChildren() do
		if c:IsA("ImageLabel") and c.Visible then
			table.insert(copies, { Name = c.Name, Rotation = c.Rotation, Transparency = c.ImageTransparency, Scale = { c.Position.X.Scale, c.Position.Y.Scale },
				Px = c.AbsoluteSize, Image = c.Image })
		end
	end
end
local n, e = K.errors()
return K.J({ FirstSeenS = firstAt, Arcs = arcs, Layer = layer and layer:GetFullName(), Children = layer and #layer:GetChildren(), VisibleCopies = copies,
	Errors = n, LastErrors = e })

--==[ K11 | Client | (stage 2) the arrows fade out after the linger (<= 10 s) ]==
local K = _G.STRIP
local t0 = os.clock()
local arcs
repeat
	task.wait(0.1)
	local i = K.I()
	arcs = i and i.Arcs
until (arcs and (arcs.Count or 0) == 0) or os.clock() - t0 > 10
local n, e = K.errors()
return K.J({ GoneAfterS = os.clock() - t0, Count = arcs and arcs.Count, Errors = n, LastErrors = e })

--==[ K12 | Client | (stage 3) right after S1: the headshot's gold flash on NewCrossHair (+ the dot x1.7), frame by frame ]==
-- (S1 on its own: S2's Streak publishes its PT_Plan at once and overwrites Hits', 2026-10-28 20:35Z)
local K = _G.STRIP
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local function now() return workspace:GetServerTimeNow() end
local plan
local t0 = os.clock()
repeat
	task.wait(0.05)
	local ok, p = pcall(Http.JSONDecode, Http, RS:GetAttribute("PT_Plan") or "")
	if ok and type(p) == "table" and p.Scenario == "Hits" and type(p.T) == "table" then plan = p end
until plan ~= nil or os.clock() - t0 > 5
if plan == nil then return "no Hits plan (run S1 first)" end
local head = plan.T.Head
while now() < head - 0.05 do Run.RenderStepped:Wait() end
local peakDot, tints, colors = 0, {}, {}
local s0 = os.clock()
while os.clock() - s0 < 1 do
	local x = K.x()
	local n = x and x.New
	if type(n) == "table" and type(n.Dot) == "number" and n.Dot > peakDot then peakDot = n.Dot end
	if type(x) == "table" then
		local tint = x.Tint
		local key = if type(tint) == "table" then tostring(tint.Kind) .. "@" .. string.format("%.2f", tint.Amount or 0) else tostring(tint)
		if tints[#tints] == nil or tints[#tints].Key ~= key then table.insert(tints, { Key = key, At = math.round((now() - head) * 1000) / 1000 }) end
		local c = x.Color
		local hex = if typeof(c) == "Color3" then c:ToHex() else tostring(c)
		if colors[#colors] ~= hex then table.insert(colors, hex) end
	end
	Run.RenderStepped:Wait()
end
local n, e = K.errors()
return K.J({ Late = now() - head > 1, PeakDot = peakDot, DotPopped = peakDot >= 1.45, Tints = tints, Colors = colors, Errors = n, LastErrors = e })

--==[ K13a | Client | (stage 3, after keyDown LeftShift + D) Ink Form: the 20 degree tilt toward the swim, the ink arc turned with it (freeze, capture) ]==
local K = _G.STRIP
local t0, how, x = os.clock(), "no 20 degree tilt in 8 s (LeftShift / D not landed?)", nil
while os.clock() - t0 < 8 do
	x = K.x()
	if type(x) == "table" and x.Squid == true and type(x.Tilt) == "number" and math.abs(x.Tilt) >= 19 then how = "tilted" break end
	task.wait(0.03)
end
K.UI:Invoke("Freeze", true)
x = K.x()
local P = game:GetService("Players").LocalPlayer
if type(x) == "table" and type(x.Tilt) == "number" and x.Tilt ~= 0 then P.PlayerGui:SetAttribute("PT_TiltSign", math.sign(x.Tilt)) end
return K.J({ How = how, Squid = x and x.Squid, Tilt = x and x.Tilt, ArcTilt = x and x.Arc and x.Arc.Tilt, ArcFraction = x and x.Arc and x.Arc.Fraction,
	NewAlpha = x and x.New and x.New.Alpha, NewOn = x and x.New and x.New.On, Frozen = true })

--==[ K13b | Client | (stage 3, after the capture; then keyUp D + keyDown A) unfreeze, wait for the tilt to snap across ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
K.UI:Invoke("Freeze", false)
local side = P.PlayerGui:GetAttribute("PT_TiltSign") or 1
local t0, how, x = os.clock(), "no snap across in 6 s", nil
while os.clock() - t0 < 6 do
	x = K.x()
	if type(x) == "table" and x.Squid == true and type(x.Tilt) == "number" and x.Tilt * side <= -19 then how = "tilted across" break end
	task.wait(0.03)
end
return K.J({ How = how, Tilt = x and x.Tilt, ArcTilt = x and x.Arc and x.Arc.Tilt, NewAlpha = x and x.New and x.New.Alpha })

--==[ K13c | Client | (stage 3, after keyUp A + LeftShift) back upright: no squid, no tilt, full alpha ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local t0, x = os.clock(), nil
while os.clock() - t0 < 4 do
	x = K.x()
	if type(x) == "table" and x.Squid ~= true and type(x.Tilt) == "number" and math.abs(x.Tilt) < 1 then break end
	task.wait(0.05)
end
P.PlayerGui:SetAttribute("PT_TiltSign", nil)
local n, e = K.errors()
return K.J({ Upright = type(x) == "table" and x.Squid ~= true and math.abs(x.Tilt or 99) < 1, Squid = x and x.Squid, Tilt = x and x.Tilt,
	ArcTilt = x and x.Arc and x.Arc.Tilt, NewAlpha = x and x.New and x.New.Alpha, Errors = n, LastErrors = e })

--==[ K14 | Client | (stage 4) the map rule: run before M, after a keyPress M (map open), after another (closed) ]==
-- GameplayHUDNew.Step hides Player / GunSlots / Abilities / Version / KillFeed while the stage map is open; CoinFeed is
-- Final.Coins' and stays hidden throughout (stage 4 took it out of the map rule)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
task.wait(1)
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local S = gui and gui:FindFirstChild("Screen")
local vis = {}
for _, name in { "Player", "GunSlots", "Abilities", "Version", "KillFeed", "CoinFeed" } do
	local g = S and S:FindFirstChild(name)
	vis[name] = if g == nil then "absent" elseif g:IsA("GuiObject") then g.Visible else g.ClassName
end
local maps = {}
for _, g in P.PlayerGui:GetChildren() do
	if g:IsA("ScreenGui") and (string.find(g.Name, "StageMap") or string.find(g.Name, "Teleport")) then
		local top = g:FindFirstChildWhichIsA("GuiObject")
		maps[g.Name] = g.Enabled and top ~= nil and top.Visible
	end
end
local h = K.hud()
local n, e = K.errors()
return K.J({ Parts = vis, Maps = maps, Design = h and h.Design, SlotStyle = h and h.SlotStyle, SlotCount = h and h.SlotCount,
	Version = h and h.Version, Errors = n, LastErrors = e })

--==[ K15 | Client | (stage 4) right after S3: the HP bar drains with the two hits (GameplayHUDNew Inspect().Hp, 6 s) ]==
local K = _G.STRIP
local t0 = os.clock()
local h0 = K.hud()
local first = K.clean(h0 and h0.Hp)
local minF, minW, samples = 2, 2, 0
while os.clock() - t0 < 6 do
	local h = K.hud()
	local hp = h and h.Hp
	if type(hp) == "table" then
		samples += 1
		if type(hp.Fraction) == "number" and hp.Fraction < minF then minF = hp.Fraction end
		if type(hp.Width) == "number" and hp.Width < minW then minW = hp.Width end
	end
	task.wait(0.1)
end
local h1 = K.hud()
local n, e = K.errors()
return K.J({ First = first, MinFraction = minF, MinWidth = minW, Last = h1 and h1.Hp, Samples = samples, Errors = n, LastErrors = e })

--==[ K16 | Client | (stage 4) the gun cards: run after keyPress Two, then after keyPress One ]==
local K = _G.STRIP
task.wait(0.8)
local h = K.hud()
local x = K.x()
return K.J({ SlotStyle = h and h.SlotStyle, SlotCount = h and h.SlotCount, Slots = h and h.Slots, Weapon = x and x.WeaponId })

--==[ K17 | Client | (stage 4) right after S6: splatted, then back (Reset): the HUD's parts and the HP bar again (<= 25 s) ]==
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local function rec() return RS.Combatants:FindFirstChild(tostring(P:GetAttribute("CombatantId"))) end
local t0, diedAt, backAt = os.clock(), nil, nil
local i
while os.clock() - t0 < 25 do
	local r = rec()
	local alive = r ~= nil and r:GetAttribute("Alive") == true
	if diedAt == nil and not alive then diedAt = os.clock() - t0 end
	i = K.I()
	if diedAt ~= nil and alive and i and i.Visible and i.HudAllowed then backAt = os.clock() - t0 break end
	task.wait(0.25)
end
task.wait(1)
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local S = gui and gui:FindFirstChild("Screen")
local vis = {}
for _, name in { "Player", "GunSlots", "Abilities", "Version", "KillFeed", "CoinFeed" } do
	local g = S and S:FindFirstChild(name)
	vis[name] = if g == nil then "absent" elseif g:IsA("GuiObject") then g.Visible else g.ClassName
end
local h = K.hud()
local n, e = K.errors()
return K.J({ DiedAfterS = diedAt, BackAfterS = backAt, Parts = vis, Hp = h and h.Hp, SlotCount = h and h.SlotCount, Errors = n, LastErrors = e })

--==[ S6 | Server | (stage 4) Respawn: the player is splatted at +2 s (K17 right after) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run6", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Respawn", 2) script:Destroy()'
s.Parent = SSS
return "S6 scheduled (Respawn)"

--==[ K18 | Client | (stage 5) Trythis after its strip: the round map + the 4 key hints (run, keyPress G, run again; M / M) ]==
-- Trythis keeps only the round map and the key hints (what Final always used): HintCount 4, MapRound true, no player
-- cards or Leading! badges (CardCount / BadgeCount 0), no Top frame on the Final template
-- (2026-10-29 run) G is the G slot's item: with the InkSniper / InkPistol / InkRPG loadout it switches to the RPG
-- (ActiveSlot 3; the RPG has no cooldown, so Grenade stays Cooling false). keyPress One switches back.
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
task.wait(0.6)
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local S = gui and gui:FindFirstChild("Screen")
local bar = S and S:FindFirstChild("KeyBar")
local btns = {}
if bar then
	for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
		local b = bar:FindFirstChild(name)
		btns[name] = if b == nil then "absent" elseif b:IsA("GuiObject") then b.Visible else b.ClassName
	end
end
local map = S and S:FindFirstChild("Minimap")
local h = K.hud()
local t = h and h.Trythis
local n, e = K.errors()
return K.J({ Design = h and h.Design, KeyCount = h and h.KeyCount, Trythis = t and { Map = t.Map, Keys = t.Keys,
	Grenade = t.Grenade, HintCount = t.HintCount, MapRound = t.MapRound, CardCount = t.CardCount, BadgeCount = t.BadgeCount },
	KeyBar = bar and bar.Visible, Buttons = btns, Minimap = map and map.Visible, Top = S and S:FindFirstChild("Top") ~= nil,
	Errors = n, LastErrors = e })

--==[ K19 | Client | (stage 6) the strip kill feed: its rows bottom left (bots splat each other too; samples <= 15 s) ]==
-- every strip feed is the bottom-left one now (FeedAnchor is no longer read): Anchor "BottomLeft", FredokaOne, no Inset
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local t0, best, most = os.clock(), nil, 0
while os.clock() - t0 < 15 do
	local i = K.I()
	local sf = i and i.Gameplay and i.Gameplay.StripFeed
	if type(sf) == "table" and type(sf.Rows) == "table" and #sf.Rows > most then
		most, best = #sf.Rows, sf
		if most >= 2 then break end
	end
	task.wait(0.4)
end
local rows = {}
for _, r in (best and best.Rows or {}) do
	table.insert(rows, { Drawn = r.Drawn, Kind = r.Kind, Look = r.Look, Visible = r.Visible, Leaving = r.Leaving, Slot = r.Slot,
		Left = r.Left, Top = r.Top, ScreenLeft = r.ScreenLeft, ScreenBottom = r.ScreenBottom, Arrow = r.Arrow })
end
local feed = P.PlayerGui.GameplayHUDScreen.Screen:FindFirstChild("KillFeed")
local n, e = K.errors()
return K.J({ After = os.clock() - t0, Anchor = best and best.Anchor, Font = best and best.Font, Inset = best and best.Inset,
	InsetTarget = best and best.InsetTarget, Frame = best and best.Frame, Scale = best and best.Scale, Rows = rows,
	FeedVisible = feed and feed.Visible, FeedAbs = feed and { feed.AbsolutePosition.X, feed.AbsolutePosition.Y,
	feed.AbsoluteSize.X, feed.AbsoluteSize.Y }, Viewport = workspace.CurrentCamera.ViewportSize, Errors = n, LastErrors = e })

--==[ K19b | Client | (stage 6) right after S1: wait (<= 15 s) for a kill row that isn't leaving, then the rows ]==
-- K19 returns on its first sample with 2+ rows, which can be event rows at the end of their exit (Leaving, x 41 - 22.2)
local K = _G.STRIP
local RS = game:GetService("ReplicatedStorage")
local t0, best, hit = os.clock(), nil, nil
while os.clock() - t0 < 15 do
	local i = K.I()
	local sf = i and i.Gameplay and i.Gameplay.StripFeed
	if type(sf) == "table" and type(sf.Rows) == "table" then
		for _, r in sf.Rows do
			if r.Kind ~= "Event" and not r.Leaving then hit = r break end
		end
		if hit then best = sf break end
	end
	task.wait(0.25)
end
local rows = {}
for _, r in (best and best.Rows or {}) do
	table.insert(rows, { Drawn = r.Drawn, Kind = r.Kind, Look = r.Look, Visible = r.Visible, Leaving = r.Leaving, Slot = r.Slot,
		Left = r.Left, Top = r.Top, ScreenLeft = r.ScreenLeft, ScreenBottom = r.ScreenBottom, Arrow = r.Arrow })
end
local n, e = K.errors()
return K.J({ After = os.clock() - t0, Found = hit ~= nil, Anchor = best and best.Anchor, Font = best and best.Font, Inset = best and best.Inset,
	InsetTarget = best and best.InsetTarget, Frame = best and best.Frame, Rows = rows, PT_Result = RS:GetAttribute("PT_Result"), Errors = n, LastErrors = e })

--==[ K20 | Client | (stage 7) HudCallouts on FinalV2: GO!, the 30 s call-out, a feat handed to the stack, hidden parts (~9 s) ]==
-- written by the stage 7 helper (strip/stage7/NOTES.md "The quick TDM playtest"): KillBanner / SpecialPrompt never shown,
-- SpotBanner false, AnnounceStack true, the call-outs in the Callout's Rest, the feat on Final.Announce's stack
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local screen = P.PlayerGui:FindFirstChild("GameplayHUDScreen") and P.PlayerGui.GameplayHUDScreen:FindFirstChild("Screen")
local function shown(name) local p = screen and screen:FindFirstChild(name) return p ~= nil and p.Visible end
local function words()
	local c = screen and screen:FindFirstChild("Callout")
	local r = c and c:FindFirstChild("Rest")
	r = r and (r:FindFirstChild("Text") or r)
	return r and r:IsA("TextLabel") and r.Text or nil
end
local out = {}
local function snap(tag)
	local i = K.I() or {}
	local pol = i.Polish or {}
	local ann = i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children and i.GameplayNew.Final.Children.Announce
	table.insert(out, { Tag = tag, Callout = pol.Callout, Look = pol.CalloutLook, Final = pol.Final, Words = words(),
		CalloutShown = shown("Callout"), KillBanner = shown("KillBanner"), SpecialPrompt = shown("SpecialPrompt"),
		SpotCallout = screen and screen:GetAttribute("SpotCallout"), SpotBanner = screen and screen:GetAttribute("SpotBanner"),
		Stack = screen and screen:GetAttribute("AnnounceStack"),
		Line = type(ann) == "table" and type(ann.Line) == "table" and ann.Line.Text or (type(ann) == "table" and ann.Line) or nil })
end
snap("rest")
pcall(K.UI.Invoke, K.UI, "Callout", { Kind = "Go" }) -- ShowCallout -> HasPrompt -> Notify -> the call-out
task.wait(0.4) snap("GO!")
task.wait(3.4) snap("GO! gone")
pcall(K.UI.Invoke, K.UI, "Polish", { TimeCallout = 30 }) -- (PreviewPolish resets the call-outs first)
task.wait(0.4) snap("30 s")
task.wait(3.4)
pcall(K.UI.Invoke, K.UI, "Polish", { Banner = "Revenge", Kind = "Revenge" }) -- a feat: handed to the announcement stack
task.wait(0.8) snap("feat")
local n, e = K.errors()
return K.J({ Snaps = out, Errors = n, LastErrors = e })

--==[ K21a | Client | (stage 8a) start the KeyBar watcher (run right after K1, before the HUD comes up; it records the match start and every respawn) ]==
-- the user dropped the V1 KeyBar landing ("Drop it", 2026-10-29): no "HudMotion" pose UIScale on Screen.KeyBar any more
-- (it was x0.001 until 0.86 s into the intro, then x0.15 -> x1.04 -> x1 with a turn; 0.22 s into each reland). Trythis'
-- own hint motion stays: each hint rises 24 px and fades in from 1.0 s after the intro cue (Lobby first), none at a respawn.
-- The watcher reads the drawn parts every frame (the HUD's Inspect only twice a second: it is slow in a background Studio).
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
if K.K21 and K.K21.Conn then K.K21.Conn:Disconnect() end
local W = { Frames = 0, Shown = 0, Started = os.clock(), Scales = {}, RotMin = math.huge, RotMax = -math.huge, Hints = {}, Cues = {}, LastInspect = -1 }
local NAMES = { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" }
W.Conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local screen = gui and gui:FindFirstChild("Screen")
	local bar = screen and screen:FindFirstChild("KeyBar")
	if bar == nil or not bar:IsA("GuiObject") then return end
	W.Frames += 1
	local t = os.clock() - W.Started
	local up = gui.Enabled and bar.Visible
	if up then W.Shown += 1 end
	for _, c in bar:GetChildren() do
		if c:IsA("UIScale") then
			local s = W.Scales[c.Name] or { Min = math.huge, Max = -math.huge, FirstS = t }
			s.Min, s.Max = math.min(s.Min, c.Scale), math.max(s.Max, c.Scale)
			W.Scales[c.Name] = s
		end
	end
	W.RotMin, W.RotMax = math.min(W.RotMin, bar.Rotation), math.max(W.RotMax, bar.Rotation)
	for _, name in NAMES do
		local b = bar:FindFirstChild(name)
		if b and b:IsA("GuiObject") then
			local h = W.Hints[name] or { MinY = math.huge, MaxY = -math.huge }
			local y = b.Position.Y.Scale
			h.MinY, h.MaxY, h.Y, h.Visible = math.min(h.MinY, y), math.max(h.MaxY, y), y, b.Visible
			if up and b.Visible and h.FirstShownS == nil then h.FirstShownS = t end
			W.Hints[name] = h
		end
	end
	if t - W.LastInspect >= 0.5 then
		W.LastInspect = t
		task.spawn(function()
			local i = K.I()
			local m = i and i.Motion
			if m and m.Cue and (#W.Cues == 0 or W.Cues[#W.Cues].CueAt ~= m.CueAt) then
				table.insert(W.Cues, { Cue = m.Cue, CueAt = m.CueAt, SeenS = os.clock() - W.Started })
			end
		end)
	end
end)
K.K21 = W
return "K21a watching Screen.KeyBar"

--==[ K21b | Client | (stage 8a) the KeyBar watcher's report (after the intro; again after S6 + K17). STOP = true on the last run ]==
local STOP = false
local K = _G.STRIP
local W = assert(K.K21, "run K21a first")
local P = game:GetService("Players").LocalPlayer
local bar = P.PlayerGui.GameplayHUDScreen.Screen:FindFirstChild("KeyBar")
local now = {}
for _, c in (bar and bar:GetChildren() or {}) do
	if c:IsA("UIScale") then table.insert(now, { Name = c.Name, Scale = c.Scale }) end
end
local hints = {}
for name, h in W.Hints do
	hints[name] = { Visible = h.Visible, FirstShownS = h.FirstShownS, RiseY = h.MaxY - h.Y, Y = h.Y }
end
local hud = K.hud()
local tr = hud and hud.Trythis
local n, e = K.errors()
if STOP and W.Conn then W.Conn:Disconnect() W.Conn = nil end
return K.J({ Frames = W.Frames, ShownFrames = W.Shown, Cues = W.Cues, SeenScales = W.Scales, ScalesNow = now,
	Rotation = { W.RotMin, W.RotMax }, BarVisible = bar and bar.Visible, Hints = hints, HintCount = tr and tr.HintCount,
	Keys = tr and tr.Keys, Errors = n, LastErrors = e })

--==[ K22a | Client | (stage 8b) the bind after the bottom-row strip: no V1 parts or fields, Actions hidden, the Reload key cap per device, a touch / pad round trip (~3 s) ]==
-- GameplayScreen keeps the live parts (the rig, the strip feed, the map card's key, the low-health edges) and drops the
-- V1 bottom row: its Inspect has no Hp / Items / Panel / Hints / Lobby / InspectBumps, RedesignAim no NameStamp / Keys /
-- Pills; Screen has no Loadout / HealthBar / Controls / WeaponPanel / Killstreak; Actions stays hidden behind the KeyBar;
-- the Reload key cap gets the device's key ("" on touch); on touch the KeyBar and the map key cap hide and the kill feed,
-- the special prompt and the map card take their TouchPosition (DevBridge "Device": the HUD's override only)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local S = gui and gui:FindFirstChild("Screen")
local function find(path)
	local node = S
	for name in string.gmatch(path, "[^%.]+") do node = node and node:FindFirstChild(name) end
	return node
end
local function vis(path)
	local node = find(path)
	return if node == nil then "absent" elseif node:IsA("GuiObject") then node.Visible else node.ClassName
end
local function snap(tag)
	local key = find("Actions.ReloadKey.Keycap.Key")
	local function pos(name) local node = find(name) return node and tostring(node.Position) end
	return { Tag = tag, KeyBar = vis("KeyBar"), Actions = vis("Actions"), ReloadKey = key and key.Text, MapKeyCap = vis("Minimap.Keycap"),
		KillFeed = pos("KillFeed"), SpecialPrompt = pos("SpecialPrompt"), Minimap = pos("Minimap") }
end
local i = K.I()
local g = i and i.Gameplay
local left = {}
for _, f in { "Hp", "HpFill", "HpGhost", "HpFlash", "Items", "ActiveSlot", "SpecialReady", "Killstreak", "KillstreakText",
	"Hints", "Panel", "LoadoutShown", "InspectBumps", "Lobby" } do
	if g ~= nil and g[f] ~= nil then table.insert(left, f) end
end
local aim = g and g.RedesignAim
local parts = {}
for _, name in { "Loadout", "HealthBar", "Controls", "WeaponPanel", "Killstreak", "Actions", "Actions.ScoreboardKey",
	"Actions.QuickMeleeKey", "Actions.ReloadKey" } do
	parts[name] = vis(name)
end
local snaps = { snap("keyboard") }
pcall(K.UI.Invoke, K.UI, "Device", "Touch")
task.wait(0.8) table.insert(snaps, snap("touch"))
pcall(K.UI.Invoke, K.UI, "Device", "Gamepad")
task.wait(0.8) table.insert(snaps, snap("gamepad"))
pcall(K.UI.Invoke, K.UI, "Device", nil)
task.wait(0.8) table.insert(snaps, snap("back"))
local n, e = K.errors()
return K.J({ Bound = g ~= nil, Rig = g ~= nil and g.Crosshair ~= nil, Strip = g ~= nil and g.StripFeed ~= nil, MapKey = g and g.MapKey,
	Inspecting = g and g.Inspecting, V1FieldsLeft = left, Aim = aim and { NameStamp = aim.NameStamp, Keys = aim.Keys, Pills = aim.Pills,
	Edge = aim.LowHealthEdge }, Parts = parts, Snaps = snaps, Errors = n, LastErrors = e })

--==[ K22b | Client | (stage 8b) the gun cards and 1 / 2 / 3: run after keyPress Two, then Three, then One ]==
-- the cards' clicks and the slot keys never went through GameplayScreen (a card calls MatchHud's Slot action ->
-- :_switchSlot -> WeaponController:SwitchSlot; a key InputController.SlotPressed -> WeaponController): the held card and
-- the rig's gun follow each key; GameplayScreen has no Items / ActiveSlot any more (and needs none)
local K = _G.STRIP
task.wait(0.8)
local h = K.hud()
local i = K.I()
local g = i and i.Gameplay
local x = g and g.Crosshair
local n, e = K.errors()
return K.J({ SlotStyle = h and h.SlotStyle, SlotCount = h and h.SlotCount, Slots = h and h.Slots, Weapon = x and x.WeaponId,
	GameplayItems = g and g.Items, Errors = n, LastErrors = e })

--==[ K22c | Client | (stage 8b, a rotation round only) right after S3: watch the Lobby key's answer (then keyPress L ~4 s after S3: inside the 5 s combat lock) ]==
-- the L key, the Lobby hint's click and the in-combat lock never went through GameplayScreen (its "Lobby [L]" row and
-- :SetLobby are gone): L -> MatchHud:PressLobby -> RequestLeaveMatch; MatchService answers "InCombat" within 5 s of a hit
-- -> the model reads "In combat" (Refused, 2 s) -> GameplayHUDNew's L hint shakes and its cap flashes red. The watcher
-- reads the drawn hint every frame and the model twice a second
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local role, lock = RS:GetAttribute("ServerRole"), RS:GetAttribute("QuitCombatLock")
if type(lock) ~= "number" or lock <= 0 then
	return "K22c NOT armed: ServerRole " .. tostring(role) .. ", QuitCombatLock " .. tostring(lock) .. " (no combat lock here: an L press "
		.. "leaves the match at once; run K22g as the last step instead)"
end
if K.K22 and K.K22.Conn then K.K22.Conn:Disconnect() end
local i0 = K.I()
local W = { Started = os.clock(), Frames = 0, FlashMin = 1, FirstFlashS = nil, XMin = math.huge, XMax = -math.huge,
	Sent0 = i0 and i0.Lobby and i0.Lobby.Sent, Models = {}, LastInspect = -1 }
W.Conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local bar = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("KeyBar")
	local btn = bar and bar:FindFirstChild("LobbyBtn")
	if btn == nil or not btn:IsA("GuiObject") then return end
	W.Frames += 1
	local t = os.clock() - W.Started
	local x = btn.Position.X.Scale
	W.XMin, W.XMax = math.min(W.XMin, x), math.max(W.XMax, x)
	local cap = btn:FindFirstChild("Keycap")
	local flash = cap and cap:FindFirstChild("Flash")
	if flash and flash:IsA("GuiObject") and flash.BackgroundTransparency < W.FlashMin then
		W.FlashMin = flash.BackgroundTransparency
		if W.FirstFlashS == nil and W.FlashMin < 0.9 then W.FirstFlashS = t end
	end
	if t - W.LastInspect >= 0.5 then
		W.LastInspect = t
		task.spawn(function()
			local i = K.I()
			local m = i and i.Lobby
			local last = W.Models[#W.Models]
			if m and (last == nil or last.Stage ~= m.Stage or last.Reason ~= m.Reason) then
				table.insert(W.Models, { Stage = m.Stage, Reason = m.Reason, Sent = m.Sent, AtS = os.clock() - W.Started })
			end
		end)
	end
end)
K.K22 = W
return "K22c watching the Lobby hint (ServerRole " .. tostring(role) .. ", QuitCombatLock " .. tostring(lock) .. "): keyPress L ~4 s after S3"

--==[ K22d | Client | (stage 8b) the Lobby key's report (~2 s after keyPress L; STOP = true ends the watcher) ]==
local STOP = true
local K = _G.STRIP
local W = assert(K.K22, "run K22c first")
local P = game:GetService("Players").LocalPlayer
local i = K.I()
local n, e = K.errors()
if STOP and W.Conn then W.Conn:Disconnect() W.Conn = nil end
return K.J({ Frames = W.Frames, Models = W.Models, Sent0 = W.Sent0, Lobby = i and i.Lobby, FlashMin = W.FlashMin,
	FirstFlashS = W.FirstFlashS, ShakeX = { W.XMin, W.XMax }, Deployed = P:GetAttribute("Deployed"), HudAllowed = i and i.HudAllowed,
	Errors = n, LastErrors = e })

--==[ S7 | Server | (stage 8b) Hurt hard: the nearest enemy bot hits the player 150 at +2 s (needs more than 160 HP; K22e right after) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run7", false
s.Source = [[
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local R = require(script.Parent.PT_PolishRunner)
local BaseFields = require(RS.Shared.Maps.BaseFields)
local _, my = R.me()
local rec = if type(my) == "number" then RS.Combatants:FindFirstChild(tostring(my)) else nil
local out = { Scenario = "HurtHard", Me = my, HpBefore = rec and rec:GetAttribute("HP") }
local e = R.pick(true)
if e == nil then
	out.Error = "no enemy bot to hit the player"
elseif type(out.HpBefore) ~= "number" or out.HpBefore <= 160 then
	out.Error = "the player has " .. tostring(out.HpBefore) .. " HP: wait for full health (a 150 hit would splat)"
else
	task.wait(2)
	local live = BaseFields.Active()
	BaseFields.SetOverride({ Panels = live.Panels, Zones = {} })
	local ok, err = pcall(function()
		out.Hit = R.hit(my, e, 150, "Body")
	end)
	BaseFields.SetOverride(nil)
	out.ZonesBack = #BaseFields.Active().Zones
	if not ok then out.Error = tostring(err) end
end
out.Done = workspace:GetServerTimeNow()
RS:SetAttribute("PT_Result", Http:JSONEncode(out))
script:Destroy()
]]
s.Parent = SSS
return "S7 scheduled (HurtHard: 150 at +2 s)"

--==[ K22e | Client | (stage 8b) right after S7: the HP bar and the low-health edges, frame by frame (8 s) ]==
-- Final's HP bar drains to 25 % (GameplayHUDNew Inspect().Hp); GameplayScreen still draws Overlays.LowHealthEdge at 30 %
-- or less (its 4 bands, deeper as health drops) and hides it again once health is back above 30 % (the HealthBar's own
-- motion, number and shine went: only the edges were live)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local W = { Frames = 0, EdgeFrames = 0, BandMin = 1, FirstEdgeS = nil, LastEdgeS = nil, HpMin = math.huge }
local t0 = os.clock()
local conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local ov = gui and gui:FindFirstChild("Overlays")
	local edge = ov and ov:FindFirstChild("LowHealthEdge")
	if edge == nil or not edge:IsA("GuiObject") then return end
	W.Frames += 1
	local t = os.clock() - t0
	if edge.Visible then
		W.EdgeFrames += 1
		W.FirstEdgeS = W.FirstEdgeS or t
		W.LastEdgeS = t
		for _, b in edge:GetChildren() do
			if b:IsA("GuiObject") then W.BandMin = math.min(W.BandMin, b.BackgroundTransparency) end
		end
	end
	local r = RS.Combatants:FindFirstChild(tostring(P:GetAttribute("CombatantId")))
	local hp = r and r:GetAttribute("HP")
	if type(hp) == "number" then W.HpMin = math.min(W.HpMin, hp) end
end)
local bar = {}
while os.clock() - t0 < 8 do
	local h = K.hud()
	if h and type(h.Hp) == "table" then
		table.insert(bar, { AtS = math.round((os.clock() - t0) * 10) / 10, Fraction = h.Hp.Fraction, Width = h.Hp.Width })
	end
	task.wait(0.5)
end
conn:Disconnect()
local i = K.I()
local aim = i and i.Gameplay and i.Gameplay.RedesignAim
local n, e = K.errors()
return K.J({ Frames = W.Frames, EdgeFrames = W.EdgeFrames, FirstEdgeS = W.FirstEdgeS, LastEdgeS = W.LastEdgeS, BandMin = W.BandMin,
	HpMin = W.HpMin, HpBar = bar, EdgeNow = aim and aim.LowHealthEdge, PT_Result = RS:GetAttribute("PT_Result"), Errors = n,
	LastErrors = e })

--==[ K22f | Client | (stage 8b) the RELOAD warning: fire the gun in hand (press / release) until its magazine is empty (<= 12 s) ]==
-- InkWarning's copies of Crosshair.Points.Label and Actions.ReloadKey.Keycap (made at bind, untouched by 8b): "RELOAD"
-- with the device's key cap shows between the last round and the auto reload (0.2 s later), "NO INK" uses the same
-- label copy. Best effort (the RELOAD window is short): the copies and what they showed are reported either way
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local W = { Seen = {}, KeyText = nil }
local t0 = os.clock()
local conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local c = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("Crosshair")
	local label = c and c:FindFirstChild("InkWarning")
	local key = c and c:FindFirstChild("InkWarningKey")
	if label and label:IsA("GuiObject") and label.Visible then
		local text = label:FindFirstChild("Text")
		local word = if text and text:IsA("TextLabel") then text.Text else "?"
		if W.Seen[word] == nil then W.Seen[word] = math.round((os.clock() - t0) * 100) / 100 end
	end
	if key and key:IsA("GuiObject") and key.Visible then
		local k = key:FindFirstChild("Key")
		W.KeyText = if k and k:IsA("TextLabel") then k.Text else "?"
	end
end)
local presses = 0
while os.clock() - t0 < 12 and W.Seen["RELOAD"] == nil and W.Seen["NO INK"] == nil do
	pcall(K.W.Invoke, K.W, "Trigger", true)
	task.wait(0.25)
	pcall(K.W.Invoke, K.W, "Trigger", nil)
	task.wait(0.2)
	presses += 1
end
task.wait(0.6)
conn:Disconnect()
pcall(K.W.Invoke, K.W, "Trigger", nil)
local i = K.I()
local c = P.PlayerGui.GameplayHUDScreen.Screen:FindFirstChild("Crosshair")
local n, e = K.errors()
return K.J({ Presses = presses, Seen = W.Seen, KeyCapText = W.KeyText, Warning = i and i.InkWarning,
	Copies = { Label = c ~= nil and c:FindFirstChild("InkWarning") ~= nil, Key = c ~= nil and c:FindFirstChild("InkWarningKey") ~= nil },
	Errors = n, LastErrors = e })

--==[ K22g | Client | (stage 8b, optional, LAST: it takes the player out of the round) keyPress L > 5 s after any hit, then run: the leave ]==
-- out of combat one press leaves at once: the model goes Sending -> Left ("Leaving...", the L hint's label pops) and the
-- rotation takes the player to the lobby (Deployed false; on a lobby server the leave's splat wipe covers the way out)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local t0 = os.clock()
local models, leftAt = {}, nil
while os.clock() - t0 < 12 do
	local i = K.I()
	local m = i and i.Lobby
	local last = models[#models]
	if m and (last == nil or last.Stage ~= m.Stage) then
		table.insert(models, { Stage = m.Stage, Reason = m.Reason, Sent = m.Sent, AtS = os.clock() - t0 })
	end
	if leftAt == nil and P:GetAttribute("Deployed") == false then leftAt = os.clock() - t0 end
	if leftAt ~= nil and os.clock() - t0 - leftAt > 1 then break end
	task.wait(0.4)
end
local n, e = K.errors()
return K.J({ Models = models, LeftAfterS = leftAt, Deployed = P:GetAttribute("Deployed"), Errors = n, LastErrors = e })

--==[ K9 | Client | cleanup before the stop ]==
local K = _G.STRIP
if K then
	pcall(K.W.Invoke, K.W, "Trigger", nil)
	pcall(K.UI.Invoke, K.UI, "Freeze", false)
	if K.K21 and K.K21.Conn then K.K21.Conn:Disconnect() end -- (stage 8a) the KeyBar watcher
	if K.K22 and K.K22.Conn then K.K22.Conn:Disconnect() end -- (stage 8b) the Lobby hint watcher
end
local g = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("PT_Timer")
if g then g:Destroy() end
_G.STRIP = nil
return "client clean"

--==[ S0 | Server | install the runner (served from strip/playtest/PT_PolishRunner.lua) + Status ]==
local SSS, RS, Http = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("HttpService")
local old = SSS:FindFirstChild("PT_PolishRunner")
if old ~= nil then old:Destroy() end
local m = Instance.new("ModuleScript")
m.Name = "PT_PolishRunner"
m.Archivable = false
m.Source = Http:GetAsync("http://127.0.0.1:8897/strip/playtest/PT_PolishRunner.lua", true)
m.Parent = SSS
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Status") script:Destroy()'
s.Parent = SSS
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 6 do task.wait(0.1) end
return tostring(RS:GetAttribute("PT_Result") or "no Status after 6 s")

--==[ S1 | Server | Hits: body 30 at +2.5 s, head 40 at +6.5 s, a head-hit splat at +10.5 s ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Hits", 2.5) script:Destroy()'
s.Parent = SSS
return "S1 scheduled (Hits)"

--==[ S2 | Server | Streak: head-hit splats 1.2 s apart until the streak is 3 ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run2", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Streak", 13) script:Destroy()'
s.Parent = SSS
return "S2 scheduled (Streak, starts 13 s from now)"

--==[ S3 | Server | (stage 2) Hurt: the nearest enemy bot hits the player 15 at +2 s and 15 at +3.5 s (K10 right after) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run3", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Hurt", 2) script:Destroy()'
s.Parent = SSS
return "S3 scheduled (Hurt)"

--==[ S4 | Server | (stage 2) the Hurt result (after K10) ]==
local RS = game:GetService("ReplicatedStorage")
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 6 do task.wait(0.1) end
return tostring(RS:GetAttribute("PT_Result") or "no Hurt result")

--==[ S5 | Server | a full Special charge for the player (before K5b) ]==
local SSS = game:GetService("ServerScriptService")
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run5", false
s.Source = [[
local Players = game:GetService("Players")
local SpecialService = require(game:GetService("ServerScriptService").Server.Services.SpecialService)
for _, p in Players:GetPlayers() do
	local id = p:GetAttribute("CombatantId")
	if type(id) == "number" then
		SpecialService:SetCharge(id, 1)
		workspace:SetAttribute("PT_Special", string.format("%d ready %s charge %.2f", id, tostring(SpecialService:IsReady(id)), SpecialService:GetCharge(id)))
	end
end
script:Destroy()
]]
workspace:SetAttribute("PT_Special", nil)
s.Parent = SSS
local t0 = os.clock()
while workspace:GetAttribute("PT_Special") == nil and os.clock() - t0 < 3 do task.wait(0.1) end
local r = workspace:GetAttribute("PT_Special")
workspace:SetAttribute("PT_Special", nil)
return tostring(r or "no answer")

--==[ S9 | Server | cleanup before the stop ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
for _, name in { "PT_PolishRunner", "PT_Run", "PT_Run2", "PT_Run3", "PT_Run5", "PT_Run6", "PT_Run7" } do
	local x = SSS:FindFirstChild(name)
	if x then x:Destroy() end
end
for _, a in { "PT_Plan", "PT_Result" } do RS:SetAttribute(a, nil) end
return "server clean"
