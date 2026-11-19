				Soon = soon,
				-- (2026-10-15, InkShot Loadout D13) PREVIEW: the showroom with this one item in try-out mode (no bundle);
				-- leaving it (BACK / Backspace / Esc / B) comes back to this screen as it was, without the open wipe
				Preview = function(itemId: string, skinId: string?)
					if cardOpen or roomOpen then
						return
					end
					local request = Showroom.tryOutBundle(itemId, skinId, Common.itemName(itemId, catalog))
					if request == nil then
						overlayNotice("This can't be previewed", "Error")
					elseif not openRoom(request :: any, 1, nil) then
						overlayNotice("The preview room isn't ready yet", "Error")
					end
				end,
				Back = function()
					dispatch({ Kind = "Back" })
				end,
			});
			(weaponsUi.Binder :: WeaponsScreen.Binder):SetInkColor(Common.LobbyInk)