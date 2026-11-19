-- Opens the room on `bundle` (TV-on): the card goes and the HUD comes while the screen is dark.
local function openRoom(bundle: BundleCatalog.Bundle?, index: number?, mode: string?): boolean
	local room = showroom
	local hud = hudBinder
	if room == nil or hud == nil or bundle == nil or roomOpen then
		return false
	end
	roomOpen = true
	roomBundle = bundle
	cardBundle = cardBundle or bundle
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	local start = math.clamp(index or 1, 1, math.max(1, #bundle.Items))
	hud:Open({ Bundle = bundle, Index = start, View = Showroom.OpenView, Kills = data.WeaponKills })
	hud:SetDevice(device)
	syncStore()
	apply(true)
	room:Open({
		BundleId = bundle.Id,
		Items = bundle.Items,
		Index = start,
		InkColor = inkColor(),
		ItemArea = function(): Showroom.Area?
			return hudItemArea(hud)
		end,
		OnCovered = function()
			-- dark: the card (and, the HUD being a menu screen, the lobby screen) leave; the HUD comes
			closeCard(false, true)
			UiScreens:SetDefaultSelection(Keys.UiScreens.GunPreviewScreen, nil)
			UiScreens:Show(Keys.UiScreens.GunPreviewScreen, { Transition = "None", Sound = false })
			-- no gamepad selection in the room: its own keys drive it (D-pad up is its View key, sunk by the room)
			local selected = GuiService.SelectedObject
			if selected ~= nil and not (giftPicker ~= nil and (giftPicker :: GiftPicker.Picker):IsOpen()) then
				GuiService.SelectedObject = nil
			end
			-- the HUD's intro starts as the slit opens (stream D: covered at 0.12 s, the reveal from 0.33 s)
			roomToken += 1
			local token = roomToken
			task.delay(HUD_INTRO_DELAY, function()
				if roomOpen and roomToken == token then
					hud:PlayIntro()
				end
			end)
		end,
		OnOpened = function()
			if roomOpen and (mode == "Shoulder" or mode == "Front" or mode == "Item") then
				room:SetView(mode)
			end
		end,
	})
	return true
end

-- The card can come back after the room when its lobby screen still shows and nothing else took over.
local function cardAllowed(): boolean
	local p = presented
	return p ~= nil and p.Lobby and p.Screen ~= nil and flow.Deploy == "Idle"
end

-- Closes the room (TV-off): the HUD goes and the lobby screen (and the card) come back while the screen is dark.
local function closeRoom(backToCard: boolean)
	local room = showroom
	if room == nil or not roomOpen then
		return
	end
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	room:SetFiring(false)
	if hudBinder ~= nil then
		hudBinder:PlayOutro()
	end
	room:Close({
		OnCovered = function()
			roomOpen = false
			roomBundle = nil
			UiScreens:Hide(Keys.UiScreens.GunPreviewScreen, { Transition = "None", Sound = false })
			local screen = shownScreen
			if screen ~= nil then
				UiScreens:Show(screen, { Transition = "None", Sound = false })
			end
			if backToCard and cardBundle ~= nil and cardAllowed() then
				openCard(cardBundle)
			end
			task.defer(apply, true)
		end,
		OnClosed = function()
			task.defer(apply, true)
		end,
	})
end
