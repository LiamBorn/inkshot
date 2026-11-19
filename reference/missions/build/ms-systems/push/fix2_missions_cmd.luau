local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local target = game:GetService("ServerScriptService").Server.Services.AdminService.Commands:FindFirstChild("missions")
if target == nil then return "STOP: target missing" end
local src = target.Source
if #src ~= 5967 or sum(src) ~= 2116763534 then return string.format("STOP: before moved: %d / %d", #src, sum(src)) end
local edits = {
	{ old = "\t(or the Studio mock), and the result says so.\n]]\n", new = "\t(or the Studio mock), and the result says so.\n\tRun gets the ACTIVE args only, in order (AdminService: Shared/Admin/ArgWalk, then Run(ctx, ...)), so xp's amount\n\tcomes where set's slot does (fixed 2026-11-05: \"xp v\" always failed with \"Pick an amount of XP\").\n]]\n" },
	{ old = "local function run(ctx: any, target: any, action: any, slot: any, value: any): any\n\tif type(target) ~= \"table\" or target.Kind ~= \"Player\" or target.Player == nil then\n", new = "-- `first` / `second` are the values after the action: \"complete 3\" -> (3), \"set 4 5\" -> (4, 5), \"xp 100\" -> (100).\n-- A caller that passes every arg (nil for xp's inactive slot) works too.\nlocal function run(ctx: any, target: any, action: any, first: any, second: any): any\n\tlocal slot: any = nil\n\tlocal value: any = nil\n\tif action == \"complete\" or action == \"set\" then\n\t\tslot, value = first, second\n\telseif action == \"xp\" then\n\t\tvalue = if first ~= nil then first else second\n\tend\n\tif type(target) ~= \"table\" or target.Kind ~= \"Player\" or target.Player == nil then\n" },
}
local out = src
for i, e in edits do
	local a, b = string.find(out, e.old, 1, true)
	if a == nil then return "STOP: edit " .. i .. " not found" end
	if string.find(out, e.old, b + 1, true) ~= nil then return "STOP: edit " .. i .. " found twice" end
	out = string.sub(out, 1, a - 1) .. e.new .. string.sub(out, b + 1)
end
if #out ~= 6580 or sum(out) ~= 2958186424 then return string.format("STOP: result %d / %d is not the expected one", #out, sum(out)) end
local f, err = loadstring(out)
if f == nil then return "STOP: compile " .. tostring(err) end
local applied = false
game:GetService("ScriptEditorService"):UpdateSourceAsync(target, function(old)
	if old ~= src then return nil end
	applied = true
	return out
end)
local live = target.Source
return string.format("applied=%s live %d / %d", tostring(applied), #live, sum(live))
