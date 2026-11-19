# Round 4 (2026-11-13) perf pass, audit client_ui_meta#14 (Equip part): EquipViewV5:Step writes a part only when a value it
# is made of changed since Step last wrote it, and the countdown keeps its caption labels / digits label (look and timing identical).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV5"
HUNKS = [
    # 1. the records carry what Step last wrote (the inputs of each written value)
    (
        "\tHot: boolean, Selected: boolean?,\n}\n",
        "\tHot: boolean, Selected: boolean?,\n"
        "\tDrawn: { [string]: any }, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) the inputs of what Step last wrote\n"
        "}\n",
    ),
    (
        "ShineFrom: number,\n}\n",
        "ShineFrom: number,\n"
        "\tDrawn: { [string]: any }, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) the inputs of what Step last wrote\n"
        "}\n",
    ),
    (
        "\t\t\tFromY = 0, ToW = 0, ToH = 0, ToY = 0, Hot = false, Selected = nil,\n",
        "\t\t\tFromY = 0, ToW = 0, ToH = 0, ToY = 0, Hot = false, Selected = nil,\n"
        "\t\t\tDrawn = {}, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) nothing written yet\n",
    ),
    # 2. bind: the view's own record, the caption's labels (dropped whenever a descendant of the caption comes or goes)
    (
        "\tself.CountMode, self.CountLeft, self.CountShown, self.CountPopAt = nil, 0, nil, -math.huge\n"
        "\tcount.Visible = false\n",
        "\tself.CountMode, self.CountLeft, self.CountShown, self.CountPopAt = nil, 0, nil, -math.huge\n"
        "\tcount.Visible = false\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the inputs of what Step last wrote to the glow, the word, RANDOM\n"
        "\t-- and the countdown (every Open forgets them); the caption's labels, kept for Step instead of walking its descendants\n"
        "\t-- every frame and collected again after a descendant comes or goes; the countdown's digits label, kept the same way\n"
        "\tself.Drawn = {}\n"
        "\tself.CaptionLabels = nil :: { TextLabel }?\n"
        "\tself.CountDigits = nil :: TextLabel?\n"
        "\tfor _, signal in { self.CountCaption.DescendantAdded, self.CountCaption.DescendantRemoving } do\n"
        "\t\ttable.insert(self.Connections, signal:Connect(function()\n"
        "\t\t\tself.CaptionLabels = nil\n"
        "\t\tend))\n"
        "\tend\n",
    ),
    # 3. the other writers of the same properties make Step write again: drawSlot (setPicture), placeCards, every Open
    (
        "\tslot.Item, slot.Skin = item, skin\n",
        "\tslot.Item, slot.Skin = item, skin\n"
        "\tslot.Drawn.Pop = nil -- (2026-11-13, round 4 perf, audit client_ui_meta#14) redrawn below: Step sizes the picture again\n",
    ),
    (
        "\t\tcard.Root.Size = card.BaseSize\n"
        "\t\tcard.Root.Position = card.BasePos\n",
        "\t\tcard.Root.Size = card.BaseSize\n"
        "\t\tcard.Root.Position = card.BasePos\n"
        "\t\ttable.clear(card.Drawn) -- (2026-11-13, round 4 perf, audit client_ui_meta#14) laid out again: Step writes it once more\n",
    ),
    (
        "\t\t\tShines = {}, ShineFrom = popAt + EquipViewV5.LegendaryShine.After,\n",
        "\t\t\tShines = {}, ShineFrom = popAt + EquipViewV5.LegendaryShine.After,\n"
        "\t\t\tDrawn = {}, -- (2026-11-13, round 4 perf, audit client_ui_meta#14) nothing written yet\n",
    ),
    (
        "\tself.CountMode, self.CountShown = nil, nil\n"
        "\tfor _, slot in self.Slots :: { Slot } do\n"
        "\t\tslot.ShakeAt, slot.PunchAt = -math.huge, -math.huge\n"
        "\tend\n",
        "\tself.CountMode, self.CountShown = nil, nil\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) a new open: Step writes every part once again\n"
        "\ttable.clear(self.Drawn)\n"
        "\tself.CaptionLabels, self.CountDigits = nil, nil\n"
        "\tfor _, slot in self.Slots :: { Slot } do\n"
        "\t\tslot.ShakeAt, slot.PunchAt = -math.huge, -math.huge\n"
        "\t\ttable.clear(slot.Drawn)\n"
        "\tend\n",
    ),
    # 4. Step, the column: each slot's Size / Position, the selected one's border and panel, its picture
    (
        "\t\tslot.Root.Size = scaled(UDim2.fromScale(slot.W / design.X, slot.H / design.Y), punch(now, slot.PunchAt))\n"
        "\t\tslot.Root.Position = UDim2.fromScale((COLUMN_X + shake(now, slot.ShakeAt)) / design.X, slot.Y / design.Y)\n",
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) each part of the slot is written only when a value it is made\n"
        "\t\t-- of changed since Step last wrote it (slot.Drawn; nothing else writes these properties): nothing while it rests\n"
        "\t\tlocal drawn = slot.Drawn\n"
        "\t\tlocal punched, shaken = punch(now, slot.PunchAt), shake(now, slot.ShakeAt)\n"
        "\t\tif slot.W ~= drawn.W or slot.H ~= drawn.H or punched ~= drawn.Punch then\n"
        "\t\t\tslot.Root.Size = scaled(UDim2.fromScale(slot.W / design.X, slot.H / design.Y), punched)\n"
        "\t\t\tdrawn.W, drawn.H, drawn.Punch = slot.W, slot.H, punched\n"
        "\t\tend\n"
        "\t\tif shaken ~= drawn.Shake or slot.Y ~= drawn.Y then\n"
        "\t\t\tslot.Root.Position = UDim2.fromScale((COLUMN_X + shaken) / design.X, slot.Y / design.Y)\n"
        "\t\t\tdrawn.Shake, drawn.Y = shaken, slot.Y\n"
        "\t\tend\n",
    ),
    (
        "\t\tif selected then\n"
        "\t\t\tslot.Border.Size = scaled(slot.BorderSize, strokePop)\n"
        "\t\t\tslot.Panel.Size = scaled(slot.PanelSize, strokePop)\n"
        "\t\tend\n",
        "\t\tif selected and strokePop ~= drawn.Stroke then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it pops\n"
        "\t\t\tslot.Border.Size = scaled(slot.BorderSize, strokePop)\n"
        "\t\t\tslot.Panel.Size = scaled(slot.PanelSize, strokePop)\n"
        "\t\t\tdrawn.Stroke = strokePop\n"
        "\t\tend\n",
    ),
    (
        "\t\tif on then\n"
        "\t\t\tslot.Render.Size = scaled(slot.RenderSize, pop(now, slot.PopAt, slot.PopFrom, slot.PopTime))\n"
        "\t\tend\n",
        "\t\tif on then\n"
        "\t\t\tlocal popped = pop(now, slot.PopAt, slot.PopFrom, slot.PopTime)\n"
        "\t\t\tif popped ~= drawn.Pop then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it pops (drawSlot forgets it)\n"
        "\t\t\t\tslot.Render.Size = scaled(slot.RenderSize, popped)\n"
        "\t\t\t\tdrawn.Pop = popped\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    # 5. Step, the glow and the word
    (
        "\tself.Glow.Position = UDim2.fromScale(base.X.Scale + shake(now, main.ShakeAt) / design.X, (main.Y + 0.2) / design.Y)\n"
        "\tself.Glow.Size = scaled(self.GlowSize, strokePop)\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the glow and the word are written only when they move, pop or\n"
        "\t-- turn (self.Drawn: the inputs of what Step last wrote; nothing else writes these properties)\n"
        "\tlocal viewDrawn = self.Drawn\n"
        "\tlocal glowShake = shake(now, main.ShakeAt)\n"
        "\tif glowShake ~= viewDrawn.GlowShake or main.Y ~= viewDrawn.GlowY then\n"
        "\t\tself.Glow.Position = UDim2.fromScale(base.X.Scale + glowShake / design.X, (main.Y + 0.2) / design.Y)\n"
        "\t\tviewDrawn.GlowShake, viewDrawn.GlowY = glowShake, main.Y\n"
        "\tend\n"
        "\tif strokePop ~= viewDrawn.GlowPop then\n"
        "\t\tself.Glow.Size = scaled(self.GlowSize, strokePop)\n"
        "\t\tviewDrawn.GlowPop = strokePop\n"
        "\tend\n",
    ),
    (
        "\tself.GlowSnap = false\n"
        "\tself.Glow.ImageColor3 = self.GlowColor\n"
        "\tself.SlotLabel.Position = UDim2.fromScale(self.SlotLabelPos.X.Scale, (main.Y + LABEL_BELOW) / design.Y)\n",
        "\tself.GlowSnap = false\n"
        "\tif self.GlowColor ~= viewDrawn.GlowColor then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it turns\n"
        "\t\tself.Glow.ImageColor3 = self.GlowColor\n"
        "\t\tviewDrawn.GlowColor = self.GlowColor\n"
        "\tend\n"
        "\tif main.Y ~= viewDrawn.LabelY then\n"
        "\t\tself.SlotLabel.Position = UDim2.fromScale(self.SlotLabelPos.X.Scale, (main.Y + LABEL_BELOW) / design.Y)\n"
        "\t\tviewDrawn.LabelY = main.Y\n"
        "\tend\n",
    ),
    # 6. Step, the cards: Size / Position / picture of every card
    (
        "\t\tcard.Scale += (want - card.Scale) * ease\n"
        "\t\tcard.Root.Size = scaled(card.BaseSize, card.Scale)\n"
        "\t\tcard.Root.Position = card.BasePos + UDim2.fromScale(shake(now, card.ShakeAt) / listW, 0)\n",
        "\t\tcard.Scale += (want - card.Scale) * ease\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) written only while the card grows, presses, shakes or pops in\n"
        "\t\t-- (card.Drawn: the inputs of what Step last wrote; placeCards forgets them when it lays the card out again)\n"
        "\t\tlocal cardDrawn = card.Drawn\n"
        "\t\tif card.Scale ~= cardDrawn.Scale then\n"
        "\t\t\tcard.Root.Size = scaled(card.BaseSize, card.Scale)\n"
        "\t\t\tcardDrawn.Scale = card.Scale\n"
        "\t\tend\n"
        "\t\tlocal shaken = shake(now, card.ShakeAt)\n"
        "\t\tif shaken ~= cardDrawn.Shake then\n"
        "\t\t\tcard.Root.Position = card.BasePos + UDim2.fromScale(shaken / listW, 0)\n"
        "\t\t\tcardDrawn.Shake = shaken\n"
        "\t\tend\n",
    ),
    (
        "\t\tif picture then\n"
        "\t\t\tcard.Render.Size = scaled(card.RenderSize, pop(now, card.PopAt, M.PicturePop, M.PictureTime))\n"
        "\t\tend\n",
        "\t\tif picture then\n"
        "\t\t\tlocal popped = pop(now, card.PopAt, M.PicturePop, M.PictureTime)\n"
        "\t\t\tif popped ~= cardDrawn.Pop then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it pops in\n"
        "\t\t\t\tcard.Render.Size = scaled(card.RenderSize, popped)\n"
        "\t\t\t\tcardDrawn.Pop = popped\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    # 7. Step, RANDOM: its hover scale and the two splats
    (
        "\tself.RandomScale += (want - self.RandomScale) * ease\n"
        "\tself.RandomPose.Scale = self.RandomScale\n",
        "\tself.RandomScale += (want - self.RandomScale) * ease\n"
        "\tif self.RandomScale ~= viewDrawn.Pose then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while it eases\n"
        "\t\tself.RandomPose.Scale = self.RandomScale\n"
        "\t\tviewDrawn.Pose = self.RandomScale\n"
        "\tend\n",
    ),
    (
        "\t\tlocal s = if hot then outBack(self.SplatT) else self.SplatT\n"
        "\t\tself.SplatLeft.Size = scaled(self.SplatLeftSize, s)\n"
        "\t\tself.SplatRight.Size = scaled(self.SplatRightSize, s)\n",
        "\t\tlocal s = if hot then outBack(self.SplatT) else self.SplatT\n"
        "\t\tif s ~= viewDrawn.Splats then -- (2026-11-13, round 4 perf, audit client_ui_meta#14) while they grow or shrink\n"
        "\t\t\tself.SplatLeft.Size = scaled(self.SplatLeftSize, s)\n"
        "\t\t\tself.SplatRight.Size = scaled(self.SplatRightSize, s)\n"
        "\t\t\tviewDrawn.Splats = s\n"
        "\t\tend\n",
    ),
    # 8. Step, the round's countdown (prematch): the caption without GetDescendants, the digits without FindFirstChild,
    #    the number / ring sized only while they pop, coloured only when the last seconds start or end
    (
        "\t\tsetText(self.CountCaption, (EquipViewV5.CountdownWords :: any)[countMode] or \"\")\n",
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the caption's labels as collected after its descendants last\n"
        "\t\t-- changed (labels() walked them with GetDescendants every frame); each takes the words only when they differ, as before\n"
        "\t\tlocal captions = self.CaptionLabels\n"
        "\t\tif captions == nil then\n"
        "\t\t\tcaptions = labels(self.CountCaption)\n"
        "\t\t\tself.CaptionLabels = captions\n"
        "\t\tend\n"
        "\t\tlocal words = (EquipViewV5.CountdownWords :: any)[countMode] or \"\"\n"
        "\t\tfor _, label in captions do\n"
        "\t\t\tif label.Text ~= words then\n"
        "\t\t\t\tlabel.Text = words\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    (
        "\t\tself.CountNumber.Size = scaled(self.CountNumberSize, pop(now, self.CountPopAt, if last then M.CountPopLast else M.CountPop, M.CountPopTime))\n"
        "\t\tself.CountRing.Size = scaled(self.CountRingSize, pop(now, self.CountPopAt, M.CountRingPop, M.CountPopTime))\n"
        "\t\tself.CountRing.ImageColor3 = if last then EquipViewV5.CountdownLastColor else EquipViewV5.CountdownRing\n"
        "\t\tlocal digits = self.CountNumber:FindFirstChild(\"Text\") :: TextLabel\n"
        "\t\tdigits.TextColor3 = if last then EquipViewV5.CountdownLastColor else Color3.new(1, 1, 1)\n",
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_meta#14) the number and the ring are sized only while they pop and\n"
        "\t\t-- coloured only when the last seconds start or end; the digits label is kept (found again once it left the number)\n"
        "\t\tlocal numberPop = pop(now, self.CountPopAt, if last then M.CountPopLast else M.CountPop, M.CountPopTime)\n"
        "\t\tif numberPop ~= viewDrawn.CountNumber then\n"
        "\t\t\tself.CountNumber.Size = scaled(self.CountNumberSize, numberPop)\n"
        "\t\t\tviewDrawn.CountNumber = numberPop\n"
        "\t\tend\n"
        "\t\tlocal ringPop = pop(now, self.CountPopAt, M.CountRingPop, M.CountPopTime)\n"
        "\t\tif ringPop ~= viewDrawn.CountRing then\n"
        "\t\t\tself.CountRing.Size = scaled(self.CountRingSize, ringPop)\n"
        "\t\t\tviewDrawn.CountRing = ringPop\n"
        "\t\tend\n"
        "\t\tlocal digits = self.CountDigits\n"
        "\t\tif digits == nil or digits.Parent ~= self.CountNumber then\n"
        "\t\t\tdigits = self.CountNumber:FindFirstChild(\"Text\") :: TextLabel\n"
        "\t\t\tself.CountDigits = digits\n"
        "\t\t\tviewDrawn.CountLast = nil\n"
        "\t\tend\n"
        "\t\tif last ~= viewDrawn.CountLast then\n"
        "\t\t\tself.CountRing.ImageColor3 = if last then EquipViewV5.CountdownLastColor else EquipViewV5.CountdownRing\n"
        "\t\t\tdigits.TextColor3 = if last then EquipViewV5.CountdownLastColor else Color3.new(1, 1, 1)\n"
        "\t\t\tviewDrawn.CountLast = last\n"
        "\t\tend\n",
    ),
]
