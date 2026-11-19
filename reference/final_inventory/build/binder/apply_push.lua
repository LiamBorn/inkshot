-- inv-binder push step 2 (CONTRACT §1 staged recipe): joins ServerStorage.InvStage.binder_ISF_1..6, checks every chunk's
-- and the whole file's length + (h*31+byte) mod 2^32 checksum against the local copies, compiles both sources, then
-- creates IC.InventoryFinalStandIn / IC.InventoryScreenFinal (new modules; an existing non-empty one is refused) with
-- ScriptEditorService:UpdateSourceAsync and re-checksums them. The stages are removed only when both applied cleanly.
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local stage = game.ServerStorage.InvStage
local want = {
	{ 23998, 1783679303 },
	{ 23976, 601996561 },
	{ 23973, 1318466252 },
	{ 23933, 3361411406 },
	{ 23998, 4118366747 },
	{ 8571, 2161670333 },
}
local parts, bad = {}, {}
for n = 1, #want do
	local m = stage:FindFirstChild("binder_ISF_" .. n)
	if m == nil then
		table.insert(bad, n .. ":missing")
	else
		local s = m.Source
		if #s ~= want[n][1] or sum(s) ~= want[n][2] then
			table.insert(bad, n .. ":" .. #s .. "/" .. sum(s))
		end
		parts[n] = s
	end
end
if #bad > 0 then
	return { Bad = bad }
end
local src = table.concat(parts)
if #src ~= 128449 or sum(src) ~= 2709789608 then
	return { Joined = #src .. "/" .. sum(src) }
end
local fn, err = loadstring(src)
if not fn then
	return { Compile = err }
end
local st = stage.binder_StandIn.Source
if #st ~= 14132 or sum(st) ~= 1969384313 then
	return { StandIn = #st .. "/" .. sum(st) }
end
local fn2, err2 = loadstring(st)
if not fn2 then
	return { StandInCompile = err2 }
end
local IC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local SES = game:GetService("ScriptEditorService")
local out = {}
local clean = true
for _, pair in { { "InventoryFinalStandIn", st, 14132, 1969384313 }, { "InventoryScreenFinal", src, 128449, 2709789608 } } do
	local name, source = pair[1], pair[2]
	local target = IC:FindFirstChild(name)
	if target == nil then
		target = Instance.new("ModuleScript")
		target.Name = name
		target.Parent = IC
	elseif target.Source ~= "" then
		out[name] = "exists " .. #target.Source .. "/" .. sum(target.Source) .. " (not overwritten)"
		clean = false
		continue
	end
	SES:UpdateSourceAsync(target, function()
		return source
	end)
	local got = #target.Source .. " / " .. sum(target.Source)
	out[name] = got
	if #target.Source ~= pair[3] or sum(target.Source) ~= pair[4] then
		clean = false
	end
end
if clean then
	for n = 1, #want do
		stage["binder_ISF_" .. n]:Destroy()
	end
	stage.binder_StandIn:Destroy()
	out.Stages = "removed"
end
return out
