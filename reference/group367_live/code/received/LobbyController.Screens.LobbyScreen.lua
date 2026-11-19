--!strict
--[[
	LobbyScreen binder (designer screen "LobbyScreen", Documentation/WAVE_H.md §1 / §2):
	  Screen.SideButtons  LoadoutBtn -> Loadout, ShopBtn -> Shop, InventoryBtn -> "soon" wobble (no screen yet)
	  Screen.BottomPlates OrangePlate (Modes) and PurplePlate (Pass) hidden; LimePlate = SPAWN: its pill shows
	                      the device prompt ("Press F" / "Press X" / "Tap to Spawn"), "Spawning..." while a
	                      deploy is in flight, "Next round..." while the next map loads
	Runtime additions (clone only): the SPAWN title on the lime plate, a settings button (top right, the
	designer close-button art with a gear; key hint K / MENU), the notice line above the plates. The side
	buttons' white drips get the lobby ink gradient. Entrance: the side buttons slide in one after another
	and the SPAWN plate rises; exit (deploy): they slide out. Button drips rest hidden (the UiFx default) and
	run out on hover / selection. Gamepad: selection starts on SPAWN, side buttons link vertically and to
	SPAWN.
	(Chat 43) VOTE plate: while a map vote runs and the lobby shows (its panel was closed with X), the
	designer's orange plate (the hidden Modes plate) shows "VOTE" with the vote's seconds on its pill (a copy
	of SPAWN's pill label); click / tap / gamepad A reopens the vote panel (actions.Vote). It rises in like
	SPAWN, links left of SPAWN for gamepads and is the lobby's default selection while it shows.
]]

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Parent.Common)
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
LobbyScreen.HiddenPlates = table.freeze({ "OrangePlate", "PurplePlate" })
LobbyScreen.SpawnTitle = "SPAWN"
LobbyScreen.VotePlate = "OrangePlate" -- (Chat 43) shows as VOTE while a map vote runs
LobbyScreen.VoteTitle = "VOTE"
LobbyScreen.GearGlyph = "⚙"

local SPAWN_TEXT: { [string]: string } = {
	Spawning = "Spawning...",
	Loading = "Next round...",
	Waiting = "Round over",
	Off = "",
}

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

