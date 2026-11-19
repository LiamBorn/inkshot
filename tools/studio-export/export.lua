-- Copies every script in the open place to this Mac (read-only: nothing in the place changes).
-- Run in Studio (Edit) through the Studio MCP execute_luau while serve.py is listening:
--   python3 -I tools/studio-export/serve.py 8897 <dumpDir>
-- Studio must allow 127.0.0.1:8897 (Assistant Settings > MCP Permissions > Connect to the internet).
-- Then: python3 -I tools/studio-export/unpack.py <dumpDir> studio
-- Posts: tree_<k>.json (one row per script: path segments, class, run context, enabled, bytes) and
-- stream_<k>.bin ("<index> <bytes>\n<source>\n" records, one stream cut into 900 KB slices). No hashing in Luau:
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

local recs, total = {}, 0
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
	recs[#recs + 1] = i .. " " .. #src .. "\n" .. src .. "\n"
	total += #src
end
-- Studio refuses posts over 1024 KB, so the stream (and tree.json) go out in 900 KB slices.
local PIECE = 900000
local function send(prefix, ext, data)
	local k = 0
	for at = 1, #data, PIECE do
		k += 1
		local body = string.sub(data, at, at + PIECE - 1)
		local reply = Http:PostAsync(URL .. prefix .. k .. ext, body, Enum.HttpContentType.TextPlain)
		assert(reply == "ok " .. #body, prefix .. k .. ": " .. tostring(reply))
	end
	return k
end
local parts = send("stream_", ".bin", table.concat(recs))
recs = nil
send("tree_", ".json", Http:JSONEncode(rows))
return string.format("scripts %d, source bytes %d, posts %d", #scripts, total, parts)
