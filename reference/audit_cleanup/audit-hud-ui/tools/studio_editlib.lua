-- (2026-11-12, audit-hud-ui) Anchor-based edits on a script's live Source, adapted from reference/tps_polish/tools/
-- studio_editlib.lua. Paste once per Studio session: it installs itself as _G.HudAudit.E (and keeps a copy of its own
-- text in ServerStorage.DevTools.HudAuditTools, non-Archivable). New code is written with 4 spaces per indent level and
-- turned into tabs; anchors are whole lines compared after trimming. Every edit is checked: the live checksum must be
-- the expected one, every anchor must match exactly once, and the result must compile before anything is stored.
--   local e = E.open(path, expectedSum)   e:replace(first, last, block)   e:insertAfter(anchor, block)
--   e:insertBefore(anchor, block)   e:replaceLine(anchor, block)   e:sub(old, new) (plain, single match, no tabs)
--   e:save() -> a DRAFT in ServerStorage.DevTools.HudAuditDrafts (specs can run against it: HudAuditSpecRun)
--   e:commit() -> ScriptEditorService:UpdateSourceAsync on the live script (gated on the checksum again)
local E = {}
E.__index = E
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
E.sum = sum
local function trim(s)
	return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end
function E.resolve(path)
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
	local inst = E.resolve(path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script at " .. path)
	local src = inst.Source
	local live = sum(src)
	assert(expect == nil or live == expect, string.format("%s: live checksum %d, expected %d (a peer changed it? re-read)", path, live, expect or -1))
	return setmetatable({ Path = path, Inst = inst, Live = live, Lines = string.split(src, "\n"), Log = {} }, E)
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
-- Plain single-match replace on the whole text (old/new must not depend on leading tabs).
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
-- Stores the draft (not the live script).
function E:save()
	local out = self:text()
	local compiled, problem = loadstring(out, "=" .. self.Inst.Name)
	if compiled == nil then
		return "REFUSED " .. self.Path .. ": does not compile: " .. tostring(problem)
	end
	local drafts = folder("HudAuditDrafts")
	local draft = drafts:FindFirstChild(self.Inst:GetFullName())
	if draft == nil then
		draft = Instance.new("StringValue")
		draft.Name = self.Inst:GetFullName()
		draft.Archivable = false
		draft.Parent = drafts
	end
	draft.Value = out
	draft:SetAttribute("Base", self.Live)
	draft:SetAttribute("Sum", sum(out))
	return string.format("DRAFT %s %d -> %d (%d B) [%s]", self.Path, self.Live, sum(out), #out, table.concat(self.Log, ", "))
end
-- Pushes the edited text to the live script (checksum gate again, compile check first).
function E:commit()
	local out = self:text()
	local compiled, problem = loadstring(out, "=" .. self.Inst.Name)
	if compiled == nil then
		return "REFUSED " .. self.Path .. ": does not compile: " .. tostring(problem)
	end
	local live = sum(self.Inst.Source)
	if live ~= self.Live then
		return string.format("REFUSED %s: live checksum moved %d -> %d since open", self.Path, self.Live, live)
	end
	game:GetService("ScriptEditorService"):UpdateSourceAsync(self.Inst, function()
		return out
	end)
	local now = sum(self.Inst.Source)
	return string.format("LIVE %s %d -> %d (%d B)%s [%s]", self.Path, self.Live, now, #out, if now == sum(out) then "" else " MISMATCH", table.concat(self.Log, ", "))
end
-- Pushes a stored draft to the live script (gated on the draft's Base checksum).
function E.commitDraft(path)
	local inst = E.resolve(path)
	assert(inst ~= nil, "no script at " .. path)
	local draft = folder("HudAuditDrafts"):FindFirstChild(inst:GetFullName())
	assert(draft ~= nil, "no draft for " .. path)
	local live = sum(inst.Source)
	if live ~= draft:GetAttribute("Base") then
		return string.format("REFUSED %s: live %d, draft base %d", path, live, draft:GetAttribute("Base"))
	end
	local out = draft.Value
	assert(loadstring(out, "=" .. inst.Name) ~= nil, "draft does not compile")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function()
		return out
	end)
	local now = sum(inst.Source)
	draft:Destroy()
	return string.format("LIVE %s %d -> %d%s", path, live, now, if now == sum(out) then "" else " MISMATCH")
end
_G.HudAudit = _G.HudAudit or {}
_G.HudAudit.E = E
return E
