PATH = "ServerStorage.Tests.Hud.FinalCoins.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(140, 171), T("""-- copies of the real parts: the live template while it is the Final one (nil when it has none); also the source's root
-- and whether it is a Final template. (2026-10-28, reference/final_gameplay_hud/build/cleanup) the Final draft and the
-- Figma import it used to fall back on are gone.
local function realTree(screen: Instance): (string?, Instance?, boolean)
    local ui = StarterGui:FindFirstChild("UI")
    local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
    local source = if live ~= nil and live:GetAttribute("Design") == "Final" then live else nil
    local root = if source ~= nil then source:FindFirstChild("Screen") or source else nil
    if root ~= nil and root:FindFirstChild("CoinFeed") ~= nil and root:FindFirstChild("Currency") ~= nil then
        for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
            local part = root:FindFirstChild(name)
            if part ~= nil then
                local copy = part:Clone()
                if name == "CoinFeed" then
                    -- (2026-10-27 polish) the orange line's own parts: a FinalV2 template's feed says Style = "XP"
                    -- (Final.XPFeed shows the lines; Hud/FinalXPFeed tests that style)
                    copy:SetAttribute("Style", nil)
                end
                copy.Parent = screen
            end
        end
        return (source :: Instance):GetFullName(), root, true
    end
    return nil, nil, false
end
""")),
]
