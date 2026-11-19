"""2026-11-09 GameplayShowcase: retargets the specs that read the live template (now FinalV4)."""
import sys, pathlib; sys.path.insert(0, __file__.rsplit("/", 1)[0])
from hunks_lib import apply
import shutil
HERE = pathlib.Path(__file__).resolve().parent.parent
R = HERE.parent.parent
shutil.copy(R / "weapons_frame_settings/build/code/specs/WeaponsFrameSettings.spec.lua", HERE / "pull/WeaponsFrameSettings.spec.lua")
shutil.copy(R / "weapons_frame_settings/build/code/specs/FinalHud.spec.lua", HERE / "pull/FinalHud.spec.lua")
shutil.copy(R / "weapons_frame_settings/build/pull/GameplayHUDNew.spec.lua", HERE / "pull/GameplayHUDNew.spec.lua")
apply("WeaponsFrameSettings.spec.lua", [("""local function framesTemplate(): ScreenGui?
	local ui = folder()
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
""", """local function framesTemplate(): ScreenGui?
	local ui = folder()
	local parkedFinalV3 = find(ui, "Drafts.GameplayHUDScreen_FinalV3") -- (2026-11-09) the GameplayShowcase swap parked it: it is the rollback
	if parkedFinalV3 ~= nil and parkedFinalV3:IsA("ScreenGui") then
		return parkedFinalV3
	end
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
""")])
apply("FinalHud.spec.lua", [("""				for _, pair in { { "Position", feed.Position, left.Position }, { "TouchPosition", touch, left.TouchPosition } } do
""", """				-- (2026-11-09) GameplayShowcase: the kill counter moved 45 px down, the touch feed with it (TouchPositionV3 = its old spot)
				for _, pair in { { "Position", feed.Position, left.Position }, { "TouchPosition", feed:GetAttribute("TouchPositionV3") or touch, left.TouchPosition } } do
"""), ("""			t.expect(if version == "FinalV1" or version == "FinalV2" or version == "FinalV3" then "FinalV1 / FinalV2 / FinalV3" else tostring(version)).toBe("FinalV1 / FinalV2 / FinalV3")
""", """			t.expect(if version == "FinalV1" or version == "FinalV2" or version == "FinalV3" or version == "FinalV4" then "FinalV1 / FinalV2 / FinalV3" else tostring(version)).toBe("FinalV1 / FinalV2 / FinalV3") -- (2026-11-09) FinalV4 = GameplayShowcase
""")])
apply("GameplayHUDNew.spec.lua", [("""				for _, name in { "Player", "GunSlots", "Abilities", "Version", "KillFeed" } do
					table.insert(out, name .. " " .. tostring(root[name].Visible))
				end
""", """				-- (2026-11-09) GameplayShowcase: the Server Status row is the version line of a template that has it
				local line = if root:FindFirstChild("ServerStatus") ~= nil then "ServerStatus" else "Version"
				for _, name in { "Player", "GunSlots", "Abilities", line, "KillFeed" } do
					table.insert(out, (if name == line then "Version" else name) .. " " .. tostring(root[name].Visible))
				end
"""), ("""			gui:SetAttribute("Design", nil)
			local root = gui:FindFirstChild("Screen") :: Instance
			-- the HUDNew parts (a Frame per missing name; the template's own KeyBar.BoardBtn and CoinFeed are reused)
""", """			gui:SetAttribute("Design", nil)
			local root = gui:FindFirstChild("Screen") :: Instance
			-- (2026-11-09) an old template has no Server Status row: its version line works
			if root:FindFirstChild("ServerStatus") ~= nil then
				(root :: any).ServerStatus:Destroy()
			end
			-- the HUDNew parts (a Frame per missing name; the template's own KeyBar.BoardBtn and CoinFeed are reused)
""")])
apply("FinalAnnounce.spec.lua", [("""local function hudTemplate(): (ScreenGui?, string)
""", """local function hudTemplate(): (ScreenGui?, string)
	-- (2026-11-09) these cases test the slash rows' hand-over: the parked FinalV3 since the GameplayShowcase swap (the band: Hud/GameplayShowcase)
	local showcaseParked = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local parkedV3 = if showcaseParked ~= nil then path(showcaseParked, "Drafts.GameplayHUDScreen_FinalV3") else nil
	if parkedV3 ~= nil and parkedV3:IsA("ScreenGui") then
		return parkedV3, "Drafts.GameplayHUDScreen_FinalV3"
	end
"""), ("""	local draft: Instance? = if draftsFolder ~= nil then draftsFolder:FindFirstChild("GameplayHUDScreen_Final") else nil
""", """	-- (2026-11-09) the slash rows' template is the parked FinalV3 since the GameplayShowcase swap (the live row: Hud/GameplayShowcase)
	local draft: Instance? = if draftsFolder ~= nil then (draftsFolder:FindFirstChild("GameplayHUDScreen_FinalV3") or draftsFolder:FindFirstChild("GameplayHUDScreen_Final")) else nil
""")])
