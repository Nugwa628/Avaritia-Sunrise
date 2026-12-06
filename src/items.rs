//! `ItemResource.addInformation`, `ItemSwordSkulls.addInformation`, `ItemSingularity.addInformation`, and
//! `ItemArmorInfinity.addInformation`: the resources' and the Skullfire Sword's grey italic line, the Clay
//! Singularity's rainbow (`makeFabulous`) line, and the Infinity Boots' `+SANIC% Speed` line when `Config.fast` is
//! enabled.

use crate::text;
use mod_api::*;

/// `ItemResource.types` with a tooltip (`meta != 0 && meta < 9`).
pub(crate) const RESOURCE_TOOLTIPS: [(&str, &str); 8] = [
    ("avaritia:crystal_matrix_ingot", "tooltip.crystal_matrix_ingot.desc"),
    ("avaritia:neutron_pile", "tooltip.neutron_pile.desc"),
    ("avaritia:neutron_nugget", "tooltip.neutron_nugget.desc"),
    ("avaritia:neutronium_ingot", "tooltip.neutronium_ingot.desc"),
    ("avaritia:infinity_catalyst", "tooltip.infinity_catalyst.desc"),
    ("avaritia:infinity_ingot", "tooltip.infinity_ingot.desc"),
    ("avaritia:record_fragment", "tooltip.record_fragment.desc"),
    ("avaritia:starfuel", "tooltip.starfuel.desc"),
];

pub(crate) fn tooltip_key(id: &str) -> Option<&'static str> {
    if id == "avaritia:clay_singularity" {
        return Some("tooltip.claybalance.desc");
    }
    // `ItemSwordSkulls.addInformation`, the same grey italic line.
    if id == "avaritia:skull_sword" {
        return Some("tooltip.skullfire_sword.desc");
    }
    RESOURCE_TOOLTIPS.iter().find(|(i, _)| *i == id).map(|(_, k)| *k)
}

pub(crate) fn tooltip(host: &dyn ClientHost, event: &mut ItemTooltipEvent<'_>, fast_boots: bool) {
    let Some(id) = event.stack.item().id(host) else { return };
    if id == "avaritia:infinity_shoes" && fast_boots {
        let _ = event.lines.push(Text::literal(""), 0xFF_FFFFFF);
        let _ = event.lines.push(text::sanic_boots_line(), 0xFF_FFFFFF);
        return;
    }
    let Some(key) = tooltip_key(id) else { return };
    let Some(line) = host.translate(key) else { return };
    if id == "avaritia:clay_singularity" {
        let _ = event.lines.push(text::make_fabulous(&line), 0xFF_FFFFFF);
    } else {
        // EnumChatFormatting.DARK_GRAY + ITALIC.
        let mut t = Text::literal(line);
        t.style.italic = Some(true);
        let _ = event.lines.push(t, 0xFF_555555);
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn diamond_lattice_and_gear_have_no_line() {
        assert_eq!(super::tooltip_key("avaritia:diamond_lattice"), None);
        assert_eq!(super::tooltip_key("avaritia:neutronium_gear"), None);
        assert_eq!(super::tooltip_key("avaritia:infinity_ingot"), Some("tooltip.infinity_ingot.desc"));
        assert_eq!(super::tooltip_key("avaritia:skull_sword"), Some("tooltip.skullfire_sword.desc"));
    }
}
