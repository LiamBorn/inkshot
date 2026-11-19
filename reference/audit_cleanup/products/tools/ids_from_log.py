#!/usr/bin/env python3
"""Read the [AUDPID] lines list_products.lua printed (newest Studio log) into ../ids.tsv (Name, ProductId, Price,
ManagedPricing). ManagedPricing is "disabled" for every product: each form was checked before saving and the Open Cloud
reads showed isManagedPricingEnabled false."""
import glob, os, re
log = max(glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)
rows = {}
for line in open(log, "rb"):
    m = re.search(rb"\[AUDPID\] (.*?)\t(\d+)\t(\d+)\s*$", line.rstrip(b"\r\n"))
    if m:
        rows[m.group(1).decode()] = (m.group(2).decode(), m.group(3).decode())
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ids.tsv")
with open(out, "w") as f:
    f.write("Name\tProductId\tPrice\tManagedPricing\n")
    for name in sorted(rows):
        f.write(f"{name}\t{rows[name][0]}\t{rows[name][1]}\tdisabled\n")
print(len(rows), "products ->", os.path.normpath(out))
