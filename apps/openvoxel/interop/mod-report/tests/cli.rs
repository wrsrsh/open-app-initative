mod support;

use serde_json::{Value, json};
use std::fs;
use support::{Lab, Member, ROOT, SIMPLE, set16, set32, zip};

#[test]
fn fabric_reports_ranges_adapters_and_mixin_side_counts() {
    let lab = Lab::new();
    let manifest = json!({
        "schemaVersion": 1, "id": "demo_project", "version": "release-7", "name":"Café",
        "environment":["client","server"],
        "entrypoints":{"main":["example.Main",{"adapter":"other","value":"example.Other"}],
                       "client":[{"value":"example.Client"}]},
        "depends":{"java":">=21","fabricloader":">=0.15","minecraft":["1.20.x",">=1.21 <1.22"]},
        "recommends":{"fixture":"*"}, "breaks":{"broken":"<2"},
        "suggests":{"extra":"9.x"}, "conflicts":{"legacy":["1","2"]},
        "mixins":["common.json",{"config":"side.mixins.json","environment":"client"}],
        "jars":[{"file":"META-INF/jars/helper.jar"}],
        "accessWidener":"demo.accesswidener",
        "custom":{"ignore":[null,3.25,-3,true,false]}
    });
    let bytes = zip(&[
        Member::new(ROOT, manifest.to_string())
            .compressed()
            .streamed(true),
        Member::new(
            "common.json",
            r#"{"package":"fixture","mixins":["A","B"],"server":["C"]}"#,
        ),
        Member::new(
            "side.mixins.json",
            r#"{"plugin":"fixture.Side","client":["D"]}"#,
        )
        .compressed()
        .streamed(false),
        Member::new("META-INF/jars/helper.jar", b"opaque"),
        Member::new("demo.accesswidener", b""),
        Member::new("fixture/Empty.class", b""),
    ]);
    let item = lab.item(&bytes, "inspected");
    assert_eq!(item["compatibility"], "unsupported");
    let info = &item["evidence"];
    assert_eq!(info["entries"], 6);
    assert_eq!(info["class_entries"], 1);
    assert_eq!(info["nested_jar_entries"], 1);
    let f = &info["fabric"];
    assert_eq!(f["id"], "demo_project");
    assert_eq!(f["version"], "release-7");
    assert_eq!(f["name"], "Café");
    assert_eq!(f["environment"], json!(["client", "server"]));
    assert_eq!(
        f["dependencies"]["depends"]["minecraft"],
        json!(["1.20.x", ">=1.21 <1.22"])
    );
    assert_eq!(f["dependencies"]["depends"]["java"], json!([">=21"]));
    assert_eq!(f["dependencies"]["conflicts"]["legacy"], json!(["1", "2"]));
    assert_eq!(f["dependencies"].as_object().unwrap().len(), 5);
    assert_eq!(f["entrypoints"][0]["adapter"], "default");
    assert_eq!(f["entrypoints"][2]["adapter"], "other");
    assert_eq!(f["mixins"][0]["details"]["common"], 2);
    assert_eq!(f["mixins"][0]["details"]["server"], 1);
    assert_eq!(f["mixins"][1]["details"]["plugin"], "fixture.Side");
    assert_eq!(f["mixins"][1]["details"]["client"], 1);
    assert_eq!(f["mixins"][1]["environment"], json!(["client"]));
    assert_eq!(f["nested_jars"][0]["present"], true);
    assert_eq!(f["access_widener"]["present"], true);
    let text = String::from_utf8(lab.run(&["input.jar"], 0).stdout).unwrap();
    assert!(text.contains("depends minecraft: 1.20.x OR >=1.21 <1.22"));
    assert!(text.contains("2 common, 0 client, 1 server"));
    assert!(text.contains("cannot run here unmodified"));
}

