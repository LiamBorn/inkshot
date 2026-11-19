# Exact-text edits that turn GameplayScreen.original.lua (Studio, 2026-10-04 before the swap) into
# GameplayScreen.lua for the Group 353 HUD. Each `old` must occur exactly once (unless "all").
EDITS = [
# 1 header
(r"""	GameplayScreen — drives the designer's GameplayHUDScreen while the player is deployed in a round
	(Documentation/WAVE_H.md §1, §5 Chat 34):

	  ModeLabel        mode name + goal ("TEAM DEATHMATCH" / "First to 100!"; the goal label is a runtime
	                   copy of the mode text)
	  Top.TopBar       the viewer's team left / the other right, in the match palette's inks (white art
	                   coloured with UiFx.Gradient; the colour-blind remap rewrites those inks on this
	                   client), score pops, the leader's glow; Timer m:ss (yellow in the last minute, red
	                   pulses in the last ten seconds) from RotationState.RoundEndsAt / MatchEndsAt
	  Top.Roster       the TOP-10 KILL BAR (KillBarModel): the ten slot frames are cards that move to their
	                   rank's slot (smooth reorder), avatar headshot (AvatarUserId, else the record UserId,
	                   else initials), ring in the team ink, kills below, the viewer's number yellow, a cross
	                   while splatted; slot 10 shows the viewer with the real rank when outside the top 10""",
r"""	GameplayScreen — drives the designer's GameplayHUDScreen while the player is deployed in a round
	(Documentation/WAVE_H.md §1, §5 Chat 34). Since 2026-10-04 (user request) that screen is Figma Group 353
	(the grey metal HUD); the Group 307 screen it replaced is kept in StarterGui.UI.Drafts:

	  ModeLabel        mode name ("TEAM DEATHMATCH")
	  Top.GoalLabel    the goal ("First to 100!", as written); a screen without one gets a runtime copy of
	                   the mode text under the mode name (upper case, yellow)
	  Top.TopBar       the viewer's team left / the other right, the plates in the match palette's inks
	                   (grey or white art coloured with UiFx.Gradient; the colour-blind remap rewrites those
	                   inks on this client), score pops, the leader's glow; Timer m:ss (yellow in the last
	                   minute, red pulses in the last ten seconds) from RotationState.RoundEndsAt / MatchEndsAt
	  Top.Roster       the TOP-10 KILL BAR (KillBarModel): the ten slot frames are cards that move to their
	                   rank's slot (smooth reorder), avatar headshot (AvatarUserId, else the record UserId,
	                   else initials), badge in the team ink, kills below, the viewer's number yellow, a cross
	                   while splatted; slot 10 shows the viewer with the real rank when outside the top 10
	  (TeamColors)     the screen's attribute: false keeps the plates and badges in their authored colours""", 1),
(r"""	  Crosshair        reticle (enemy-hover tint, bloom), ink tank fill (predicted ink, low-ink pulse), ammo
	                   "28 | 90" + reload bar (runtime copies of the Points text), "+Np" score pop
	  Loadout          Item1-3 = Primary / Secondary / Utility (weapon model icons, active slot raised,
	                   click / tap = switch slot), SpecialBtn (charge colour, ready glow + drips + shine,
	                   key cap), HealthBar (smooth, damage ghost + flash, HP number)""",
r"""	  Crosshair        reticle (enemy-hover tint, bloom), ammo "28 | 90" + reload bar (runtime copies of the
	                   Points text), "+Np" score pop
	  InkTank          the ink tank's fill (InkTank.Bar.Fill, or Crosshair.InkTank.Fill): predicted ink,
	                   low-ink pulse
	  Loadout          Item1-3 = Primary / Secondary / Utility (weapon model icons, active slot raised,
	                   click / tap = switch slot), SpecialBtn when the screen has one (charge colour, ready
	                   glow + drips + shine, key cap), HealthBar (smooth, damage ghost + flash, HP number)""", 1),
# 2 fields
("""		_connections: { RBXScriptConnection },
		_mode: GuiObject?,
		_goal: GuiObject?,
""", """		_connections: { RBXScriptConnection },
		_teamColors: boolean,
		_mode: GuiObject?,
		_goal: GuiObject?,
		_goalUpper: boolean,
""", 1),
# 3 feed row ink from the Band
("""-- (Chat 42) The colour a feed row shows behind its icon: the designer's row is white art darkened by a
-- UIGradient (a pictogram's holes take this ink, so they read as holes).
local function rowInk(frame: GuiObject): Color3
	local base = frame.BackgroundColor3
""", """-- (Chat 42) The colour a feed row shows behind its icon: the designer's row (Group 353: its Band) is white
-- art darkened by a UIGradient (a pictogram's holes take this ink, so they read as holes).
local function rowInk(row: GuiObject): Color3
	local band = row:FindFirstChild("Band")
	local frame = if band ~= nil and band:IsA("GuiObject") then band else row
	local base = frame.BackgroundColor3
""", 1),
# 4 initials centred whatever the rank text's alignment
("""		label.ZIndex = well.ZIndex + 1
		label.Text = ""
""", """		label.ZIndex = well.ZIndex + 1
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = ""
""", 1),
# 5 construction
("""		_connections = {},
		_mode = Ui.gui(root, "ModeLabel.Mode"),
		_goal = nil,
""", """		_connections = {},
		_teamColors = gui:GetAttribute("TeamColors") ~= false,
		_mode = Ui.gui(root, "ModeLabel.Mode"),
		_goal = Ui.gui(root, "Top.GoalLabel.Goal"),
		_goalUpper = false,
""", 1),
("""		_inkFill = Ui.gui(root, "Crosshair.InkTank.Fill"),
""", """		_inkFill = Ui.gui(root, "Crosshair.InkTank.Fill") or Ui.gui(root, "InkTank.Bar.Fill"),
""", 1),
("""	-- Goal text under the mode name.
	local mode = self._mode
	if mode ~= nil then
		local goal = copyText(mode, "Goal")
		if goal ~= nil then
""", """	-- Goal text: the designer's GoalLabel, else a copy of the mode text under the mode name.
	local mode = self._mode
	Ui.setText(self._goal, "")
	if mode ~= nil then
		local goal = if self._goal == nil then copyText(mode, "Goal") else nil
		if goal ~= nil then
""", 1),
("""			Ui.setText(goal, "")
			self._goal = goal
		end
""", """			Ui.setText(goal, "")
			self._goal = goal
			self._goalUpper = true
		end
""", 1),
# 6 HP number style source
("""		local slotText = Ui.gui(root, "Loadout.Item1Btn.Slot")
		local value = copyText(slotText, "Value", health)
		if value ~= nil then
""", """		-- (Group 353 has no slot numbers: the HP number then copies the crosshair's Points text)
		local slotText = Ui.gui(root, "Loadout.Item1Btn.Slot") or Ui.gui(root, "Crosshair.Points.Label")
		local value = copyText(slotText, "Value", health)
		if value ~= nil then
			Ui.setTextColor(value, WHITE)
""", 1),
# 7 goal case
("""	Ui.setText(self._goal, if goal ~= nil then string.upper(goal) else "")
""", """	Ui.setText(self._goal, if goal == nil then "" elseif self._goalUpper then string.upper(goal) else goal)
""", 1),
# 8 TeamColors: plates
("""local function stepSide(side: Side, teamId: number, store: Store, leading: boolean)
	if side.Box == nil then
		return
	end
	local color = store:TeamColor(teamId)
	if side.TeamId ~= teamId or side.Color ~= color then
		side.TeamId = teamId
		side.Color = color
		paint(side.Blob, lighten(color, 0.08))
		for _, drip in side.Drips do
			paint(drip, color)
		end
		if side.Glow ~= nil then
			side.Glow.ImageColor3 = color
		end
	end
""", """local function stepSide(side: Side, teamId: number, store: Store, leading: boolean, tint: boolean)
	if side.Box == nil then
		return
	end
	local color = store:TeamColor(teamId)
	if side.TeamId ~= teamId or side.Color ~= color then
		side.TeamId = teamId
		side.Color = color
		if tint then
			paint(side.Blob, lighten(color, 0.08))
			for _, drip in side.Drips do
				paint(drip, color)
			end
			if side.Glow ~= nil then
				side.Glow.ImageColor3 = color
			end
		end
	end
""", 1),
("""	stepSide(self._left, leftId, store, leftScore > rightScore)
	stepSide(self._right, rightId, store, rightScore > leftScore)
""", """	stepSide(self._left, leftId, store, leftScore > rightScore, self._teamColors)
	stepSide(self._right, rightId, store, rightScore > leftScore, self._teamColors)
""", 1),
# 9 TeamColors: kill bar badges
("""local function drawCard(card: Card, slot: KillBarModel.Slot, store: Store)
""", """local function drawCard(card: Card, slot: KillBarModel.Slot, store: Store, tint: boolean)
""", 1),
("""	card.Key = key
	paint(card.Blob, lighten(color, 0.1))
	paint(card.Drip, color)
""", """	card.Key = key
	if tint then
		paint(card.Blob, lighten(color, 0.1))
		paint(card.Drip, color)
	end
""", 1),
("""drawCard(card, slot, store)
""", """drawCard(card, slot, store, self._teamColors)
""", 2),
# 10 the map hides the ink tank too
("""-- While the stage map is open the map is the focus: the top cluster, feed, crosshair and hints step aside
-- (the loadout and health stay).
""", """-- While the stage map is open the map is the focus: the top cluster, feed, crosshair, ink tank and hints step
-- aside (the loadout and health stay).
""", 1),
("""	for _, path in { "ModeLabel", "Top", "KillFeed", "Crosshair" } do
""", """	for _, path in { "ModeLabel", "Top", "KillFeed", "Crosshair", "InkTank" } do
""", 1),
]

# 11 placeholders hidden at construction (UiScreens Transitions record transparencies when a fade starts and
#    write them back when it ends: the first Step runs during the first fade-in, so its writes were undone)
EDITS += [
("""	local weapon = Ui.image(frame, "Weapon")
""", """	local weapon = Ui.image(frame, "Weapon")
	if weapon ~= nil then
		-- the authored icon is a placeholder, hidden before the screen's first fade records its transparencies
		-- (UiScreens Transitions write the recorded values back when a fade ends)
		weapon.ImageTransparency = 1
	end
""", 1),
("""			clearPlate(item.Well)
			table.insert(self._items, item)
""", """			clearPlate(item.Well)
			if item.Weapon ~= nil then
				-- the authored art is a placeholder (the model shows), hidden before the screen's first fade
				-- records its transparencies (as the feed rows' icons)
				(item.Weapon :: ImageLabel).ImageTransparency = 1
			end
			table.insert(self._items, item)
""", 1),
]
