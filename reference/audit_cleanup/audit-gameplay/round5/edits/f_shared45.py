# shared#45 (Low): the loading screen's small leftovers.
# - LoadingBoot: Roblox's own join screen is removed only when ours is really up (its ScreenGui has a parent); a
#   PlayerGui that never came (10 s wait) leaves Roblox's screen in place instead of nothing. Same in every real join.
# - V1 (the Style = "V1" rollback look, not live): on a match server it follows the match's stages (Join, Boot, Save,
#   Roster, Pictures: no Lobby stage to wait out), says which variant it is (so LoadingController reports the Roster
#   stage) and takes the teleport screen's copy down like V2 does (it stayed up over V1). No new look.
# - V2: switch `StatusFromStage` on LoadingScreen.V2 (unset = off = today's): the status line follows the real stage
#   (the core's Progress.status, as V1 does: "Your save is taking a while..." after a slow save) instead of the bar's
#   fill. Players could notice the text, so it is a switch (decision row R5-n, recommend ON).
# - Stays (note): V2's two TextService:GetTextSize(..., Enum.Font.FredokaOne, ...) measures: the replacement
#   GetTextBoundsAsync yields, and both run inside the layout pass; same font, same sizes.
EDITS = [
    ('ReplicatedFirst.LoadingBoot', [
        ('''<T>if LoadingScreen.ShouldShow() then
<T><T>started = LoadingScreen.Start({
<T><T><T>Template = template :: any,
<T><T><T>-- (2026-10-20, matchmaking) the trip's look; the screen takes the copy over (and destroys it)
<T><T><T>Variant = variant,
<T><T><T>Hint = if variant ~= nil then data else nil,
<T><T><T>Arriving = if variant ~= nil then arriving else nil,
<T><T>}) ~= nil
<T>end
''', '''<T>if LoadingScreen.ShouldShow() then
<T><T>local screen = LoadingScreen.Start({
<T><T><T>Template = template :: any,
<T><T><T>-- (2026-10-20, matchmaking) the trip's look; the screen takes the copy over (and destroys it)
<T><T><T>Variant = variant,
<T><T><T>Hint = if variant ~= nil then data else nil,
<T><T><T>Arriving = if variant ~= nil then arriving else nil,
<T><T>})
<T><T>-- (audit 2026-11-13, Round 5, shared#45) up = its ScreenGui has a parent: a PlayerGui that never came keeps
<T><T>-- Roblox's own screen instead of removing it with nothing in its place
<T><T>started = screen ~= nil and typeof(screen.Gui) == "Instance" and screen.Gui.Parent ~= nil
<T>end
'''),
    ]),
    ('ReplicatedFirst.LoadingScreen', [
        ('''<T>Variant: string?, -- nil (the join) | "Teleport" | "Match" | "Return"
''', '''<T>Variant: string?, -- nil (the join) | "Teleport" | "Match" | "Return" (V1: the Match stages, audit shared#45)
'''),
        ('''<T>local progress = Progress.new()
''', '''<T>-- (audit 2026-11-13, Round 5, shared#45) on a match server V1 follows the match's stages (no Lobby stage there) and
<T>-- says which variant it is, so LoadingController reports the Roster stage (V1 draws no seats: same look as before)
<T>local progress = Progress.new(if o.Variant == "Match" then MatchStages else nil)
<T>local screenAny: any = self
<T>screenAny.Variant = o.Variant
'''),
        ('''<T>gui.Parent = o.Parent or (function(): Instance?
<T><T>local player = Players.LocalPlayer
<T><T>return if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
<T>end)()
''', '''<T>gui.Parent = o.Parent or (function(): Instance?
<T><T>local player = Players.LocalPlayer
<T><T>return if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
<T>end)()
<T>-- (audit 2026-11-13, Round 5, shared#45) V1 takes the teleport screen's copy down too once it is up (V2 does; the
<T>-- copy stayed over V1 on a trip)
<T>if o.Arriving ~= nil and gui.Parent ~= nil then
<T><T>pcall(function()
<T><T><T>(o.Arriving :: Instance):Destroy()
<T><T>end)
<T>end
'''),
    ]),
    ('ReplicatedFirst.LoadingScreen.V2', [
        ('''<T><T>elseif not ready then
<T><T><T>for _, s in STATUS do
<T><T><T><T>if fillValue < s[1] then
<T><T><T><T><T>text = s[2]
<T><T><T><T><T>break
<T><T><T><T>end
<T><T><T>end
<T><T>end
''', '''<T><T>elseif not ready and script:GetAttribute("StatusFromStage") == true then
<T><T><T>-- (audit 2026-11-13, Round 5, shared#45) switch StatusFromStage on this module (unset = off = the fill's text): the
<T><T><T>-- line follows the real stage, as V1's does (a slow save shows "Your save is taking a while...")
<T><T><T>text = Progress.status(progress, now)
<T><T>elseif not ready then
<T><T><T>for _, s in STATUS do
<T><T><T><T>if fillValue < s[1] then
<T><T><T><T><T>text = s[2]
<T><T><T><T><T>break
<T><T><T><T>end
<T><T><T>end
<T><T>end
'''),
    ]),
]
