# (stage 4, 2026-10-28) GameplayHUDNew: the non-Final designs' own drawing out. The 10-16 HUDNew top (clock, roster
# cards, Points splats, Leading!), its key rows, the coin lines, the gun plates, the picture HP bar's Crop path and
# flagLine / FlagRest. Final (+ Trythis MapAndKeys, Cards) is unchanged write for write. An old template binds the
# shared parts and keeps the parts nothing draws any more hidden. Notes: strip/stage4/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """A doc block: "»" = a tab (T() can't keep a tab followed by 4+ spaces)."""
    return text.replace("»", "\t")


HEADER = D("""--[[
»GameplayHUDNew (2026-10-16; plan reference/gameplay_hud_new/PLAN.md, build record reference/gameplay_hud_new/build/lead/
»CHANGES.md) — the binder of the match HUD on a GameplayHUDScreen template with Layout = "GameplayHUDNew" (MatchHud binds
»it into the screens.GameplayNew slot). GameplayScreen keeps everything else on the same ScreenGui (kill feed, crosshair +
»ink gauge, minimap card, banners, toast, overlays, the KeyBar's device / open-map visibility); HudCallouts draws
»Countdown / Callout / SpecialPrompt, DamageArcs the IncomingShot arc.
»(2026-10-21, FinalGameplayHUD: reference/final_gameplay_hud/build/CHANGES.md) The live template has Design = "Final": the
»child module Final binds and steps its parts (the clock + mode, the Points splats, the top 10, the tag counter, the
»announcement plate, the XP Feed, the currency pill and the flying coins) and gets every MatchHud event and the viewer's
»coins; the child module Trythis binds only the round map and the key hints there (its MapAndKeys mode).

»Parts drawn here (under the clone's Screen):
»  Player               Track / Trail / Fill, Cur / Slash / Max: (2026-10-18, Figma 1042:600) native pills, Fill / Trail
»                       sized by width from the track's left edge (the round end stays), the fill's UIGradient painted by
»                       fillColors; the number pulses at 30 % and below, the bar shakes on a hit (M16)
»  GunSlots.WeaponName  the held gun's name states (<Tier>.Bar / Text; D1 / D2 / D3, ItemRarity), shown for the card row
»                       (Cards' ShowName = showName: the state's look untouched, its glow fitted to the words)
»  Abilities.AbilityX / G / Z   (§4) X = the Special, G = the Ink Grenade (or the RPG: no cooldown), Z = Ability 2
»                       (SOON): Base, Clip.Liquid (Cooldown + Wave bumps) + Clip.Bubble1-3, Icon (oversized), Names.<Tier>,
»                       Count, Key; the cooldown counts down from the ServerTime attributes SpecialLockedUntil /
»                       GrenadeLockedUntil (10 s); a press while cooling (or SOON) shakes and flashes red; a lock ending
»                       is Final's ready banner (N8)
»  Version              (D13) "v<PlaceVersion> (BETA) • <country> • <ping>ms"
»  ModeLabel            the old "TEAM DEATHMATCH" label, kept hidden (the toast copies its look; MobileController measures it)
»Under the open big map the HP bar, the gun row, the abilities, the version line and the kill feed step aside.
»Every button calls options.Actions (MatchHud wires them to the same functions as the keys).
»(2026-10-19, Trythis: reference/gameplay_hud_trythis/build/lead/CHANGES.md) A template with Design = "Trythis" has the
»Figma Trythis top bar, Leading / LeadingR badges, round Minimap and key hints: the child module Trythis binds and steps
»all of them (info.LobbyTone drives the L hint).
»(2026-10-19, WeaponSlots: reference/gameplay_hud_trythis/build/weapons/CHANGES.md) A GunSlots with SlotStyle = "Cards" is
»the Figma WeaponSlots card row (1098:2766): the child module Cards binds and steps its Slot1-3 cards and keeps the name
»states 8 px left of them; slot keys / taps reach it through :SlotPressed (W6 refusals).
»(2026-10-28, old HUD cleanup stage 4: reference/final_gameplay_hud/build/cleanup/strip/stage4/NOTES.md) The old designs'
»own drawing is gone: the 10-16 HUDNew top (Top.Score's clock, the Top.Ally / Top.Enemy roster cards, the AllyPoints /
»EnemyPoints splats, Leading!) and its key rows (KeyBar Board / Melee / Emote / Menu), the coin lines (CoinFeed.Line1 /
»Line2), the gun plates (a GunSlots without SlotStyle = "Cards"), the pre-10-18 picture HP bar's Crop gradients and the
»CTF call-out words (flagLine: on Final the announcement plate shows the flags). Only the deleted templates had them
»(build/cleanup/backup/templates). An old template still binds without an error and shows nothing half-drawn: the HP bar,
»the abilities and the version line work as on Final, and what nothing draws any more is hidden at bind (without a
»Design: the HUDNew top's parts and key rows; without the Final binder: the coin feed; without the card binder: the gun
»row). A Design = "Trythis" template keeps Trythis' own parts; coins only reach the Final binder; a picture fill is sized
»like the pills.

»  GameplayHUDNew.new(options) -> GameplayHUDNew?   (nil when the screen has no Abilities.AbilityX, or no AllyPoints
»                       without Design "Trythis" / "Final": not this template)
»  :Step(frame, info)   frame = GameplayScreen.FrameInfo; info { Visible, MapOpen, BoardOpen, LobbyText?, LobbyTone? }
»  :OnEvent(name, payload, now?, extra?) / :OnReward(lines, now)   (2026-10-21) for Final: every MatchHud event, and the
»                       coins the viewer earned ({ { Kind, Label, Amount } }: KillRewards' Lines); nothing without it
»  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
»  :SlotPressed(index, now) / :SlotRefused(index, now)   (2026-10-19) the card row's W6 (no-ops without one)
»  :Reset() / :Inspect() -> { Design = "GameplayHUDNew" / "Trythis" / "Final", ... } / :Destroy()
»Pure helpers (specs): GameplayHUDNew.tierOf, itemName, healthColor, fillColors, liquidLevel, glowBox, grenadeOf
]]
""")

