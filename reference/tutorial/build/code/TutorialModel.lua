--!strict
--[[
	TutorialController/TutorialModel — the first-time tutorial's rules, pure (no instances, no clock): which step a
	player is on, whether the tutorial runs at all, and what to point at next from a snapshot of the live screens.
	(2026-11-23, first-time tutorial; reference/tutorial/PLAN.md, build/CHANGES.md)

	Steps (the TUTORIAL PROGRESS nodes, top left):
	  1 GEAR UP         LOADOUT (lobby) -> PRIMARY: ASSAULT RIFLE (InkAK), SECONDARY: PISTOL (InkPistol),
	                    UTILITY: GRENADE (InkGrenade). The user's pick (2026-11-23): a guided pick, no economy change:
	                    each gun is done once the player clicked its row and it is in the open loadout; BUY / EQUIP is
	                    pointed at only when the gun needs it (starters already read EQUIPPED).
	  2 PICK A MODE     PLAY (lobby) -> one of SELECT A MODE's 3 cards; done when a match is found.
	  3 YOUR LOADOUT    the match server's Loadout Select (EquipScreen, prematch): the same 3 guns, one card each.
	                    (Also wherever that frame opens with step 2 done: Studio plays the trip on one server.)
	Saved: the Hidden setting TutorialStep = the number of finished steps (0..3), through SettingsController (the
	same save path as LastSeenUpdate / OnboardingDone). 3 = done.

	The narrator (2026-11-24, the user: "Add to this plan ... the Narrator prompt"): COACH (a placeholder name, the
	Narrator Prompt plan's D2) says one line per sub-step before its spotlight lands (Model.Lines, Model.lineFor): Wait
	lines wait for a press (the ▶ cue), HandOver lines close themselves 0.8 s after they are typed (M11), Compact lines
	use the match card (D9). Waiting lines after the first carry the grey SKIP TUTORIAL reply (D18).

	API
	  Model.Steps, Model.Items, Model.Total, Model.SettingKey, Model.Speaker, Model.Lines
	  Model.lineFor(focusKey, done, said) -> (saidKey?, line?)  the line to say before this sub-step's spotlight
	  Model.shouldRun(saved, matches, isMatch) -> boolean
	  Model.effectiveStep(saved, isMatch) -> number          (a match server: picking a mode is behind the player)
	  Model.decide(snapshot) -> Decision                      { Focus: Focus?, Complete: number?, Picked: string? }
	  Model.nodeStates(done, total) -> { "Done" | "Current" | "Locked" }
]]

export type Step = { Id: string, Title: string }
export type Item = { Id: string, Slot: string, SlotIndex: number, Label: string }

export type Focus = {
	Key: string, -- one per sub-step; a new Key = a new spotlight pop
	Screen: string, -- the ScreenGui (Keys.UiScreens name) the targets live in
	Paths: { string }, -- dotted paths under that ScreenGui
	Tooltip: string,
	Isolate: boolean, -- hide the target's siblings in its own screen (the lobby HUD), not only the other screens
	Click: string?, -- an item id: the sub-step ends when the player clicks the target
	Passive: boolean?, -- nothing to press (a search in progress): no ring ping, no tooltip bob
}

export type Snapshot = {
	Done: number, -- finished steps (effective)
	IsMatch: boolean,
	Screen: string?, -- the lobby's shown screen (LobbyController:GetScreen()), nil on a match server
	Loadout: { -- the Loadout binder's Inspect(), when WeaponsScreen is shown
		Open: boolean?,
		View: string?,
		Slot: string?,
		Rows: { { Id: string?, Index: number, Selected: boolean?, Equipped: boolean?, Locked: boolean? } }?,
		Action: { State: string?, Visible: boolean?, Inert: boolean? }?,
	}?,
	Match: string?, -- MatchmakingController:GetState().State
	SearchCard: string?, -- SELECT A MODE's card that is searching
	Equip: { Open: boolean, Opened: boolean, ListStep: number?, Cards: { string }? }?,
	Clicked: { [string]: boolean }, -- item ids whose highlighted row / card the player clicked (this sub-step's Click)
	Picked: { [string]: boolean }, -- step 1's guns finished this session
	EquipPicked: { [string]: boolean }, -- step 3's cards finished
}

export type Decision = { Focus: Focus?, Complete: number?, Picked: string?, EquipPicked: string? }

local Model = {}

Model.SettingKey = "TutorialStep"

Model.Steps = table.freeze({
	table.freeze({ Id = "Loadout", Title = "GEAR UP" }),
	table.freeze({ Id = "Play", Title = "PICK A MODE" }),
	table.freeze({ Id = "Select", Title = "YOUR LOADOUT" }),
}) :: { Step }

Model.Total = #Model.Steps

-- The user's three: Assault Rifle, Pistol, and the Utility = the Ink Grenade (2026-11-23). Labels = the Loadout rows'.
Model.Items = table.freeze({
	table.freeze({ Id = "InkAK", Slot = "Primary", SlotIndex = 1, Label = "ASSAULT RIFLE" }),
	table.freeze({ Id = "InkPistol", Slot = "Secondary", SlotIndex = 2, Label = "PISTOL" }),
	table.freeze({ Id = "InkGrenade", Slot = "Utility", SlotIndex = 3, Label = "GRENADE" }),
}) :: { Item }

-- Paths (under each ScreenGui), from the live binders: HudPolished (find = "Screen." .. path), WeaponsScreenLoadout
-- (Binder.refs), SelectAMode (Board.Content.Cards), EquipViewV5 (Board.Content.Slots / List.Card_<id>).
Model.Paths = table.freeze({
	LoadoutBtn = "Screen.Hotbar.Categories.LoadoutBtn",
	PlayBtn = "Screen.SpawnBtn",
	LoadoutSlot = "Screen.Board.Slots.Slot%d",
	LoadoutRow = "Screen.Board.List.Rows.Row%d",
	LoadoutAction = "Screen.Board.Info.ActionBtn",
	LoadoutClose = "Screen.Board.CloseBtn",
	ModeCard = "Screen.Board.Content.Cards.%s",
	EquipSlot = "Screen.Board.Content.Slots.Slot%d",
	EquipCard = "Screen.Board.Content.List.Card_%s",
})

Model.ModeCards = table.freeze({ "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" })

Model.Screens = table.freeze({
	Lobby = "LobbyScreen",
	Loadout = "WeaponsScreen",
	Modes = "GamemodesScreen",
	Equip = "EquipScreen",
})

-- COACH's lines, said once per session each (keys = the sub-step Keys; "Loadout.Action" covers every gun's BUY / EQUIP)
Model.Speaker = "COACH"
Model.Lines = table.freeze({
	Intro = table.freeze({ Text = "Hey, welcome to InkShot! I'm Coach. Let's get you ready for your first match.", Wait = true }),
	["Lobby.Loadout"] = table.freeze({ Text = "First, your gear. Open your LOADOUT.", HandOver = true }),
	["Loadout.Row.InkAK"] = table.freeze({
		Text = "This is your loadout: one gun for each slot. Start with the ASSAULT RIFLE.",
		Wait = true,
		Skip = true,
	}),
	["Loadout.Slot.Secondary"] = table.freeze({ Text = "Nice pick! Now your SECONDARY.", HandOver = true }),
	["Loadout.Row.InkPistol"] = table.freeze({ Text = "Grab the PISTOL. It's quick when you need it.", HandOver = true }),
	["Loadout.Slot.Utility"] = table.freeze({ Text = "Last one: your UTILITY.", HandOver = true }),
	["Loadout.Row.InkGrenade"] = table.freeze({ Text = "Take the GRENADE. Each throw costs half your ink.", HandOver = true }),
	["Loadout.Action"] = table.freeze({ Text = "Now press the button to put it in your loadout.", HandOver = true }),
	["Loadout.Close"] = table.freeze({ Text = "You're geared up! Head back to the lobby.", Wait = true, Skip = true }),
	["Lobby.Play"] = table.freeze({ Text = "Time for your first match. Press PLAY!", HandOver = true }),
	["Modes.Cards"] = table.freeze({ Text = "Pick any mode. You can try them all later.", HandOver = true }),
	["Equip.Card.InkAK"] = table.freeze({
		Text = "Here's the loadout you built. Pick your ASSAULT RIFLE.",
		HandOver = true,
		Compact = true,
	}),
	Complete = table.freeze({ Text = "You're ready. Go splat 'em!", Auto = true, Compact = true }),
})

-- The line to say before this sub-step's spotlight, and the key to remember it by: the welcome first (step 1 only),
-- then the sub-step's own line (or its family's: Loadout.Action.<id> -> Loadout.Action), each once.
function Model.lineFor(key: string?, done: number, said: { [string]: boolean }): (string?, any)
	if key == nil then
		return nil, nil
	end
	if key == "Lobby.Loadout" and done == 0 and not said.Intro then
		return "Intro", Model.Lines.Intro
	end
	local lineKey = key
	local line = Model.Lines[key]
	if line == nil then
		local family = string.match(key, "^([^%.]+%.[^%.]+)%.")
		if family ~= nil then
			lineKey, line = family, Model.Lines[family]
		end
	end
	if line == nil or said[lineKey] then
		return nil, nil
	end
	return lineKey, line
