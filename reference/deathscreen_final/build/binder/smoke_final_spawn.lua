_G.DsBinderSmoke = { Done = false, Log = nil }
task.spawn(function()
	task.wait()
	local topOk, topErr = pcall(function()
		-- DeathScreenFinal binder smoke test (Edit mode): binds the dispatcher (FreshRequire) to a CLONE of
		-- StarterGui.UI.Drafts.SplattedScreen_Final parked in ServerStorage, drives whole deaths through Step(dt) and returns
		-- the Inspect checkpoints. Nothing outside the clone is touched; the clone is destroyed at the end.
		assert(game.PlaceId == 116196356143708, "wrong place")
		local ServerStorage = game:GetService("ServerStorage")
		local Screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
		local FreshRequire = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
		local Dispatcher = FreshRequire.new():Require(Screens.SplattedScreen)

		local template = game.StarterGui.UI.Drafts:FindFirstChild("SplattedScreen_Final")
		assert(template ~= nil, "no Drafts.SplattedScreen_Final")
		local old = ServerStorage:FindFirstChild("BinderSmoke_Final")
		if old then
			old:Destroy()
		end
		local gui = template:Clone()
		gui.Name = "BinderSmoke_Final"
		gui.Archivable = false
		gui.Parent = ServerStorage

		local log = {}
		local function say(...)
			local parts = table.pack(...)
			for i = 1, parts.n do
				parts[i] = tostring(parts[i])
			end
			table.insert(log, table.concat(parts, " "))
		end
		local calls = { Respawn = 0, Leave = 0, Shown = {} }
		local leaveAnswer = true
		local canRespawn = true
		local host = {
			LocalColor = function()
				return Color3.fromRGB(178, 240, 44)
			end,
			RequestRespawnNow = function()
				calls.Respawn += 1
			end,
			SetShown = function(shown, instant)
				table.insert(calls.Shown, tostring(shown))
			end,
			IsHudVisible = function()
				return true
			end,
			CanRespawn = function()
				return canRespawn
			end,
			RequestLeave = function()
				calls.Leave += 1
				return leaveAnswer
			end,
		}
		local screen = Dispatcher.new(host, function()
			return gui
		end)
		say("Design", screen.Design, "supports", Dispatcher.supports and Dispatcher.supports(gui))

		local S0 = 5000 -- server time of the splat
		local clock = 100 -- the Step clock
		local function info(extra)
			local i = {
				KillerName = "LIAMBORN",
				WeaponId = "InkShotgun",
				SourceKind = "Weapon",
				Color = Color3.fromRGB(47, 91, 255),
				DiedAt = S0,
				ReadyAt = S0 + 5,
				RespawnAt = S0 + 10,
				LobbyLockUntil = S0 + 5,
			}
			for k, v in extra or {} do
				i[k] = v
			end
			return i
		end
		local function fmt(v)
			if type(v) == "table" then
				local keys = {}
				for k in v do
					table.insert(keys, k)
				end
				table.sort(keys)
				local out = {}
				for _, k in keys do
					table.insert(out, k .. "=" .. fmt(v[k]))
				end
				return "{" .. table.concat(out, " ") .. "}"
			elseif type(v) == "number" then
				return string.format("%.3f", v)
			end
			return tostring(v)
		end
		local function snap(label, s)
			local i = screen:Inspect()
			say(string.format("[%s t=%.2f]", label, s), "Mode", i.Mode, "RN", i.RespawnNow, "Btn", i.ButtonText, "Face", i.ButtonFace,
				"Fill", fmt(i.SpawnFill), "Key", i.SpawnKey, fmt(i.SpawnKeyShown), "Count", i.Count .. "/" .. i.CountPhase, "Shine", fmt(i.Shine))
			say("   Lobby", fmt(i.Lobby), "Wave", fmt(i.Wave), "Wiggle", fmt(i.Wiggle), "Entered", fmt(i.Entered), "Hit", fmt(i.Hit), "Droplets", fmt(i.Droplets), "Falling", fmt(i.Falling))
		end
		local t = 0
		local function stepTo(target, dt)
			dt = dt or 1 / 60
			local n = 0
			while t < target - 1e-9 do
				t = math.min(target, t + dt)
				screen:Step({ Now = clock + t, ServerNow = S0 + t, Dt = dt, Device = "KeyboardMouse" })
				n += 1
				if n % 30 == 0 then
					task.wait()
				end
			end
		end
		local function start(extra)
			t = 0
			clock += 30 -- a fresh death on a clock that keeps going
			screen:Show(info(extra), clock)
			screen:Step({ Now = clock, ServerNow = S0, Dt = 0, Device = "KeyboardMouse" })
		end

		local ok, err = pcall(function()
			-- 1. a TDM splat: locked LOBBY pressed at 4 s, the lock ends at 5 s, a lit press at 6.3 s
			screen:SetRespawnKey("SPACE")
			screen:SetLobbyKey("L")
			start()
			stepTo(0.3)
			snap("slam", t)
			stepTo(1.0)
			snap("wave in", t)
			stepTo(2.3)
			snap("both landing", t)
			stepTo(3.2)
			snap("waiting", t)
			-- the card parts at 3.2 s (the fill's box, the key line, LOBBY locked)
			local card = gui.Screen:FindFirstChild("SplatCard", true)
			local fill = card.SpawnButton.Fill
			say("   fill", fill.Visible, fmt({ X = fill.Size.X.Scale, P = fill.Position.X.Scale }), "face", card.SpawnButton.Face.UIGradient.Color.Keypoints[2].Value:ToHex(),
				"lobbyFace", card.LobbyButton.Face.UIGradient.Color.Keypoints[1].Value:ToHex(), "key", card.LobbyButton.Key.Text, card.LobbyButton.Key.TextTransparency)
			local strip = gui.Screen.Border.Wave.T48
			say("   T48", fmt({ SY = strip.Size.Y.Scale, PY = strip.Position.Y.Scale }), "tiles", gui.Screen.Border.TileR0C1.Visible, "wave", gui.Screen.Border.Wave.Visible)
			say("   splat", fmt({ SX = card.Splat.Size.X.Scale, SY = card.Splat.Size.Y.Scale, R = card.Splat.Rotation }))
			stepTo(4.0)
			local pressed = screen:TryLeave(clock + t)
			say("TryLeave locked ->", pressed, "leave calls", calls.Leave)
			stepTo(4.1)
			snap("refused", t)
			say("   lobby key", card.LobbyButton.Key.Text, card.LobbyButton.Key.TextColor3:ToHex(), "stroke", card.LobbyButton.Key.UIStroke.Enabled, "x", fmt(card.LobbyButton.Position.X.Scale))
			stepTo(5.05)
			snap("ready", t)
			stepTo(5.3)
			snap("ready+", t)
			stepTo(6.2)
			snap("lit", t)
			screen:_setHover("Lobby", true)
			stepTo(6.35)
			snap("lobby hovered", t)
			say("   lobby words", card.LobbyButton.Label.Text.TextColor3:ToHex(), "size", fmt(card.LobbyButton.Size.X.Scale))
			pressed = screen:TryLeave(clock + t)
			say("TryLeave lit ->", pressed, "leave calls", calls.Leave)
			screen:SetLeave("Leaving...", "Busy")
			stepTo(6.6)
			snap("leaving", t)
			say("TryRespawnNow while leaving ->", screen:TryRespawnNow(clock + t))
			-- the row refuses after all ("In combat"): SPAWN comes back
			screen:SetLeave("In combat", "Refused")
			stepTo(6.9)
			snap("row refused", t)
			screen:SetLeave("Lobby", "Idle")
			screen:_setHover("Lobby", false)
			stepTo(7.2)
			snap("after refusal", t)
			screen:Hide(true)

			-- 2. the SPAWN path: ready at 5 s, pressed at 5.5 s, then the cover
			start()
			stepTo(5.5)
			screen:_setHover("Spawn", true)
			stepTo(5.62)
			snap("spawn hovered", t)
			say("TryRespawnNow ->", screen:TryRespawnNow(clock + t), "respawn calls", calls.Respawn)
			stepTo(5.8)
			snap("spawning", t)
			say("TryLeave after SPAWN ->", screen:TryLeave(clock + t))
			canRespawn = false
			stepTo(6.3)
			snap("covered", t)
			canRespawn = true
			screen:_setHover("Spawn", false)
			screen:Hide(true)

			-- 3. a matchmade splat: no lock (LOBBY lands lit), RequestLeave refused -> "Can't now"; then LobbyAllowed false
			leaveAnswer = false
			start({ LobbyLockUntil = 0 }) -- (<= DiedAt: no lock)
			stepTo(3.4)
			snap("no lock", t)
			say("TryLeave not sent ->", screen:TryLeave(clock + t), "leave calls", calls.Leave)
			stepTo(3.5)
			snap("not sent", t)
			screen:Hide(true)
			leaveAnswer = true
			start({ LobbyAllowed = false })
			stepTo(3.0)
			snap("not allowed", t)
			say("TryLeave hidden ->", screen:TryLeave(clock + t))
			screen:Hide(true)

			-- 4. touch keys: no key lines; the refusal still shows
			screen:SetRespawnKey("")
			screen:SetLobbyKey("")
			start()
			stepTo(3.0)
			snap("touch", t)
			screen:TryLeave(clock + t)
			stepTo(3.1)
			snap("touch refused", t)
			screen:Hide(true)
		end)
		if not ok then
			say("ERROR", err)
		end
		-- clean-up: no runtime leftovers after Destroy
		screen:Destroy()
		local leftovers = 0
		for _, d in gui:GetDescendants() do
			if d:GetAttribute("DeathRuntime") == true then
				leftovers += 1
			end
		end
		say("Destroy leftovers", leftovers, "SetShown calls", #calls.Shown)
		gui:Destroy()
		_G.DsBinderSmoke.Log = table.concat(log, "\n")
		_G.DsBinderSmoke.Done = true

	end)
	if not topOk then
		_G.DsBinderSmoke.Log = "TOP ERROR " .. tostring(topErr)
		_G.DsBinderSmoke.Done = true
	end
end)
return "started"
