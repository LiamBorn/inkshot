-- the two card templates: the whiter band, behind the art (2026-11-08)
local CHS = game:GetService("ChangeHistoryService")
local SES = game:GetService("ScriptEditorService")
local SS = game:GetService("ServerStorage")
local UI = game:GetService("StarterGui").UI
local BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.38, 1), NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.62, 1), NumberSequenceKeypoint.new(1, 1),
})
local NOTE = "Legendary cards only: the binder sweeps Band across it, behind the art and the name. ImageTransparency = how strong the shine is (lower is whiter)."
local rec = CHS:TryBeginRecording("Legendary shine: whiter, behind the art")
local L = UI.EquipScreen.Screen.Board.Content.Templates.Card
L.Render.ZIndex = 3; L.Title.ZIndex = 4
for _, n in { "LegendaryShine", "LegendaryShineHover" } do
	local p = L[n]; p.ZIndex = 2; p.ImageTransparency = 0.1; p.Band.Transparency = BAND; p:SetAttribute("Note", NOTE)
end
local I = UI.InventoryScreen.Final.Templates.Card
I.Art.ZIndex = 7; I.ItemName.ZIndex = 8; I.Subtitle.ZIndex = 9; I.Count.ZIndex = 10
local p = I.LegendaryShine; p.ZIndex = 6; p.ImageTransparency = 0.1; p.Band.Transparency = BAND; p:SetAttribute("Note", NOTE)
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
-- specs follow the new order
local function sum(s) local h=0 for i=1,#s do h=(h*31+string.byte(s,i))%4294967296 end return h end
local out = {}
local function edit(script, pairs_)
	local src = script.Source
	for _, e in pairs_ do
		local a, b = string.find(src, e[1], 1, true)
		assert(a, "not found: "..string.sub(e[1], 1, 60))
		assert(string.find(src, e[1], b + 1, true) == nil, "twice: "..string.sub(e[1], 1, 60))
		src = string.sub(src, 1, a-1)..e[2]..string.sub(src, b+1)
	end
	SES:UpdateSourceAsync(script, function() return src end)
	out[#out+1] = script.Name.." "..#script.Source.." "..sum(script.Source)
end
edit(SS.Tests.Equip:FindFirstChild("EquipViewV5.spec"), {
	{[[Legendary shine template: two hidden white bands over the gun and name, under the padlock, on PLAY's timing]], [[Legendary shine template: two hidden white bands behind the gun and name, on PLAY's timing]]},
	{[[				t.expect(picture.ZIndex).toBeGreaterThan((find(root, "Title") :: GuiObject).ZIndex)
				t.expect(picture.ZIndex).toBeLessThan((find(root, "Lock") :: GuiObject).ZIndex)]], [[				t.expect(picture.ZIndex).toBeGreaterThan((find(root, "Normal") :: GuiObject).ZIndex)
				t.expect(picture.ZIndex).toBeLessThan((find(root, "Render") :: GuiObject).ZIndex)]]},
})
edit(SS.Tests.Lobby:FindFirstChild("WeaponsScreenFinal.spec"), {
	{[[			t.expect(rest.ZIndex).toBeGreaterThan((rpg:FindFirstChild("Render") :: GuiObject).ZIndex)
			t.expect(rest.ZIndex).toBeLessThan((rpg:FindFirstChild("Lock") :: GuiObject).ZIndex)]], [[			t.expect(rest.ZIndex).toBeGreaterThan((rpg:FindFirstChild("Face") :: GuiObject).ZIndex)
			t.expect(rest.ZIndex).toBeLessThan((rpg:FindFirstChild("Render") :: GuiObject).ZIndex)]]},
})
edit(SS.Tests.Inventory:FindFirstChild("InventoryFinal.spec"), {
	{[[a card in the Legendary colour has PLAY's band, 0.8 s every 2 s, under its count; the other colours none]], [[a card in the Legendary colour has the band, 0.8 s every 2 s, behind its picture; the other colours none]]},
	{[[			t.expect(picture.ZIndex).toBeGreaterThan((koi:FindFirstChild("Art") :: GuiObject).ZIndex)
			t.expect(picture.ZIndex).toBeLessThan((koi:FindFirstChild("Count") :: GuiObject).ZIndex)]], [[			t.expect(picture.ZIndex).toBeGreaterThan((koi:FindFirstChild("Texture") :: GuiObject).ZIndex)
			t.expect(picture.ZIndex).toBeLessThan((koi:FindFirstChild("Art") :: GuiObject).ZIndex)]]},
})
edit(SS.Tests.UIKit:FindFirstChild("CardShine.spec"), {
	{[[	t.it("crosses from -1 to 1 in one pass, waits out the period, and is off before its first pass", function()]], [[	t.it("is the bundle pop-up's narrow band, and whiter at its centre", function()
		local picture = Instance.new("ImageLabel")
		CardShine.attach(picture)
		local points = (picture:FindFirstChild("Band") :: UIGradient).Transparency.Keypoints
		t.expect(#points).toBe(5)
		t.expect(points[2].Time).toBeCloseTo(0.38, 1e-3)
		t.expect(points[3].Value).toBeCloseTo(0, 1e-3)
		t.expect(points[4].Time).toBeCloseTo(0.62, 1e-3)
		t.expect(CardShine.Strength).toBeGreaterThan(0.45)
		picture:Destroy()
	end)

	t.it("crosses from -1 to 1 in one pass, waits out the period, and is off before its first pass", function()]]},
})
local C = game:GetService("StarterPlayer").StarterPlayerScripts.Client
for _, m in { C.UI.CardShine, C.Controllers.EquipController.EquipViewV5, C.Controllers.LobbyController.Screens.WeaponsScreenFinal } do
	local f, err = loadstring(m.Source)
	out[#out+1] = m.Name.." compiles="..tostring(f ~= nil).." "..tostring(err or "").." "..#m.Source.." "..sum(m.Source)
end
SS:SetAttribute("ShineRun", nil)
task.spawn(function()
	local ok, res = pcall(function()
		local fresh = loadstring(SS.DevTools.FreshRequire.Source)().new()
		local Runner = fresh:Require(SS.DevTools.TestRunner)
		local o = {}
		for _, filter in { "CardShine", "Equip", "Lobby/Weapons", "Inventory/InventoryFinal" } do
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
return table.concat(out, "\n")