function LobbyScreen.new(gui: ScreenGui, actions: Actions, closeArt: GuiButton?): Binder
	local screen = gui:WaitForChild("Screen", 5)
	local side = Common.find(gui, "Screen.SideButtons")
	local plates = Common.find(gui, "Screen.BottomPlates")
	local spawn = if plates ~= nil then plates:FindFirstChild("LimePlate") else nil
	local spawnButton: GuiButton? = if spawn ~= nil and spawn:IsA("GuiButton") then spawn else nil
	local connections: { any } = {}
	local tweens: { Tween } = {}
	local rest: { [GuiObject]: UDim2 } = {}
	local sideButtons: { GuiObject } = {}

	for _, name in LobbyScreen.HiddenPlates do
		local plate = if plates ~= nil then plates:FindFirstChild(name) else nil
		if plate ~= nil and plate:IsA("GuiObject") then
			plate.Visible = false
		end
	end

	if side ~= nil then
		for _, name in LobbyScreen.SideButtons do
			local button = side:FindFirstChild(name)
			if button ~= nil and button:IsA("GuiButton") then
				table.insert(sideButtons, button)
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

	local spawnTitle: TextLabel? = nil
	if spawnButton ~= nil then
		rest[spawnButton] = spawnButton.Position
		local plateArt = spawnButton:FindFirstChild("Plate")
		spawnTitle = Common.label(if plateArt ~= nil then plateArt else spawnButton, {
			Name = "SpawnTitle",
			Text = LobbyScreen.SpawnTitle,
			Position = UDim2.fromScale(0.5, 0.47),
			Size = UDim2.fromScale(0.62, 0.42),
			ZIndex = 6,
			Stroke = 3.5,
		})
		local handle = UiFx.Button(spawnButton, { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			actions.Deploy()
		end))
	end

	-- (Chat 43) the VOTE plate: the hidden orange Modes plate, shown while a map vote runs (SetVote)
	local voteFound = if plates ~= nil then plates:FindFirstChild(LobbyScreen.VotePlate) else nil
	local voteButton: GuiButton? = if voteFound ~= nil and voteFound:IsA("GuiButton") then voteFound else nil
	local voteHome: UDim2 = if voteButton ~= nil then voteButton.Position else UDim2.new()
	local voteTime: TextLabel? = nil
	local voteShown = false
	if voteButton ~= nil then
		local plateArt = voteButton:FindFirstChild("Plate")
		Common.label(if plateArt ~= nil then plateArt else voteButton, {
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
			local label = pill:FindFirstChild("PressF")
			voteTime = if label ~= nil and label:IsA("TextLabel") then label else nil
		end
		local handle = UiFx.Button(voteButton, { Sound = UiFx.Sounds.Confirm })
		table.insert(connections, handle.Activated:Connect(function()
			local vote = actions.Vote
			if vote ~= nil then
				vote()
			end
		end))
		voteButton.Visible = false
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

	-- Gamepad: SPAWN first; side buttons in a column, both ways to SPAWN.
	if #sideButtons > 0 then
		UiFx.LinkSelection(sideButtons, "Vertical", false)
		for _, button in sideButtons do
			if spawnButton ~= nil then
				(button :: any).NextSelectionRight = spawnButton
			end
		end
		if spawnButton ~= nil then
			(spawnButton :: any).NextSelectionLeft = sideButtons[2] or sideButtons[1]
			if settings ~= nil then
				(spawnButton :: any).NextSelectionUp = settings
			end
		end
		if settings ~= nil then
			(settings :: any).NextSelectionDown = spawnButton;
			(settings :: any).NextSelectionLeft = sideButtons[1];
			(sideButtons[1] :: any).NextSelectionUp = settings
		end
	end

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
		local pill = spawnButton:FindFirstChild("Pill")
		local label = if pill ~= nil then pill:FindFirstChild("PressF") else nil
		if label ~= nil and label:IsA("TextLabel") and label.Text ~= text then
			UiFx.SetText(label, text)
		end
		local handle = UiFx.Get(spawnButton)
		if handle ~= nil and handle:IsDisabled() == enabled then
			handle:SetDisabled(not enabled)
		end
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
			vote.Visible = shown
			-- gamepad: VOTE sits left of SPAWN while it shows
			if spawnButton ~= nil then
				(spawnButton :: any).NextSelectionLeft = if shown then vote else (sideButtons[2] or sideButtons[1])
			end
			if shown then
				(vote :: any).NextSelectionRight = spawnButton;
				(vote :: any).NextSelectionLeft = sideButtons[#sideButtons];
				(vote :: any).NextSelectionUp = sideButtons[#sideButtons]
				if UiFx.IsReducedMotion() then
					vote.Position = voteHome
				else
					vote.Position = voteHome + UDim2.fromScale(0, 1.1)
					play(vote, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.05), { Position = voteHome })
				end
			else
				vote.Position = voteHome
				if GuiService.SelectedObject == vote and spawnButton ~= nil then
					UiFx.Select(spawnButton)
				end
			end
		end
		if shown and voteTime ~= nil and text ~= nil and (voteTime :: TextLabel).Text ~= text then
			UiFx.SetText(voteTime :: TextLabel, text)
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
		for index, button in sideButtons do
			local target: UDim2? = rest[button]
			if target == nil then
				continue
			end
			if reduced then
				button.Position = target
			else
				button.Position = target + UDim2.fromScale(-1.6, 0)
				play(button, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.05 + (index - 1) * 0.07), { Position = target })
			end
		end
		if spawnButton ~= nil then
			local target: UDim2? = rest[spawnButton]
			if target ~= nil then
				if reduced then
					spawnButton.Position = target
				else
					spawnButton.Position = target + UDim2.fromScale(0, 1.1)
					play(spawnButton, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.16), { Position = target })
				end
			end
		end
		-- (Chat 43) the VOTE plate rises with SPAWN
		local vote = voteButton
		if vote ~= nil and voteShown then
			if reduced then
				vote.Position = voteHome
			else
				vote.Position = voteHome + UDim2.fromScale(0, 1.1)
				play(vote, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.1), { Position = voteHome })
			end
		end
	end

	function self.PlayExit(_self: Binder)
		cancelTweens()
		if UiFx.IsReducedMotion() then
			return
		end
		for index, button in sideButtons do
			local target: UDim2? = rest[button]
			if target ~= nil then
				play(button, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, (index - 1) * 0.04), { Position = target + UDim2.fromScale(-1.6, 0) })
			end
		end
		if spawnButton ~= nil then
			local target: UDim2? = rest[spawnButton]
			if target ~= nil then
				play(spawnButton, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target + UDim2.fromScale(0, 1.1) })
			end
		end
		if voteButton ~= nil and voteShown then
			play(voteButton :: GuiButton, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = voteHome + UDim2.fromScale(0, 1.1) })
		end
	end

	--[[
		(Chat 38) Back in the idle lobby, the side buttons and SPAWN must be home: an exit animation (a deploy
		that was cut short: the server took the deploy back before the splatter covered) would otherwise
		leave them slid out past the left edge until the next screen change. Plays the entrance when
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
		local pill = if spawnButton ~= nil then spawnButton:FindFirstChild("Pill") else nil
		local label = if pill ~= nil then pill:FindFirstChild("PressF") else nil
		local handle = if spawnButton ~= nil then UiFx.Get(spawnButton) else nil
		local hidden: { [string]: boolean } = {}
		for _, name in LobbyScreen.HiddenPlates do
			local plate = if plates ~= nil then plates:FindFirstChild(name) else nil
			hidden[name] = plate ~= nil and plate:IsA("GuiObject") and not plate.Visible
		end
		return {
			Prompt = if label ~= nil and label:IsA("TextLabel") then label.Text else nil,
			SpawnState = if spawnButton ~= nil then spawnButton:GetAttribute("SpawnState") else nil,
			SpawnDisabled = if handle ~= nil then handle:IsDisabled() else nil,
			SpawnTitle = if spawnTitle ~= nil then spawnTitle.Text else nil,
			HiddenPlates = hidden,
			SideButtons = #sideButtons,
			Settings = settings ~= nil,
			Notice = notice.Label.Text,
			-- (Chat 43)
			Vote = { Shown = voteShown, Text = if voteTime ~= nil then (voteTime :: TextLabel).Text else nil },
		}
	end

	function self.Destroy(_self: Binder)
		cancelTweens()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		notice:Destroy()
	end

	return self
end

return LobbyScreen