# the new() bind-time hiding of the parts nothing draws any more (after Final and the card row bind)
RETIRE = T("""    -- (2026-10-28, old HUD cleanup stage 4) the old designs' parts nothing draws any more stay hidden, so an old template
    -- shows nothing half-drawn (once: GameplayScreen only shows Top and the KeyBar themselves, nothing in them)
    local retired: { string } = { "AllyPoints", "EnemyPoints" } -- the 10-16 HUDNew Points splats
    if not trythis then
        -- the HUDNew top (its clock, roster and Leading!) and key rows; on Trythis / Final, Trythis binds Top and KeyBar
        for _, path in { "Top.Score", "Top.Ally", "Top.Enemy", "Leading" } do
            table.insert(retired, path)
        end
        for _, row in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
            table.insert(retired, "KeyBar." .. row)
        end
    end
    if self._final == nil then
        table.insert(retired, "CoinFeed") -- the coin lines' box (on Final, Final.Coins keeps it hidden)
    end
    if self._gunCards == nil then
        table.insert(retired, "GunSlots") -- the gun plates: only a card row is drawn
        self._slotsFrame = nil -- (the map rule below never shows it again)
    end
    for _, path in retired do
        local part = Ui.gui(root, path)
        if part ~= nil then
            part.Visible = false
        end
    end
""")

STEP_SLOTS = T("""local function stepSlots(self: GameplayHUDNew, frame: FrameInfo, now: number, entry: any)
    local cards = self._gunCards
    if cards == nil then
        return -- (2026-10-28, old HUD cleanup stage 4) no card row: the gun row stays hidden (the plates went)
    end
    -- (2026-10-19, WeaponSlots) the card row lands, sizes, paints and names itself (Cards W1-W9): no panel pose / slide
    setScale(self._slotsPose, 1)
    cards:Step(frame, now, entry)
    self._inspect.Slots = cards:Inspect()
end
""")

