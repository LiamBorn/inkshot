"""(2026-11-18, build/newlobby) HudPolished edits for the new lobby: host HudQuests (Screen.Quests) like HudMissions,
LabelFont "Luckiest" (all five labels), the green PLAY's masked shine. Applies exact, unique replacements to
before/HudPolished.lua -> code/HudPolished.lua and writes tools/hud_edits.json (multi_edit: old_string / new_string)."""
import json, sys

EDITS = [
    # 1. the header
    ("""	  Screen.Missions   (2026-11-12, Missions Panel build; build/missions/CHANGES.md) hosted LobbyScreen.HudMissions the same
	                    way when the template has it (Layout also gets { CoinsTop, Play, CoinsAdd }; Step gets AlphaOk).
""",
     """	  Screen.Missions   (2026-11-12, Missions Panel build; build/missions/CHANGES.md) hosted LobbyScreen.HudMissions the same
	                    way when the template has it (Layout also gets { CoinsTop, Play, CoinsAdd }; Step gets AlphaOk).
	  Screen.Quests     (2026-11-18, New lobby build; build/newlobby/CHANGES.md) the new lobby's Quest Progress: hosted
	                    LobbyScreen.HudQuests the same way (it wins over Screen.Missions); gui LabelFont "Luckiest" sets
	                    Luckiest Guy on all five tab labels; the green PLAY's plate (a picture) carries a ShineMask.
"""),
    # 2. the host: Quests before Missions
    ("""	-- ------------------------------------------------------------------ (2026-11-12) the Missions Panel (HudMissions)
	local missions: any = nil
	do
		local module: any = opts.MissionsModule
		if module == nil and opts.Missions ~= false and screen:FindFirstChild("Missions") ~= nil then
			local found = script.Parent:FindFirstChild("HudMissions")
""",
     """	-- ------------------------------------------------------------------ (2026-11-12) the Missions Panel (HudMissions);
	-- (2026-11-18, build/newlobby) the new lobby's Quest Progress (HudQuests) when the template has Screen.Quests
	local missions: any = nil
	local panelName: string? = if screen:FindFirstChild("Quests") ~= nil then "Quests" elseif screen:FindFirstChild("Missions") ~= nil then "Missions" else nil
	local panelModule = if panelName == "Quests" then "HudQuests" else "HudMissions"
	do
		local module: any = opts.MissionsModule
		if module == nil and opts.Missions ~= false and panelName ~= nil then
			local found = script.Parent:FindFirstChild(panelModule)
"""),
    # 3. the warning names the module
    ("""				warn("[LobbyScreen.HudPolished] HudMissions:" .. method .. " failed: " .. tostring(result[2]))""",
     """				warn("[LobbyScreen.HudPolished] " .. panelModule .. ":" .. method .. " failed: " .. tostring(result[2]))"""),
    # 4. Inspect: which panel
    ("""			HasMissions = missions ~= nil, -- (2026-11-12) the Missions Panel
""",
     """			HasMissions = missions ~= nil, -- (2026-11-12) the Missions Panel
			Panel = if missions ~= nil then panelName else nil, -- (2026-11-18) "Quests" (HudQuests) | "Missions" (HudMissions)
"""),
    # 5. LabelFont "Luckiest"
    ("""			-- (D4) FredokaOne on all five; gui LabelFont "Figma" = the frame's Luckiest Guy on SHOP / GAMEMODES / PASS
			local inner = if label:IsA("TextLabel") then label else label:FindFirstChild("Text")
			if inner ~= nil and inner:IsA("TextLabel") then
				if switch("LabelFont") == "Figma" and (tab.Name == "Shop" or tab.Name == "Gamemodes" or tab.Name == "Pass") then
""",
     """			-- (D4) FredokaOne on all five; gui LabelFont "Figma" = the frame's Luckiest Guy on SHOP / GAMEMODES / PASS;
			-- (2026-11-18, build/newlobby) "Luckiest" = the new lobby's Luckiest Guy on all five
			local inner = if label:IsA("TextLabel") then label else label:FindFirstChild("Text")
			if inner ~= nil and inner:IsA("TextLabel") then
				local labelFont = switch("LabelFont")
				if labelFont == "Luckiest" or (labelFont == "Figma" and (tab.Name == "Shop" or tab.Name == "Gamemodes" or tab.Name == "Pass")) then
"""),
    # 6. the green PLAY's shine through its plate's mask
    ("""	if spawnShine == nil and S.PlayFill ~= nil and S.PlayFill:IsA("GuiObject") then
		-- (2026-11-06) the PLAY button: a soft band across its dark fill
		local band = bandOverlay(S.PlayFill, "SweepShine", nil, 0)
		band.BackgroundTransparency = 1 - Motion.Play.Shine
		spawnShine = band
		table.insert(runtime, band)
	end
""",
     """	if spawnShine == nil and S.PlayFill ~= nil and S.PlayFill:IsA("GuiObject") then
		-- (2026-11-06) the PLAY button: a soft band across its dark fill; (2026-11-18, build/newlobby) the green PLAY's
		-- plate is a picture: the band runs through its ShineMask (a white silhouette), so it stays inside the slant
		local mask = S.PlayFill:GetAttribute("ShineMask")
		local masked = type(mask) == "string" and mask ~= ""
		local band = bandOverlay(S.PlayFill, "SweepShine", if masked then mask else nil, 0)
		if masked and band:IsA("ImageLabel") then
			band.ImageTransparency = 1 - Motion.Play.Shine
		else
			band.BackgroundTransparency = 1 - Motion.Play.Shine
		end
		spawnShine = band
		table.insert(runtime, band)
	end
"""),
]

def checksum(b: bytes):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return len(b), h

src = open('before/HudPolished.lua', encoding='utf-8').read()
out = src
for i, (old, new) in enumerate(EDITS, 1):
    n = out.count(old)
    if n != 1:
        sys.exit(f'edit {i}: old string found {n} times')
    out = out.replace(old, new)
open('code/HudPolished.lua', 'w', encoding='utf-8').write(out)
json.dump([{'old_string': o, 'new_string': n} for o, n in EDITS], open('tools/hud_edits.json', 'w'), indent=1)
print('before', *checksum(src.encode()), '-> after', *checksum(out.encode()), '|', len(EDITS), 'edits')