end

local FOUND = table.freeze({ Found = true, Starting = true, Teleporting = true })
local SEARCHING = table.freeze({ Requesting = true, Searching = true, AddingBots = true })

local function whole(n: any): number
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return math.clamp(math.floor(n), 0, Model.Total)
end

-- Runs for a player who hasn't finished it. A player with matches who never started it (saved 0) is a veteran from
-- before the tutorial: never. A match server never STARTS it (saved 0): only a step-3 player meets it there.
function Model.shouldRun(saved: any, matches: any, isMatch: boolean): boolean
	local done = whole(saved)
	if done >= Model.Total then
		return false
	end
	if done == 0 then
		if isMatch then
			return false
		end
		if type(matches) == "number" and matches > 0 then
			return false
		end
	end
	return true
end

-- On a match server the player got there by picking a mode: step 2 is behind them even if its save hadn't landed.
function Model.effectiveStep(saved: any, isMatch: boolean): number
	local done = whole(saved)
	if isMatch and done >= 1 and done < 2 then
		return 2
	end
	return done
end

function Model.nodeStates(done: number, total: number?): { string }
	local n = total or Model.Total
	local out = {}
	for i = 1, n do
		out[i] = if i <= done then "Done" elseif i == done + 1 then "Current" else "Locked"
	end
	return out
