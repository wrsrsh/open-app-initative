//! Fabric v1 metadata only. Preserve range alternatives and dependency kinds.
//! Nothing here evaluates version predicates or resolves any entrypoint.
use crate::archive::{Archive, is_plain, valid_file_path};
use crate::{Check, Problem, json};
use serde::Serialize;
use serde_json::{Map, Value};
use std::collections::{BTreeMap, BTreeSet};

type Object = Map<String, Value>;
type Dependencies = BTreeMap<String, BTreeMap<String, Vec<String>>>;
const MAX_ITEMS: usize = 256;

#[derive(Serialize)]
pub(crate) struct Fabric {
    pub id: String,
    pub version: String,
    pub name: String,
    pub environment: Vec<String>,
    pub provides: Vec<String>,
    pub language_adapters: BTreeMap<String, String>,
    pub dependencies: Dependencies,
    pub entrypoints: Vec<Entrypoint>,
    pub mixins: Vec<Mixin>,
    pub nested_jars: Vec<Member>,
    pub access_widener: Option<Member>,
    schema_version: u8,
}

#[derive(Serialize)]
pub(crate) struct Entrypoint {
    pub kind: String,
    pub adapter: String,
    pub value: String,
}

#[derive(Serialize)]
pub(crate) struct Member {
    pub file: String,
    pub present: bool,
}

#[derive(Serialize)]
pub(crate) struct Mixin {
    pub config: String,
    pub environment: Vec<String>,
    pub present: bool,
    pub details: Option<MixinInfo>,
}

#[derive(Serialize)]
pub(crate) struct MixinInfo {
    pub package: Option<String>,
    pub plugin: Option<String>,
    pub common: usize,
    pub client: usize,
    pub server: usize,
}

fn wrong(field: &str) -> Problem {
    Problem::invalid(format!(
        "Invalid or missing {field} in the selected metadata."
    ))
}

fn bounded(text: &str, field: &str) -> Check<String> {
    if text.len() > 1024 {
        return Err(Problem::limit(format!(
            "{field} exceeds 1,024 UTF-8 bytes."
        )));
    }
    if text.trim().is_empty() || !is_plain(text) {
        return Err(wrong(field));
    }
    Ok(text.to_owned())
}

fn text(value: &Value, field: &str) -> Check<String> {
    bounded(value.as_str().ok_or_else(|| wrong(field))?, field)
}

fn field(object: &Object, key: &str) -> Check<String> {
    text(object.get(key).ok_or_else(|| wrong(key))?, key)
}

fn optional(object: &Object, key: &str) -> Check<Option<String>> {
    object.get(key).map(|v| text(v, key)).transpose()
}

fn collection<'a>(v: &'a Value, key: &str, limit: usize) -> Check<&'a [Value]> {
    let array = v.as_array().ok_or_else(|| wrong(key))?;
    if array.len() > limit {
        return Err(Problem::limit(format!(
            "Too many {key} declarations. Limit is {limit}."
        )));
    }
    Ok(array)
}

fn elements<'a>(object: &'a Object, key: &str, limit: usize) -> Check<&'a [Value]> {
    match object.get(key) {
        None => Ok(&[]),
        Some(value) => collection(value, key, limit),
    }
}

fn alternatives(value: &Value, key: &str) -> Check<Vec<String>> {
    if value.is_string() {
        return Ok(vec![text(value, key)?]);
    }
    let values = collection(value, key, 32)?;
    if values.is_empty() {
        return Err(wrong(key));
    }
    values.iter().map(|item| text(item, key)).collect()
}

fn environment(map: &Object) -> Check<Vec<String>> {
    let Some(env) = map.get("environment") else {
        return Ok(vec!["*".into()]);
    };
    let values = alternatives(env, "environment")?;
    if values
        .iter()
        .any(|s| !matches!(s.as_str(), "*" | "client" | "server"))
    {
        return Err(wrong("environment"));
    }
    Ok(values)
}

fn mod_id(id: &str) -> Check<String> {
    if !(2..=64).contains(&id.len())
        || !id.as_bytes()[0].is_ascii_lowercase()
        || !id
            .bytes()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || matches!(c, b'_' | b'-'))
    {
        return Err(wrong("Fabric mod identifier"));
    }
    Ok(id.to_owned())
}

fn dependencies(map: &Object) -> Check<Dependencies> {
    let mut groups = BTreeMap::new();
    let mut count = 0;
    for kind in ["depends", "recommends", "suggests", "conflicts", "breaks"] {
        let Some(declarations) = map.get(kind) else {
            continue;
        };
        let items = declarations.as_object().ok_or_else(|| wrong(kind))?;
        count += items.len();
        if count > MAX_ITEMS {
            return Err(Problem::limit("Over 256 dependency declarations."));
        }
        let mut ranges = BTreeMap::new();
        for (id, value) in items {
            ranges.insert(mod_id(id)?, alternatives(value, kind)?);
        }
        groups.insert(kind.to_owned(), ranges);
    }
    Ok(groups)
}

fn aliases(map: &Object, primary: &str) -> Check<Vec<String>> {
    let mut aliases = BTreeSet::new();
    for value in elements(map, "provides", MAX_ITEMS)? {
        let id = mod_id(&text(value, "provides")?)?;
        if id == primary || !aliases.insert(id) {
            return Err(Problem::ambiguous(
                "A Fabric alias repeats a provided or primary ID.",
            ));
        }
    }
    Ok(aliases.into_iter().collect())
}

