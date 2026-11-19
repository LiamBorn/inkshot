# Skips re-read (2026-11-13), client_ui_lobby#39's range part: Lobby/TestRange records the range HUD's Notice / Deny
# lines (a wrapper around the real Range.Hud through the fresh loader's cache, like the scene / input stubs) and checks
# that a BUY the lobby drops for its purchase spacing says "Please wait a moment", not BUYING..., while a sent one still
# says BUYING... Nothing else in the spec changes.
PATH = "ServerStorage.Tests.Lobby.TestRange.spec"
HUNKS = [
    (
        "\tNet: { string },\n\tModel: Model,\n",
        "\tNet: { string },\n\tNotices: { string }, -- (2026-11-13, audit client_ui_lobby#39) the range HUD's Notice / Deny lines\n\tModel: Model,\n",
    ),
    (
        "\t\tNet = {},\n\t\tModel = model,\n",
        "\t\tNet = {},\n\t\tNotices = {},\n\t\tModel = model,\n",
    ),
    (
        "\tlocal Showroom = loader:Require(Room)\n\tprobe.Showroom = Showroom\n",
        "\t-- (2026-11-13, audit client_ui_lobby#39) the range HUD, recorded: its Notice / Deny lines go into probe.Notices and\n"
        "\t-- on to the real HUD (a no-op without a GunPreviewScreen)\n"
        "\tlocal realRangeHud = loader:Require(child(\"Hud\") :: ModuleScript)\n"
        "\tloader._cache[child(\"Hud\") :: ModuleScript] = { value = setmetatable({\n"
        "\t\tnew = function(gui: any): any\n"
        "\t\t\tlocal inner = realRangeHud.new(gui)\n"
        "\t\t\treturn setmetatable({\n"
        "\t\t\t\tNotice = function(_self: any, text: string?)\n"
        "\t\t\t\t\ttable.insert(probe.Notices, text or \"\")\n"
        "\t\t\t\t\tinner:Notice(text)\n"
        "\t\t\t\tend,\n"
        "\t\t\t\tDeny = function(_self: any, text: string)\n"
        "\t\t\t\t\ttable.insert(probe.Notices, \"Deny \" .. text)\n"
        "\t\t\t\t\tinner:Deny(text)\n"
        "\t\t\t\tend,\n"
        "\t\t\t}, { __index = inner })\n"
        "\t\tend,\n"
        "\t}, { __index = realRangeHud }) }\n"
        "\tlocal Showroom = loader:Require(Room)\n\tprobe.Showroom = Showroom\n",
    ),
    (
        "\t\t\t\tt.expect(owned.Log).toEqual({})\n\t\t\tend)\n\t\tend)\n",
        "\t\t\t\tt.expect(owned.Log).toEqual({})\n\t\t\tend)\n\t\tend)\n"
        "\t\tt.it(\"a BUY the lobby drops for its purchase spacing says so, not BUYING... (audit client_ui_lobby#39)\", function()\n"
        "\t\t\tlocal dropped = fakeShop(3000, 9000, false)\n"
        "\t\t\tdropped.Hooks.Buy = function()\n"
        "\t\t\t\t-- LobbyController's buy(entry) inside PURCHASE_SPACING: the sending press goes back to Idle, nothing is sent\n"
        "\t\t\t\ttable.insert(dropped.Log, \"Buy\")\n"
        "\t\t\t\tdropped.State.Phase = if dropped.State.Phase == \"Confirm\" then \"Idle\" else \"Confirm\"\n"
        "\t\t\tend\n"
        "\t\t\tinRange(\"InkSniper\", dropped, function(probe)\n"
        "\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", true)\n"
        "\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", false)\n"
        "\t\t\t\tt.expect(dropped.Log).toEqual({ \"Buy\", \"Buy\" })\n"
        "\t\t\t\tt.expect(table.find(probe.Notices, \"BUYING...\")).toBeNil()\n"
        "\t\t\t\tt.expect(table.find(probe.Notices, \"Deny Please wait a moment\")).never.toBeNil()\n"
        "\t\t\tend)\n"
        "\t\t\tlocal sent = fakeShop(3000, 9000, false)\n"
        "\t\t\tinRange(\"InkSniper\", sent, function(probe)\n"
        "\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", true)\n"
        "\t\t\t\tprobe.RangeHandlers.Action(\"Buy\", false)\n"
        "\t\t\t\tt.expect(sent.State.Phase).toBe(\"Pending\")\n"
        "\t\t\t\tt.expect(table.find(probe.Notices, \"BUYING...\")).never.toBeNil()\n"
        "\t\t\t\tt.expect(table.find(probe.Notices, \"Deny Please wait a moment\")).toBeNil()\n"
        "\t\t\tend)\n"
        "\t\tend)\n",
    ),
]
