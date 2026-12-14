"""Profile a repeatable traversal of the release build in headless Chromium."""

import argparse
from datetime import datetime, timezone
from hashlib import sha256
import json
from math import ceil
from pathlib import Path
from statistics import median

from playwright.sync_api import sync_playwright

from play import APP, host


def distribution(samples, column):
    values = sorted(frame[column] for frame in samples)
    n = len(values)
    return {
        "n": n, "min": values[0], "median": median(values),
        "p90": values[ceil(n * 0.90) - 1], "p95": values[ceil(n * 0.95) - 1],
        "max": values[-1],
    }


def measure(browser, url, output, touch):
    size = {"width": 390, "height": 844} if touch else {"width": 1200, "height": 750}
    page = browser.new_page(viewport=size, is_mobile=touch, has_touch=touch, device_scale_factor=1)
    errors = []
    page.on("pageerror", lambda err: errors.append(str(err)))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    try:
        # The renderer and runtime come directly from dist. Leave the HUD,
        # clock emulation and Playwright actions out of the measured interval.
        page.goto(url + "engine.js")
        runner = Path(__file__).with_name("traverse.js").read_text()
        result = page.evaluate(runner, size)
        assert not errors, errors
        result.update(
            chromium=browser.version,
            touch_emulated=touch,
            wasm_sha256=sha256((APP / "dist" / "kiteyard.wasm").read_bytes()).hexdigest(),
            traversal_sha256=sha256(runner.encode()).hexdigest(),
            captured_utc=datetime.now(timezone.utc).isoformat(),
        )
        rows = result["frames"]
        result["distribution_ms"] = {
            key: distribution(rows, key)
            for key in ["simulation", "submit", "readback", "completed", "frame_interval"]
        }
        result["stage_completed_ms"] = {
            stage: distribution([r for r in rows if r["stage"] == stage], "completed")
            for stage in ["edit", "run", "pause", "coast", "race"]
        }
        output.write_text(json.dumps(result, indent=2) + "\n")
        print(output, result["distribution_ms"]["completed"], flush=True)
    finally:
        page.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-bench")
    args = parser.parse_args()
    if not (APP / "dist" / "kiteyard.wasm").is_file():
        raise SystemExit("Run make build first.")
    output = args.out.resolve()
    output.mkdir(exist_ok=True, parents=True)
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                args=["--enable-unsafe-swiftshader", "--enable-precise-memory-info"]
            )
            url = f"http://127.0.0.1:{server.server_port}/"
            try:
                for name, touch in [("desktop", False), ("touch", True)]:
                    measure(browser, url, output / f"{name}.json", touch)
            finally:
                browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
