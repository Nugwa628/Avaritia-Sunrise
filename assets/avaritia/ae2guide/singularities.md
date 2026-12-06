---
navigation:
  title: "Singularities"
  parent: index.md
  position: 50
  icon: avaritia:iron_singularity
item_ids:
- avaritia:iron_singularity
- avaritia:gold_singularity
- avaritia:lapis_singularity
- avaritia:redstone_singularity
- avaritia:quartz_singularity
- avaritia:copper_singularity
- avaritia:tin_singularity
- avaritia:lead_singularity
- avaritia:silver_singularity
- avaritia:nickel_singularity
- avaritia:enderium_singularity
- avaritia:clay_singularity
---

# The twelve singularities

Iron, Golden, Lapis, Redstone, Nether Quartz, Copper, Tin, Leaden, Silver, Nickel, Enderium and Clay.
A singularity is a compressed block of one material, made by the [Neutronium Compressor](compressor.md) from
thousands of that material's blocks. Each is drawn in two tints; the Clay Singularity's tooltip is in rainbow text.

<Row>
  <ItemImage id="iron_singularity" scale="2" />
  <ItemImage id="gold_singularity" scale="2" />
  <ItemImage id="lapis_singularity" scale="2" />
  <ItemImage id="redstone_singularity" scale="2" />
  <ItemImage id="quartz_singularity" scale="2" />
  <ItemImage id="copper_singularity" scale="2" />
</Row>
<Row>
  <ItemImage id="tin_singularity" scale="2" />
  <ItemImage id="lead_singularity" scale="2" />
  <ItemImage id="silver_singularity" scale="2" />
  <ItemImage id="nickel_singularity" scale="2" />
  <ItemImage id="enderium_singularity" scale="2" />
  <ItemImage id="clay_singularity" scale="2" />
</Row>

| Singularity | Name |
|---|---|
| <ItemLink id="iron_singularity" /> | Iron |
| <ItemLink id="gold_singularity" /> | Golden |
| <ItemLink id="lapis_singularity" /> | Lapis |
| <ItemLink id="redstone_singularity" /> | Redstone |
| <ItemLink id="quartz_singularity" /> | Nether Quartz |
| <ItemLink id="copper_singularity" /> | Copper |
| <ItemLink id="tin_singularity" /> | Tin |
| <ItemLink id="lead_singularity" /> | Leaden |
| <ItemLink id="silver_singularity" /> | Silver |
| <ItemLink id="nickel_singularity" /> | Nickel |
| <ItemLink id="enderium_singularity" /> | Enderium |
| <ItemLink id="clay_singularity" /> | Clay |

## Singularities with no source item on a plain install

Avaritia's recipes take other mods' metal blocks. As in the other Sunrise ports they became `c:` tags, and a tag
works only where something is a member of it. On a plain Sunrise install:

| Singularity | Input | Source on plain Sunrise |
|---|---|---|
| Iron, Golden, Lapis, Redstone, Nether Quartz | the vanilla block | yes |
| Copper | `c:storage_blocks/copper` | yes (the vanilla copper block) |
| Tin | `c:storage_blocks/tin` | **none** |
| Leaden | `c:storage_blocks/lead` | **none** |
| Silver | `c:storage_blocks/silver` | **none** |
| Nickel | `c:storage_blocks/nickel` | **none** |
| Enderium | `c:storage_blocks/enderium` | **none** |
| Clay | | no recipe in the original either |

The catalyst takes each material's singularity only when its tag has members, so on a plain install it needs the
five vanilla singularities and the Copper Singularity. The recipes for the others work as soon as another mod or a
data pack adds a block to the tag. Steel, dark steel and compressed iron (the catalyst's other optional entries) have
empty tags too. The original's GregTech recipes wait for a GregTech port; GT:NH's own extreme recipes (added by its
core mod) are not Avaritia's and are not included.

The material options (`copper`, `tin`, `silver`, `lead`, `steel`, `nickel`, `enderium`) switch a material's
compressor recipe and its catalyst entry off even where the tag has members; see [Options](config.md).
