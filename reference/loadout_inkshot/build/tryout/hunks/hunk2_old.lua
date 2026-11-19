				Soon = soon,
				Back = function()
					dispatch({ Kind = "Back" })
				end,
			});
			(weaponsUi.Binder :: WeaponsScreen.Binder):SetInkColor(Common.LobbyInk)