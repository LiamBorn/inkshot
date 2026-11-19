-- Copies every script in the open place to this Mac (read-only: nothing in the place changes).
-- Run in Studio (Edit) through the Studio MCP execute_luau while serve.py is listening:
--   python3 -I tools/studio-export/serve.py 8897 <dumpDir>
-- Studio must allow 127.0.0.1:8897 (Assistant Settings > MCP Permissions > Connect to the internet).
-- Then: python3 -I tools/studio-export/unpack.py <dumpDir> studio
-- Posts: tree.json (one row per script: path segments, class, run context, enabled, bytes) and
-- sources_<k>.bin ("<index> <bytes>\n<source>\n" records, ~1.5 MB per post). No hashing in Luau:
-- a per-byte checksum over 34 MB froze Studio on 2026-11-19.
local Http = game:GetService("HttpService")
local URL = "http://127.0.0.1:8897/save?dir=" .. (DUMP_TAG or "live") .. "&name="

local rows, scripts = {}, {}
for _, service in game:GetChildren() do
	if service.ClassName ~= "CoreGui" then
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
end

local buf, size, part, total = {}, 0, 0, 0
local function flush()
	if #buf == 0 then
		return
	end
	part += 1
	local body = table.concat(buf)
	local reply = Http:PostAsync(URL .. "sources_" .. part .. ".bin", body, Enum.HttpContentType.TextPlain)
	assert(reply == "ok " .. #body, "post " .. part .. ": " .. tostring(reply))
	buf, size = {}, 0
end
for i, s in scripts do
	local segs, p = {}, s
	while p and p ~= game do
		table.insert(segs, 1, p.Name)
		p = p.Parent
	end
	local ok, src = pcall(function()
		return (s :: any).Source
	end)
	src = if ok and type(src) == "string" then src else ""
	local row = { i = i, segs = segs, cls = s.ClassName, n = #src }
	if s:IsA("BaseScript") then
		row.rc = s.RunContext.Name
		row.on = s.Enabled
	end
	rows[i] = row
	buf[#buf + 1] = i .. " " .. #src .. "\n" .. src .. "\n"
	size += #src
	total += #src
	if size > 1500000 then
		flush()
	end
end
flush()
local tree = Http:JSONEncode(rows)
local reply = Http:PostAsync(URL .. "tree.json", tree, Enum.HttpContentType.TextPlain)
assert(reply == "ok " .. #tree, "tree: " .. tostring(reply))
return string.format("scripts %d, source bytes %d, posts %d", #scripts, total, part)
