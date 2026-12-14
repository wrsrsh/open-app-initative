//! Generate tiny metadata-only ZIP fixtures. Opaque placeholders are deliberately
//! not valid classes or nested archives. No vendor files or JVM are needed.
use flate2::Compression;
use flate2::write::DeflateEncoder;
use serde_json::Value;
use std::fs;
use std::io::Write;
use std::path::PathBuf;
use std::process::{Command, Output};
use std::sync::atomic::{AtomicU64, Ordering};

pub const ROOT: &str = "fabric.mod.json";
pub const SIMPLE: &str = r#"{"schemaVersion":1,"id":"demo","version":"1.2"}"#;

pub struct Member {
    name: String,
    pub content: Vec<u8>,
    pub flags: u16,
    pub method: u16,
    pub size: u32,
    pub crc: u32,
    pub extra: Vec<u8>,
    signed_descriptor: bool,
}

impl Member {
    pub fn new(name: &str, data: impl AsRef<[u8]>) -> Self {
        let content = data.as_ref().to_vec();
        Self {
            name: name.into(),
            crc: crc32fast::hash(&content),
            size: content.len() as u32,
            content,
            method: 0,
            flags: 0x0800,
            extra: Vec::new(),
            signed_descriptor: false,
        }
    }

    pub fn compressed(mut self) -> Self {
        let mut writer = DeflateEncoder::new(Vec::new(), Compression::fast());
        writer.write_all(&self.content).unwrap();
        self.content = writer.finish().unwrap();
        self.method = 8;
        self
    }

    pub fn streamed(mut self, signed: bool) -> Self {
        self.flags |= 8;
        self.signed_descriptor = signed;
        self
    }
}

pub fn set16(data: &mut [u8], at: usize, value: u16) {
    data[at..at + 2].copy_from_slice(&value.to_le_bytes());
}
pub fn set32(data: &mut [u8], at: usize, value: u32) {
    data[at..at + 4].copy_from_slice(&value.to_le_bytes());
}

pub fn zip(members: &[Member]) -> Vec<u8> {
    let mut archive = Vec::new();
    let mut directory = Vec::new();
    for item in members {
        let mut local = [0u8; 30];
        let mut central = [0u8; 46];
        set32(&mut local, 0, 0x04034b50);
        set16(&mut local, 4, 20);
        set16(&mut local, 6, item.flags);
        set16(&mut local, 8, item.method);
        set32(&mut local, 14, item.crc);
        set32(&mut local, 18, item.content.len() as u32);
        set32(&mut local, 22, item.size);
        set16(&mut local, 26, item.name.len() as u16);
        set16(&mut local, 28, item.extra.len() as u16);
        set32(&mut central, 0, 0x02014b50);
        set16(&mut central, 4, 0x0314);
        central[6..32].copy_from_slice(&local[4..30]);
        set32(&mut central, 42, archive.len() as u32);
        directory.extend_from_slice(&central);
        directory.extend_from_slice(item.name.as_bytes());
        directory.extend_from_slice(&item.extra);
        if item.flags & 8 != 0 {
            local[14..26].fill(0);
        }
        archive.extend_from_slice(&local);
        archive.extend_from_slice(item.name.as_bytes());
        archive.extend_from_slice(&item.extra);
        archive.extend_from_slice(&item.content);
        if item.flags & 8 != 0 {
            if item.signed_descriptor {
                archive.extend_from_slice(&0x08074b50u32.to_le_bytes());
            }
            archive.extend_from_slice(&central[16..28]);
        }
    }
    let mut end = [0u8; 22];
    set32(&mut end, 0, 0x06054b50);
    set16(&mut end, 8, members.len() as u16);
    set16(&mut end, 10, members.len() as u16);
    set32(&mut end, 12, directory.len() as u32);
    set32(&mut end, 16, archive.len() as u32);
    archive.extend(directory);
    archive.extend(end);
    archive
}

pub struct Lab {
    pub root: PathBuf,
}

impl Lab {
    pub fn new() -> Self {
        static SEQUENCE: AtomicU64 = AtomicU64::new(0);
        let id = SEQUENCE.fetch_add(1, Ordering::Relaxed);
        let root =
            std::env::temp_dir().join(format!("voxel-report-test-{}-{id}", std::process::id()));
        fs::create_dir(&root).unwrap();
        Self { root }
    }

    pub fn write(&self, name: &str, data: &[u8]) {
        fs::write(self.root.join(name), data).unwrap();
    }

    pub fn run(&self, args: &[&str], code: i32) -> Output {
        let output = Command::new(env!("CARGO_BIN_EXE_voxel-mod-report"))
            .args(args)
            .current_dir(&self.root)
            .output()
            .unwrap();
        assert_eq!(
            output.status.code(),
            Some(code),
            "args={args:?}\nstdout={}\nstderr={}",
            String::from_utf8_lossy(&output.stdout),
            String::from_utf8_lossy(&output.stderr)
        );
        output
    }

    pub fn item(&self, bytes: &[u8], expected: &str) -> Value {
        self.write("input.jar", bytes);
        let result = self.run(&["--json", "input.jar"], i32::from(expected != "inspected"));
        let report: Value = serde_json::from_slice(&result.stdout).unwrap();
        let item = &report["archives"][0];
        assert_eq!(item["status"], expected, "{item}");
        if expected != "inspected" {
            assert_eq!(item["compatibility"], "not_assessed");
            assert!(item["evidence"].is_null());
            assert!(item["reasons"][0].is_string());
        }
        item.clone()
    }

    pub fn manifest(&self, json: &str, expected: &str) -> Value {
        self.item(&zip(&[Member::new(ROOT, json)]), expected)
    }
}

impl Drop for Lab {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.root);
    }
}
