--!nocheck
-- Helper B push tool (Edit mode): loadstring(src)(list) where list = { { Path = "a.b.c", File = "x.lua", Before = cs,
-- Len = n, Cs = cs } }. Each script is updated only when its live checksum still equals Before (else skipped and
-- reported); the file is fetched from http://127.0.0.1:8822 and checked against Len / Cs before and after.
local list = ...
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local function cs(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function find(path)
	local current = game
	for name in string.gmatch(path, "[^/]+") do
		current = current and current:FindFirstChild(name)
	end
	return current
end
local out = {}
for _, item in list do
	local script = find(item.Path)
	if script == nil then
		table.insert(out, item.Path .. ": MISSING")
		continue
	end
	local live = cs(script.Source)
	if live ~= item.Before then
		table.insert(out, item.Path .. ": SKIPPED, live checksum " .. live .. " ~= " .. item.Before)
		continue
	end
	local src = HttpService:GetAsync("http://127.0.0.1:8822/" .. item.File .. "?x=" .. tostring(os.clock()))
	if #src ~= item.Len or cs(src) ~= item.Cs then
		table.insert(out, item.Path .. ": download mismatch " .. #src .. " " .. cs(src))
		continue
	end
	local rec = CHS:TryBeginRecording("Match end helper B: update " .. script.Name)
	local ok, err = pcall(function()
		SES:UpdateSourceAsync(script, function()
			return src
		end)
	end)
	if rec then
		CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		table.insert(out, item.Path .. ": ERROR " .. tostring(err))
	else
		table.insert(out, item.Path .. ": pushed len=" .. #script.Source .. " cs=" .. cs(script.Source))
	end
end
return table.concat(out, "\n")
