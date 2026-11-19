-- (2026-11-11, third-person polish; reference/tps_polish/build) Anchor-based edits on a script's live Source, stored as
-- a DRAFT (ServerStorage.DevTools.TpsDrafts.<path>, not saved with the place). Mirrors build/editlib.py: new code is
-- written with 4 spaces per indent level and turned into tabs; anchors are whole lines compared after trimming.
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
function E.open(path)
	local inst = E.resolve(path)
	assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "no script at " .. path)
	local src = inst.Source
	return setmetatable({ Path = path, Inst = inst, Live = sum(src), Lines = string.split(src, "\n") }, E)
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
end
function E:insertBefore(anchor, block, nth, base)
	local i = self:find(anchor, nth)
	self:splice(i, i - 1, E.tabs(block, base or self:indentOf(i)))
end
function E:replace(first, last, block, nth, base)
	local i = self:find(first, nth)
	local j = self:findFrom(last, i)
	self:splice(i, j, E.tabs(block, base or self:indentOf(i)))
end
function E:replaceLine(anchor, block, nth, base)
	self:replace(anchor, anchor, block, nth, base)
end
-- inserts after the first line matching `closing` that follows the (unique) line `firstAnchor`
function E:afterBlock(firstAnchor, closing, block, base)
	local i = self:find(firstAnchor)
	local j = self:findFrom(closing, i + 1)
	self:splice(j + 1, j, E.tabs(block, base))
end
function E:text()
	return table.concat(self.Lines, "\n")
end
-- Stores the draft. `expect` (optional) = the checksum the local build has for this script's after-file.
function E:save(expect)
	local out = self:text()
	local compiled, problem = loadstring(out, "=" .. self.Inst.Name)
	if compiled == nil then
		return "REFUSED " .. self.Path .. ": does not compile: " .. tostring(problem)
	end
	local folder = game.ServerStorage.DevTools:FindFirstChild("TpsDrafts")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "TpsDrafts"
		folder.Archivable = false
		folder.Parent = game.ServerStorage.DevTools
	end
	local draft = folder:FindFirstChild(self.Path)
	if draft == nil then
		draft = Instance.new("StringValue")
		draft.Name = self.Path
		draft.Archivable = false
		draft.Parent = folder
	end
	draft.Value = out
	draft:SetAttribute("Base", self.Live)
	draft:SetAttribute("Sum", sum(out))
	local note = ""
	if expect ~= nil then
		note = if sum(out) == expect then " = the local build" else string.format(" DIFFERS from the local build (%d)", expect)
	end
	return string.format("DRAFT %s %d -> %d (%d B)%s", self.Path, self.Live, sum(out), #out, note)
end
return E