end

local function focus(key: string, screen: string, paths: { string }, tooltip: string, isolate: boolean?, click: string?): Focus
	return { Key = key, Screen = screen, Paths = paths, Tooltip = tooltip, Isolate = isolate == true, Click = click }
end

local function firstUnpicked(set: { [string]: boolean }): Item?
	for _, item in Model.Items do
		if not set[item.Id] then
			return item
		end
	end
	return nil
end

local function rowOf(rows: { any }?, id: string): any?
	if rows == nil then
		return nil
	end
	for _, row in rows do
		if row.Id == id then
			return row
		end
	end
	return nil
end

-- the lobby's way to a match (steps 2 and, after a cancelled trip, 3)
local function playFocus(s: Snapshot): Focus?
	local searching = s.Match ~= nil and SEARCHING[s.Match] == true
	if s.Screen == Model.Screens.Loadout then
		return focus("Loadout.Close", Model.Screens.Loadout, { Model.Paths.LoadoutClose }, "BACK TO THE LOBBY")
	elseif s.Screen == Model.Screens.Lobby then
		if searching then
			return nil -- the Matching Bar carries the search
		end
		return focus("Lobby.Play", Model.Screens.Lobby, { Model.Paths.PlayBtn }, "PRESS PLAY", true)
	elseif s.Screen == Model.Screens.Modes then
		if searching and s.SearchCard ~= nil then
			local f = focus("Modes.Searching", Model.Screens.Modes, { string.format(Model.Paths.ModeCard, s.SearchCard) }, "FINDING A MATCH...")
			f.Passive = true
			return f
		end
		local paths = {}
		for _, name in Model.ModeCards do
			table.insert(paths, string.format(Model.Paths.ModeCard, name))
		end
		return focus("Modes.Cards", Model.Screens.Modes, paths, "PICK A MODE")
	end
	return nil