fn adapters(map: &Object) -> Check<BTreeMap<String, String>> {
    let mut adapters = BTreeMap::new();
    if let Some(raw) = map.get("languageAdapters") {
        let declarations = raw.as_object().ok_or_else(|| wrong("languageAdapters"))?;
        if declarations.len() > MAX_ITEMS {
            return Err(Problem::limit("Over 256 language adapters."));
        }
        for (name, class) in declarations {
            adapters.insert(
                bounded(name, "adapter name")?,
                text(class, "adapter class")?,
            );
        }
    }
    Ok(adapters)
}

fn entrypoints(map: &Object) -> Check<Vec<Entrypoint>> {
    let mut result = Vec::new();
    let Some(raw) = map.get("entrypoints") else {
        return Ok(result);
    };
    let groups = raw.as_object().ok_or_else(|| wrong("entrypoints"))?;
    if groups.len() > MAX_ITEMS {
        return Err(Problem::limit("Over 256 entrypoint groups."));
    }
    for (kind, items) in groups {
        let kind = bounded(kind, "entrypoint kind")?;
        for item in collection(items, "entrypoints", MAX_ITEMS)? {
            if result.len() >= MAX_ITEMS {
                return Err(Problem::limit("Over 256 entrypoints."));
            }
            let (value, adapter) = if let Some(obj) = item.as_object() {
                let adapter = match obj.get("adapter") {
                    None => "default".to_owned(),
                    Some(v) if v.as_str() == Some("") => "default".to_owned(),
                    Some(v) => text(v, "adapter")?,
                };
                (field(obj, "value")?, adapter)
            } else {
                (text(item, "entrypoint")?, "default".to_owned())
            };
            result.push(Entrypoint {
                kind: kind.clone(),
                adapter,
                value,
            });
        }
    }
    Ok(result)
}

fn member(archive: &Archive, file: String) -> Check<Member> {
    if !valid_file_path(&file) {
        return Err(Problem::ambiguous("Noncanonical metadata reference path."));
    }
    Ok(Member {
        present: archive.contains(&file),
        file,
    })
}

fn mixin_info(bytes: &[u8]) -> Check<MixinInfo> {
    let object = json::object(bytes, "Mixin config")?;
    let count = |key: &str| -> Check<usize> {
        let list = elements(&object, key, 1024)?;
        for value in list {
            text(value, "Mixin class name")?;
        }
        Ok(list.len())
    };
    Ok(MixinInfo {
        package: optional(&object, "package")?,
        plugin: optional(&object, "plugin")?,
        common: count("mixins")?,
        client: count("client")?,
        server: count("server")?,
    })
}

fn mixins(archive: &mut Archive, object: &Object) -> Check<Vec<Mixin>> {
    let mut references = Vec::new();
    let mut seen = BTreeSet::new();
    for value in elements(object, "mixins", 32)? {
        let (config, environment) = if let Some(details) = value.as_object() {
            (field(details, "config")?, environment(details)?)
        } else {
            (text(value, "Mixin config")?, vec!["*".to_owned()])
        };
        if !valid_file_path(&config) || config == "fabric.mod.json" || !seen.insert(config.clone())
        {
            return Err(Problem::ambiguous(
                "Repeated, self-referential or noncanonical Mixin config path.",
            ));
        }
        let present = archive.contains(&config);
        let details = if config.ends_with(".json") {
            archive
                .metadata(&config)?
                .as_deref()
                .map(mixin_info)
                .transpose()?
        } else {
            None
        };
        references.push(Mixin {
            config,
            environment,
            present,
            details,
        });
    }
    Ok(references)
}

impl Fabric {
    pub(crate) fn read(archive: &mut Archive) -> Check<Option<Self>> {
        let Some(bytes) = archive.metadata("fabric.mod.json")? else {
            return Ok(None);
        };
        let object = json::object(&bytes, "fabric.mod.json")?;
        match object.get("schemaVersion") {
            Some(value) if value.as_u64() == Some(1) => {}
            None => {
                return Err(Problem::unsupported(
                    "A missing schemaVersion denotes legacy Fabric schema 0. Only schema 1 is inspected.",
                ));
            }
            Some(value) if value.is_u64() => {
                return Err(Problem::unsupported(
                    "Only Fabric schema version 1 is inspected.",
                ));
            }
            _ => return Err(wrong("schemaVersion")),
        }
        let id = mod_id(&field(&object, "id")?)?;
        let provides = aliases(&object, &id)?;
        let mut nested_jars = Vec::new();
        for jar in elements(&object, "jars", 64)? {
            let record = jar.as_object().ok_or_else(|| wrong("nested JAR"))?;
            let file = field(record, "file")?;
            nested_jars.push(member(archive, file)?);
        }
        let access_widener = optional(&object, "accessWidener")?
            .map(|path| member(archive, path))
            .transpose()?;
        Ok(Some(Fabric {
            schema_version: 1,
            name: optional(&object, "name")?.unwrap_or_else(|| id.clone()),
            id,
            version: field(&object, "version")?,
            environment: environment(&object)?,
            provides,
            language_adapters: adapters(&object)?,
            dependencies: dependencies(&object)?,
            entrypoints: entrypoints(&object)?,
            mixins: mixins(archive, &object)?,
            nested_jars,
            access_widener,
        }))
    }
}
