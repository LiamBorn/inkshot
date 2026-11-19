"""Record of the 2026-11-08 Studio-only edits (no local copies of these three scripts were patched: Studio is the source).
Range, Input, LobbyController: exact (old, new) pairs as sent to multi_edit. patch1/2/3 cover the Weapons screen and Range.Hud."""
import json
R = {}
R['game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range'] = [
("\t------------------------------------------------------------------------------------------------\n\t-- Exit, reset\n\t------------------------------------------------------------------------------------------------\n",
 "(Added above it) -- (2026-11-08, FiringRangeUI) FAVORITE and EDIT block: favoriteOn, favoriteHold, itemKind(), pressFavorite(); see Studio"),
("hud:Show({ ... Price = price, })  hud:Bind({ Exit..., Buy = buy,", "Show gets Description/TypeLabel/CanFavorite/CanEdit/Favorite/Coins/Gems; Bind gets Favorite/Edit/Plus"),
("onAction", 'name == "Favorite" -> pressFavorite(); name == "Edit" -> self:Edit()'),
("pollOwned", "local isOwned, itemPrice, polled = readOwned(); SetCurrency + server-settled favourite"),
("open", "owned, price = readOwned(); favoriteOn from readOwned state; favoriteHold = 0"),
("self.Reset", "self.Edit added before it: hooks.Edit() then self:Exit()"),
]
R['...Showroom.Range.Input'] = [("Keys", "Favorite = F / DPadLeft, Edit = E / DPadRight; F and E removed from Block; key bar: B Back, F Favorite, E Edit, Alt Cursor (pad: D-Left, D-Right)")]
R['...LobbyController'] = [("tryHooks State", "Favorite, Gems"), ("tryHooks", "Favorite(on) -> RequestSetFavorite; Edit() -> binder:ShowSkins(first.ItemId)"), ("Weapons actions", "Favorite(itemId, on) -> RequestSetFavorite")]
json.dump(R, open('patch4_record.json', 'w'), indent=1)
print('ok')
