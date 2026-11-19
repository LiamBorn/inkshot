-- Opens the room on `bundle` (TV-on): the card goes and the HUD comes while the screen is dark.
-- (2026-10-15, InkShot Loadout D13) `bundle` may be a try-out request (Showroom.tryOutBundle, the Weapons screen's
-- PREVIEW: one item, no bundle): no store, no card to come back to; the HUD's try-out mode buys the gun through buy(entry)
-- (the Weapons screen's path) and reads OWNED once the profile has it. Its state lives in the room (State.TryOut).
local function openRoom(bundle: BundleCatalog.Bundle?, index: number?, mode: string?): boolean
	local room = showroom
	local hud = hudBinder
	if room == nil or hud == nil or bundle == nil or roomOpen then
		return false
	end
	local tryOut = (bundle :: any).TryOut == true
	roomOpen = true
	roomBundle = if tryOut then nil else bundle
	cardBundle = if tryOut then cardBundle else cardBundle or bundle
	local picker = giftPicker
	if picker ~= nil and picker:IsOpen() then
		picker:Close()
	end
	local start = math.clamp(index or 1, 1, math.max(1, #bundle.Items))
	local first = bundle.Items[1]
	hud:Open({
		Bundle = bundle,
		Index = start,
		View = Showroom.OpenView,
		Kills = data.WeaponKills,
		TryOut = if tryOut and first ~= nil
			then {
				State = function(): GunPreviewScreen.TryOutState
					return {
						Ready = profileReady(),
						Owned = ProfileAdapter.owns(data, first.ItemId, nil),
						SkinOwned = ProfileAdapter.owns(data, first.ItemId, first.SkinId),
						Price = itemPrice(first.ItemId),
						Coins = data.Coins,
						Phase = if purchase.ItemId == first.ItemId then purchase.Phase else "Idle",
					}
				end,
				Buy = function()
					buy({ ItemId = first.ItemId, SkinId = LoadoutRules.DefaultSkin, Group = "ForSale", Owned = false, Price = itemPrice(first.ItemId) })
				end,
				Celebrate = function()
					room:Celebrate()
				end,
				Results = function(handler: (ok: boolean, text: string?, itemId: string?) -> ()): () -> ()
					local listening, connection = pcall(Net.Client.On, "Notify", function(payload: any)
						local info = if type(payload) == "table" and payload.Kind == "PurchaseResult" then payload.Data else nil
						if type(info) == "table" then
							local reason = if type(info.Reason) == "string" then info.Reason else nil
							handler(info.Ok == true, if reason ~= nil then PURCHASE_REASONS[reason] or reason else nil, if type(info.ItemId) == "string" then info.ItemId else nil)
						end
					end)
					return function()
						if listening and connection ~= nil then
							pcall(function()
								(connection :: any):Disconnect()
							end)
						end
					end
				end,
			}
			else nil,
	})
	hud:SetDevice(device)
	syncStore()
	apply(true)
	room:Open({
		BundleId = if tryOut then nil else bundle.Id,
		TryOut = tryOut,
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
	-- (2026-10-15) a try-out room goes back to the Weapons screen as it was (no open wipe), never to a bundle card
	local tryOut = room:GetState().TryOut == true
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
				UiScreens:Show(screen, {
					Transition = "None",
					Sound = false,
					Select = if tryOut and device == "Gamepad" then defaultFor(screen) else nil,
				})
			end
			if backToCard and not tryOut and cardBundle ~= nil and cardAllowed() then
				openCard(cardBundle)
			end
			task.defer(apply, true)
		end,
		OnClosed = function()
			task.defer(apply, true)
		end,
	})
end
