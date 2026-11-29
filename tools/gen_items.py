#!/usr/bin/env python3
"""Generate GiveMenu/Scripts/items.lua from the game's shop table (DT_Vendor_Old).

The game's AddItem console call takes a DT_Vendor_Old ROW name, which is not always the
item's own name (row "545x39_7N22" gives ID_545x39_BP). This reads the cooked table and
maps every row to its item definition, so the menu shows the right name and category.

Usage:
    python gen_items.py DT_Vendor_Old.uasset DT_Vendor_Old.uexp ../GiveMenu/Scripts/items.lua

Where to get the files: IRR-mod-merger keeps its merged copy (base game + your mod rows) in
    <game>/irr-mod-merger-temp/pack_all/Test_C/Content/Blueprints/InventorySystem/Vendor/
or extract /Game/Blueprints/InventorySystem/Vendor/DT_Vendor_Old from the game paks with FModel.
"""
import re
import struct
import sys

IMPORT_SIZE = 32  # ClassPackage(8) ClassName(8) Outer(4) ObjectName(8) bImportOptional(4)


def read_name_map(b):
    """The name map is a run of [int32 len][ascii + NUL][uint32 hash]; take the longest run."""
    def walk(off):
        out = []
        while off + 4 <= len(b):
            n = struct.unpack_from("<i", b, off)[0]
            if n <= 0 or n > 1024:
                break
            s = b[off + 4:off + 4 + n]
            if len(s) != n or s[-1] != 0 or any(c < 32 or c > 126 for c in s[:-1]):
                break
            out.append(s[:-1].decode())
            off += 4 + n + 4
        return out
    best = []
    for m in re.finditer(rb"[\x02-\x7f]\x00\x00\x00[ -~]", b):
        r = walk(m.start())
        if len(r) > len(best):
            best = r
    return best


def read_imports(b, names):
    N = len(names)

    def rec(o):
        return struct.unpack_from("<iiiiiiii", b, o)  # cp, cpn, cn, cnn, outer, on, onn, opt

    def ok(o):
        if o < 0 or o + IMPORT_SIZE > len(b):
            return False
        cp, cpn, cn, cnn, outer, on, onn, opt = rec(o)
        return (0 <= cp < N and 0 <= cn < N and 0 <= on < N and cpn == 0 and cnn == 0
                and opt in (0, 1) and names[cp].startswith("/Script"))

    first = None
    for off in range(0, len(b) - 8):
        v, num = struct.unpack_from("<ii", b, off)
        if 0 <= v < N and names[v].startswith("ID_") and num == 0 and ok(off - 20):
            first = off - 20
            break
    if first is None:
        sys.exit("import table not found")
    s = first
    while ok(s - IMPORT_SIZE):
        s -= IMPORT_SIZE
    imps, o = [], s
    while ok(o):
        cp, cpn, cn, cnn, outer, on, onn, opt = rec(o)
        imps.append((names[cn], outer, names[on]))
        o += IMPORT_SIZE
    return imps


CALIBERS = [("545x39", "5.45x39"), ("556x45", "5.56x45"), ("762x39", "7.62x39"), ("762x51", "7.62x51"),
            ("762x54_R", "7.62x54R"), ("57x28", "5.7x28"), ("45ACP", ".45 ACP"), ("12x70", "12/70")]


def pretty(leaf):
    for p in ("ID_", "DA_"):
        if leaf.startswith(p):
            leaf = leaf[3:]
    leaf = re.sub(r"_Default$", "", leaf)
    for a, z in CALIBERS:
        if leaf.startswith(a):
            leaf = z + leaf[len(a):]
    leaf = leaf.replace("_", " ")
    leaf = re.sub(r"(?<=[a-z])(?=[A-Z][a-z])", " ", leaf)  # CamelCase -> Camel Case
    return re.sub(r"\s+", " ", leaf).strip()


GEAR = {"ArmoredRig", "Backpack", "Helmet", "NightVision", "PlateCarrier", "UnarmoredRig"}


def category(path):
    if "/Presets/Items/Weapons/" in path:
        return "Weapons"
    m = re.search(r"/Items/([^/]+)/([^/]+)", path)
    if not m:
        return "Other"
    top, sub = m.groups()
    if top == "Weapons":
        return "Weapons"
    if top == "Ammunition":
        return "Ammo"
    if top == "Attachments":
        return {"Mag": "Magazines", "Sight": "Sights"}.get(sub, "Attachments")
    if top == "Gear":
        return "Gear"
    if top == "Medical":
        return "Medical"
    if top == "Provisions":
        return "Food & Drink"
    if top in ("Grenades", "Melee"):
        return "Grenades & Melee"
    if top in ("Keys", "Quest"):
        return "Keys & Quest"
    if top == "Barter":
        return "Barter"
    if top in ("Containers", "Money"):
        return "Money & Cases"
    return "Other"


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    b = open(sys.argv[1], "rb").read()
    e = open(sys.argv[2], "rb").read()
    names = read_name_map(b)
    imps = read_imports(b, names)
    defs = {}
    for i, (cls, outer, obj) in enumerate(imps):
        if cls in ("IRRItemDefinition", "IRRItemPreset") and outer < 0:
            pkg = imps[-outer - 1][2]
            defs[-(i + 1)] = (pkg + "." + obj, obj)
    rowc = {i for i, s in enumerate(names) if not s.startswith(("/", "ID_", "DA_")) and "." not in s}
    rows, order = {}, []
    for off in range(0, len(e) - 4):
        r = struct.unpack_from("<i", e, off)[0]
        if r not in defs:
            continue
        for back in range(12, 24):  # the row's FName sits 16-20 bytes before its first object reference
            p = off - back
            if p < 0:
                continue
            v, z = struct.unpack_from("<ii", e, p)
            if v in rowc and z == 0:
                row = names[v]
                path, obj = defs[r]
                ent = rows.setdefault(row, {"row": row})
                ent["def" if obj.startswith("ID_") else "preset"] = path
                if row not in order:
                    order.append(row)
                break
    items = []
    for row in order:
        x = rows[row]
        path = x.get("def") or x.get("preset")
        leaf = path.rsplit(".", 1)[1]
        items.append((category(path), pretty(leaf), row, path))
    items.sort(key=lambda t: (t[0], t[1].lower()))
    with open(sys.argv[3], "w", encoding="utf-8", newline="\n") as f:
        f.write("-- generated by tools/gen_items.py from DT_Vendor_Old. Do not edit by hand.\n")
        f.write("-- r = AddItem row name, n = display name, c = category, d = item definition (checked in game before giving)\n")
        f.write("return {\n")
        for c, n, r, d in items:
            f.write("    { r = %s, n = %s, c = %s, d = %s },\n" % tuple('"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"' for s in (r, n, c, d)))
        f.write("}\n")
    print("%d items written" % len(items), file=sys.stderr)


if __name__ == "__main__":
    main()
