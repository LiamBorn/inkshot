-- canvas_fix.lua (Studio Edit, 2026-10-10): the List's authored canvas = its window. CanvasSize's scale is measured on
-- the ScrollingFrame's parent (the 900 x 700 panel), so make_live's first (1, 1) made the canvas the panel's size and
-- drew the templates 700/606 too tall in Studio.
local list = game:GetService("StarterGui").UI.LeaderboardQuestsScreen.Screen.Leaderboard.Panel.List
list.CanvasSize = UDim2.fromScale(list.Size.X.Scale, list.Size.Y.Scale)
list.CanvasPosition = Vector2.zero
return tostring(list.CanvasSize)
