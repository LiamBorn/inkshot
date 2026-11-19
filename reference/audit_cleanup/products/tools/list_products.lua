-- Lead (11-13): print every Developer Product of this experience to the Studio log ([AUDPID] Name<TAB>ProductId<TAB>Price),
-- read back by ids_from_log.py. Read-only (MarketplaceService:GetDeveloperProductsAsync).
local MPS = game:GetService("MarketplaceService")
local pages = MPS:GetDeveloperProductsAsync()
local n, shown = 0, false
while true do
	for _, item in pages:GetCurrentPage() do
		if not shown then
			local ks = {}
			for k, v in item do
				table.insert(ks, tostring(k) .. "=" .. tostring(v))
			end
			table.sort(ks)
			print("[AUDPIDK] " .. table.concat(ks, " | "))
			shown = true
		end
		n += 1
		print(string.format("[AUDPID] %s\t%s\t%s", tostring(item.Name), tostring(item.ProductId), tostring(item.PriceInRobux)))
	end
	if pages.IsFinished then
		break
	end
	pages:AdvanceToNextPageAsync()
end
return n