STEP_BODY = T("""    -- under the open map the player's own parts step aside (the map's Super Jump bar sits there); Top and the KeyBar
    -- are GameplayScreen's (SetMapOpen / _showParts). (2026-10-16, Teleporting build) the kill feed too: it sat under the
    -- InkShot map's X close button (GameplayScreen only fills its rows; nothing else sets the frame's Visible).
    -- (2026-10-28, old HUD cleanup stage 4) not the coin feed any more: shown here every frame, it was hidden again by
    -- Final.Coins in the same Step (it shows no line on any template now); Final.Coins keeps it hidden on its own
    local mapOpen = info.MapOpen == true
    for _, part in { self._player, self._slotsFrame, self._abilitiesFrame, self._version, self._killFeed } :: { any } do
        if part ~= nil and (part :: GuiObject).Visible == mapOpen then
            (part :: GuiObject).Visible = not mapOpen
        end
    end
    -- the old "TEAM DEATHMATCH" label stays in the template (the toast copies its look) but never shows
    if self._modeLabel ~= nil and (self._modeLabel :: GuiObject).Visible then
        (self._modeLabel :: GuiObject).Visible = false
    end
    local entry = self._store:Local()
    local try = self._try -- (2026-10-19) the Trythis top bar, badges, round map and key hints (Final: the map and keys)
    local fin = self._final -- (2026-10-21, FinalGameplayHUD) the Final parts
    -- (2026-10-28, old HUD cleanup stage 4) one list for every design (the HUDNew stages went: clock, cards, points, coins,
    -- keys); a missing binder's stage does nothing
    local stages: { any } = {
        { "trythis", function()
            if try ~= nil then
                try:Step(frame, info, entry)
            end
        end },
        { "final", function()
            if fin ~= nil then
                fin:Step(frame, info, entry)
            end
        end },
        { "player", function() stepPlayer(self, frame, now, entry) end },
        { "slots", function() stepSlots(self, frame, now, entry) end },
        { "abilities", function() stepAbilities(self, frame, now, entry) end },
        { "version", function() stepVersion(self, now) end },
    }
""")

ON_REWARD = T("""-- the coins the viewer earned (KillRewards' Lines): (2026-10-21, FinalGameplayHUD) the Final parts show them (Final.XPFeed's
-- lines, Final.Coins' pill and flying coins). (2026-10-28, old HUD cleanup stage 4) no coin lines of their own here any
-- more: without the Final binder nothing shows them
function GameplayHUDNew.OnReward(self: GameplayHUDNew, lines: { any }, now: number?)
    if self._final ~= nil then
        self._final:OnReward(lines, now or self._now)
    end
end

""")

