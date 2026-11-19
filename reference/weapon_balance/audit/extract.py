#!/usr/bin/env python3
"""
extract.py - read the live balance numbers straight out of the game's config modules (no hand copying).

  python3 audit/extract.py            -> audit/current.json

Sources: ../source/*.lua (byte-identical to the live WIP place on 2026-11-03, checksums in audit/CHECKSUMS.md).
A tiny Lua-table reader: tables, numbers, strings, booleans, simple arithmetic (1 / 60), math.huge; anything else
(Enum..., Color3..., function bodies, type casts) is kept as its source text or skipped.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "source")


def strip_comments(text):
    out = []
    i, n = 0, len(text)
    while i < n:
        if text.startswith("--[[", i) or text.startswith("--[=[", i):
            close = "]]" if text.startswith("--[[", i) else "]=]"
            j = text.find(close, i)
            i = n if j < 0 else j + len(close)
            continue
        if text.startswith("--", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
            continue
        if text[i] in "\"'":
            q = text[i]
            j = i + 1
            while j < n and text[j] != q:
                if text[j] == "\\":
                    j += 1
                j += 1
            out.append(text[i:j + 1])
            i = j + 1
            continue
        out.append(text[i])
        i += 1
    return "".join(out)


TOKEN = re.compile(r"""
    (?P<ws>\s+)
  | (?P<num>\d+\.\d*(?:[eE][-+]?\d+)?|\d*\.\d+(?:[eE][-+]?\d+)?|\d+(?:[eE][-+]?\d+)?)
  | (?P<str>"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')
  | (?P<name>[A-Za-z_][A-Za-z_0-9]*)
  | (?P<op>::|\.\.|==|~=|<=|>=|[{}()\[\],=+\-*/^%.:;<>#|?&])
""", re.X)


def tokenize(text):
    toks = []
    for m in TOKEN.finditer(text):
        kind = m.lastgroup
        if kind == "ws":
            continue
        toks.append((kind, m.group(kind)))
    return toks


class Parser:
    def __init__(self, toks):
        self.t = toks
        self.i = 0

    def peek(self, k=0):
        j = self.i + k
        return self.t[j] if j < len(self.t) else (None, None)

    def take(self):
        tok = self.t[self.i]
        self.i += 1
        return tok

    def expect(self, val):
        kind, v = self.take()
        if v != val:
            raise SyntaxError(f"expected {val!r}, got {v!r} at token {self.i}")

    def skip_type(self):
        # after '::' skip a type expression until ',' or '}' or ')' at depth 0
        depth = 0
        while True:
            kind, v = self.peek()
            if v is None:
                return
            if depth == 0 and v in (",", "}", ")", ";"):
                return
            if v in ("{", "(", "["):
                depth += 1
            elif v in ("}", ")", "]"):
                depth -= 1
            self.take()

    def skip_function(self):
        # 'function' already peeked: skip to its matching 'end'
        depth = 0
        while True:
            kind, v = self.take()
            if kind == "name" and v in ("function", "do", "then") and not (v == "then" and False):
                if v == "function" or v == "do":
                    depth += 1
                elif v == "then":
                    depth += 1
            elif kind == "name" and v == "end":
                depth -= 1
                if depth == 0:
                    return "<function>"
            elif kind == "name" and v in ("elseif",):
                depth -= 1  # 'elseif ... then' adds one again

    def table(self):
        self.expect("{")
        arr, obj = [], {}
        while True:
            kind, v = self.peek()
            if v == "}":
                self.take()
                break
            if kind == "name" and self.peek(1)[1] == "=":
                key = self.take()[1]
                self.take()
                obj[key] = self.expr()
            elif v == "[":
                self.take()
                key = self.expr()
                self.expect("]")
                self.expect("=")
                obj[str(key)] = self.expr()
            else:
                arr.append(self.expr())
            kind, v = self.peek()
            if v == "::":
                self.take()
                self.skip_type()
                kind, v = self.peek()
            if v in (",", ";"):
                self.take()
        if obj and arr:
            obj["__array"] = arr
            return obj
        return obj if obj or not arr else arr

    def atom(self):
        kind, v = self.peek()
        if v == "{":
            return self.table()
        if v == "(":
            self.take()
            val = self.expr()
            self.expect(")")
            return val
        if v == "-":
            self.take()
            val = self.atom()
            return -val if isinstance(val, (int, float)) else f"-{val}"
        if kind == "num":
            self.take()
            f = float(v)
            return int(f) if f.is_integer() and "." not in v and "e" not in v.lower() else f
        if kind == "str":
            self.take()
            return bytes(v[1:-1], "utf-8").decode("unicode_escape")
        if kind == "name":
            if v == "true":
                self.take(); return True
            if v == "false":
                self.take(); return False
            if v == "nil":
                self.take(); return None
            if v == "function":
                return self.skip_function()
            # dotted name, maybe a call
            name = self.take()[1]
            while self.peek()[1] in (".", ":") and self.peek(1)[0] == "name":
                self.take()
                name += "." + self.take()[1]
            if name == "math.huge":
                return float("inf")
            if self.peek()[1] == "(":
                depth = 0
                args = ""
                while True:
                    kind2, v2 = self.take()
                    if v2 == "(":
                        depth += 1
                    elif v2 == ")":
                        depth -= 1
                    args += v2
                    if depth == 0:
                        break
                return f"{name}{args}"
            return name
        raise SyntaxError(f"unexpected {v!r} at token {self.i}")

    def expr(self):
        left = self.atom()
        while True:
            kind, v = self.peek()
            if v in ("+", "-", "*", "/") and isinstance(left, (int, float)):
                self.take()
                right = self.atom()
                if not isinstance(right, (int, float)):
                    return f"{left}{v}{right}"
                left = {"+": left + right, "-": left - right, "*": left * right, "/": left / right}[v]
            elif v == "::":
                self.take()
                self.skip_type()
            else:
                return left


def first_table_after(text, anchor_regex):
    """Parse the first `{...}` table that follows the anchor."""
    clean = strip_comments(text)
    m = re.search(anchor_regex, clean)
    if not m:
        raise LookupError(anchor_regex)
    inside = clean.rfind("{", m.start(), m.end())
    start = inside if inside >= 0 and clean[m.start():m.end()].rstrip().endswith("{") else clean.index("{", m.end())
    p = Parser(tokenize(clean[start:]))
    return p.table()


def read(name):
    with open(os.path.join(SRC, name + ".lua"), encoding="utf-8") as f:
        return f.read()


def passives(text):
    out = {}
    unlocks = re.search(r"Unlocks\s*=\s*\{([^}]*)\}", text).group(1)
    out["Unlocks"] = [int(x) for x in re.findall(r"\d+", unlocks)]
    out["Slots"] = int(re.search(r"\bSlots\s*=\s*(\d+)", text).group(1))
    out["EffectsEnabled"] = re.search(r"EffectsEnabled\s*=\s*(true|false)", text).group(1) == "true"
    weapons = {}
    block = text[text.index("Weapons = {"):]
    current = None
    for line in block.splitlines():
        m = re.match(r"\s*(Ink\w+)\s*=\s*\{\s*$", line)
        if m:
            current = m.group(1)
            weapons[current] = []
            continue
        m = re.match(r'\s*p\("(\w+)",\s*"([^"]+)",\s*"(\w+)",\s*"([^"]+)",\s*"([^"]+)",\s*\{(.*)\}\),?\s*$', line)
        if m and current:
            mods = [
                {"Path": a, "Op": b, "Value": float(c) if "." in c else int(c)}
                for a, b, c in re.findall(r'mod\("([\w.]+)",\s*"([*+])",\s*([-\d.]+)\)', m.group(6))
            ]
            weapons[current].append({
                "Id": m.group(1), "Name": m.group(2), "Icon": m.group(3),
                "Text": m.group(4), "Detail": m.group(5), "Mods": mods,
            })
    out["Weapons"] = weapons
    return out


def catalog(text):
    arsenal = first_table_after(text, r"local ARSENAL\b[^=]*=\s*\{")
    rarity = first_table_after(text, r"local RARITY\b[^=]*=\s*\{")
    unlock = {}
    for m in re.finditer(r'weapon\("(\w+)",\s*"([^"]+)",\s*"(\w+)",\s*"(\w+)",\s*(\d+),\s*(\d+)\)', text):
        unlock[m.group(1)] = {"DisplayName": m.group(2), "Archetype": m.group(3), "SpecialId": m.group(4),
                              "UnlockLevel": int(m.group(5)), "SortOrder": int(m.group(6))}
    gear = {}
    for m in re.finditer(r'gear\("(\w+)",\s*"(\w+)",\s*"([^"]+)",\s*(\d+)\)', text):
        gear[m.group(1)] = {"Kind": m.group(2), "DisplayName": m.group(3), "SortOrder": int(m.group(4))}
    return {"Arsenal": arsenal, "Rarity": rarity, "Weapons": unlock, "Gear": gear}


def main():
    cur = {}
    cur["WeaponConfig"] = first_table_after(read("WeaponConfig"), r"deepFreeze\(\{")
    cur["SubWeaponConfig"] = first_table_after(read("SubWeaponConfig"), r"deepFreeze\(\{")
    cur["SpecialConfig"] = first_table_after(read("SpecialConfig"), r"deepFreeze\(\{")
    cur["PlayerConfig"] = first_table_after(read("PlayerConfig"), r"deepFreeze\(\{")
    cur["MeleeConfig"] = first_table_after(read("MeleeConfig"), r"local MeleeConfig: Config = \{")
    cur["SlideConfig"] = first_table_after(read("SlideConfig"), r"local config: SlideConfig = \{")
    cur["GunGameConfig"] = first_table_after(read("GunGameConfig"), r"local config: GunGameConfig = \{")
    cur["PassiveConfig"] = passives(read("PassiveConfig"))
    cur["ItemCatalog"] = catalog(read("ItemCatalog"))
    bot = read("BotConfig")
    cur["BotConfig"] = {
        "Difficulties": first_table_after(bot, r"\bDifficulties = \{"),
        "FillWeapons": first_table_after(bot, r"Weapons = (?=\{ \"InkAK\")"),
        "SemiAutoClick": float(re.search(r"SemiAutoClick = ([\d.]+)", bot).group(1)),
    }
    prog = read("ProgressionConfig")
    cur["Currency"] = first_table_after(prog, r"local CURRENCY: CurrencyRates = \{")
    cur["Xp"] = first_table_after(prog, r"local XP: XpRates = \{")
    cur["Arsenal.TopUpDelay"] = 0.5  # hard-coded in Shared.Weapons.Arsenal (Arsenal.TopUpDelay = 0.5)
    out = os.path.join(HERE, "current.json")

    def clean(o):
        if isinstance(o, float) and o == float("inf"):
            return "math.huge"
        if isinstance(o, dict):
            return {k: clean(v) for k, v in o.items()}
        if isinstance(o, list):
            return [clean(v) for v in o]
        return o

    with open(out, "w", encoding="utf-8") as f:
        json.dump(clean(cur), f, indent=1, sort_keys=False)
    w = cur["WeaponConfig"]["Weapons"]
    print("weapons:", ", ".join(w.keys()))
    print("subs:", ", ".join(cur["SubWeaponConfig"]["Subs"].keys()))
    print("specials:", ", ".join(cur["SpecialConfig"]["Specials"].keys()))
    print("passives:", sum(len(v) for v in cur["PassiveConfig"]["Weapons"].values()))
    print("wrote", out)


if __name__ == "__main__":
    sys.exit(main())
