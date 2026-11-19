local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#31 (Medium): the card-mode minimap drew at most 12 dots for allies and enemies together
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView", 2502146151, {
{ [==[local MAX_DOTS = 12
]==], [==[local MAX_DOTS = 12 -- (audit 2026-11-12, client_gameplay#31) card mode: the dots made up front (more on demand)
]==] },
{ [==[    local dots: { Frame } = {}
    for i = 1, MAX_DOTS do
        local dot = new("Frame", {
            Name = "Dot" .. i,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(9, 9),
            Visible = false,
            ZIndex = 5,
            Parent = fit,
        }) :: Frame
        round(dot)
        new("UIStroke", { Thickness = 1.5, Color = WHITE, Parent = dot })
        table.insert(dots, dot)
    end]==], [==[    local dots: { Frame } = {}
    local function addDot(): Frame
        local dot = new("Frame", {
            Name = "Dot" .. (#dots + 1),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(9, 9),
            Visible = false,
            ZIndex = 5,
            Parent = fit,
        }) :: Frame
        round(dot)
        new("UIStroke", { Thickness = 1.5, Color = WHITE, Parent = dot })
        table.insert(dots, dot)
        return dot
    end
    for _ = 1, MAX_DOTS do
        addDot()
    end]==] },
{ [==[        for i, dotFrame in dots do
            local dot = frame.Dots[i]
            if dot == nil then
                dotFrame.Visible = false
                continue
            end
            local u, v = MapProjection.worldToUv(projection, dot.Position)
            dotFrame.Position = UDim2.fromScale(u, v)
            dotFrame.BackgroundColor3 = dot.Color
            local size = if dot.Ally then 9 else 8
            dotFrame.Size = UDim2.fromOffset(size, size)
            local stroke = dotFrame:FindFirstChildOfClass("UIStroke")
            if stroke ~= nil then
                stroke.Color = if dot.Ally then WHITE else INK
            end
            dotFrame.Visible = u >= 0 and u <= 1 and v >= 0 and v <= 1
        end]==], [==[        -- (audit 2026-11-12, client_gameplay#31) a dot for every ally and enemy (10 v 10 has 19; more frames on
        -- demand), allies first
        local used = 0
        for pass = 1, 2 do
            for _, dot in frame.Dots do
                if dot.Ally ~= (pass == 1) then
                    continue
                end
                used += 1
                local dotFrame = dots[used] or addDot()
                local u, v = MapProjection.worldToUv(projection, dot.Position)
                dotFrame.Position = UDim2.fromScale(u, v)
                dotFrame.BackgroundColor3 = dot.Color
                local size = if dot.Ally then 9 else 8
                dotFrame.Size = UDim2.fromOffset(size, size)
                local stroke = dotFrame:FindFirstChildOfClass("UIStroke")
                if stroke ~= nil then
                    stroke.Color = if dot.Ally then WHITE else INK
                end
                dotFrame.Visible = u >= 0 and u <= 1 and v >= 0 and v <= 1
            end
        end
        for i = used + 1, #dots do
            dots[i].Visible = false
        end]==] },
}

end)()
return E(path, before, hunks, { Expect = 1804740130 })
