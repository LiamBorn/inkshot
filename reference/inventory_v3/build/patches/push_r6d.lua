local SES = game:GetService("ScriptEditorService")
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function apply(m, hunks, baseLen, baseCk, wantLen, wantCk)
	local src = m.Source
	if not (#src == baseLen and ck(src) == baseCk) then return m.Name .. ": base " .. #src .. " " .. ck(src) end
	for i, h in hunks do
		local a, e = string.find(src, h[1], 1, true)
		if a == nil then return m.Name .. ": hunk " .. i .. " not found" end
		if string.find(src, h[1], e + 1, true) ~= nil then return m.Name .. ": hunk " .. i .. " not unique" end
		src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, e + 1)
	end
	if not (#src == wantLen and ck(src) == wantCk) then return m.Name .. ": result " .. #src .. " " .. ck(src) end
	local fn, err = loadstring(src)
	if fn == nil then return m.Name .. ": compile " .. tostring(err) end
	SES:UpdateSourceAsync(m, function() return src end)
	return m.Name .. ": pushed " .. #m.Source .. " " .. ck(m.Source)
end
local out = {}
table.insert(out, apply(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenTabs, {
{ [==[local UiFx = optional(UiFolder, "UiFx")
]==], [==[local UiFx = optional(UiFolder, "UiFx")
-- (r6d, 2026-11-18 console / phone playtest) UiScreens binds every button to UiFx (its selection ring, a hover / press
-- scale, its sounds and, on touch devices, a tap area on top that fires only UiFx's own Activated). This screen does
-- its own (the FocusRing, the Pose motion, sound(), the Hit frames), so UiFx stands down for its buttons, as the Pages
-- look did (the cards wore UiFx's ring under the FocusRing on a pad).
local FX_QUIET = table.freeze({ HoverScale = 1, PressScale = 1, SelectionRing = false, MinTouchSize = 0, Sound = false, HoverSound = false })
local function quietFx(btn: GuiButton)
	if UiFx ~= nil and type(UiFx.Button) == "function" then
		pcall(UiFx.Button, btn, FX_QUIET)
		local fxHit = btn:FindFirstChild("UiFxHitArea")
		if fxHit ~= nil then
			fxHit:Destroy()
		end
	end
end
]==] },
{ [==[	local o = opts or {}
	local list = bucket or self.connections
	local sel = Instance.new("Frame")
	sel.Name = "NoSelectionBox"
]==], [==[	local o = opts or {}
	local list = bucket or self.connections
	quietFx(btn) -- first: UiFx's SelectionRing = false clears SelectionImageObject, the empty box below goes on after
	local sel = Instance.new("Frame")
	sel.Name = "NoSelectionBox"
]==] },
{ [==[		if hit ~= nil and hit:IsA("GuiObject") then
			table.insert(self.hits, { btn = tb, hit = hit, w = hit.Size.X.Offset, h = hit.Size.Y.Offset })
		end
]==], [==[		if hit ~= nil and hit:IsA("GuiObject") then
			if hit:IsA("GuiButton") then
				quietFx(hit)
			end
			table.insert(self.hits, { btn = tb, hit = hit, w = hit.Size.X.Offset, h = hit.Size.Y.Offset })
		end
]==] },
{ [==[	add(R.close)
	add(R.contents)
]==], [==[	add(R.close)
	add(R.action) -- (r6d) 41 pt tall on an iPhone SE
	add(R.contents)
]==] },
{ [==[			hit.Visible = false
			mark(hit)
			hit.Parent = btn
]==], [==[			hit.Visible = false
			mark(hit)
			quietFx(hit) -- before it joins the screen: UiScreens' DescendantAdded then finds a quiet UiFx handle
			hit.Parent = btn
]==] }
}, 92981, 2488415785, 94119, 3773680538))
table.insert(out, apply(game.ServerStorage.Tests.Inventory["InventoryTabs.spec"], {
{ [==[			want("hits (5 tabs + X, CONTENTS, INSPECT, 3 chips, 2 plus)", count, 13)
]==], [==[			want("hits (5 tabs + X, the button, CONTENTS, INSPECT, 3 chips, 2 plus)", count, 14)
]==] },
{ [==[		it("the X closes (Back); every device lays out; Destroy cleans up", function()
]==], [==[		it("UiFx stands down on this screen's buttons: one ring, no tap area on top (2026-11-18 r6d)", function()
			local UiFxModule = StarterPlayer.StarterPlayerScripts.Client:FindFirstChild("UI")
			UiFxModule = if UiFxModule ~= nil then UiFxModule:FindFirstChild("UiFx") else nil
			local UiFx = if UiFxModule ~= nil then (require(UiFxModule :: ModuleScript) :: any) else nil
			local r = rig()
			open(r)
			local b = r.Binder
			local rec = b:_recOf(b:Inspect().Selected)
			if UiFx ~= nil and rec ~= nil then
				UiFx.Button(rec.inst) -- what UiScreens' DescendantAdded does once a card joins the screen
			end
			local sio = if rec ~= nil then rec.inst.SelectionImageObject else nil
			want("the card keeps the screen's empty selection box", sio ~= nil and sio.Name == "NoSelectionBox", true)
			local close = b.R.close
			if UiFx ~= nil then
				UiFx.Button(close)
			end
			want("the X keeps its empty selection box", close.SelectionImageObject ~= nil and close.SelectionImageObject.Name == "NoSelectionBox", true)
			want("no UiFx tap area on the X", close:FindFirstChild("UiFxHitArea"), nil)
			done(r)
		end)
		it("the X closes (Back); every device lays out; Destroy cleans up", function()
]==] }
}, 21152, 1639922300, 22280, 315393053))
return table.concat(out, "\n")
