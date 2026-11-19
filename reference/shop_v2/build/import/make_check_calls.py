"""stage_out/check_<draft>_call.lua: CHECK (check/checks_fn.lua, inlined) on a built draft in task.spawn; the report goes to
the attribute Check_<draft> on ServerStorage.ShopV2ImportStage (read it with stage_out/check_read_call.lua)."""
src = open("check/checks_fn.lua", encoding="utf-8").read()
level = 4
while ("]" + "=" * level + "]") in src: level += 1
ob, cb = "[" + "=" * level + "[", "]" + "=" * level + "]"
for draft, plan, args in (("WeaponShopScreen_Page", "PlanTemplate", "1920, 1080, 1920, 1080, { 960, 1080, 1920, 2160 }"),
                          ("ShopScreen_PageImport", "PlanImport", "1920, 2160, 1920, 2160, { 960, 1080, 1920, 2160 }")):
    code = f'''-- shop2-import: 11-size probe + box-by-box check of Drafts.{draft} (task.spawn; report on an attribute)
local stage = game.ServerStorage.ShopV2ImportStage
local CHECK = assert(loadstring({ob}{src}{cb}))()
local PLAN = assert(loadstring("return " .. stage.{plan}.Value))()
local draft = assert(game.StarterGui.UI.Drafts:FindFirstChild("{draft}"), "no draft {draft}")
local key = "Check_{draft}"
stage:SetAttribute(key, "running " .. os.clock())
task.spawn(function()
	local ok, res = pcall(CHECK, draft, PLAN, {args})
	stage:SetAttribute(key, string.sub(if ok then tostring(res) else "error: " .. tostring(res), 1, 15000))
end)
return "started " .. key .. " (" .. #PLAN .. " planned parts)"
'''
    open(f"stage_out/check_{draft}_call.lua", "w", encoding="utf-8").write(code)
    print(draft, len(code))
open("stage_out/check_read_call.lua", "w").write('return tostring(game.ServerStorage.ShopV2ImportStage:GetAttribute(__KEY__))\n')
