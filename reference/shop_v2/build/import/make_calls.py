"""stage_out/build_<name>_call.lua: join the 11-05 staged builder (ServerStorage.ShopImportStage.Builder, checked) with a
staged plan (ShopV2ImportStage.<Plan>) + this META / ASSETS; check the joined source against the local build file."""
import re, sys
def sumh(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h
for name in sys.argv[1:]:
    plan_file, build_file, stage_name = {"import": ("code/stage_plan_import.txt", "code/build_import.lua", "PlanImport"),
                                         "template": ("code/stage_plan_template.txt", "code/build_template.lua", "PlanTemplate")}[name]
    build = open(build_file, encoding="utf-8").read()
    meta = re.search(r"local META = (\{[^\n]*\})\n", build).group(1)
    assets = re.search(r"local ASSETS = (\{[^\n]*\})\n", build).group(1)
    plan = open(plan_file, "rb").read(); bb = build.encode()
    code = f'''local stage = game.ServerStorage.ShopV2ImportStage
local b = game.ServerStorage.ShopImportStage.Builder.Value
local plan = stage.{stage_name}.Value
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
assert(#b == 16661 and sum(b) == 1692884894, "builder checksum")
assert(#plan == {len(plan)} and sum(plan) == {sumh(plan)}, "plan checksum " .. #plan .. " " .. sum(plan))
local function rep(src, ph, v)
	local i, j = string.find(src, ph, 1, true)
	assert(i and not string.find(src, ph, j + 1, true), ph)
	return string.sub(src, 1, i - 1) .. v .. string.sub(src, j + 1)
end
b = rep(b, "local DW, DH = 1920, 1080", "local DW, DH = META.DW or 1920, META.DH or 1080 -- shop2-import: the page board is 1920 x 2160")
local META = [==[{meta}]==]
local ASSETS = [==[{assets}]==]
local src = rep(rep(rep(b, "__META__", META), "__PLAN__", plan), "__ASSETS__", ASSETS)
assert(#src == {len(bb)} and sum(src) == {sumh(bb)}, "build checksum " .. #src .. " " .. sum(src))
local fn = assert(loadstring(src))
return fn()
'''
    open("stage_out/build_%s_call.lua" % name, "w", encoding="utf-8").write(code)
    print(name, "call", len(code), "| build", len(bb), sumh(bb))
