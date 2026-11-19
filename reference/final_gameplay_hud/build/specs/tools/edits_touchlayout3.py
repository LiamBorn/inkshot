import json
T = "\t"
src = open("tools/TouchLayout.v2.lua", encoding="utf-8", newline="").read()
start = src.index("-- (2026-10-21) the Final parts shown after the Touch step, as drawn:")
end = src.index("\nend\n", src.index("local function addFinalParts")) + len("\nend\n")
old = src[start:end]
new = "\n".join([
    "-- (2026-10-21) the Final parts shown after the Touch step, as drawn: their hidden pieces (the top 10's card template,",
    "-- unused coin rows, idle ink drops, a lane that isn't up) are dropped from the copy, which is thrown away, since",
    "-- HudGeometry.bounds counts hidden children too; and a holder that draws nothing itself (the announcement layer, a lane,",
    "-- a row) counts as the pieces it draws, so only what shows is measured",
    "local function draws(g: GuiObject): boolean",
    T + "if g.BackgroundTransparency < 0.999 then",
    T + T + "return true",
    T + "end",
    T + "if (g:IsA(\"ImageLabel\") or g:IsA(\"ImageButton\")) and (g :: any).Image ~= \"\" and (g :: any).ImageTransparency < 0.999 then",
    T + T + "return true",
    T + "end",
    T + "if (g:IsA(\"TextLabel\") or g:IsA(\"TextButton\")) and (g :: any).Text ~= \"\" and (g :: any).TextTransparency < 0.999 then",
    T + T + "return true",
    T + "end",
    T + "local stroke = g:FindFirstChildOfClass(\"UIStroke\")",
    T + "return stroke ~= nil and stroke.Enabled and stroke.Transparency < 0.999",
    "end",
    "local function addDrawn(node: GuiObject, name: string, parts: { [string]: GuiObject })",
    T + "if node:IsA(\"CanvasGroup\") and node.GroupTransparency >= 0.999 then",
    T + T + "return",
    T + "end",
    T + "if draws(node) then",
    T + T + "parts[name] = node",
    T + T + "return",
    T + "end",
    T + "for _, child in node:GetChildren() do",
    T + T + "if child:IsA(\"GuiObject\") and child.Visible then",
    T + T + T + "addDrawn(child, name .. \".\" .. child.Name, parts)",
    T + T + "end",
    T + "end",
    "end",
    "local function addFinalParts(root: Instance, parts: { [string]: GuiObject })",
    T + "for _, name in FINAL_PARTS do",
    T + T + "local part = root:FindFirstChild(name)",
    T + T + "if part ~= nil and part:IsA(\"GuiObject\") and part.Visible then",
    T + T + T + "for _, d in part:GetDescendants() do",
    T + T + T + T + "if d:IsA(\"GuiObject\") and not d.Visible and d.Parent ~= nil then",
    T + T + T + T + T + "d:Destroy()",
    T + T + T + T + "end",
    T + T + T + "end",
    T + T + T + "addDrawn(part, name, parts)",
    T + T + "end",
    T + "end",
    "end",
]) + "\n"
assert old.count("local function addFinalParts") == 1 and old.endswith("\nend\n")
json.dump([{"old_string": old, "new_string": new}], open("tools/edits_touchlayout3.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(old)
