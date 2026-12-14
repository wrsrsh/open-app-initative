use crate::archive::Archive;
use crate::fabric::{Fabric, Member};
use crate::jar::{self, Headers};
use crate::{Check, Problem};
use serde::Serialize;
use std::collections::{BTreeMap, BTreeSet};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

const TARGET: &str = "OpenVoxel native Rust tools";
const BOUNDARY: &str = "These tools have no JVM, Fabric Loader or game class transformation runtime. JVM mods cannot run here unmodified. An inspection describes metadata only and never certifies code, safety or compatibility.";

type Markers = BTreeMap<&'static str, BTreeSet<&'static str>>;

#[derive(Serialize)]
pub(crate) struct Batch {
    report_version: u8,
    target: &'static str,
    scope: &'static str,
    summary: Summary,
    repeated_fabric_ids: Vec<String>,
    archives: Vec<Item>,
}

#[derive(Serialize, Default)]
struct Summary {
    requested: usize,
    inspected: usize,
    rejected: usize,
    unsupported: usize,
    undetermined: usize,
}

#[derive(Serialize)]
struct Item {
    path: String,
    status: &'static str,
    compatibility: &'static str,
    reasons: Vec<String>,
    evidence: Option<Evidence>,
}

#[derive(Serialize)]
struct Evidence {
    entries: usize,
    class_entries: usize,
    nested_jar_entries: usize,
    mixin_named_entries: usize,
    product_hints: Markers,
    jar_headers: Headers,
    fabric: Option<Fabric>,
}

impl Evidence {
    fn read(path: &Path) -> Check<Self> {
        let mut archive = Archive::open(path)?;
        let fabric = Fabric::read(&mut archive)?;
        let jar_headers = archive
            .metadata("META-INF/MANIFEST.MF")?
            .as_deref()
            .map(jar::parse)
            .transpose()?
            .unwrap_or_default();
        let mut hints = Markers::new();
        let mut classes = 0;
        let mut jars = 0;
        let mut mixes = 0;
        if let Some(metadata) = &fabric {
            match metadata.id.as_str() {
                "fabricloader" => {
                    hints
                        .entry("Fabric Loader")
                        .or_default()
                        .insert("Fabric ID fabricloader");
                }
                "sodium" => {
                    hints
                        .entry("Sodium")
                        .or_default()
                        .insert("Fabric ID sodium");
                }
                "optifine" => {
                    hints
                        .entry("OptiFine")
                        .or_default()
                        .insert("Fabric ID optifine");
                }
                _ => {}
            }
        }
        for name in archive.names() {
            if name.ends_with(".class") {
                classes += 1;
                if name.starts_with("net/caffeinemc/mods/sodium/") {
                    hints
                        .entry("Sodium")
                        .or_default()
                        .insert("net/caffeinemc/mods/sodium/ class path");
                }
                if name.starts_with("me/jellysquid/mods/sodium/") {
                    hints
                        .entry("Sodium")
                        .or_default()
                        .insert("me/jellysquid/mods/sodium/ class path");
                }
                if name.starts_with("net/optifine/") || name.starts_with("optifine/") {
                    hints
                        .entry("OptiFine")
                        .or_default()
                        .insert("optifine/ or net/optifine/ class path");
                }
            }
            if name.ends_with(".jar") {
                jars += 1;
            }
            let base = name.rsplit('/').next().unwrap_or(name);
            if base.ends_with(".mixins.json")
                || (base.starts_with("mixins.") && base.ends_with(".json"))
            {
                mixes += 1;
            }
            if matches!(name, "sodium.mixins.json" | "sodium-fabric.mixins.json") {
                hints
                    .entry("Sodium")
                    .or_default()
                    .insert("Sodium-named Mixin config");
            }
        }
        for (key, value) in &jar_headers {
            if key == "main-class" && value.starts_with("net.fabricmc.loader.impl.launch.") {
                hints
                    .entry("Fabric Loader")
                    .or_default()
                    .insert("Fabric Loader launcher namespace in Main-Class");
            }
            if key == "implementation-title" {
                for product in ["Sodium", "OptiFine"] {
                    if value.eq_ignore_ascii_case(product) {
                        hints
                            .entry(product)
                            .or_default()
                            .insert("JAR Implementation-Title");
                    }
                }
            }
            if matches!(
                key.as_str(),
                "main-class" | "tweakclass" | "premain-class" | "agent-class"
            ) && (value.starts_with("optifine.") || value.starts_with("net.optifine."))
            {
                hints
                    .entry("OptiFine")
                    .or_default()
                    .insert("OptiFine namespace in a JAR entrypoint header");
            }
        }
        Ok(Self {
            entries: archive.names().len(),
            class_entries: classes,
            nested_jar_entries: jars,
            mixin_named_entries: mixes,
            product_hints: hints,
            jar_headers,
            fabric,
        })
    }

