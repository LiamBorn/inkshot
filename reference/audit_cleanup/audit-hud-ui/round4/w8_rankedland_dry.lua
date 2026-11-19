-- audit-hud-ui round 4 Remove Ranked, step B: the old menus obey RankedConfig.Enabled (RankedModel.hasPlaylists,
-- PlaylistModel.list / get, the Room note) + Menus/RankedPanel's column case follows the switch. Every check before
-- any write; rollback copies (the RankedPanel spec's too: an existing spec). Result in HudR4J.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local PLAN = {}
table.insert(PLAN, { Inst = C.Menus.Model.RankedModel, Base = 1636726417, After = 1641992925, Swaps = {
	{ [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
]==], [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"
]==] },
	{ [==[function RankedModel.hasPlaylists(source: RankedSource?): boolean
	if source == nil then
		return false
	end
]==], [==[function RankedModel.hasPlaylists(source: RankedSource?): boolean
	-- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false: no RANKED column
	if source == nil or (RankedConfig :: any).Enabled == false then
		return false
	end
]==] },
} })
table.insert(PLAN, { Inst = C.Menus.Model.PlaylistModel, Base = 970732858, After = 3061061593, Swaps = {
	{ [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
]==], [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"
]==] },
	{ [==[		if playlist.StudioOnly and not studio then
			continue
		end
		local availability: Availability]==], [==[		if playlist.StudioOnly and not studio then
			continue
		end
		if (playlist :: any).Ranked == true and (RankedConfig :: any).Enabled == false then
			continue -- (2026-11-13, the user: "Remove Ranked") no ranked PLAY card
		end
		local availability: Availability]==] },
	{ [==[	if playlist == nil or not playlist.Queueable or (playlist.StudioOnly and not studio) then
		return nil
	end
	return view(playlist, "Unknown")]==], [==[	if playlist == nil or not playlist.Queueable or (playlist.StudioOnly and not studio) then
		return nil
	end
	if (playlist :: any).Ranked == true and (RankedConfig :: any).Enabled == false then
		return nil -- (2026-11-13, the user: "Remove Ranked")
	end
	return view(playlist, "Unknown")]==] },
} })
table.insert(PLAN, { Inst = C.Menus.Screens.Room, Base = 310201497, After = 77730858, Swaps = {
	{ [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
]==], [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"
]==] },
	{ [==[		Text = "Private rooms hold up to 8 players. Bots can fill the empty slots; rooms never count for ranked play.",]==], [==[		-- (2026-11-13, the user: "Remove Ranked") no word about ranked while RankedConfig.Enabled = false
		Text = if (RankedConfig :: any).Enabled == false
			then "Private rooms hold up to 8 players. Bots can fill the empty slots."
			else "Private rooms hold up to 8 players. Bots can fill the empty slots; rooms never count for ranked play.",]==] },
} })
table.insert(PLAN, { Inst = game.ServerStorage.Tests.Menus:FindFirstChild("RankedPanel.spec"), Base = 4293137038, After = 4224254616, Swaps = {
	{ [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
]==], [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: "Remove Ranked"
]==] },
	{ [==[local function rankedPlaylistId(): string
	local ids = {}
	for id, playlist in QueueConfig.Playlists do
		if (playlist :: any).Ranked == true and playlist.Queueable and not playlist.StudioOnly then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids[1]
end]==], [==[local function rankedPlaylistId(): string
	local ids, anyIds = {}, {}
	for id, playlist in QueueConfig.Playlists do
		if (playlist :: any).Ranked == true then
			table.insert(anyIds, id) -- (2026-11-13) a ranked playlist even when "Remove Ranked" made it unqueueable
			if playlist.Queueable and not playlist.StudioOnly then
				table.insert(ids, id)
			end
		end
	end
	table.sort(ids)
	table.sort(anyIds)
	return ids[1] or anyIds[1]
end]==] },
	{ [==[			screen:Show()
			local column = find(screen.Root, "RankedColumn")
			t.expect(column).never.toBeNil()]==], [==[			screen:Show()
			-- (2026-11-13, the user: "Remove Ranked") RankedConfig.Enabled = false: no RANKED column and no ranked card
			if (RankedConfig :: any).Enabled == false then
				t.expect(find(screen.Root, "RankedColumn")).toBeNil()
				t.expect(find(screen.Root, rankedPlaylistId())).toBeNil()
				screen:Destroy()
				canvas:Destroy()
				return
			end
			local column = find(screen.Root, "RankedColumn")
			t.expect(column).never.toBeNil()]==] },
} })
local ready = {}
for _, p in PLAN do
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local a, b = string.find(text, swap[1], 1, true)
		if a == nil or string.find(text, swap[1], b + 1, true) ~= nil then
			return string.format("REFUSED (nothing landed): %s swap %d not unique", p.Inst:GetFullName(), i)
		end
		text = string.sub(text, 1, a - 1) .. swap[2] .. string.sub(text, b + 1)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
do
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d", r.Inst.Name, r.P.Base, sum(r.Text)))
	end
	return "DRY ok, would land:\n" .. table.concat(names, "\n")
end
