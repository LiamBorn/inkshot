local SS = game:GetService("ServerStorage")
local lib = SS.DevTools:FindFirstChild("AuditServerEditLib") or Instance.new("StringValue")
lib.Name = "AuditServerEditLib"
lib.Archivable = false
lib.Value = [===[
-- audit-server edit helper (kept in Studio as the non-Archivable StringValue ServerStorage.DevTools.AuditServerEditLib).
-- Use:  local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
--   H.sum(s)                         (h * 31 + byte) mod 2^32
--   H.resolve("A.B.Name.spec")       an instance by dotted path (names may hold dots)
--   H.splice(path, before, hunks, apply)  hunks = { { old, new }, ... } written with "⇥" for each tab; every old must
--       match exactly once (in order, on the running result); the result must compile (loadstring) and the live checksum
--       must equal `before` first. apply = false: dry run. Returns "ok <bytes> <before> -> <after>" or raises.
--   H.write(path, source, className?, apply)  creates (or replaces, gated by the caller) a script's whole source.
local ScriptEditorService = game:GetService("ScriptEditorService")
local H = {}
local TAB = "\226\135\165" -- ⇥

function H.sum(s: string): number
	local h = 0
	local n = #s
	local i = 1
	while i <= n do
		local j = math.min(i + 4095, n)
		for _, b in { string.byte(s, i, j) } do
			h = (h * 31 + b) % 4294967296
		end
		i = j + 1
	end
	return h
end

function H.resolve(path: string): Instance?
	local segs = string.split(path, ".")
	local cur: Instance = game
	local i = 1
	if segs[1] == "game" then
		i = 2
	end
	while i <= #segs do
		local found: Instance? = nil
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

function H.tabs(text: string): string
	return (string.gsub(text, TAB, "\t"))
end

function H.splice(path: string, before: number, hunks: { { string } }, apply: boolean): string
	local inst = H.resolve(path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script " .. path)
	local src = (inst :: any).Source :: string
	local live = H.sum(src)
	assert(live == before, string.format("%s: live checksum %d, expected %d (changed by someone else?)", path, live, before))
	assert(string.find(src, TAB, 1, true) == nil, path .. " already holds the tab marker")
	for index, hunk in hunks do
		local old, new = H.tabs(hunk[1]), H.tabs(hunk[2])
		local a, b = string.find(src, old, 1, true)
		assert(a ~= nil, string.format("%s hunk %d: not found", path, index))
		assert(string.find(src, old, b + 1, true) == nil, string.format("%s hunk %d: matches twice", path, index))
		src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
	end
	local fn, err = loadstring(src)
	assert(fn ~= nil, path .. ": does not compile: " .. tostring(err))
	assert(string.sub(src, 1, 9) == "--!strict", path .. ": lost --!strict")
	local after = H.sum(src)
	if apply then
		ScriptEditorService:UpdateSourceAsync(inst, function()
			return src
		end)
		assert(H.sum((inst :: any).Source) == after, path .. ": the write did not land")
	end
	return string.format("%s %s %d bytes %d -> %d", if apply then "ok" else "dry", path, #src, before, after)
end

function H.write(parentPath: string, name: string, className: string, source: string, apply: boolean): string
	local parent = H.resolve(parentPath)
	assert(parent ~= nil, "no parent " .. parentPath)
	local text = H.tabs(source)
	local fn, err = loadstring(text)
	assert(fn ~= nil, name .. ": does not compile: " .. tostring(err))
	if not apply then
		return string.format("dry %s.%s %d bytes %d", parentPath, name, #text, H.sum(text))
	end
	local inst = parent:FindFirstChild(name)
	if inst == nil then
		inst = Instance.new(className)
		inst.Name = name
		inst.Archivable = true
		inst.Parent = parent
	end
	ScriptEditorService:UpdateSourceAsync(inst, function()
		return text
	end)
	assert(H.sum((inst :: any).Source) == H.sum(text), name .. ": the write did not land")
	return string.format("ok %s.%s %d bytes %d", parentPath, name, #text, H.sum(text))
end

return H
]===]
lib.Parent = SS.DevTools
local H = loadstring(lib.Value)()
return "edit helper installed; sum(\"abc\") = " .. H.sum("abc")
