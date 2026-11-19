--[[
	push.lua (HUD redesign, 2026-10-11) — pushes local sources into Studio with checksum guards.
	Run inside an Edit-mode execute_luau:
	  local run = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8872/../tools/push.lua"))()
	  return run("http://127.0.0.1:8872/push_manifest.json", true)   -- true = dry run (report only)
	The manifest is a JSON list of entries:
	  { parent = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud", name = "HudMotion",
	    url = "http://127.0.0.1:8872/core/HudMotion.lua", expect = 1234 | "new", sum = 5678, class = "ModuleScript" }
	`parent` is walked by name from `game` (no dotted names in it); `name` may contain dots ("X.spec").
	An existing script is only overwritten when its current checksum equals `expect` (nobody changed it since the
	pull); the fetched source must match `sum`. "new" creates the script (it must not exist yet).
	Everything runs in one ChangeHistory recording, always finished (pcall).
]]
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

local function resolve(path: string): Instance?
	local node: Instance? = game
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

return function(manifestUrl: string, dryRun: boolean): string
	local entries = HttpService:JSONDecode(HttpService:GetAsync(manifestUrl, true))
	local report = {}
	local plan = {}
	-- 1. check everything first; push nothing if any entry fails
	for _, e in entries do
		local parent = resolve(e.parent)
		if parent == nil then
			table.insert(report, "FAIL no parent " .. e.parent)
			continue
		end
		local existing = parent:FindFirstChild(e.name)
		local src = HttpService:GetAsync(e.url, true)
		local sum = checksum(src)
		if sum ~= e.sum then
			table.insert(report, string.format("FAIL %s: fetched %d, manifest says %d", e.name, sum, e.sum))
			continue
		end
		if e.expect == "new" then
			if existing ~= nil then
				table.insert(report, "FAIL " .. e.name .. " already exists (expected new)")
				continue
			end
		else
			if existing == nil or not existing:IsA("LuaSourceContainer") then
				table.insert(report, "FAIL " .. e.name .. " missing")
				continue
			end
			local current = checksum((existing :: any).Source)
			if current ~= e.expect then
				table.insert(report, string.format("FAIL %s changed in Studio: now %d, expected %d", e.name, current, e.expect))
				continue
			end
		end
		table.insert(plan, { entry = e, parent = parent, existing = existing, src = src })
	end
	if #report > 0 then
		return "NOT PUSHED\n" .. table.concat(report, "\n")
	end
	if dryRun then
		local lines = {}
		for _, p in plan do
			table.insert(lines, string.format("ok %s %s -> %d", p.entry.name, tostring(p.entry.expect), p.entry.sum))
		end
		return "DRY RUN, all checks pass\n" .. table.concat(lines, "\n")
	end
	-- 2. push
	local recording = ChangeHistoryService:TryBeginRecording("WeaponsBuildPush")
	local ok, err = pcall(function()
		for _, p in plan do
			local target = p.existing
			if target == nil then
				target = Instance.new(p.entry.class or "ModuleScript")
				target.Name = p.entry.name
				target.Parent = p.parent
			end
			ScriptEditorService:UpdateSourceAsync(target, function()
				return p.src
			end)
			local after = checksum((target :: any).Source)
			table.insert(report, string.format("pushed %s %s -> %d (%s)", p.entry.name, tostring(p.entry.expect), after, if after == p.entry.sum then "ok" else "MISMATCH"))
		end
	end)
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		table.insert(report, "ERROR " .. tostring(err))
	end
	return table.concat(report, "\n")
end
