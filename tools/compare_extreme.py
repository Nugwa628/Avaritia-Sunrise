"""Compares every extreme (9x9) recipe the Java mod registers with data/avaritia/recipe/extreme/*.json, and the
Grinder's crafting-grid and compressor recipes with data/avaritia/recipe/*.json and recipe/compressor/*.json.

Run: python -I tools/compare_extreme.py      (stdlib only; exit 1 on any difference)

Two baselines. The Java read here is the GTNH fork (GTNH Avaritia 1.100), which the port started from; that
comparison is kept as history. This is a standalone mod, so where the owner chose standalone Avaritia
(SpitefulFox 1.13, bed50cc) over the fork, the difference is listed in STANDALONE below. A listed difference must show
in data/ exactly as listed (and is reported as approved); any other difference from the fork, or a listed one the
data no longer has, is an error.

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
VANILLA.update({
    ("Items.diamond", 0): "minecraft:diamond", ("Blocks.crafting_table", 0): "minecraft:crafting_table",
    ("Blocks.gold_block", 0): "minecraft:gold_block", ("Blocks.lapis_block", 0): "minecraft:lapis_block",
})

# The standalone baseline: the deliberate differences from the GTNH fork, each with its reason. See
# docs/standalone-audit.md and tests/results/PARITY-evidence-standalone-defaults.md.
STANDALONE_SOURCE = "standalone Avaritia (SpitefulFox 1.13, bed50cc) Grinder.java"
STANDALONE = {
    # Extreme recipes: (result, gates) -> fixed ingredients the standalone recipe adds to the fork's.
    "extreme": [
        {"result": "avaritia:infinity_catalyst", "gates": {"craftingOnly": False},
         "add_fixed": [("item", "avaritia:record_fragment")],
         "why": "the catalyst takes one Record Fragment (lastMinuteChanges without MineFactory Reloaded, L281-293)"},
    ],
    # Crafting-grid recipes the fork does not have: data file -> (kind, result, count, ingredients, gates).
    "grid": {
        "record_fragment": ("shapeless", "avaritia:record_fragment", 8, [("tag", "avaritia:music_discs")],
                            {"craftingOnly": False},
                            "a music disc (Forge's `record`) makes eight Record Fragments (`smashysmashy`, L285-291); "
                            "gated with the catalyst that uses them"),
    },
    # Compressor counts: singularity -> (the fork's count, the standalone count). The fork's is checked against the
    # Java and against extras/datapacks/gtnh-costs, which restores it.
    "compressor": {
        "iron": (7296, 400), "gold": (1215, 200), "lapis": (1215, 400), "redstone": (7296, 500),
        "quartz": (1215, 300), "copper": (3648, 400), "tin": (3648, 400), "lead": (3648, 300),
        "silver": (7296, 300), "nickel": (3648, 400),
    },
    "compressor_why": "standalone Avaritia's counts (L227-231, L295-313); Enderium keeps the fork's 608",
}
GTNH_PACK = os.path.join(HERE, "extras", "datapacks", "gtnh-costs")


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


APPROVED = []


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
            approved = [a for a in STANDALONE["extreme"] if (a["result"], tuple(sorted(a["gates"].items()))) == k]
            want = sorted(j["ings"] + [x for a in approved for x in a["add_fixed"]])
            if sorted(d["ings"]) != want:
                errs.append(f"fixed ingredients differ:\n      java {sorted(j['ings'])}"
                            + "".join(f"\n      + standalone {a['add_fixed']}" for a in approved)
                            + f"\n      data {sorted(d['ings'])}")
            elif approved:
                for a in approved:
                    APPROVED.append(f"{label}: + {', '.join(x[1] for x in a['add_fixed'])} ({a['why']})")
                n_ok -= 1  # counted under the approved differences instead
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
    for a in STANDALONE["extreme"]:
        if (a["result"], tuple(sorted(a["gates"].items()))) not in dmap:
            P.error(f"STANDALONE lists {a['result']} {a['gates']}, which data/ does not have")
    return java, data, n_ok, ignored


# ------------------------------------------------------------------------------- the crafting grid and compressor
def java_grid():
    """Grinder's GameRegistry.addShapedRecipe calls: (result id, count) -> recipe, gated by the early return."""
    src = strip_comments(read("crafting", "Grinder.java"))
    early = src.find("if (Config.craftingOnly) return;")
    out = {}
    for m in re.finditer(r"GameRegistry\s*\.addShapedRecipe\(", src):
        body, _ = balanced(src, m.end() - 1)
        args = [parse_arg(a, {}) for a in split_args(body)]
        result = (args[0][1], args[0][2])
        rows, i = [], 1
        while args[i][0] == "str":
            rows.append(args[i][1])
            i += 1
        key = {}
        while i < len(args):
            key[args[i][1]] = ingredient_of(args[i + 1])
            i += 2
        gates = {"craftingOnly": False} if 0 <= early < m.start() else {}
        if result in out:
            P.error(f"Java registers the grid recipe for {result} twice")
        out[result] = {"kind": "shaped", "rows": rows, "key": key, "gates": gates}
    return out


