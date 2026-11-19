-- (2026-11-12, audit-hud-ui) Paste once per Studio session into execute_luau (Edit). Installs _G.HudAudit:
--   .sum(s)  .resolve(path)  .pull(tag, paths)  .pullDrafts(tag, onlyNames?)  .E (anchor editor)  .loader(useDrafts)
--   .run(filters, key, useDrafts)  .findDraft(fullName)  .land(path)  .recordBefore(inst, src)  .recordAfter(inst)
-- Drafts: ServerStorage.DevTools.HudAuditDrafts (non-Archivable StringValues, Name = the module's own name, attribute
-- Path = its full name: a full name can pass Roblox's 100-character Name limit). Rollback copies:
-- ServerStorage.AuditRollback.Hud (Archivable ModuleScripts "<Name>_before", attributes Path / BeforeSum / AfterSum),
-- restored by ../rollback.lua. Log pulls are rebuilt locally by tools/unpull.py <TAG> <outdir>.
local H = {}
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
H.sum = sum
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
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
H.resolve = resolve
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	s = string.gsub(s, "[^ -~]", function(c)
		return string.format("\\x%02X", string.byte(c))
	end)
	return s
end
local function printSource(tag, id, path, src, lines)
	local chunks, cur = {}, ""
	for at = 1, #src, 64 do
		local piece = esc(string.sub(src, at, at + 63))
		if #cur + #piece > 840 then
			table.insert(chunks, cur)
			cur = ""
		end
		cur ..= piece
	end
	if cur ~= "" or #chunks == 0 then
		table.insert(chunks, cur)
	end
	print(string.format("[%s] B %d %d %d %d %s", tag, id, #chunks, #src, sum(src), path))
	for i, c in chunks do
		print(string.format("[%s] C %d %d %s|", tag, id, i, c))
		lines[1] += 1
		if lines[1] % 60 == 0 then
			task.wait()
		end
	end
end
H.pull = function(tag, paths)
	local done, lines, id = {}, { 0 }, 0
	for _, path in paths do
		local inst = resolve(path)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			table.insert(done, "MISSING " .. path)
			continue
		end
		id += 1
		printSource(tag, id, path, inst.Source, lines)
		table.insert(done, string.format("%s %d %d", path, #inst.Source, sum(inst.Source)))
		task.wait()
	end
	return table.concat(done, "\n")
end
local function folder(name)
	local devTools = game.ServerStorage.DevTools
	local found = devTools:FindFirstChild(name)
	if found == nil then
		found = Instance.new("Folder")
		found.Name = name
		found.Archivable = false
		found.Parent = devTools
	end
	return found
end
local function findDraft(fullName)
	for _, d in folder("HudAuditDrafts"):GetChildren() do
		if d:GetAttribute("Path") == fullName then
			return d
		end
	end
	return nil
end
H.findDraft = findDraft
H.pullDrafts = function(tag, only)
	local done, lines, id = {}, { 0 }, 0
	for _, d in folder("HudAuditDrafts"):GetChildren() do
		if only ~= nil and not table.find(only, d.Name) then
			continue
		end
		id += 1
		printSource(tag, id, d:GetAttribute("Path") or d.Name, d.Value, lines)
		table.insert(done, string.format("%s %d %d", d.Name, #d.Value, sum(d.Value)))
	end
	return table.concat(done, "\n")
end

-- the anchor editor (reference/tps_polish/tools/studio_editlib.lua, with checks)
local E = {}
E.__index = E
E.sum = sum
E.resolve = resolve
E.folder = folder
local function trim(s)
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end
function E.tabs(block, base)
	block = string.gsub(string.gsub(block, "^\n+", ""), "\n+$", "")
	local out = {}
	for _, line in string.split(block, "\n") do
		if trim(line) == "" then
			table.insert(out, "")
		else
			local stripped = string.gsub(line, "^ +", "")
			local spaces = #line - #stripped
			table.insert(out, string.rep("\t", base + spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
		end
	end
	return out
end
function E.open(path, expect)
	local inst = resolve(path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script at " .. path)
	local src = inst.Source
	local live = sum(src)
	assert(expect == nil or live == expect, string.format("%s: live checksum %d, expected %d (a peer changed it? re-read)", path, live, expect or -1))
	return setmetatable({ Path = path, Inst = inst, Live = live, Lines = string.split(src, "\n"), Log = {} }, E)
end
function E.openDraft(path, expectLive)
	local e = E.open(path, expectLive)
	local draft = findDraft(e.Inst:GetFullName())
	assert(draft ~= nil, "no draft for " .. path)
	assert(draft:GetAttribute("Base") == e.Live, "draft base differs from live")
	e.Lines = string.split(draft.Value, "\n")
	return e
end
function E:find(anchor, nth, start)
	local want = trim(anchor)
	local hits = {}
	for i = start or 1, #self.Lines do
		if trim(self.Lines[i]) == want then
			table.insert(hits, i)
		end
	end
	if nth == nil then
		assert(#hits == 1, string.format("%s: anchor %q found %d times", self.Path, anchor, #hits))
		return hits[1]
	end
	assert(#hits >= nth, string.format("%s: anchor %q found %d times, wanted number %d", self.Path, anchor, #hits, nth))
	return hits[nth]
end
function E:findFrom(anchor, start)
	local want = trim(anchor)
	for i = start, #self.Lines do
		if trim(self.Lines[i]) == want then
			return i
		end
	end
	error(string.format("%s: anchor %q not found after line %d", self.Path, anchor, start))
end
function E:indentOf(i)
	local line = self.Lines[i]
	return #line - #string.gsub(line, "^\t+", "")
end
function E:splice(first, last, new)
	local out = table.create(#self.Lines + #new)
	table.move(self.Lines, 1, first - 1, 1, out)
	table.move(new, 1, #new, #out + 1, out)
	table.move(self.Lines, last + 1, #self.Lines, #out + 1, out)
	self.Lines = out
end
function E:insertAfter(anchor, block, nth, base)
	local i = self:find(anchor, nth)
	self:splice(i + 1, i, E.tabs(block, base or self:indentOf(i)))
	table.insert(self.Log, "after " .. i)
end
function E:insertBefore(anchor, block, nth, base)
	local i = self:find(anchor, nth)
	self:splice(i, i - 1, E.tabs(block, base or self:indentOf(i)))
	table.insert(self.Log, "before " .. i)
end
function E:replace(first, last, block, nth, base)
	local i = self:find(first, nth)
	local j = self:findFrom(last, i)
	self:splice(i, j, E.tabs(block, base or self:indentOf(i)))
	table.insert(self.Log, string.format("replace %d-%d", i, j))
end
function E:replaceLine(anchor, block, nth, base)
	self:replace(anchor, anchor, block, nth, base)
end
function E:sub(old, new)
	local text = table.concat(self.Lines, "\n")
	local a, b = string.find(text, old, 1, true)
	assert(a ~= nil, string.format("%s: text %q not found", self.Path, old))
	assert(string.find(text, old, b + 1, true) == nil, string.format("%s: text %q found more than once", self.Path, old))
	text = string.sub(text, 1, a - 1) .. new .. string.sub(text, b + 1)
	self.Lines = string.split(text, "\n")
	table.insert(self.Log, "sub at byte " .. a)
end
function E:text()
	return table.concat(self.Lines, "\n")
end
function E:save()
	local out = self:text()
	local compiled, problem = loadstring(out, "=" .. self.Inst.Name)
	if compiled == nil then
		return "REFUSED " .. self.Path .. ": does not compile: " .. tostring(problem)
	end
	local full = self.Inst:GetFullName()
	local draft = findDraft(full)
	if draft == nil then
		draft = Instance.new("StringValue")
		draft.Name = self.Inst.Name
		draft.Archivable = false
		draft:SetAttribute("Path", full)
		draft.Parent = folder("HudAuditDrafts")
	end
	draft.Value = out
	draft:SetAttribute("Base", self.Live)
	draft:SetAttribute("Sum", sum(out))
	return string.format("DRAFT %s %d -> %d (%d B) [%s]", self.Path, self.Live, sum(out), #out, table.concat(self.Log, ", "))
end

-- rollback copies (Archivable): the FIRST before of each script stays
local function rollbackFolder()
	-- (lead, 2026-11-12) one batch folder for the whole audit: ServerStorage.AuditRollback.<Session> (Archivable)
	local batch = game.ServerStorage:FindFirstChild("AuditRollback")
	if batch == nil then
		batch = Instance.new("Folder")
		batch.Name = "AuditRollback"
		batch.Archivable = true
		batch.Parent = game.ServerStorage
	end
	local f = batch:FindFirstChild("Hud")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "Hud"
		f.Archivable = true
		f:SetAttribute("Note", "audit-hud-ui (2026-11-12): exact before-copies of every script it changed; restore with reference/audit_cleanup/audit-hud-ui/rollback.lua")
		f.Parent = batch
	end
	return f
end
H.recordBefore = function(inst, beforeSource)
	local full = inst:GetFullName()
	for _, c in rollbackFolder():GetChildren() do
		if c:GetAttribute("Path") == full then
			return c
		end
	end
	local m = Instance.new("ModuleScript")
	m.Name = inst.Name .. "_before"
	m.Archivable = true
	m.Source = beforeSource
	m:SetAttribute("Path", full)
	m:SetAttribute("BeforeSum", sum(beforeSource))
	m.Parent = rollbackFolder()
	return m
end
H.recordAfter = function(inst)
	local full = inst:GetFullName()
	for _, c in rollbackFolder():GetChildren() do
		if c:GetAttribute("Path") == full then
			c:SetAttribute("AfterSum", sum(inst.Source))
		end
	end
end
-- pushes the edited text live: checksum gate again, compile check, rollback copy first
function E:commit()
	local out = self:text()
	local compiled, problem = loadstring(out, "=" .. self.Inst.Name)
	if compiled == nil then
		return "REFUSED " .. self.Path .. ": does not compile: " .. tostring(problem)
	end
	local before = self.Inst.Source
	if sum(before) ~= self.Live then
		return string.format("REFUSED %s: live checksum moved %d -> %d since open", self.Path, self.Live, sum(before))
	end
	H.recordBefore(self.Inst, before)
	game:GetService("ScriptEditorService"):UpdateSourceAsync(self.Inst, function()
		return out
	end)
	H.recordAfter(self.Inst)
	local now = sum(self.Inst.Source)
	return string.format("LIVE %s %d -> %d (%d B)%s [%s]", self.Path, self.Live, now, #out, if now == sum(out) then "" else " MISMATCH", table.concat(self.Log, ", "))
end
-- lands a stored draft (gated on the draft's Base = live)
H.land = function(path)
	local inst = resolve(path)
	assert(inst ~= nil, "no script at " .. path)
	local draft = findDraft(inst:GetFullName())
	assert(draft ~= nil, "no draft for " .. path)
	local before = inst.Source
	local live = sum(before)
	if live ~= draft:GetAttribute("Base") then
		return string.format("REFUSED %s: live %d, draft base %d", path, live, draft:GetAttribute("Base"))
	end
	local out = draft.Value
	assert(loadstring(out, "=" .. inst.Name) ~= nil, "draft does not compile")
	H.recordBefore(inst, before)
	game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function()
		return out
	end)
	H.recordAfter(inst)
	local now = sum(inst.Source)
	draft:Destroy()
	return string.format("LIVE %s %d -> %d%s", path, live, now, if now == sum(out) then "" else " MISMATCH")
end
H.E = E

-- FreshRequire with drafts (reference/tps_polish/tools/studio_draft_loader.lua), drafts found by their Path attribute
H.loader = function(useDrafts)
	local base = getfenv(1)
	local byPath = {}
	if useDrafts then
		for _, d in folder("HudAuditDrafts"):GetChildren() do
			local p = d:GetAttribute("Path")
			if p ~= nil then
				byPath[p] = d
			end
		end
	end
	local self = { _cache = {}, Used = {} }
	function self:Require(module)
		local cached = self._cache[module]
		if cached ~= nil then
			return cached.value
		end
		local name = module:GetFullName()
		local draft = byPath[name]
		if draft ~= nil then
			table.insert(self.Used, name)
		end
		local chunk, problem = loadstring(if draft ~= nil then draft.Value else module.Source, "=" .. name)
		if chunk == nil then
			error("compile " .. name .. ": " .. tostring(problem), 0)
		end
		local loader = self
		setfenv(chunk, setmetatable({
			script = module,
			require = function(target)
				if typeof(target) == "Instance" and target:IsA("ModuleScript") then
					return loader:Require(target)
				end
				return require(target)
			end,
		}, { __index = base }))
		local ok, result = xpcall(chunk, debug.traceback)
		if not ok then
			error("run " .. name .. ":\n" .. tostring(result), 0)
		end
		self._cache[module] = { value = result }
		return result
	end
	return self
end

-- filtered spec runs in task.spawn; summary + failures in ServerStorage.DevTools attribute `key`
H.run = function(filters, key, useDrafts)
	local DevTools = game.ServerStorage.DevTools
	DevTools:SetAttribute(key, "running")
	task.spawn(function()
		local lines = {}
		for _, filter in filters do
			local started = os.clock()
			local ok, result = pcall(function()
				local loader
				if useDrafts then
					loader = H.loader(true)
				else
					loader = loadstring(DevTools.FreshRequire.Source)().new()
				end
				local run = loader:Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
				return { run, if useDrafts then #loader.Used else 0 }
			end)
			if not ok then
				table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(result), 1, 700))
			else
				local run, used = result[1], result[2]
				local report = tostring(run.Report)
				local firstLine = string.match(report, "^[^\n]*") or ""
				table.insert(lines, string.format("%s: %s (%.1f s%s)", filter, firstLine, os.clock() - started, if useDrafts then ", " .. used .. " drafts" else ""))
				local failures = run.Failures
				if type(failures) == "table" then
					for index, failure in failures do
						if index > 15 then
							table.insert(lines, "  ... " .. (#failures - 15) .. " more")
							break
						end
						local text = if type(failure) == "table" then (tostring(failure.Name or failure.Path or failure.Test or "") .. " :: " .. tostring(failure.Message or failure.Error or "")) else tostring(failure)
						table.insert(lines, "  FAIL " .. string.sub(string.gsub(text, "\n", " | "), 1, 500))
					end
				end
			end
			DevTools:SetAttribute(key, "running\n" .. table.concat(lines, "\n"))
			task.wait()
		end
		DevTools:SetAttribute(key, table.concat(lines, "\n"))
	end)
	return "started " .. key
end
-- writes (creates or replaces) ServerStorage.Tests.Audit.Hud.<name> (Archivable), compile-checked
H.writeSpec = function(name, src)
	assert(loadstring(src) ~= nil, "spec does not compile: " .. name)
	local function folderIn(parent, folderName)
		local found = parent:FindFirstChild(folderName)
		if found == nil then
			found = Instance.new("Folder")
			found.Name = folderName
			found.Archivable = true
			found.Parent = parent
		end
		return found
	end
	local hud = folderIn(folderIn(game.ServerStorage.Tests, "Audit"), "Hud")
	local spec = hud:FindFirstChild(name)
	if spec == nil then
		spec = Instance.new("ModuleScript")
		spec.Name = name
		spec.Archivable = true
		spec.Parent = hud
	end
	spec.Source = src
	return string.format("SPEC %s %d B %d", name, #src, sum(src))
end
-- exact single-match replace inside an existing spec (names with dots: X.spec), compile-checked
H.editSpec = function(path, old, new)
	local spec = resolve(path)
	assert(spec ~= nil and spec:IsA("ModuleScript"), "no spec at " .. path)
	local src = spec.Source
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "text not found in " .. path)
	assert(string.find(src, old, b + 1, true) == nil, "text found twice in " .. path)
	local out = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
	assert(loadstring(out) ~= nil, "edited spec does not compile: " .. path)
	local before = sum(src)
	spec.Source = out
	return string.format("SPEC EDIT %s %d -> %d", path, before, sum(out))
end
_G.HudAudit = H
return "HudAudit installed"
