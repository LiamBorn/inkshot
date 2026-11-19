local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("PartyInviteBuild")
if not v then v = Instance.new("StringValue"); v.Name = "PartyInviteBuild"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
if META.Center then
  screen.AnchorPoint = Vector2.new(0.5, 0.5)
  screen.Position = UDim2.fromScale(0.5, 0.5)
end
screen.Parent = gui

local root = screen
if META.Board then
  root = Instance.new("Frame")
  root.Name = "Board"
  root.BackgroundTransparency = 1
  root.AnchorPoint = Vector2.new(0.5, 0.5)
  root.Position = UDim2.fromScale(0.5, 0.5)
  root.Size = UDim2.fromScale(1, 1)
  local aspect = Instance.new("UIAspectRatioConstraint")
  aspect.AspectRatio = DW / DH
  aspect.AspectType = Enum.AspectType.FitWithinMaxSize
  aspect.DominantAxis = Enum.DominantAxis.Width
  aspect.Parent = root
  root.Parent = screen
end

local made = { [0] = { inst = root, w = DW, h = DH, top = not META.Board, z = 0, names = {} } }
local counts = {}
local missing = {}

local function place(inst, e, parent, anchor)
  if META.Center then
    anchor = Vector2.new(0.5, 0.5)
  end
  if parent.top and e.k ~= "D" then
    if e.w >= DW - 20 and e.h >= DH - 20 then
      inst.AnchorPoint = Vector2.new(0.5, 0.5)
      inst.Position = UDim2.fromScale(e.cx / DW, e.cy / DH)
      inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
    else
      local ax, ay = 0.5, 0.5 -- META.Center: centred on its design spot
      if not META.Center then
        ax, ay = edge(e.cx - e.w / 2, e.w, DW), edge(e.cy - e.h / 2, e.h, DH)
      end
      inst.AnchorPoint = Vector2.new(ax, ay)
      inst.Position = UDim2.fromScale((e.cx + (ax - 0.5) * e.w) / DW, (e.cy + (ay - 0.5) * e.h) / DH)
      inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
      local aspect = Instance.new("UIAspectRatioConstraint")
      aspect.AspectRatio = e.w / math.max(e.h, 0.01)
      aspect.AspectType = Enum.AspectType.FitWithinMaxSize
      aspect.DominantAxis = Enum.DominantAxis.Width
      aspect.Parent = inst
    end
  else
    inst.AnchorPoint = anchor
    inst.Position = UDim2.fromScale((e.cx + (anchor.X - 0.5) * e.w) / parent.w, (e.cy + (anchor.Y - 0.5) * e.h) / parent.h)
    inst.Size = UDim2.fromScale(e.w / parent.w, e.h / parent.h)
  end
  inst.Rotation = e.r or 0
end

local function uniqueName(parent, name)
  local names = parent.names
  local n = (names[name] or 0) + 1
  names[name] = n
  return if n == 1 then name else name .. n
end

local function textLabel(e, parent, shadow, name)
  local label = Instance.new("TextLabel")
  label.Name = name or uniqueName(parent, if shadow then e.n .. "Shadow" else e.n)
  label.BackgroundTransparency = 1
  label.BorderSizePixel = 0
  label.FontFace = fontFor(e.font or "FredokaOne")
  label.TextScaled = true -- (also wraps; never set TextWrapped = false after it: that turns TextScaled off)
  label.TextXAlignment = if e.ax == "L" then Enum.TextXAlignment.Left elseif e.ax == "R" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
  label.TextYAlignment = Enum.TextYAlignment.Center
  local cap = Instance.new("UITextSizeConstraint")
  cap.MaxTextSize = 100
  cap.Parent = label
  if e.multi ~= 1 then
    label:SetAttribute("FitLine", true) -- one line: the Scaler keeps it at size past 100 px
  end
  if shadow then
    local s = e.tshadow
    local plain = string.gsub(string.gsub(e.t, "<[^>]+>", ""), "&(%a+);", { lt = "<", gt = ">", amp = "&", quot = "\"", apos = "'" })
    label.Text = plain
    label.TextColor3 = Color3.fromRGB(s[3], s[4], s[5])
    label.TextTransparency = s[6]
    if e.tstroke then
      strokeOn(label, { s[3], s[4], s[5], s[6], e.tstroke[5] }, true)
    end
  else
    local color = e.color or WHITE
    label.RichText = e.rich == 1
    label.Text = e.t
    label.TextColor3 = rgb(color)
    label.TextTransparency = color[4]
    if e.grad then
      gradientOn(label, e.grad)
    end
    if e.tstroke then
      strokeOn(label, e.tstroke, true)
    end
  end
  return label
end

