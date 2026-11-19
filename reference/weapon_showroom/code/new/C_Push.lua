--!nocheck
-- C_Push — weapon showroom stream C (2026-10-08): pushes sources from the lead's bridge (127.0.0.1:8831) into Studio.
-- push({ { File = "C_X.lua", Path = "StarterPlayer.StarterPlayerScripts...X", Before = <checksum or nil = new> } })
-- Every source is compiled first; a script whose current source does not have the expected checksum is skipped.
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function find(path: string): Instance?
	local current: Instance? = game
	for part in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(part) else nil
	end
	return current
end

local function parentOf(path: string): (Instance?, string)
	local parts = string.split(path, ".")
	local name = table.remove(parts)
	return find(table.concat(parts, ".")), name :: string
end

return function(items: { any }): string
	local out = {}
	local sources = {}
	for _, item in items do
		local source = HttpService:GetAsync("http://127.0.0.1:8831/" .. item.File, true)
		local chunk, err = loadstring(source, "=" .. item.File)
		if chunk == nil then
			error(item.File .. " does not compile: " .. tostring(err), 0)
		end
		sources[item] = source
	end
	local recording = ChangeHistoryService:TryBeginRecording("Weapon showroom C: push scripts")
	local ok, err = pcall(function()
		for _, item in items do
			local source = sources[item]
			local target = find(item.Path)
			if item.Before == nil then
				if target ~= nil then
					if checksum(target.Source) == checksum(source) then
						table.insert(out, item.Path .. ": already current " .. checksum(source))
						continue
					end
					if item.Replace ~= checksum(target.Source) then
						table.insert(out, item.Path .. ": EXISTS with " .. checksum(target.Source) .. " (skipped)")
						continue
					end
					ScriptEditorService:UpdateSourceAsync(target, function()
						return source
					end)
					table.insert(out, item.Path .. ": replaced -> " .. checksum(source))
					continue
				end
				local parent, name = parentOf(item.Path)
				assert(parent ~= nil, "no parent for " .. item.Path)
				local script = Instance.new(item.Class or "ModuleScript")
				script.Name = name
				script.Source = source
				script.Parent = parent
				table.insert(out, item.Path .. ": created " .. checksum(source))
			else
				assert(target ~= nil, "missing " .. item.Path)
				local current = checksum(target.Source)
				if current == checksum(source) then
					table.insert(out, item.Path .. ": already current " .. current)
				elseif current ~= item.Before then
					table.insert(out, item.Path .. ": CHANGED in Studio (" .. current .. " ~= " .. item.Before .. "), skipped")
				else
					ScriptEditorService:UpdateSourceAsync(target, function()
						return source
					end)
					table.insert(out, item.Path .. ": " .. current .. " -> " .. checksum(target.Source))
				end
			end
		end
	end)
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		error(err, 0)
	end
	return table.concat(out, "\n")
end
