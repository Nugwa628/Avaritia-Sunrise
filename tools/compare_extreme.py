"""Compares every extreme (9x9) recipe the Java mod registers with data/avaritia/recipe/extreme/*.json.

Run: python -I tools/compare_extreme.py      (stdlib only; exit 1 on any difference)

The Java side is read from the source, not from tools/make_content.py's tables, so the generator is checked too:
- `Grinder.artsAndCrafts` (ExtremeCraftingManager.addRecipe / addExtremeShapedOreRecipe / addShapelessOreRecipe,
  and the `catalyst.getInput().add(...)` lines under `if (Config.x && !OreDictionary.getOres(...).isEmpty())`);
- `Mincer.countThoseCalories` (the boring-food recipes read as written; the other branch is built from the ore
  dictionary at run time, so it is rebuilt here from the Java's own lists and formulas for a plain 26.3 install);
- the compat modules (Compat, Botania, Blood Magic, Thaumcraft, Tinkers' Construct) only counted: those mods have no
  Sunrise counterpart, so their recipes are out of this port's scope.

The 1.7 -> 26.3 id mapping: Avaritia's own ids from MAPPING.md (Java field -> registered name from LudicrousItems /
LudicrousBlocks, then name + meta -> id), vanilla's from the tables below. The conditions: `Config.craftingOnly`'s
early return, `Config.endStone`, `Config.boringFood` and the catalyst's per-material switches are compared with the
files' `neoforge:conditions` / `only_if_tag_has_members`, and the switches with the Rust's `material_enabled`.
"""

import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JAVA = os.path.join(HERE, "ref", "Avaritia", "src", "main", "java", "fox", "spiteful", "avaritia")
ID = "avaritia"

# Vanilla 1.7.10 `Items.x` / `Blocks.x` (and a meta, where it matters) -> 26.3.
VANILLA = {
    ("Blocks.iron_block", 0): "minecraft:iron_block", ("Blocks.quartz_block", 0): "minecraft:quartz_block",
    ("Blocks.redstone_block", 0): "minecraft:redstone_block", ("Blocks.emerald_block", 0): "minecraft:emerald_block",
    ("Blocks.end_stone", 0): "minecraft:end_stone", ("Blocks.hopper", 0): "minecraft:hopper",
    ("Blocks.wool", 0): "minecraft:white_wool", ("Blocks.pumpkin", 0): "minecraft:pumpkin",
    ("Blocks.cactus", 0): "minecraft:cactus", ("Blocks.red_mushroom", 0): "minecraft:red_mushroom",
    ("Blocks.brown_mushroom", 0): "minecraft:brown_mushroom",
    ("Items.stick", 0): "minecraft:stick", ("Items.blaze_powder", 0): "minecraft:blaze_powder",
    ("Items.bone", 0): "minecraft:bone", ("Items.nether_star", 0): "minecraft:nether_star",
    ("Items.ender_pearl", 0): "minecraft:ender_pearl", ("Items.iron_ingot", 0): "minecraft:iron_ingot",
    ("Items.wheat", 0): "minecraft:wheat", ("Items.carrot", 0): "minecraft:carrot",
    ("Items.potato", 0): "minecraft:potato", ("Items.apple", 0): "minecraft:apple",
    ("Items.melon", 0): "minecraft:melon_slice",  # the slice; the block is Blocks.melon_block
    ("Items.beef", 0): "minecraft:beef", ("Items.chicken", 0): "minecraft:chicken",
    ("Items.porkchop", 0): "minecraft:porkchop",
    ("Items.fish", 0): "minecraft:cod",  # 1.7's raw fish, meta 0
}
ENCHANTMENTS = {"fortune": "minecraft:fortune"}
# Ore dictionary names -> the tag 26.3 has for them.
ORE_TAGS = {
    "logWood": "minecraft:logs",
    "blockCopper": "c:storage_blocks/copper", "blockTin": "c:storage_blocks/tin",
    "blockLead": "c:storage_blocks/lead", "blockSilver": "c:storage_blocks/silver",
    "blockNickel": "c:storage_blocks/nickel", "blockEnderium": "c:storage_blocks/enderium",
    "blockSteel": "c:storage_blocks/steel", "ingotTartarite": "c:ingots/tartarite",
    "blockIronCompressed": "c:storage_blocks/compressed_iron", "blockDarkSteel": "c:storage_blocks/dark_steel",
    # Mincer's sacred crops (cropCherry has no 26.3 item or tag: left out, reported).
    "cropWheat": "c:crops/wheat", "cropCarrot": "c:crops/carrot", "cropPotato": "c:crops/potato",
    "cropApple": "c:crops/apple", "cropMelon": "c:crops/melon", "cropPumpkin": "c:crops/pumpkin",
    "cropCactus": "c:crops/cactus", "cropMushroomRed": "c:crops/red_mushroom",
    "cropMushroomBrown": "c:crops/brown_mushroom",
}
NO_26_3 = {"cropCherry"}


