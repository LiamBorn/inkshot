-- Round 7 (read-only, Edit): the numbers the round7/ previews and the #8 checks need. Returns JSON.
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local out: { [string]: any } = {}

-- the emote wheel: names and option offsets (design px)
local okE, problemE = pcall(function()
	local EC = require(RS.Shared.Config.EmoteConfig) :: any
	local names, offsets = {}, {}
	for i, e in EC.Emotes do
		table.insert(names, e.Name)
		local o = EC.optionOffset(i)
		table.insert(offsets, { o.X, o.Y })
	end
	out.emote_names = names
	out.emote_offsets = offsets
	out.emote_wheel = { W = EC.Wheel.OptionWidth, H = EC.Wheel.OptionHeight, Hub = EC.Wheel.HubSize }
end)
if not okE then
	out.emote_error = tostring(problemE)
end

-- the Missions phone layout at the full screen and at the safe area (iPhone 15 landscape)
local okM, problemM = pcall(function()
	local ML = require(Controllers.PassController.Missions.MissionsLayout) :: any
	for _, sz in { Vector2.new(852, 393), Vector2.new(734, 372) } do
		local lay = ML.compute(sz, ML.device(sz, "Phone"))
		local g = lay.Geom
		out["missions_" .. sz.X] = { Scale = lay.Scale, Canvas = { lay.Canvas.X, lay.Canvas.Y }, Daily = g.daily.box, Reset = g.reset.box, Back = g.back.box }
	end
end)
if not okM then
	out.missions_error = tostring(problemM)
end

-- the crate overlay: is it what the opener sees in the live lobby?
local okC, problemC = pcall(function()
	local Style = require(RS.Shared.Config.MinimalStyle) :: any
	out.minimal = Style.isMinimal()
	out.lobbyStyle = Style.LobbyStyle
	local CC = require(Controllers.CrateController) :: any
	out.openerUi = CC.OpenerUi
	out.frameScreen = CC.FrameScreen
	local ui = game.StarterGui:FindFirstChild("UI")
	out.frameTemplate = ui ~= nil and ui:FindFirstChild(CC.FrameScreen) ~= nil
end)
if not okC then
	out.crate_error = tostring(problemC)
end

-- PreferredInput (EquipViewV5.touchScreen reads it when the engine has it)
local okP, pref = pcall(function()
	return (game:GetService("UserInputService") :: any).PreferredInput
end)
out.preferredInput = if okP then tostring(pref) else "absent: " .. tostring(pref)

return HttpService:JSONEncode(out)
