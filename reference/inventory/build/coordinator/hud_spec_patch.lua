-- Applies the HideLobbyHud spec changes to Tests.Inventory.InventoryController.spec (anchored, checksum-checked).
local SES = game:GetService("ScriptEditorService")
local s = game.ServerStorage.Tests.Inventory["InventoryController.spec"]
local src = SES:GetEditorSource(s)
local function sum(t) local h=0 for i=1,#t do h=(h*31+string.byte(t,i))%4294967296 end return h end
local before = sum(src)
if before ~= 1224013519 then return "changed meanwhile: " .. before end

local function replaceOnce(text, old, new)
	local a, b = string.find(text, old, 1, true)
	assert(a, "anchor not found: " .. old:sub(1, 60))
	assert(string.find(text, old, b + 1, true) == nil, "anchor not unique: " .. old:sub(1, 60))
	return text:sub(1, a - 1) .. new .. text:sub(b + 1)
end

src = replaceOnce(src, [==[	lobby under the cover, the return through OpenScreen, none over a pop-up or after a mid-show reopen; off = as built.]==],
[==[	lobby under the cover, the return through OpenScreen, none over a pop-up or after a mid-show reopen; off = as built.
	HideLobbyHud: the lobby buttons away under the same cover, back when the show ends on the plain lobby.]==])

src = replaceOnce(src, [==[		Overlaid = false, -- a pop-up (the Equip frame, Settings) over the lobby
]==], [==[		Overlaid = false, -- a pop-up (the Equip frame, Settings) over the lobby
		LobbyHudShown = false, -- the lobby HUD (LobbyScreen): under the Inventory at the start
		HudCalls = {} :: { boolean },
]==])

src = replaceOnce(src, [==[		Overlaid = function(): boolean
			return w.Overlaid
		end,
	}]==], [==[		Overlaid = function(): boolean
			return w.Overlaid
		end,
		LobbyHud = function(visible: boolean): boolean
			if w.LobbyHudShown == visible then
				return false
			end
			w.LobbyHudShown = visible
			table.insert(w.HudCalls, visible)
			return true
		end,
	}]==])

src = replaceOnce(src, [==[			InventoryController:Stop()
			InventoryController.WalkDuringShow = true
		end)]==], [==[			InventoryController:Stop()
			InventoryController.WalkDuringShow = true
			InventoryController.HideLobbyHud = true
		end)]==])

-- the stand-in flow: Back shows the lobby HUD, OpenScreen("Inventory") covers it (one Menu screen at a time)
src = replaceOnce(src, [==[					table.insert(calls, "Back")
					w.LobbyScreen = "LobbyScreen"
]==], [==[					table.insert(calls, "Back")
					w.LobbyScreen = "LobbyScreen"
					w.LobbyHudShown = true
]==])
src = replaceOnce(src, [==[					table.insert(calls, "Open:" .. id)
					w.LobbyScreen = "InventoryScreen"
]==], [==[					table.insert(calls, "Open:" .. id)
					w.LobbyScreen = "InventoryScreen"
					w.LobbyHudShown = false
]==])

-- the walked show: the HUD goes with the Back, and the return doesn't bring it back (the Inventory covers it)
src = replaceOnce(src, [==[			t.expect(calls).toEqual({ "Back" }) -- the lobby's own screen: the player walks the plate
			local opening = InventoryController:Inspect().Opening
			t.expect(opening.LeftFlow).toBe(true)]==], [==[			t.expect(calls).toEqual({ "Back" }) -- the lobby's own screen: the player walks the plate
			t.expect(w.HudCalls).toEqual({ false }) -- the lobby buttons go too, under the same cover
			t.expect(w.LobbyHudShown).toBe(false)
			local opening = InventoryController:Inspect().Opening
			t.expect(opening.LeftFlow).toBe(true)
			t.expect(opening.HudHidden).toBe(true)]==])
src = replaceOnce(src, [==[			InventoryController:Step(1 / 60, w.Now + 30)
			t.expect(#calls).toBe(2)
			t.expect(binder:count("PlayEntrance")).toBe(1)
		end)]==], [==[			InventoryController:Step(1 / 60, w.Now + 30)
			t.expect(#calls).toBe(2)
			t.expect(binder:count("PlayEntrance")).toBe(1)
			t.expect(w.HudCalls).toEqual({ false }) -- under the Inventory: the flow shows it on the next Back
		end)]==])

-- no return over a pop-up: the HUD comes back
src = replaceOnce(src, [==[			t.expect(table.find(InventoryController:Inspect().History, "opening:noReturn:overlaid")).never.toBeNil()
		end)]==], [==[			t.expect(table.find(InventoryController:Inspect().History, "opening:noReturn:overlaid")).never.toBeNil()
			t.expect(w.HudCalls).toEqual({ false, true }) -- the show ended on the lobby: its buttons come back
			t.expect(w.LobbyHudShown).toBe(true)
		end)

		t.it("walked show, then a deploy: the lobby buttons stay away (the flow shows them on the next lobby visit)", function()
			ready()
			lobbyFlow()
			openAway(5)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			t.expect(w.HudCalls).toEqual({ false })
			w.InLobby = false
			InventoryController:Step(1 / 60, w.Now + 2)
			t.expect(InventoryController:Inspect().Opening).toBeNil()
			t.expect(w.HudCalls).toEqual({ false })
		end)

		t.it("HideLobbyHud off: the player walks with the lobby buttons up", function()
			InventoryController.HideLobbyHud = false
			ready()
			local calls = lobbyFlow()
			openAway(1)
			w.Now += 0.5
			InventoryController:Step(1 / 60, w.Now)
			w.Wipes[1][1]()
			t.expect(calls).toEqual({ "Back" })
			t.expect(#w.HudCalls).toBe(0)
			t.expect(w.LobbyHudShown).toBe(true)
			t.expect(InventoryController:Inspect().Opening.HudHidden).toBe(false)
		end)]==])

-- WalkDuringShow off: no HUD calls either
src = replaceOnce(src, [==[			t.expect(#w.Shows).toBe(1)
			t.expect(w.Shows[1].Wipe).toBe(true)
		end)]==], [==[			t.expect(#w.Shows).toBe(1)
			t.expect(w.Shows[1].Wipe).toBe(true)
			t.expect(#w.HudCalls).toBe(0)
		end)]==])

SES:UpdateSourceAsync(s, function() return src end)
local ctl = SES:GetEditorSource(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController)
return "spec " .. before .. " -> " .. sum(SES:GetEditorSource(s)) .. " | ctl " .. sum(ctl)
