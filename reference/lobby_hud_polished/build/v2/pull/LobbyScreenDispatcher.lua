--!strict
--[[
	LobbyScreen binder (designer screen "LobbyScreen", Documentation/WAVE_H.md §1 / §2; Figma Group 367 since
	2026-10-05, Group 315 before it):
	  Screen.SideButtons  LoadoutBtn -> Loadout, ShopBtn -> Shop, InventoryBtn -> "soon" wobble (no screen yet)
	  Screen.BottomPlates LimePlate = SPAWN: its pill shows the device prompt ("Press F" / "Press X" / "Tap to
	                      Spawn"), "Spawning..." while a deploy is in flight, "Next round..." while the next map
	                      loads. OrangePlate (Game modes) and PurplePlate (Pass) have no screen yet: a plate the
	                      design labels (a "Title": Group 367's GAMEMODES / PASS) shows "Soon" on its pill and
	                      wobbles "soon" on click; an unlabelled one (Group 315) is hidden
	  Screen.Currency     (Group 367) Gems / Coins rows: Counter = the player's coins (SetCurrency; gems show 0,
	                      the game has none yet), AddBtn -> "soon" wobble
	Runtime additions (clone only): the SPAWN title on the lime plate when the design has none, a settings button
	(top right, the designer close-button art with a gear; key hint K / MENU), the notice line above the plates.
	White side-button drips (Group 315) get the lobby ink gradient. Entrance: the side buttons and then the
	currency rows slide in one after another and the plates rise; exit (deploy): they slide out and drop. A
	coin change counts up. Button drips rest hidden (the UiFx default) and run out on hover / selection.
	Gamepad: selection starts on SPAWN; the side buttons and the + buttons form a column, the plates a row.
	(Chat 43) VOTE plate: while a map vote runs and the lobby shows (its panel was closed with X), the orange
	plate shows "VOTE" with the vote's seconds on its pill; click / tap / gamepad A reopens the vote panel
	(actions.Vote). A labelled orange plate (GAMEMODES) hops as it turns into VOTE and goes back to GAMEMODES /
	"Soon" after the vote; Group 315's hidden one rises in with a runtime title and a copy of SPAWN's pill label.
	It sits left of SPAWN for gamepads and is the lobby's default selection while it shows.
	(2026-10-12, the Lobby HUD build) A screen with Screen.Hotbar is the LobyHUD design (Figma LobyHUD, 708:146): its
	own binder, LobbyScreen.Hud (same Binder interface, plus SetBadge / SetOwned / SetRoster / Step), takes it.
	reference/lobby_hud_live/CHANGES.md
	(2026-10-19, LobbyHUDNew build) A screen whose gui attribute Version is "LobbyHUDNew" (Figma InkShot LobbyHUDNew,
	1049:606) is bound by LobbyScreen.HudNew (same interface as Hud, plus the party row, the version line, the goo trail
	and the focus step-back); Hud keeps the parked LobyHUD design. reference/lobby_hud_new/build/CHANGES.md
	(2026-11-02, LobbyHUDNewPolished build) A screen whose gui attribute Version is "LobbyHUDNewPolished" (Figma InkShot
	LobbyHUDNewPolished 1256:83 + Leaderboard 1443:69 + TopBar 1522:1791) is bound by LobbyScreen.HudPolished (HudNew's
	interface; it hosts LobbyScreen.HudCorner: the status line, the players list, the top bar); HudNew keeps the parked
	LobbyHUDNew design. reference/lobby_hud_polished/build/lead/CHANGES.md
]]

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Parent.Common)
local ShopModel = require(script.Parent.Parent.ShopModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)

export type Actions = {
	Open: (screen: string) -> (),
	Deploy: () -> (),
	Settings: () -> (),
	Soon: (button: GuiObject, what: string) -> (),
	Vote: (() -> ())?, -- (Chat 43) the VOTE plate: reopen the map vote panel
}

