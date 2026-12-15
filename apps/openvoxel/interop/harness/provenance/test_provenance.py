"""Deterministic tests. Supply PROVENANCE_CHECKPOINTS for the offline evidence tests."""
import argparse
import copy
import os
from pathlib import Path
import unittest
from unittest.mock import patch

import audit

CACHE = os.environ.get("PROVENANCE_CHECKPOINTS")


class RecordedInventory(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.doc = audit.read(audit.HERE / "inventory.json")
        cls.lock = audit.read(audit.HERE / "sources.json", audit.SOURCE_LOCK)
        old = (audit.CRATE / "src/legacy.rs").read_text()
        current = (audit.CRATE / "src/versions.rs").read_text()
        cls.old, cls.current = old, current
        cls.legacy, cls.modern, cls.ids = audit.parse_rust(old, current)

    def test_checkout_matches_the_reviewed_source_files(self):
        self.assertEqual(set(self.doc["sourceFiles"]), set(audit.SOURCE_FILES))
        for name, expected in self.doc["sourceFiles"].items():
            with self.subTest(name=name):
                self.assertEqual(audit.digest((audit.CRATE / name).read_bytes()), expected)

    def test_kit_pins_only_replace_recording_identity(self):
        kit = audit.expected(Path("kit"))
        self.assertEqual({k for k in kit if kit[k] != self.doc[k]}, {"inputs", "clientSHA256"})
        self.assertEqual(len(kit["inputs"]), 7)
        for digest in kit["inputs"].values():
            self.assertRegex(digest, "^[a-f0-9]{64}$")
        original = audit.read

        def with_extra(path, expected=None):
            data = original(path, expected)
            if path.name == "kit-4.json":
                data["labels"] = []
            return data

        with patch.object(audit, "read", with_extra), self.assertRaisesRegex(ValueError, "kit 4"):
            audit.expected(Path("kit"))

    def test_namespaces_do_not_merge_equal_wire_numbers(self):
        self.assertEqual(len(self.doc["labels"]), 104)
        old = audit.by_number(self.legacy)
        new = audit.by_number(self.modern)
        self.assertEqual(old.keys() & new.keys(), {47})
        self.assertEqual(old[47]["releases"], ["1.4.2"])
        self.assertEqual(len(new[47]["releases"]), 10)
        self.assertIsNone(self.ids[4]["teleport_confirm"])
        self.assertEqual(self.ids[107]["teleport_confirm"], 0)

    def test_duplicate_or_unrecognized_rust_rows_fail(self):
        for text in ["P4, P4,", "P4, guess_wire_format(),"]:
            with self.assertRaises(ValueError):
                audit.parse_rust(self.old, self.current.replace("    P4,", "    " + text, 1))

    def test_no_unverified_resolution_of_historical_names(self):
        issues = self.doc["exceptions"]
        self.assertEqual(issues["canonicalOnly"], ["1.0.0", "1.5"])
        self.assertEqual(issues["launcherReleaseOnly"], ["1.0", "1.7.3"])
        self.assertIn("1.7.3", issues["rejectedTokens"])
        self.assertIn("1.0", issues["reviewedNoncanonicalNamesWithoutAliasCase"])
        self.assertEqual(len(issues["differentAliasCodecName"]), 31)
        self.assertEqual(len(issues["legacyStatusOnly"]), 13)

    def test_dictionary_projection_and_original_blob_are_checked(self):
        launcher = copy.deepcopy(self.lock["controlIndexes"]["launcher"])
        audit.controls(launcher, "launcher", None)
        with self.assertRaisesRegex(ValueError, "Git blob"):
            audit.controls(launcher, "launcher", audit.HERE / "sources.json")
        launcher["labels"].remove("1.0")
        with self.assertRaisesRegex(ValueError, "projection"):
            audit.controls(launcher, "launcher", None)

    def test_inventory_is_canonical(self):
        self.assertEqual(audit.inventory(self.doc), (audit.HERE / "inventory.json").read_text())


@unittest.skipUnless(CACHE, "set PROVENANCE_CHECKPOINTS to run the cached evidence checks")
class OfflineReplay(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cache = Path(CACHE)
        cls.args = argparse.Namespace(checkpoints=cls.cache, launcher=None, mcmeta=None)

    def test_all_inputs(self):
        result, proof = audit.evidence(self.args)
        self.assertEqual(result, audit.read(audit.HERE / "inventory.json"))
        self.assertEqual(len(proof), 53)
        self.assertEqual(result["totals"]["presentIDs"] + result["totals"]["absentIDs"], 18 * 53)
        self.assertEqual(proof[4]["sha256"], proof[5]["sha256"])
        self.assertEqual(proof[108]["aliasCodec"], "1.9.1")
        self.assertEqual(proof[108]["stressCodec"], "1.9.1-pre2")

    @unittest.skipUnless(os.environ.get("VOXEL_EXTENDED_DIR"), "requires the kit 4 reports")
    def test_kit_4_replays_the_same_layouts_with_its_own_inputs(self):
        kit = Path(os.environ["VOXEL_EXTENDED_DIR"])
        args = argparse.Namespace(**vars(self.args), kit_4=kit)
        current, schemas = audit.evidence(args)
        self.assertEqual(current, audit.expected(kit))
        self.assertEqual(schemas, audit.evidence(self.args)[1])
        original = audit.read

        def mixed(path, expected=None):
            if path == kit / "early/report.json":
                path = self.cache / "interop-early-02/report.json"
            return original(path, expected)

        with patch.object(audit, "read", mixed), self.assertRaisesRegex(ValueError, "different client"):
            audit.evidence(args)

    def test_omitted_alias_and_reused_socket(self):
        report = audit.read(self.cache / "interop-live-08/aliases-final.json")
        modern = {row["release"]: row["protocol"] for row in report["cases"] if row["mode"] == "explicit"}
        auto = next(row for row in report["cases"] if row["mode"] == "automatic")
        auto["observed"]["distinctSockets"] = False
        with self.assertRaisesRegex(ValueError, "negotiation"):
            audit.alias_evidence(report, modern)
        report["cases"].remove(auto)
        with self.assertRaises(ValueError):
            audit.alias_evidence(report, modern)

    def test_missing_ipv6_receipt(self):
        report = audit.read(self.cache / "interop-early-02/report.json")
        row = next(t for t in report["tests"] if t["host"] == "::1" and t["case"] == "login")
        row["wire"][-1]["hex"] = ""
        with self.assertRaisesRegex(ValueError, "login receipt"):
            audit.legacy_evidence(report, report["catalogue"])

    def test_layout_damage(self):
        data = audit.read(self.cache / "interop-peer-schemas/778.json")
        data["play"]["toServer"]["types"]["packet_teleport_confirm"][1].pop()
        with self.assertRaisesRegex(ValueError, "confirmation"):
            audit.inspect_layout(data, 778)

    def test_other_client_hash(self):
        original = audit.read

        def mutated(path, expected=None):
            data = original(path, expected)
            if path.name == "stress.json":
                data["binary"]["sha256"] = "0" * 64
            return data

        with patch.object(audit, "read", mutated):
            with self.assertRaisesRegex(ValueError, "different client"):
                audit.evidence(self.args)

    def test_conflicting_legacy_name(self):
        lock = audit.read(audit.HERE / "sources.json", audit.SOURCE_LOCK)
        source = self.cache / "interop-peer-npm/node_modules/minecraft-data/minecraft-data/data"
        catalog = audit.read(source / "pc/common/protocolVersions.json")
        catalog[-1]["minecraftVersion"] = "1.0"
        with self.assertRaisesRegex(ValueError, "release set"):
            audit.release_index(catalog, lock["controlIndexes"]["launcher"], lock["controlIndexes"]["mcmeta"])


if __name__ == "__main__":
    unittest.main()
