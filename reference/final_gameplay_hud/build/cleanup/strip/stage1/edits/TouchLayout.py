PATH = "ServerStorage.Tests.CrossPlatform.TouchLayout.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # the GameplayNew binder and its Layout = "GameplayNew" template are gone (old HUD cleanup stage 1, 2026-10-28)
    ("replace", L(754, 764), T("""        -- MatchHud also steps the GameplayHUDNew binder on that layout (the 10-14 GameplayNew binder before it is gone)
        local hud: any = nil
        local touchSlots: UDim2? = nil -- (2026-10-19, WeaponSlots) GameplayHUDNew's gun row spot on touch
        if gui:GetAttribute("Layout") == "GameplayHUDNew" then
""")),
]