export type Binder = {
	Gui: ScreenGui,
	Spawn: GuiButton?,
	Vote: GuiButton?, -- (Chat 43)
	SetSpawn: (self: Binder, state: string, enabled: boolean, prompt: string) -> (),
	SetVote: (self: Binder, shown: boolean, text: string?) -> (), -- (Chat 43)
	SetCurrency: (self: Binder, coins: number, gems: number?) -> (),
	SetHints: (self: Binder, settingsKey: string) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	PlayIntro: (self: Binder) -> (),
	PlayExit: (self: Binder) -> (),
	EnsureRest: (self: Binder) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

local LobbyScreen = {}

LobbyScreen.SideButtons = table.freeze({ "LoadoutBtn", "ShopBtn", "InventoryBtn" })
LobbyScreen.Plates = table.freeze({ "OrangePlate", "LimePlate", "PurplePlate" }) -- left to right
-- plates without a screen yet: shown as "soon" when the design labels them (Group 367), else hidden (Group 315)
LobbyScreen.SoonPlates = table.freeze({ OrangePlate = "Game modes", PurplePlate = "Pass" } :: { [string]: string })
LobbyScreen.SoonPill = "Soon"
LobbyScreen.Currencies = table.freeze({ "Gems", "Coins" }) -- Screen.Currency rows, top to bottom
LobbyScreen.SoonCurrency = table.freeze({ Gems = "Gems", Coins = "Buying coins" } :: { [string]: string }) -- their + buttons
LobbyScreen.SpawnTitle = "SPAWN"
LobbyScreen.VotePlate = "OrangePlate" -- (Chat 43) shows as VOTE while a map vote runs
-- SPAWN's shine (user reference 2026-10-06): a soft white band sweeps across the plate every 2 s (a 0.8 s
-- pass at an even speed) while SPAWN can be pressed. Its shape is the plate art's "ShineMask" attribute,
-- a white silhouette of the coloured art; art without one (Group 315) gets no shine.
LobbyScreen.SpawnShine = table.freeze({
	Period = 2,
	Sweep = 0.8,
	Easing = Enum.EasingStyle.Linear,
	Width = 0.2,
	Strength = 1,
	Rotation = 20,
})
LobbyScreen.VoteTitle = "VOTE"
LobbyScreen.GearGlyph = "⚙"

local SPAWN_TEXT: { [string]: string } = {
	Spawning = "Spawning...",
	Loading = "Next round...",
	Waiting = "Round over",
	Off = "",
}

local SLIDE_OUT = UDim2.fromScale(-1.6, 0) -- side buttons / currency rows: off the left edge (own widths)
local PLATE_DROP = UDim2.fromScale(0, 1.5) -- plates: below the bottom edge (BottomPlates heights)
local VOTE_HOP = UDim2.fromScale(0, 0.3) -- the labelled orange plate hops as it turns into VOTE
local COUNT_TIME = 0.6 -- seconds a changed coin count takes to count up / down

local function settingsButton(gui: ScreenGui, closeArt: GuiButton?): GuiButton?
	local screen = gui:FindFirstChild("Screen")
	if screen == nil then
		return nil
	end
	local existing = screen:FindFirstChild("LobbySettingsBtn")
	if existing ~= nil and existing:IsA("GuiButton") then
		return existing
	end
	local button: GuiButton
	if closeArt ~= nil then
		button = closeArt:Clone()
		local icon = button:FindFirstChild("Icon")
		if icon ~= nil and icon:IsA("GuiObject") then
			icon.Visible = false
		end
	else
		local plain = Instance.new("TextButton")
		plain.Text = ""
		plain.BackgroundTransparency = 1
		plain.AnchorPoint = Vector2.new(1, 0)
		plain.Position = UDim2.fromScale(0.958, 0.0435)
		plain.Size = UDim2.fromScale(0.0553, 0.101)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 0.97
		aspect.Parent = plain
		button = plain
	end
	button.Name = "LobbySettingsBtn"
	button:SetAttribute("LobbyRuntime", true)
	Common.label(button, {
		Name = "Gear",
		Text = LobbyScreen.GearGlyph,
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(0.62, 0.62),
		ZIndex = 8,
		Stroke = 0,
	})
	button.Parent = screen
	return button
end

-- A plate's key-hint label: Pill.PressF.
local function pillLabel(plate: Instance?): TextLabel?
	local pill = if plate ~= nil then plate:FindFirstChild("Pill") else nil
	local label = if pill ~= nil then pill:FindFirstChild("PressF") else nil
	return if label ~= nil and label:IsA("TextLabel") then label else nil
end

