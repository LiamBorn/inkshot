local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Binder")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Binder"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[		local entry = current()
		local skin: string? = nil
		if viewName == "Skins" then
			skin = if entry ~= nil then entry.SkinId else nil
		elseif item ~= nil then
			skin = wornOf(item.Id)
		end
		local slots = {}
		for i = 1, 3 do
			slots[i] = { Id = if slotShown[i] ~= nil then slotShown[i].Id else nil, Open = i == slot }
		end
		local focus: string? = nil
		local target = GuiService.SelectedObject
		if target ~= nil and target:IsDescendantOf(gui) then
			focus = target.Name
		end
		local runtime = 0
		for _, d in gui:GetDescendants() do
			if d:GetAttribute(RUNTIME) == true then
				runtime += 1
			end
		end
		return {
			Design = Binder.Design,
			Version = gui:GetAttribute("Version"),
			Mode = mode,
			Loadout = loadoutIndex,
			Slot = Model.Slots[slot],
			Header = textOf(P.HeaderLabel),
			View = viewName,
			Item = if item ~= nil then item.Id else nil,
			Skin = skin,
			Title = textOf(P.Name),
			Description = textOf(P.Description),
			Rows = rows,
			Selected = sel,
			Count = shownRows,
			Action = {
				State = if actionState ~= nil then actionState.State else nil,
				Text = textOf(P.ActionLabel),
				Inert = if actionState ~= nil then actionState.Inert else nil,
				Visible = P.Action.Visible,
			},
			Mastery = { Tier = textOf(P.Tier), Now = textOf(P.KillsNow), Goal = textOf(P.KillsGoal), Arc = arcV },
			Stats = stats,
			Slots = slots,
			Tabs = { Open = loadoutIndex, Looks = table.clone(tabLook) },
			Favorite = { Shown = P.Favorite.Visible, On = favLit },
			Toast = toastText,
			Soon = { Charms = P.CharmsSoon.Visible, Wraps = P.WrapsSoon.Visible },
			State = openState,
			Open = openState == "Shown" or openState == "Opening",
			Busy = m:busy(),
			Blur = blurSize,
			Scrim = N.Scrim.A,
			ScreenAlpha = screenAlpha,
			Status = {
				Region = textOf(P.StatusRegion),
				Ping = textOf(P.StatusPing),
				Fps = textOf(P.StatusFps),
				Version = textOf(P.StatusVersion),
			},
			Focus = focus,
			Scrolls = P.Rows.ScrollingEnabled,
			Coins = coins,
			Gems = gems,
			Runtime = runtime,
			Stage = safe(function()
				return stage:Inspect()
			end),
			UiFx = UiFx ~= nil,
			Ink = false,
		}
	end

	function self.Destroy(_self: any)
		if destroyed then
			return
		end
		destroyed = true
		for _, c in connections do
			c:Disconnect()
		end
		for _, w in wires do
			for _, c in w.Connections do
				pcall(function()
					c:Disconnect()
				end)
			end
			if w.Handle ~= nil and type(w.Handle.Destroy) == "function" then
				pcall(function()
					w.Handle:Destroy()
				end)
			end
		end
		m:clear()
		safe(function()
			stage:Destroy()
		end)
		for _, pic in slotPics do
			safe(function()
				pic:Destroy()
			end)
		end
		for _, r in rowPool do
			for _, pic in { r.ArtPic, r.SelPic } do
				if pic ~= nil then
					safe(function()
						pic:Destroy()
					end)
				end
			end
			r.Frame:Destroy()
		end
		table.clear(rowPool)
		-- the template as drawn: positions, sizes, turns, transparencies, properties, words
		for _, n in nodes do
			if not n.Fixed and n.Obj.Parent ~= nil then
				n.Obj.Position = n.AuthPos
				n.Obj.Size = n.AuthSize
				n.Obj.Rotation = n.BaseRot
				if n.Fader ~= nil then
					n.Fader:set(1)
				end
			end
		end
		layout:restore()
		for inst, props in originals do
			if inst.Parent ~= nil then
				for prop, value in props do
					pcall(function()
						(inst :: any)[prop] = value[1]
					end)
				end
			end
		end
		for label, text in texts do
			if label.Parent ~= nil and (label :: TextLabel).Text ~= text then
				(label :: TextLabel).Text = text
			end
		end
		local b = blur
		if b ~= nil then
			if b:GetAttribute(RUNTIME) == true then
				b:Destroy()
			else
				b.Size = 0
			end
		end
		for _, d in gui:GetDescendants() do
			if d:GetAttribute(RUNTIME) == true then
				d:Destroy()
			end
		end
	end

	------------------------------------------------------------------------------------------------
	-- first fill (the profile isn't here yet: the first Refresh fills again)
	------------------------------------------------------------------------------------------------
	mode = modeNow()
	lastViewport = P.Screen.AbsoluteSize
	relayout()
	paintStatus(nil, nil)
	setText(P.StatusRegion, "")
	fill()
	applyAll()
	return self
end

return table.freeze(Binder)
]====]
return "WL_Binder part 6/6: " .. #v.Value
