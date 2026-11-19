-- paste after verify_rows.lua: compares each session's after/ copy with the live script
local function sum(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then found = child i = j + 1 break end
		end
		if found == nil then return nil end
		cur = found
	end
	return cur
end
local counts = { LIVE = 0, ["NOT PUSHED"] = 0, OTHER = 0, MISSING = 0 }
local notes = {}
for _, r in ROWS do
	local sess, path, after, before = r[1], r[2], r[3], r[4]
	local inst = resolve(path)
	local status
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		status = "MISSING"
	else
		local live = sum((inst :: any).Source)
		status = if live == after then "LIVE" elseif before ~= nil and live == before then "NOT PUSHED" else "OTHER"
		if status == "OTHER" then table.insert(notes, string.format("OTHER %s %s live=%d after=%d before=%s", sess, path, live, after, tostring(before))) end
	end
	counts[status] += 1
	if status == "NOT PUSHED" or status == "MISSING" then table.insert(notes, status .. " " .. sess .. " " .. path) end
end
return string.format("LIVE %d, NOT PUSHED %d, OTHER %d, MISSING %d\n", counts.LIVE, counts["NOT PUSHED"], counts.OTHER, counts.MISSING) .. table.concat(notes, "\n")
