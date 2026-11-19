import json, sys
def fmt(items, out):
    for e in items:
        p = e["path"]
        depth = p.count(".")
        s = "  "*depth + p.split(".")[-1] + f' [{e["class"]}]'
        if "rect" in e:
            x,y,w,h = e["rect"]; s += f' {x:.0f},{y:.0f} {w:.0f}x{h:.0f} z{e["z"]}'
            if not e["vis"]: s += " HIDDEN"
            if e.get("rot"): s += f' rot{e["rot"]:.1f}'
            if e["bgT"] < 1: s += f' bg{e.get("bg")}@{e["bgT"]:.2f}'
            if e.get("image"): s += f' img={e["image"].replace("rbxassetid://","")} col{e["imgColor"]} t{e["imgT"]:.2f} {e["scaleType"]}'
            if e.get("text") is not None: s += f' "{e["text"]}" {e["font"].split("/")[-1]} {e["textColor"]} sz{e["textSize"]}{" scaled" if e["textScaled"] else ""} {e["xAlign"]} tT{e["textT"]}'
            if e.get("viewport"): s += " VIEWPORT"
            if e.get("groupT") is not None: s += f' groupT{e["groupT"]}'
        elif e["class"] == "UIStroke": s += f' thick{e["thick"]:.2f} {e["color"]} t{e["t"]} {e.get("strokePos","")} {e["mode"]}'
        elif e["class"] == "UIGradient": s += f' {e["colors"]} rot{e["grot"]} T{e["transp"]} en{e["enabled"]}'
        elif e["class"] == "UICorner": s += f' {e["radius"]}'
        elif e["class"] == "UIScale": s += f' {e["scale"]}'
        elif e["class"] == "UIAspectRatioConstraint": s += f' {e["ratio"]:.3f} {e["atype"]}'
        elif e["class"] == "UIShadow": s += f' {e.get("shadow")}'
        a = {k: v for k, v in (e.get("attrs") or {}).items() if k not in ("DX","DY","DW","DH","FitLine")}
        if a: s += f' @{a}'
        out.write(s + "\n")
for name in sys.argv[1:]:
    d = json.load(open(f"inventory/{name}.json"))
    with open(f"inventory/{name}.tree.txt", "w") as out:
        out.write(f'{d["screen"]} insets={d["insets"]} ignoreGuiInset={d["ignoreGuiInset"]}\n')
        fmt(d["items"], out)
    print(name, sum(1 for _ in open(f"inventory/{name}.tree.txt")))