    fn describe(&self) -> (&'static str, Vec<String>) {
        let mut reasons = Vec::new();
        let has_entry = [
            "main-class",
            "premain-class",
            "agent-class",
            "tweakclass",
            "fmlcoreplugin",
        ]
        .iter()
        .any(|k| self.jar_headers.contains_key(*k));
        let has_mixins = self.jar_headers.contains_key("mixinconfigs")
            || self.fabric.as_ref().is_some_and(|f| !f.mixins.is_empty());
        let incompatible =
            self.fabric.is_some() || self.class_entries > 0 || has_entry || has_mixins;
        if let Some(fabric) = &self.fabric {
            reasons.push("Fabric schema 1 declares a loader-managed mod. OpenVoxel does not initialize these mods. Dependency ranges are shown without resolution.".to_owned());
            if fabric.id == "fabricloader" {
                reasons.push("The declared Fabric Loader needs a JVM class loader and a transformed game launch environment. This native process provides neither.".to_owned());
            }
            if fabric.id == "sodium" && !fabric.mixins.is_empty() {
                reasons.push("The declared Sodium Mixins need matching game renderer classes and a transformation runtime. Reading their configurations cannot supply those classes.".to_owned());
            }
            if fabric.environment.as_slice() == ["client"] {
                reasons.push("The manifest is client-only. A dedicated server is outside its declared environment.".to_owned());
            }
            if fabric.mixins.iter().any(|m| !m.present)
                || fabric.nested_jars.iter().any(|member| !member.present)
                || fabric
                    .access_widener
                    .as_ref()
                    .is_some_and(|member| !member.present)
            {
                reasons.push(
                    "One or more declared files are missing. See the presence flags.".to_owned(),
                );
            }
        }
        if self.class_entries > 0 {
            reasons.push("Class filenames indicate possible JVM bytecode. The native runtime cannot execute it. Class bodies were not examined.".to_owned());
        }
        if has_entry {
            reasons
                .push("A JAR launch or transformation header requires a Java runtime.".to_owned());
        }
        if self.jar_headers.get("tweakclass").is_some_and(|header| {
            header.starts_with("optifine.") || header.starts_with("net.optifine.")
        }) {
            reasons.push("The OptiFine tweak class needs a compatible launch host and game classes. This process has no Java launch pipeline.".to_owned());
        }
        if has_mixins {
            reasons.push(
                "Mixin declarations need JVM class transformation and matching target classes."
                    .to_owned(),
            );
        }
        if self.nested_jar_entries > 0 {
            reasons.push(
                "Nested archives were counted by filename only. Their contents remain unknown."
                    .to_owned(),
            );
        }
        if !self.product_hints.is_empty() {
            reasons.push("Product hints can be copied or bundled by other mods. They do not authenticate a product or version.".to_owned());
        }
        if self.product_hints.len() > 1 {
            reasons.push("Several products have markers in this archive. No single product identity is assumed.".to_owned());
        }
        if !incompatible {
            reasons.push("No supported Fabric declaration or direct JVM marker was identified. Compatibility is undetermined.".to_owned());
        }
        (
            if incompatible {
                "unsupported"
            } else {
                "undetermined"
            },
            reasons,
        )
    }
}

impl Item {
    fn inspect(input: &Path) -> Self {
        let path = input.to_string_lossy().into_owned();
        match Evidence::read(input) {
            Ok(evidence) => {
                let (compatibility, reasons) = evidence.describe();
                Self {
                    path,
                    status: "inspected",
                    compatibility,
                    reasons,
                    evidence: Some(evidence),
                }
            }
            Err(Problem { code, message }) => Self {
                path,
                status: code,
                compatibility: "not_assessed",
                reasons: vec![message],
                evidence: None,
            },
        }
    }
}

