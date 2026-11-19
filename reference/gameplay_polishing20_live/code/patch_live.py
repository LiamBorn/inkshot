#!/usr/bin/env python3
"""GameplayPolishing2.0 live (2026-10-08): patches received/GameplayScreen.lua -> GameplayScreen.lua.

- feed pills (template FeedStyle "Polishing2"): killer, gun (white sketch) and victim centred as one group (fitRow)
- rows stack from the template row's own position (_rowHome) by the Kill1 -> Kill2 step
- WeaponPanel: the gun in hand (sketch) and its name; pops when the gun changes
- KeyBar: Grenade (SubWeapon) / Leaderboard (Scoreboard) key caps per device
- _showParts: PC / console = plate + key bar + Settings; touch = the slot row; the old hint row only without a key bar
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent
src = (HERE / "received" / "GameplayScreen.lua").read_text()


def sub(old: str, new: str, count: int = 1):
    global src
    found = src.count(old)
    if found != count:
        sys.exit(f"expected {count} x {old[:70]!r}, found {found}")
    src = src.replace(old, new)


# 1. constants
sub(
    '''local FEED_CAUSE = Color3.fromRGB(196, 196, 206) -- (Chat 42) the cause of a splat nobody caused ("The sea")
''',
    '''local FEED_CAUSE = Color3.fromRGB(196, 196, 206) -- (Chat 42) the cause of a splat nobody caused ("The sea")
-- (2026-10-08, GameplayPolishing2.0) a feed pill centres killer, gun and victim as one group inside FEED_SPAN of the
-- row (clear of its round ends), FEED_SPACE apart; FEED_TEXT_PAD leaves room for a name's outline
local FEED_SPAN = 0.92
local FEED_SPACE = 0.012
local FEED_TEXT_PAD = 0.008
local PANEL_ICON_SIZE = Vector2.new(1, 1) -- (2026-10-08) the gun in hand fills the plate's Gun box
local PANEL_POP_FROM = 0.8 -- (2026-10-08) the gun and its name pop in from this scale when the gun changes
local PANEL_POP_TIME = 0.22
''',
)

# 2. FeedRow fields
sub(
    '''	Index: number,
	Drawn: string, -- (Chat 42) what the row shows: "killer > icon > victim" (Inspect)
}''',
    '''	Index: number,
	Drawn: string, -- (Chat 42) what the row shows: "killer > icon > victim" (Inspect)
	Polished: boolean, -- (2026-10-08) a GameplayPolishing2.0 pill (template FeedStyle "Polishing2"): fitRow centres it
	WeaponWidth: number, -- (2026-10-08) the pill's gun slot width (the template Weapon's X scale)
	FitKiller: string, -- (2026-10-08) the names and pixel size the pill was last fitted to
	FitVictim: string,
	FitSize: Vector2,
}''',
)

# 3. Fields type
sub(
    '''		_rowStep: number,
''',
    '''		_rowStep: number,
		_rowHome: UDim2, -- (2026-10-08) the template row's position: slot 0, the others _rowStep under it
''',
)
sub(
    '''		_loadoutHome: { Position: UDim2, Anchor: Vector2 }?,
''',
    '''		_loadoutHome: { Position: UDim2, Anchor: Vector2 }?,
		-- (2026-10-08, user request, GameplayPolishing2.0) the gun in hand on the dark plate, and the Grenade /
		-- Leaderboard key bar (PC / console; touch keeps the Loadout slot row)
		_panel: GuiObject?,
		_panelGun: GuiObject?,
		_panelName: GuiObject?,
		_panelKey: string,
		_panelPops: { UIScale },
		_keyBar: GuiObject?,
''',
)

# 4. buildFeedRow: the old rows' repositioning only for non-pill rows; new fields
sub(
    '''	-- Wider weapon slot for the model (guns are long), names hugging it from both sides.
	local killer = Ui.gui(frame, "Killer")
	local victim = Ui.gui(frame, "Victim")
	if weapon ~= nil then
		weapon.Position = UDim2.fromScale(0.375, weapon.Position.Y.Scale)
		weapon.Size = UDim2.fromScale(0.2, weapon.Size.Y.Scale)
	end
	if killer ~= nil then
		killer.Position = UDim2.fromScale(0.03, killer.Position.Y.Scale)
		killer.Size = UDim2.fromScale(0.335, killer.Size.Y.Scale)
	end
	if victim ~= nil then
		victim.Position = UDim2.fromScale(0.64, victim.Position.Y.Scale)
		victim.Size = UDim2.fromScale(0.33, victim.Size.Y.Scale)
		for _, label in victim:GetChildren() do
			if label:IsA("TextLabel") then
				label.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	end
''',
    '''	-- Wider weapon slot for the model (guns are long), names hugging it from both sides. (2026-10-08) A
	-- GameplayPolishing2.0 pill keeps its authored slots: fitRow lays the group out when it is drawn.
	local polished = template:GetAttribute("FeedStyle") == "Polishing2"
	local killer = Ui.gui(frame, "Killer")
	local victim = Ui.gui(frame, "Victim")
	if weapon ~= nil and not polished then
		weapon.Position = UDim2.fromScale(0.375, weapon.Position.Y.Scale)
		weapon.Size = UDim2.fromScale(0.2, weapon.Size.Y.Scale)
	end
	if killer ~= nil and not polished then
		killer.Position = UDim2.fromScale(0.03, killer.Position.Y.Scale)
		killer.Size = UDim2.fromScale(0.335, killer.Size.Y.Scale)
	end
	if victim ~= nil then
		if not polished then
			victim.Position = UDim2.fromScale(0.64, victim.Position.Y.Scale)
			victim.Size = UDim2.fromScale(0.33, victim.Size.Y.Scale)
		end
		for _, label in victim:GetChildren() do
			if label:IsA("TextLabel") then
				label.TextXAlignment = Enum.TextXAlignment.Left
			end
		end
	end
''',
)
sub(
    '''		ItemId = nil,
		Index = index,
		Drawn = "",
	}
end''',
    '''		ItemId = nil,
		Index = index,
		Drawn = "",
		Polished = polished,
		WeaponWidth = if weapon ~= nil then weapon.Size.X.Scale else 0,
		FitKiller = "",
		FitVictim = "",
		FitSize = Vector2.zero,
	}
end''',
)

# 5. constructor fields
sub(
    '''		_rowStep = 0.547,
''',
    '''		_rowStep = 0.547,
		_rowHome = UDim2.new(),
''',
)
sub(
    '''		_loadoutHome = nil,
		_device = nil,''',
    '''		_loadoutHome = nil,
		_panel = Ui.gui(root, "WeaponPanel"),
		_panelGun = Ui.gui(root, "WeaponPanel.Gun"),
		_panelName = Ui.gui(root, "WeaponPanel.GunName"),
		_panelKey = "",
		_panelPops = {},
		_keyBar = Ui.gui(root, "KeyBar"),
		_device = nil,''',
)

# 6. constructor: row home; the plate's pops and empty name
sub(
    '''	if feedFrame ~= nil and template ~= nil then
		local second = Ui.gui(feedFrame, "Kill2")''',
    '''	if feedFrame ~= nil and template ~= nil then
		self._rowHome = template.Position
		local second = Ui.gui(feedFrame, "Kill2")''',
)
sub(
    '''	-- Hints the game does not have yet (Group 356: quick melee as well).
''',
    '''	-- (2026-10-08) the plate: the gun and its name pop in when the gun changes; no sample name before the first gun
	for _, part in { self._panelGun, self._panelName } do
		if part ~= nil then
			table.insert(self._panelPops, Ui.scaleOf(part, "PanelPop"))
		end
	end
	Ui.setText(self._panelName, "")

	-- Hints the game does not have yet (Group 356: quick melee as well).
''',
)

# 7. feedGroup (pure) + fitRow + drawRow
sub(
    '''local function drawRow(self: GameplayScreen, row: FeedRow, item: FeedModel.Item)
''',
    '''-- (2026-10-08, GameplayPolishing2.0) Where a pill's group goes, in the row's width: from the names' widths (as
-- measured) and the gun slot's, the group's left edge and the names' box widths. Names too long for FEED_SPAN share
-- it: a short one keeps its width, the other gets the rest (or half each). Pure.
function GameplayScreen.feedGroup(killerWidth: number, victimWidth: number, weaponWidth: number): (number, number, number)
	local space = math.max(FEED_SPAN - weaponWidth - 2 * FEED_SPACE, 0.1)
	if killerWidth + victimWidth > space then
		local half = space / 2
		if killerWidth <= half then
			victimWidth = space - killerWidth
		elseif victimWidth <= half then
			killerWidth = space - victimWidth
		else
			killerWidth, victimWidth = half, half
		end
	end
	return 0.5 - (killerWidth + victimWidth + weaponWidth + 2 * FEED_SPACE) / 2, killerWidth, victimWidth
end

-- (2026-10-08) A pill's names and gun as one group centred in the pill, as in the design: each name's box shrinks
-- to its text (measured as drawn: TextBounds at the row's height), the gun's slot between them (feedGroup). Not on
-- screen yet (no TextBounds): the boxes stay as they are and the next frame tries again; fitted again when a name
-- or the row's size changes.
local function fitRow(row: FeedRow)
	local killer, victim, weapon = row.Killer, row.Victim, row.Weapon
	local killerText, victimText = Ui.textLabel(killer), Ui.textLabel(victim)
	if killer == nil or victim == nil or weapon == nil or killerText == nil or victimText == nil then
		return
	end
	local size = row.Frame.AbsoluteSize
	if size.X <= 0 or (row.FitSize == size and row.FitKiller == killerText.Text and row.FitVictim == victimText.Text) then
		return
	end
	local space = math.max(FEED_SPAN - row.WeaponWidth - 2 * FEED_SPACE, 0.1)
	local sizes = { killer.Size, victim.Size }
	local widths = {}
	for index, box in { killer, victim } do
		local label = if index == 1 then killerText else victimText
		box.Size = UDim2.fromScale(space, box.Size.Y.Scale) -- measured at its widest
		local bounds = label.TextBounds.X
		if bounds <= 0 and label.Text ~= "" then
			killer.Size, victim.Size = sizes[1], sizes[2]
			return
		end
		widths[index] = if label.Text == "" then 0 else bounds / size.X + FEED_TEXT_PAD
	end
	local left, killerWidth, victimWidth = GameplayScreen.feedGroup(widths[1], widths[2], row.WeaponWidth)
	killer.Position = UDim2.fromScale(left + killerWidth / 2, killer.Position.Y.Scale)
	killer.Size = UDim2.fromScale(killerWidth, killer.Size.Y.Scale)
	local gunLeft = left + killerWidth + FEED_SPACE
	weapon.Position = UDim2.fromScale(gunLeft + row.WeaponWidth / 2, weapon.Position.Y.Scale)
	local victimLeft = gunLeft + row.WeaponWidth + FEED_SPACE
	victim.Position = UDim2.fromScale(victimLeft + victimWidth / 2, victim.Position.Y.Scale)
	victim.Size = UDim2.fromScale(victimWidth, victim.Size.Y.Scale)
	row.FitKiller = killerText.Text
	row.FitVictim = victimText.Text
	row.FitSize = size
end

local function drawRow(self: GameplayScreen, row: FeedRow, item: FeedModel.Item)
''',
)
sub(
    '''	Ui.setTextColor(row.Victim, lighten(store:TeamColor(item.VictimTeam), 0.25):Lerp(Color3.fromRGB(150, 150, 160), 0.35))
''',
    '''	-- (2026-10-08) a pill shows the victim in their full team ink, as the design does
	local victimInk = lighten(store:TeamColor(item.VictimTeam), 0.25)
	Ui.setTextColor(row.Victim, if row.Polished then victimInk else victimInk:Lerp(Color3.fromRGB(150, 150, 160), 0.35))
''',
)
sub(
    '''		local shown = item.ModelId ~= nil and WeaponIcon.Set(weapon, item.ModelId, FEED_ICON_SIZE)
''',
    '''		-- (2026-10-08) a pill draws the gun as the weapon bar does: its white sketch
		local shown = item.ModelId ~= nil and WeaponIcon.Set(weapon, item.ModelId, FEED_ICON_SIZE, if row.Polished then "Sketch" else nil)
''',
)
sub(
    '''		outline.Color = if item.Mine then YELLOW else WHITE
		outline.Transparency = if item.Mine then 0 else 0.6
	end
end''',
    '''		outline.Color = if item.Mine then YELLOW else WHITE
		outline.Transparency = if item.Mine then 0 elseif row.Polished then 0.5 else 0.6
	end
	if row.Polished then
		fitRow(row)
	end
end

-- (2026-10-08) Pills drawn before they were on screen, or resized, are fitted again (cheap when nothing changed).
function GameplayScreen._fitFeed(self: GameplayScreen)
	for _, row in self._rows do
		if row.Polished and row.ItemId ~= nil then
			fitRow(row)
		end
	end
end''',
)

# 8. _layoutFeed from the template row's position
sub(
    '''		local target = UDim2.new(0, 0, slot * self._rowStep, 0)
''',
    '''		local target = self._rowHome + UDim2.fromScale(0, slot * self._rowStep)
''',
)

# 9. SetMapOpen
sub(
    '''	local touch = self._device == "Touch"
	if self._controls ~= nil then
		(self._controls :: GuiObject).Visible = not open and not touch
	end
	if self._actions ~= nil then
		(self._actions :: GuiObject).Visible = not open and not touch
	end
	-- (2026-10-06) on touch the loadout row (bottom centre) steps aside too: the map's key bar sits there
	if self._loadout ~= nil then
		(self._loadout :: GuiObject).Visible = not (open and touch)
	end
	if self._toast ~= nil and open then''',
    '''	self:_showParts()
	if self._toast ~= nil and open then''',
)

# 10. the gun in hand (after _stepItems)
sub(
    '''-- (2026-10-06) The slots' key caps where the designer put them, whatever the slot's grow (active / idle tween)
''',
    '''-- (2026-10-08, user request, GameplayPolishing2.0) The gun in hand on the dark plate (PC / console; touch keeps
-- the slot row): the active slot's weapon as a white sketch, as on the weapon bar, its name underneath, both
-- popping in when the gun changes.
function GameplayScreen._stepPanel(self: GameplayScreen, entry: Combatant?)
	if self._panel == nil then
		return
	end
	local weaponId = if entry ~= nil then GameplayScreen.slotWeapon(entry, entry.ActiveSlot or 1) else nil
	local key = tostring(weaponId)
	if key == self._panelKey then
		return
	end
	local first = self._panelKey == ""
	self._panelKey = key
	local gun = self._panelGun
	if gun ~= nil then
		WeaponIcon.Set(gun, weaponId, PANEL_ICON_SIZE, "Sketch")
	end
	Ui.setText(self._panelName, if weaponId ~= nil then Catalog.weapon(weaponId).Name else "")
	if not first and weaponId ~= nil and not UiFx.IsReducedMotion() then
		for _, pop in self._panelPops do
			pop.Scale = PANEL_POP_FROM
			tween(pop, PANEL_POP_TIME, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

-- (2026-10-06) The slots' key caps where the designer put them, whatever the slot's grow (active / idle tween)
''',
)

# 11. _stepDevice: visibility + the key bar's caps
sub(
    '''	self._device = device
	local touch = device == "Touch"
	if self._controls ~= nil then
		(self._controls :: GuiObject).Visible = not touch and not self._mapOpen
	end
	if self._actions ~= nil then
		(self._actions :: GuiObject).Visible = not touch and not self._mapOpen
	end
	if self._loadout ~= nil then
		(self._loadout :: GuiObject).Visible = not (touch and self._mapOpen)
	end
	local root = self._root
	for _, pair in { { "Controls.SettingsKey", "Settings" }, { "Actions.ReloadKey", "Reload" }, { "Actions.MapKey", "Map" } } do''',
    '''	self._device = device
	local touch = device == "Touch"
	self:_showParts()
	local root = self._root
	-- (2026-10-08) the key bar: Grenade = the sub weapon's key (G), Leaderboard = the scoreboard's (TAB / VIEW)
	for _, pair in {
		{ "Controls.SettingsKey", "Settings" },
		{ "Actions.ReloadKey", "Reload" },
		{ "Actions.MapKey", "Map" },
		{ "KeyBar.GrenadeShortcut.GrenadeKey", "SubWeapon" },
		{ "KeyBar.LeaderboardShortcut.LeaderboardKey", "Scoreboard" },
	} do''',
)
sub(
    '''-- (Group 356) A column loadout (the slots stacked, taller than wide) becomes a row of its slots on touch, at the
''',
    '''-- (2026-10-08) Which right-hand parts show. PC / console: the Settings hint, the gun in hand on its plate and the
-- Grenade / Leaderboard bar (the open map hides the hint and the bar; the plate stays, as the slot column did).
-- Touch: the tappable slot row (hidden under the open map: its key bar sits there). A HUD without the plate (older
-- templates) keeps its slot column, and its old hint row while it has no key bar.
function GameplayScreen._showParts(self: GameplayScreen)
	local touch = self._device == "Touch"
	local open = self._mapOpen
	local panel = self._panel
	if self._controls ~= nil then
		(self._controls :: GuiObject).Visible = not touch and not open
	end
	if self._actions ~= nil then
		(self._actions :: GuiObject).Visible = not touch and not open and self._keyBar == nil
	end
	if self._keyBar ~= nil then
		(self._keyBar :: GuiObject).Visible = not touch and not open
	end
	if panel ~= nil then
		panel.Visible = not touch
	end
	if self._loadout ~= nil then
		(self._loadout :: GuiObject).Visible = if panel ~= nil then touch and not open else not (touch and open)
	end
end

-- (Group 356) A column loadout (the slots stacked, taller than wide) becomes a row of its slots on touch, at the
''',
)

# 12. Step
sub(
    '''	if #self._feed:Step(frame.Now) > 0 then
		self:_layoutFeed(true)
	end
''',
    '''	if #self._feed:Step(frame.Now) > 0 then
		self:_layoutFeed(true)
	end
	self:_fitFeed()
''',
)
sub(
    '''	self:_stepItems(entry)
	self:_pinKeycaps()''',
    '''	self:_stepItems(entry)
	self:_stepPanel(entry)
	self:_pinKeycaps()''',
)

# 13. Inspect
sub(
    '''	Hints: { [string]: string },
''',
    '''	Hints: { [string]: string },
	-- (2026-10-08) the gun in hand on the plate (nil: the HUD has no plate) and whether the slot column / row shows
	Panel: { Weapon: string?, Name: string, Shown: boolean }?,
	LoadoutShown: boolean,
''',
)
sub(
    '''	local hints: { [string]: string } = {}
	for _, path in { "Controls.SettingsKey", "Actions.ReloadKey", "Actions.MapKey", "Actions.ScoreboardKey", "Controls.EmoteKey" } do
		local hint = Ui.gui(self._root, path)
		local key = Ui.find(self._root, path .. ".Keycap.Key")
		hints[path] = if hint ~= nil and hint.Visible and (hint.Parent :: GuiObject).Visible and key ~= nil and key:IsA("TextLabel")
			then key.Text
			else "(hidden)"
	end''',
    '''	local hints: { [string]: string } = {}
	local function shown(node: GuiObject): boolean -- (2026-10-08) every frame up to the screen's root is visible
		local current: Instance? = node
		while current ~= nil and current ~= self._root do
			if current:IsA("GuiObject") and not current.Visible then
				return false
			end
			current = current.Parent
		end
		return true
	end
	for _, path in {
		"Controls.SettingsKey",
		"Actions.ReloadKey",
		"Actions.MapKey",
		"Actions.ScoreboardKey",
		"Controls.EmoteKey",
		"KeyBar.GrenadeShortcut.GrenadeKey",
		"KeyBar.LeaderboardShortcut.LeaderboardKey",
	} do
		local hint = Ui.gui(self._root, path)
		local key = Ui.find(self._root, path .. ".Keycap.Key")
		hints[path] = if hint ~= nil and shown(hint) and key ~= nil and key:IsA("TextLabel") then key.Text else "(hidden)"
	end
	local panel = self._panel
	local panelView = if panel ~= nil
		then {
			Weapon = if self._panelKey ~= "" and self._panelKey ~= "nil" then self._panelKey else nil,
			Name = Ui.getText(self._panelName),
			Shown = shown(panel),
		}
		else nil''',
)
sub(
    '''		Hints = hints,
		MapKey =''',
    '''		Hints = hints,
		Panel = panelView,
		LoadoutShown = self._loadout ~= nil and shown(self._loadout :: GuiObject),
		MapKey =''',
)

# 14. header
sub(
    '''the special's charge; a screen that still has one is still driven), and the live screen's AmmoCount is false: the
ink bar beside the reticle is the only ammo gauge.
]]''',
    '''the special's charge; a screen that still has one is still driven), and the live screen's AmmoCount is false: the
ink bar beside the reticle is the only ammo gauge.
(2026-10-08, user request, Figma GameplayPolishing2.0) KillFeed rows are the design's pills (Kill1 FeedStyle
"Polishing2"): killer, the gun's white sketch (as on the weapon bar) and victim centred as one group, both names
in full team ink. WeaponPanel = the gun in hand on the dark plate (its sketch, its name underneath, a pop when it
changes) and KeyBar = "Grenade G" / "Leaderboard TAB" (KeyHints SubWeapon / Scoreboard): PC / console, where they
replace the slot column and the Actions hint row; touch keeps the tappable slot row.
]]''',
)

(HERE / "GameplayScreen.lua").write_text(src)
print("ok", len(src))
