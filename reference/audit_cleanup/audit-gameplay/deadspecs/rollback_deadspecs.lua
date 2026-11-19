-- audit-gameplay dead specs ROLLBACK (2026-11-13): puts MapHint.spec back to its before bytes (3718660490).
-- Checksum-gated: refuses unless the spec is exactly the dead-specs result (3762735213). Needs DevTools.AgEdit
-- (tools/agedit.lua; reinstall it after a Studio restart). Run in Edit mode; take .studio_lock first.
local PATH = "ServerStorage.Tests.SuperJump.Map.MapHint.spec"
local HUNKS = {
	{
		[==[<T>loadout check runs on the live template only (the Group 311 stage map backup stays in Drafts).
<T>(2026-11-13, audit dead specs; reference/audit_cleanup/audit-gameplay/CHANGES.md) the old HUD's Loadout (retired
<T>10-29) is no longer looked for: the loadout is GunSlots, which must be there; its old bottom-centre touch spot went too.
]]]==],
		[==[<T>loadout check runs on the live template only (the Group 311 stage map backup stays in Drafts).
]]]==],
	},
	{
		[==[<T><T><T><T><T>else
<T><T><T><T><T><T>loadout.Position = HudNew.TouchSlots -- (2026-10-28) GameplayNew.TouchSlots before its binder went
<T><T><T><T><T>end]==],
		[==[<T><T><T><T><T>elseif gunSlots then
<T><T><T><T><T><T>loadout.Position = HudNew.TouchSlots -- (2026-10-28) GameplayNew.TouchSlots before its binder went
<T><T><T><T><T>else
<T><T><T><T><T><T>loadout.AnchorPoint = Vector2.new(0.5, 1)
<T><T><T><T><T><T>loadout.Position = UDim2.fromScale(0.5, 0.99)
<T><T><T><T><T>end]==],
	},
	{
		[==[<T><T><T><T>local cardRow = loadout:GetAttribute("SlotStyle") == "Cards"]==],
		[==[<T><T><T><T>local cardRow = gunSlots and loadout:GetAttribute("SlotStyle") == "Cards"]==],
	},
	{
		[==[<T><T><T><T>-- (2026-10-14, GameplayNew) the new HUD's loadout is GunSlots, which GameplayNew moves to TouchSlots on touch;
<T><T><T><T>-- (2026-11-13, audit dead specs) the old HUD's Loadout (GameplayScreen retired it 10-29) is in no template
<T><T><T><T>-- any more: GunSlots only, and it must be there
<T><T><T><T>local loadout = hudGui:FindFirstChild("GunSlots", true) :: GuiObject
<T><T><T><T>t.expect(loadout).never.toBeNil()]==],
		[==[<T><T><T><T>-- (2026-10-14, GameplayNew) the new HUD's loadout is GunSlots, which GameplayNew moves to TouchSlots on touch
<T><T><T><T>local gunSlots = hudGui:FindFirstChild("Loadout", true) == nil
<T><T><T><T>local loadout = (hudGui:FindFirstChild("Loadout", true) or hudGui:FindFirstChild("GunSlots", true)) :: GuiObject]==],
	},
}
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(PATH, 3762735213, HUNKS, { Raw = true, Expect = 3718660490 })
