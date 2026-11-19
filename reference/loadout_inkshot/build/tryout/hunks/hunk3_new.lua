		if shownScreen == Keys.UiScreens.InventoryScreen and LobbyController.InventoryCall("CloseCard") == true then
			return true
		end
		-- (2026-10-15, InkShot Loadout) Esc / B on the Weapons screen goes back inside it first (the V2 binder's
		-- HandleBack: list -> Home, skins -> weapons, a focused search -> cleared; true = handled); V1 has none. Contained
		-- like every Weapons binder call: a failing HandleBack falls through to the screen's Back.
		local weaponsBinder = weaponsUi.Binder :: any
		if shownScreen == Keys.UiScreens.WeaponsScreen and weaponsBinder ~= nil and weaponsBinder.HandleBack ~= nil then
			local ok, handled = pcall(weaponsBinder.HandleBack, weaponsBinder)
			if ok and handled == true then
				return true
			end
		end
		dispatch({ Kind = "Back" })
	elseif action == "TabPrev" or action == "TabNext" then
