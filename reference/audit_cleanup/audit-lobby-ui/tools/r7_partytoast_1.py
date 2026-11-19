# Round 7 (ROUND7.md "audit-lobby-ui"), client_ui_lobby #42, the invite toast: the attribute SafeTouch on the PartyToast
# ModuleScript (unset = today) keeps the toast clear of a phone's notch (DeviceSafeInsets, like the lobby's own screens)
# and adds the 44 pt touch areas its comment promised: two invisible buttons over ACCEPT / DECLINE, 44 screen px at the
# toast's scale (PartyToast.hitBoxes), shown on touch only, running the same Press. The fallback spot (no lobby) is then
# measured in the inset gui. Nothing visible changes on PC; on a phone the toast moves in from under a notch.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast"
TAG = "(audit 2026-11-14, round 7, client_ui_lobby#42)"
HUNKS = [
    (
        "\t  toast:News(text)     M16, 3 s                 toast:Step(now)   toast:Current() -> invite?   toast:Destroy()\n]]\n",
        "\t  toast:News(text)     M16, 3 s                 toast:Step(now)   toast:Current() -> invite?   toast:Destroy()\n"
        "\t" + TAG + " the ModuleScript's attribute SafeTouch (unset = as before): the toast's\n"
        "\tgui keeps clear of a phone's notch and home bar (DeviceSafeInsets) and ACCEPT / DECLINE get invisible 44 pt touch\n"
        "\tareas on touch screens (PartyToast.hitBoxes); the no-lobby spot is measured in that gui.\n"
        "]]\n",
    ),
    (
        "function PartyToast.new(env: any): any\n\tlocal self: any = { Env = env, Current = nil, Gone = true, Connections = {} }\n",
        "-- " + TAG + " the touch areas at the toast's scale k (design px in the\n"
        "-- bars' frame: x, y, w, h): at least 44 screen px (44 / k design px) each way, from 4 px above the bars (the body ends\n"
        "-- 8 px above them) down; ACCEPT grows left and DECLINE right, never across the middle of the gap between them (x 167)\n"
        "function PartyToast.hitBoxes(k: number): { [string]: { number } }\n"
        "\tlocal need = 44 / math.max(k, 0.05)\n"
        "\tlocal h = math.max(38, need)\n"
        "\tlocal acceptW = math.max(134, need) -- 33 .. 167: the bar + half the gap\n"
        "\tlocal declineW = math.max(122, need) -- 167 .. 289\n"
        "\treturn { Accept = { 167 - acceptW, 82, acceptW, h }, Decline = { 167, 82, declineW, h } }\n"
        "end\n\n"
        "function PartyToast.new(env: any): any\n\tlocal self: any = { Env = env, Current = nil, Gone = true, Connections = {} }\n",
    ),
    (
        "\tgui.IgnoreGuiInset = true\n\tgui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling\n\tgui:SetAttribute(\"LobbyRuntime\", true)\n",
        "\tgui.IgnoreGuiInset = true\n"
        "\tlocal safeTouch = script:GetAttribute(\"SafeTouch\") == true -- " + TAG + "\n"
        "\tif safeTouch then\n"
        "\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets\n"
        "\tend\n"
        "\tgui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling\n\tgui:SetAttribute(\"LobbyRuntime\", true)\n",
    ),
    (
        "\taccept.Activated:Connect(function() self:Press(\"Accept\") end)\n\tdecline.Activated:Connect(function() self:Press(\"Decline\") end)\n",
        "\taccept.Activated:Connect(function() self:Press(\"Accept\") end)\n\tdecline.Activated:Connect(function() self:Press(\"Decline\") end)\n"
        "\t-- " + TAG + " with SafeTouch: those areas, two invisible buttons over the\n"
        "\t-- bars (PartyToast.hitBoxes at the toast's scale), shown on touch screens only; a tap there is the bar's own press\n"
        "\tlocal hits: { [string]: any } = { K = -1 }\n"
        "\tif safeTouch then\n"
        "\t\tfor _, which in { \"Accept\", \"Decline\" } do\n"
        "\t\t\tlocal hit = Instance.new(\"TextButton\")\n"
        "\t\t\thit.Name = which .. \"Hit\"\n"
        "\t\t\thit.Text = \"\"\n"
        "\t\t\thit.BackgroundTransparency = 1\n"
        "\t\t\thit.AutoButtonColor = false\n"
        "\t\t\thit.Selectable = false\n"
        "\t\t\thit.ZIndex = 5\n"
        "\t\t\thit.Visible = false\n"
        "\t\t\thit.Parent = btns\n"
        "\t\t\thit.Activated:Connect(function()\n"
        "\t\t\t\tself:Press(which)\n"
        "\t\t\tend)\n"
        "\t\t\thits[which] = hit\n"
        "\t\tend\n"
        "\tend\n"
        "\tlocal function fitHits(k: number)\n"
        "\t\tif hits.Accept == nil or k == hits.K then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\thits.K = k\n"
        "\t\tlocal boxes = PartyToast.hitBoxes(k)\n"
        "\t\tfor _, which in { \"Accept\", \"Decline\" } do\n"
        "\t\t\tlocal b = boxes[which]\n"
        "\t\t\tbox(hits[which], b[1], b[2], b[3], b[4])\n"
        "\t\tend\n"
        "\tend\n",
    ),
    (
        "\t\t\tlocal view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)\n",
        "\t\t\tlocal view = if cam then cam.ViewportSize else Vector2.new(1920, 1080)\n"
        "\t\t\tif safeTouch and gui.AbsoluteSize.X > 1 then\n"
        "\t\t\t\tview = gui.AbsoluteSize -- " + TAG + " the inset gui's own size\n"
        "\t\t\tend\n",
    ),
    (
        "\t\troot.Position = UDim2.fromOffset(right, top)\n\t\tscale.Scale = k\n\t\tpunch.Scale = 1\n",
        "\t\troot.Position = UDim2.fromOffset(right, top)\n\t\tscale.Scale = k\n"
        "\t\tif hits.Accept ~= nil then -- " + TAG + " touch screens only\n"
        "\t\t\tfitHits(k)\n"
        "\t\t\tlocal touch = env.Device() == \"Touch\"\n"
        "\t\t\thits.Accept.Visible = touch\n"
        "\t\t\thits.Decline.Visible = touch\n"
        "\t\tend\n"
        "\t\tpunch.Scale = 1\n",
    ),
    (
        "\t\t\troot.Position = UDim2.fromOffset(nx, ny)\n\t\t\tscale.Scale = k\n\t\t\tlocal current = self.Current\n",
        "\t\t\troot.Position = UDim2.fromOffset(nx, ny)\n\t\t\tscale.Scale = k\n"
        "\t\t\tfitHits(k) -- " + TAG + " (nothing without SafeTouch)\n"
        "\t\t\tlocal current = self.Current\n",
    ),
]