EDITS = [
    # the header: what the module does now + the dated paragraph
    ("replace", L(2, 56), HEADER),
    # YELLOW / CLOCK_RED (the HUDNew clock, its yellow ranks) and CARD_GREY (the roster) go; OUTLINE was never read
    ("replace", L(93, 99), L(93, 94) + L(97, 97) + T("""-- (2026-10-28, old HUD cleanup stage 4) YELLOW, CLOCK_RED and CARD_GREY went with the HUDNew clock and roster;
-- OUTLINE was never read
""")),
    # the roster's, the plates' and the coin lines' numbers
    ("replace", L(104, 115), T("""-- (2026-10-28, old HUD cleanup stage 4) the HUDNew roster's CardGreyIn / CardGreyOut / EnemyHpWindow / CardsPerTeam, the
-- plates' SlotIdle / SlotHeld / SlotGap / SlotSpring / NameFade and the coin lines' CoinLife / CoinStep / CoinMax went
""")),
    # CoinWords / COIN_ICON (the coin lines) and FlagRest (flagLine); the old key rows' fallback keys
    ("replace", L(152, 167), T("""-- (D14) key-cap text when KeyHints has none yet: the Trythis hints' Settings / SubWeapon, the ability keys.
-- (2026-10-28, old HUD cleanup stage 4) the HUDNew key rows' Emote / Drop / Melee / Menu went with them (and so did the
-- coin lines' CoinWords and the call-outs' FlagRest)
local KEY_FALLBACK: { [string]: { KeyboardMouse: string, Gamepad: string } } = {
""")),
    # slotLayout (plates), rosterSlots / leadSpot (roster, Leading!), cropSequence (the picture bar)
    ("replace", L(269, 347), T("""-- (2026-10-28, old HUD cleanup stage 4) slotLayout (the plates), rosterSlots and leadSpot (the HUDNew roster and
-- Leading!), cropSequence (the picture HP bar), coinText and flagLine went with what they drew

""")),
    # coinText + flagLine
    ("replace", L(369, 393), ""),
    # inkGradient (Leading!) and outBack (the Points splats' drops)
    ("replace", L(409, 420), ""),
    # inherit (the spray drops' and the coin lines' copies)
    ("replace", L(443, 464), ""),
    # getText (the key rows)
    ("replace", L(496, 499), ""),
    # inkParts (the roster cards' and the Points splats' ink)
    ("replace", L(552, 564), ""),
    # the Card, Points, Slot, Key and CoinLine records
    ("replace", L(582, 641), ""),
    ("replace", L(672, 685), ""),
    # Fields: the top, the roster, the Points, Leading!, the coin lines, the crops, the plates, the name fade, the key rows
    ("replace", L(698, 763), L(720, 720) + L(722, 722) + L(727, 731) + L(734, 746) + L(748, 748) + L(752, 752) + L(757, 760)),
    # CARD_KEYS, bindCard, bindPoints
    ("replace", L(835, 907), ""),
    # new(): the same fields in the table
    ("replace", L(994, 1059), L(1016, 1016) + L(1018, 1018) + L(1023, 1027) + L(1030, 1042) + L(1044, 1044) + L(1048, 1048) + L(1053, 1056)),
    # new(): the poses / homes the top, the key bar, Leading! and the plates had; the Crop gradients; one bar path
    ("replace", L(1069, 1116), L(1072, 1074) + L(1077, 1080) + L(1084, 1086) + T("""    -- (2026-10-18) the Figma bar: native pills sized by width from the track's left edge. (2026-10-28, old HUD cleanup
    -- stage 4) the only bar now: the pre-10-18 picture bar's Crop gradients are gone (a picture fill is sized the same way)
    local fillBar = self._fill
    if fillBar ~= nil then
""") + L(1111, 1116)),
    # new(): the roster, the Points splats, the coin lines' prototypes, the plates (the card row stays)
    ("replace", L(1117, 1169), T("""    -- the gun row: a card row (GunSlots SlotStyle = "Cards") is the Cards binder's (bound below). (2026-10-28, old HUD cleanup
    -- stage 4) the plates are gone; so are the HUDNew roster, Points splats and coin lines' prototypes bound here
    local cardRow = self._slotsFrame ~= nil and (self._slotsFrame :: GuiObject):GetAttribute("SlotStyle") == "Cards"
    if cardRow and Cards == nil then
        warn("[GameplayHUDNew] a card row (GunSlots.SlotStyle = Cards) but no GameplayHUDNew.Cards module: the gun row stays hidden")
    end
""")),
    # new(): the HUDNew key rows (bindKey) out; Trythis binds on a Trythis / Final template, as before
    ("replace", L(1232, 1290), T("""    -- (2026-10-19) the Trythis top bar, badges, round map and key hints (on Final only the map and the key hints).
    -- (2026-10-28, old HUD cleanup stage 4) the HUDNew key rows (KeyBar Board / Melee / Emote / Menu, bindKey) are gone
    if trythis then
""") + L(1262, 1289) + T("""    end
""")),
    # new(): what nothing draws any more stays hidden
    ("replace", L(1317, 1326), L(1317, 1325) + RETIRE + L(1326, 1326)),
    # the HUDNew top's steps (clock, roster, Points, Leading!) and their helpers
    ("replace", L(1342, 1707), T("""------------------------------------------------------------------------------------------------
-- Steps: events and coins (for Final), HP bar, gun row, abilities, version
------------------------------------------------------------------------------------------------
""")),
    # OnReward to Final only; stepCoins out
    ("replace", L(1717, 1801), ON_REWARD),
    # stepPlayer: the Crop gradients and the picture fill's tint
    ("replace", L(1827, 1832), ""),
    ("replace", L(1850, 1851), ""),
    # stepSlots: the card row only
    ("replace", L(1996, 2115), STEP_SLOTS),
    # stepKeys (the HUDNew key rows)
    ("replace", L(2314, 2353), ""),
    # Step: the coin feed leaves the map rule, the Points' map hide goes, one stage list
    ("replace", L(2388, 2442), STEP_BODY),
    # Reset: the roster, the Points, the coin lines, the clock, the plates, the name fade and Leading! go
    ("replace", L(2452, 2493), L(2475, 2477) + L(2486, 2490)),
    # Inspect: no HUDNew clock / roster / key rows; the gun row is the cards' or none
    ("replace", L(2510, 2514), T("""    out.SlotCount = if self._gunCards ~= nil then 3 else 0
    out.SlotStyle = if self._gunCards ~= nil then "Cards" else nil -- (2026-10-28, old HUD cleanup stage 4) no "Plates"
""")),
    # Destroy: the plates' icons and the coin lines
    ("replace", L(2552, 2556), ""),
    ("replace", "\t\tend\n\tend\n\ttable.clear(self._coins)\nend\n", "\t\tend\n\tend\nend\n"),
]
