//! serde_json::Value normally keeps the last repeated key. Duplicates can
//! change a mod identity or hide a dependency, even inside a nested object.
use crate::{Check, Problem};
use serde::de::{Deserialize, Deserializer, Error, MapAccess, SeqAccess, Visitor};
use serde_json::{Map, Number, Value};
use std::fmt;

struct Unique(Value);
struct Reader;
const DUPLICATE: &str = "repeated JSON key";

impl<'de> Deserialize<'de> for Unique {
    fn deserialize<D: Deserializer<'de>>(input: D) -> Result<Self, D::Error> {
        input.deserialize_any(Reader)
    }
}

impl<'de> Visitor<'de> for Reader {
    type Value = Unique;
    fn expecting(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("JSON with distinct keys")
    }
    fn visit_unit<E: Error>(self) -> Result<Unique, E> {
        Ok(Unique(Value::Null))
    }
    fn visit_bool<E: Error>(self, v: bool) -> Result<Unique, E> {
        Ok(Unique(v.into()))
    }
    fn visit_str<E: Error>(self, v: &str) -> Result<Unique, E> {
        Ok(Unique(v.into()))
    }
    fn visit_i64<E: Error>(self, v: i64) -> Result<Unique, E> {
        Ok(Unique(v.into()))
    }
    fn visit_u64<E: Error>(self, v: u64) -> Result<Unique, E> {
        Ok(Unique(v.into()))
    }
    fn visit_f64<E: Error>(self, v: f64) -> Result<Unique, E> {
        Number::from_f64(v)
            .map(|n| Unique(Value::Number(n)))
            .ok_or_else(|| E::custom("invalid number"))
    }
    fn visit_seq<A: SeqAccess<'de>>(self, mut seq: A) -> Result<Unique, A::Error> {
        let mut list = Vec::new();
        while let Some(Unique(value)) = seq.next_element()? {
            list.push(value);
        }
        Ok(Unique(Value::Array(list)))
    }
    fn visit_map<A: MapAccess<'de>>(self, mut map: A) -> Result<Unique, A::Error> {
        let mut result = Map::new();
        while let Some(key) = map.next_key::<String>()? {
            if result.contains_key(&key) {
                return Err(A::Error::custom(DUPLICATE));
            }
            result.insert(key, map.next_value::<Unique>()?.0);
        }
        Ok(Unique(Value::Object(result)))
    }
}

pub(crate) fn object(bytes: &[u8], label: &str) -> Check<Map<String, Value>> {
    let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(bytes);
    let parsed = serde_json::from_slice::<Unique>(bytes).map_err(|error| {
        let at = format!(
            "{label} at line {}, column {}",
            error.line(),
            error.column()
        );
        if error.to_string().starts_with(DUPLICATE) {
            Problem::ambiguous(format!("Duplicate JSON key in {at}."))
        } else {
            Problem::invalid(format!("Invalid or excessively nested JSON in {at}."))
        }
    })?;
    match parsed.0 {
        Value::Object(map) => Ok(map),
        _ => Err(Problem::invalid(format!("{label} must be a JSON object."))),
    }
}
