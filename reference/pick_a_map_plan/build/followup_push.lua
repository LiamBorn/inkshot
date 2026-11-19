-- followup_push.lua (Pick A Map go-live, 2026-11-17; build/CHANGES.md "Follow-up"). Edit mode. Two PLAN §7 item-2 lines
-- the swap left out, each an exact replacement found exactly once and checksum-checked before and after:
--   1. UiScreens.ScreenPolicy: MapVotingScreen opens with a plain "Fade" instead of "Pop" (the binder's M1 entrance
--      carries the open; a Pop on top scaled the whole board twice). rollback.lua flips it back to "Pop" for V2.
--   2. UIController.MatchHud.Preview: the preview vote offers the real arcade trio (CTF · Tidewater REPLAY!,
--      TDM · Tidewater, FFA · Testing Map; MatchVote's 11-12 rule: FFA plays on Testing Map only), not FFA on Tidewater.
-- DRY = true: checks only.
local DRY = false
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local ctl = game.StarterPlayer.StarterPlayerScripts.Client.Controllers

local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function count(hay: string, needle: string): number
	local n, from = 0, 1
	while true do
		local i = string.find(hay, needle, from, true)
		if not i then
			return n
		end
		n += 1
		from = i + #needle
	end
end

local EDITS = {
	{
		script = ctl.UiScreens.ScreenPolicy,
		bytes = 12632, sum = 2929453656,
		old = '\tMapVotingScreen   = { Layer = "Results", Order = 2, Transition = "Pop", OpenSound = OPEN, CloseSound = CLOSE },\n',
		new = '\tMapVotingScreen   = { Layer = "Results", Order = 2, Transition = "Fade", OpenSound = OPEN, CloseSound = CLOSE }, -- (2026-11-17, Pick A Map) a plain fade: the binder\'s entrance (M1) carries the open\n',
	},
	{
		script = ctl.UIController.MatchHud.Preview,
		bytes = 25012, sum = 1694631562,
		old = '\t\t\t\t{ Id = "TestingMap:TeamDeathmatch", MapId = "TestingMap", ModeId = "TeamDeathmatch", DisplayName = "Testing Map", Votes = 2, Voters = { 4418, me } },\n'
			.. '\t\t\t\t{ Id = "TidewaterPlaza:FreeForAll", MapId = "TidewaterPlaza", ModeId = "FreeForAll", DisplayName = "Tidewater Plaza", Votes = 1, Voters = { 7337 } },\n'
			.. '\t\t\t},\n\t\t\tEndsAt = endsAt,\n\t\t\tMyVote = "TestingMap:TeamDeathmatch",\n',
		new = '\t\t\t\t{ Id = "TidewaterPlaza:TeamDeathmatch", MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", DisplayName = "Tidewater Plaza", Votes = 2, Voters = { 4418, me } },\n'
			.. '\t\t\t\t-- (2026-11-17, Pick A Map) the real arcade trio: FFA plays on Testing Map only (MatchVote, 11-12)\n'
			.. '\t\t\t\t{ Id = "TestingMap:FreeForAll", MapId = "TestingMap", ModeId = "FreeForAll", DisplayName = "Testing Map", Votes = 1, Voters = { 7337 } },\n'
			.. '\t\t\t},\n\t\t\tEndsAt = endsAt,\n\t\t\tMyVote = "TidewaterPlaza:TeamDeathmatch",\n',
	},
}

local report = {}
for _, e in EDITS do
	local src = e.script.Source
	assert(#src == e.bytes and sum(src) == e.sum, e.script.Name .. ": changed since it was read (" .. #src .. " " .. sum(src) .. ")")
	assert(count(src, e.old) == 1, e.script.Name .. ": the old text was not found exactly once")
	local i = string.find(src, e.old, 1, true)
	e.want = string.sub(src, 1, i - 1) .. e.new .. string.sub(src, i + #e.old)
	e.compiles = loadstring(e.want) ~= nil
	assert(e.compiles, e.script.Name .. ": the edited source does not compile")
end
if DRY then
	return "DRY RUN ok: " .. #EDITS .. " edits match and compile"
end
local rec = CHS:TryBeginRecording("Pick A Map follow-up")
local ok, err = pcall(function()
	for _, e in EDITS do
		SES:UpdateSourceAsync(e.script, function(old: string): string?
			if old ~= e.script.Source then
				return nil
			end
			local i = string.find(old, e.old, 1, true)
			return string.sub(old, 1, i - 1) .. e.new .. string.sub(old, i + #e.old)
		end)
		local now = e.script.Source
		assert(now == e.want, e.script.Name .. ": the source after the edit is not the expected one")
		table.insert(report, e.script.Name .. " " .. #now .. " " .. sum(now) .. " (was " .. e.bytes .. " " .. e.sum .. "): match, compiles")
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, tostring(err))
return table.concat(report, "\n")
