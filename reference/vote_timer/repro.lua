-- vote_timer repro (2026-10-11): paste into execute_luau (Edit datamodel). Pure models only: the real
-- RotationMachine on RotationFakes with the LIVE RotationConfig vote numbers, and the client's VoteModel.
-- One human votes when the countdown shows 8. Prints the seconds the vote screen would show.
-- Before the fix (VoteLockWhenAllVoted absent = Chat 39 early lock on):  10 9 8 [vote] 2 1   (locked 1.5 s after the ballot)
-- After the fix  (VoteLockWhenAllVoted = false):                          10 9 8 [vote] 7 6 5 4 3 2 1   (locked at EndsAt)
-- Pass `early = true` below to see the old behaviour with the new code.
local early: boolean? = nil

local DevTools = game.ServerStorage.DevTools
local F = loadstring(DevTools.FreshRequire.Source)().new()
local RotationFakes = F:Require(game.ServerStorage.Tests.Rotation.Support.RotationFakes)
local VoteModel = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.VoteModel)
local RotationConfig = F:Require(game.ReplicatedStorage.Shared.Config.RotationConfig)
local cfg = RotationFakes.config({
	VoteDuration = RotationConfig.VoteDuration,
	VoteEarlyLock = RotationConfig.VoteEarlyLock,
	VoteLockWhenAllVoted = if early ~= nil then early else (RotationConfig :: any).VoteLockWhenAllVoted,
	ResultsDuration = RotationConfig.ResultsDuration,
})
local fake = RotationFakes.new({ Config = cfg })
local me = fake:AddPlayer("Liam")
fake.Machine:Enable()
fake:Run(0.45)
fake:Advance("Intro")
fake:Advance("Playing")
fake:Advance("Ended")
fake:Advance("Results")
fake:Run(RotationConfig.ResultsDuration + 0.1)
local seq = {}
local result = ""
local last
local voted = false
for _ = 1, 200 do
	local vote = fake:LastState(me).Vote
	if vote.WinnerMapId ~= nil then
		result = string.format("locked at t=%.2f (EndsAt %.2f) winner=%s", fake.Time, vote.EndsAt, vote.WinnerMapId)
		break
	end
	local view = VoteModel.build(vote, fake.Time, nil)
	if view.SecondsLeft ~= last then
		last = view.SecondsLeft
		table.insert(seq, tostring(view.SecondsLeft))
	end
	if not voted and vote.EndsAt - fake.Time <= 7.9 then
		voted = true
		fake.Machine:SubmitVote(me, vote.Options[1].MapId)
		table.insert(seq, "[vote]")
	end
	fake:Run(0.1)
end
return "shown: " .. table.concat(seq, " ") .. "\n" .. result
