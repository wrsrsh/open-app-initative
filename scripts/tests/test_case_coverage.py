"""Small synthetic checkpoint bundles for the historical iOS case audit."""

from contextlib import redirect_stdout, redirect_stderr
import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(1, str(Path(__file__).resolve().parents[1]))
import case_coverage as coverage


SOURCE = r'''
final class OpenDemoUITests: XCTestCase {
    func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "demo-" + name + "--at-" + String(now)
        add(image)
    }
    func testA() {
        capture("one") // capture("ignored")
        if ready { self.capture("two") }
    }
    func testB() { XCTAssertEqual("}", input) }
    /* func testIgnored() { capture("ignored") } */
}
'''


def write(path, data):
    path.write_text(json.dumps(data))


def edit(path, mutate):
    data = json.loads(path.read_text())
    mutate(data)
    write(path, data)


def digest(content):
    return hashlib.sha256(content).hexdigest()


class CaseCoverage(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.ui = self.root / "apps/opendemo/UITests"
        self.ui.mkdir(parents=True)
        self.source = self.ui / "OpenDemoUITests.swift"
        self.source.write_text(SOURCE)
        docs = self.root / "docs"
        docs.mkdir()
        write(docs / "projects.json", {"opendemo": {"name": "OpenDemo"}, "other": {"name": "Game"}})
        write(docs / "checkpoints.json", {"opendemo": {"runs": {}}})

    def bundle(self, index=1, *, results=None, frames=None, selection=None):
        if results is None:
            results = {"testA": "passed"}
        if frames is None:
            frames = [("testA", "one"), ("testA", "two")]
        path = self.root / "checkpoints" / f"demo-{index:02}"
        (path / "screens").mkdir(parents=True)
        log = [f"Test Case '-[OpenDemoUITests.OpenDemoUITests {name}]' {state} (4.231 seconds)."
               for name, state in results.items()]
        (path / "test.log").write_text("\n".join(log))
        summary = {state + "Tests": list(results.values()).count(state)
                   for state in ("passed", "failed", "skipped")}
        write(path / "summary.json", dict(summary, totalTestCount=len(results), expectedFailures=0))
        movie = {"file": "flow.mp4", "sha256": digest(b"sample")}
        (path / "flow.mp4").write_bytes(b"sample")
        rows = []
        for i, (name, suffix) in enumerate(frames):
            label = "demo-" + suffix
            filename = f"screens/{label}.png"
            content = label.encode()
            (path / filename).write_bytes(content)
            rows.append(dict(name=label, test=f"OpenDemoUITests/{name}()", file=filename,
                             elapsed=i + 0.5, timestamp=1770000000000 + i * 1000,
                             sha256=digest(content), origin="XCTest"))
        write(path / "capture.json", dict(name=path.name, scheme="OpenDemo", selected=selection or [],
                                           start=f"2026-02-{index:02}T00:00:00Z", video=movie, captures=rows))
        write(path / "comparison.json", dict(app="opendemo", scheme="OpenDemo", run=path.name,
                                             recording=movie, screens=rows))
        return path

    def app(self):
        return coverage.audit(self.root)["apps"]["opendemo"]

    def states(self):
        return {row["test"]: row["state"] for row in self.app()["methods"]}

    def test_matched_and_log_only(self):
        self.bundle(results={"testA": "passed", "testB": "passed"})
        self.assertEqual(self.states(), {"testA": "matched", "testB": "assertions-only"})
        self.assertEqual(self.app()["counts"], dict(tests=2, labels=2, matched=2, matchedLabels=2,
                                                    assertionsOnly=1, remaining=0))

    def test_mixed_results_and_targeted_retry(self):
        self.bundle(results={"testA": "passed", "testB": "failed"})
        self.assertEqual(self.states(), {"testA": "matched", "testB": "failed"})
        self.bundle(2, results={"testB": "passed"}, frames=[], selection=["testB"])
        self.assertEqual(self.states(), {"testA": "matched", "testB": "assertions-only"})
        self.bundle(3, results={"testA": "failed"}, selection=["testA"])
        self.assertEqual(self.states(), {"testA": "failed", "testB": "assertions-only"})

    def test_empty_selection_does_not_prove_full_suite(self):
        self.bundle(selection=[])
        self.assertEqual(self.states(), {"testA": "matched", "testB": "unseen"})

    def test_unselected_or_skipped_methods_never_pass(self):
        self.bundle(selection=["testB"])
        self.assertEqual(self.states(), {"testA": "unknown", "testB": "unknown"})
        self.bundle(2, results={"testA": "skipped"}, selection=["testA"], frames=[])
        self.assertEqual(self.states()["testA"], "skipped")

    def test_missing_or_duplicate_selection(self):
        path = self.bundle()
        edit(path / "capture.json", lambda r: r.pop("selected"))
        self.assertEqual(self.states()["testA"], "unknown")
        self.bundle(2, selection=["testA", "testA"])
        self.assertEqual(self.states()["testA"], "unknown")

    def test_archived_method_cannot_inherit_previous_pass(self):
        self.bundle()
        path = self.bundle(2)
        (path / "test.log").unlink()
        self.assertEqual(self.states(), {"testA": "unknown", "testB": "unseen"})
        self.assertIn("no individual test log", self.app()["checkpoints"][-1]["issues"])

    def test_missing_declared_checkpoint_and_zip_are_not_evidence(self):
        write(self.root / "docs/checkpoints.json", {"opendemo": {"runs": {"demo-01": {}}}})
        (self.root / "checkpoints").mkdir()
        (self.root / "checkpoints/demo-01.zip").write_bytes(b"example")
        self.assertTrue(self.app()["checkpoints"][0]["issues"])
        self.assertEqual(self.states(), {"testA": "unseen", "testB": "unseen"})

    def test_conflicting_log_or_summary(self):
        path = self.bundle()
        log = path / "test.log"
        log.write_text(log.read_text() + "\n" + log.read_text())
        self.assertEqual(self.states()["testA"], "unknown")
        path = self.bundle(2)
        edit(path / "summary.json", lambda r: r.update(passedTests=0))
        self.assertEqual(self.states()["testA"], "unknown")

    def test_partial_runs_are_never_combined(self):
        self.bundle(frames=[("testA", "one")])
        self.bundle(2, frames=[("testA", "two")])
        method = self.app()["methods"][0]
        self.assertEqual((method["state"], method["missing"], method["lastRun"]),
                         ("partial", ["demo-one"], "demo-02"))
        self.assertEqual(self.app()["counts"]["matchedLabels"], 0)

    def test_modified_labels_and_renamed_method(self):
        self.bundle()
        self.source.write_text(SOURCE.replace('"two"', '"three"'))
        self.assertEqual(self.states()["testA"], "changed")
        self.source.write_text(SOURCE.replace("testA", "testRenamed"))
        self.assertEqual(self.states()["testRenamed"], "changed")
        record = self.app()["methods"][-1]
        self.assertEqual(record["moved"], {"demo-one": "testA", "demo-two": "testA"})
        self.assertEqual(self.app()["checkpoints"][0]["retiredTests"], ["testA"])

    def test_bad_identity_and_invalid_chronology(self):
        path = self.bundle()
        edit(path / "comparison.json", lambda r: r.update(app="openwrong"))
        self.assertEqual(self.states()["testA"], "unknown")
        path = self.bundle(2)
        edit(path / "comparison.json", lambda r: r["screens"][0].update(test="OpenDemoUITests/testB()"))
        self.assertEqual(self.states()["testA"], "unknown")
        path = self.bundle(3)
        for file, key in [("comparison.json", "screens"), ("capture.json", "captures")]:
            edit(path / file, lambda r: r[key][0].update(elapsed=2.5))
        self.assertEqual(self.states()["testA"], "unknown")

    def test_invalid_selection_date_never_hides_uncertainty(self):
        self.bundle()
        path = self.bundle(2)
        edit(path / "capture.json", lambda r: r.update(start="date missing"))
        self.assertEqual(self.states()["testA"], "unknown")

    def test_altered_media_or_missing_manifest_row(self):
        (self.bundle() / "screens/demo-one.png").write_bytes(b"different image")
        self.assertEqual(self.states()["testA"], "unknown")
        (self.bundle(2) / "flow.mp4").write_bytes(b"different movie")
        self.assertEqual(self.states()["testA"], "unknown")
        path = self.bundle(3)
        edit(path / "comparison.json", lambda r: r["screens"].pop())
        self.assertEqual(self.states()["testA"], "unknown")

    def test_reject_symlink_and_path_traversal(self):
        path = self.bundle()
        frame = path / "screens/demo-one.png"
        copy = self.root / frame.name
        frame.rename(copy)
        frame.symlink_to(copy)
        self.assertEqual(self.states()["testA"], "unknown")
        path = self.bundle(2)
        for file, key in [("comparison.json", "screens"), ("capture.json", "captures")]:
            edit(path / file, lambda r: r[key][0].update(file="../../demo-one.png"))
        self.assertEqual(self.states()["testA"], "unknown")

    def test_recording_samples_cannot_replace_xctest_attachments(self):
        for index, suffix in [(1, None), (2, "gesture")]:
            frames = [("testA", "one"), ("testA", "two")]
            if suffix:
                frames.append(("testA", suffix))
            path = self.bundle(index, frames=frames)
            for file, key in [("comparison.json", "screens"), ("capture.json", "captures")]:
                edit(path / file, lambda r: r[key][-1].update(
                    origin="recording", recordingSHA256=digest(b"sample")))
            self.assertEqual(self.states()["testA"], "matched" if suffix else "partial")

    def test_timing_and_excluded_frames_require_review(self):
        for i, field in enumerate(("timingReview", "exclusionReason"), start=1):
            path = self.bundle(i)
            edit(path / "comparison.json", lambda r: r["screens"][0].update({field: "inspect"}))
            self.assertEqual(self.states()["testA"], "review")

    def test_ambiguous_source_expressions_and_duplicate_ownership(self):
        self.bundle()
        self.source.write_text(SOURCE.replace('self.capture("two")', 'capture(runtimeValue)'))
        self.assertEqual(self.states()["testA"], "source")
        self.source.write_text(SOURCE.replace('XCTAssertEqual("}", input)', 'capture("one")'))
        self.assertEqual(self.states(), {"testA": "source", "testB": "source"})

    def test_extensions_helpers_numbered_names_and_literal_tours(self):
        self.source.write_text(SOURCE.replace('"demo-" + name + "--at-" + String(now)', r'"demo-\(name)--at-\(now)"'))
        (self.ui / "Extras.swift").write_text(r'''
extension OpenDemoUITests {
    func snap(_ n: Int, _ suffix: String) { capture(String(format: "%03d-", n) + suffix) }
    func launch(show:Bool = false) { if show { capture("intro") } }
    func visit(_ label: String) { capture(label) }
    func testTour() throws {
        launch(show: true)
        snap(8, "menu")
        visit("last")
        for item in ["RED", "Blue"] { capture("tab-" + item.lowercased()) }
        let names = ["aa", "bb"]
        for (_, current) in names.enumerated() { capture(current) }
        for pass in 0..<2 { capture(pass == 0 ? "light" : "dark") }
    }
    func testNoIntro() { launch(); XCTAssertTrue(true) }
}
''')
        plans = coverage.source_plan(self.ui, "OpenDemoUITests")
        self.assertEqual(plans["testNoIntro"], coverage.Plan())
        self.assertEqual(plans["testTour"], coverage.Plan({"demo-" + name for name in
                         ("intro", "008-menu", "last", "tab-red", "tab-blue", "aa", "bb", "light", "dark")}))

    def test_failure_before_first_frame_and_pre_export(self):
        self.bundle()
        path = self.bundle(2, results={"testA": "failed"}, selection=["testA"], frames=[])
        self.assertEqual(self.states()["testA"], "failed")
        (path / "comparison.json").unlink()
        self.assertEqual(self.states()["testA"], "failed")
        self.assertIn("unavailable comparison.json", self.app()["checkpoints"][-1]["issues"])
        method = coverage.compact(coverage.audit(self.root))["apps"]["opendemo"]["methods"][0]
        self.assertEqual(method, dict(test="testA", state="failed", lastRun="demo-02",
                                      seconds=4.231, expected=2, verified=0))
        path = self.bundle(3)
        (path / "comparison.json").unlink()
        self.assertEqual(self.states()["testA"], "unknown")

    def test_unconfirmed_failure_is_unknown(self):
        path = self.bundle(results={"testA": "failed"}, selection=["testB"], frames=[])
        self.assertEqual(self.states(), {"testA": "unknown", "testB": "unknown"})
        edit(path / "capture.json", lambda r: r.update(selected=["testA"]))
        edit(path / "summary.json", lambda r: r.update(failedTests=0))
        self.assertEqual(self.states()["testA"], "unknown")
        edit(path / "summary.json", lambda r: r.update(failedTests=1))
        (path / "test.log").unlink()
        self.assertEqual(self.states()["testA"], "unknown")

    def test_missing_case_time_preserves_confirmed_failure_only(self):
        for index, (outcome, state) in enumerate([("failed", "failed"), ("passed", "unknown")], 1):
            path = self.bundle(index, results={"testA": outcome})
            log = path / "test.log"
            log.write_text(log.read_text().replace(" (4.231 seconds)", ""))
            row = self.app()["methods"][0]
            self.assertEqual((row["state"], row["seconds"]), (state, None))
            self.assertIn("missing case duration", self.app()["checkpoints"][-1]["issues"])

    def test_unavailable_screenshot_timing_is_not_a_test_failure(self):
        path = self.bundle()
        for file, key in [("comparison.json", "screens"), ("capture.json", "captures")]:
            edit(path / file, lambda r: r[key][0].pop("timestamp"))
        self.assertEqual(self.states()["testA"], "unknown")
        row = self.app()["methods"][0]
        self.assertEqual(row["result"], "passed")

    def test_publication_snapshot_uses_only_declared_allowed_runs(self):
        path = self.root / "docs/checkpoints.json"
        write(path, {"opendemo": {"runs": {"demo-01": {}, "demo-02": {}}}})
        self.bundle()
        self.bundle(2, results={"testB": "passed"}, frames=[])
        self.bundle(3, results={"testA": "failed"}, frames=[])

        def selected(allow):
            app = coverage.audit(self.root, allowed_runs=allow)["apps"]["opendemo"]
            return [r["run"] for r in app["checkpoints"]], [m["state"] for m in app["methods"]]

        self.assertEqual(selected(None)[1], ["failed", "assertions-only"])
        self.assertEqual(selected({"demo-01", "demo-03"}), (["demo-01"], ["matched", "unseen"]))
        self.assertEqual(selected({"opendemo": {"demo-02": {}}}), (["demo-02"], ["unseen", "assertions-only"]))
        for allow in (set(), {}, {"another": ["demo-01"]}):
            self.assertEqual(selected(allow), ([], ["unseen", "unseen"]))
        with self.assertRaises(ValueError):
            selected("demo-01")

    def test_compact_output_is_allowlisted_and_does_not_mutate_full_report(self):
        path = self.bundle()
        edit(path / "comparison.json", lambda r: r["screens"][0].update(exclusionReason="hold"))
        report = coverage.audit(self.root)
        audit = report["apps"]["opendemo"]
        audit["methods"][0]["sourceWarnings"] = ["</script>private"]
        audit["checkpoints"][0]["internalPath"] = "/private/file"
        report["totals"]["newUnpublishedKey"] = "private"
        report["scope"] = "private"
        before = json.dumps(report)
        output = coverage.compact(report)
        self.assertEqual(json.dumps(report), before)
        self.assertEqual(set(output), {"schema", "scope", "totals", "apps"})
        self.assertNotIn("private", json.dumps(output))
        self.assertNotIn("demo-one", json.dumps(output))
        methods = output["apps"]["opendemo"]["methods"]
        self.assertEqual(methods[0], dict(test="testA", state="review", lastRun="demo-01",
                                         seconds=4.231, expected=2, verified=1))
        self.assertEqual(methods[1], dict(test="testB", state="unseen", lastRun=None,
                                         seconds=None, expected=0, verified=0))
        for key, bad in [("test", "test</script>"), ("lastRun", "../../demo-01"),
                         ("state", "fake"), ("seconds", float("nan"))]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                copy = json.loads(before)
                copy["apps"]["opendemo"]["methods"][0][key] = bad
                coverage.compact(copy)

    def test_compact_cli_and_declared_only(self):
        write(self.root / "docs/checkpoints.json", {"opendemo": {"runs": {"demo-01": {}}}})
        self.bundle()
        self.bundle(2, results={"testA": "failed"}, frames=[])
        args = ["--root", str(self.root), "--compact", "--declared-only"]
        stdout = io.StringIO()
        with redirect_stdout(stdout):
            self.assertEqual(coverage.main(args), 0)
        self.assertEqual(len(stdout.getvalue().splitlines()), 1)
        self.assertEqual(json.loads(stdout.getvalue()),
                         coverage.compact(coverage.audit(self.root, allowed_runs={"demo-01"})))
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            coverage.main(args + ["--json"])

    def test_cli_priorities_and_filter(self):
        self.bundle(results={"testA": "passed", "testB": "failed"}, frames=[("testA", "one")])
        args = ["--root", str(self.root), "--app", "opendemo"]
        output = io.StringIO()
        with redirect_stdout(output):
            self.assertEqual(coverage.main(args + ["--json"]), 0)
        report = json.loads(output.getvalue())
        self.assertEqual([r["test"] for r in report["remainingTests"]], ["testB", "testA"])
        self.assertIn("current build", report["scope"])
        self.assertIn("testB", coverage.summary(report))
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            coverage.main(args + ["--app", "other"])


if __name__ == "__main__":
    unittest.main()
