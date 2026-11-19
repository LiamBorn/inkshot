PATH = "ServerStorage.Tests.Hud.StripFeed.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(18, 18), L(18, 18) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked HUDNew / Trythis templates and the Final draft
-- are gone: the template cases read the live template; the two that only bound a parked template (today's pills on
-- the HUDNew template, the Trythis template's strip feed) went with them.
""")),
    ("replace", L(71, 87), ""),
    ("drop_case", "without FeedStyle the feed keeps today's pills and takes no event rows"),
    ("drop_case", "the Trythis template (when it exists) binds a strip feed"),
    ("replace", T("""            local drafts = folder:FindFirstChild("Drafts")
            local source: Instance? = if live ~= nil and live:GetAttribute("Design") == "Final" then live elseif drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil
"""), T("""            local source: Instance? = if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil
""")),
]