class Problems:
    def __init__(self):
        self.errors = []
        self.notes = []

    def error(self, msg):
        self.errors.append(msg)

    def note(self, msg):
        self.notes.append(msg)


P = Problems()


def read(*parts):
    with open(os.path.join(JAVA, *parts), encoding="utf-8") as f:
        return f.read()


# ------------------------------------------------------------------------------------------------------ the ids
def avaritia_ids():
    """MAPPING.md: (1.7 registered name, meta) -> 26.3 id."""
    ids = {}
    with open(os.path.join(HERE, "MAPPING.md"), encoding="utf-8") as f:
        for line in f:
            m = re.match(r"\| `Avaritia:(\w+)` \| (\d+) \| `(avaritia:\w+)` \|", line)
            if m:
                ids[(m.group(1), int(m.group(2)))] = m.group(3)
    return ids


def java_fields():
    """`LudicrousItems.x` / `LudicrousBlocks.x` -> its registered name."""
    fields = {}
    for cls, path in (("LudicrousItems", "items/LudicrousItems.java"), ("LudicrousBlocks", "blocks/LudicrousBlocks.java")):
        src = read(*path.split("/"))
        for m in re.finditer(r'(\w+)\s*=\s*(?:GameRegistry\s*\.register(?:Block|Item)|register)\(([^;]*?),\s*"(\w+)"\s*\)', src):
            fields[f"{cls}.{m.group(1)}"] = m.group(3)
        for m in re.finditer(r'GameRegistry\.register(?:Block|Item)\((\w+),\s*"(\w+)"\)', src):
            fields[f"{cls}.{m.group(1)}"] = m.group(2)
    return fields


AV_IDS = avaritia_ids()
FIELDS = java_fields()


def stack_id(field, meta):
    """The 26.3 id of `Class.field` with `meta`; None (and an error) when it has none."""
    if field in FIELDS:
        name = FIELDS[field]
        got = AV_IDS.get((name, meta))
        if got is None:
            P.error(f"no 26.3 id for {name}:{meta} ({field}) in MAPPING.md")
            got = f"?{name}:{meta}"
        return got
    got = VANILLA.get((field, meta))
    if got is None:
        P.error(f"no mapping for {field}:{meta}")
        got = f"?{field}:{meta}"
    return got


# ------------------------------------------------------------------------------------------- parsing the Java
def balanced(src, open_at):
    """The text inside the parentheses that open at `open_at`, and the index just after them."""
    depth, i, in_str = 0, open_at, False
    while i < len(src):
        c = src[i]
        if in_str:
            if c == "\\":
                i += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return src[open_at + 1:i], i + 1
        i += 1
    raise ValueError("unbalanced parentheses")


def split_args(text):
    out, depth, cur, in_str, i = [], 0, "", False, 0
    while i < len(text):
        c = text[i]
        if in_str:
            cur += c
            if c == "\\":
                i += 1
                cur += text[i]
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
            cur += c
        elif c == "'":  # a char literal, possibly ','
            cur += text[i:i + 3]
            i += 2
        elif c in "([":
            depth += 1
            cur += c
        elif c in ")]":
            depth -= 1
            cur += c
        elif c == "," and depth == 0:
            out.append(cur.strip())
            cur = ""
        else:
            cur += c
        i += 1
    if cur.strip():
        out.append(cur.strip())
    return out


