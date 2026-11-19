local SES = game:GetService("ScriptEditorService")
local SS = game:GetService("ServerStorage")
local out = {}
local function sum(s) local h=0 for i=1,#s do h=(h*31+string.byte(s,i))%4294967296 end return h end
-- how the binder names a card press
local W0 = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal.Source
local L = string.split(W0, "\n")
for i, l in L do if string.find(l, "_press", 1, true) then for j=i,math.min(i+14,#L) do if string.find(L[j],"Card",1,true) then out[#out+1]=j..": "..L[j] end end break end end

-- Weapons
local S = SS.Tests.Lobby:FindFirstChild("WeaponsScreenFinal.spec")
local src = S.Source
local function rep(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a, "not found: "..string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "found twice: "..string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
rep([[		t.it("SECONDARY: the Ink Pistol at Lvl 33 (163 kills)", function()]],
[[		-- (2026-11-08) the Legendary shine: the lobby PLAY button's band (UI.CardShine)
		local function cardFrame(r: Rig, id: string): Instance
			for _, d in r.Gui:GetDescendants() do
				if d.Name == "Card_" .. id then
					return d
				end
			end
			error("no card " .. id)
		end

		-- 2 s of the band in 0.05 s steps: how long `picture` showed and how far the band went
		local function sweep(r: Rig, picture: ImageLabel, other: ImageLabel): (number, number, number, boolean)
			local band = picture:FindFirstChildOfClass("UIGradient") :: UIGradient
			local shown, low, high, otherSeen = 0, math.huge, -math.huge, false
			for _ = 1, 40 do
				advance(r.B, 0.05)
				if picture.Visible then
					shown += 0.05
					low = math.min(low, band.Offset.X)
					high = math.max(high, band.Offset.X)
				end
				otherSeen = otherSeen or other.Visible
			end
			return shown, low, high, otherSeen
		end

		t.it("a Legendary card has PLAY's band, 0.8 s every 2 s, in its rest shape; Selected, in that look's shape; the others none", function()
			local r = rig()
			press(r, "Utility")
			local s = r.B:Inspect()
			t.expect(card(s, "InkRPG").Shine).toBe(true)
			t.expect(card(s, "InkGrenade").Shine).toBe(false)
			t.expect(cardFrame(r, "InkGrenade"):FindFirstChild("ShineRest")).toBeNil()
			local rpg = cardFrame(r, "InkRPG")
			local rest, sel = rpg:FindFirstChild("ShineRest") :: ImageLabel, rpg:FindFirstChild("ShineSel") :: ImageLabel
			t.expect(rest.ZIndex).toBeGreaterThan((rpg:FindFirstChild("Render") :: GuiObject).ZIndex)
			t.expect(rest.ZIndex).toBeLessThan((rpg:FindFirstChild("Lock") :: GuiObject).ZIndex)
			local shown, low, high, otherSeen = sweep(r, rest, sel)
			t.expect(shown).toBeGreaterThan(0.7)
			t.expect(shown).toBeLessThan(0.9)
			t.expect(low).toBeLessThan(-0.7)
			t.expect(high).toBeGreaterThan(0.7)
			t.expect(otherSeen).toBe(false)
			r.B:_press("Card_InkRPG")
			advance(r.B, 0.6)
			t.expect(card(r.B:Inspect(), "InkRPG").Selected).toBe(true)
			shown, low, high, otherSeen = sweep(r, sel, rest)
			t.expect(shown).toBeGreaterThan(0.7)
			t.expect(otherSeen).toBe(false)
		end)

		t.it("WeaponsMotion.LegendaryShine = false: no band on a Legendary card", function()
			local Motion = require(LobbyController.WeaponsMotion) :: any
			Motion.LegendaryShine = false
			local ok, err = pcall(function()
				local r = rig()
				press(r, "Utility")
				t.expect(card(r.B:Inspect(), "InkRPG").Shine).toBe(false)
			end)
			Motion.LegendaryShine = true
			if not ok then
				error(err, 0)
			end
		end)

		t.it("SECONDARY: the Ink Pistol at Lvl 33 (163 kills)", function()]])
SES:UpdateSourceAsync(S, function() return src end)
out[#out+1] = "Weapons spec "..#S.Source.." "..sum(S.Source)

-- Inventory
S = SS.Tests.Inventory:FindFirstChild("InventoryFinal.spec")
src = S.Source
rep([[		t.it("hovering a card lights its Selected halftone, no ink (I4); a click opens its pop-up", function()]],
[[		-- (2026-11-08) the Legendary shine: the lobby PLAY button's band (UI.CardShine) on cards in the Legendary colour
		t.it("a card in the Legendary colour has PLAY's band, 0.8 s every 2 s, under its count; the other colours none", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1.5)
			t.expect(cardOf(r, "KoiCrate").Color).toBe("Orange")
			t.expect(cardOf(r, "KoiCrate").Shine).toBe(true)
			t.expect(cardOf(r, "CosmicVault").Shine).toBe(false)
			local koi = board(r, "Grid.Card_KoiCrate") :: Instance
			local picture = koi:FindFirstChild("LegendaryShine") :: ImageLabel
			local plain = (board(r, "Grid.Card_CosmicVault") :: Instance):FindFirstChild("LegendaryShine") :: ImageLabel
			t.expect(picture.ZIndex).toBeGreaterThan((koi:FindFirstChild("Art") :: GuiObject).ZIndex)
			t.expect(picture.ZIndex).toBeLessThan((koi:FindFirstChild("Count") :: GuiObject).ZIndex)
			local band = picture:FindFirstChildOfClass("UIGradient") :: UIGradient
			local shown, low, high, plainSeen = 0, math.huge, -math.huge, false
			for _ = 1, 120 do
				steps(r, DT)
				if picture.Visible then
					shown += DT
					low = math.min(low, band.Offset.X)
					high = math.max(high, band.Offset.X)
				end
				plainSeen = plainSeen or plain.Visible
			end
			t.expect(shown).toBeGreaterThan(0.75)
			t.expect(shown).toBeLessThan(0.85)
			t.expect(low).toBeLessThan(-0.9)
			t.expect(high).toBeGreaterThan(0.9)
			t.expect(plainSeen).toBe(false)
			done(r)
		end)

		t.it("hovering a card lights its Selected halftone, no ink (I4); a click opens its pop-up", function()]])
SES:UpdateSourceAsync(S, function() return src end)
out[#out+1] = "Inventory spec "..#S.Source.." "..sum(S.Source)

-- the module's own spec
local spec = SS.Tests.UIKit:FindFirstChild("CardShine.spec")
assert(spec == nil, "spec exists")
spec = Instance.new("ModuleScript")
spec.Name = "CardShine.spec"
spec.Parent = SS.Tests.UIKit
local SOURCE = [==[
--!strict
-- UIKit/CardShine (2026-11-08; reference/game_loadout/build/CHANGES.md): the band that flows through Legendary cards on the
-- Loadout Select, Weapons and Inventory screens is the lobby PLAY button's band, on the same timing.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local CardShine = require(Client.UI.CardShine) :: any
local LobbyMotion = require(Client.Controllers.LobbyController.Screens.LobbyScreen.HudPolished.Motion) :: any

return function(t: TestKit.Context)
	t.it("runs on the lobby PLAY button's timing and tilt", function()
		t.expect(CardShine.Period).toBe(LobbyMotion.Spawn.ShinePeriod)
		t.expect(CardShine.Pass).toBe(LobbyMotion.Spawn.ShinePass)
		t.expect(CardShine.Rotation).toBe(20)
	end)

	t.it("crosses from -1 to 1 in one pass, waits out the period, and is off before its first pass", function()
		t.expect(CardShine.offset(0)).toBe(-1)
		t.expect(CardShine.offset(0.4)).toBeCloseTo(0, 1e-6)
		t.expect(CardShine.offset(0.8)).toBeCloseTo(1, 1e-6)
		t.expect(CardShine.offset(0.81)).toBeNil()
		t.expect(CardShine.offset(1.99)).toBeNil()
		t.expect(CardShine.offset(2.4)).toBeCloseTo(0, 1e-6)
		t.expect(CardShine.offset(-0.1)).toBeNil()
	end)

	t.it("step shows the picture and moves its band during a pass, and hides it otherwise", function()
		local picture = Instance.new("ImageLabel")
		picture.Visible = false
		CardShine.attach(picture)
		local band = picture:FindFirstChild("Band") :: UIGradient
		t.expect(band:IsA("UIGradient")).toBe(true)
		t.expect(band.Offset.X).toBe(-1)
		CardShine.step(picture, 0.4, true)
		t.expect(picture.Visible).toBe(true)
		t.expect(math.abs(band.Offset.X) < 1e-6).toBe(true)
		CardShine.step(picture, 1.5, true)
		t.expect(picture.Visible).toBe(false)
		CardShine.step(picture, 0.4, false)
		t.expect(picture.Visible).toBe(false)
		picture:Destroy()
	end)
end
]==]
SES:UpdateSourceAsync(spec, function() return SOURCE end)
out[#out+1] = "CardShine spec "..#spec.Source.." "..sum(spec.Source)
-- run
SS:SetAttribute("ShineRun", nil)
task.spawn(function()
	local ok, res = pcall(function()
		local DevTools = SS.DevTools
		local fresh = loadstring(DevTools.FreshRequire.Source)().new()
		local Runner = fresh:Require(DevTools.TestRunner)
		local o = {}
		for _, filter in { "CardShine", "Equip/EquipViewV5", "Lobby/WeaponsScreenFinal", "Inventory/InventoryFinal" } do
			local r = Runner.RunDetailed({ Filter = filter })
			local fails = {}
			for _, f in (r.Failures or r.Failed or {}) do
				if type(f) == "table" then fails[#fails+1] = tostring(f.Name or f.name or f.Title).." :: "..string.sub(tostring(f.Error or f.error or f.Message), 1, 280) else fails[#fails+1] = tostring(f) end
			end
			o[#o+1] = string.format("%s: passed %s failed %d skipped %s\n%s", filter, tostring(r.Passed or r.passed), #fails, tostring(r.Skipped or r.skipped), table.concat(fails, "\n"))
		end
		return table.concat(o, "\n")
	end)
	SS:SetAttribute("ShineRun", (ok and "DONE " or "ERR ")..tostring(res))
end)
return table.concat(out, "\n")

-- ======== next run ========

local SES = game:GetService("ScriptEditorService")
local SS = game:GetService("ServerStorage")
local function sum(s) local h=0 for i=1,#s do h=(h*31+string.byte(s,i))%4294967296 end return h end
local S = SS.Tests.Lobby:FindFirstChild("WeaponsScreenFinal.spec")
local src = S.Source
local function rep(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a, "not found: "..string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "found twice: "..string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
rep([[			r.B:_press("Card_InkRPG")
			advance(r.B, 0.6)]], [[			r.B:_pick("InkRPG")
			advance(r.B, 0.6)]])
SES:UpdateSourceAsync(S, function() return src end)
local info = "Weapons spec "..#S.Source.." "..sum(S.Source)
SS:SetAttribute("ShineRun", nil)
task.spawn(function()
	local ok, res = pcall(function()
		local DevTools = SS.DevTools
		local fresh = loadstring(DevTools.FreshRequire.Source)().new()
		local Runner = fresh:Require(DevTools.TestRunner)
		local o = {}
		for _, filter in { "Lobby/Weapons", "Inventory", "UIKit", "Equip" } do
			local r = Runner.RunDetailed({ Filter = filter })
			local fails = {}
			for _, f in (r.Failures or r.Failed or {}) do
				if type(f) == "table" then fails[#fails+1] = tostring(f.Name or f.name or f.Title).." :: "..string.sub(tostring(f.Error or f.error or f.Message), 1, 260) else fails[#fails+1] = tostring(f) end
			end
			o[#o+1] = string.format("%s: passed %s failed %d skipped %s\n%s", filter, tostring(r.Passed or r.passed), #fails, tostring(r.Skipped or r.skipped), table.concat(fails, "\n"))
			task.wait()
		end
		return table.concat(o, "\n")
	end)
	SS:SetAttribute("ShineRun", (ok and "DONE " or "ERR ")..tostring(res))
end)
return info