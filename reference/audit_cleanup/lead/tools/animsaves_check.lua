-- Read only (Edit). The plan's "check first" row for ServerStorage.RBX_ANIMSAVES: is it the only source of the squid
-- animation? Lists the saved KeyframeSequences, every Animation whose path or name mentions squid (with its
-- AnimationId), and every script line that names RBX_ANIMSAVES, KeyframeSequenceProvider or a squid animation id.
-- Run under the lead's .studio_lock (it reads every script's Source; it yields every 50 scripts).
local out = {}
local function add(s) table.insert(out, s) end

local saves = game:GetService("ServerStorage"):FindFirstChild("RBX_ANIMSAVES")
if not saves then
	add("RBX_ANIMSAVES: not found")
else
	local n = 0
	for _, d in saves:GetDescendants() do
		if d:IsA("KeyframeSequence") then
			n += 1
			if n <= 60 then add("save: " .. d:GetFullName() .. " (" .. #d:GetChildren() .. " keyframes)") end
		end
	end
	add(("RBX_ANIMSAVES: %d KeyframeSequences, %d descendants"):format(n, #saves:GetDescendants()))
end

local ids = {}
for _, d in game:GetDescendants() do
	if d:IsA("Animation") then
		local path = d:GetFullName()
		if path:lower():find("squid") then
			add("anim: " .. path .. " = " .. tostring(d.AnimationId))
			ids[d.AnimationId] = true
		end
	end
end

local scanned = 0
for _, d in game:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		scanned += 1
		local ok, src = pcall(function() return d.Source end)
		if ok and src then
			local i = 0
			for line in src:gmatch("[^\n]+") do
				i += 1
				local low = line:lower()
				if low:find("rbx_animsaves") or low:find("keyframesequenceprovider")
					or (low:find("squid") and (low:find("anim") or low:find("rbxassetid"))) then
					add(("src: %s:%d %s"):format(d:GetFullName(), i, line:gsub("^%s+", ""):sub(1, 160)))
				end
			end
		end
		if scanned % 50 == 0 then task.wait() end
	end
end
add("scripts scanned: " .. scanned)
return table.concat(out, "\n")
