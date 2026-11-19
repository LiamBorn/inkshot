--!nocheck
--[[
	C_prep/apply_lobby_hook.lua — the Equip frame's lobby SPAWN hook (reference/equip_frame/build, prepared 2026-10-13).
	Run it with execute_luau, datamodel "Edit" (no playtest running), the whole file as `code`. Run apply_registry.lua
	first (until UiScreens has an EquipScreen, OpenJoin returns false and SPAWN deploys as before anyway).

	Target: StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController, `local function deploy()`.
	  H1 (required) right after its LoadingUp() early return: the hook. It requires script.Parent.EquipController
	     inside a pcall and adds NO top-level local (LobbyController's top level is at 199 of Luau's 200 locals):
	       * EquipPassed (a field on LobbyController) true  -> deploy as before (the frame's own SPAWN calls back here);
	       * the frame is open                              -> equip:Confirm() (F / the lobby SPAWN in the frame), return;
	       * flow.Deploy == "Idle", LobbyFlow.canSpawn(flow) and equip:OpenJoin({ Spawn = ... }) returned true -> return.
	         Spawn: EquipPassed = true; pcall(deploy); EquipPassed = false.
	       * anything else (EquipController missing / off / not bound, an error) -> deploy as before.
	  H2 (FIX_LOADOUT_INDEX, default on) the RequestDeploy line: LoadoutIndex = the frame's selected loadout while
	     EquipPassed, else data.Selected as before. Without it a QUICK LOADOUT picked in the join frame is undone:
	     data.Selected only follows the server's LoadoutIndex attribute a round trip later, and RotationMachine.Deploy
	     calls SelectLoadout(LoadoutIndex) right after the frame's RequestSelectLoadout.
	Checks before anything is written: each anchor exactly once, H2 inside deploy() after H1, no "EquipPassed" yet
	(REVERT: present), EquipController has OpenJoin / IsOpen / Confirm / Inspect, and the patched source COMPILES
	(loadstring: catches "Out of local registers"). The headroom left at the top level is probed (informational).
	  DRY_RUN = true (default) validate + compile + print; REVERT = true removes exactly what this adds.
	  EXPECT = 440498839 (or nil) pins the current LobbyController checksum (the Weapons / Inventory sessions edit it).
	Output: the before -> after checksum ((h*31+byte) mod 2^32).
]]

local DRY_RUN = true
local REVERT = false
local FIX_LOADOUT_INDEX = true
local EXPECT: number? = nil

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterPlayer = game:GetService("StarterPlayer")

local report: { string } = {}
local function say(fmt: string, ...: any)
	table.insert(report, string.format(fmt, ...))
end
local function finish(): string
	return table.concat(report, "\n")
end
local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function occurrences(hay: string, needle: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(hay, needle, from, true)
		if a == nil then
			return n
		end
		n += 1
		from = b + 1
	end
end
local function replaceOnce(hay: string, needle: string, with: string): string
	local a, b = string.find(hay, needle, 1, true)
	assert(a ~= nil, "anchor vanished")
	return string.sub(hay, 1, a - 1) .. with .. string.sub(hay, b + 1)
end

local Controllers = StarterPlayer.StarterPlayerScripts:FindFirstChild("Client")
Controllers = if Controllers ~= nil then Controllers:FindFirstChild("Controllers") else nil
local lobby = if Controllers ~= nil then Controllers:FindFirstChild("LobbyController") else nil
local equipModule = if Controllers ~= nil then Controllers:FindFirstChild("EquipController") else nil
local mode = if REVERT then "REVERT" else "APPLY"
say("Equip frame lobby hook — %s%s (FIX_LOADOUT_INDEX %s)", mode, if DRY_RUN then " (DRY RUN)" else "", tostring(FIX_LOADOUT_INDEX))
if lobby == nil or not lobby:IsA("ModuleScript") then
	say("ABORT: Controllers.LobbyController not found")
	return finish()
end
if equipModule == nil or not equipModule:IsA("ModuleScript") then
	say("ABORT: Controllers.EquipController not found (the hook needs it as a sibling of LobbyController)")
	return finish()
end
local equipSource = equipModule.Source
for _, needle in { "function EquipController:OpenJoin(", "function EquipController:IsOpen(", "function EquipController:Confirm(", "function EquipController:Inspect(" } do
	if not string.find(equipSource, needle, 1, true) then
		say("ABORT: EquipController has no %s...)", needle)
		return finish()
	end
end

local old = lobby.Source
local before = checksum(old)
say("  LobbyController %d bytes, checksum %d; EquipController checksum %d", #old, before, checksum(equipSource))
if EXPECT ~= nil and EXPECT ~= before then
	say("ABORT: LobbyController checksum %d, EXPECT says %d (someone changed it since)", before, EXPECT)
	return finish()
end
local marked = occurrences(old, "EquipPassed") > 0
if marked ~= REVERT then
	say("ABORT: LobbyController %s the hook already (EquipPassed)", if marked then "has" else "lacks")
	return finish()
end

------------------------------------------------------------------------------------------------
-- The edits
------------------------------------------------------------------------------------------------

local H1_FIND = "local function deploy()\n"
	.. "\tif LobbyController.LoadingUp() then\n"
	.. "\t\treturn -- (loading screen) no deploying blind under the join's loading screen\n"
	.. "\tend\n"

local HOOK = table.concat({
	"\t-- (2026-10-13, Equip frame; reference/equip_frame/PLAN.md §3.2) SPAWN / F / gamepad X open the Equip frame first:",
	"\t-- its SPAWN (or F again) deploys with its picks. The state is a field (this top level is at Luau's 200-local",
	"\t-- limit). Without the frame (EquipController missing, Enabled / Join = false, not bound yet) SPAWN deploys at once.",
	"\tlocal equipLink: any = LobbyController",
	"\tif equipLink.EquipPassed ~= true then",
	"\t\tlocal okHook, handled = pcall(function(): boolean",
	"\t\t\tif script.Parent:FindFirstChild(\"EquipController\") == nil then",
	"\t\t\t\treturn false",
	"\t\t\tend",
	"\t\t\tlocal equip: any = require(script.Parent.EquipController) :: any",
	"\t\t\tif equip:IsOpen() then",
	"\t\t\t\tequip:Confirm() -- F / the lobby's SPAWN while the frame is open: deploy with its picks",
	"\t\t\t\treturn true",
	"\t\t\tend",
	"\t\t\tif flow.Deploy ~= \"Idle\" or not LobbyFlow.canSpawn(flow) then",
	"\t\t\t\treturn false",
	"\t\t\tend",
	"\t\t\treturn equip:OpenJoin({",
	"\t\t\t\tSpawn = function()",
	"\t\t\t\t\t-- the frame's loadout (a QUICK LOADOUT changes it; data.Selected follows the server a round trip later)",
	"\t\t\t\t\tlocal okState, state = pcall(function(): any",
	"\t\t\t\t\t\treturn equip:Inspect()",
	"\t\t\t\t\tend)",
	"\t\t\t\t\tlocal model = if okState and type(state) == \"table\" then state.Model else nil",
	"\t\t\t\t\tequipLink.EquipIndex = if type(model) == \"table\" and type(model.Selected) == \"number\" then model.Selected else nil",
	"\t\t\t\t\tequipLink.EquipPassed = true",
	"\t\t\t\t\tlocal okDeploy, problem = pcall(deploy)",
	"\t\t\t\t\tequipLink.EquipPassed = false",
	"\t\t\t\t\tequipLink.EquipIndex = nil",
	"\t\t\t\t\tif not okDeploy then",
	"\t\t\t\t\t\tlog:Warn(\"deploy after the Equip frame failed: %s\", tostring(problem))",
	"\t\t\t\t\tend",
	"\t\t\t\tend,",
	"\t\t\t}) == true",
	"\t\tend)",
	"\t\tif not okHook then",
	"\t\t\tlog:Warn(\"Equip frame hook: %s\", tostring(handled))",
	"\t\telseif handled then",
	"\t\t\treturn",
	"\t\tend",
	"\tend",
	"",
}, "\n")

local H2_FIND = "\tif not fire(\"RequestDeploy\", { LoadoutIndex = data.Selected }) then\n"
local H2_REPLACE = "\tlocal deployIndex = if type(equipLink.EquipIndex) == \"number\" then equipLink.EquipIndex else data.Selected -- (2026-10-13, Equip frame)\n"
	.. "\tif not fire(\"RequestDeploy\", { LoadoutIndex = deployIndex }) then\n"

local edits = {
	{ Label = "H1 hook after LoadingUp()", Find = H1_FIND, Replace = H1_FIND .. HOOK },
}
if FIX_LOADOUT_INDEX then
	table.insert(edits, { Label = "H2 RequestDeploy LoadoutIndex", Find = H2_FIND, Replace = H2_REPLACE })
end

-- H2 must be the line inside deploy(): after H1, before the next top-level function
do
	local h1 = string.find(old, if REVERT then H1_FIND .. HOOK else H1_FIND, 1, true)
	local h2 = string.find(old, if REVERT then H2_REPLACE else H2_FIND, 1, true)
	if FIX_LOADOUT_INDEX and h1 ~= nil and h2 ~= nil then
		local between = string.sub(old, h1 + #H1_FIND, h2)
		if h2 < h1 or string.find(between, "\nlocal function ", 1, true) or string.find(between, "\nfunction ", 1, true) or string.find(between, "\nend\n", 1, true) then
			say("ABORT: the RequestDeploy line is not inside deploy() right after the hook")
			return finish()
		end
	end
end

local new = old
local failures = 0
for _, edit in edits do
	local find = if REVERT then edit.Replace else edit.Find
	local replace = if REVERT then edit.Find else edit.Replace
	local n = occurrences(new, find)
	if n == 1 then
		new = replaceOnce(new, find, replace)
		say("  ok   %-32s (anchor checksum %d)", edit.Label, checksum(find))
	else
		failures += 1
		say("  FAIL %-32s anchor found %d times (needs exactly 1): %q", edit.Label, n, string.sub(find, 1, 100))
	end
end
if REVERT and not FIX_LOADOUT_INDEX and occurrences(new, H2_REPLACE) > 0 then
	failures += 1
	say("  FAIL the H2 line is in the source: revert with FIX_LOADOUT_INDEX = true")
end
if failures > 0 then
	say("ABORT: %d anchor(s) failed — nothing was changed", failures)
	return finish()
end

------------------------------------------------------------------------------------------------
-- Compile checks (the 200-local limit is a compile error: "Out of local registers")
------------------------------------------------------------------------------------------------

local chunk, compileError = loadstring(new, "=LobbyController (patched)")
if chunk == nil then
	say("ABORT: the patched LobbyController does not compile: %s", tostring(compileError))
	return finish()
end
say("  compile: the patched LobbyController compiles (%d bytes)", #new)
-- headroom probe: how many more top-level locals would still compile (informational)
do
	local tail = "\nreturn LobbyController\n"
	local at = string.find(new, tail, #new - #tail - 2, true)
	if at ~= nil then
		local room = 0
		for extra = 1, 4 do
			local probes = {}
			for i = 1, extra do
				table.insert(probes, "local __equipProbe" .. i .. " = " .. i)
			end
			local probe = string.sub(new, 1, at) .. table.concat(probes, "\n") .. string.sub(new, at)
			if loadstring(probe, "=probe") == nil then
				break
			end
			room = extra
		end
		say("  top-level locals headroom after the patch: %d more would still compile%s", room, if room >= 4 then " (or more)" else "")
	else
		say("  (headroom probe skipped: no trailing `return LobbyController`)")
	end
end

if DRY_RUN then
	say("  would write LobbyController %d -> %d", before, checksum(new))
	say("DRY RUN: every check passed, nothing was changed. Set DRY_RUN = false to apply.")
	return finish()
end

------------------------------------------------------------------------------------------------
-- Write
------------------------------------------------------------------------------------------------

local recording: string? = nil
pcall(function()
	recording = ChangeHistoryService:TryBeginRecording("Equip frame lobby hook (" .. mode .. ")")
end)
local okWrite, problem = pcall(function()
	ScriptEditorService:UpdateSourceAsync(lobby, function(current: string): string
		if current ~= old then
			error("LobbyController changed between the checks and the write", 0)
		end
		return new
	end)
	if lobby.Source ~= new then
		error("the source after the write is not the patched one", 0)
	end
end)
if not okWrite then
	say("FAILED while writing: %s", tostring(problem))
	if lobby.Source ~= old and lobby.Source ~= new then
		say("  LobbyController is now %d (neither the old nor the patched source: someone else wrote it)", checksum(lobby.Source))
	elseif lobby.Source == new then
		pcall(function()
			ScriptEditorService:UpdateSourceAsync(lobby, function(): string
				return old
			end)
		end)
		say("  restored: %d", checksum(lobby.Source))
	end
end
if recording ~= nil then
	pcall(function()
		ChangeHistoryService:FinishRecording(recording :: string, Enum.FinishRecordingOperation.Commit)
	end)
end
if okWrite then
	say("  wrote LobbyController %d -> %d (recording %s)", before, checksum(lobby.Source), tostring(recording))
	say("DONE (%s). LobbyController is live code: the next client boot (playtest) uses it.", mode)
end
return finish()
