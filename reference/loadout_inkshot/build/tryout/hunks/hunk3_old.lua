		if shownScreen == Keys.UiScreens.InventoryScreen and LobbyController.InventoryCall("CloseCard") == true then
			return true
		end
		dispatch({ Kind = "Back" })
	elseif action == "TabPrev" or action == "TabNext" then
