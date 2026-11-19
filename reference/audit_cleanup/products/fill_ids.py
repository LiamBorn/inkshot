#!/usr/bin/env python3
"""Join the created Developer Products (ids.tsv: Name, ProductId, Price, ManagedPricing) with products.tsv and write
the exact config values for the shop configs (owner: audit-server).

usage: python3 fill_ids.py            (reads ids.tsv + products.tsv in this folder)
Writes: products.tsv (ProductId column filled), fill_ids_plan.md (the Lua lines per config table), and exits non-zero
if any product is missing, duplicated, priced differently or has Managed pricing on.
"""
import csv, os, sys

here = os.path.dirname(os.path.abspath(__file__))
prod_rows = list(csv.reader(open(os.path.join(here, "products.tsv")), delimiter="\t"))
header, rows = prod_rows[0], prod_rows[1:]
ids = {}
problems = []
for r in list(csv.reader(open(os.path.join(here, "ids.tsv")), delimiter="\t"))[1:]:
    name, pid, price, managed = r[0], r[1], r[2], r[3].strip().lower()
    if name in ids:
        problems.append(f"duplicate product on Roblox: {name}")
    ids[name] = (int(pid), int(price), managed)

col_name, col_price, col_field = header.index("Product name"), header.index("Price (Robux)"), header.index("Config field")
tables = {"PACK_PRODUCT_IDS": [], "PACK_GIFT_PRODUCT_IDS": [], "DEAL_GIFT_PRODUCT_IDS": [], "DEAL_PRODUCT_IDS": [], "BundleCatalog": []}
out_rows = []
for r in rows:
    name, price, field = r[col_name], int(r[col_price]), r[col_field]
    got = ids.get(name)
    if got is None:
        problems.append(f"missing on Roblox: {name}")
        out_rows.append(r[:-1] + [""])
        continue
    pid, rprice, managed = got
    if rprice != price:
        problems.append(f"price differs: {name} Roblox {rprice} vs config {price}")
    if managed not in ("disabled", "false", "off"):
        problems.append(f"managed pricing on: {name}")
    out_rows.append(r[:-1] + [str(pid)])
    if field.startswith("ShopCatalog "):
        table, key = field[len("ShopCatalog "):].split(": ")
        tables[table].append((key, pid))
    else:
        tables["BundleCatalog"].append((field.split(".")[-1], pid))
extra = sorted(set(ids) - {r[col_name] for r in rows})
for n in extra:
    problems.append(f"on Roblox but not in the list: {n}")

with open(os.path.join(here, "products.tsv"), "w") as f:
    f.write("\t".join(header) + "\n")
    for r in out_rows:
        f.write("\t".join(r) + "\n")

lines = ["# Product ids to fill (from the Developer Products created 2026-11-13; fixed prices, Managed pricing off)", ""]
for table in ("PACK_PRODUCT_IDS", "PACK_GIFT_PRODUCT_IDS", "DEAL_GIFT_PRODUCT_IDS"):
    lines.append(f"## ShopCatalog `{table}` (replace each `= 0`)")
    lines.append("```lua")
    for key, pid in tables[table]:
        lines.append(f"\t{key} = {pid},")
    lines.append("```")
lines.append("## ShopCatalog `DEAL_PRODUCT_IDS` (today an empty table with an example comment: add these 48 lines)")
lines.append("```lua")
for key, pid in sorted(tables["DEAL_PRODUCT_IDS"]):
    lines.append(f"\t{key} = {pid},")
lines.append("```")
lines.append("## BundleCatalog `Bundles.TestBundle` (replace `ProductId = 0` and `GiftProductId = 0`)")
lines.append("```lua")
for key, pid in tables["BundleCatalog"]:
    lines.append(f"\t\t{key} = {pid},")
lines.append("```")
counts = {t: len(v) for t, v in tables.items()}
lines.append("")
lines.append(f"Counts: {counts} (expected PACK 10, PACK_GIFT 10, DEAL_GIFT 5, DEAL 48, Bundle 2 = 75)")
open(os.path.join(here, "fill_ids_plan.md"), "w").write("\n".join(lines) + "\n")
print(counts)
if problems:
    print("PROBLEMS:\n" + "\n".join(problems))
    sys.exit(1)
print("all 75 products match the list (names, prices, Managed pricing off)")
