-- HUD cleanup stage 8b: the K22 playtest blocks (also in strip/playtest/kit.lua, before K9). Built on the kit's helpers
-- (_G.STRIP from K1: K.I(), K.hud(), K.x(), K.errors(), K.J()). Order (after K1 / K2 / C4 / S0, the HUD up in a TDM):
--   K22a (the bind, the touch / pad round trip) -> keyPress Two + K22b, keyPress Three + K22b, keyPress One + K22b (the
--   gun cards and 1 / 2 / 3) -> wait for full health, S7, then K22e at once (the 150 hit: the HP bar and the low-health
--   edges) -> K22f (the RELOAD warning) -> on a ROTATION round only (deployed with SPAWN on the lobby plate: ServerRole
--   Lobby, QuitCombatLock 5): S3, K22c at once, keyPress L ~4 s after S3 (inside the 5 s combat lock), K22d ~2 s later
--   (the in-combat refusal) -> K22g optional, LAST (keyPress L > 5 s after any hit: the leave to the lobby; it ends the
--   round for the player, and on the Gamemodes card's Studio trip the whole trip) -> K9 / S9.
--   The Gamemodes card's TDM is a Studio trip: ServerRole Match, QuitCombatLock 0. A match server has no combat lock
--   (MatchHud.isMatchServer, RotationService's QUIT_COMBAT_LOCK is the rotation's), so there an L press leaves the match
--   at once: K22c refuses to arm there (run K22g as the last step instead).
-- What 8b removed never drew on the Final HUD (no Loadout / HealthBar / Controls / WeaponPanel / Killstreak there), so
-- every block expects what stage 8a's playtest saw; the only difference a block can show is in K22a: Gameplay's Inspect
-- has no V1 bottom-row fields, and Actions.ScoreboardKey / QuickMeleeKey keep the template's Visible (true) inside the
-- hidden Actions row (8a hid them one by one at bind).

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
