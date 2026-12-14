//! Strict projection of voxel-mod-report v1. All paths remain inert strings.
use serde::Deserialize;
use serde::de::{Deserializer, Error, MapAccess, Visitor};
use std::collections::{BTreeMap, BTreeSet};
use std::fmt;
use std::marker::PhantomData;

pub const MAX_INPUTS: usize = 16;
const MAX_ITEMS: usize = 256;
const MAX_ENTRIES: usize = 16_384;
pub const LAUNCH: [&str; 5] = [
    "main-class",
    "premain-class",
    "agent-class",
    "tweakclass",
    "fmlcoreplugin",
];

pub struct Record {
    pub source: usize,
    pub archive: usize,
    pub item: Archive,
}

impl Record {
    pub fn fabric(&self) -> Option<&Fabric> {
        self.item.evidence.as_ref()?.fabric.as_ref()
    }
}

// Serde rejects duplicate struct fields. Generic maps need an explicit check
// so a repeated ID cannot replace the first declaration in a dependency map.
pub struct Fields<T>(pub BTreeMap<String, T>);

impl<'de, T: Deserialize<'de>> Deserialize<'de> for Fields<T> {
    fn deserialize<D: Deserializer<'de>>(de: D) -> Result<Self, D::Error> {
        struct ReadFields<T>(PhantomData<T>);
        impl<'de, T: Deserialize<'de>> Visitor<'de> for ReadFields<T> {
            type Value = Fields<T>;
            fn expecting(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
                f.write_str("a bounded object with distinct keys")
            }
            fn visit_map<A: MapAccess<'de>>(self, mut map: A) -> Result<Self::Value, A::Error> {
                let mut result = BTreeMap::new();
                while let Some(key) = map.next_key::<String>()? {
                    if result.len() >= MAX_ITEMS || result.contains_key(&key) {
                        return Err(A::Error::custom("too many or repeated keys"));
                    }
                    result.insert(key, map.next_value()?);
                }
                Ok(Fields(result))
            }
        }
        de.deserialize_map(ReadFields(PhantomData))
    }
}

// These fields must exist even when they contain JSON null.
fn nullable<'de, T: Deserialize<'de>, D: Deserializer<'de>>(de: D) -> Result<Option<T>, D::Error> {
    Option::deserialize(de)
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Report {
    report_version: u8,
    target: String,
    scope: String,
    summary: Summary,
    repeated_fabric_ids: Vec<String>,
    archives: Vec<Archive>,
}

