-- DeathScreenFinal binder smoke test 2 (Edit mode, background task; log in _G.DsBinderSmoke2): the switches and the
-- other modes. Clones only (ServerStorage), destroyed at the end.
--   Jelly: a clone of the live StarterGui.UI.SplattedScreen (today's template) still binds Jelly; the Final calls no-op
--   BorderWave = false: the 8 tiles draw the border, Wave hidden, nothing moves
--   SplatWiggle = false: the splat stays still
--   MotionStyle = "Goo": no wave, no wiggle, SPAWN / LOBBY only fade
--   Reduce Motion (UiFx configured reduced on this loader's copy) with FullMotion = false: the same
_G.DsBinderSmoke2 = { Done = false, Log = nil }
task.spawn(function()
	task.wait()
	local log = {}
	local function say(...)
		local parts = table.pack(...)
		for i = 1, parts.n do
			parts[i] = tostring(parts[i])
		end
		table.insert(log, table.concat(parts, " "))
	end
	local made = {}
	local ok, err = pcall(function()
		assert(game.PlaceId == 116196356143708, "wrong place")
		local ServerStorage = game:GetService("ServerStorage")
		local Client = game.StarterPlayer.StarterPlayerScripts.Client
		local Screens = Client.Controllers.UIController.MatchHud.Screens
		local FreshRequire = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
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
		local function bind(source, name, attrs, reduced)
			local loader = FreshRequire.new()
			local Dispatcher = loader:Require(Screens.SplattedScreen)
			if reduced then
				loader:Require(Client.UI.UiFx).Configure({ ReducedMotion = true })
			end
			local gui = source:Clone()
			gui.Name = name
			gui.Archivable = false
			for k, v in attrs or {} do
				gui:SetAttribute(k, v)
			end
			gui.Parent = ServerStorage
			table.insert(made, gui)
			local screen = Dispatcher.new({
				LocalColor = function()
					return Color3.new(1, 1, 1)
				end,
				RequestRespawnNow = function() end,
				IsHudVisible = function()
					return true
				end,
				CanRespawn = function()
					return true
				end,
				RequestLeave = function()
					return true
				end,
			}, function()
				return gui
			end)
			return screen, gui
		end
		local S0, clock = 7000, 500
		local function run(screen, upTo, extra)
			local info = {
				KillerName = "LIAMBORN",
				WeaponId = "InkShotgun",
				SourceKind = "Weapon",
				Color = Color3.fromRGB(255, 138, 20),
				DiedAt = S0,
				ReadyAt = S0 + 5,
				RespawnAt = S0 + 10,
				LobbyLockUntil = S0 + 5,
			}
			for k, v in extra or {} do
				info[k] = v
			end
			clock += 50
			screen:Show(info, clock)
			local t, n = 0, 0
			while t < upTo - 1e-9 do
				t = math.min(upTo, t + 1 / 60)
				screen:Step({ Now = clock + t, ServerNow = S0 + t, Dt = 1 / 60, Device = "KeyboardMouse" })
				n += 1
				if n % 30 == 0 then
					task.wait()
				end
			end
		end
		local drafts = game.StarterGui.UI.Drafts
		local final = drafts:FindFirstChild("SplattedScreen_Final")
		local live = game.StarterGui.UI:FindFirstChild("SplattedScreen")
		assert(final ~= nil and live ~= nil, "templates missing")

		-- Jelly: today's live template
		do
			local screen, gui = bind(live, "BinderSmoke_Jelly")
			run(screen, 6.2)
			local i = screen:Inspect()
			say("[Jelly]", "Design", i.Design, "Mode", i.Mode, "Spawn attr", live:GetAttribute("Spawn"), "RN", i.RespawnNow, "Btn", i.ButtonText,
				"KeyCap", i.KeyCap, "Shine", i.Shine, "Jelly", fmt(i.Jelly), "Count", i.Count .. "/" .. i.CountPhase)
			say("   Final fields", fmt({ Lobby = i.Lobby, Wave = i.Wave, Wiggle = i.Wiggle, SpawnFill = i.SpawnFill, SpawnKey = i.SpawnKey }),
				"TryLeave", screen:TryLeave(nil), "Health", fmt(i.Health), "Gun", fmt(i.Gun))
			screen:SetLobbyKey("Y")
			screen:SetLeave("Leaving...", "Busy")
			screen:Step({ Now = clock + 6.3, ServerNow = S0 + 6.3, Dt = 1 / 60, Device = "KeyboardMouse" })
			local j = screen:Inspect()
			say("   after Final calls", "Btn", j.ButtonText, "RN", j.RespawnNow, "TryRespawnNow", screen:TryRespawnNow(clock + 6.3), "Lobby", fmt(j.Lobby))
			screen:Destroy()
		end

		-- BorderWave = false
		do
			local screen, gui = bind(final, "BinderSmoke_NoWave", { BorderWave = false })
			run(screen, 3.2)
			local i = screen:Inspect()
			local border = gui.Screen.Border
			local tilesShown = 0
			for _, c in border:GetChildren() do
				if string.match(c.Name, "^TileR%dC%d$") and c.Visible then
					tilesShown += 1
				end
			end
			local d = border.Drips.Drip03
			say("[BorderWave=false]", "Wave", fmt(i.Wave), "tiles shown", tilesShown, "Wave visible", border.Wave.Visible,
				"T48 SY", fmt(border.Wave.T48.Size.Y.Scale), "Drip03 PY", fmt(d.Position.Y.Scale), "Wiggle", fmt(i.Wiggle))
			screen:Destroy()
		end

		-- the wave on: a drip rides it (compare Drip03 with the run above at the same t)
		do
			local screen, gui = bind(final, "BinderSmoke_Wave")
			run(screen, 3.2)
			local i = screen:Inspect()
			local border = gui.Screen.Border
			local d = border.Drips.Drip03
			say("[BorderWave=true]", "Wave", fmt(i.Wave), "Wave visible", border.Wave.Visible, "T48 SY", fmt(border.Wave.T48.Size.Y.Scale),
				"Drip03 PY", fmt(d.Position.Y.Scale), "L15 SX", fmt(border.Wave.L15.Size.X.Scale), "B48 SY", fmt(border.Wave.B48.Size.Y.Scale))
			screen:Destroy()
		end

		-- SplatWiggle = false
		do
			local screen, gui = bind(final, "BinderSmoke_NoWiggle", { SplatWiggle = false })
			run(screen, 3.2)
			local i = screen:Inspect()
			local splat = gui.Screen:FindFirstChild("SplatCard", true).Splat
			say("[SplatWiggle=false]", "Wiggle", fmt(i.Wiggle), "Splat size", fmt({ X = splat.Size.X.Scale, Y = splat.Size.Y.Scale }),
				"rot", fmt(splat.Rotation), "Wave", fmt(i.Wave))
			screen:Destroy()
		end

		-- MotionStyle = "Goo"
		do
			local screen, gui = bind(final, "BinderSmoke_Goo", { MotionStyle = "Goo" })
			run(screen, 2.4)
			local card = gui.Screen:FindFirstChild("SplatCard", true)
			local lobby = card.LobbyButton
			local a = screen:Inspect()
			say("[Goo t=2.4]", "Motion", a.Motion, "Wave", fmt(a.Wave), "Wiggle", fmt(a.Wiggle), "LOBBY rot", fmt(lobby.Rotation),
				"size", fmt(lobby.Size.X.Scale), "face transp", fmt(lobby.Face.BackgroundTransparency))
			screen:Destroy()
		end

		-- Reduce Motion (FullMotion off)
		do
			local screen, gui = bind(final, "BinderSmoke_Reduced", { FullMotion = false }, true)
			run(screen, 5.3)
			local card = gui.Screen:FindFirstChild("SplatCard", true)
			local spawn = card.SpawnButton
			local i = screen:Inspect()
			say("[Reduced t=5.3]", "Wave", fmt(i.Wave), "Wiggle", fmt(i.Wiggle), "SPAWN size", fmt(spawn.Size.X.Scale), "rot", fmt(spawn.Rotation),
				"Lobby", fmt(i.Lobby))
			screen:Destroy()
		end
	end)
	if not ok then
		say("ERROR", err)
	end
	for _, gui in made do
		gui:Destroy()
	end
	_G.DsBinderSmoke2.Log = table.concat(log, "\n")
	_G.DsBinderSmoke2.Done = true
end)
return "started"