def data_grid():
    out = {}
    for path in sorted(glob.glob(os.path.join(HERE, "data", ID, "recipe", "*.json"))):
        with open(path, encoding="utf-8") as f:
            r = json.load(f)
        name = os.path.splitext(os.path.basename(path))[0]
        result = (r["result"]["id"], r["result"].get("count", 1))
        rec = {"name": name, "gates": data_gates(r)}
        if r["type"] == "minecraft:crafting_shaped":
            rec.update(kind="shaped", rows=r["pattern"], key={k: data_ingredient(v) for k, v in r["key"].items()})
        elif r["type"] == "minecraft:crafting_shapeless":
            rec.update(kind="shapeless", ings=[data_ingredient(x) for x in r["ingredients"]])
        else:
            P.error(f"recipe/{name}.json: unknown grid recipe type {r['type']}")
            continue
        if result in out:
            P.error(f"recipe/{name}.json and recipe/{out[result]['name']}.json both make {result}")
        out[result] = rec
    return out


def compare_grid():
    java, data = java_grid(), data_grid()
    n_ok = 0
    for result in sorted(set(java) | set(data)):
        j, d = java.get(result), data.get(result)
        label = f"grid {result[0]} x{result[1]}"
        if not d:
            P.error(f"missing in data/: {label}")
            continue
        if not j:
            a = STANDALONE["grid"].get(d["name"])
            if a is None:
                P.error(f"not in the Java: {label} (recipe/{d['name']}.json)")
            elif (d["kind"], result[0], result[1], sorted(d.get("ings", [])), d["gates"]) != \
                    (a[0], a[1], a[2], sorted(a[3]), a[4]):
                P.error(f"{label} (recipe/{d['name']}.json) is not the STANDALONE recipe {a[:5]}")
            else:
                APPROVED.append(f"{label} (recipe/{d['name']}.json): new ({a[5]})")
            continue
        errs = []
        if j["gates"] != d["gates"]:
            errs.append(f"gates {j['gates']} != {d['gates']}")
        if d["kind"] != "shaped" or cells(j) != cells(d):
            errs.append(f"cells differ:\n      java {j['rows']} {j['key']}\n      data {d.get('rows')} {d.get('key')}")
        if errs:
            P.error(f"{label} (recipe/{d['name']}.json):\n    " + "\n    ".join(errs))
        else:
            n_ok += 1
    for name in STANDALONE["grid"]:
        if not any(d["name"] == name for d in data.values()):
            P.error(f"STANDALONE lists the grid recipe {name}, which data/ does not have")
    return len(java), len(data), n_ok


def java_compressor():
    """Grinder's CompressorManager.addRecipe / addOreRecipe: singularity id -> (count, ingredient, gates)."""
    src = strip_comments(read("crafting", "Grinder.java"))
    early = src.find("if (Config.craftingOnly) return;")
    out = {}
    for m in re.finditer(r"CompressorManager\s*\.(addRecipe|addOreRecipe)\(", src):
        body, _ = balanced(src, m.end() - 1)
        args = split_args(body)
        result = parse_arg(args[0], {})[1]
        cost = int(args[1])
        ing = ingredient_of(parse_arg(args[2], {}))
        gates = {"craftingOnly": False} if 0 <= early < m.start() else {}
        gates.update({k: v for k, v in gates_of(src, m.start(), None).items() if not k.startswith("@")})
        cond = re.search(r"if \(Config\.(\w+) && !OreDictionary", " ".join(enclosing(src, m.start())))
        if cond:
            gates[cond.group(1)] = True
        out[result] = (cost, ing, gates)
    return out


