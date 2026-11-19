-- READ-ONLY check of ul-lobby (Update List build, 2026-11-11): run in Edit; returns one line per script
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local out = {}
local function check(name, parent, child, expLen, expCk, hunks)
	local inst = parent:FindFirstChild(child)
	if not inst then table.insert(out, name .. " MISSING") return end
	local src = inst.Source
	local line = name .. " " .. #src .. "/" .. ck(src)
	if expLen then line ..= if #src == expLen and ck(src) == expCk then " EXACT" else " DIFF" end
	local counts = {}
	for _, hk in ipairs(hunks) do
		local pre, len, sum, n, p = hk[1], hk[2], hk[3], 0, 1
		while true do
			local a = string.find(src, pre, p, true)
			if not a then break end
			if ck(string.sub(src, a, a + len - 1)) == sum and a + len - 1 <= #src then n += 1 end
			p = a + 1
		end
		table.insert(counts, n)
	end
	table.insert(out, line .. " hunks=" .. table.concat(counts, ","))
end
check("HudCorner", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen, "HudCorner", 95626, 2084974259, { { "Settings -> actions.Settings() (today's open wipe); News rea", 337, 3935898536 }, { "\tNews = \"Update List\", -- (2026-11-11, Update List D1) the k", 104, 1978833290 }, { "HudCorner.SoonShow = 1.35 -- s the pill reads \"Soon!\"\n-- (20", 1148, 2332422826 }, { "\t\t\tresult = \"settings\"\n\t\telseif key == \"News\" and HudCorner.", 243, 559088293 } })
check("LobbyFlow", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController, "LobbyFlow", 18795, 3072827172, { { "| \"Pass\" | \"Party\" | \"UpdateList\"\n", 34, 1530161786 }, { "\tParty = \"PartyScreen\",\n\t-- (2026-11-11, Update List build D", 244, 2067856505 }, { "or screen == \"Pass\" or screen == \"Party\" or screen == \"Updat", 145, 2593714291 } })
check("LobbyController", game.StarterPlayer.StarterPlayerScripts.Client.Controllers, "LobbyController", nil, nil, { { "\t\t-- (2026-11-11, Update List D14 / M14) OpenScreen(screen, ", 198, 3381999413 }, { "\t\tJoinPending = joinPending,\n\t\tUpdateListPop = table.clone(L", 139, 2452686375 }, { "\t\t-- (2026-11-11, Update List D14) its join pop decides firs", 410, 3836897298 }, { "\t\t\tOpen = function(screen: string): any\n\t\t\t\t-- (2026-11-11, ", 452, 2591938613 }, { "\t\t\tHas = function(screen: string): boolean\n\t\t\t\t-- (2026-11-1", 289, 385617208 }, { "function LobbyController:OpenScreen(screen: string, opts: { ", 6895, 1442504526 } })
check("MonetizationPackScreen", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens, "MonetizationPackScreen", 31486, 3225446610, { { "price). Studio still pops it (its test purchases work).\n\t(20", 362, 2175212528 }, { "\tBuyable: boolean?, -- the bundle can be bought here (Moneti", 1038, 1741759674 }, { "\tAway = \"Wait\",\n\tUnknown = \"Wait\",\n\t-- (2026-11-11, Update L", 226, 3364538940 }, { "| \"NoBundle\" (owned / nothing on sale) | \"Unbuyable\" |\n\t\"Upd", 154, 487702866 }, { "\t\treturn \"Away\"\n\tend\n\t-- (2026-11-11, Update List D14) the U", 261, 257450725 }, { "function MonetizationPackScreen.popDecision(ctx: PopContext)", 1609, 1632627331 } })
check("LobbyHudCorner.spec", game.ServerStorage.Tests.Lobby, "LobbyHudCorner.spec", 56504, 3461501293, { { "local function make(\n\tdevice: string?,\n\tw: number?,\n\th: numb", 218, 3743946405 }, { "\t\tOpen = function() end,\n\t\tDeploy = function() end,\n\t}\n\tfor ", 156, 818149941 }, { "-- (2026-11-11, Update List D1) a lobby without the \"UpdateL", 228, 622376282 }, { "t.it(\"touch has no hover: a tap on a button shows its pill 1", 114, 4082146718 }, { "\t\t\ti = corner:Inspect()\n\t\t\tt.expect(i.TopBar.Tip.Key).toBeNi", 4012, 2961835454 } })
check("LobbyFlow.spec", game.ServerStorage.Tests.Lobby, "LobbyFlow.spec", 25298, 3536972346, { { "\t\t\t\tt.expect(InputRouting.allowed(\"Back\", { Screen = screen,", 2167, 3508696827 } })
check("BundleCard.spec", game.ServerStorage.Tests.Lobby, "BundleCard.spec", 20743, 2165426281, { { "\t\t\tt.expect(MonetizationPackScreen.popReason(none)).toBe(\"No", 4560, 1161023530 } })
return table.concat(out, " | ")
