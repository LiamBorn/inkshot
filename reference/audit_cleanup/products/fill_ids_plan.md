# Product ids to fill (from the Developer Products created 2026-11-13; fixed prices, Managed pricing off)

## ShopCatalog `PACK_PRODUCT_IDS` (replace each `= 0`)
```lua
	Gems500 = 3730871956,
	Gems1200 = 3730872071,
	Gems3000 = 3730872128,
	Gems6500 = 3730872159,
	Gems15000 = 3730872374,
	Coins5000 = 3730872437,
	Coins12000 = 3730872478,
	Coins30000 = 3730872521,
	Coins65000 = 3730872568,
	Coins150000 = 3730872630,
```
## ShopCatalog `PACK_GIFT_PRODUCT_IDS` (replace each `= 0`)
```lua
	Gems500 = 3730872689,
	Gems1200 = 3730872752,
	Gems3000 = 3730872847,
	Gems6500 = 3730872877,
	Gems15000 = 3730872924,
	Coins5000 = 3730872960,
	Coins12000 = 3730872996,
	Coins30000 = 3730873027,
	Coins65000 = 3730873080,
	Coins150000 = 3730873124,
```
## ShopCatalog `DEAL_GIFT_PRODUCT_IDS` (replace each `= 0`)
```lua
	Common = 3730873164,
	Uncommon = 3730873223,
	Rare = 3730873275,
	Epic = 3730873315,
	Legendary = 3730873375,
```
## ShopCatalog `DEAL_PRODUCT_IDS` (today an empty table with an example comment: add these 48 lines)
```lua
	InkAK_ButtonBlue = 3730873486,
	InkAK_Chalk = 3730873518,
	InkAK_CometGrey = 3730873578,
	InkAK_DripStripes = 3730874613,
	InkAK_EventHorizon = 3730876795,
	InkAK_HiScore = 3730876857,
	InkAK_KoiPond = 3730876969,
	InkAK_Meteorite = 3730875421,
	InkAK_PixelCamo = 3730874686,
	InkAK_RicePaper = 3730873637,
	InkAK_TidePool = 3730876045,
	InkAK_Wildstyle = 3730877044,
	InkBurstRifle_BrickRed = 3730873720,
	InkBurstRifle_CherryBlossom = 3730874813,
	InkBurstRifle_DragonGate = 3730877150,
	InkBurstRifle_Overclock = 3730877304,
	InkBurstRifle_Scanline = 3730874939,
	InkBurstRifle_Starfield = 3730874987,
	InkBurstRifle_ThrowUp = 3730876466,
	InkPistol_Aurora = 3730875046,
	InkPistol_CabinetBlack = 3730873775,
	InkPistol_HoloChip = 3730875869,
	InkPistol_MoonDust = 3730873864,
	InkPistol_PaperLantern = 3730875099,
	InkPistol_PrimerGrey = 3730873956,
	InkPistol_RiverStone = 3730874033,
	InkPistol_Stencil = 3730875150,
	InkPistol_Supernova = 3730876567,
	InkRPG_GridRunner = 3730875209,
	InkRPG_HazardTape = 3730876190,
	InkRPG_InkWash = 3730874102,
	InkRPG_Satellite = 3730874155,
	InkShotgun_Bamboo = 3730874189,
	InkShotgun_BubbleLetters = 3730876236,
	InkShotgun_GildedComet = 3730876301,
	InkShotgun_JoystickRed = 3730874228,
	InkShotgun_Lotus = 3730876353,
	InkShotgun_NeonTube = 3730876409,
	InkShotgun_NightSky = 3730874270,
	InkShotgun_TrafficCone = 3730874345,
	InkSniper_CheckerTag = 3730875264,
	InkSniper_GoldenCarp = 3730876653,
	InkSniper_Masterpiece = 3730877402,
	InkSniper_Nebula = 3730877500,
	InkSniper_OrbitRings = 3730875321,
	InkSniper_Synthwave = 3730876721,
	InkSniper_Tide = 3730875359,
	InkSniper_TokenGold = 3730874535,
```
## BundleCatalog `Bundles.TestBundle` (replace `ProductId = 0` and `GiftProductId = 0`)
```lua
		ProductId = 3730873410,
		GiftProductId = 3730873447,
```

Counts: {'PACK_PRODUCT_IDS': 10, 'PACK_GIFT_PRODUCT_IDS': 10, 'DEAL_GIFT_PRODUCT_IDS': 5, 'DEAL_PRODUCT_IDS': 48, 'BundleCatalog': 2} (expected PACK 10, PACK_GIFT 10, DEAL_GIFT 5, DEAL 48, Bundle 2 = 75)