#[test]
fn absent_references_are_distinct_from_an_empty_config() {
    let lab = Lab::new();
    let manifest = r#"{"schemaVersion":1,"id":"spec","version":"1","environment":"client",
        "mixins":["missing.json","empty.json"],"jars":[{"file":"lost.jar"}],"accessWidener":"absent"}"#;
    let result = lab.item(
        &zip(&[Member::new(ROOT, manifest), Member::new("empty.json", "{}")]),
        "inspected",
    );
    let f = &result["evidence"]["fabric"];
    assert_eq!(f["mixins"][0]["present"], false);
    assert!(f["mixins"][0]["details"].is_null());
    assert_eq!(f["mixins"][1]["details"]["client"], 0);
    assert_eq!(f["nested_jars"][0]["present"], false);
    assert_eq!(f["access_widener"]["present"], false);
    assert!(result["reasons"].to_string().contains("missing"));
    assert!(result["reasons"].to_string().contains("client-only"));
}

#[test]
fn loader_markers_do_not_turn_dependencies_into_installations() {
    let lab = Lab::new();
    let doc = r#"{"schemaVersion":1,"id":"fabricloader","version":"0.test"}"#;
    let result = lab.item(
        &zip(&[
            Member::new(ROOT, doc),
            Member::new("META-INF/MANIFEST.MF",
                "Manifest-Version: 1.0\r\nMain-Class: net.fabricmc.loader.impl.launch.server.FabricServerLauncher\r\n\r\n"),
        ]),
        "inspected",
    );
    assert_eq!(result["compatibility"], "unsupported");
    let hints = &result["evidence"]["product_hints"]["Fabric Loader"];
    assert_eq!(hints.as_array().unwrap().len(), 2);
    assert!(result["reasons"].to_string().contains("class loader"));

    let other = lab.manifest(r#"{"schemaVersion":1,"id":"another","version":"1","depends":{"fabricloader":"*"},"provides":["fabricloader"]}"#, "inspected");
    assert_eq!(other["evidence"]["product_hints"], json!({}));
    let decoy = lab.item(
        &zip(&[Member::new("META-INF/MANIFEST.MF",
            "Manifest-Version: 1.0\r\nMain-Class: net.fabricmc.loader.impl.launcher.Unrelated\r\n\r\n")]),
        "inspected",
    );
    assert_eq!(decoy["evidence"]["product_hints"], json!({}));
}

#[test]
fn product_specific_blockers_require_direct_evidence() {
    let lab = Lab::new();
    let sodium = lab.item(
        &zip(&[
            Member::new(ROOT, r#"{"schemaVersion":1,"id":"sodium","version":"0","mixins":["preview.mixins.json"]}"#),
            Member::new("preview.mixins.json", "{}"),
        ]),
        "inspected",
    );
    assert!(sodium["reasons"].to_string().contains("renderer"));
    let tweak = lab.item(
        &zip(&[Member::new(
            "META-INF/MANIFEST.MF",
            "Manifest-Version: 1.0\r\nTweakClass: optifine.LocalTweak\r\n\r\n",
        )]),
        "inspected",
    );
    assert!(tweak["reasons"].to_string().contains("tweak class"));
    let weak = lab.item(
        &zip(&[
            Member::new("sodium.mixins.json", "{}"),
            Member::new("optifine/Example.class", ""),
        ]),
        "inspected",
    );
    let reasons = weak["reasons"].to_string();
    assert!(!reasons.contains("renderer") && !reasons.contains("tweak class"));
}

#[test]
fn fabric_id_and_both_sodium_namespaces_are_hints() {
    let lab = Lab::new();
    let doc = r#"{"schemaVersion":1,"id":"sodium","version":"synthetic"}"#;
    let result = lab.item(
        &zip(&[
            Member::new(ROOT, doc),
            Member::new("net/caffeinemc/mods/sodium/Placeholder.class", ""),
            Member::new("me/jellysquid/mods/sodium/Placeholder.class", ""),
            Member::new("sodium.mixins.json", "{}"),
        ]),
        "inspected",
    );
    let hints = &result["evidence"]["product_hints"];
    assert_eq!(hints["Sodium"].as_array().unwrap().len(), 4);
    assert!(hints.get("OptiFine").is_none());
    assert_eq!(result["evidence"]["fabric"]["environment"], json!(["*"]));
}

#[test]
fn folded_jar_headers_and_conflicting_product_markers() {
    let lab = Lab::new();
    let jar = "Manifest-Version: 1.0\r\nMain-Class: optifine.\r\n Installer\r\nMixinConfigs: demo.json\r\n\r\nName: ignored\r\nImplementation-Title: ignored\r\n";
    let result = lab.item(
        &zip(&[
            Member::new("META-INF/MANIFEST.MF", jar).compressed(),
            Member::new("net/optifine/Marker.class", ""),
            Member::new("sodium.mixins.json", "{}"),
        ]),
        "inspected",
    );
    let f = &result["evidence"];
    assert_eq!(f["jar_headers"]["main-class"], "optifine.Installer");
    assert!(f["jar_headers"].get("implementation-title").is_none());
    assert_eq!(f["product_hints"]["OptiFine"].as_array().unwrap().len(), 2);
    assert!(result["reasons"].to_string().contains("Several products"));
    assert!(result["reasons"].to_string().contains("Mixin declarations"));
}

#[test]
fn resources_dependencies_and_filenames_do_not_identify_an_installation() {
    let lab = Lab::new();
    let doc = r#"{"schemaVersion":1,"id":"other","version":"1","depends":{"sodium":"*","optifine":"*"},"name":"Sodium"}"#;
    let item = lab.manifest(doc, "inspected");
    assert_eq!(item["evidence"]["product_hints"], json!({}));
    lab.write(
        "OptiFine-sodium.jar",
        &zip(&[
            Member::new("assets/example/optifine/readme", ""),
            Member::new("other/fabric.mod.json", "invalid and ignored"),
        ]),
    );
    let report: Value =
        serde_json::from_slice(&lab.run(&["--json", "OptiFine-sodium.jar"], 0).stdout).unwrap();
    assert_eq!(
        report["archives"][0]["evidence"]["product_hints"],
        json!({})
    );
    assert_eq!(report["archives"][0]["compatibility"], "undetermined");
}

#[test]
fn class_bodies_and_nested_archives_are_never_decoded_or_extracted() {
    let lab = Lab::new();
    let mut opaque = Member::new("inside/opaque.class", b"invalid deflate");
    opaque.method = 8;
    opaque.size = 900_000_000;
    let doc = r#"{"schemaVersion":1,"id":"demo","version":"1","mixins":["inside/opaque.class"]}"#;
    let item = lab.item(
        &zip(&[
            opaque,
            Member::new(ROOT, doc),
            Member::new("nested.jar", b"not a zip"),
        ]),
        "inspected",
    );
    assert_eq!(item["evidence"]["class_entries"], 1);
    assert_eq!(item["evidence"]["nested_jar_entries"], 1);
    assert_eq!(item["evidence"]["fabric"]["mixins"][0]["present"], true);
    assert!(item["evidence"]["fabric"]["mixins"][0]["details"].is_null());
    assert_eq!(fs::read_dir(&lab.root).unwrap().count(), 1);
    let raw = lab.item(&zip(&[Member::new("placeholder.class", "")]), "inspected");
    assert_eq!(raw["compatibility"], "unsupported");
    assert!(raw["evidence"]["fabric"].is_null());
}

#[test]
fn unsupported_schemas_are_not_reported_as_current_fabric() {
    let lab = Lab::new();
    for json in [
        r#"{"id":"legacy"}"#,
        r#"{"schemaVersion":0}"#,
        r#"{"schemaVersion":2}"#,
    ] {
        lab.manifest(json, "unsupported_format");
    }
    for json in [
        r#"{"schemaVersion":"1"}"#,
        r#"{"schemaVersion":1,"version":"1"}"#,
        r#"{"schemaVersion":1,"id":"Bad","version":"1"}"#,
        r#"{"schemaVersion":1,"id":"x","version":"1"}"#,
        r#"{"schemaVersion":1,"id":"ok","version":""}"#,
        r#"{"schemaVersion":1,"id":"ok","version":"1"} {}"#,
        "[]",
        "[",
        "",
    ] {
        lab.manifest(json, "invalid");
    }
}

#[test]
fn reject_duplicate_json_keys_at_every_depth_including_escaped_aliases() {
    let lab = Lab::new();
    for doc in [
        r#"{"id":"one","\u0069d":"two"}"#,
        r#"{"custom":[{"k":true,"k":0}]}"#,
        r#"{"depends":{"foo":"a","foo":"b"}}"#,
    ] {
        lab.manifest(doc, "ambiguous");
    }
    let doc = r#"{"schemaVersion":1,"id":"mod","version":"1","mixins":["cfg.json"]}"#;
    lab.item(
        &zip(&[
            Member::new(ROOT, doc),
            Member::new("cfg.json", r#"{"client":[],"client":[]}"#),
        ]),
        "ambiguous",
    );
}

#[test]
fn reject_inconsistent_declaration_shapes_and_control_sequences() {
    let lab = Lab::new();
    for (key, value) in [
        ("entrypoints", json!({"main":"bad"})),
        ("entrypoints", json!({"main":[{"adapter":"missing-value"}]})),
        ("depends", json!({"fixture":[]})),
        ("depends", json!({"invalid!":"*"})),
        ("depends", json!({"ok":[42]})),
        ("mixins", json!([{"config":null}])),
        ("environment", json!("proxy")),
        ("jars", json!(["bad.jar"])),
        ("name", json!("\u{1b}[1m")),
        ("name", json!("title\u{202e}reversed")),
    ] {
        let mut manifest: Value = serde_json::from_str(SIMPLE).unwrap();
        manifest[key] = value;
        lab.manifest(&manifest.to_string(), "invalid");
    }
    let nested = format!("{}0{}", "[".repeat(256), "]".repeat(256));
    lab.manifest(&nested, "invalid");
}

#[test]
fn reject_unsafe_or_repeated_metadata_references() {
    let lab = Lab::new();
    for values in [
        json!(["../mixin.json"]),
        json!(["fabric.mod.json"]),
        json!(["a.json", "a.json"]),
    ] {
        let mut doc: Value = serde_json::from_str(SIMPLE).unwrap();
        doc["mixins"] = values;
        lab.manifest(&doc.to_string(), "ambiguous");
    }
    let doc =
        r#"{"schemaVersion":1,"id":"demo","version":"1","jars":[{"file":"/tmp/unsafe.jar"}]}"#;
    lab.manifest(doc, "ambiguous");
}

#[test]
fn reject_duplicate_jar_headers_and_unbound_continuations() {
    let lab = Lab::new();
    for (value, code) in [
        ("Main-Class: one\nmain-class: two\n", "ambiguous"),
        (" stray\n", "invalid"),
        ("bad-line\n", "invalid"),
        ("Main-Class:value", "invalid"),
    ] {
        lab.item(&zip(&[Member::new("META-INF/MANIFEST.MF", value)]), code);
    }
}

#[test]
fn metadata_size_boundary_crc_and_aggregate_budget() {
    let lab = Lab::new();
    let mut root = SIMPLE.as_bytes().to_vec();
    root.resize(128 * 1024, b' ');
    lab.item(&zip(&[Member::new(ROOT, &root).compressed()]), "inspected");
    root.push(b' ');
    lab.item(
        &zip(&[Member::new(ROOT, &root).compressed()]),
        "limit_exceeded",
    );
    let mut bad = Member::new(ROOT, SIMPLE);
    bad.crc ^= 1;
    lab.item(&zip(&[bad]), "invalid");

    let mut config = b"{}".to_vec();
    config.resize(128 * 1024, b' ');
    let names: Vec<_> = (0..4).map(|i| format!("{i}.json")).collect();
    let mut doc: Value = serde_json::from_str(SIMPLE).unwrap();
    doc["mixins"] = json!(names);
    let mut members = vec![Member::new(ROOT, doc.to_string())];
    members.extend(
        names
            .iter()
            .map(|name| Member::new(name, &config).compressed()),
    );
    lab.item(&zip(&members), "limit_exceeded");
}

#[test]
fn dishonest_deflate_size_trailing_data_and_truncation_are_rejected() {
    let lab = Lab::new();
    let mut root = SIMPLE.as_bytes().to_vec();
    root.resize(256 * 1024, b' ');
    let mut small = Member::new(ROOT, root).compressed();
    small.size = 24;
    lab.item(&zip(&[small]), "invalid");
    let mut trailing = Member::new(ROOT, SIMPLE).compressed();
    trailing.content.extend_from_slice(b"extra");
    lab.item(&zip(&[trailing]), "invalid");
    let mut short = Member::new(ROOT, SIMPLE).compressed();
    short.content.truncate(3);
    lab.item(&zip(&[short]), "invalid");
}

#[test]
fn bound_counts_names_and_request_sizes() {
    let lab = Lab::new();
    let mut doc: Value = serde_json::from_str(SIMPLE).unwrap();
    doc["mixins"] = json!((0..33).map(|i| format!("{i}.json")).collect::<Vec<_>>());
    lab.manifest(&doc.to_string(), "limit_exceeded");
    lab.item(&zip(&[Member::new(&"x".repeat(1024), "")]), "inspected");
    lab.item(
        &zip(&[Member::new(&"x".repeat(1025), "")]),
        "limit_exceeded",
    );
    let mut count = zip(&[]);
    set16(&mut count, 8, 16_385);
    set16(&mut count, 10, 16_385);
    lab.item(&count, "limit_exceeded");
    let mut directory = zip(&[]);
    set32(&mut directory, 12, 8 * 1024 * 1024 + 1);
    lab.item(&directory, "limit_exceeded");
    let mut member = Member::new(ROOT, SIMPLE);
    member.extra = vec![0; 4097];
    lab.item(&zip(&[member]), "limit_exceeded");
    let big = fs::File::create(lab.root.join("oversize.jar")).unwrap();
    big.set_len(256 * 1024 * 1024 + 1).unwrap();
    let report: Value =
        serde_json::from_slice(&lab.run(&["--json", "oversize.jar"], 1).stdout).unwrap();
    assert_eq!(report["archives"][0]["status"], "limit_exceeded");
    lab.run(&["input.jar"; 17], 2);
}

#[test]
fn noncanonical_names_duplicate_entries_and_zip_aliases() {
    let lab = Lab::new();
    for path in [
        "../entry",
        "./name",
        "drive:file",
        "a\\b",
        "/absolute",
        "a//b",
        "FABRIC.MOD.JSON",
        "META-INF/manifest.mf",
        "fabric.mod.json/",
        "a\0b",
        "a\u{1b}b",
    ] {
        lab.item(&zip(&[Member::new(path, "")]), "ambiguous");
    }
    lab.item(
        &zip(&[Member::new(ROOT, SIMPLE), Member::new(ROOT, SIMPLE)]),
        "ambiguous",
    );
    lab.item(
        &zip(&[Member::new("folder", ""), Member::new("folder/file", "")]),
        "ambiguous",
    );
    let mut alternate = Member::new(ROOT, SIMPLE);
    alternate.extra = vec![0x75, 0x70, 0, 0];
    lab.item(&zip(&[alternate]), "ambiguous");
}

#[test]
fn local_and_central_headers_and_descriptors_must_match() {
    let lab = Lab::new();
    let mut renamed = zip(&[Member::new(ROOT, SIMPLE)]);
    renamed[30] = b'X';
    lab.item(&renamed, "ambiguous");
    let mut changed = zip(&[Member::new(ROOT, SIMPLE)]);
    changed[14] ^= 4;
    lab.item(&changed, "ambiguous");
    let mut descriptor = zip(&[Member::new(ROOT, SIMPLE).streamed(true)]);
    descriptor[30 + ROOT.len() + SIMPLE.len() + 4] ^= 4;
    lab.item(&descriptor, "ambiguous");
    let mut overlap = zip(&[Member::new(ROOT, SIMPLE), Member::new("next", "")]);
    let at = 30 + ROOT.len() + SIMPLE.len() + 30 + 4 + 46 + ROOT.len() + 42;
    set32(&mut overlap, at, 1);
    lab.item(&overlap, "ambiguous");
}

#[test]
fn reject_unsupported_container_profiles_and_special_files() {
    let lab = Lab::new();
    let mut encrypted = Member::new(ROOT, SIMPLE);
    encrypted.flags |= 1;
    lab.item(&zip(&[encrypted]), "unsupported_format");
    let mut method = Member::new(ROOT, SIMPLE);
    method.method = 12;
    lab.item(&zip(&[method]), "unsupported_format");
    let mut zip64 = zip(&[]);
    set32(&mut zip64, 16, u32::MAX);
    lab.item(&zip64, "unsupported_format");
    let mut disks = zip(&[]);
    set16(&mut disks, 4, 1);
    lab.item(&disks, "unsupported_format");
    let mut link = zip(&[Member::new(ROOT, SIMPLE)]);
    set16(&mut link, 30 + ROOT.len() + SIMPLE.len() + 40, 0o120777);
    lab.item(&link, "unsupported_format");
}

#[test]
fn every_truncated_prefix_rejects_cleanly() {
    let lab = Lab::new();
    let archive = zip(&[Member::new(ROOT, SIMPLE).compressed().streamed(true)]);
    for chunk in (0..archive.len()).collect::<Vec<_>>().chunks(16) {
        let names: Vec<_> = chunk
            .iter()
            .map(|&n| {
                let name = format!("prefix-{n}.jar");
                lab.write(&name, &archive[..n]);
                name
            })
            .collect();
        let mut arguments = vec!["--json"];
        arguments.extend(names.iter().map(String::as_str));
        let data: Value = serde_json::from_slice(&lab.run(&arguments, 1).stdout).unwrap();
        assert_eq!(data["summary"]["rejected"], chunk.len());
    }
}

#[test]
fn comment_is_accepted_but_multiple_possible_end_records_are_ambiguous() {
    let lab = Lab::new();
    let mut archive = zip(&[]);
    set16(&mut archive, 20, 3);
    archive.extend_from_slice(b"foo");
    lab.item(&archive, "inspected");
    let mut two = zip(&[]);
    set16(&mut two, 20, 22);
    two.extend(zip(&[]));
    lab.item(&two, "ambiguous");
    lab.item(b"plain text", "invalid");
}

#[test]
fn batch_reports_partial_failure_and_duplicate_ids_in_input_order() {
    let lab = Lab::new();
    lab.write("one.jar", &zip(&[Member::new(ROOT, SIMPLE)]));
    lab.write("two.zip", &zip(&[Member::new(ROOT, SIMPLE).compressed()]));
    lab.write("empty.zip", &zip(&[]));
    let args = ["--json", "one.jar", "missing.jar", "empty.zip", "two.zip"];
    let output = lab.run(&args, 1);
    assert!(output.stderr.is_empty());
    assert_eq!(lab.run(&args, 1).stdout, output.stdout);
    let data: Value = serde_json::from_slice(&output.stdout).unwrap();
    assert_eq!(data["report_version"], 1);
    assert_eq!(
        data["summary"],
        json!({"requested":4,"inspected":3,"rejected":1,"unsupported":2,"undetermined":1})
    );
    assert_eq!(data["repeated_fabric_ids"], json!(["demo"]));
    assert_eq!(data["archives"][1]["status"], "read_error");
    assert_eq!(data["archives"][2]["path"], "empty.zip");
    assert_eq!(data["archives"][3]["evidence"]["fabric"]["id"], "demo");
}

#[test]
fn both_report_formats_write_only_new_files_and_never_replace_the_input() {
    let lab = Lab::new();
    let bytes = zip(&[Member::new(ROOT, SIMPLE)]);
    lab.write("one.jar", &bytes);
    let stdout = lab.run(&["one.jar"], 0).stdout;
    assert!(
        lab.run(&["-o", "report.txt", "one.jar"], 0)
            .stdout
            .is_empty()
    );
    assert_eq!(fs::read(lab.root.join("report.txt")).unwrap(), stdout);
    let json = lab.run(&["--json", "one.jar"], 0).stdout;
    assert!(
        lab.run(&["--json", "--output", "report.json", "one.jar"], 0)
            .stdout
            .is_empty()
    );
    assert_eq!(fs::read(lab.root.join("report.json")).unwrap(), json);
    lab.run(&["-o", "report.json", "one.jar"], 2);
    lab.run(&["-o", "one.jar", "one.jar"], 2);
    assert_eq!(fs::read(lab.root.join("one.jar")).unwrap(), bytes);
    assert_eq!(fs::read(lab.root.join("report.json")).unwrap(), json);
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        assert_eq!(
            fs::metadata(lab.root.join("report.json"))
                .unwrap()
                .permissions()
                .mode()
                & 0o077,
            0
        );
    }
}

#[test]
fn usage_unknown_option_dash_name_and_directory() {
    let lab = Lab::new();
    lab.run(&[], 2);
    lab.run(&["--bad"], 2);
    lab.run(&["-o"], 2);
    lab.run(&["--output", "one", "--output", "two", "unknown.jar"], 2);
    assert!(
        String::from_utf8(lab.run(&["--help"], 0).stdout)
            .unwrap()
            .contains("no code is run")
    );
    lab.write("-dash.jar", &zip(&[]));
    lab.run(&["--", "-dash.jar"], 0);
    lab.run(&["."], 1);
}

#[test]
fn documented_text_and_json_match_the_binary_byte_for_byte() {
    let lab = Lab::new();
    let archive = zip(&[
        Member::new(ROOT, include_bytes!("evidence/fabric.mod.json")).compressed(),
        Member::new(
            "lantern.mixins.json",
            include_bytes!("evidence/lantern.mixins.json"),
        ),
        Member::new("sample/Lantern.class", b""),
    ]);
    lab.write("lantern.jar", &archive);
    lab.run(&["--output", "view.txt", "lantern.jar"], 0);
    lab.run(&["--json", "--output", "view.json", "lantern.jar"], 0);
    let text = fs::read_to_string(lab.root.join("view.txt")).unwrap();
    let json = fs::read_to_string(lab.root.join("view.json")).unwrap();
    assert_eq!(text, include_str!("evidence/report.txt"));
    assert_eq!(json, include_str!("evidence/report.json"));
}

#[test]
fn declared_aliases_participate_in_collisions_without_becoming_product_hints() {
    let lab = Lab::new();
    let other = json!({"schemaVersion":1,"id":"other","version":"1",
        "provides":["sodium","demo"],"languageAdapters":{"custom":"fixture.Adapter"}});
    lab.write("primary.jar", &zip(&[Member::new(ROOT, SIMPLE)]));
    lab.write("alias.jar", &zip(&[Member::new(ROOT, other.to_string())]));
    let result: Value =
        serde_json::from_slice(&lab.run(&["--json", "primary.jar", "alias.jar"], 0).stdout)
            .unwrap();
    assert_eq!(result["repeated_fabric_ids"], json!(["demo"]));
    let info = &result["archives"][1]["evidence"];
    assert_eq!(info["product_hints"], json!({}));
    assert_eq!(
        info["fabric"]["language_adapters"]["custom"],
        "fixture.Adapter"
    );
    let body = r#"{"schemaVersion":1,"id":"demo","version":"1","provides":["demo"]}"#;
    lab.manifest(body, "ambiguous");
    lab.manifest(
        r#"{"schemaVersion":1,"id":"demo","version":"1","languageAdapters":{"bad":2}}"#,
        "invalid",
    );
}

#[test]
fn inconsistent_directory_bits_and_darwin_zip_links_are_rejected() {
    let lab = Lab::new();
    let member = zip(&[Member::new(ROOT, SIMPLE)]);
    let offset = 30 + ROOT.len() + SIMPLE.len();
    let mut directory = member.clone();
    set16(&mut directory, offset + 40, 0o040755);
    lab.item(&directory, "ambiguous");
    let mut darwin = member;
    darwin[offset + 5] = 19;
    set16(&mut darwin, offset + 40, 0o120777);
    lab.item(&darwin, "unsupported_format");
}

#[cfg(unix)]
#[test]
fn refuse_user_supplied_symlink_inputs_and_outputs() {
    use std::os::unix::fs::symlink;
    let lab = Lab::new();
    let content = zip(&[]);
    lab.write("stored.jar", &content);
    symlink("stored.jar", lab.root.join("alias.jar")).unwrap();
    let data: Value = serde_json::from_slice(&lab.run(&["--json", "alias.jar"], 1).stdout).unwrap();
    assert_eq!(data["archives"][0]["status"], "unsupported_format");
    lab.run(&["-o", "alias.jar", "stored.jar"], 2);
    assert_eq!(fs::read(lab.root.join("stored.jar")).unwrap(), content);
}
