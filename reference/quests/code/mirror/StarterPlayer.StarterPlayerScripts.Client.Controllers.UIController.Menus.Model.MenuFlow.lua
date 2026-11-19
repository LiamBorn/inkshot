--!strict
--[[
	MenuFlow — the product flow as a pure state machine (no Instances, no services, no clocks).

	Flows (Documentation/UX_FLOW.md):
	  Boot     loading screen until the profile arrives (or BootTimeout seconds)
	  Menu     main menu screens (a stack: Home -> Play / Locker / ...), lobby backdrop
	  Roam     menu closed in the lobby (practice / free play)
	  Match    in a match (HUD); the MatchLoading transition covers the Loading phase
	  Paused   pause overlay over a running match; Settings / HowToPlay stack on top of it
	  Results  end of a match (the HUD's judge + results screen with REMATCH / MAIN MENU)

	Events are tables { Kind = <string>, ... } (see Event). MenuFlow.handle mutates the state and
	returns true when anything changed; MenuFlow.present derives what the UI must show from the
	state alone, so every screen, input context and camera decision is testable without Studio.
	Phases follow Shared/Modes/MatchPhases: in phase 1 every player on the server takes part in a
	running match, so a match starting (Loading) always takes the player out of the menus.

	QUIT MATCH (Chat 27B): once the server confirms the player left the running match (LeftMatch),
	the flow is Menu and stays there, "benched", until that match is over (a phase outside the
	match); a benched player cannot roam (no character) and the backdrop overviews the match map.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)

export type Flow = "Boot" | "Menu" | "Roam" | "Match" | "Paused" | "Results"
export type ScreenId = string
export type TransitionKind = "Boot" | "MatchLoading" | "ToLobby"
export type InputContext = "Gameplay" | "Menu"
export type Backdrop = "Menu" | "Pause"

export type State = {
	Flow: Flow,
	Stack: { ScreenId }, -- menu screens, Home at the bottom
	PauseStack: { ScreenId }, -- screens opened from the pause overlay
	Phase: string?, -- last known MatchPhase (nil = no match service / lobby)
	ProfileLoaded: boolean,
	BootStartedAt: number,
	Now: number,
	OnboardingPending: boolean, -- the first-time tips still have to be shown
	Onboarding: boolean, -- the tips are showing as onboarding (modal HowToPlay)
	ResultsShowing: boolean, -- the HUD results screen (with its buttons) is on screen
	TimedTransition: TransitionKind?,
	TransitionUntil: number?,
	Benched: boolean, -- (Chat 27B) quit the running match: menu only until it is over
}

export type Event = {
	Kind: string,
	Screen: ScreenId?,
	Phase: string?,
	Now: number?,
	Showing: boolean?,
	FirstTime: boolean?,
}

export type Presentation = {
	Flow: Flow,
	Screen: ScreenId?, -- the menu screen on display (nil = none)
	Backdrop: Backdrop?, -- Menu: lobby scrim + blur; Pause: dim over the running match
	Transition: TransitionKind?,
	InputContext: InputContext,
	HudVisible: boolean,
	LobbyCamera: boolean, -- the lobby backdrop camera (overview) instead of following the character
	FocusResults: boolean, -- give gamepad focus to the HUD results buttons
	Onboarding: boolean,
	CanGoBack: boolean,
	Benched: boolean, -- (Chat 27B) quit the running match (PRACTICE / queueing wait for its end)
}

local MenuFlow = {}

MenuFlow.BootTimeout = 10 -- seconds without a profile before the menu opens anyway
MenuFlow.ToLobbyTime = 1.1 -- the "back to the lobby" wipe after a match

-- Every menu screen. Pause is the pause overlay's root screen.
MenuFlow.Screens = table.freeze({
	"Home",
	"Play",
	"Room",
	"Locker",
	"Settings",
	"Profile",
	"HowToPlay",
	"Credits",
	"Pause",
})

-- Screens that can be opened on top of the pause overlay.
MenuFlow.PauseScreens = table.freeze({ Settings = true, HowToPlay = true } :: { [string]: boolean })

local KNOWN: { [string]: boolean } = {}
for _, id in MenuFlow.Screens do
	KNOWN[id] = true
end

-- Phases in which the player may open the pause overlay.
local PAUSABLE: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }

local function top(stack: { ScreenId }): ScreenId?
	return stack[#stack]
end

function MenuFlow.new(now: number?): State
	local start = now or 0
	return {
		Flow = "Boot",
		Stack = {},
		PauseStack = {},
		Phase = nil,
		ProfileLoaded = false,
		BootStartedAt = start,
		Now = start,
		OnboardingPending = false,
		Onboarding = false,
		ResultsShowing = false,
		TimedTransition = nil,
		TransitionUntil = nil,
		Benched = false,
	}
end

function MenuFlow.isKnownScreen(screen: any): boolean
	return type(screen) == "string" and KNOWN[screen] == true
end

local function startOnboarding(state: State)
	if state.OnboardingPending and not state.Onboarding and state.Flow == "Menu" then
		state.Onboarding = true
		table.insert(state.Stack, "HowToPlay")
	end
end

local function enterMenu(state: State, transition: TransitionKind?)
	state.Flow = "Menu"
	state.Stack = { "Home" }
	state.PauseStack = {}
	state.Onboarding = false
	if transition ~= nil then
		state.TimedTransition = transition
		state.TransitionUntil = state.Now + MenuFlow.ToLobbyTime
	end
	startOnboarding(state)
end

local function enterMatch(state: State)
	state.Flow = "Match"
	state.Stack = {}
	state.PauseStack = {}
	state.Onboarding = false
end

local function enterResults(state: State)
	state.Flow = "Results"
	state.Stack = {}
	state.PauseStack = {}
	state.Onboarding = false
end

local function leaveBoot(state: State)
	local phase = state.Phase
	if MatchPhases.IsInMatch(phase) then
		if phase == "Results" then
			enterResults(state)
		else
			enterMatch(state)
		end
	else
		enterMenu(state, nil)
	end
end

-- Where closing the menu leads: the lobby (Roam) or back into the running match / its results.
-- A benched player (quit the running match) has nowhere to go: false, nothing changes.
local function closeMenu(state: State): boolean
	if state.Benched then
		return false
	end
	local phase = state.Phase
	if not MatchPhases.IsInMatch(phase) then
		state.Flow = "Roam"
		state.Stack = {}
		state.PauseStack = {}
		state.Onboarding = false
	elseif phase == "Results" then
		enterResults(state)
	else
		enterMatch(state)
	end
	return true
end

local function openPause(state: State): boolean
	if not PAUSABLE[state.Phase or ""] then
		return false
	end
	state.Flow = "Paused"
	state.PauseStack = {}
	return true
end

local function onPhase(state: State, phase: string?): boolean
	local previous = state.Phase
	state.Phase = phase
	local flow = state.Flow
	if flow == "Boot" then
		return previous ~= phase
	end
	if state.Benched then
		-- Quit the running match: the menu stays up until that match is over.
		if not MatchPhases.IsInMatch(phase) then
			state.Benched = false
			if flow ~= "Menu" then
				enterMenu(state, nil)
			end
		end
		return true
	end
	if MatchPhases.IsInMatch(phase) then
		if phase == "Results" then
			if flow == "Match" or flow == "Paused" or flow == "Roam" then
				enterResults(state)
			end
		elseif phase == "Ended" then
			if flow == "Paused" or flow == "Roam" then
				enterMatch(state)
			end
		elseif flow == "Menu" or flow == "Roam" or flow == "Results" then
			enterMatch(state)
		end
	elseif flow == "Match" or flow == "Paused" or flow == "Results" then
		enterMenu(state, "ToLobby")
	end
	return true
end

local function onOpen(state: State, screen: ScreenId?): boolean
	if not MenuFlow.isKnownScreen(screen) or screen == "Pause" then
		return false
	end
	local id = screen :: ScreenId
	local flow = state.Flow
	if flow == "Menu" then
		if id == "Home" then
			state.Stack = { "Home" }
			state.Onboarding = false
		elseif top(state.Stack) ~= id then
			table.insert(state.Stack, id)
		else
			return false
		end
		return true
	elseif flow == "Roam" then
		enterMenu(state, nil)
		if id ~= "Home" and top(state.Stack) ~= id then
			table.insert(state.Stack, id)
		end
		return true
	elseif flow == "Paused" then
		if MenuFlow.PauseScreens[id] and top(state.PauseStack) ~= id then
			table.insert(state.PauseStack, id)
			return true
		end
		return false
	elseif flow == "Results" and id == "Home" then
		enterMenu(state, nil)
		return true
	end
	return false
end

local function finishOnboarding(state: State): boolean
	local changed = state.OnboardingPending or state.Onboarding
	state.OnboardingPending = false
	if state.Onboarding then
		state.Onboarding = false
		if top(state.Stack) == "HowToPlay" and #state.Stack > 1 then
			table.remove(state.Stack)
		end
	end
	return changed
end

local function onBack(state: State): boolean
	local flow = state.Flow
	if flow == "Menu" then
		if state.Onboarding and top(state.Stack) == "HowToPlay" then
			return finishOnboarding(state)
		end
		if #state.Stack > 1 then
			table.remove(state.Stack)
			return true
		end
		return false
	elseif flow == "Paused" then
		if #state.PauseStack > 0 then
			table.remove(state.PauseStack)
		else
			enterMatch(state)
		end
		return true
	end
	return false
end

-- Applies one event. Returns true when the state changed.
function MenuFlow.handle(state: State, event: Event): boolean
	local kind = event.Kind
	if kind == "Tick" then
		local now = event.Now
		if type(now) ~= "number" then
			return false
		end
		state.Now = now
		local changed = false
		if state.Flow == "Boot" and now - state.BootStartedAt >= MenuFlow.BootTimeout then
			leaveBoot(state)
			changed = true
		end
		local untilTime = state.TransitionUntil
		if untilTime ~= nil and now >= untilTime then
			state.TimedTransition = nil
			state.TransitionUntil = nil
			changed = true
		end
		return changed
	elseif kind == "ProfileLoaded" then
		local wasLoaded = state.ProfileLoaded
		state.ProfileLoaded = true
		if not wasLoaded and event.FirstTime == true then
			state.OnboardingPending = true
		end
		if state.Flow == "Boot" then
			leaveBoot(state)
			return true
		end
		if not wasLoaded and state.OnboardingPending then
			startOnboarding(state)
		end
		return not wasLoaded
	elseif kind == "Phase" then
		return onPhase(state, event.Phase)
	elseif kind == "Open" then
		return onOpen(state, event.Screen)
	elseif kind == "Back" then
		return onBack(state)
	elseif kind == "Home" then
		if state.Flow == "Menu" then
			state.Stack = { "Home" }
			state.Onboarding = false
			return true
		end
		return onOpen(state, "Home")
	elseif kind == "Close" then
		-- Close the menu (PRACTICE / resume the running match or its results).
		if state.Flow == "Menu" and not state.Onboarding then
			return closeMenu(state)
		end
		return false
	elseif kind == "LeftMatch" then
		-- (Chat 27B) The server confirmed QUIT MATCH: menu until the running match is over.
		if not MatchPhases.IsInMatch(state.Phase) or state.Flow == "Boot" then
			return false
		end
		state.Benched = true
		if state.Flow ~= "Menu" then
			enterMenu(state, "ToLobby")
		end
		return true
	elseif kind == "PauseKey" then
		-- Toggle: P on keyboard, the pause button on touch.
		local flow = state.Flow
		if flow == "Roam" then
			enterMenu(state, nil)
			return true
		elseif flow == "Menu" then
			if state.Onboarding then
				return false
			end
			return closeMenu(state)
		elseif flow == "Match" then
			return openPause(state)
		elseif flow == "Paused" then
			enterMatch(state)
			return true
		end
		return false
	elseif kind == "SystemMenu" then
		-- The Roblox menu opened (Escape / Start): open ours underneath, never close it.
		local flow = state.Flow
		if flow == "Roam" then
			enterMenu(state, nil)
			return true
		elseif flow == "Match" then
			return openPause(state)
		end
		return false
	elseif kind == "Resume" then
		if state.Flow == "Paused" then
			enterMatch(state)
			return true
		end
		return false
	elseif kind == "ResultsShown" then
		local showing = event.Showing == true
		if state.ResultsShowing == showing then
			return false
		end
		state.ResultsShowing = showing
		return true
	elseif kind == "MainMenu" then
		local flow = state.Flow
		if flow == "Results" or flow == "Match" or flow == "Paused" or flow == "Roam" then
			enterMenu(state, nil)
			return true
		elseif flow == "Menu" and not (#state.Stack == 1 and state.Stack[1] == "Home") then
			state.Stack = { "Home" }
			state.Onboarding = false
			return true
		end
		return false
	elseif kind == "OnboardingDone" then
		return finishOnboarding(state)
	elseif kind == "StartOnboarding" then
		-- Replay the first-time tips (dev / a future "replay tutorial"); opens them in the menu.
		state.OnboardingPending = true
		if state.Flow == "Roam" then
			enterMenu(state, nil)
			return true
		elseif state.Flow == "Menu" and not state.Onboarding then
			startOnboarding(state)
			return true
		end
		return state.Flow ~= "Boot"
	end
	return false
end

-- What the UI shows for `state`.
function MenuFlow.present(state: State): Presentation
	local flow = state.Flow
	local inMatch = MatchPhases.IsInMatch(state.Phase)
	local presentation: Presentation = {
		Flow = state.Flow,
		Screen = nil,
		Backdrop = nil,
		Transition = nil,
		InputContext = "Menu",
		HudVisible = false,
		LobbyCamera = false,
		FocusResults = false,
		Onboarding = state.Onboarding,
		CanGoBack = false,
		Benched = state.Benched,
	}
	if flow == "Boot" then
		presentation.Transition = "Boot"
		presentation.LobbyCamera = not inMatch
	elseif flow == "Menu" then
		presentation.Screen = top(state.Stack) or "Home"
		presentation.Backdrop = "Menu"
		-- A benched player (quit the match) has no character: overview the match map behind the menu.
		presentation.LobbyCamera = not inMatch or state.Benched
		presentation.CanGoBack = #state.Stack > 1
	elseif flow == "Roam" then
		presentation.InputContext = "Gameplay"
		presentation.HudVisible = true
	elseif flow == "Match" then
		presentation.InputContext = "Gameplay"
		presentation.HudVisible = true
		if state.Phase == "Loading" then
			presentation.Transition = "MatchLoading"
		end
	elseif flow == "Paused" then
		presentation.Screen = top(state.PauseStack) or "Pause"
		presentation.Backdrop = "Pause"
		presentation.HudVisible = true
		presentation.CanGoBack = true
	elseif flow == "Results" then
		presentation.HudVisible = true
		presentation.FocusResults = state.ResultsShowing
		presentation.InputContext = if state.ResultsShowing then "Menu" else "Gameplay"
	end
	if presentation.Transition == nil and state.TimedTransition ~= nil then
		presentation.Transition = state.TimedTransition
	end
	return presentation
end

-- True when two presentations would render the same.
function MenuFlow.samePresentation(a: Presentation?, b: Presentation?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.Flow == b.Flow
		and a.Screen == b.Screen
		and a.Backdrop == b.Backdrop
		and a.Transition == b.Transition
		and a.InputContext == b.InputContext
		and a.HudVisible == b.HudVisible
		and a.LobbyCamera == b.LobbyCamera
		and a.FocusResults == b.FocusResults
		and a.Onboarding == b.Onboarding
		and a.CanGoBack == b.CanGoBack
		and a.Benched == b.Benched
end

return MenuFlow
