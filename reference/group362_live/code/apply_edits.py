"""Re-appliable edits for "Group 362 is the live LoadoutEditScreen" (WIP place, 2026-10-05).

    python3 apply_edits.py controller <in.lua> <out.lua>   LobbyController: coins for the editor's counters
    python3 apply_edits.py spec <in.lua> <out.lua>          Lobby/LobbyScreens.spec: the editor test for Group 362

The binder (LobbyController/Screens/LoadoutEditScreen) is replaced whole: LoadoutEditScreen.lua.
Each edit refuses when its anchor text is missing (the source changed there).
"""
import re
import sys

CONTROLLER_EDITS = [
    # header: the editor is Group 362 now
    (
        "\t  Loadout  LoadoutScreen (4 loadouts: click = equip, RequestSelectLoadout) -> LoadoutEditScreen (slots,",
        "\t  Loadout  LoadoutScreen (4 loadouts: click = equip, RequestSelectLoadout) -> LoadoutEditScreen (Figma Group\n"
        "\t           362 since 2026-10-05: Primary / Secondary / Utility cards (the design's MELEE card is Utility), the\n"
        "\t           Special on the first ability button, coin counters; the other buttons are \"soon\"; slots,",
    ),
    # refreshScreens: the editor's coin counters follow the profile
    (
        "\tif editBinder ~= nil and p ~= nil then\n"
        "\t\teditBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)\n"
        "\tend",
        "\tif editBinder ~= nil and p ~= nil then\n"
        "\t\teditBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)\n"
        "\tend\n"
        "\tif editBinder ~= nil then\n"
        "\t\teditBinder:SetCurrency(data.Coins, nil) -- (Group 362) counts up while the editor shows\n"
        "\tend",
    ),
    # showScreen: fill the counters before the editor shows
    (
        "\telseif screen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then\n"
        "\t\teditBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)\n",
        "\telseif screen == Keys.UiScreens.LoadoutEditScreen and editBinder ~= nil then\n"
        "\t\teditBinder:Refresh(p.EditIndex, data.Loadouts[p.EditIndex] or LoadoutRules.Default, catalog)\n"
        "\t\teditBinder:SetCurrency(data.Coins, nil)\n",
    ),
]

# bindScreens: the first value, right after the editor binder is made (the call ends with "\t\t})\n\tend")
BIND_PATTERN = re.compile(r"(\t\teditBinder = LoadoutEditScreen\.new\(editGui, \{\n(?:.*\n)*?\t\t\}\))\n(\tend)")
BIND_REPLACEMENT = "\\1;\n\t\t(editBinder :: LoadoutEditScreen.Binder):SetCurrency(data.Coins, nil)\n\\2"

