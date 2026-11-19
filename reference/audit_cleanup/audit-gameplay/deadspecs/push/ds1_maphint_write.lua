-- audit-gameplay dead specs (2026-11-13): MapHint.spec stops looking for the old HUD's "Loadout" (retired 10-29 by
-- GameplayScreen RETIRED_PARTS; in no template) and reads GunSlots only, which must be there. Behaviour on the live
-- template is unchanged (it already took the GunSlots path); the dead bottom-centre branch goes. Run with
-- loadstring(game.ServerStorage.DevTools.AgEdit.Value)() installed; set DRY = false to write.
local DRY = false
local PATH = "ServerStorage.Tests.SuperJump.Map.MapHint.spec"
local BEFORE = 3718660490
local HUNKS = {
	{
		[==[<T><T><T><T>-- (2026-10-14, GameplayNew) the new HUD's loadout is GunSlots, which GameplayNew moves to TouchSlots on touch
<T><T><T><T>local gunSlots = hudGui:FindFirstChild("Loadout", true) == nil
<T><T><T><T>local loadout = (hudGui:FindFirstChild("Loadout", true) or hudGui:FindFirstChild("GunSlots", true)) :: GuiObject]==],
		[==[<T><T><T><T>-- (2026-10-14, GameplayNew) the new HUD's loadout is GunSlots, which GameplayNew moves to TouchSlots on touch;
<T><T><T><T>-- (2026-11-13, audit dead specs) the old HUD's Loadout (GameplayScreen retired it 10-29) is in no template
<T><T><T><T>-- any more: GunSlots only, and it must be there
<T><T><T><T>local loadout = hudGui:FindFirstChild("GunSlots", true) :: GuiObject
<T><T><T><T>t.expect(loadout).never.toBeNil()]==],
	},
	{
		[==[<T><T><T><T>local cardRow = gunSlots and loadout:GetAttribute("SlotStyle") == "Cards"]==],
		[==[<T><T><T><T>local cardRow = loadout:GetAttribute("SlotStyle") == "Cards"]==],
	},
	{
		[==[<T><T><T><T><T>elseif gunSlots then
<T><T><T><T><T><T>loadout.Position = HudNew.TouchSlots -- (2026-10-28) GameplayNew.TouchSlots before its binder went
<T><T><T><T><T>else
<T><T><T><T><T><T>loadout.AnchorPoint = Vector2.new(0.5, 1)
<T><T><T><T><T><T>loadout.Position = UDim2.fromScale(0.5, 0.99)
<T><T><T><T><T>end]==],
		[==[<T><T><T><T><T>else
<T><T><T><T><T><T>loadout.Position = HudNew.TouchSlots -- (2026-10-28) GameplayNew.TouchSlots before its binder went
<T><T><T><T><T>end]==],
	},
	{
		[==[<T>loadout check runs on the live template only (the Group 311 stage map backup stays in Drafts).
]]]==],
		[==[<T>loadout check runs on the live template only (the Group 311 stage map backup stays in Drafts).
<T>(2026-11-13, audit dead specs; reference/audit_cleanup/audit-gameplay/CHANGES.md) the old HUD's Loadout (retired
<T>10-29) is no longer looked for: the loadout is GunSlots, which must be there; its old bottom-centre touch spot went too.
]]]==],
	},
}
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(PATH, BEFORE, HUNKS, { Raw = true, DryRun = DRY, Expect = 3762735213 })
