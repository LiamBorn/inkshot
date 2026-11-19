-- HUD cleanup: read-only dump of the live place for the require graph (tools/require_graph.py).
-- (strip stage 3; stages 5+: TAG live1029, 2026-10-29) TAG stage3, posts under 1 MB (sources ~0.8 MB, the tree in .part<k> chunks); also runs in a Play
-- session's Server datamodel (its sources are the Edit place's at Play start).
-- Posts to tools/serve.py (port 8897, root build/cleanup):
--   dump/<TAG>/tree.json  rows {id, cls, name, parent, attrs?, n?, src?} for every script, its ancestors, StarterGui.UI's
--                         children and their children (attributes + descendant counts)
--   dump/<TAG>/sources_<k>.bin  "<id> <bytes>\n<source>\n" records (split into ~1.5 MB posts)
-- Nothing in the place is changed.
local Http = game:GetService("HttpService")
local PORT, TAG = 8897, "live1029"
local URL = "http://127.0.0.1:" .. PORT .. "/save?dir=dump/" .. TAG .. "&name="

local ids, rows, rowById, nextId = {}, {}, {}, 0
local function attrsOf(inst)
	local out, any = {}, false
	for k, v in inst:GetAttributes() do
		local t = typeof(v)
		if t == "string" or t == "number" or t == "boolean" then
			out[k] = v
		else
			out[k] = t .. ":" .. tostring(v)
		end
		any = true
	end
	return if any then out else nil
end
local function idOf(inst, withAttrs)
	local id = ids[inst]
	if id then
		return id
	end
	local parent = inst.Parent
	local pid = nil
	if parent ~= nil and parent ~= game then
		pid = idOf(parent, false)
	end
	nextId += 1
	id = nextId
	ids[inst] = id
	local row = { id = id, cls = inst.ClassName, name = inst.Name, parent = pid }
	if withAttrs then
		row.attrs = attrsOf(inst)
	end
	rows[#rows + 1] = row
	rowById[id] = row
	return id
end

local scripts = {}
for _, service in game:GetChildren() do
	local ok, list = pcall(function()
		return service:GetDescendants()
	end)
	if ok then
		for _, d in list do
			if d:IsA("LuaSourceContainer") then
				scripts[#scripts + 1] = d
			end
		end
	end
end
for _, s in scripts do
	idOf(s, true)
end
-- UI templates: every ScreenGui / Folder under StarterGui.UI and under Drafts (+ the backup folders' children)
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
local function addKids(holder)
	for _, k in holder:GetChildren() do
		local row = rowById[idOf(k, true)]
		row.n = #k:GetDescendants()
		row.attrs = attrsOf(k)
	end
end
if ui then
	addKids(ui)
	local drafts = ui:FindFirstChild("Drafts")
	if drafts then
		addKids(drafts)
		for _, k in drafts:GetChildren() do
			if k:IsA("Folder") then
				addKids(k)
			end
		end
	end
	local live = ui:FindFirstChild("GameplayHUDScreen")
	if live then
		addKids(live)
		local screen = live:FindFirstChild("Screen")
		if screen then
			addKids(screen)
		end
	end
end

-- sources, length-prefixed, in ~1.5 MB posts
local posts, buf, size, part = {}, {}, 0, 0
local function flush()
	if #buf == 0 then
		return
	end
	part += 1
	local body = table.concat(buf)
	local reply = Http:PostAsync(URL .. "sources_" .. part .. ".bin", body, Enum.HttpContentType.TextPlain)
	assert(reply == "ok " .. #body, "post " .. part .. ": " .. tostring(reply))
	posts[#posts + 1] = #body
	buf, size = {}, 0
	task.wait()
end
local total = 0
for _, s in scripts do
	local src = (s :: any).Source
	local id = ids[s]
	rowById[id].src = #src
	if size + #src > 800000 then
		flush()
	end
	buf[#buf + 1] = id .. " " .. #src .. "\n" .. src .. "\n"
	size += #src
	total += #src
end
flush()
local tree = Http:JSONEncode(rows)
for i = 1, #tree, 800000 do
	local piece = string.sub(tree, i, i + 799999)
	local reply = Http:PostAsync(URL .. "tree.json.part" .. (i // 800000 + 1), piece, Enum.HttpContentType.TextPlain)
	assert(reply == "ok " .. #piece, "tree: " .. tostring(reply))
end
return string.format("scripts %d, rows %d, source bytes %d, posts %d, tree %d", #scripts, #rows, total, #posts, #tree)
