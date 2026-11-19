-- Lead check (2026-11-02): which instances reference the asset ids seen in the playtest logs
-- ("rbxassetid://81504106 Request asset was not found" on returns from a trip, reported by the LobbyHUD lead;
-- "ContentId 203785492" asset-type warnings at load). Read-only: scans Edit-mode containers, changes nothing.
local IDS = { "81504106", "203785492" }
local PROPS = { "Image", "Texture", "TextureId", "MeshId", "SoundId", "AnimationId", "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "Graphic", "ColorMap", "Face", "LinkedSource", "Value" }
local roots = { game:GetService("StarterGui"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer"), game:GetService("ServerStorage"), game:GetService("Workspace"), game:GetService("Lighting"), game:GetService("SoundService"), game:GetService("ReplicatedFirst"), game:GetService("ServerScriptService") }
local hits = {}
local scanned = 0
for _, root in roots do
	for i, d in root:GetDescendants() do
		scanned += 1
		for _, prop in PROPS do
			local ok, v = pcall(function() return (d :: any)[prop] end)
			if ok and type(v) == "string" then
				for _, id in IDS do
					if string.find(v, id, 1, true) then
						table.insert(hits, id .. "  " .. d:GetFullName() .. "." .. prop)
					end
				end
			end
		end
		for name, v in d:GetAttributes() do
			if type(v) == "string" then
				for _, id in IDS do
					if string.find(v, id, 1, true) then
						table.insert(hits, id .. "  " .. d:GetFullName() .. " @" .. name)
					end
				end
			end
		end
		if d:IsA("LuaSourceContainer") then
			local ok, src = pcall(function() return (d :: any).Source end)
			if ok and type(src) == "string" then
				for _, id in IDS do
					if string.find(src, id, 1, true) then
						table.insert(hits, id .. "  " .. d:GetFullName() .. " (source)")
					end
				end
			end
		end
		if i % 4000 == 0 then
			task.wait()
		end
	end
end
return string.format("scanned %d instances; %d hits\n%s", scanned, #hits, table.concat(hits, "\n"))