for _, e in PLAN do
  local parent = made[e.p] or made[0]
  local inst
  if e.k == "T" then
    local anchor = Vector2.new(if e.ax == "L" then 0 elseif e.ax == "R" then 1 else 0.5, 0.5)
    if META.TextFrames and e.tshadow then
      inst = Instance.new("Frame")
      inst.Name = uniqueName(parent, e.n)
      inst.BackgroundTransparency = 1
      inst.BorderSizePixel = 0
      place(inst, e, parent, anchor)
      local inner = { inst = inst, w = e.w, h = e.h, z = 0, names = {} }
      local shadow = textLabel(e, inner, true, "Shadow")
      place(shadow, { cx = e.w / 2 + e.tshadow[1], cy = e.h / 2 + e.tshadow[2], w = e.w, h = e.h, r = 0 }, inner, anchor)
      shadow.ZIndex = 1
      shadow.Parent = inst
      local text = textLabel(e, inner, false, "Text")
      place(text, { cx = e.w / 2, cy = e.h / 2, w = e.w, h = e.h, r = 0 }, inner, anchor)
      text.ZIndex = 2
      text.Parent = inst
      counts.TextLabel = (counts.TextLabel or 0) + 2
    else
      if e.tshadow then
        local shadow = textLabel(e, parent, true)
        local copy = table.clone(e)
        copy.cx += e.tshadow[1]
        copy.cy += e.tshadow[2]
        place(shadow, copy, parent, anchor)
        parent.z += 1
        shadow.ZIndex = parent.z
        shadow.Visible = e.v ~= 0
        shadow.Parent = parent.inst
      end
      inst = textLabel(e, parent, false)
      place(inst, e, parent, anchor)
    end
  elseif e.k == "D" then
    inst = Instance.new("ImageLabel")
    inst.Name = uniqueName(parent, e.n)
    inst.AnchorPoint = Vector2.new(0.5, 0.5)
    inst.Position = UDim2.fromScale(0.5, 0.5)
    inst.Size = UDim2.fromScale(2, 2) -- also under notches / outside the safe area
    inst.BackgroundColor3 = Color3.fromRGB(24, 24, 26)
    inst.BackgroundTransparency = 0.3
    inst.BorderSizePixel = 0
    inst.Image = ""
    inst:SetAttribute("Note", "Figma used a blurred screenshot here; add any image, or keep it as a dim layer")
  else
    local class = if e.k == "B" then "ImageButton" elseif e.img or e.k == "L" then "ImageLabel" elseif e.op then "CanvasGroup" else "Frame"
    inst = Instance.new(class)
    inst.Name = uniqueName(parent, e.n)
    inst.BorderSizePixel = 0
    if e.bg then
      inst.BackgroundColor3 = rgb(e.bg)
      inst.BackgroundTransparency = e.bg[4]
    elseif e.grad then
      inst.BackgroundColor3 = Color3.new(1, 1, 1) -- the UIGradient colours it
      inst.BackgroundTransparency = 0
    else
      inst.BackgroundTransparency = 1
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
      inst.ScaleType = Enum.ScaleType.Stretch
      if e.img then
        local asset = ASSETS[e.img]
        if asset then
          inst.Image = asset
        else
          table.insert(missing, e.img)
        end
      end
      inst.ImageTransparency = e.imgT or 0
      if e.tint then
        inst.ImageColor3 = rgb(e.tint) -- a white picture: recolour it here
      end
    end
    if inst:IsA("ImageButton") then
      inst.AutoButtonColor = false
    end
    if class == "CanvasGroup" then
      inst.GroupTransparency = 1 - e.op
    end
    if e.grad then
      gradientOn(inst, e.grad)
    end
    if e.corner then
      local corner = Instance.new("UICorner")
      corner.CornerRadius = if e.corner < 0 then UDim.new(0.5, 0) else UDim.new(math.min(e.corner / math.max(math.min(e.w, e.h), 0.01), 0.5), 0)
      corner.Parent = inst
    end
    if e.stroke then
      strokeOn(inst, e.stroke, false)
    end
    if e.shadows then
      shadowsOn(inst, e.shadows, e.stroke)
    end
    if e.clip == 1 and (e.r or 0) == 0 then -- (Roblox doesn't clip inside rotated frames)
      inst.ClipsDescendants = true
    end
    place(inst, e, parent, Vector2.new(0.5, 0.5))
  end
  if e.k == "D" then
    inst.ZIndex = 0
  else
    parent.z += 1
    inst.ZIndex = parent.z
  end
  inst.Visible = e.v ~= 0
  inst.Parent = if e.k == "D" then screen else parent.inst
  made[e.i] = { inst = inst, w = e.w, h = e.h, z = 0, names = {} }
  counts[inst.ClassName] = (counts[inst.ClassName] or 0) + 1
end

local rec = CHS:TryBeginRecording("Import " .. META.Figma)
local placed, placeError = pcall(function()
  gui.Parent = folder
  game:GetService("ScriptEditorService"):UpdateSourceAsync(scaler, function()
    return SCALER
  end)
end)
if rec then
  CHS:FinishRecording(rec, if placed then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not placed then
  gui:Destroy()
  error("build not placed: " .. tostring(placeError))
end

local summary = {}
for class, n in counts do
  table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
local anchors = ""
if META.Center then -- every GuiObject must be anchored at its centre
  local off = {}
  for _, d in gui:GetDescendants() do
    if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
      table.insert(off, d:GetFullName())
    end
  end
  anchors = " | anchors not 0.5,0.5: " .. #off .. (if #off > 0 then " (" .. table.concat(off, ", ", 1, math.min(#off, 5)) .. ")" else "")
end
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. anchors .. (if #missing > 0 then " | MISSING ASSETS: " .. table.concat(missing, ",") else "")
]====]
return "PartyInviteBuild part 2/2: " .. #v.Value