def strip_comments(src):
    src = re.sub(r"/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group(0)), src, flags=re.S)
    return re.sub(r"//[^\n]*", lambda m: " " * len(m.group(0)), src)


def parse_arg(arg, locals_):
    """One call argument: ('str', s), ('char', c), ('stack', id, count, meta, comps), ('ore', name) or ('list', ore)."""
    arg = arg.strip()
    if arg.startswith('"'):
        return ("str", json.loads(arg))
    if arg.startswith("'"):
        return ("char", arg[1:-1])
    m = re.fullmatch(r"new ItemStack\((.*)\)", arg, re.S)
    if m:
        parts = split_args(m.group(1))
        field = parts[0]
        count = int(parts[1]) if len(parts) > 1 else 1
        meta = int(parts[2]) if len(parts) > 2 else 0
        return ("stack", stack_id(field, meta), count, {})
    m = re.fullmatch(r'OreDictionary\.getOres\("(\w+)"\)', arg)
    if m:
        return ("ore", m.group(1))
    if arg in locals_:
        return locals_[arg]
    raise ValueError(f"cannot read the argument {arg!r}")


def enchantments(body, var):
    comps = {}
    for m in re.finditer(rf"{var}\.addEnchantment\(Enchantment\.(\w+),\s*(\d+)\)", body):
        comps.setdefault("minecraft:enchantments", {})[ENCHANTMENTS[m.group(1)]] = int(m.group(2))
    return comps


def enclosing(src, pos):
    """The headers of the `{` blocks around `pos` (innermost last), minus the method body's own."""
    heads, depth, i = [], 0, pos - 1
    while i >= 0:
        c = src[i]
        if c == "}":
            depth += 1
        elif c == "{":
            if depth == 0:
                j = max(src.rfind(";", 0, i), src.rfind("{", 0, i), src.rfind("}", 0, i))
                heads.append(" ".join(src[j + 1:i].split()))
            else:
                depth -= 1
        i -= 1
    return list(reversed(heads))


def statement_prefix(src, pos):
    j = max(src.rfind(";", 0, pos), src.rfind("{", 0, pos), src.rfind("}", 0, pos))
    return " ".join(src[j + 1:pos].split())


CALL = re.compile(r"ExtremeCraftingManager\s*\.getInstance\(\)\s*\.(addRecipe|addExtremeShapedOreRecipe|addShapelessOreRecipe)\(")


def gates_of(src, pos, early_return_at):
    """The config gates that decide whether the statement at `pos` runs: {option: required value}."""
    gates = {}
    if early_return_at is not None and pos > early_return_at:
        gates["craftingOnly"] = False
    for head in enclosing(src, pos):
        m = re.fullmatch(r"(?:\} )?(?:else )?if \(Config\.(\w+)\)", head)
        if m:
            gates[m.group(1)] = True
        elif "clusterOpener != null" in head:
            gates["@clusterOpener"] = True
    prefix = statement_prefix(src, pos)
    m = re.match(r"if \(Config\.(\w+)\)", prefix)
    if m:
        gates[m.group(1)] = True
    elif prefix.startswith("else"):
        # `if (Config.endStone) A else B`: B is the other way round.
        before = src[:pos]
        k = before.rfind("if (Config.")
        gates[re.match(r"if \(Config\.(\w+)\)", before[k:]).group(1)] = False
    return gates


def read_calls(path, locals_extra=None):
    """Every ExtremeCraftingManager registration of a Java file: a list of dicts."""
    src = strip_comments(read(*path.split("/")))
    early = src.find("if (Config.craftingOnly) return;")
    early = None if early < 0 else early
    local_defs = {}
    for m in re.finditer(r"ItemStack (\w+) = (new ItemStack\([^;]*\));", src):
        kind, id_, count, _ = parse_arg(m.group(2), {})
        comps = enchantments(src, m.group(1))
        local_defs[m.group(1)] = ("stack", id_, count, comps)
    calls = []
    for m in CALL.finditer(src):
        body, _end = balanced(src, m.end() - 1)
        try:
            args = [parse_arg(a, local_defs) for a in split_args(body)]
        except ValueError:
            # Counts and inputs worked out at run time (Mincer's ore-dictionary food): rebuilt in food_recipes().
            continue
        gates = gates_of(src, m.start(), early)
        calls.append({"method": m.group(1), "args": args, "gates": gates, "at": m.start(), "src": src,
                      "name": statement_prefix(src, m.start())})
    return calls, src


def ingredient_of(arg):
    if arg[0] == "stack":
        return ("item", arg[1])
    if arg[0] == "str":
        return ("tag", ORE_TAGS[arg[1]])
    if arg[0] == "ore":
        return ("tag", ORE_TAGS[arg[1]])
    raise ValueError(arg)


def result_of(arg):
    _, id_, count, comps = arg
    return (id_, count, json.dumps(comps, sort_keys=True))


def java_recipes():
    """The Java's extreme recipes as normalised dicts: kind, gates, result and the shape / ingredients."""
    recipes, ignored = [], {}
    calls, grinder = read_calls("crafting/Grinder.java")
    for c in calls:
        recipes.append(build(c))
    # The catalyst's conditional additions.
    catalyst = next(r for r in recipes if r["result"][0] == "avaritia:infinity_catalyst")
    for m in re.finditer(r'if \(Config\.(\w+) && !OreDictionary\.getOres\("(\w+)"\)\.isEmpty\(\)\) \{(.*?)\n        \}', grinder, re.S):
        opt, ore, body = m.groups()
        add = re.search(r"catalyst\.getInput\(\)\.add\((.*)\);", body)
        if not add:
            continue
        arg = parse_arg(add.group(1), {})
        ing = ingredient_of(arg)
        catalyst["optional"].append((ing, opt, ORE_TAGS[ore]))
    # The food (Mincer).
    # Avaritia.endGame returns on `Config.craftingOnly` before `Mincer.countThoseCalories()`.
    if not re.search(r"if \(Config\.craftingOnly\) return;\s*Mincer\.countThoseCalories\(\);", read("Avaritia.java")):
        P.error("Avaritia.java no longer gates Mincer.countThoseCalories() on Config.craftingOnly")
    calls, _mincer = read_calls("crafting/Mincer.java")
    for c in calls:
        c["gates"]["craftingOnly"] = False
        r = build(c)
        if r["result"][0] in ("avaritia:ultimate_stew", "avaritia:cosmic_meatballs") and not r["gates"].get("boringFood"):
            continue  # the ore dictionary's recipe, rebuilt below
        recipes.append(r)
    recipes += food_recipes()
    # The compat modules: counted only.
    for f in ("Compat.java", "botania/Tsundere.java", "bloodmagic/Bloody.java", "ticon/Tonkers.java", "thaumcraft/Lucrum.java"):
        src = strip_comments(read("compat", *f.split("/")))
        ignored[f] = len(re.findall(r"ExtremeCraftingManager\s*\.getInstance\(\)\s*\.add\w+\(", src))
    return recipes, ignored


def build(c):
    method, args = c["method"], c["args"]
    result = result_of(args[0])
    gates = dict(c["gates"])
    if "boringFood" not in gates and result[0] in ("avaritia:ultimate_stew", "avaritia:cosmic_meatballs"):
        gates["boringFood"] = True  # the `if (Config.boringFood) { ...; return; }` block
    if method == "addShapelessOreRecipe":
        # `if (Config.boringFood) {` is the enclosing block; enclosing() read it as a gate already.
        ings = [ingredient_of(a) for a in args[1:]]
        return {"kind": "shapeless", "gates": gates, "result": result, "ings": ings, "optional": [], "name": c["name"]}
    rows = []
    i = 1
    while args[i][0] == "str":
        rows.append(args[i][1])
        i += 1
    key = {}
    while i < len(args):
        key[args[i][1]] = ingredient_of(args[i + 1])
        i += 2
    if len({len(r) for r in rows}) != 1:
        P.error(f"{result[0]}: Java rows differ in width {[len(r) for r in rows]} (the Java would misread them)")
    return {"kind": "shaped", "gates": gates, "result": result, "rows": rows, "key": key, "name": c["name"]}


def food_recipes():
    """Mincer's non-boring branch for a plain install: the sacred crops with a 26.3 tag, the four known meats."""
    src = strip_comments(read("crafting", "Mincer.java"))
    sacred = re.search(r"sacredCropNames = new String\[\] \{(.*?)\};", src, re.S).group(1)
    sacred = re.findall(r'"(\w+)"', sacred)
    crops = []
    for s in sacred:
        if s in NO_26_3:
            P.note(f"{s} (a sacred crop) has no 26.3 item, so the stew recipe is built without it")
            continue
        crops.append(("tag", ORE_TAGS[s]))
    static = re.search(r"static \{(.*?)\n    \}", src, re.S).group(1)
    meats = [("item", stack_id(m.group(1), 0)) for m in re.finditer(r"knownMeats\.add\(new ItemStack\((Items\.\w+)\)\);", static)]
    out = []
    pile = ("item", stack_id("LudicrousItems.resource", 2))
    for name, kinds in (("avaritia:ultimate_stew", crops), ("avaritia:cosmic_meatballs", meats)):
        repeat = 1
        while len(kinds) * repeat < 8:
            repeat += 1
        makes = int(len(kinds) * repeat / 9.0 + 0.5)  # Math.round
        ings = [pile] + [k for k in kinds for _ in range(repeat)]
        out.append({"kind": "shapeless", "gates": {"boringFood": False, "craftingOnly": False},
                    "result": (name, makes, "{}"), "ings": ings, "optional": [], "name": "mincer " + name})
    return out


# --------------------------------------------------------------------------------------------- the data files
def data_ingredient(x):
    if isinstance(x, dict):
        x = x["ingredient"]
    if x.startswith("#"):
        t = x[1:]
        return ("tag", t)
    return ("item", x)


def data_gates(r):
    gates = {}
    for c in r.get("neoforge:conditions", []):
        if c.get("type") != f"{ID}:config":
            P.error(f"unknown condition type {c.get('type')}")
            continue
        gates[c["option"]] = c["value"]
    return gates


def data_recipes():
    out = []
    for path in sorted(glob.glob(os.path.join(HERE, "data", ID, "recipe", "extreme", "*.json"))):
        with open(path, encoding="utf-8") as f:
            r = json.load(f)
        name = os.path.relpath(path, HERE)
        res = r["result"]
        result = (res["id"], res.get("count", 1), json.dumps(res.get("components", {}), sort_keys=True))
        gates = data_gates(r)
        if r["type"] == f"{ID}:extreme_shaped":
            rows = r["pattern"]
            key = {k: data_ingredient(v) for k, v in r["key"].items()}
            out.append({"kind": "shaped", "gates": gates, "result": result, "rows": rows, "key": key, "name": name})
        elif r["type"] == f"{ID}:extreme_shapeless":
            ings, optional = [], []
            for e in r["ingredients"]:
                ing = data_ingredient(e)
                if isinstance(e, dict) and "only_if_tag_has_members" in e:
                    optional.append((ing, e["only_if_tag_has_members"]))
                else:
                    ings.append(ing)
            out.append({"kind": "shapeless", "gates": gates, "result": result, "ings": ings, "optional": optional, "name": name})
        else:
            P.error(f"{name}: unknown recipe type {r['type']}")
    return out


# --------------------------------------------------------------------------------------------- the comparison
def cells(r):
    return [[None if ch == " " else r["key"].get(ch) for ch in row] for row in r["rows"]]


def rust_option_for_tag(tag):
    """The Config option `config::material_enabled` switches a catalyst entry for `tag` with, read from the Rust."""
    with open(os.path.join(HERE, "src", "config.rs"), encoding="utf-8") as f:
        src = f.read()
    body = re.search(r"fn material_enabled\(.*?\n\}", src, re.S).group(0)
    m = re.search(rf'"{re.escape(tag)}" => cfg\.(\w+)', body)
    if m:
        field = m.group(1)
    elif tag.startswith("c:storage_blocks/") and "strip_prefix(\"c:storage_blocks/\")" in body:
        field = tag.split("/", 1)[1]
    else:
        return None
    # field name -> the option's Java name
    opt = re.search(rf'"(\w+)" => &mut self\.{field},', src)
    return opt.group(1) if opt else None


def key_of(r):
    return (r["result"][0], tuple(sorted((k, v) for k, v in r["gates"].items() if not k.startswith("@"))))


def compare():
    java, ignored = java_recipes()
    data = data_recipes()
    n_ok = 0
    jmap = {}
    for r in java:
        if "@clusterOpener" in r["gates"]:
            P.note(f"{r['result'][0]}: Java registers it only when GTNHLib and ModularUI2 are loaded; the port's block always exists, so no condition")
        k = key_of(r)
        if k in jmap:
            P.error(f"Java registers {k} twice")
        jmap[k] = r
    dmap = {}
    for r in data:
        k = key_of(r)
        if k in dmap:
            P.error(f"{r['name']} and {dmap[k]['name']} are the same recipe")
        dmap[k] = r
    for k in sorted(set(jmap) | set(dmap)):
        j, d = jmap.get(k), dmap.get(k)
        label = f"{k[0]} {dict(k[1])}"
        if not d:
            P.error(f"missing in data/: {label} ({j['name']})")
            continue
        if not j:
            P.error(f"not in the Java: {label} ({d['name']})")
            continue
        errs = []
        if j["result"] != d["result"]:
            errs.append(f"result {j['result']} != {d['result']}")
        if j["kind"] != d["kind"]:
            errs.append(f"kind {j['kind']} != {d['kind']}")
        elif j["kind"] == "shaped":
            if cells(j) != cells(d):
                errs.append(f"cells differ:\n      java {j['rows']} {j['key']}\n      data {d['rows']} {d['key']}")
            used = {ch for row in d["rows"] for ch in row if ch != " "}
            if set(d["key"]) != used:
                errs.append(f"the file's key {sorted(d['key'])} != its pattern's symbols {sorted(used)}")
        else:
            if sorted(j["ings"]) != sorted(d["ings"]):
                errs.append(f"fixed ingredients differ:\n      java {sorted(j['ings'])}\n      data {sorted(d['ings'])}")
            jo = sorted((ing, tag) for ing, _opt, tag in j["optional"])
            if jo != sorted(d["optional"]):
                errs.append(f"optional ingredients differ:\n      java {jo}\n      data {sorted(d['optional'])}")
            for ing, opt, tag in j["optional"]:
                if rust_option_for_tag(tag) != opt:
                    errs.append(f"Config.{opt} switches {tag} in Java but config::material_enabled gives {rust_option_for_tag(tag)}")
        if errs:
            P.error(f"{label} ({d['name']}):\n    " + "\n    ".join(errs))
        else:
            n_ok += 1
    return java, data, n_ok, ignored


def main():
    if not os.path.isdir(JAVA):
        print("compare_extreme: ref/Avaritia is missing (see LANE-BRIEF-COMMON.md); skipped.")
        return 0
    java, data, n_ok, ignored = compare()
    shaped = sum(r["kind"] == "shaped" for r in java)
    print(f"compare_extreme: the Java registers {len(java)} extreme recipes ({shaped} shaped, {len(java) - shaped} shapeless, "
          f"counting each config branch); data/ has {len(data)} files; {n_ok} match item by item.")
    print("  out of scope (other mods' compat, no Sunrise counterpart): " +
          ", ".join(f"{f} {n}" for f, n in ignored.items()))
    for n in P.notes:
        print("  note:", n)
    if P.errors:
        print(f"{len(P.errors)} difference(s):")
        for e in P.errors:
            print("  -", e)
        return 1
    print("compare_extreme: no differences.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
