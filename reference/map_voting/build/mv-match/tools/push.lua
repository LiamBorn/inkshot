-- mv-match push (Edit mode, execute_luau): every source is fetched from the mv-match file server (port 8899), its
-- checksum ((h*31+byte) mod 2^32) must equal the after/ copy's, the LIVE source must still equal the before/ copy
-- (else nothing is written: re-pull and merge), and it must loadstring-compile. Then ScriptEditorService:UpdateSourceAsync.
-- ITEMS: { Path, File, Before = checksum of the live source expected (nil = a new or placeholder script), After }.
local Http = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")

local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function resolve(path: string): Instance?
	local current: Instance = game
	for _, name in string.split(path, "/") do
		local child = current:FindFirstChild(name)
		if child == nil then
			return nil
		end
		current = child
	end
	return current
end

local ITEMS = (...) :: { { Path: string, File: string, Before: number?, After: number, DryRun: boolean? } }
local report = {}
local staged = {}
for _, item in ITEMS do
	local target = resolve(item.Path)
	if target == nil or not target:IsA("LuaSourceContainer") then
		table.insert(report, item.Path .. ": MISSING")
		return table.concat(report, "\n")
	end
	local live = (target :: any).Source
	if item.Before ~= nil and sum(live) ~= item.Before then
		table.insert(report, string.format("%s: LIVE CHANGED (%d / %d, expected %d): nothing pushed", item.Path, #live, sum(live), item.Before))
		return table.concat(report, "\n")
	end
	local ok, source = pcall(function()
		return Http:GetAsync("http://localhost:8899/" .. item.File, true)
	end)
	if not ok then
		table.insert(report, item.File .. ": FETCH FAILED " .. tostring(source))
		return table.concat(report, "\n")
	end
	if sum(source) ~= item.After then
		table.insert(report, string.format("%s: FETCHED %d / %d, expected %d", item.File, #source, sum(source), item.After))
		return table.concat(report, "\n")
	end
	local fn, err = loadstring(source, "=" .. item.Path)
	if fn == nil then
		table.insert(report, item.Path .. ": COMPILE " .. tostring(err))
		return table.concat(report, "\n")
	end
	table.insert(staged, { Target = target, Source = source, Item = item })
end
for _, entry in staged do
	if entry.Item.DryRun then
		table.insert(report, string.format("%s: ok (dry run) %d / %d", entry.Item.Path, #entry.Source, sum(entry.Source)))
		continue
	end
	local source = entry.Source
	ScriptEditorService:UpdateSourceAsync(entry.Target, function(_old: string): string
		return source
	end)
	local now = (entry.Target :: any).Source
	table.insert(report, string.format("%s: pushed %d / %d (%s)", entry.Item.Path, #now, sum(now), if sum(now) == entry.Item.After then "verified" else "MISMATCH"))
end
return table.concat(report, "\n")
