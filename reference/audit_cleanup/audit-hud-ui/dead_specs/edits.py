# The dead-spec edits (audit-hud-ui, 2026-11-13): exact, unique string swaps on the live sources (= the 14:39Z
# autosave's, checksums verified live 06:1xZ). Writes after/<file>, predicted checksums, and the Studio payload.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x
EDITS = {
"ServerStorage.Tests.Hud.FinalRoster.spec": (3071720391, [
("""-- the Final template: the live GameplayHUDScreen once it says Design = "Final", else the draft
local function finalTemplate(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end""",
"""-- the Final template: the live GameplayHUDScreen once it says Design = "Final" (FinalV4 today; FinalV3 / FinalV2 after
-- their rollbacks). (2026-11-13, audit dead specs) no fallback to Drafts.GameplayHUDScreen_Final any more: that import
-- went live on 10-21 and no rollback that can still run parks a screen under that name.
local function finalTemplate(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	return nil
end"""),
("""t.fail("no Final template (live GameplayHUDScreen with Design = Final, or Drafts.GameplayHUDScreen_Final)")""",
"""t.fail("no Final template (live GameplayHUDScreen with Design = Final)")"""),
]),
"ServerStorage.Tests.Hud.FinalAnnounce.spec": (346327284, [
("""-- The live HUD (Layout GameplayHUDNew) or the lead's Final draft, for HudCallouts' cases.
local function hudTemplate(): (ScreenGui?, string)""",
"""-- The parked FinalV3, else the live HUD (Layout GameplayHUDNew), for HudCallouts' cases. (2026-11-13, audit dead
-- specs) no Drafts.GameplayHUDScreen_Final any more: that import went live on 10-21 and nothing parks a screen under it.
local function hudTemplate(): (ScreenGui?, string)"""),
("""	local drafts = folder:FindFirstChild("Drafts")
	local final = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil
	if final ~= nil and final:IsA("ScreenGui") then
		return final, "Drafts.GameplayHUDScreen_Final"
	end
	local live = folder:FindFirstChild("GameplayHUDScreen")""",
"""	local live = folder:FindFirstChild("GameplayHUDScreen")"""),
("""	-- the Final template once Announce is baked into it: the lead's draft before the swap, the live one after""",
"""	-- the Final template once Announce is baked into it: the parked FinalV3 (below), else the live one"""),
("""	local draft: Instance? = if draftsFolder ~= nil then (draftsFolder:FindFirstChild("GameplayHUDScreen_FinalV3") or draftsFolder:FindFirstChild("GameplayHUDScreen_Final")) else nil""",
"""	local draft: Instance? = if draftsFolder ~= nil then draftsFolder:FindFirstChild("GameplayHUDScreen_FinalV3") else nil"""),
("""[skipped: no Final template (Drafts.GameplayHUDScreen_Final or a live Design = Final) with a baked Screen.Announce]""",
"""[skipped: no Final template (Drafts.GameplayHUDScreen_FinalV3 or a live Design = Final) with a baked Screen.Announce]"""),
]),
}
plan = []
for path, (base_sum, swaps) in EDITS.items():
    src = open(os.path.join(HERE, "before", path + ".lua"), "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:60])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Bytes": len(out), "Swaps": [[o, n] for o, n in swaps]})
    print(path, base_sum, "->", h(out), len(src), "->", len(out), "B")
json.dump(plan, open(os.path.join(HERE, "plan.json"), "w"), indent=1)
