--!strict
--[[
	UIController — the HUD and the menus: listens to events and replicated state, never contains gameplay
	logic.

	Owner: Chat 14 (HUD) / Chat 27 (menus); wave H match HUD: Chat 34. Contract: Documentation/CONTRACTS.md
	§7 (ShowCallout, SetHudVisible) plus the additive API below. Structure (private children of this unit):
	  MatchHud/* ..................... the wave H in-match HUD on the designer's screens (UiScreens, Chat 30):
	                                   GameplayHUDScreen (top-10 kill bar, scores, timer, kill feed, crosshair
	                                   ink + ammo, slots, special, health), CombatTextScreen, SplattedScreen
	                                   (RESPAWN NOW), StageMapScreen, ResultsScreen, MapVotingScreen; one
	                                   Store fed by MatchHud/Bindings (records, attributes, remotes)
	  Theme / Catalog / Layout ....... design tokens, display metadata, viewport scaling (menus, touch)
	  ViewModels/* / UI/* ............ pure presentation helpers and code-built primitives (menus, legacy
	                                   judge widget)
	  Widgets/JudgeScreen ............ the judge on the designer's JudgingScreen: (Chat 43) the round end's
	                                   callout and the score race with the drumroll (MatchHud/RoundEnd)
	  Internal/Deps .................. optional gameplay configs (WeaponConfig, SubWeaponConfig)
	  Menus/* ........................ Chat 27: the product flow (main menu, locker, settings, profile,
	                                   play / queue, private rooms, pause, transitions, onboarding); Chat 33
	                                   replaces them with the wave H lobby screens

	Public API:
	  UIController:ShowCallout(kind, data?)            -- contract (short call-out line on the HUD)
	  UIController:SetHudVisible(visible)              -- contract
	  UIController.RematchRequested: Signal<()>        -- (menus) re-queue the last playlist
	  UIController.MainMenuRequested: Signal<()>       -- the results screen's LOBBY button (the lobby opens)
	  UIController:MountMinimap(content: GuiObject?)   -- Chat 13; (2026-10-06) shown on the match HUD's map
	                                                      card (Figma Gameplay Polishing: bottom left)
	  UIController:IsPreviewing(): boolean             -- the HUD shows DevBridge preview data (Studio)
	  UIController:ReopenVote(): boolean               -- (Chat 43) the map vote panel closed with X comes back
	  UIController:IsVoteOpen(): boolean               -- (Chat 43) a map vote takes ballots (the lobby's VOTE plate)
	  UIController:GetMinimapFrame(): GuiObject?       -- (2026-10-06) the HUD's map card (nil before it binds)
	  UIController:OpenMenu(screen?) / :CloseMenu() / :IsMenuOpen(): boolean   -- menus (Chat 27)
	RESPAWN NOW: the splatted screen's button and the Jump input send RequestRespawnNow (MatchService
	decides). (Chat 40) While splatted the match HUD hides, the camera spectates the killer (MatchHud/DeathCam
	through CameraController) and the respawn plays the ink splatter (MatchHud/RespawnFlow). Studio only: a BindableFunction "DevBridge" child of this module drives the match HUD with
	preview data (MatchHud/Preview) and inspects it; PlayerGui.InkMenu.DevBridge drives the menus.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local MatchHud = require(script.MatchHud)
local Menus = require(script.Menus)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController) -- (2026-10-12, crosshair redesign) the HUD's squid tilt
local RankedController = require(script.Parent.RankedController)
local SettingsController = require(script.Parent.SettingsController)
local UiScreens = require(script.Parent.UiScreens)
local WeaponController = require(script.Parent.WeaponController)
-- (2026-10-13, equip frame) the respawn's loadout picker: its picks go out before RequestRespawnNow
local EquipController = require(script.Parent.EquipController)

local UIController = {
	Name = "UIController",
	Dependencies = {
		"SettingsController",
		"InputController",
		"CharacterController",
		"WeaponController",
		-- Menus (Chat 27): lobby backdrop camera, the locker's avatar preview, UI sound cues.
		"CameraController",
		"CharacterVisualController",
		"AudioController",
		-- Menus (Chat 27B): the PLAY screen's RANKED column (Chat 22's panel; no dependencies).
		"RankedController",
		-- Wave H (Chat 30 / 34): the designer's screens.
		"UiScreens",
		-- (2026-11-12, audit client_ui_hud#60) _build uses these too (the crosshair's squid tilt; the Equip frame's
		-- BeforeRespawnNow / BlocksJump / RespawnNow); neither depends back on this controller (no cycle)
		"MovementController",
		"EquipController",
	},
}

type Self = typeof(UIController) & {
	RematchRequested: CoreTypes.Signal<()>,
	MainMenuRequested: CoreTypes.Signal<()>,
	_hud: MatchHud.MatchHud?,
	_visible: boolean,
	_minimap: GuiObject?,
	_bridge: BindableFunction?,
	_menus: Menus.Menus?,
	_preview: any,
}

local function me(self: any): Self
	return self :: Self
end

function UIController:Init()
	local state = me(self)
	state.RematchRequested = Signal.new()
	state.MainMenuRequested = Signal.new()
	state._hud = nil
	state._visible = true
	state._minimap = nil
	state._bridge = nil
	state._preview = nil
	-- Menus: state and Net listeners now (no Instances), UI in _build.
	local menus = Menus.new({
		Net = Net.Client,
		SettingsController = SettingsController,
		InputController = InputController,
		CharacterController = CharacterController,
		CameraController = CameraController,
		CharacterVisualController = CharacterVisualController,
		AudioController = AudioController,
		RankedController = RankedController,
		Studio = RunService:IsStudio(),
	})
	state._menus = menus
	state.RematchRequested:Connect(function()
		menus:Rematch()
	end)
	state.MainMenuRequested:Connect(function()
		menus:MainMenu()
	end)
end

function UIController:Start()
	local state = me(self)
	task.defer(function()
		local player = Players.LocalPlayer
		local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")
		state:_build(playerGui)
	end)
end

function UIController:_build(playerGui: Instance)
	local state = me(self)
	-- (2026-11-12, audit client_ui_hud#16) the menus (the Settings panel) mount first, so a match HUD that fails to
	-- build below cannot take them down with it; their results hooks ask the HUD once it exists, and a failing mount
	-- only warns (the HUD still builds)
	local menus = state._menus -- (mounted before the HUD)
	if menus ~= nil then
		local mounted, problem = pcall(function()
			menus:Mount(playerGui, {
				SetVisible = function(visible: boolean)
					state:SetHudVisible(visible)
				end,
				IsResultsShowing = function(): boolean
					local current = state._hud
					return current ~= nil and current:IsResultsShowing()
				end,
				GetResultsButtons = function(): { GuiButton }
					local current = state._hud
					return if current ~= nil then current:GetResultsButtons() else {}
				end,
			})
		end)
		if not mounted then
			warn("[UIController] the menus could not mount: " .. tostring(problem))
		end
	end
	local hud = MatchHud.new({
		UiScreens = UiScreens,
		Net = Net.Client,
		Input = InputController,
		Weapon = WeaponController,
		-- (2026-10-12, crosshair redesign) the crosshair rig's squid tilt: the predicted form and swim speed
		Movement = MovementController,
		-- (Chat 38) the damage arcs point at the attacker's puppet from the local character
		Locate = function(combatantId: number): Vector3?
			local attachment = CharacterVisualController:GetAttachment(combatantId, "Chest")
			return if attachment ~= nil then attachment.WorldPosition else nil
		end,
		LocalPosition = function(): Vector3?
			local root = CharacterController:GetRootPart()
			return if root ~= nil then root.Position else nil
		end,
		-- (2026-10-06) the enemies' health bars sit on their puppets' HeadTop / SquidTop attachments
		Attachment = function(combatantId: number, name: string): Attachment?
			return CharacterVisualController:GetAttachment(combatantId, name)
		end,
		OnRespawnNow = function()
			-- (2026-10-13, equip frame) lock the frame and send its save first (the server reads it at the spawn)
			pcall(function()
				EquipController:BeforeRespawnNow()
			end)
			local ok, problem = pcall(Net.Client.Fire, "RequestRespawnNow", {})
			if not ok then
				warn("[UIController] RequestRespawnNow failed: " .. tostring(problem))
			end
		end,
		OnLobby = function()
			state.MainMenuRequested:Fire()
		end,
		-- (Chat 40) the death cam spectates the killer (CameraController Spectate) until the respawn swap
		Camera = CameraController,
		-- (Chat 43) the round end plays its cues from its own frames (one clock for the drums and the screens)
		PlayCue = function(cue: string): boolean?
			return AudioController:Play(cue)
		end,
		StopCue = function(cue: string, fade: number?)
			AudioController:StopCue(cue, fade)
		end,
		-- (Chat 43) closing the map vote (X) brings the lobby back, like the results' LOBBY button
		OnVoteClosed = function()
			state.MainMenuRequested:Fire()
		end,
		-- (match end build, 2026-10-09) the round-end show's display puppets and hidden world
		Visuals = CharacterVisualController,
	})
	state._hud = hud
	hud:SetVisible(state._visible)
	-- (2026-10-06) a minimap mounted before the HUD existed
	if state._minimap ~= nil then
		hud:MountMinimap(state._minimap)
	end
	-- Jump (Space / gamepad A) presses RESPAWN NOW while the splatted screen offers it.
	-- (2026-10-13, equip frame) pad A picks while the frame has the gamepad selection (its X respawns instead)
	InputController.JumpPressed:Connect(function()
		local blocked = false
		pcall(function()
			blocked = EquipController:BlocksJump()
		end)
		if not blocked then
			hud:TryRespawnNow()
		end
	end)
	-- (2026-10-13, equip frame) the frame's quick loadout after GO and its pad X press RESPAWN NOW like the death screen
	EquipController.RespawnNow = function(): boolean
		return hud:TryRespawnNow()
	end
	if RunService:IsStudio() then
		state:_createDevBridge()
	end
	-- (2026-11-12, audit client_ui_hud#16) the menus mount at the top of _build, before the match HUD
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

-- Shows a short call-out on the HUD (kinds: Documentation/handoffs/34-hud.md).
function UIController:ShowCallout(kind: string, data: { [string]: any }?)
	if type(kind) ~= "string" or kind == "" then
		error("UIController:ShowCallout: kind must be a non-empty string", 2)
	end
	if data ~= nil and type(data) ~= "table" then
		error("UIController:ShowCallout: data must be a table or nil", 2)
	end
	local hud = me(self)._hud
	if hud ~= nil then
		hud:ShowCallout(kind, data)
	end
end

function UIController:SetHudVisible(visible: boolean)
	if type(visible) ~= "boolean" then
		error("UIController:SetHudVisible: visible must be a boolean", 2)
	end
	local state = me(self)
	state._visible = visible
	if state._hud ~= nil then
		state._hud:SetVisible(visible)
	end
end

-- Chat 13's corner minimap: (2026-10-06) shown on the match HUD's map card (Figma Gameplay Polishing).
function UIController:MountMinimap(content: GuiObject?)
	if content ~= nil and (typeof(content) ~= "Instance" or not content:IsA("GuiObject")) then
		error("UIController:MountMinimap: content must be a GuiObject or nil", 2)
	end
	local state = me(self)
	state._minimap = content
	if state._hud ~= nil then
		state._hud:MountMinimap(content)
	end
end

function UIController:IsPreviewing(): boolean
	return me(self)._preview ~= nil
end

-- (Chat 43) Shows the map vote panel again after its X closed it (the lobby's VOTE plate); false when no
-- vote is open for ballots.
function UIController:ReopenVote(): boolean
	local hud = me(self)._hud
	return hud ~= nil and hud:ReopenVote()
end

-- (Chat 43) The map vote is open for ballots (RotationState Voting, no winner yet).
function UIController:IsVoteOpen(): boolean
	local hud = me(self)._hud
	return hud ~= nil and MatchHud.voteOpen(hud:GetStore())
end

-- (2026-10-06) The match HUD's map card (Figma Gameplay Polishing), nil before the HUD binds its screens.
function UIController:GetMinimapFrame(): GuiObject?
	local hud = me(self)._hud
	return if hud ~= nil then hud:GetMinimapFrame() else nil
end

-- Opens the menus on `screen` (default Home): the pause overlay's screens during a match.
function UIController:OpenMenu(screen: string?)
	if screen ~= nil and type(screen) ~= "string" then
		error("UIController:OpenMenu: screen must be a string or nil", 2)
	end
	local menus = me(self)._menus
	if menus ~= nil then
		menus:Open(screen)
	end
end

function UIController:CloseMenu()
	local menus = me(self)._menus
	if menus ~= nil then
		menus:Close()
	end
end

function UIController:IsMenuOpen(): boolean
	local menus = me(self)._menus
	return menus ~= nil and menus:IsOpen()
end

------------------------------------------------------------------------------------------------
-- Studio dev bridge: preview data through the same bindings, inspection
------------------------------------------------------------------------------------------------

function UIController:_createDevBridge()
	local state = me(self)
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "DevBridge"
	bridge.OnInvoke = function(command: any, arg: any): any
		return state:_devCommand(command, arg)
	end
	bridge.Parent = script
	state._bridge = bridge
end

function UIController:_devCommand(command: any, arg: any): any
	local state = me(self)
	local hud = state._hud
	if hud == nil then
		return nil
	end
	if command == "Inspect" then
		return hud:Inspect()
	elseif command == "Scene" then
		-- Preview data (Studio): { Name = "Round" | "Outside" | "Death" | "Map" | "Results" | "Voting" | "Reveal" }
		local Preview = require(script.MatchHud.Preview) :: any
		if state._preview == nil then
			state._preview = Preview.new(hud, script)
		end
		return state._preview:Scene(if type(arg) == "table" then arg.Name else arg, arg)
	elseif command == "Event" then
		local preview = state._preview
		if preview ~= nil and type(arg) == "table" then
			preview:Fire(arg.Name, arg.Payload)
			return true
		end
		return false
	elseif command == "EndPreview" then
		local preview = state._preview
		if preview ~= nil then
			preview:Destroy()
			state._preview = nil
		end
		hud:SetSource(nil)
		hud:SetDeviceOverride(nil)
		hud:SetPreviewMap(false)
		return true
	elseif command == "Device" then
		hud:SetDeviceOverride(if arg == "KeyboardMouse" or arg == "Gamepad" or arg == "Touch" then arg else nil)
		return true
	elseif command == "VoteClick" then
		-- (Chat 38) a click on a vote card (votes, or re-rolls the viewer's icon on their own card). (2026-10-22, map
		-- voting) The card's option id ("TidewaterPlaza:TeamDeathmatch") on the new screen, a MapId on today's (V1; on the
		-- new screen a MapId picks that map's first option); a table { OptionId } / { MapId } works too
		local id: any = if type(arg) == "table" then (arg.OptionId or arg.MapId or arg.Id) else arg
		return hud:ClickVote(tostring(id))
	elseif command == "Callout" then
		if type(arg) == "table" and type(arg.Kind) == "string" then
			hud:ShowCallout(arg.Kind, arg.Data)
		end
		return true
	elseif command == "Freeze" then
		-- (Chat 40) hold the HUD's frame for a screen capture (true) / resume (false); (Chat 43) the round
		-- end's clock pauses with it
		hud:SetFrozen(arg == true)
		return true
	elseif command == "ReopenVote" then
		-- (Chat 43) the lobby's VOTE plate
		return hud:ReopenVote()
	elseif command == "Polish" then
		-- (2026-10-06) the Gameplay Polishing pieces with preview words: { Banner, Kind, Notify, Hold, TimeCallout }
		return hud:PreviewPolish(if type(arg) == "table" then arg else {})
	end
	return nil
end

return UIController