#[derive(Deserialize, Default, PartialEq)]
#[serde(deny_unknown_fields)]
struct Summary {
    requested: usize,
    inspected: usize,
    rejected: usize,
    unsupported: usize,
    undetermined: usize,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Archive {
    path: String,
    pub status: String,
    pub compatibility: String,
    reasons: Vec<String>,
    #[serde(deserialize_with = "nullable")]
    pub evidence: Option<Evidence>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Evidence {
    entries: usize,
    pub class_entries: usize,
    pub nested_jar_entries: usize,
    pub mixin_named_entries: usize,
    pub product_hints: Fields<Vec<String>>,
    pub jar_headers: Fields<String>,
    #[serde(deserialize_with = "nullable")]
    pub fabric: Option<Fabric>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Fabric {
    pub id: String,
    pub version: String,
    name: String,
    pub environment: Vec<String>,
    pub provides: Vec<String>,
    pub language_adapters: Fields<String>,
    pub dependencies: Fields<Fields<Vec<String>>>,
    pub entrypoints: Vec<Entry>,
    pub mixins: Vec<Mixin>,
    pub nested_jars: Vec<Member>,
    #[serde(deserialize_with = "nullable")]
    pub access_widener: Option<Member>,
    schema_version: u8,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Entry {
    kind: String,
    pub adapter: String,
    value: String,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Member {
    file: String,
    pub present: bool,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Mixin {
    config: String,
    environment: Vec<String>,
    pub present: bool,
    #[serde(deserialize_with = "nullable")]
    pub details: Option<Details>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Details {
    #[serde(deserialize_with = "nullable")]
    package: Option<String>,
    #[serde(deserialize_with = "nullable")]
    pub plugin: Option<String>,
    pub common: usize,
    pub client: usize,
    pub server: usize,
}

fn plain(s: &str) -> bool {
    s.chars().all(|c| !c.is_control() &&
        !matches!(c, '\u{061c}' | '\u{200e}'..='\u{200f}' | '\u{2028}'..='\u{202e}' | '\u{2066}'..='\u{2069}'))
}

fn text(s: &str) -> bool {
    s.len() <= 1024 && !s.trim().is_empty() && plain(s)
}

fn identifier(s: &str) -> bool {
    (2..=64).contains(&s.len())
        && s.as_bytes()[0].is_ascii_lowercase()
        && s.bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-' || b == b'_')
}

fn environment(values: &[String]) -> bool {
    (1..=32).contains(&values.len())
        && values
            .iter()
            .all(|v| matches!(v.as_str(), "*" | "client" | "server"))
}

fn member(name: &str) -> bool {
    text(name)
        && !name.contains(['\\', ':'])
        && name.split('/').count() <= 64
        && name.split('/').all(|part| !matches!(part, "" | "." | ".."))
}

fn valid_mixin(m: &Mixin) -> bool {
    member(&m.config)
        && m.config != "fabric.mod.json"
        && environment(&m.environment)
        && (m.present && m.config.ends_with(".json")) == m.details.is_some()
        && m.details.as_ref().is_none_or(|details| {
            details.package.as_deref().is_none_or(text)
                && details.plugin.as_deref().is_none_or(text)
                && [details.common, details.client, details.server]
                    .into_iter()
                    .all(|n| n <= 1024)
        })
}

impl Fabric {
    fn valid(&self) -> bool {
        if self.schema_version != 1
            || !identifier(&self.id)
            || !text(&self.version)
            || !text(&self.name)
            || !environment(&self.environment)
            || self.provides.len() > MAX_ITEMS
            || !self
                .provides
                .iter()
                .all(|id| identifier(id) && id != &self.id)
            || self.provides.iter().collect::<BTreeSet<_>>().len() != self.provides.len()
            || self.entrypoints.len() > MAX_ITEMS
            || self.mixins.len() > 32
            || self.nested_jars.len() > 64
        {
            return false;
        }
        let mut total = 0;
        for (kind, group) in &self.dependencies.0 {
            total += group.0.len();
            if !matches!(
                kind.as_str(),
                "depends" | "breaks" | "conflicts" | "recommends" | "suggests"
            ) || total > MAX_ITEMS
                || !group.0.iter().all(|(id, values)| {
                    identifier(id)
                        && (1..=32).contains(&values.len())
                        && values.iter().all(|s| text(s))
                })
            {
                return false;
            }
        }
        let mut configs = BTreeSet::new();
        self.language_adapters
            .0
            .iter()
            .all(|(name, value)| text(name) && text(value))
            && self
                .entrypoints
                .iter()
                .all(|p| text(&p.kind) && text(&p.adapter) && text(&p.value))
            && self
                .mixins
                .iter()
                .all(|m| configs.insert(&m.config) && valid_mixin(m))
            && self
                .nested_jars
                .iter()
                .chain(&self.access_widener)
                .all(|m| member(&m.file))
    }
}

impl Evidence {
    pub fn launch_headers(&self) -> usize {
        LAUNCH
            .iter()
            .filter(|&&k| self.jar_headers.0.contains_key(k))
            .count()
    }

    fn valid(&self) -> bool {
        self.entries <= MAX_ENTRIES
            && self.class_entries <= self.entries
            && self.nested_jar_entries <= self.entries
            && self.mixin_named_entries <= self.entries
            && self.class_entries
                + self.nested_jar_entries
                + self.mixin_named_entries
                + usize::from(self.fabric.is_some())
                + usize::from(!self.jar_headers.0.is_empty())
                <= self.entries
            && self
                .fabric
                .as_ref()
                .is_none_or(|f| self.entries > 0 && f.valid())
            && self.jar_headers.0.iter().all(|(k, v)| {
                (LAUNCH.contains(&k.as_str())
                    || matches!(
                        k.as_str(),
                        "manifest-version" | "mixinconfigs" | "implementation-title"
                    ))
                    && v.len() <= 4096
                    && plain(v)
            })
            && self.product_hints.0.iter().all(|(k, v)| {
                matches!(k.as_str(), "Sodium" | "OptiFine" | "Fabric Loader")
                    && (1..=32).contains(&v.len())
                    && v.iter().all(|s| text(s))
            })
    }

    fn direct_jvm_evidence(&self) -> bool {
        self.fabric.is_some()
            || self.class_entries > 0
            || self.launch_headers() > 0
            || self.jar_headers.0.contains_key("mixinconfigs")
    }
}

impl Archive {
    fn valid(&self) -> bool {
        // Paths and reason text are untrusted, opaque and never copied into output.
        if self.path.len() > 16_384
            || !(1..=32).contains(&self.reasons.len())
            || self.reasons.iter().any(|s| s.is_empty() || s.len() > 4096)
        {
            return false;
        }
        if let Some(info) = &self.evidence {
            let expected = if info.direct_jvm_evidence() {
                "unsupported"
            } else {
                "undetermined"
            };
            return self.status == "inspected" && self.compatibility == expected && info.valid();
        }
        matches!(
            self.status.as_str(),
            "invalid" | "ambiguous" | "limit_exceeded" | "unsupported_format" | "read_error"
        ) && self.compatibility == "not_assessed"
    }
}

// The serde struct visitor also accepts positional arrays. In v1 every
// array contains only strings or named objects. Reject non-object records
// here, and still parse the original bytes below to catch duplicate keys.
fn valid_shape(value: &serde_json::Value) -> bool {
    match value {
        serde_json::Value::Object(fields) => fields.values().all(valid_shape),
        serde_json::Value::Array(items) => items
            .iter()
            .all(|v| v.is_string() || (v.is_object() && valid_shape(v))),
        _ => true,
    }
}

pub fn parse(bytes: &[u8]) -> Result<Vec<Archive>, &'static str> {
    // Bound allocation amplification before deserializing millions of tiny values.
    if bytes
        .iter()
        .filter(|b| matches!(b, b',' | b'[' | b'{' | b':'))
        .take(350_001)
        .count()
        > 350_000
    {
        return Err("too many JSON separators");
    }
    if !serde_json::from_slice::<serde_json::Value>(bytes)
        .is_ok_and(|root| root.is_object() && valid_shape(&root))
    {
        return Err("expected named JSON records and v1 arrays");
    }
    let report: Report = serde_json::from_slice(bytes)
        .map_err(|_| "expected a complete v1 JSON report with distinct fields")?;
    if report.report_version != 1
        || report.target != "OpenVoxel native Rust tools"
        || !text(&report.scope)
    {
        return Err("unsupported report version or target");
    }
    let mut counts = Summary {
        requested: report.archives.len(),
        ..Summary::default()
    };
    if !(1..=MAX_INPUTS).contains(&counts.requested) {
        return Err("expected 1 to 16 archives");
    }
    let mut ids = BTreeSet::new();
    let mut duplicates = BTreeSet::new();
    for item in &report.archives {
        if !item.valid() {
            return Err("inconsistent status, compatibility, or metadata");
        }
        let Some(evidence) = &item.evidence else {
            counts.rejected += 1;
            continue;
        };
        counts.inspected += 1;
        if item.compatibility == "unsupported" {
            counts.unsupported += 1;
        } else {
            counts.undetermined += 1;
        }
        if let Some(f) = &evidence.fabric {
            for id in std::iter::once(&f.id).chain(&f.provides) {
                if !ids.insert(id) {
                    duplicates.insert(id);
                }
            }
        }
    }
    if counts != report.summary || !duplicates.into_iter().eq(report.repeated_fabric_ids.iter()) {
        return Err("summary counts or repeated ID list do not match the inputs");
    }
    Ok(report.archives)
}
