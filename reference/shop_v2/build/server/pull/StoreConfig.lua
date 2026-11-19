--!strict
--[[
	StoreService/StoreConfig — the Robux store's server tunables (weapon showroom, 2026-10-08; PLAN §§9-10). The
	bundles themselves (products, sale windows, contents) are Shared/Config/BundleCatalog.

	Gift inboxes live in the PROFILE store (the WAVE_H one-DataStore rule, Tests/Data/SingleStore): the inbox of
	user <id> is the key InboxKeyPrefix .. <id> of InkwaveProfiles (Studio: InkwaveProfiles_Studio or the Studio
	mock, whichever DataService resolved), never a profile key ("Player_") nor the global exists key.
	Owner: weapon showroom stream B.
]]

export type Config = {
	InboxKeyPrefix: string,
	InboxFormat: number,
	MaxInboxEntries: number,
	InboxAttempts: number,
	InboxRetryDelay: number,
	PendingGiftSeconds: number,
	PromptTimeout: number,
	GiftReceiptWait: number,
	ReceiptLoadWait: number,
	LoadPoll: number,
	PriceRefresh: number,
	CatalogResendDelay: number,
	DayCheck: number, -- (Shop build)
	NameCacheSeconds: number,
	GiftReceiptPrefix: string,
	ViolationCategory: string,
}

local config: Config = {
	InboxKeyPrefix = "GiftInbox_",
	InboxFormat = 1,
	MaxInboxEntries = 50, -- an inbox this full refuses new gifts (the buyer keeps the token) until claimed
	InboxAttempts = 3, -- reads / writes of an inbox key, InboxRetryDelay * 2^(attempt-1) apart
	InboxRetryDelay = 1,
	PendingGiftSeconds = 600, -- a gift prompt's recipient is remembered this long (PendingGift.Expires)
	PromptTimeout = 60, -- an open purchase prompt blocks new requests at most this long
	GiftReceiptWait = 30, -- after a bought gift prompt, new requests wait this long for its receipt
	ReceiptLoadWait = 15, -- ProcessReceipt waits this long for the buyer's profile, then NotProcessedYet
	LoadPoll = 0.5,
	PriceRefresh = 600, -- seconds between GetProductInfo refreshes of the bundle prices
	CatalogResendDelay = 6, -- StoreCatalog is sent again this long after the profile loaded (late listeners)
	DayCheck = 15, -- (Shop build, 2026-11-04) seconds between looks at the UTC day (a new day re-sends every StoreCatalog)
	NameCacheSeconds = 600, -- user names looked up for gifts
	GiftReceiptPrefix = "gift:", -- a received gift's receipt id in the recipient's Receipts
	ViolationCategory = "Store.Request",
}

return table.freeze(config)