function LobbyScreen.new(gui: ScreenGui, actions: Actions, closeArt: GuiButton?): Binder
	local screen = gui:WaitForChild("Screen", 5)
	-- (2026-11-02) the LobbyHUDNewPolished design; rollback = the parked LobbyHUDNew template (HudNew below)
	if gui:GetAttribute("Version") == "LobbyHUDNewPolished" and script:FindFirstChild("HudPolished") ~= nil then
		return require(script.HudPolished).new(gui, actions, closeArt) :: any
	end
	-- (2026-10-19) the LobbyHUDNew design; rollback = the parked LobyHUD template (no Version: Hud below)
	if gui:GetAttribute("Version") == "LobbyHUDNew" and script:FindFirstChild("HudNew") ~= nil then
		return require(script.HudNew).new(gui, actions, closeArt) :: any
	end
	if screen ~= nil and screen:FindFirstChild("Hotbar") ~= nil then
		return require(script.Hud).new(gui, actions, closeArt) :: any -- (2026-10-12) the LobyHUD design
	end
	local side = Common.find(gui, "Screen.SideButtons")
	local plates = Common.find(gui, "Screen.BottomPlates")
	local currency = Common.find(gui, "Screen.Currency")
	local spawn = if plates ~= nil then plates:FindFirstChild("LimePlate") else nil
	local spawnButton: GuiButton? = if spawn ~= nil and spawn:IsA("GuiButton") then spawn else nil
	local connections: { any } = {}
	local tweens: { Tween } = {}
	local rest: { [GuiObject]: UDim2 } = {}
	local sideButtons: { GuiObject } = {}
	local slideIns: { GuiObject } = {} -- the side buttons, then the currency rows: in from the left
	local risers: { GuiObject } = {} -- the plates shown at rest: up from below
	local riseDelay: { [GuiObject]: number } = {}
	local addButtons: { GuiObject } = {}
	local counters: { [string]: Instance } = {}

	-- the plates: SPAWN, and the labelled plates without a screen ("soon"); unlabelled ones hide
	local soonPlates: { [string]: GuiButton } = {}
	for index, name in LobbyScreen.Plates do
		local plate = if plates ~= nil then plates:FindFirstChild(name) else nil
		if plate == nil or not plate:IsA("GuiButton") then
			continue
		end
		if LobbyScreen.SoonPlates[name] ~= nil then
			if plate:FindFirstChild("Title") == nil then
				plate.Visible = false
				continue
			end
			soonPlates[name] = plate
			local label = pillLabel(plate)
			if label ~= nil then
				UiFx.SetText(label, LobbyScreen.SoonPill)
			end
		end
		rest[plate] = plate.Position
		riseDelay[plate] = 0.1 + (index - 1) * 0.06
		table.insert(risers, plate)
	end

	if side ~= nil then
		for _, name in LobbyScreen.SideButtons do
			local button = side:FindFirstChild(name)
			if button ~= nil and button:IsA("GuiButton") then
				table.insert(sideButtons, button)
				table.insert(slideIns, button)
				rest[button] = button.Position
				for _, child in button:GetChildren() do
					if child:IsA("ImageLabel") and string.match(child.Name, "^Drip%d*$") ~= nil then
						UiFx.Gradient(child, Common.LobbyInk, { Amount = 0.3 })
					end
				end
			end
		end
	end

	local function on(button: Instance?, callback: () -> ())
		if button ~= nil and button:IsA("GuiButton") then
			local handle = UiFx.Button(button)
			table.insert(connections, handle.Activated:Connect(callback))
		end
	end

	on(if side ~= nil then side:FindFirstChild("LoadoutBtn") else nil, function()
		actions.Open("Loadouts")
	end)
	on(if side ~= nil then side:FindFirstChild("ShopBtn") else nil, function()
		actions.Open("Shop")
	end)
	local inventory = if side ~= nil then side:FindFirstChild("InventoryBtn") else nil
	on(inventory, function()
		if inventory ~= nil and inventory:IsA("GuiObject") then
			actions.Soon(inventory, "Inventory")
		end
	end)

	-- (Group 367) the currency rows: their counters (SetCurrency) and + buttons ("soon")
	if currency ~= nil then
		for _, name in LobbyScreen.Currencies do
			local row = currency:FindFirstChild(name)
			if row == nil or not row:IsA("GuiObject") then
				continue
			end
			rest[row] = row.Position
			table.insert(slideIns, row)
			local counter = row:FindFirstChild("Counter")
			if counter ~= nil then
				counters[name] = counter
			end
			local add = row:FindFirstChild("AddBtn")
			if add ~= nil and add:IsA("GuiButton") then
				table.insert(addButtons, add)
				local what = LobbyScreen.SoonCurrency[name] or name
				on(add, function()
					actions.Soon(add, what)
				end)
			end
		end
	end

	-- SPAWN's title: the designer's (Group 367), else a runtime label on the plate art (Group 315)
	local spawnTitle: Instance? = nil
	if spawnButton ~= nil then
		local designed = spawnButton:FindFirstChild("Title")
		if designed ~= nil then
			Common.setLabel(designed, LobbyScreen.SpawnTitle)
			spawnTitle = designed
		else
			local plateArt = spawnButton:FindFirstChild("Plate")
			spawnTitle = Common.label(if plateArt ~= nil then plateArt else spawnButton, {
				Name = "SpawnTitle",
				Text = LobbyScreen.SpawnTitle,
				Position = UDim2.fromScale(0.5, 0.47),
				Size = UDim2.fromScale(0.62, 0.42),
				ZIndex = 6,
				Stroke = 3.5,
			})
		end
		local handle = UiFx.Button(spawnButton, { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			actions.Deploy()
		end))
	end

	-- SPAWN's shine (LobbyScreen.SpawnShine): on while SPAWN can be pressed (SetSpawn), off on Destroy
	local spawnArt: Instance? = if spawnButton ~= nil then spawnButton:FindFirstChild("Plate") else nil
	local shineMask: any = if spawnArt ~= nil then spawnArt:GetAttribute("ShineMask") else nil
	local spawnShine: UiFx.Shine? = nil
	local function setShine(on: boolean)
		if on and spawnShine == nil then
			if spawnArt ~= nil and spawnArt:IsA("ImageLabel") and type(shineMask) == "string" and shineMask ~= "" then
				local options = table.clone(LobbyScreen.SpawnShine) :: any
				options.Mask = shineMask
				spawnShine = UiFx.Shine(spawnArt, options)
			end
		elseif not on and spawnShine ~= nil then
			(spawnShine :: UiFx.Shine):Destroy()
			spawnShine = nil
		end
	end
	setShine(true)

	-- Pass: "soon"
	for name, plate in soonPlates do
		if name ~= LobbyScreen.VotePlate then
			local what = LobbyScreen.SoonPlates[name]
			on(plate, function()
				actions.Soon(plate, what)
			end)
		end
	end

	-- (Chat 43) the VOTE plate: the orange plate while a map vote runs (SetVote). Labelled (Group 367's
	-- GAMEMODES): always shown, "soon" between votes. Unlabelled (Group 315): hidden between votes.
	local voteFound = if plates ~= nil then plates:FindFirstChild(LobbyScreen.VotePlate) else nil
	local voteButton: GuiButton? = if voteFound ~= nil and voteFound:IsA("GuiButton") then voteFound else nil
	local voteLabelled = voteButton ~= nil and soonPlates[LobbyScreen.VotePlate] == voteButton
	local voteHome: UDim2 = if voteButton ~= nil then voteButton.Position else UDim2.new()
	local voteTime: TextLabel? = nil
	local voteTitle: Instance? = nil
	local voteRestTitle = ""
	local voteShown = false
	if voteButton ~= nil then
		if voteLabelled then
			voteTitle = voteButton:FindFirstChild("Title")
			voteRestTitle = Common.labelText(voteTitle) or ""
			voteTime = pillLabel(voteButton)
		else
			local plateArt = voteButton:FindFirstChild("Plate")
			voteTitle = Common.label(if plateArt ~= nil then plateArt else voteButton, {
				Name = "VoteTitle",
				Text = LobbyScreen.VoteTitle,
				Position = UDim2.fromScale(0.5, 0.47),
				Size = UDim2.fromScale(0.62, 0.42),
				ZIndex = 6,
				Stroke = 3.5,
			})
			-- the vote's seconds on its pill: a copy of SPAWN's pill label (and its shadow)
			local sourcePill = if spawnButton ~= nil then spawnButton:FindFirstChild("Pill") else nil
			local pill = voteButton:FindFirstChild("Pill")
			if pill ~= nil and sourcePill ~= nil then
				for _, name in { "PressFShadow", "PressF" } do
					local source = sourcePill:FindFirstChild(name)
					if source ~= nil and pill:FindFirstChild(name) == nil then
						local copy = source:Clone()
						copy.Parent = pill
					end
				end
			end
			voteTime = pillLabel(voteButton)
			voteButton.Visible = false
		end
		local handle = UiFx.Button(voteButton, if voteLabelled then nil else { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			if voteShown then
				local vote = actions.Vote
				if vote ~= nil then
					vote()
				end
			elseif voteLabelled and voteButton ~= nil then
				actions.Soon(voteButton, LobbyScreen.SoonPlates[LobbyScreen.VotePlate])
			end
		end))
	end

	local settings = settingsButton(gui, closeArt)
	local settingsHint: TextLabel? = nil
	if settings ~= nil then
		on(settings, function()
			actions.Settings()
		end)
		settingsHint = Common.label(settings, {
			Name = "LobbySettingsHint",
			Text = "K",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 1.02),
			Size = UDim2.fromScale(0.9, 0.28),
			ZIndex = 8,
			Stroke = 2,
		})
	end

	local notice = Common.notice(screen :: Instance, UDim2.fromScale(0.5, 0.765), UDim2.fromScale(0.5, 0.04))
	-- (Chat 38) clear of Roblox's top bar on every screen (the settings button sits top right)
	local fit = Common.fitScreenTopbar(gui, { "Screen.LobbySettingsBtn" })
	if fit ~= nil then
		table.insert(connections, fit)
	end

	--[[
		Gamepad: SPAWN first. The side buttons and then the + buttons form a column (right: SPAWN); the shown
		plates a row. The row's first plate links left to the column: from the + buttons (Group 367), else the
		middle side button for SPAWN and the last one for VOTE (Group 315). Up from the plates: the settings
		button, from the orange plate the last side button.
	]]
	local function relink()
		local row: { GuiObject } = {}
		for _, name in LobbyScreen.Plates do
			local plate = if plates ~= nil then plates:FindFirstChild(name) else nil
			if plate ~= nil and plate:IsA("GuiButton") and plate.Visible then
				table.insert(row, plate)
			end
		end
		local column: { GuiObject } = table.clone(sideButtons)
		for _, add in addButtons do
			table.insert(column, add)
		end
		UiFx.LinkSelection(row, "Horizontal", false)
		UiFx.LinkSelection(column, "Vertical", false)
		local first = row[1]
		for _, button in sideButtons do
			(button :: any).NextSelectionRight = spawnButton or first
		end
		for _, add in addButtons do
			(add :: any).NextSelectionRight = first or spawnButton
		end
		if first ~= nil then
			if #addButtons > 0 then
				(first :: any).NextSelectionLeft = addButtons[#addButtons]
			elseif first == spawnButton then
				(first :: any).NextSelectionLeft = sideButtons[2] or sideButtons[1]
			else
				(first :: any).NextSelectionLeft = sideButtons[#sideButtons]
			end
		end
		for _, plate in row do
			if plate == spawnButton or plate ~= first then
				(plate :: any).NextSelectionUp = settings
			else
				(plate :: any).NextSelectionUp = sideButtons[#sideButtons]
			end
		end
		if settings ~= nil then
			(settings :: any).NextSelectionDown = spawnButton;
			(settings :: any).NextSelectionLeft = sideButtons[1]
			if sideButtons[1] ~= nil then
				(sideButtons[1] :: any).NextSelectionUp = settings
			end
		end
	end
	relink()

	local self = {} :: Binder
	self.Gui = gui
	self.Spawn = spawnButton
	self.Vote = voteButton

	local function cancelTweens()
		for _, tween in tweens do
			tween:Cancel()
		end
		table.clear(tweens)
	end

	local function play(target: GuiObject, info: TweenInfo, goals: { [string]: any })
		local tween = TweenService:Create(target, info, goals)
		table.insert(tweens, tween)
		tween:Play()
	end

	function self.SetSpawn(_self: Binder, state: string, enabled: boolean, prompt: string)
		if spawnButton == nil then
			return
		end
		local text = if state == "Ready" then prompt else (SPAWN_TEXT[state] or prompt)
		local label = pillLabel(spawnButton)
		if label ~= nil and label.Text ~= text then
			UiFx.SetText(label, text)
		end
		local handle = UiFx.Get(spawnButton)
		if handle ~= nil and handle:IsDisabled() == enabled then
			handle:SetDisabled(not enabled)
		end
		setShine(enabled)
		spawnButton:SetAttribute("SpawnState", state)
	end

	-- (Chat 43) The VOTE plate: shown while a map vote runs (its panel closed), `text` = the seconds left.
	function self.SetVote(_self: Binder, shown: boolean, text: string?)
		local vote = voteButton
		if vote == nil then
			return
		end
		if shown ~= voteShown then
			voteShown = shown
			if voteLabelled then
				-- GAMEMODES turns into VOTE (a hop) and back
				Common.setLabel(voteTitle, if shown then LobbyScreen.VoteTitle else voteRestTitle)
				if voteTime ~= nil then
					UiFx.SetText(voteTime, if shown then (text or "") else LobbyScreen.SoonPill)
				end
				if shown and not UiFx.IsReducedMotion() and vote.Position == voteHome then
					vote.Position = voteHome + VOTE_HOP
					play(vote, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = voteHome })
				end
			else
				vote.Visible = shown
				if shown then
					if UiFx.IsReducedMotion() then
						vote.Position = voteHome
					else
						vote.Position = voteHome + PLATE_DROP
						play(vote, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.05), { Position = voteHome })
					end
				else
					vote.Position = voteHome
					if GuiService.SelectedObject == vote and spawnButton ~= nil then
						UiFx.Select(spawnButton)
					end
				end
			end
			-- gamepad: VOTE sits left of SPAWN while it shows
			relink()
		end
		if shown and voteTime ~= nil and text ~= nil and (voteTime :: TextLabel).Text ~= text then
			UiFx.SetText(voteTime :: TextLabel, text)
		end
	end

	-- (Group 367) The currency counters: coins, and gems (none in the game yet: 0). A change while the lobby
	-- shows counts up / down; the first value and hidden-screen changes are written at once.
	local shownValues: { [string]: number } = {}
	local counting: { [string]: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection } } = {}
	function self.SetCurrency(_self: Binder, coins: number, gems: number?)
		local values: { [string]: number } = { Coins = coins, Gems = gems or 0 }
		for name, counter in counters do
			local value = math.floor(math.max(0, values[name] or 0) + 0.5)
			local from = shownValues[name]
			if from == value then
				continue
			end
			shownValues[name] = value
			local count = counting[name]
			if count ~= nil and count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
				count.Tween = nil
			end
			if from == nil or not gui.Enabled or UiFx.IsReducedMotion() then
				Common.setLabel(counter, ShopModel.formatCoins(value))
				continue
			end
			if count == nil then
				local number = Instance.new("NumberValue")
				local connection = number.Changed:Connect(function(current: number)
					Common.setLabel(counter, ShopModel.formatCoins(current))
				end)
				count = { Value = number, Tween = nil, Connection = connection }
				counting[name] = count
			end
			local live = count :: { Value: NumberValue, Tween: Tween?, Connection: RBXScriptConnection }
			live.Value.Value = from
			local tween = TweenService:Create(live.Value, TweenInfo.new(COUNT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = value })
			live.Tween = tween
			tween.Completed:Connect(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed then
					Common.setLabel(counter, ShopModel.formatCoins(value))
				end
			end)
			tween:Play()
		end
	end

	function self.SetHints(_self: Binder, settingsKey: string)
		if settingsHint ~= nil then
			settingsHint.Text = settingsKey
			settingsHint.Visible = settingsKey ~= ""
		end
	end

	function self.Notice(_self: Binder, text: string?, kind: string?)
		notice:Show(text, kind)
	end

	function self.PlayIntro(_self: Binder)
		cancelTweens()
		local reduced = UiFx.IsReducedMotion()
		for index, item in slideIns do
			local target: UDim2? = rest[item]
			if target == nil then
				continue
			end
			if reduced then
				item.Position = target
			else
				item.Position = target + SLIDE_OUT
				play(item, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.05 + (index - 1) * 0.07), { Position = target })
			end
		end
		for _, plate in risers do
			local target: UDim2? = rest[plate]
			if target == nil then
				continue
			end
			if reduced then
				plate.Position = target
			else
				plate.Position = target + PLATE_DROP
				play(plate, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, riseDelay[plate] or 0.16), { Position = target })
			end
		end
		-- (Chat 43) Group 315's hidden VOTE plate rises with SPAWN while it shows
		local vote = voteButton
		if vote ~= nil and voteShown and not voteLabelled then
			if reduced then
				vote.Position = voteHome
			else
				vote.Position = voteHome + PLATE_DROP
				play(vote, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.1), { Position = voteHome })
			end
		end
	end

	function self.PlayExit(_self: Binder)
		cancelTweens()
		if UiFx.IsReducedMotion() then
			return
		end
		for index, item in slideIns do
			local target: UDim2? = rest[item]
			if target ~= nil then
				play(item, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, (index - 1) * 0.04), { Position = target + SLIDE_OUT })
			end
		end
		for index, plate in risers do
			local target: UDim2? = rest[plate]
			if target ~= nil then
				play(plate, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, (index - 1) * 0.03), { Position = target + PLATE_DROP })
			end
		end
		if voteButton ~= nil and voteShown and not voteLabelled then
			play(voteButton :: GuiButton, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = voteHome + PLATE_DROP })
		end
	end

	--[[
		(Chat 38) Back in the idle lobby, the side buttons, the currency rows and the plates must be home: an
		exit animation (a deploy that was cut short: the server took the deploy back before the splatter
		covered) would otherwise leave them slid out until the next screen change. Plays the entrance when
		something is away from home and no animation runs.
	]]
	function self.EnsureRest(_self: Binder)
		for _, tween in tweens do
			local state = tween.PlaybackState
			if state == Enum.PlaybackState.Playing or state == Enum.PlaybackState.Begin or state == Enum.PlaybackState.Delayed then
				return
			end
		end
		for target, home in rest do
			if target.Position ~= home then
				self:PlayIntro()
				return
			end
		end
		if voteButton ~= nil and voteShown and (voteButton :: GuiButton).Position ~= voteHome then
			self:PlayIntro()
		end
	end

	-- (Chat 43) the VOTE plate while it shows (back to the vote after closing it), else SPAWN
	function self.GetDefault(_self: Binder): GuiObject?
		if voteButton ~= nil and voteShown then
			return voteButton
		end
		return spawnButton
	end

	function self.Inspect(_self: Binder): { [string]: any }
		local label = pillLabel(spawnButton)
		local handle = if spawnButton ~= nil then UiFx.Get(spawnButton) else nil
		local hidden: { [string]: boolean } = {}
		for name in LobbyScreen.SoonPlates do
			local plate = if plates ~= nil then plates:FindFirstChild(name) else nil
			hidden[name] = plate ~= nil and plate:IsA("GuiObject") and not plate.Visible
		end
		local plateInfo: { [string]: any } = {}
		for _, name in LobbyScreen.Plates do
			local plate = if plates ~= nil then plates:FindFirstChild(name) else nil
			if plate ~= nil and plate:IsA("GuiObject") then
				local pill = pillLabel(plate)
				plateInfo[name] = {
					Shown = plate.Visible,
					Title = Common.labelText(plate:FindFirstChild("Title")),
					Pill = if pill ~= nil then pill.Text else nil,
				}
			end
		end
		local money: { [string]: string? } = {}
		for name, counter in counters do
			money[name] = Common.labelText(counter)
		end
		return {
			Prompt = if label ~= nil then label.Text else nil,
			SpawnState = if spawnButton ~= nil then spawnButton:GetAttribute("SpawnState") else nil,
			SpawnDisabled = if handle ~= nil then handle:IsDisabled() else nil,
			SpawnTitle = Common.labelText(spawnTitle),
			SpawnShine = spawnArt ~= nil and spawnArt:FindFirstChild("UiFxShine") ~= nil,
			HiddenPlates = hidden,
			Plates = plateInfo,
			Currency = money,
			SideButtons = #sideButtons,
			AddButtons = #addButtons,
			Settings = settings ~= nil,
			Notice = notice.Label.Text,
			-- (Chat 43)
			Vote = { Shown = voteShown, Text = if voteTime ~= nil then (voteTime :: TextLabel).Text else nil },
		}
	end

	function self.Destroy(_self: Binder)
		cancelTweens()
		setShine(false)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, count in counting do
			if count.Tween ~= nil then
				(count.Tween :: Tween):Cancel()
			end
			count.Connection:Disconnect()
			count.Value:Destroy()
		end
		table.clear(counting)
		notice:Destroy()
	end

	return self
end

return LobbyScreen