impl Batch {
    pub(crate) fn inspect(paths: &[PathBuf]) -> Self {
        let archives: Vec<_> = paths.iter().map(|p| Item::inspect(p)).collect();
        let mut summary = Summary {
            requested: paths.len(),
            ..Summary::default()
        };
        let mut counts = BTreeMap::new();
        for item in &archives {
            let Some(info) = &item.evidence else {
                summary.rejected += 1;
                continue;
            };
            summary.inspected += 1;
            if item.compatibility == "unsupported" {
                summary.unsupported += 1;
            } else {
                summary.undetermined += 1;
            }
            if let Some(fabric) = &info.fabric {
                for id in std::iter::once(&fabric.id).chain(&fabric.provides) {
                    *counts.entry(id.clone()).or_insert(0) += 1;
                }
            }
        }
        let repeated_fabric_ids = counts
            .into_iter()
            .filter_map(|(id, n)| (n > 1).then_some(id))
            .collect();
        Self {
            report_version: 1,
            target: TARGET,
            scope: BOUNDARY,
            summary,
            repeated_fabric_ids,
            archives,
        }
    }

    pub(crate) fn has_rejections(&self) -> bool {
        self.summary.rejected != 0
    }

    pub(crate) fn write_text(&self, out: &mut impl Write) -> io::Result<()> {
        writeln!(out, "{TARGET} | offline mod report v1\n{BOUNDARY}")?;
        writeln!(
            out,
            "{} inspected, {} rejected, {} unsupported, {} undetermined",
            self.summary.inspected,
            self.summary.rejected,
            self.summary.unsupported,
            self.summary.undetermined
        )?;
        if !self.repeated_fabric_ids.is_empty() {
            writeln!(
                out,
                "Repeated Fabric IDs across inputs: {}. No precedence is assumed.",
                self.repeated_fabric_ids.join(", ")
            )?;
        }
        for item in &self.archives {
            writeln!(
                out,
                "\n{:?}  [{} / {}]",
                item.path, item.status, item.compatibility
            )?;
            for reason in &item.reasons {
                writeln!(out, "  - {reason}")?;
            }
            let Some(info) = &item.evidence else { continue };
            writeln!(
                out,
                "  Members: {} total, {} .class, {} nested JAR, {} Mixin-named JSON",
                info.entries, info.class_entries, info.nested_jar_entries, info.mixin_named_entries
            )?;
            for (product, sources) in &info.product_hints {
                for source in sources {
                    writeln!(out, "  {product} hint: {source}")?;
                }
            }
            for (key, value) in &info.jar_headers {
                writeln!(out, "  JAR {key}: {value:?}")?;
            }
            if let Some(fabric) = &info.fabric {
                write_fabric(out, fabric)?;
            }
        }
        Ok(())
    }
}

fn presence(present: bool) -> &'static str {
    if present { "present" } else { "missing" }
}

fn reference(out: &mut impl Write, kind: &str, member: &Member) -> io::Result<()> {
    writeln!(
        out,
        "    {kind} {:?} ({})",
        member.file,
        presence(member.present)
    )
}

fn write_fabric(out: &mut impl Write, f: &Fabric) -> io::Result<()> {
    writeln!(
        out,
        "  Fabric v1: {} {:?}, version {:?}, environment {}",
        f.id,
        f.name,
        f.version,
        f.environment.join(" or ")
    )?;
    for alias in &f.provides {
        writeln!(out, "    Provides {alias}")?;
    }
    for (key, value) in &f.language_adapters {
        writeln!(out, "    Language adapter {key:?}: {value:?}")?;
    }
    for (kind, group) in &f.dependencies {
        for (id, ranges) in group {
            writeln!(out, "    {kind} {id}: {}", ranges.join(" OR "))?;
        }
    }
    for e in &f.entrypoints {
        writeln!(
            out,
            "    Entrypoint {:?} via {:?}: {:?}",
            e.kind, e.adapter, e.value
        )?;
    }
    for m in &f.mixins {
        writeln!(
            out,
            "    Mixin {:?} for {} ({})",
            m.config,
            m.environment.join(" or "),
            presence(m.present)
        )?;
        if let Some(details) = &m.details {
            writeln!(
                out,
                "      {} common, {} client, {} server",
                details.common, details.client, details.server
            )?;
            if let Some(package) = &details.package {
                writeln!(out, "      Package {package:?}")?;
            }
            if let Some(plugin) = &details.plugin {
                writeln!(out, "      Plugin {plugin:?}")?;
            }
        } else if m.present {
            writeln!(out, "      Non-JSON reference was not opened.")?;
        }
    }
    for member in &f.nested_jars {
        reference(out, "Nested JAR", member)?;
    }
    if let Some(member) = &f.access_widener {
        reference(out, "Access widener", member)?;
    }
    Ok(())
}