end

local function loadoutDecision(s: Snapshot): Decision
	local item = firstUnpicked(s.Picked)
	if item == nil then
		return { Complete = 1 }
	end
	local l = s.Loadout
	if s.Screen ~= Model.Screens.Loadout or l == nil or l.Open ~= true then
		if s.Screen == Model.Screens.Lobby then
			return { Focus = focus("Lobby.Loadout", Model.Screens.Lobby, { Model.Paths.LoadoutBtn }, "OPEN YOUR LOADOUT", true) }
		end
		return {}
	end
	if l.View ~= nil and l.View ~= "Guns" then
		return {} -- the skins view: the guns come back with its Back
	end
	if l.Slot ~= item.Slot then
		return {
			Focus = focus("Loadout.Slot." .. item.Slot, Model.Screens.Loadout, { string.format(Model.Paths.LoadoutSlot, item.SlotIndex) },
				"OPEN " .. string.upper(item.Slot)),
		}
	end
	local row = rowOf(l.Rows, item.Id)
	if row == nil then
		return {} -- the list is still being built
	end
	if row.Selected ~= true or not s.Clicked[item.Id] then
		return {
			Focus = focus("Loadout.Row." .. item.Id, Model.Screens.Loadout, { string.format(Model.Paths.LoadoutRow, row.Index) },
				"SELECT THE " .. item.Label, false, item.Id),
		}
	end
	local action = l.Action
	local state = if action ~= nil then action.State else nil
	if row.Equipped == true or state == "Equipped" then
		return { Picked = item.Id }
	end
	if action ~= nil and action.Visible == true and (state == "Buy" or state == "Equip") then
		return {
			Focus = focus("Loadout.Action." .. item.Id, Model.Screens.Loadout, { Model.Paths.LoadoutAction },
				if state == "Buy" then "BUY IT!" else "EQUIP IT!"),
		}
	end
	return {} -- waiting for the server's answer (the row flips to EQUIPPED)
end

local function equipDecision(s: Snapshot): Decision
	local e = s.Equip
	if e == nil or not e.Opened then
		return {}
	end
	local item = firstUnpicked(s.EquipPicked)
	if item == nil or not e.Open then
		return { Complete = 3 } -- every card picked, or the frame locked first: never strand the player
	end
	if e.ListStep ~= item.SlotIndex then
		return {
			Focus = focus("Equip.Slot." .. item.Slot, Model.Screens.Equip, { string.format(Model.Paths.EquipSlot, item.SlotIndex) },
				"OPEN " .. string.upper(item.Slot)),
		}
	end
	local has = false
	for _, id in e.Cards or {} do
		if id == item.Id then
			has = true
			break
		end
	end
	if not has then
		if e.Cards ~= nil and #e.Cards > 0 then
			return { EquipPicked = item.Id } -- not this player's gun (e.g. sold): skip it
		end
		return {}
	end
	if s.Clicked[item.Id] then
		return { EquipPicked = item.Id }
	end
	return {
		Focus = focus("Equip.Card." .. item.Id, Model.Screens.Equip, { string.format(Model.Paths.EquipCard, item.Id) },
			"PICK THE " .. item.Label, false, item.Id),
	}
end

function Model.decide(s: Snapshot): Decision
	local done = whole(s.Done)
	if done >= Model.Total then
		return {}
	end
	-- step 3 wherever the Loadout Select pops up: the match server, or the one server of Studio's StudioTrip
	if done >= 2 and (s.IsMatch or (s.Equip ~= nil and s.Equip.Opened)) then
		return equipDecision(s)
	end
	if s.IsMatch then
		return {}
	end
	if done == 0 then
		return loadoutDecision(s)
	end
	if done == 1 and s.Match ~= nil and FOUND[s.Match] == true then
		return { Complete = 2 }
	end
	if done >= 1 then
		return { Focus = playFocus(s) }
	end
	return {}
end

return table.freeze(Model)
