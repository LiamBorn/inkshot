--!nocheck
--[[
	Polish playtest snippets (2026-10-27): XP Feed + NewCrossHair live check on the FinalV2 template.
	Order, timing and what to read back: STEPS.md next to this file. Contract: ../CONTRACT.md; plan: PLAN.md §16.

	Each block below starts at a marker line `--==[ ID | DATAMODEL | title ]==` and runs to the next marker. Paste a
	whole block into execute_luau (studio_id 0c16ae08-fe98-4bd9-b5d8-4e91cb16b7cf) on the datamodel the marker names.
	Client blocks are inline on purpose: in Play mode the client execute_luau VM can't require modules, loadstring
	is blocked there, and it has no HttpService GET. Every block returns one JSON string (or text) and stays under
	~25 s.

	How the timing works (read before changing anything):
	  * UIController DevBridge "Freeze" PAUSES the match HUD: MatchHud.Step returns early, and its clock (_now) only
	    advances by each frame's dt, so unfreezing resumes the HUD exactly where it stopped (no jump). One splat can
	    therefore be captured at several moments; an event that arrives while the HUD is frozen simply starts when it
	    unfreezes. Every capture block freezes; the next block starts with Freeze false.
	  * Crosshair moments (pinch, gold, diamond, bloom, aim, switch, tilt) freeze on the first frame Inspect shows the
	    state (`freezeWhen`); XP Feed moments freeze at a line's age on the HUD's own clock (`freezeAtLine`:
	    Inspect().Motion.Now vs the line's At, both MatchHud._now).
	  * Server blocks (S*) only schedule: a temporary non-Archivable Script requires the runner (S0) in the game VM, where
	    require returns the LIVE DamageService (execute_luau's own require returns un-booted copies). The runner
	    publishes the plan (server times) in ReplicatedStorage attribute PT_Plan and the outcome in PT_Result.
	  * Scripted hits pass no SourcePosition, so only the victim's own base field can shelter them; the runner skips bots
	    that are dead, SpawnProtected or standing in their base (BaseFields.ZoneTeamAt).
	  * A PlayerGui "PT_Timer" label (bottom left, non-Archivable) names the moment each capture holds.
	Keys read: MatchHud.Inspect() -> Gameplay.Crosshair (CrosshairRig.Inspect) and GameplayNew.Final.Children.XPFeed /
	.Coins; Motion.Now. Crosshair.New = { On, K, Diamond, Ring, RingOpacity, Dot, Alpha, Aim, Rest, Lines {Name, X, Y, K,
	Length, Alpha}, Land (0..1), LandAt, Ticks, Bursts, Drops, ArcOffset } as pushed (CrosshairRig 112704 1398296116,
	build/polish/crosshair/CHANGES.md). XPFeed.Inspect = { Design "XP", Lines newest first {Kind, Amount, Text, Number,
	Counting, Gold, Y, Alpha, Leaving, At, ...}, Count, MaxLines, Phone, DY, Bottom, ... } (xpfeed/CHANGES.md); Coins adds
	Style ("XP") and CoinOrigin. A predicate whose key is missing falls back to a timed freeze ("timed (keys missing)").
]]

--==[ E0 | Edit | pre-flight after the swap (read-only) ]==
local SG = game:GetService("StarterGui")
local UIf = SG:FindFirstChild("UI")
local drafts = UIf and UIf:FindFirstChild("Drafts")
local live = UIf and UIf:FindFirstChild("GameplayHUDScreen")
local S = live and live:FindFirstChild("Screen")
local cross = S and S:FindFirstChild("Crosshair")
local coin = S and S:FindFirstChild("CoinFeed")
local screens = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local rig = screens:FindFirstChild("CrosshairRig")
local final = screens.GameplayHUDNew:FindFirstChild("Final")
local xpm = final and final:FindFirstChild("XPFeed")
local coins = final and final:FindFirstChild("Coins")
local function sum(src: string): number
	local h = 0
	for k = 1, #src do
		h = (h * 31 + string.byte(src, k)) % 4294967296
	end
	return h
end
local function src(m: Instance?): string
	return if m ~= nil then string.format("%d %d", #(m :: any).Source, sum((m :: any).Source)) else "missing"
end
local function has(m: Instance?, text: string): boolean
	return m ~= nil and string.find((m :: any).Source, text, 1, true) ~= nil
end
return table.concat({
	string.format("live UI.GameplayHUDScreen: Version=%s (want FinalV2), Design=%s, Layout=%s", tostring(live and live:GetAttribute("Version")),
		tostring(live and live:GetAttribute("Design")), tostring(live and live:GetAttribute("Layout"))),
	string.format("  Screen.Crosshair CrosshairStyle=%s (want New), GaugeStyle=%s | CoinFeed Style=%s (want XP) | Screen.XPFeed=%s",
		tostring(cross and cross:GetAttribute("CrosshairStyle")), tostring(cross and cross:GetAttribute("GaugeStyle")),
		tostring(coin and coin:GetAttribute("Style")), tostring(S ~= nil and S:FindFirstChild("XPFeed") ~= nil)),
	string.format("  Drafts: GameplayHUDScreen_FinalV1 parked=%s, GameplayHUDScreen_FinalV2 still a draft=%s",
		tostring(drafts ~= nil and drafts:FindFirstChild("GameplayHUDScreen_FinalV1") ~= nil), tostring(drafts ~= nil and drafts:FindFirstChild("GameplayHUDScreen_FinalV2") ~= nil)),
	"CrosshairRig " .. src(rig) .. " | NewCrossHair code=" .. tostring(has(rig, "NewCrossHair")) .. " | module attr NewStyle=" .. tostring(rig and rig:GetAttribute("NewStyle")),
	"Final " .. src(final) .. " | wires XPFeed=" .. tostring(has(final, "XPFeed")),
	"Final.XPFeed " .. src(xpm) .. " | Final.Coins " .. src(coins) .. " | Coins knows Style XP=" .. tostring(has(coins, '"XP"')),
	"leftovers: ServerScriptService.PT_PolishRunner=" .. tostring(game:GetService("ServerScriptService"):FindFirstChild("PT_PolishRunner") ~= nil),
}, "\n")

--==[ C1 | Client | boot: loading done, Studio drawing, mouse state, screen centre ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local t0 = os.clock()
while P.PlayerGui:GetAttribute("LoadingDoneAt") == nil and os.clock() - t0 < 20 do task.wait(0.25) end
local frames = 0
local conn = Run.RenderStepped:Connect(function() frames += 1 end)
task.wait(0.5)
conn:Disconnect()
local UIS = game:GetService("UserInputService")
local vp = workspace.CurrentCamera.ViewportSize
local inset = game:GetService("GuiService"):GetGuiInset()
local function bridge(name) local m = CC:FindFirstChild(name) return m ~= nil and m:FindFirstChild("DevBridge") ~= nil end
stamp("C1 boot")
return J({
	LoadingDoneAt = P.PlayerGui:GetAttribute("LoadingDoneAt"), WaitedS = os.clock() - t0,
	Drawing = vp.X > 1 and frames >= 5, FramesIn0_5s = frames, Viewport = vp,
	MouseLeftDown = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1),
	MouseRightDown = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2),
	CentreForMouseInput = Vector2.new(vp.X / 2 - inset.X, vp.Y / 2 - inset.Y), GuiInset = inset,
	ServerRole = RS:GetAttribute("ServerRole"), MatchPhase = RS:GetAttribute("MatchPhase"), Deployed = P:GetAttribute("Deployed"),
	Bridges = { UI = UI ~= nil, Lobby = bridge("LobbyController"), Gamemodes = bridge("GamemodesController"), Weapon = bridge("WeaponController") },
})

--==[ C2 | Client | join TDM: SPAWN -> Gamemodes -> TeamDeathmatchCard (both in task.spawn: no camera work inside the call) ]==
local RS, Http = game:GetService("ReplicatedStorage"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local function J(v) local ok, s = pcall(Http.JSONEncode, Http, v) return if ok then s else "JSON error " .. tostring(s) end
local Lobby = CC:WaitForChild("LobbyController", 10):WaitForChild("DevBridge", 10)
local Modes = CC:WaitForChild("GamemodesController", 10):WaitForChild("DevBridge", 10)
task.spawn(function() Lobby:Invoke("Action", "Deploy") end) -- the lobby SPAWN: opens the Gamemodes screen (SpawnAction "Matchmaking")
local t0, st = os.clock(), nil
repeat
	task.wait(0.2)
	st = Modes:Invoke("State")
until (st.Shown and st.Bound) or os.clock() - t0 > 8
local how, answer = nil, nil
if st.Shown and st.Bound then
	how = "Press TeamDeathmatchCard"
	task.spawn(function() answer = Modes:Invoke("Press", "TeamDeathmatchCard") end)
else
	how = "Queue QuickTeamDeathmatch (the Gamemodes screen never showed)"
	task.spawn(function() answer = Modes:Invoke("Queue", "QuickTeamDeathmatch") end)
end
task.wait(0.6)
return J({
	How = how, GamemodesShown = st.Shown, Bound = st.Bound, WaitedS = os.clock() - t0,
	Answer = if type(answer) == "table" then { Ok = answer.Ok, Reason = answer.Reason } else "pending",
	Searching = st.Searching, Deployed = P:GetAttribute("Deployed"), ServerRole = RS:GetAttribute("ServerRole"),
})

--==[ C3 | Client | observe the trip + match start; freeze NewCrossHair's first land (H1) mid-way ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
UI:Invoke("Freeze", false)
local t0 = os.clock()
local land, sawVisible, i = nil, false, nil
while os.clock() - t0 < 23 do
	if P:GetAttribute("Deployed") == true then
		i = I()
		local c = i and i.Gameplay and i.Gameplay.Crosshair
		local n = if type(c) == "table" then c.New else nil
		sawVisible = sawVisible or (i ~= nil and i.Visible == true)
		if type(n) == "table" and type(n.Land) == "number" and n.Land >= 0.15 and n.Land <= 0.8 and c.Visible then
			UI:Invoke("Freeze", true)
			land = n.Land
			break
		end
		task.wait(if i ~= nil and i.Visible then 0.03 else 0.15)
	else
		task.wait(0.25)
	end
end
local f = I()
stamp("C3 first land " .. (if land ~= nil then string.format("%.2f FROZEN", land) else "not caught"))
return J({
	Frozen = land ~= nil, LandAtFreeze = land, WaitedS = os.clock() - t0, SawHudVisible = sawVisible,
	Hud = if f ~= nil then { Source = f.Source, Visible = f.Visible, HudAllowed = f.HudAllowed, Deployed = f.Deployed, Phase = f.Phase, Rotation = f.Rotation } else "no Inspect",
	ServerRole = RS:GetAttribute("ServerRole"), MatchPhase = RS:GetAttribute("MatchPhase"), Crosshair = XH(f),
})

--==[ C4 | Client | the HUD and the live template (unfreezes first) ]==
local RS, Http = game:GetService("ReplicatedStorage"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
UI:Invoke("Freeze", false)
local i = UI:Invoke("Inspect")
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local S = gui and gui:FindFirstChild("Screen")
local box = S and S:FindFirstChild("Crosshair")
local feed = S and S:FindFirstChild("CoinFeed")
local W = CC.WeaponController:FindFirstChild("DevBridge")
local ars = W and W:Invoke("Arsenal")
local fin = i and i.GameplayNew and i.GameplayNew.Final
local ch = fin and fin.Children
local kids = {}
for k, v in (if type(ch) == "table" then ch else {}) do
	kids[k] = if type(v) == "table" then (v.Design or "ok") else tostring(v)
end
local x = i and i.Gameplay and i.Gameplay.Crosshair
local xp = ch and ch.XPFeed
local errors = {}
for k = math.max(1, #(i and i.Errors or {}) - 4), #(i and i.Errors or {}) do table.insert(errors, i.Errors[k]) end
return J({
	Source = i and i.Source, Visible = i and i.Visible, HudAllowed = i and i.HudAllowed, Deployed = i and i.Deployed, Phase = i and i.Phase,
	Rotation = i and i.Rotation, Device = i and i.Device, ServerRole = RS:GetAttribute("ServerRole"), MatchPhase = RS:GetAttribute("MatchPhase"),
	Template = if gui ~= nil then { Version = gui:GetAttribute("Version"), Design = gui:GetAttribute("Design"), CrosshairStyle = box and box:GetAttribute("CrosshairStyle"),
		CoinFeedStyle = feed and feed:GetAttribute("Style"), XPFeed = S ~= nil and S:FindFirstChild("XPFeed") ~= nil,
		XPFeedAttrs = if S ~= nil and S:FindFirstChild("XPFeed") then { DesignBottom = S.XPFeed:GetAttribute("DesignBottom"), TouchDY = S.XPFeed:GetAttribute("TouchDY"),
			MaxLines = S.XPFeed:GetAttribute("MaxLines"), TouchMaxLines = S.XPFeed:GetAttribute("TouchMaxLines") } else nil } else "no PlayerGui.GameplayHUDScreen",
	Design = i and i.GameplayNew and i.GameplayNew.Design, FinalChildren = kids,
	XPFeed = if type(xp) == "table" then { Design = xp.Design, Count = xp.Count, MaxLines = xp.MaxLines, Phone = xp.Phone, Visible = xp.Visible, X = xp.X, Bottom = xp.Bottom, Built = xp.Built } else tostring(xp),
	Crosshair = if type(x) == "table" then { Style = x.Style, Weapon = x.WeaponId, Visible = x.Visible, NewOn = x.New and x.New.On, Rest = x.New and x.New.Rest, K = x.New and x.New.K,
		ArcOffset = x.Arc and x.Arc.Offset, Gauge = x.Gauge and x.Gauge.Style } else tostring(x),
	Arsenal = if type(ars) == "table" then { Active = ars.Active, Items = ars.Items } else nil,
	CombatantId = P:GetAttribute("CombatantId"), LastErrors = errors,
})

--==[ S0 | Server | install the runner (non-Archivable ModuleScript) + Status ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
local old = SSS:FindFirstChild("PT_PolishRunner")
if old ~= nil then
	old:Destroy()
end
local m = Instance.new("ModuleScript")
m.Name = "PT_PolishRunner"
m.Archivable = false
m.Source = [==[
-- PT_PolishRunner: playtest-only (2026-10-27 polish, build/polish/playtest). Non-Archivable; S9 removes it. Required by
-- temporary Scripts so it runs in the game VM with the live services.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Services = game:GetService("ServerScriptService").Server.Services
local DamageService = require(Services.DamageService)
local CharacterService = require(Services.CharacterService)
local BaseFields = require(RS.Shared.Maps.BaseFields)
local Combatants = RS:WaitForChild("Combatants")

local R = { Scenarios = {} }

local function now() return workspace:GetServerTimeNow() end
local function untilT(t) while now() < t do task.wait() end end
local function rec(id) return if type(id) == "number" then Combatants:FindFirstChild(tostring(id)) else nil end
local function A(id, key) local r = rec(id) return if r ~= nil then r:GetAttribute(key) else nil end
local function root(id)
	local ok, part = pcall(CharacterService.GetRootPart, CharacterService, id)
	return if ok then part else nil
end

function R.me()
	for _, p in Players:GetPlayers() do
		local id = p:GetAttribute("CombatantId")
		if type(id) == "number" then
			return p, id
		end
	end
	return nil, nil
end

-- why bot `id` can't take a scripted hit now (nil = it can): dead, spawn protection, or its own base field (the
-- victim rule of BaseFields.sheltered; these hits carry no SourcePosition, so the shooter rule never applies)
function R.why(id)
	local r = rec(id)
	if r == nil then return "gone" end
	if r:GetAttribute("Alive") ~= true then return "dead" end
	if r:GetAttribute("SpawnProtected") == true then return "protected" end
	local part = root(id)
	if part == nil then return "no root" end
	local team = r:GetAttribute("TeamId")
	if type(team) == "number" and team > 0 and BaseFields.ZoneTeamAt(part.Position) == team then return "in base" end
	return nil
end

-- the bot nearest the player: an enemy that can be hit now (enemy = true), or a living teammate (false)
function R.pick(enemy, skip)
	local _, my = R.me()
	local myTeam = A(my, "TeamId")
	local myRoot = root(my)
	local best, bestD = nil, math.huge
	for _, r in Combatants:GetChildren() do
		local id = r:GetAttribute("Id") or tonumber(r.Name)
		if type(id) == "number" and id ~= my and r:GetAttribute("Kind") == "Bot" and not (skip ~= nil and skip[id]) then
			local hostile = r:GetAttribute("TeamId") ~= myTeam
			local ok = if enemy then hostile and R.why(id) == nil else (not hostile and r:GetAttribute("Alive") == true)
			if ok then
				local part = root(id)
				local d = if part ~= nil and myRoot ~= nil then (part.Position - myRoot.Position).Magnitude else 1e6
				if d < bestD then
					best, bestD = id, d
				end
			end
		end
	end
	return best
end

-- one real hit through DamageService (Tags { zone }: CombatFeedback.Zone; a "Head" splat = EliminationEvent.Headshot)
function R.hit(victim, attacker, amount, zone)
	local out = { Victim = victim, Attacker = attacker, Amount = amount, Zone = zone, At = now() }
	local ok, res = pcall(function()
		return DamageService:ApplyDamage({
			VictimId = victim,
			AttackerId = attacker,
			Amount = amount,
			SourceKind = "Weapon",
			WeaponId = A(attacker, "WeaponId"),
			Tags = if zone ~= nil then { zone } else nil,
		})
	end)
	if ok and type(res) == "table" then
		out.Applied, out.Blocked, out.Killed, out.Hp = res.Applied, res.Blocked, res.Killed, res.VictimHealth
	else
		out.Error = tostring(res)
	end
	return out
end

local function publish(plan)
	plan.Made = now()
	RS:SetAttribute("PT_Plan", Http:JSONEncode(plan))
end
local function finish(result)
	result.Done = now()
	RS:SetAttribute("PT_Result", Http:JSONEncode(result))
end

local function onEnemy(skip, my, amount, zone, step)
	local e = R.pick(true, skip)
	if e == nil then
		return { Step = step, Error = "no enemy bot outside its base right now" }
	end
	skip[e] = true
	local r = R.hit(e, my, amount, zone)
	r.Step = step
	return r
end

-- H4 / H5 + XP1-XP4 / XP8: a body hit (30), a head hit (40), then a head-hit splat (999), 4 s apart
R.Scenarios.Hits = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 2.5)
	local T = { Body = t0, Head = t0 + 4, Splat = t0 + 8 }
	publish({ Scenario = "Hits", T = T })
	local out = { Scenario = "Hits", Me = my, StreakBefore = A(my, "Streak"), Hits = {} }
	local e = R.pick(true)
	for _, step in { { "Body", 30, "Body" }, { "Head", 40, "Head" }, { "Splat", 999, "Head" } } do
		untilT(T[step[1]])
		if e == nil or R.why(e) ~= nil then
			e = R.pick(true)
		end
		if e == nil then
			table.insert(out.Hits, { Step = step[1], Error = "no enemy bot outside its base right now" })
		else
			local r = R.hit(e, my, step[2], step[3])
			r.Step = step[1]
			table.insert(out.Hits, r)
		end
	end
	task.wait(0.3)
	out.StreakAfter = A(my, "Streak")
	finish(out)
end

-- XP3-XP7: head-hit splats 1.2 s apart until the player's streak is exactly 3 (KillRewards: Dominating at 3 only)
R.Scenarios.Streak = function(lead)
	local _, my = R.me()
	local streak = A(my, "Streak") or 0
	local need = 3 - streak
	local out = { Scenario = "Streak", Me = my, StreakBefore = streak, Hits = {} }
	if need < 1 then
		out.Error = "the streak is already " .. tostring(streak) .. ": Dominating comes only at exactly 3 (S6 Respawn resets it)"
		publish({ Scenario = "Streak", T = {}, Need = 0 })
		finish(out)
		return
	end
	local t0 = now() + (lead or 2.5)
	local T = {}
	for k = 1, need do
		T[k] = t0 + (k - 1) * 1.2
	end
	publish({ Scenario = "Streak", T = T, Need = need })
	local skip = {}
	for k = 1, need do
		untilT(T[k])
		table.insert(out.Hits, onEnemy(skip, my, 999, "Head", k))
	end
	task.wait(0.3)
	out.StreakAfter = A(my, "Streak")
	finish(out)
end

-- XP4 Assist: the player's body hit (40), then a teammate bot's splat on that bot 0.8 s later (AssistWindow 4 s)
R.Scenarios.Assist = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 2.5)
	publish({ Scenario = "Assist", T = { Hit = t0, Kill = t0 + 0.8 } })
	local out = { Scenario = "Assist", Me = my, Hits = {} }
	untilT(t0)
	local e, mate = R.pick(true), R.pick(false)
	if e == nil or mate == nil then
		out.Error = "need an enemy bot outside its base and a living teammate bot (enemy " .. tostring(e) .. ", mate " .. tostring(mate) .. ")"
		finish(out)
		return
	end
	table.insert(out.Hits, R.hit(e, my, 40, "Body"))
	untilT(t0 + 0.8)
	out.VictimBeforeKill = R.why(e) or "hittable"
	table.insert(out.Hits, R.hit(e, mate, 999, "Body"))
	finish(out)
end

-- XP9 / layouts: `n` splats on fresh enemy bots `gap` s apart, the first a head-hit splat when `headFirst`
R.Scenarios.Lines = function(lead, n, gap, headFirst)
	local _, my = R.me()
	local t0 = now() + (lead or 2.5)
	local T = {}
	for k = 1, n or 1 do
		T[k] = t0 + (k - 1) * (gap or 0.6)
	end
	publish({ Scenario = "Lines", T = T })
	local out = { Scenario = "Lines", Me = my, Hits = {} }
	local skip = {}
	for k, t in T do
		untilT(t)
		table.insert(out.Hits, onEnemy(skip, my, 999, if k == 1 and headFirst then "Head" else "Body", k))
	end
	finish(out)
end

-- H1 again after a respawn (optional, last): splat the player with no killer; resets the streak
R.Scenarios.Respawn = function(lead)
	local _, my = R.me()
	local t0 = now() + (lead or 1.5)
	publish({ Scenario = "Respawn", T = { Kill = t0 } })
	untilT(t0)
	local ok, err = pcall(DamageService.Kill, DamageService, my, "System", nil)
	task.wait(0.3)
	finish({ Scenario = "Respawn", Me = my, Ok = ok, Error = if ok then nil else tostring(err), RespawnAt = A(my, "RespawnAt"), RespawnReadyAt = A(my, "RespawnReadyAt") })
end

R.Scenarios.Status = function()
	local _, my = R.me()
	local out = { Scenario = "Status", Me = my, Team = A(my, "TeamId"), Streak = A(my, "Streak"), Phase = RS:GetAttribute("MatchPhase"),
		Role = RS:GetAttribute("ServerRole"), Bots = {} }
	for _, r in Combatants:GetChildren() do
		if r:GetAttribute("Kind") == "Bot" then
			local id = r:GetAttribute("Id") or tonumber(r.Name)
			table.insert(out.Bots, { Id = id, Team = r:GetAttribute("TeamId"), Hp = r:GetAttribute("HP"), Now = R.why(id) or "hittable" })
		end
	end
	finish(out)
end

function R.Run(name, ...)
	local fn = R.Scenarios[name]
	if fn == nil then
		finish({ Scenario = name, Error = "unknown scenario" })
		return
	end
	local ok, err = pcall(fn, ...)
	if not ok then
		finish({ Scenario = name, Error = tostring(err) })
	end
end

return R
]==]
m.Parent = SSS
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Status") script:Destroy()'
s.Parent = SSS
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 6 do
	task.wait(0.1)
end
return tostring(RS:GetAttribute("PT_Result") or "no Status after 6 s: the temporary Script did not run (check the Output)")

--==[ S-STATUS | Server | which bots can take a scripted hit right now ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Status") script:Destroy()'
s.Parent = SSS
local t0 = os.clock()
while RS:GetAttribute("PT_Result") == nil and os.clock() - t0 < 6 do
	task.wait(0.1)
end
return tostring(RS:GetAttribute("PT_Result"))

--==[ C5a | Client | bloom 1/4: baseline (then send LMB down) ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
UI:Invoke("Freeze", false)
local W = CC.WeaponController:FindFirstChild("DevBridge")
local st = W:Invoke("State")
local x = UI:Invoke("Inspect").Gameplay.Crosshair
return J({ Shots = st.Stats and st.Stats.Shots, Weapon = st.WeaponId, Zoomed = st.Zoomed, TriggerOpen = st.TriggerOpen,
	Style = x.Style, K = x.New and x.New.K, Rest = x.New and x.New.Rest, Dot = x.New and x.New.Dot, Ring = x.New and x.New.Ring })

--==[ C5b | Client | bloom 2/4: freeze while the lines are kicked out (H2) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
local W = CC.WeaponController:FindFirstChild("DevBridge")
local function shots() local st = W:Invoke("State") return st.Stats and st.Stats.Shots or 0 end
local s0, t0, how = shots(), os.clock(), "no shots in 12 s (LMB not landed? use W:Invoke('Trigger', true))"
while os.clock() - t0 < 12 do
	local fired = shots() - s0
	if fired >= 4 then
		local x = I()
		local n = x and x.Gameplay and x.Gameplay.Crosshair and x.Gameplay.Crosshair.New
		if type(n) == "table" and type(n.K) == "number" and type(n.Rest) == "number" then
			if n.K >= n.Rest + 0.06 then how = "bloom seen" break end
			if fired >= 14 then how = "fired 14, K never Rest + 0.06" break end
		elseif fired >= 6 then
			how = "fired 6 (timed: keys missing)"
			break
		end
	end
	Run.RenderStepped:Wait()
end
UI:Invoke("Freeze", true)
local i = I()
stamp("C5b firing bloom FROZEN (" .. how .. ")")
return J({ How = how, ShotsDuringCall = shots() - s0, Crosshair = XH(i) })

--==[ C5c | Client | bloom 3/4: unfreeze (then send LMB up) ]==
local P = game:GetService("Players").LocalPlayer
local UI = P.PlayerScripts.Client.Controllers.UIController.DevBridge
UI:Invoke("Freeze", false)
return "unfrozen: send mouseButtonUp left now"

--==[ C5d | Client | bloom 4/4: the lines settle back after the release ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P.PlayerScripts.Client.Controllers
local UI = CC.UIController.DevBridge
local W = CC.WeaponController.DevBridge
local function shots() local st = W:Invoke("State") return st.Stats and st.Stats.Shots or 0 end
local last, still, t0 = shots(), os.clock(), os.clock()
while os.clock() - t0 < 10 do
	task.wait(0.1)
	local s = shots()
	if s ~= last then
		last, still = s, os.clock()
	elseif os.clock() - still > 0.8 then
		break
	end
end
local x = UI:Invoke("Inspect").Gameplay.Crosshair
local n = x.New or {}
return Http:JSONEncode({ StoppedFiring = os.clock() - still > 0.8, K = n.K, Rest = n.Rest, Settled = type(n.K) == "number" and type(n.Rest) == "number" and math.abs(n.K - n.Rest) < 0.03,
	TriggerOpen = W:Invoke("State").TriggerOpen })

--==[ S1 | Server | Hits: body 30 at +2.5 s, head 40 at +6.5 s, a head-hit splat at +10.5 s ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Hits", 2.5) script:Destroy()'
s.Parent = SSS
return "S1 scheduled (Hits)"

--==[ C6a | Client | Hits 1/8: H4 pinch on the body hit (white flash) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
local function planFor(name, fresh)
	local t0 = os.clock()
	repeat
		local raw = RS:GetAttribute("PT_Plan")
		if type(raw) == "string" then
			local ok, p = pcall(Http.JSONDecode, Http, raw)
			if ok and type(p) == "table" and p.Scenario == name and type(p.Made) == "number" and now() - p.Made <= fresh then return p end
		end
		task.wait(0.05)
	until os.clock() - t0 > 6
	return nil
end
-- waits for server time `from`, then freezes on the first frame pred(crosshair, new) is true (+ `extra` s); a nil
-- answer (keys missing) freezes `fallback` s in; nothing seen in 0.8 s freezes anyway and says "timeout"
local function freezeWhen(from, pred, fallback, extra)
	while now() < from do Run.RenderStepped:Wait() end
	local t0, how = os.clock(), "timeout 0.8 s"
	while os.clock() - t0 < 0.8 do
		local i = I()
		local c = i and i.Gameplay and i.Gameplay.Crosshair
		local r = nil
		if type(c) == "table" then r = pred(c, if type(c.New) == "table" then c.New else {}) end
		if r == true then how = "seen" break end
		if r == nil and os.clock() - t0 >= fallback then how = "timed (keys missing)" break end
		Run.RenderStepped:Wait()
	end
	if how == "seen" and extra > 0 then
		local w0 = os.clock()
		while os.clock() - w0 < extra do Run.RenderStepped:Wait() end
	end
	UI:Invoke("Freeze", true)
	return I(), how, os.clock() - t0
end
UI:Invoke("Freeze", false)
local p = planFor("Hits", 8)
if p == nil then return "no fresh Hits plan: send S1 right before this block" end
local late = now() > p.T.Body
local i, how, waited = freezeWhen(p.T.Body + 0.01, function(_c, n)
	if type(n.K) ~= "number" or type(n.Rest) ~= "number" then return nil end
	return n.K < n.Rest * 0.93
end, 0.04, 0.025)
stamp(string.format("C6a body hit +%.2fs real: pinch FROZEN (%s)", now() - p.T.Body, how))
return J({ Check = "H4 pinch + white ring flash", Late = late, How = how, WaitedS = waited, Crosshair = XH(i) })

--==[ C6b | Client | Hits 2/8: H4 headshot: gold flash + dot x1.7 ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
local function planFor(name, fresh)
	local t0 = os.clock()
	repeat
		local raw = RS:GetAttribute("PT_Plan")
		if type(raw) == "string" then
			local ok, p = pcall(Http.JSONDecode, Http, raw)
			if ok and type(p) == "table" and p.Scenario == name and type(p.Made) == "number" and now() - p.Made <= fresh then return p end
		end
		task.wait(0.05)
	until os.clock() - t0 > 6
	return nil
end
local function freezeWhen(from, pred, fallback, extra)
	while now() < from do Run.RenderStepped:Wait() end
	local t0, how = os.clock(), "timeout 0.8 s"
	while os.clock() - t0 < 0.8 do
		local i = I()
		local c = i and i.Gameplay and i.Gameplay.Crosshair
		local r = nil
		if type(c) == "table" then r = pred(c, if type(c.New) == "table" then c.New else {}) end
		if r == true then how = "seen" break end
		if r == nil and os.clock() - t0 >= fallback then how = "timed (keys missing)" break end
		Run.RenderStepped:Wait()
	end
	if how == "seen" and extra > 0 then
		local w0 = os.clock()
		while os.clock() - w0 < extra do Run.RenderStepped:Wait() end
	end
	UI:Invoke("Freeze", true)
	return I(), how, os.clock() - t0
end
UI:Invoke("Freeze", false)
local p = planFor("Hits", 30)
if p == nil then return "no Hits plan (S1 missing)" end
local late = now() > p.T.Head
local i, how, waited = freezeWhen(p.T.Head + 0.01, function(_c, n)
	if type(n.Dot) ~= "number" then return nil end
	return n.Dot >= 1.45
end, 0.06, 0.03)
stamp(string.format("C6b head hit +%.2fs real: gold FROZEN (%s)", now() - p.T.Head, how))
return J({ Check = "H4 headshot: gold, dot x1.7, sparkle", Late = late, How = how, WaitedS = waited, Crosshair = XH(i) })

--==[ C6c | Client | Hits 3/8: H5 the splat diamond (red, ring pop, team-ink burst) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
end
local function planFor(name, fresh)
	local t0 = os.clock()
	repeat
		local raw = RS:GetAttribute("PT_Plan")
		if type(raw) == "string" then
			local ok, p = pcall(Http.JSONDecode, Http, raw)
			if ok and type(p) == "table" and p.Scenario == name and type(p.Made) == "number" and now() - p.Made <= fresh then return p end
		end
		task.wait(0.05)
	until os.clock() - t0 > 6
	return nil
end
local function freezeWhen(from, pred, fallback, extra)
	while now() < from do Run.RenderStepped:Wait() end
	local t0, how = os.clock(), "timeout 0.8 s"
	while os.clock() - t0 < 0.8 do
		local i = I()
		local c = i and i.Gameplay and i.Gameplay.Crosshair
		local r = nil
		if type(c) == "table" then r = pred(c, if type(c.New) == "table" then c.New else {}) end
		if r == true then how = "seen" break end
		if r == nil and os.clock() - t0 >= fallback then how = "timed (keys missing)" break end
		Run.RenderStepped:Wait()
	end
	if how == "seen" and extra > 0 then
		local w0 = os.clock()
		while os.clock() - w0 < extra do Run.RenderStepped:Wait() end
	end
	UI:Invoke("Freeze", true)
	return I(), how, os.clock() - t0
end
UI:Invoke("Freeze", false)
local p = planFor("Hits", 30)
if p == nil then return "no Hits plan (S1 missing)" end
local late = now() > p.T.Splat
local i, how, waited = freezeWhen(p.T.Splat + 0.01, function(_c, n)
	if type(n.Diamond) ~= "number" then return nil end
	return n.Diamond >= 0.99
end, 0.1, 0.03)
stamp(string.format("C6c splat +%.2fs real: diamond FROZEN (%s)", now() - p.T.Splat, how))
return J({ Check = "H5 diamond framing ring + arc, red, ring x1.3, ink burst", Late = late, How = how, WaitedS = waited, Crosshair = XH(i), XP = XPS(i) })

--==[ C6d | Client | Hits 4/8: XP1 the Kill line counting up in gold (HUD age 0.18 s); the diamond springing back ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
end
-- the newest XP line of `kind` (Splat / Headshot / Dominating / Assist)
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
-- freezes once that line is `age` s old on the HUD's clock (line.At and Motion.Now are both MatchHud._now)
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Splat", 0.18, 8)
if i == nil then return "no Kill (Splat) line in 8 s: the splat didn't land (read PT_Result in C6h) or XPFeed isn't getting OnReward" end
stamp(string.format("C6d Kill line age 0.18 HUD s: count-up FROZEN (late %.2f)", lateBy))
return J({ Check = "XP1 count-up in gold + XP2 blot; H5 diamond springing back", LateBy = lateBy, XP = XPS(i), Crosshair = XH(i) })

--==[ C6e | Client | Hits 5/8: Kill punched white, Headshot counting, coins leaving the number (Kill age 0.48 s) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Splat", 0.48, 8)
if i == nil then return "no Kill (Splat) line" end
stamp(string.format("C6e Kill age 0.48 HUD s: punch + Headshot + coins FROZEN (late %.2f)", lateBy))
return J({ Check = "XP1 punch, XP3 Headshot 0.18 s later, XP4 target spin + gold dot + sparkle, XP8 coins leaving", LateBy = lateBy, XP = XPS(i) })

--==[ C6f | Client | Hits 6/8: XP8 the coins reach the currency pill (Kill age 1.05 s) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Splat", 1.05, 8)
if i == nil then return "no Kill (Splat) line" end
stamp(string.format("C6f Kill age 1.05 HUD s: coins at the pill FROZEN (late %.2f)", lateBy))
return J({ Check = "XP8 coins land on the currency pill; the pill slides in and counts in gold (B1-B5)", LateBy = lateBy, XP = XPS(i) })

--==[ C6g | Client | Hits 7/8: XP6 the lines leave, oldest first (Headshot age 3.12 s) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Headshot", 3.12, 8)
if i == nil then return "no Headshot line (the splat wasn't a head hit? read PT_Result in C6h)" end
stamp(string.format("C6g Headshot age 3.12 HUD s: lines leaving FROZEN (late %.2f)", lateBy))
return J({ Check = "XP6 leave 3 s after the newest, oldest first 0.08 s apart: fade, rise 10 px, shrink 6 %", LateBy = lateBy, XP = XPS(i) })

--==[ C6h | Client | Hits 8/8: unfreeze + what the server did ]==
local RS = game:GetService("ReplicatedStorage")
local P = game:GetService("Players").LocalPlayer
P.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Freeze", false)
task.wait(0.5)
return "unfrozen | PT_Result = " .. tostring(RS:GetAttribute("PT_Result"))

--==[ S2 | Server | Streak: head-hit splats 1.2 s apart until the streak is 3 (last = Dominating) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Streak", 2.5) script:Destroy()'
s.Parent = SSS
return "S2 scheduled (Streak)"

--==[ C7a | Client | Streak 1/4: the Dominating line lands (crown drop, gold, sparkle; the 5th line pushes the oldest out) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
end
local function planFor(name, fresh)
	local t0 = os.clock()
	repeat
		local raw = RS:GetAttribute("PT_Plan")
		if type(raw) == "string" then
			local ok, p = pcall(Http.JSONDecode, Http, raw)
			if ok and type(p) == "table" and p.Scenario == name and type(p.Made) == "number" and now() - p.Made <= fresh then return p end
		end
		task.wait(0.05)
	until os.clock() - t0 > 6
	return nil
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local p = planFor("Streak", 8)
if p == nil then return "no fresh Streak plan: send S2 right before this block" end
if (p.Need or 0) < 1 then
	task.wait(0.5)
	return "S2 refused: " .. tostring(RS:GetAttribute("PT_Result"))
end
local i, lateBy = freezeAtLine("Dominating", 0.1, 16)
if i == nil then return "no Dominating line in 16 s | PT_Result = " .. tostring(RS:GetAttribute("PT_Result")) end
stamp(string.format("C7a Dominating age 0.10 HUD s FROZEN (late %.2f)", lateBy))
return J({ Check = "XP3 stagger, XP4 crown drops 10 px + gold + sparkle, XP5 stack, XP7 5th pushes the oldest out", Need = p.Need, LateBy = lateBy, XP = XPS(i) })

--==[ C7b | Client | Streak 2/4: the stack at rest, 4 lines max (Dominating age 0.9 s) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Dominating", 0.9, 8)
if i == nil then return "no Dominating line" end
stamp(string.format("C7b Dominating age 0.90 HUD s: the stack FROZEN (late %.2f)", lateBy))
return J({ Check = "XP5 newest at the bottom, older a row up; XP7 at most 4; amounts 5 / 3 / 5 (D34)", LateBy = lateBy, XP = XPS(i) })

--==[ C7c | Client | Streak 3/4: the stack leaving (Dominating age 3.12 s) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Dominating", 3.12, 8)
if i == nil then return "no Dominating line" end
stamp(string.format("C7c Dominating age 3.12 HUD s: leaving FROZEN (late %.2f)", lateBy))
return J({ Check = "XP6 oldest first", LateBy = lateBy, XP = XPS(i) })

--==[ C7d | Client | Streak 4/4: unfreeze + what the server did ]==
local RS = game:GetService("ReplicatedStorage")
local P = game:GetService("Players").LocalPlayer
P.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Freeze", false)
task.wait(0.5)
return "unfrozen | PT_Result = " .. tostring(RS:GetAttribute("PT_Result"))

--==[ S3 | Server | Assist: the player's body hit, a teammate bot's splat 0.8 s later ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Assist", 2.5) script:Destroy()'
s.Parent = SSS
return "S3 scheduled (Assist)"

--==[ C8a | Client | Assist 1/2: "[+3 Coins] Assist", the + badge popping (Assist age 0.22 s) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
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
		task.wait(0.08)
	end
	return nil, nil
end
UI:Invoke("Freeze", false)
local i, lateBy = freezeAtLine("Assist", 0.22, 12)
if i == nil then
	task.wait(0.3)
	return "no Assist line in 12 s | PT_Result = " .. tostring(RS:GetAttribute("PT_Result"))
end
local line = lineOf(i, "Assist")
stamp(string.format("C8a Assist age 0.22 HUD s: badge pop FROZEN (late %.2f)", lateBy))
return J({ Check = "XP4 assist: small skull + badge pops (Pulse up to 1.3), +3 coins", LateBy = lateBy, Pulse = line and line.Pulse, XP = XPS(i) })

--==[ C8b | Client | Assist 2/2: unfreeze + what the server did ]==
local RS = game:GetService("ReplicatedStorage")
local P = game:GetService("Players").LocalPlayer
P.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Freeze", false)
task.wait(0.5)
return "unfrozen | PT_Result = " .. tostring(RS:GetAttribute("PT_Result"))

--==[ C9a | Client | aim 1/4: baseline (then send RMB down) ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P.PlayerScripts.Client.Controllers
local UI = CC.UIController.DevBridge
UI:Invoke("Freeze", false)
local n = UI:Invoke("Inspect").Gameplay.Crosshair.New or {}
return Http:JSONEncode({ K = n.K, Rest = n.Rest, Ring = n.Ring, Aim = n.Aim, Zoomed = CC.WeaponController.DevBridge:Invoke("State").Zoomed })

--==[ C9b | Client | aim 2/4: freeze once the zoom is in: lines at half, ring x0.85 (H7) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
local W = CC.WeaponController:FindFirstChild("DevBridge")
local t0, how = os.clock(), "no zoom in 10 s (RMB not landed? use W:Invoke('Zoom', true))"
while os.clock() - t0 < 10 do
	local i = I()
	local n = i and i.Gameplay and i.Gameplay.Crosshair and i.Gameplay.Crosshair.New
	if type(n) == "table" and type(n.Aim) == "number" then
		if n.Aim >= 0.97 then how = "aimed" break end
	elseif W:Invoke("State").Zoom >= 0.97 then
		how = "zoomed (timed: no Aim key)"
		break
	end
	task.wait(0.05)
end
UI:Invoke("Freeze", true)
local i = I()
local st = W:Invoke("State")
stamp("C9b aiming FROZEN (" .. how .. ")")
return J({ Check = "H7 lines glide in to half (K = Rest x 0.5, never under 0.45), ring x0.85", How = how, Zoomed = st.Zoomed, Zoom = st.Zoom, ZoomInput = st.ZoomInput, Crosshair = XH(i) })

--==[ C9c | Client | aim 3/4: unfreeze (then send RMB up) ]==
local P = game:GetService("Players").LocalPlayer
P.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Freeze", false)
return "unfrozen: send mouseButtonUp right now"

--==[ C9d | Client | aim 4/4: back to rest after the release ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P.PlayerScripts.Client.Controllers
local UI = CC.UIController.DevBridge
local t0, n = os.clock(), {}
while os.clock() - t0 < 10 do
	n = UI:Invoke("Inspect").Gameplay.Crosshair.New or {}
	if type(n.Aim) == "number" and n.Aim <= 0.03 then break end
	task.wait(0.1)
end
return Http:JSONEncode({ Released = type(n.Aim) == "number" and n.Aim <= 0.03, Aim = n.Aim, K = n.K, Rest = n.Rest, Ring = n.Ring, Zoomed = CC.WeaponController.DevBridge:Invoke("State").Zoomed })

--==[ C10a | Client | switch 1/3: Slot to the other gun; freeze while the lines shrink where they are (H3) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
UI:Invoke("Freeze", false)
local W = CC.WeaponController:FindFirstChild("DevBridge")
local ars = W:Invoke("Arsenal")
local from = ars.Active
local to = if from == 1 then 2 else 1
local record = RS.Combatants:FindFirstChild(tostring(P:GetAttribute("CombatantId")))
local before = XH(I())
task.spawn(function() W:Invoke("Slot", to) end)
local t0, how = os.clock(), "timeout 2 s"
while os.clock() - t0 < 2 do
	local i = I()
	local n = i and i.Gameplay and i.Gameplay.Crosshair and i.Gameplay.Crosshair.New
	local l1 = if type(n) == "table" and type(n.Lines) == "table" then n.Lines[1] else nil
	if type(l1) == "table" and type(l1.Alpha) == "number" and type(l1.Length) == "number" then
		if l1.Alpha < 0.7 and l1.Length < 0.85 then how = "shrinking" break end
	elseif record ~= nil and record:GetAttribute("ActiveSlot") == to then
		task.wait(0.04)
		how = "timed after ActiveSlot (no line keys)"
		break
	end
	Run.RenderStepped:Wait()
end
UI:Invoke("Freeze", true)
local i = I()
stamp(string.format("C10a switch %d->%d: lines shrinking FROZEN (%s)", from, to, how))
return J({ Check = "H3 the lines shrink where they are (0.08 s) and fade, never pulled through the ink arc", From = from, To = to, Items = ars.Items, How = how,
	Before = { Weapon = before.Weapon, Style = before.Style, Rest = before.Rest }, Crosshair = XH(i) })

--==[ C10b | Client | switch 2/3: unfreeze; freeze while the lines grow back with the overshoot ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
UI:Invoke("Freeze", false)
local t0, how = os.clock(), "timeout 1 s"
while os.clock() - t0 < 1 do
	local i = I()
	local n = i and i.Gameplay and i.Gameplay.Crosshair and i.Gameplay.Crosshair.New
	local l1 = if type(n) == "table" and type(n.Lines) == "table" then n.Lines[1] else nil
	if type(l1) == "table" and type(l1.Alpha) == "number" and type(l1.Length) == "number" then
		if l1.Length >= 0.9 and l1.Alpha >= 0.35 and l1.Alpha <= 0.9 then how = "growing back" break end
	elseif os.clock() - t0 > 0.12 then
		how = "timed (no line keys)"
		break
	end
	Run.RenderStepped:Wait()
end
UI:Invoke("Freeze", true)
local i = I()
stamp("C10b switch: lines growing back FROZEN (" .. how .. ")")
return J({ Check = "H3 grow back (0.22 s, back-out overshoot) at the new gun's rest", How = how, Crosshair = XH(i) })

--==[ C10c | Client | switch 3/3: unfreeze; read the new rest; switch back ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P.PlayerScripts.Client.Controllers
local UI = CC.UIController.DevBridge
local W = CC.WeaponController.DevBridge
UI:Invoke("Freeze", false)
task.wait(0.6)
local a = UI:Invoke("Inspect").Gameplay.Crosshair
local slot = W:Invoke("Arsenal").Active
task.spawn(function() W:Invoke("Slot", if slot == 1 then 2 else 1) end)
task.wait(0.9)
local b = UI:Invoke("Inspect").Gameplay.Crosshair
return Http:JSONEncode({
	AfterSwitch = { Slot = slot, Weapon = a.WeaponId, Style = a.Style, K = a.New and a.New.K, Rest = a.New and a.New.Rest },
	SwitchedBack = { Slot = W:Invoke("Arsenal").Active, Weapon = b.WeaponId, Style = b.Style, K = b.New and b.New.K, Rest = b.New and b.New.Rest },
})

--==[ C11b | Client | Ink Form 1/4 (after LeftShift + D down): freeze at the 20 degree tilt; the ink arc turned with it (H8) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
UI:Invoke("Freeze", false)
local t0, how = os.clock(), "no 20 degree tilt in 10 s (LeftShift / D not landed?)"
while os.clock() - t0 < 10 do
	local i = I()
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) == "table" and c.Squid == true and type(c.Tilt) == "number" and math.abs(c.Tilt) >= 19 then how = "tilted" break end
	task.wait(0.03)
end
UI:Invoke("Freeze", true)
local i = I()
local x = XH(i)
if type(x) == "table" and type(x.Tilt) == "number" and x.Tilt ~= 0 then
	P.PlayerGui:SetAttribute("PT_TiltSign", math.sign(x.Tilt)) -- C11d waits for the other side (session-only; C16 clears it)
end
stamp(string.format("C11b Ink Form, first strafe: tilt %s FROZEN (%s)", tostring(type(x) == "table" and x.Tilt), how))
local M = CC:FindFirstChild("MovementController") and CC.MovementController:FindFirstChild("DevBridge")
local okM, ms = pcall(function() return M and M:Invoke("State") end)
return J({ Check = "H8 dim to 30 %, lines out a little, tilt 20 toward the swim, the ink arc turned the same at full strength", How = how,
	Form = if okM and type(ms) == "table" then ms.Form else nil, Crosshair = x })

--==[ C11c | Client | Ink Form 2/4: unfreeze (then D up, A down) ]==
local P = game:GetService("Players").LocalPlayer
P.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Freeze", false)
return "unfrozen: send keyUp D + keyDown A now"

--==[ C11d | Client | Ink Form 3/4: freeze once the tilt has snapped across to the other side ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
-- the side C11b froze on (its sign), else today's tilt: wait for the other side
local first = I()
local c0 = first and first.Gameplay and first.Gameplay.Crosshair
local side = P.PlayerGui:GetAttribute("PT_TiltSign")
if type(side) ~= "number" then
	side = if type(c0) == "table" and type(c0.Tilt) == "number" and c0.Tilt ~= 0 then math.sign(c0.Tilt) else 1
end
local t0, how = os.clock(), "no tilt across in 10 s (A not landed?)"
while os.clock() - t0 < 10 do
	local i = I()
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) == "table" and c.Squid == true and type(c.Tilt) == "number" and c.Tilt * side <= -19 then how = "tilted across" break end
	task.wait(0.03)
end
UI:Invoke("Freeze", true)
local i = I()
local x = XH(i)
stamp(string.format("C11d Ink Form, other strafe: tilt %s FROZEN (%s)", tostring(type(x) == "table" and x.Tilt), how))
return J({ Check = "H8 snaps across on a direction change; the arc keeps turning with it", How = how, Crosshair = x })

--==[ C11e | Client | Ink Form 4/4: unfreeze; after A + LeftShift up, the rig eases back upright ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P.PlayerScripts.Client.Controllers
local UI = CC.UIController.DevBridge
UI:Invoke("Freeze", false)
local t0, c = os.clock(), nil
while os.clock() - t0 < 12 do
	c = UI:Invoke("Inspect").Gameplay.Crosshair
	if c.Squid ~= true and type(c.Tilt) == "number" and math.abs(c.Tilt) < 1 then break end
	task.wait(0.1)
end
return Http:JSONEncode({ Upright = c.Squid ~= true and math.abs(c.Tilt or 99) < 1, Squid = c.Squid, Tilt = c.Tilt, ArcTilt = c.Arc and c.Arc.Tilt,
	Alpha = c.New and c.New.Alpha, Note = "send keyUp A + keyUp LeftShift if Squid is still true" })

--==[ C12a | Client | touch 1/3: Device Touch (XP Feed raised with the touch ability row, 2 lines) ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local UI = P.PlayerScripts.Client.Controllers.UIController.DevBridge
UI:Invoke("Freeze", false)
UI:Invoke("Device", "Touch")
task.wait(0.6)
local i = UI:Invoke("Inspect")
local f = i.GameplayNew.Final.Children.XPFeed
local tf = P.PlayerGui.GameplayHUDScreen.Screen:FindFirstChild("XPFeed")
return Http:JSONEncode({ Device = i.Device, Phone = f.Phone, DY = f.DY, MaxLines = f.MaxLines, Bottom = f.Bottom, Visible = f.Visible,
	Template = if tf ~= nil then { DesignBottom = tf:GetAttribute("DesignBottom"), TouchDY = tf:GetAttribute("TouchDY"), TouchMaxLines = tf:GetAttribute("TouchMaxLines") } else "no Screen.XPFeed" })

--==[ S4 | Server | Lines for touch: a head-hit splat, then a body splat 0.6 s later (3 lines) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Lines", 2.5, 2, 0.6, true) script:Destroy()'
s.Parent = SSS
return "S4 scheduled (Lines x2, head first)"

--==[ C12b | Client | touch 2/3: freeze at the second splat's Kill line age 0.6 s: only the newest 2 show ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
end
local function planFor(name, fresh)
	local t0 = os.clock()
	repeat
		local raw = RS:GetAttribute("PT_Plan")
		if type(raw) == "string" then
			local ok, p = pcall(Http.JSONDecode, Http, raw)
			if ok and type(p) == "table" and p.Scenario == name and type(p.Made) == "number" and now() - p.Made <= fresh then return p end
		end
		task.wait(0.05)
	until os.clock() - t0 > 6
	return nil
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
		task.wait(0.08)
	end
	return nil, nil
end
local p = planFor("Lines", 8)
if p == nil then return "no fresh Lines plan: send S4 right before this block" end
while now() < p.T[#p.T] + 0.1 do task.wait() end -- the newest Splat line is the last splat's
local i, lateBy = freezeAtLine("Splat", 0.6, 8)
if i == nil then return "no Kill line | PT_Result = " .. tostring(RS:GetAttribute("PT_Result")) end
stamp(string.format("C12b Touch: newest Kill age 0.60 HUD s FROZEN (late %.2f)", lateBy))
return J({ Check = "XP9 phones: the newest 2 lines, the feed TouchDY (-98.8 design px) higher", Device = i.Device, LateBy = lateBy, XP = XPS(i) })

--==[ C12c | Client | touch 3/3: unfreeze + what the server did (the Device stays Touch until C13a) ]==
local RS = game:GetService("ReplicatedStorage")
local P = game:GetService("Players").LocalPlayer
P.PlayerScripts.Client.Controllers.UIController.DevBridge:Invoke("Freeze", false)
task.wait(0.5)
return "unfrozen | PT_Result = " .. tostring(RS:GetAttribute("PT_Result"))

--==[ C13a | Client | gamepad 1/3: Device Gamepad (the PC spot, 4 lines; pad key hints) ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local UI = P.PlayerScripts.Client.Controllers.UIController.DevBridge
UI:Invoke("Freeze", false)
UI:Invoke("Device", "Gamepad")
task.wait(0.6)
local i = UI:Invoke("Inspect")
local f = i.GameplayNew.Final.Children.XPFeed
return Http:JSONEncode({ Device = i.Device, Phone = f.Phone, DY = f.DY, MaxLines = f.MaxLines, Bottom = f.Bottom, Visible = f.Visible })

--==[ S5 | Server | Lines for gamepad: one body splat ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Lines", 2.5, 1, 0.6, false) script:Destroy()'
s.Parent = SSS
return "S5 scheduled (Lines x1)"

--==[ C13b | Client | gamepad 2/3: freeze at the Kill line age 0.5 s ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XPS(i)
	local ch = i and i.GameplayNew and i.GameplayNew.Final and i.GameplayNew.Final.Children
	local f = ch and ch.XPFeed
	if type(f) ~= "table" then return { XPFeed = tostring(f) } end
	local lines = {}
	for _, l in (if type(f.Lines) == "table" then f.Lines else {}) do
		table.insert(lines, string.format("%s | %s | n=%s %s gold=%.2f y=%.1f a=%.2f%s", tostring(l.Kind), tostring(l.Text), tostring(l.Number),
			if l.Counting then "COUNTING" else "done", l.Gold or 0, l.Y or -1, l.Alpha or -1, if l.Leaving then " LEAVING" else ""))
	end
	local c = ch.Coins
	return {
		Design = f.Design, Count = f.Count, Pending = f.Pending, MaxLines = f.MaxLines, Phone = f.Phone, DY = f.DY, Visible = f.Visible, Lines = lines,
		Coins = if type(c) == "table" then { Style = c.Style, CoinOrigin = c.CoinOrigin, Flying = c.Flying, InFlight = c.InFlight, Pending = c.Pending, Pill = c.Pill, Balance = c.Balance, Phone = c.Phone } else tostring(c),
	}
end
local function planFor(name, fresh)
	local t0 = os.clock()
	repeat
		local raw = RS:GetAttribute("PT_Plan")
		if type(raw) == "string" then
			local ok, p = pcall(Http.JSONDecode, Http, raw)
			if ok and type(p) == "table" and p.Scenario == name and type(p.Made) == "number" and now() - p.Made <= fresh then return p end
		end
		task.wait(0.05)
	until os.clock() - t0 > 6
	return nil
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
		task.wait(0.08)
	end
	return nil, nil
end
local p = planFor("Lines", 8)
if p == nil then return "no fresh Lines plan: send S5 right before this block" end
while now() < p.T[#p.T] + 0.1 do task.wait() end
local i, lateBy = freezeAtLine("Splat", 0.5, 8)
if i == nil then return "no Kill line | PT_Result = " .. tostring(RS:GetAttribute("PT_Result")) end
stamp(string.format("C13b Gamepad: Kill age 0.50 HUD s FROZEN (late %.2f)", lateBy))
return J({ Check = "the PC spot and 4-line limit on a pad; pad glyphs on the key hints", Device = i.Device, LateBy = lateBy, XP = XPS(i) })

--==[ C13c | Client | gamepad 3/3: unfreeze, real device again ]==
local RS = game:GetService("ReplicatedStorage")
local P = game:GetService("Players").LocalPlayer
local UI = P.PlayerScripts.Client.Controllers.UIController.DevBridge
UI:Invoke("Freeze", false)
UI:Invoke("Device", nil)
task.wait(0.4)
return "unfrozen, Device = " .. tostring(UI:Invoke("Inspect").Device) .. " | PT_Result = " .. tostring(RS:GetAttribute("PT_Result"))

--==[ C14 | Client | OPTIONAL land again without a death: flip the PlayerGui copy's CrosshairStyle Rig -> New (session-only) ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
UI:Invoke("Freeze", false)
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local box = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("Crosshair")
if box == nil then return "no PlayerGui.GameplayHUDScreen.Screen.Crosshair" end
box:SetAttribute("CrosshairStyle", "Rig") -- the PlayerGui clone only: StarterGui's template is untouched
for _ = 1, 4 do Run.RenderStepped:Wait() end
box:SetAttribute("CrosshairStyle", "New") -- CrosshairRig.Render: newOn changed -> Pending, so NewCrossHair lands again (H1)
local t0, land = os.clock(), nil
while os.clock() - t0 < 1.5 do
	local i = I()
	local n = i and i.Gameplay and i.Gameplay.Crosshair and i.Gameplay.Crosshair.New
	if type(n) == "table" and type(n.Land) == "number" and n.Land >= 0.2 and n.Land <= 0.75 then
		UI:Invoke("Freeze", true)
		land = n.Land
		break
	end
	Run.RenderStepped:Wait()
end
local i = I()
stamp("C14 land via the style flip " .. (if land ~= nil then string.format("%.2f FROZEN", land) else "not caught"))
return J({ Check = "H1 ring draws clockwise from 12 o'clock (0.3 s), dot pops, lines fly in from x1.6 0.04 s apart", Frozen = land ~= nil, Land = land,
	StyleNow = box:GetAttribute("CrosshairStyle"), Crosshair = XH(i) })

--==[ S6 | Server | OPTIONAL respawn: splat the player (no killer); the respawn lands NewCrossHair (resets the streak: run last) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run", false
s.Source = 'require(script.Parent.PT_PolishRunner).Run("Respawn", 1.5) script:Destroy()'
s.Parent = SSS
return "S6 scheduled (Respawn)"

--==[ C15 | Client | OPTIONAL respawn land: wait for the auto respawn (~10 s: RespawnDelay 5 + AutoGrace 5), freeze the land ]==
local RS, Run, Http = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P:WaitForChild("PlayerScripts", 10):WaitForChild("Client", 10):WaitForChild("Controllers", 10)
local UI = CC:WaitForChild("UIController", 10):WaitForChild("DevBridge", 15)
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
local function XH(i)
	local c = i and i.Gameplay and i.Gameplay.Crosshair
	if type(c) ~= "table" then return "no rig in Inspect().Gameplay.Crosshair" end
	local n = if type(c.New) == "table" then c.New else {}
	local lines = {}
	for _, l in (if type(n.Lines) == "table" then n.Lines else {}) do
		table.insert(lines, string.format("%s(%.0f,%.0f) k%.2f len%.2f a%.2f", tostring(l.Name), l.X or 0, l.Y or 0, l.K or 0, l.Length or 0, l.Alpha or 0))
	end
	return {
		Style = c.Style, Weapon = c.WeaponId, Visible = c.Visible, Squid = c.Squid, Tilt = c.Tilt,
		ArcTilt = if type(c.Arc) == "table" then c.Arc.Tilt else nil, GaugeAlpha = if type(c.Gauge) == "table" then c.Gauge.Alpha else nil,
		Color = c.Color, Tint = c.Tint, NewOn = n.On, K = n.K, Rest = n.Rest, Aim = n.Aim, Diamond = n.Diamond, Ring = n.Ring,
		RingOpacity = n.RingOpacity, Dot = n.Dot, Alpha = n.Alpha, Land = n.Land, Bursts = n.Bursts, Drops = n.Drops, Lines = lines,
	}
end
UI:Invoke("Freeze", false)
local record = RS.Combatants:FindFirstChild(tostring(P:GetAttribute("CombatantId")))
local t0, died, land = os.clock(), false, nil
while os.clock() - t0 < 24 do
	local alive = record ~= nil and record:GetAttribute("Alive") == true
	died = died or not alive
	if died and alive then
		local i = I()
		local c = i and i.Gameplay and i.Gameplay.Crosshair
		local n = if type(c) == "table" then c.New else nil
		if type(n) == "table" and type(n.Land) == "number" and n.Land >= 0.15 and n.Land <= 0.8 and c.Visible then
			UI:Invoke("Freeze", true)
			land = n.Land
			break
		end
		task.wait(0.03)
	else
		task.wait(0.1)
	end
end
local i = I()
stamp("C15 respawn land " .. (if land ~= nil then string.format("%.2f FROZEN", land) else "not caught"))
return J({ Died = died, Frozen = land ~= nil, Land = land, WaitedS = os.clock() - t0, Crosshair = XH(i), PT_Result = RS:GetAttribute("PT_Result") })

--==[ C16 | Client | cleanup (before the stop): unfreeze, real device, no overrides, timer label gone ]==
local Http = game:GetService("HttpService")
local P = game:GetService("Players").LocalPlayer
local CC = P.PlayerScripts.Client.Controllers
local UI = CC.UIController.DevBridge
pcall(UI.Invoke, UI, "Freeze", false)
pcall(UI.Invoke, UI, "Device", nil)
local W = CC:FindFirstChild("WeaponController") and CC.WeaponController:FindFirstChild("DevBridge")
if W ~= nil then
	pcall(W.Invoke, W, "Trigger", nil)
	pcall(W.Invoke, W, "Zoom", nil)
end
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local box = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("Crosshair")
local style = box and box:GetAttribute("CrosshairStyle")
if box ~= nil and style ~= "New" then
	box:SetAttribute("CrosshairStyle", "New")
end
local label = P.PlayerGui:FindFirstChild("PT_Timer")
if label ~= nil then
	label:Destroy()
end
P.PlayerGui:SetAttribute("PT_TiltSign", nil)
local UIS = game:GetService("UserInputService")
return Http:JSONEncode({ CrosshairStyleWas = style, MouseLeftDown = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1),
	MouseRightDown = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2), LeftShiftDown = UIS:IsKeyDown(Enum.KeyCode.LeftShift),
	ADown = UIS:IsKeyDown(Enum.KeyCode.A), DDown = UIS:IsKeyDown(Enum.KeyCode.D) })

--==[ S9 | Server | cleanup (before the stop): remove the runner and any PT_Run Script, clear the attributes ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
local removed = 0
for _, child in SSS:GetChildren() do
	if child.Name == "PT_PolishRunner" or child.Name == "PT_Run" then
		child:Destroy()
		removed += 1
	end
end
RS:SetAttribute("PT_Plan", nil)
RS:SetAttribute("PT_Result", nil)
return "removed " .. removed .. " (PT_PolishRunner / PT_Run); PT_Plan / PT_Result cleared"
