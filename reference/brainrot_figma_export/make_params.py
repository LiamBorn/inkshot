"""params.json for the Brainrot HUD (Figma 1098:2767, InkShot page; a friend's game, not INKWAVE).
Every layer sits loose in one "HUD" group, so the HUD group is cut and the sections are rebuilt with `groups`:
ProgressBar (8 rainbow segments + avatar), TopButtons (Shop / Home / Sell), Announcement, SideMenu (Stats / Shop /
Index), Offers (2 gift offers), Wallet (Speed / Cash / FriendBoost), Boosts (4 clover timers).
The masked-gloss buttons are flattened (one Art picture each); their labels, icons and the alert dot are `move`d in so
they stay their own parts."""
import json

H = lambda n: "1098:%d" % n
P = {"root": H(2767), "tint": True, "skip": [H(2768)], "cut": [H(2787)],
     "rename": {}, "move": {}, "flatten": [], "groups": [], "buttons": []}
R, M = P["rename"], P["move"]

# progress bar: segments left to right, then the avatar on top
segs = [2814, 2816, 2817, 2815, 2818, 2811, 2812, 2813]
for k, n in enumerate(segs, 1):
    R[H(n)] = "Segment%d" % k
R[H(2819)] = "Avatar"
P["groups"].append({"name": "ProgressBar", "members": [H(n) for n in segs + [2819]]})

# top buttons (masked gloss art -> one picture; the label stays a text)
for btn, label, name in ((2820, 2850, "ShopBtn"), (2835, 2851, "HomeBtn"), (2907, 2922, "SellBtn")):
    R[H(btn)] = name
    R[H(label)] = "Label"
    M[H(label)] = H(btn)
    P["flatten"].append(H(btn))
P["groups"].append({"name": "TopButtons", "members": [H(2820), H(2835), H(2907)]})

# announcement strip
R[H(2808)] = "Banner"
R[H(2809)] = "Message"
P["groups"].append({"name": "Announcement", "members": [H(2808), H(2809)]})

# side menu: icon + label (+ alert on Shop) moved into each button so they stay separate parts
side = ((2873, "StatsBtn", [(2886, "Icon"), (2887, "Label")]),
        (2888, "ShopBtn", [(2901, "Icon"), (2902, "Label"), (2905, "Alert"), (2906, "Mark")]),
        (2860, "IndexBtn", [(2903, "Icon"), (2904, "Label")]))
for btn, name, parts in side:
    R[H(btn)] = name
    P["flatten"].append(H(btn))
    for n, part in parts:
        R[H(n)] = part
        M[H(n)] = H(btn)
P["groups"].append({"name": "SideMenu", "members": [H(2873), H(2888), H(2860)]})

# offers (gift products): rays, gift icon, item name, price, robux icon
offers = ((2788, 2789, 2790, 2791, 2792), (2793, 2794, 2795, 2796, 2797))
P["groups"].append({"name": "Offers", "members": [], "boxAlso": [H(n) for o in offers for n in o]})
for k, o in enumerate(offers, 1):
    for n, part in zip(o, ("Rays", "Icon", "ItemName", "Price", "RobuxIcon")):
        R[H(n)] = part
    P["groups"].append({"name": "Offer%d" % k, "parent": "Offers", "members": [H(n) for n in o]})

# wallet (bottom left): two amount rows + friend boost with its plus button
wallet = [2806, 2804, 2805, 2803, 2807, 2798, 2810]
P["groups"].append({"name": "Wallet", "members": [], "boxAlso": [H(n) for n in wallet]})
for name, icon, amount in (("Speed", 2806, 2804), ("Cash", 2805, 2803)):
    R[H(icon)] = "Icon"
    R[H(amount)] = "Amount"
    P["groups"].append({"name": name, "parent": "Wallet", "members": [H(icon), H(amount)]})
R[H(2807)] = "Label"
R[H(2798)] = "PlusBtn"
R[H(2799)] = "Face"
R[H(2802)] = "Shadow"
R[H(2810)] = "Plus"
M[H(2810)] = H(2798)
P["groups"].append({"name": "FriendBoost", "parent": "Wallet", "members": [H(2807), H(2798)], "boxAlso": [H(2810)]})

# boosts (bottom right): clover icon + timer, left to right
boosts = ((2855, 2859), (2854, 2858), (2853, 2857), (2852, 2856))
P["groups"].append({"name": "Boosts", "members": [], "boxAlso": [H(n) for b in boosts for n in b]})
for k, (icon, timer) in enumerate(boosts, 1):
    R[H(icon)] = "Icon"
    R[H(timer)] = "Timer"
    P["groups"].append({"name": "Boost%d" % k, "parent": "Boosts", "members": [H(icon), H(timer)]})

json.dump(P, open("params.json", "w"), indent=1)
print("params.json:", len(R), "renames,", len(M), "moves,", len(P["groups"]), "groups")
