//! Map only observed features. Never infer a mod's function from a filename.
use crate::input::Record;
use serde::Serialize;

pub const SURFACE: &str = "A separate Rust process can read local session JSON for timings, counters, positions and connection events. It cannot change packets, launch a JVM, transform classes or render a scene.";
pub const LIMITS: &str = "This plan compares supplied declarations only. Matches do not establish runtime compatibility. No input is approved to run.";

#[derive(Serialize)]
pub struct Need {
    pub capability: &'static str,
    pub observed: usize,
    pub limitation: &'static str,
}

pub fn needs(record: &Record) -> Vec<Need> {
    let mut needs = Vec::new();
    let mut add = |capability, observed, limitation| {
        if observed > 0 {
            needs.push(Need {
                capability,
                observed,
                limitation,
            });
        }
    };
    let Some(e) = &record.item.evidence else {
        add(
            "reinspect",
            1,
            "The source inspection rejected this input. Resolve the reported problem before planning its dependencies.",
        );
        return needs;
    };
    if record.item.compatibility == "undetermined" {
        add(
            "unknown_interface",
            1,
            "No recognized native contract was identified. Obtain a specification before assigning port work.",
        );
    }
    add(
        "class_files",
        e.class_entries,
        "Class names suggest JVM bytecode. Reimplement only independently specified behavior in Rust. No class body was examined.",
    );
    add(
        "jvm_launch_hooks",
        e.launch_headers(),
        "JVM launch and agent callbacks have no native host. Define an explicit process and input contract.",
    );
    add(
        "nested_archives",
        e.nested_jar_entries,
        "Nested contents are unknown. Supply independent inspection reports before treating them as providers.",
    );
    add(
        "jar_mixin_headers",
        usize::from(e.jar_headers.0.contains_key("mixinconfigs")),
        "A Mixin header requires JVM transformation. Identify the required data without loading a class.",
    );
    if e.product_hints
        .0
        .keys()
        .any(|k| matches!(k.as_str(), "Sodium" | "OptiFine"))
    {
        add(
            "renderer_hint",
            1,
            "The renderer marker is unverified. The observer exposes no renderer, textures, shaders or frame controls.",
        );
    }
    if e.product_hints.0.contains_key("Fabric Loader") {
        add(
            "loader_hint",
            1,
            "An unverified loader marker cannot provide a runtime or satisfy a dependency by itself.",
        );
    }
    let Some(f) = &e.fabric else {
        add(
            "mixin_filename_hint",
            e.mixin_named_entries,
            "A configuration filename alone cannot identify active transformations or a provider.",
        );
        add(
            "no_fabric_manifest",
            1,
            "No inspected Fabric ID or alias is available for dependency resolution.",
        );
        return needs;
    };
    add(
        "fabric_lifecycle",
        1,
        "Fabric lifecycle callbacks are unavailable. Specify the required events and compare them with the session stream.",
    );
    add(
        "entrypoints",
        f.entrypoints.len(),
        "Replace required initialization callbacks with an explicit startup and shutdown contract.",
    );
    add(
        "language_adapters",
        f.language_adapters.0.len(),
        "Adapter declarations need independent native interfaces. No custom language adapter is loaded.",
    );
    add(
        "custom_adapter_calls",
        f.entrypoints
            .iter()
            .filter(|p| p.adapter != "default")
            .count(),
        "Resolve each custom adapter contract before considering a native replacement.",
    );
    add(
        "mixin_configs",
        f.mixins.len(),
        "Class transformation is unavailable. Determine whether the needed observations exist in the read-only stream.",
    );
    add(
        "mixin_plugins",
        f.mixins
            .iter()
            .filter(|m| m.details.as_ref().is_some_and(|d| d.plugin.is_some()))
            .count(),
        "Plugin decisions are unknown. A metadata report cannot determine which transformations would run.",
    );
    let (mut common, mut client, mut server) = (0, 0, 0);
    for details in f.mixins.iter().filter_map(|m| m.details.as_ref()) {
        common += details.common;
        client += details.client;
        server += details.server;
    }
    add(
        "common_mixin_entries",
        common,
        "Common class targets are unavailable to an external process.",
    );
    add(
        "client_mixin_entries",
        client,
        "No client internals, renderer or input hooks are exposed.",
    );
    add(
        "server_mixin_entries",
        server,
        "A read-only observer cannot alter server behavior.",
    );
    add(
        "access_widener",
        usize::from(f.access_widener.is_some()),
        "JVM access changes have no native equivalent. Request an explicit public data interface.",
    );
    add(
        "missing_mixin_configs",
        f.mixins.iter().filter(|m| !m.present).count(),
        "Declared transformation files were absent at inspection.",
    );
    add(
        "missing_nested_members",
        f.nested_jars.iter().filter(|m| !m.present).count(),
        "Declared nested files were missing. Their IDs and versions cannot be inferred.",
    );
    add(
        "missing_access_widener",
        usize::from(f.access_widener.as_ref().is_some_and(|m| !m.present)),
        "The declared access file was missing. Its scope is unknown.",
    );
    needs
}
