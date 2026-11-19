-- audit-gameplay (2026-11-12): checksum-gated exact-string edits on a live script, typed into execute_luau.
-- Stored in Studio as ServerStorage.DevTools.AgEdit (StringValue, not Archivable). Usage:
--   loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(path, beforeSum, { { old, new }, ... }, opts?)
-- Hunk text is written with 4 spaces per indent level: leading 4-space groups become tabs (opts.Raw = true: as typed,
-- with <T> for a tab).
-- Each `old` must match exactly once (plain find). The result must compile (loadstring) before anything is written.
-- opts.Expect = the after-checksum (refuses on a mismatch); opts.DryRun = true: compile + checksum only.
return function(path: string, beforeSum: number, hunks: { { string } }, opts: { [string]: any }?)
	local o = opts or {}
	local function sum(s: string): number
		local h = 0
		for i = 1, #s do
			h = (h * 31 + string.byte(s, i)) % 4294967296
		end
		return h
	end
	local function tabs(block: string): string
		if o.Raw then
			return (string.gsub(block, "<T>", "\t")) -- Raw: as typed, with <T> for a tab
		end
		local out = {}
		for _, line in string.split(block, "\n") do
			local stripped = string.gsub(line, "^ +", "")
			local spaces = #line - #stripped
			table.insert(out, string.rep("\t", spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
		end
		return table.concat(out, "\n")
	end
	local function resolve(p: string): Instance?
		local segs = string.split(p, ".")
		local cur: Instance = game
		local i = 1
		while i <= #segs do
			local found = nil
			for j = #segs, i, -1 do
				local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
				if child ~= nil then
					found = child
					i = j + 1
					break
				end
			end
			if found == nil then
				return nil
			end
			cur = found
		end
		return cur
	end
	local inst = resolve(path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script at " .. path)
	local src = (inst :: any).Source
	local live = sum(src)
	if live ~= beforeSum then
		return string.format("REFUSED %s: live checksum %d is not the expected %d (re-read and redo)", path, live, beforeSum)
	end
	local out = src
	for index, hunk in hunks do
		local old, new = tabs(hunk[1]), tabs(hunk[2])
		local a, b = string.find(out, old, 1, true)
		if a == nil then
			return string.format("REFUSED %s: hunk %d not found", path, index)
		end
		if string.find(out, old, b + 1, true) ~= nil then
			return string.format("REFUSED %s: hunk %d matches more than once", path, index)
		end
		out = string.sub(out, 1, a - 1) .. new .. string.sub(out, b + 1)
	end
	local compiled, problem = loadstring(out, "=" .. inst.Name)
	if compiled == nil then
		return string.format("REFUSED %s: does not compile: %s", path, tostring(problem))
	end
	if string.sub(out, 1, 9) ~= "--!strict" then
		return string.format("REFUSED %s: --!strict is gone", path)
	end
	local after = sum(out)
	if o.Expect ~= nil and after ~= o.Expect then
		return string.format("REFUSED %s: result %d is not the expected %d", path, after, o.Expect)
	end
	if o.DryRun then
		return string.format("DRY %s %d -> %d (%d B)", path, live, after, #out)
	end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function()
		return out
	end)
	local now = sum((inst :: any).Source)
	assert(now == after, "write did not land: " .. now)
	return string.format("OK %s %d -> %d (%d B)", path, live, after, #out)
end
