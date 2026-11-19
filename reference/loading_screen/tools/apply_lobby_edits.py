# Applies the loading screen's LobbyController edits (PLAN.md §5) to a LobbyController source:
#   python3 apply_lobby_edits.py <in.lua> <out.lua>
# Each anchor must match exactly once (fails loudly otherwise). No new top-level locals.
import sys

src, dst = sys.argv[1], sys.argv[2]
s = open(src).read()


def rep(old, new):
    global s
    n = s.count(old)
    if n != 1:
        raise SystemExit("anchor matched %d times: %r" % (n, old[:80]))
    s = s.replace(old, new)


rep('''	filled, with its entrance. Only a UiScreens that is ready without the screen turns that part off. The join popup
	waits for the card.
	Owner: Chat 33.''', '''	filled, with its entrance. Only a UiScreens that is ready without the screen turns that part off. The join popup
	waits for the card.
	(2026-10-10, reference/loading_screen/PLAN.md §5) Loading screen: while the join's loading screen
	(ReplicatedFirst.LoadingScreen, feature-detected at Start) covers the lobby, the lobby's entrance (PlayIntro) and
	the bundle card wait for its Revealing (the entrance plays during its crossfade, the card times from then); SPAWN
	(F / gamepad X / the plate) waits until the screen is gone (Done: no deploy wipe under its fade). Without the module,
	or once it is gone, everything is as before.
	Owner: Chat 33.''')

rep('''	StateChanged = Signal.new() :: Signal<()>,
}
''', '''	StateChanged = Signal.new() :: Signal<()>,
	-- (2026-10-10, loading screen) fields, not locals (this top level is at Luau's 200-local limit)
	Loading = nil :: any, -- the LoadingScreen module while the join's loading screen is up
	IntroOwed = false, -- the lobby showed under that screen: its entrance plays at the reveal
}

-- (2026-10-10, loading screen) the join's loading screen still covers the lobby (it hasn't started revealing it)
function LobbyController.LoadingHeld(): boolean
	local loading = LobbyController.Loading
	if loading == nil then
		return false
	end
	local ok, holding = pcall(loading.IsHolding)
	return ok and holding == true
end

-- (2026-10-10, loading screen) the join's loading screen is still up (revealing or not): SPAWN waits for it to go
function LobbyController.LoadingUp(): boolean
	local loading = LobbyController.Loading
	if loading == nil then
		return false
	end
	local ok, active = pcall(loading.IsActive)
	return ok and active == true
end
''')

rep('''	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		lobbyBinder:PlayIntro()
		lobbyIntroAt = os.clock() -- (weapon showroom) the bundle card may pop once it has played
	end
end''', '''	if screen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
		if LobbyController.LoadingHeld() then
			LobbyController.IntroOwed = true -- (loading screen) the entrance plays at its reveal, not unseen under it
		else
			lobbyBinder:PlayIntro()
			lobbyIntroAt = os.clock() -- (weapon showroom) the bundle card may pop once it has played
		end
	end
end''')

rep('''local function deploy()
	if not LobbyFlow.handle(flow, { Kind = "DeployPressed" }) then''', '''local function deploy()
	if LobbyController.LoadingUp() then
		return -- (loading screen) no deploying blind under the join's loading screen
	end
	if not LobbyFlow.handle(flow, { Kind = "DeployPressed" }) then''')

rep('''			or UiScreens:IsShown(Keys.UiScreens.JudgingScreen),
		IntroDone = introAt ~= nil and since >= 0,''', '''			or UiScreens:IsShown(Keys.UiScreens.JudgingScreen)
			or LobbyController.LoadingHeld(), -- (loading screen) never under the join's loading screen
		IntroDone = introAt ~= nil and since >= 0,''')

rep('''local function runAction(action: string): boolean
	if action == "Deploy" and cardOpen and not roomOpen then''', '''local function runAction(action: string): boolean
	if action == "Deploy" and LobbyController.LoadingUp() then
		return false -- (loading screen) F / gamepad X wait for it to go (ContextActionService keys pass a covering GUI)
	end
	if action == "Deploy" and cardOpen and not roomOpen then''')

rep('''		Showroom = showroomState(), -- (weapon showroom)
''', '''		Showroom = showroomState(), -- (weapon showroom)
		LoadingHeld = LobbyController.LoadingHeld(), -- (2026-10-10, loading screen)
		LoadingUp = LobbyController.LoadingUp(),
		IntroOwed = LobbyController.IntroOwed,
''')

rep('''	installDevBridge()
	task.spawn(function()
		bindScreens()''', '''	installDevBridge()
	-- (2026-10-10, loading screen) feature-detected: the join's loading screen holds the entrance, the card and SPAWN
	-- until it reveals the lobby; the entrance then plays during its crossfade
	local okLoading, loadingError = pcall(function()
		local module = game:GetService("ReplicatedFirst"):FindFirstChild("LoadingScreen")
		local loading = if module ~= nil and module:IsA("ModuleScript") then (require(module) :: any) else nil
		if loading == nil or not loading.IsHolding() then
			return
		end
		LobbyController.Loading = loading
		table.insert(connections, loading.Revealing:Connect(function()
			if LobbyController.IntroOwed and shownScreen == Keys.UiScreens.LobbyScreen and lobbyBinder ~= nil then
				lobbyBinder:PlayIntro()
				lobbyIntroAt = os.clock()
			end
			LobbyController.IntroOwed = false
			apply(true)
		end))
		table.insert(connections, loading.Done:Connect(function()
			LobbyController.Loading = nil
			apply(true)
		end))
	end)
	if not okLoading then
		log:Warn("loading screen gate off: %s", tostring(loadingError))
	end
	task.spawn(function()
		bindScreens()''')

open(dst, "w").write(s)
print("applied 8 edits ->", dst, len(s))
