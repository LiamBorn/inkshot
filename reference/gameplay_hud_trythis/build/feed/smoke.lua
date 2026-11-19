-- Smoke test of the strip feed in the FeedSandbox_tmp copy (or the live scripts with LIVE = true).
local LIVE = false
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local client = if LIVE then game.StarterPlayer.StarterPlayerScripts.Client else game.ServerStorage.FeedSandbox_tmp.Client
local mh = client.Controllers.UIController.MatchHud
local GameplayScreen = F:Require(mh.Screens.GameplayScreen)
local Store = F:Require(mh.Store)
local ScreenCloner = F:Require(client.Controllers.UiScreens.ScreenCloner)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")

local function world()
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 8 do
		store:ApplyAttribute(id, ATTR.DisplayName, ({ "Liam", "VEXA", "OKKO", "FROND", "MARLO", "SABLE", "KELP", "MOSS" })[id])
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	return store
end
local function frame(now)
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end
local host = Instance.new("Folder")
local source = game.StarterGui.UI.GameplayHUDScreen
local gui = ScreenCloner.CloneScreen(source, host)
local feedFrame = gui.Screen.KillFeed
feedFrame:SetAttribute("FeedStyle", "Strip")
local store = world()
local screen = GameplayScreen.new({ Gui = gui, Store = store })
local out = {}
local function kill(killer, victim, weapon, now)
	screen:OnElimination({ VictimId = victim, KillerId = killer, AssistIds = {}, SourceKind = "Weapon", WeaponId = weapon, Position = Vector3.zero, ServerTime = now, Headshot = false }, now)
end
kill(3, 2, "InkBurstRifle", 1)
kill(1, 4, "InkShotgun", 1.2)
kill(2, 1, "InkSniper", 1.4)
table.insert(out, "event special: " .. tostring(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1.5)))
table.insert(out, "event special dup: " .. tostring(screen:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1.6)))
table.insert(out, "event flag: " .. tostring(screen:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 4, TeamId = 2, FlagTeamId = 1 }, 1.7)))
for i = 1, 90 do
	screen:Step(frame(1.7 + i / 60))
end
local view = screen:Inspect()
table.insert(out, "Feed: " .. table.concat(view.Feed, " | "))
table.insert(out, "Looks: " .. table.concat(view.FeedLooks, ","))
local sv = view.StripFeed
table.insert(out, string.format("Strip: font %s inset %.1f rect %.1f,%.1f %.1fx%.1f", sv.Font, sv.Inset, sv.Rect.X, sv.Rect.Y, sv.Rect.W, sv.Rect.H))
for _, r in sv.Rows do
	table.insert(out, string.format("  %s slot %d %s %-6s top %.2f target %.2f right %.2f w %.1f pop %.3f glow %s vis %s | %s", r.Name, r.Slot, r.Kind, r.Look, r.Top, r.TargetTop, r.Right, r.Width, r.Pop, tostring(r.Glow), tostring(r.Visible), r.Drawn))
end
-- LeadInset
feedFrame:SetAttribute("LeadInset", 52)
for i = 1, 60 do screen:Step(frame(3.2 + i / 60)) end
local sv2 = screen:Inspect().StripFeed
table.insert(out, string.format("after inset 52: inset %.2f first top %.2f", sv2.Inset, sv2.Rows[1].Top))
-- expiry
for i = 1, 40 do screen:Step(frame(9 + i / 10)) end
table.insert(out, "after 8 s: feed " .. #screen:Inspect().Feed .. " rows " .. #screen:Inspect().StripFeed.Rows)
screen:Destroy()
-- the old path: no FeedStyle
local gui2 = ScreenCloner.CloneScreen(source, host)
local old = GameplayScreen.new({ Gui = gui2, Store = world() })
old:OnElimination({ VictimId = 2, KillerId = 3, AssistIds = {}, SourceKind = "Weapon", WeaponId = "InkAK", Position = Vector3.zero, ServerTime = 1 }, 1)
table.insert(out, "old event: " .. tostring(old:OnFeedEvent({ Kind = "Special", CombatantId = 3, SpecialId = "TidalSlam" }, 1)))
old:Step(frame(1.5))
local ov = old:Inspect()
local lines = 0
for _, c in gui2.Screen.KillFeed:GetChildren() do if string.sub(c.Name, 1, 4) == "Line" then lines += 1 end end
table.insert(out, "old: feed " .. table.concat(ov.Feed, " | ") .. " looks " .. table.concat(ov.FeedLooks, ",") .. " lines " .. lines .. " strip " .. tostring(ov.StripFeed))
old:Destroy()
host:Destroy()
return table.concat(out, "\n")
