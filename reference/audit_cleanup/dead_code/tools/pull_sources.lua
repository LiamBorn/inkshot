-- Dead code scan (round 8 B), call 2 of 2: READ-ONLY pull of the scripts whose live checksum has no local copy.
-- tools/make_pull.py fills WANT with those checksums. Prints every matching script in escaped chunks (the
-- lead/tools/pull_rollbacks.lua format), file key "s<sum>_<bytes>".
-- Rebuild: python3 reference/tps_polish/tools/unpull.py AUDDS1 <outdir>   (checks bytes + checksum of every file)
-- Nothing in the place is changed. Progress / result in ServerStorage attribute DeadCodePull.
local SS = game:GetService("ServerStorage")
local TAG = "AUDDS1"
local WANT = {} -- __WANT__
local want = {}
for _, s in WANT do want[s] = true end
SS:SetAttribute("DeadCodePull", "running " .. os.date("!%H:%M:%S"))
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	s = string.gsub(s, "[^ -~]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	return s
end
task.spawn(function()
	local ok, err = pcall(function()
		local lines, id, pulled, bytes, seenSum = 0, 0, 0, 0, {}
		local function tick()
			lines += 1
			if lines % 50 == 0 then task.wait() end
		end
		local scripts = {}
		for _, service in game:GetChildren() do
			local okD, list = pcall(function() return service:GetDescendants() end)
			if okD then
				for _, d in list do
					if d:IsA("LuaSourceContainer") then table.insert(scripts, d) end
				end
			end
		end
		for i, d in scripts do
			local src = (d :: any).Source
			local h = 0
			for j = 1, #src do
				h = (h * 31 + string.byte(src, j)) % 4294967296
			end
			if want[h] and not seenSum[h] then
				seenSum[h] = true
				local chunks, cur = {}, ""
				for at = 1, #src, 64 do
					local piece = esc(string.sub(src, at, at + 63))
					if #cur + #piece > 840 then
						table.insert(chunks, cur)
						cur = ""
					end
					cur ..= piece
				end
				if cur ~= "" or #chunks == 0 then table.insert(chunks, cur) end
				id += 1
				pulled += 1
				bytes += #src
				print(string.format("[%s] B %d %d %d %d s%d_%d", TAG, id, #chunks, #src, h, h, #src))
				for k, c in chunks do
					print(string.format("[%s] C %d %d %s|", TAG, id, k, c))
					tick()
				end
			end
			if i % 25 == 0 then task.wait() end
		end
		SS:SetAttribute("DeadCodePull", string.format("done %s: %d scripts scanned, %d pulled, %d bytes, %d lines",
			os.date("!%H:%M:%S"), #scripts, pulled, bytes, lines))
	end)
	if not ok then SS:SetAttribute("DeadCodePull", "error: " .. tostring(err)) end
end)
return "started"
