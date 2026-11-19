-- C2 push helper: updates look modules from http://127.0.0.1:8865/src/Looks/<id>.lua, guarded by the expected checksums
-- (checksums.json, written by the last push). Returns lines "<id> <old> -> <new>" and the new checksums as JSON.
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local base = "http://127.0.0.1:8865/"
local function checksum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
return function(ids)
	local expected = Http:JSONDecode(Http:GetAsync(base .. "checksums.json?n=" .. os.clock(), true))
	local Looks = game.StarterPlayer.StarterPlayerScripts.Client.UI.Titles.Looks
	local out, now = {}, {}
	for id, v in expected do
		now[id] = v
	end
	for _, id in ids do
		local m = Looks:FindFirstChild(id)
		local src = Http:GetAsync(base .. "src/Looks/" .. id .. ".lua?n=" .. os.clock(), true)
		local f, err = loadstring(src)
		if not f then
			table.insert(out, "SYNTAX " .. id .. " " .. tostring(err))
			continue
		end
		local before = checksum(m.Source)
		if before ~= expected[id] then
			table.insert(out, "SKIP (changed by someone else) " .. id .. " live=" .. before .. " expected=" .. tostring(expected[id]))
			continue
		end
		if m.Source == src then
			table.insert(out, "same " .. id)
			continue
		end
		SES:UpdateSourceAsync(m, function()
			return src
		end)
		now[id] = checksum(m.Source)
		table.insert(out, id .. " " .. before .. " -> " .. now[id])
	end
	table.insert(out, "JSON " .. Http:JSONEncode(now))
	return table.concat(out, "\n")
end
