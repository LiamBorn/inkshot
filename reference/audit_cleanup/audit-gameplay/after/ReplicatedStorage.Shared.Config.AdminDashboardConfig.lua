--!strict
--[[
	AdminDashboardConfig: the admin dashboard's pages, rows and motion (admin dashboard, 2026-10-14).
	Plan: reference/admin_dashboard/PLAN.md §5 (rows), §6 (motion); record: reference/admin_dashboard/build/CHANGES.md.
	The layout is the Figma "AdminPanel v2" (852:146): 2 columns x 8 plates per page, a tab rail on the left.

	A row = { Col 0|1, Row 0..7, Kind, Title, Sub, ... }. Kinds and their fields:
	  Toggle    Send (on) [+ SendOff], State          an on / off switch
	  Slider    Send, State, Min, Max, Step           a 0.25-step slider; sent once, on release
	  Dropdown  Send, State?, Options, First?, Group?  a list; Options = { Arg = { cmd, n } } (the command's own
	                                                   argument suggestions, ArgTypes) or { List = { {Label, Send} } }
	  Buttons   Buttons = { { Label, Send, Body?, Mass? } }   Mass: aimed at a group, the first click says "Sure?"
	  Stepper   Send, Min, Max, Step, Default, Format  sent 0.45 s after the last click
	  Confirm   Send, Label                           first click "Sure?" (3 s), second click sends
	  Text      Send?, Placeholder, Store?            a text box (+ Send); Store = the page remembers it ($name)
            (a Dropdown with Store may give StoreDefault: the stored value before anything is picked)
	  Target    Options                               the page's target (Players / Player suggestions)
	  Empty
	Send = { command, { args } }, or a list of those (sent in order). Arg tokens:
	  "$target"   the page target's wire (Players token, e.g. "me", "all", "bots", "u:123")
	  "$player"   the page target as ONE player (Player wire: a UserId); refuses a group
	  "$players"  the page target as a Players token
	  "$state"    "on" / "off" (toggles)
	  "$value"    the row's value (slider number, stepper number, a dropdown option's wire)
	  "$text"     the row's text box
	  "$<Key>"    a value another row stored (Store = "<Key>")
	A command whose catalog entry has Confirm = true gets the trailing confirm flag automatically.
	State = { Attr = "AdminInfInk" } (the target player's attribute) or { Replicated = "BotsFrozen", Invert? }.
	Body = true: needs a character; in the lobby the toast adds "starts when you deploy" (PLAN §4).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable) -- (audit 2026-11-13, Round 5, shared#42) deep-frozen

local Config = {}

Config.Version = "AdminDashboardV2"
Config.Key = Enum.KeyCode.RightBracket -- "]" (not an InputConfig action: see AdminController's header)
Config.DisplayOrder = 88 -- above transitions (70/71), below the "\" bar (90)
Config.ScreenName = "AdminDashboardScreen"
Config.Request = { Retry = 0.1, Timeout = 3.5 }

-- PLAN §6, design seconds at full speed
Config.Motion = {
	Scrim = { Lobby = 0.55, Match = 0.25, Fade = 0.25 }, -- (live check 2026-10-14) 0.36 let lobby pop-ups read through
	Open = { RowDelay = 0.035, ColDelay = 0.06, First = 0.06, Slide = 46, SlideTime = 0.3, From = 0.7, Peak = 1.04, Hit = 0.16, Settle = 0.22 },
	Close = { RowDelay = 0.018, ColDelay = 0.02, Time = 0.18, Scale = 0.85, Hide = 0.45 },
	Rail = { Stagger = 0.03, From = 1.6, Peak = 0.96, Hit = 0.13, Settle = 0.16 },
	Hover = { In = 0.1, Out = 0.14, Lift = 2, Scale = 0.012, Shine = 0.5 },
	Press = 0.26,
	Ring = 0.44,
	State = 0.14,
	Flash = 0.65,
	Shake = { Time = 0.45, Px = 8, Swings = 3 },
	Dropdown = { Unfold = 0.22, Fold = 0.12, Stagger = 0.018, Flip = 0.22 },
	Page = { Out = 0.12, In = 0.22, Gap = 0.1, RowDelay = 0.025 },
	Toast = { In = 0.18, Life = 2.9, Out = 0.3, Max = 3, Gap = 54 },
	Confirm = 3,
	Stepper = 0.45,
}

Config.Colors = {
	On = Color3.fromRGB(68, 255, 0),
	Off = Color3.fromRGB(255, 0, 14),
	Lime = Color3.fromRGB(218, 250, 25),
	White = Color3.fromRGB(255, 255, 255),
	Black = Color3.fromRGB(0, 0, 0),
}

local function tg(c, r, title, sub, send, state, extra): any
	local row = { Col = c, Row = r, Kind = "Toggle", Title = title, Sub = sub, Send = send, State = state }
	for k, v in extra or {} do
		row[k] = v
	end
	return row
end
local function sl(c, r, title, sub, cmd, min, max, attr): any
	return { Col = c, Row = r, Kind = "Slider", Title = title, Sub = sub, Send = { cmd, { "$target", "$value" } },
		Min = min, Max = max, Step = 0.25, State = { Attr = attr } }
end
local function bt(c, r, title, sub, buttons): any
	return { Col = c, Row = r, Kind = "Buttons", Title = title, Sub = sub, Buttons = buttons }
end
local function dd(c, r, title, sub, options, send, extra): any
	local row = { Col = c, Row = r, Kind = "Dropdown", Title = title, Sub = sub, Options = options, Send = send }
	for k, v in extra or {} do
		row[k] = v
	end
	return row
end
local function cf(c, r, title, sub, label, send): any
	return { Col = c, Row = r, Kind = "Confirm", Title = title, Sub = sub, Label = label, Send = send }
end
local function empty(c, r): any
	return { Col = c, Row = r, Kind = "Empty" }
end

Config.Pages = {
	{
		Id = "Powers", Label = "Powers", Target = "me",
		Rows = {
			tg(0, 0, "Infinite Ink", "No need for recharging", { "infink", { "$target", "$state" } }, { Attr = "AdminInfInk" }, { Body = true }),
			sl(0, 1, "Movement Speed", "Lets see how fast you can go", "speed", 0.5, 3, "AdminSpeed"),
			tg(0, 2, "Invincibility", "Whats the point in dying", { "god", { "$target", "$state" } }, { Attr = "AdminGod" }, { Body = true }),
			tg(0, 3, "Fly", "Space up, Ctrl down", { "fly", { "$target", "$state" } }, { Attr = "AdminFly" }, { Body = true }),
			sl(0, 4, "Super Jump", "Bounce over everything", "jump", 1, 4, "AdminJump"),
			sl(0, 5, "Rapid Fire", "More ink, more often", "firerate", 1, 3, "AdminFireRate"),
			tg(0, 6, "One-Shot Splats", "Every hit is a splat", { "oneshot", { "$target", "$state" } }, { Attr = "AdminOneShot" }, { Body = true }),
			tg(0, 7, "Instant Respawn", "Skip the wait after a splat", { "fastrespawn", { "$target", "$state" } }, { Attr = "AdminFastRespawn" }, { Body = true }),
			tg(1, 0, "Explosives?", "Time to explode a few people", { "explosive", { "$target", "$state" } }, { Attr = "AdminExplosive" }, { Body = true }),
			tg(1, 1, "Auto Aim", "Whats the point in aiming at people", { "autoaim", { "$target", "$state" } }, { Attr = "AdminAutoAim" }, { Body = true }),
			dd(1, 2, "Equip Weapon", "Pick a weapon, any weapon ;)", { Arg = { "weapon", 2 } }, { "weapon", { "$target", "$value", "changed" } },
				{ First = { Label = "My Loadout", Value = "", Send = { "unweapon", { "$target" } } }, Group = "WeaponClass", State = { Attr = "AdminWeapon" }, Body = true }),
			tg(1, 3, "Infinite Special", "Special ready, every time", { "infspecial", { "$target", "$state" } }, { Attr = "AdminInfSpecial" }, { Body = true }),
			tg(1, 4, "Big Ink", "Twice the splat, twice the turf", { "bigink", { "$target", "$state" } }, { Attr = "AdminBigInk" }, { Body = true }),
			dd(1, 5, "Name Tags", "See names through walls", {
				List = {
					{ Label = "Off", Value = "off", Send = { { "nametags", { "off", "me" } }, { "nametags", { "off", "everyone" } } } },
					{ Label = "Just me", Value = "me", Send = { { "nametags", { "on", "me" } } } },
					{ Label = "Everyone", Value = "everyone", Send = { { "nametags", { "on", "everyone" } } } },
				},
			}, nil, { State = { NameTags = true }, Placeholder = "Off" }),
			dd(1, 6, "Spectate", "Watch anyone, from anywhere", { Arg = { "spectate", 1 } }, { "spectate", { "$value" } },
				{ First = { Label = "Off", Value = "", Send = { "spectate", {} } }, State = { Attr = "AdminSpectate", Player = true } }),
			bt(1, 7, "Quick Actions", "Patch yourself up", {
				{ Label = "Heal", Send = { "heal", { "$target" } }, Body = true },
				{ Label = "Refill", Send = { "refill", { "$target" } }, Body = true },
				{ Label = "Respawn", LobbyLabel = "Deploy", Send = { "respawn", { "$target" } } },
			}),
		},
	},
	{
		-- (review fix 2026-10-14) no target until one is picked (was "all"): a stray click never hits everyone
		Id = "Players", Label = "Players", Target = "",
		Rows = {
			{ Col = 0, Row = 0, Kind = "Target", Title = "Target", Sub = "Who these rows act on", Options = { Arg = { "respawn", 1 } }, Default = "" }, -- respawn's Players arg: players + bots, lobby included (freeze's needs a body)
			bt(0, 1, "Teleport", "Move them around", {
				{ Label = "Bring", Send = { "bring", { "$target" } } },
				{ Label = "Go To", Send = { "to", { "$player" } } },
			}),
			tg(0, 2, "Freeze", "Stop right there", { "freeze", { "$target" } }, { Attr = "AdminFrozen" }, { SendOff = { "unfreeze", { "$target" } } }),
			tg(0, 3, "Invincibility", "Nobody can splat them", { "god", { "$target", "$state" } }, { Attr = "AdminGod" }),
			tg(0, 4, "Fly", "Give them wings", { "fly", { "$target", "$state" } }, { Attr = "AdminFly" }),
			sl(0, 5, "Movement Speed", "Speed them up or slow them down", "speed", 0.5, 3, "AdminSpeed"),
			tg(0, 6, "Infinite Ink", "No need for recharging", { "infink", { "$target", "$state" } }, { Attr = "AdminInfInk" }),
			tg(0, 7, "Explosives?", "Their shots explode too", { "explosive", { "$target", "$state" } }, { Attr = "AdminExplosive" }),
			bt(1, 0, "Splat or Respawn", "Nobody gets the kill", {
				{ Label = "Splat", Send = { "kill", { "$target" } }, Mass = true },
				{ Label = "Respawn", Send = { "respawn", { "$target" } } },
			}),
			bt(1, 1, "Patch Up", "Health, ink and special", {
				{ Label = "Heal", Send = { "heal", { "$target" } } },
				{ Label = "Refill", Send = { "refill", { "$target" } } },
				{ Label = "Charge", Send = { "charge", { "$target" } } },
			}),
			dd(1, 2, "Team", "Swap sides", { Arg = { "team", 2 } }, { "team", { "$target", "$value" } }),
			dd(1, 3, "Weapon", "Until their next spawn", { Arg = { "weapon", 2 } }, { "weapon", { "$target", "$value" } }, { Group = "WeaponClass" }),
			dd(1, 4, "Teleport To", "Send them to someone", { Arg = { "tp", 2 } }, { "tp", { "$target", "$value" } }),
			bt(1, 5, "Spectate", "Watch their screen", { { Label = "Watch", Send = { "spectate", { "$player" } } } }),
			bt(1, 6, "Give Coins", "Straight into their wallet", {
				{ Label = "100", Send = { "give", { "$target", "coins", 100 } }, Mass = true },
				{ Label = "1K", Send = { "give", { "$target", "coins", 1000 } }, Mass = true },
				{ Label = "10K", Send = { "give", { "$target", "coins", 10000 } }, Mass = true },
			}),
			dd(1, 7, "Title", "Give and equip a title", { Arg = { "title", 1 } }, { "title", { "$value", "$target" } }),
		},
	},
	{
		Id = "Match", Label = "Match",
		Rows = {
			{ Col = 0, Row = 0, Kind = "Stepper", Title = "Round Timer", Sub = "Set the clock", Send = { "time", { "$value" } },
				Min = 10, Max = 600, Step = 30, Default = 120, Format = "Clock" },
			tg(0, 1, "Pause Timer", "Stop the clock", { "pausetimer", { "$state" } }, { Replicated = "MatchClockPaused" }),
			bt(0, 2, "Skip Phase", "Intro, results or map vote", { { Label = "Skip", Send = { "skip", {} } } }),
			cf(0, 3, "End Round", "Results now, no rewards", "End", { "endround", {} }),
			cf(0, 4, "New Round", "Start over right now", "Start", { "startround", {} }),
			dd(0, 5, "Next Map", "Picked for the next round", { Arg = { "map", 1 } }, { "map", { "$value" } }, { Placeholder = "Pick map" }),
			dd(0, 6, "Next Mode", "Picked for the next round", { Arg = { "mode", 1 } }, { "mode", { "$value" } }, { Placeholder = "Pick mode" }),
			{ Col = 0, Row = 7, Kind = "Stepper", Title = "Bot Fill", Sub = "Bots fill each team up to", Send = { "bots", { "$value" } },
				Min = 0, Max = 8, Step = 1, Default = 4 },
			tg(1, 0, "Freeze Bots", "Bots stand still", { "freezebots", { "$state" } }, { Replicated = "BotsFrozen" }),
			cf(1, 1, "Clear Ink", "Wipe the whole map", "Clear", { "clearink", {} }),
			dd(1, 2, "Paint Map", "One team's ink everywhere", { Arg = { "fillink", 1 } }, { "fillink", { "$value" } }, { Placeholder = "Pick team" }),
			tg(1, 3, "Rotation", "Rounds keep coming", { "rotation", { "$state" } }, { Replicated = "RotationOff", Invert = true }),
			{ Col = 1, Row = 4, Kind = "Text", Title = "Announce", Sub = "To everyone", Placeholder = "Type a message", Send = { "announce", { "$text" } } },
			empty(1, 5), empty(1, 6), empty(1, 7),
		},
	},
	{
		Id = "Data", Label = "Data", Target = "me", OnePlayer = true,
		Rows = {
			{ Col = 0, Row = 0, Kind = "Target", Title = "Player", Sub = "Whose data these rows change", Options = { Arg = { "stats", 1 } }, Default = "me" },
			bt(0, 1, "Give Coins", "Straight into their wallet", {
				{ Label = "100", Send = { "give", { "$players", "coins", 100 } } },
				{ Label = "1K", Send = { "give", { "$players", "coins", 1000 } } },
				{ Label = "10K", Send = { "give", { "$players", "coins", 10000 } } },
			}),
			bt(0, 2, "Give XP", "Level-ups count", {
				{ Label = "500", Send = { "give", { "$players", "xp", 500 } } },
				{ Label = "5K", Send = { "give", { "$players", "xp", 5000 } } },
				{ Label = "50K", Send = { "give", { "$players", "xp", 50000 } } },
			}),
			{ Col = 0, Row = 3, Kind = "Stepper", Title = "Set Level", Sub = "Between 1 and 100", Send = { "setlevel", { "$players", "$value" } },
				Min = 1, Max = 100, Step = 1, Default = 10 },
			dd(0, 4, "Give Item", "A weapon or a skin", { Arg = { "give", 2 } }, { "give", { "$players", "$value" } }, { Placeholder = "Pick item", Skip = { coins = true, xp = true } }),
			dd(0, 5, "Title", "Give and equip a title", { Arg = { "title", 1 } }, { "title", { "$value", "$players" } }),
			dd(0, 6, "Give Boost", "2x XP, 2x coins, rerolls", { Arg = { "item", 2 } }, { "item", { "$players", "$value", 1 } }, { Placeholder = "Pick boost" }),
			bt(0, 7, "Stats", "Coins, level, K/D", { { Label = "View", Send = { "stats", { "$player" } } } }),
			dd(1, 0, "Give Crate", "Lands on the lobby plate", { Arg = { "crate", 2 } }, { "crate", { "$players", "$value" } }, { Placeholder = "Pick crate" }),
			dd(1, 1, "Open Crates", "Your own, everyone watches", { Arg = { "opencrate", 1 } }, { "opencrate", { "$value" } }, { Placeholder = "Pick crate" }),
			dd(1, 2, "Rig Next Crate", "Your own rolls, this server", { Arg = { "craterig", 1 } }, { "craterig", { "$value" } }, { Placeholder = "Pick tier" }),
			bt(1, 3, "Quests", "This week's quests", { { Label = "View", Send = { "quests", { "$player" } } } }),
			bt(1, 4, "Finish a Quest", "Quest 1, 2 or 3", {
				{ Label = "1", Send = { "quest", { "$player", 1, "complete" } } },
				{ Label = "2", Send = { "quest", { "$player", 2, "complete" } } },
				{ Label = "3", Send = { "quest", { "$player", 3, "complete" } } },
			}),
			bt(1, 5, "New Quests", "Draw this week again", { { Label = "Redraw", Send = { "questweek", { "$player" } } } }),
			cf(1, 6, "Reset Data", "Keeps Robux purchases", "Reset", { "resetdata", { "$player" } }),
			empty(1, 7),
		},
	},
	{
		Id = "Moderation", Label = "Moderation", Target = "", OnePlayer = true,
		Rows = {
			{ Col = 0, Row = 0, Kind = "Target", Title = "Player", Sub = "Who these rows act on", Options = { Arg = { "kick", 1 } }, Default = "" },
			{ Col = 0, Row = 1, Kind = "Text", Title = "Reason", Sub = "Shown to them", Placeholder = "Reason", Store = "reason" },
			cf(0, 2, "Kick", "Disconnect them now", "Kick", { "kick", { "$player", "$reason" } }),
			dd(0, 3, "Ban Length", "How long the ban lasts", { Arg = { "ban", 2 } }, nil, { Store = "length", Placeholder = "1 day", StoreDefault = 86400 }), -- Duration wire: seconds
			cf(0, 4, "Ban", "Every server, never an admin", "Ban", { "ban", { "$player", "$length", "$reason" } }),
			{ Col = 0, Row = 5, Kind = "Text", Title = "Unban", Sub = "Name or UserId", Placeholder = "Username", Send = { "unban", { "$text" } } },
			empty(0, 6), empty(0, 7),
			bt(1, 0, "Admin Log", "The last actions here", { { Label = "Open", Send = { "logs", {} } } }),
			bt(1, 1, "Admins", "Who has access", { { Label = "List", Send = { "admins", {} } } }),
			bt(1, 2, "Command Bar", "Type any command", { { Label = "Open \\", Local = "CommandBar" } }),
			cf(1, 3, "Shutdown", "Warns everyone, then closes", "Shut Down", { "shutdown", {} }),
			empty(1, 4), empty(1, 5), empty(1, 6), empty(1, 7),
		},
	},
}

-- Equip Weapon's list headers (CrosshairConfig's classes); unknown guns go under "Other".
Config.WeaponClass = {
	Order = { "Assault Rifles", "SMGs", "Shotguns", "Snipers", "Pistols", "Explosives", "Other" },
	ByStyle = { Rifle = "Assault Rifles", SMG = "SMGs", Shotgun = "Shotguns", Sniper = "Snipers", Pistol = "Pistols", Explosive = "Explosives" },
}

return Immutable.deepFreeze(Config)