def compressor_files(root):
    out = {}
    for path in sorted(glob.glob(os.path.join(root, "data", ID, "recipe", "compressor", "*.json"))):
        with open(path, encoding="utf-8") as f:
            r = json.load(f)
        out[r["result"]["id"]] = (r["cost"], data_ingredient(r["ingredient"]), data_gates(r))
    return out


def compare_compressor():
    java, data, pack = java_compressor(), compressor_files(HERE), compressor_files(GTNH_PACK)
    approved = {f"{ID}:{s}_singularity": v for s, v in STANDALONE["compressor"].items()}
    n_ok, changed = 0, []
    for res in sorted(set(java) | set(data)):
        j, d = java.get(res), data.get(res)
        if not j or not d:
            P.error(f"compressor {res}: {'missing in data/' if j else 'not in the Java'}")
            continue
        if j[1:] != d[1:]:
            P.error(f"compressor {res}: ingredient or gates differ: java {j[1:]} data {d[1:]}")
            continue
        if res in approved:
            fork, standalone = approved[res]
            if j[0] != fork:
                P.error(f"compressor {res}: STANDALONE gives the fork's count as {fork}; the Java has {j[0]}")
            ok = j[0] == fork and d[0] == standalone and pack.get(res) == (fork, d[1], d[2])
            if d[0] != standalone:
                P.error(f"compressor {res}: data/ costs {d[0]}, STANDALONE says {standalone}")
            if pack.get(res) != (fork, d[1], d[2]):
                P.error(f"compressor {res}: extras/datapacks/gtnh-costs has {pack.get(res)}, not the fork's {fork}")
            if ok:
                changed.append(f"{res.split(':')[1].removesuffix('_singularity')} {fork} -> {d[0]}")
        elif j[0] != d[0]:
            P.error(f"compressor {res}: java costs {j[0]}, data/ {d[0]}")
        else:
            n_ok += 1
    for res in set(approved) - set(data):
        P.error(f"STANDALONE lists the compressor recipe {res}, which data/ does not have")
    for res in set(pack) - set(approved):
        P.error(f"extras/datapacks/gtnh-costs overrides {res}, which STANDALONE does not list")
    if changed:
        APPROVED.append(f"compressor counts, fork -> standalone: {', '.join(changed)} ({STANDALONE['compressor_why']}; "
                        "extras/datapacks/gtnh-costs restores the fork's)")
    return len(java), n_ok, len(changed)


def main():
    if not os.path.isdir(JAVA):
        print("compare_extreme: ref/Avaritia is missing (see LANE-BRIEF-COMMON.md); skipped.")
        return 0
    java, data, n_ok, ignored = compare()
    n_extreme_approved = len(APPROVED)
    shaped = sum(r["kind"] == "shaped" for r in java)
    print(f"compare_extreme: GTNH Avaritia 1.100 (the fork, kept as history) registers {len(java)} extreme recipes "
          f"({shaped} shaped, {len(java) - shaped} shapeless, counting each config branch); data/ has {len(data)} "
          f"files; {n_ok} match the fork item by item, {n_extreme_approved} differ only as the standalone baseline approves.")
    n_grid_java, n_grid_data, n_grid_ok = compare_grid()
    print(f"  crafting grid: the fork registers {n_grid_java}, data/ has {n_grid_data}; {n_grid_ok} match the fork "
          "(pattern and craftingOnly gate).")
    n_comp, n_comp_ok, n_comp_changed = compare_compressor()
    print(f"  compressor: the fork registers {n_comp}; {n_comp_ok} match it, {n_comp_changed} use the standalone counts.")
    print(f"  standalone baseline ({STANDALONE_SOURCE}), approved differences from the fork:")
    for a in APPROVED:
        print("    approved:", a)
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
