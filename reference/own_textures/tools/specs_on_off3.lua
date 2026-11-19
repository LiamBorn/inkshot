-- own-textures follow-up: the specs that read ShotVfxConfig with the switch OFF (attribute false), then ON (true),
-- then back to false, all inside one Studio thread. Summary -> DevTools attribute "OwnTexSpecs4". Edit, under the lock.
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local target = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig
assert(sum(target.Source) == 2406282696, "ShotVfxConfig is not the five-image version: " .. sum(target.Source))
assert(target:GetAttribute("OwnTextures") == false, "OwnTextures attribute is " .. tostring(target:GetAttribute("OwnTextures")))
local FILTERS = { "Audit/Gameplay/OwnTextures", "AudioFX", "Characters/InspectShow", "Crates/CrateInk", "InputCamera/FpsViewModel", "InputCamera/ViewFeel", "SuperJump/Map/JumpMarkers" }
local devtools = game:GetService("ServerStorage").DevTools
devtools:SetAttribute("OwnTexSpecs4", "running")
task.spawn(function()
	local lines = {}
	local function run(state)
		for _, filter in FILTERS do
			local ok, r = pcall(function()
				local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
				return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = filter })
			end)
			if ok and type(r) == "table" then
				local first = string.split(tostring(r.Report or ""), "\n")[1]
				local fails = {}
				for k, f in r.Failures or {} do
					if k > 5 then break end
					table.insert(fails, string.sub(tostring(type(f) == "table" and (f.Name or f.name or f.Message or f.message) or f), 1, 180))
				end
				table.insert(lines, state .. " " .. filter .. ": " .. string.gsub(tostring(first), "^TESTS ", "") .. (if #fails > 0 then " | FAIL " .. table.concat(fails, " ; ") else ""))
			else
				table.insert(lines, state .. " " .. filter .. ": ERROR " .. tostring(r))
			end
			devtools:SetAttribute("OwnTexSpecs4", table.concat(lines, "\n"))
			task.wait()
		end
	end
	pcall(run, "OFF")
	target:SetAttribute("OwnTextures", true)
	pcall(run, "ON")
	target:SetAttribute("OwnTextures", false)
	table.insert(lines, "attribute after: " .. tostring(target:GetAttribute("OwnTextures")) .. " | source " .. sum(target.Source))
	devtools:SetAttribute("OwnTexSpecs4", table.concat(lines, "\n") .. "\nDONE")
end)
return "spec runs started (OFF then ON then false again)"