SPEC_TEST = '''\tt.describe("LoadoutEditScreen", function()
		t.it("(Group 362) fills the cards, previews the focused weapon, and routes picks / special / soon / back", function()
			local gui = clone("LoadoutEditScreen") :: ScreenGui
			local picks: { string } = {}
			local soonFor: { string } = {}
			local specials, backs = 0, 0
			local binder = LoadoutEditScreen.new(gui, {
				Pick = function(slot: string)
					table.insert(picks, slot)
				end,
				CycleSpecial = function()
					specials += 1
				end,
				CycleSkin = function(_slot: string) end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(soonFor, what)
				end,
				Back = function()
					backs += 1
				end,
			})
			local data = mockData()
			binder:Refresh(1, data.Loadouts[1], CATALOG)
			local info = binder:Inspect()
			t.expect(info.Title).toBe("LOADOUT 1")
			t.expect(info.Names.Primary).toBe("INK AK  (GOLD)")
			t.expect(info.Names.Secondary).toBe("INK PISTOL")
			t.expect(info.Names.Utility).toBe("INK GRENADE") -- the design's MELEE card holds the Utility item
			t.expect(info.Special).toBe("TIDAL SLAM")
			t.expect(info.SoonButtons).toBe(8)
			t.expect(info.DesignedRenderHidden).toBe(true)
			t.expect(info.Preview.ItemId).toBe("InkAK")
			t.expect(info.Preview.SkinId).toBe("Gold")
			t.expect(info.Preview.HasModel).toBe(WeaponModels.source("InkAK") ~= nil)
			-- the cards show the game's renders: the designer's placeholder pictures go, the knife is set straight
			local utilityIcon = Common.find(gui, "Screen.Slots.UtilityBtn.Icon") :: ImageLabel
			t.expect(utilityIcon.Image).toBe("")
			t.expect(utilityIcon.Rotation).toBe(0)
			binder:SetFocus("Utility")
			t.expect(binder:Inspect().Preview.ItemId).toBe("InkGrenade")
			UiFx.Activate(Common.find(gui, "Screen.Slots.SecondaryBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Abilities.Ability1Btn") :: Instance)
			for _, path in { "Abilities.Ability2Btn", "Abilities.Ability3Btn", "Passives.Passive1Btn", "Passives.Passive2Btn", "Kill.KillEffectBtn", "Kill.KillIconBtn", "Currency.Gems.AddBtn", "Currency.Coins.AddBtn" } do
				UiFx.Activate(Common.find(gui, "Screen." .. path) :: Instance)
			end
			UiFx.Activate(Common.find(gui, "Screen.Footer.BackBtn") :: Instance)
			t.expect(picks).toEqual({ "Secondary" })
			t.expect(binder:GetFocus()).toBe("Secondary") -- the pick focused it
			t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Slots.SecondaryBtn"))
			t.expect(specials).toBe(1)
			t.expect(soonFor).toEqual({ "Abilities", "Abilities", "Passive abilities", "Passive abilities", "Kill effects", "Kill icons", "Gems", "Buying coins" })
			t.expect(backs).toBe(1)
			-- the coin counters: the profile's coins; gems 0 (the game has none yet)
			binder:SetCurrency(1250, nil)
			t.expect(binder:Inspect().Currency).toEqual({ Coins = "1,250", Gems = "0" })
			-- the preview fills the Preview area and spins on its own once idle
			local preview = binder.Preview :: any
			t.expect(preview.Frame.Parent).toBe(Common.find(gui, "Screen.Preview"))
			local before = preview:GetState().Look
			for _ = 1, 240 do
				binder:Step(1 / 60)
			end
			local after = preview:GetState().Look
			t.expect(math.abs(after[1] - before[1]) + math.abs(after[3] - before[3]) > 1e-3).toBe(true)
			checkLayout(t, gui, Common.find(gui, "Screen.Preview") :: GuiObject, { "Slots", "Abilities", "Passives", "Kill", "Header", "Currency", "Footer" })
			binder:Destroy()
			gui:Destroy()
		end)
	end)

'''


def controller(source: str) -> str:
    for old, new in CONTROLLER_EDITS:
        if source.count(old) != 1:
            raise SystemExit("controller anchor not found once: " + old.splitlines()[0][:90])
        source = source.replace(old, new)
    if len(BIND_PATTERN.findall(source)) != 1:
        raise SystemExit("controller anchor not found once: editBinder = LoadoutEditScreen.new(...)")
    return BIND_PATTERN.sub(BIND_REPLACEMENT, source)


def spec(source: str) -> str:
    start = source.find('\tt.describe("LoadoutEditScreen", function()')
    end = source.find('\tt.describe("WeaponShopScreen", function()')
    if start < 0 or end < 0 or end < start:
        raise SystemExit("spec: the LoadoutEditScreen / WeaponShopScreen describe blocks were not found")
    return source[:start] + SPEC_TEST + source[end:]


if __name__ == "__main__":
    kind, src, dst = sys.argv[1], sys.argv[2], sys.argv[3]
    text = open(src).read()
    out = {"controller": controller, "spec": spec}[kind](text)
    open(dst, "w").write(out)
    data = out.encode()
    h = 0
    for c in data:
        h = (h * 31 + c) % 2**32
    print(kind, "->", dst, len(data), "B checksum", h)
