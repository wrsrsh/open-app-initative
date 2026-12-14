"""Time a continuous orbit through the real page, with its input handlers and HUD."""

import argparse
from datetime import datetime, timezone
from hashlib import sha256
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from bench import distribution
from play import APP, host

WARMUP = 36
SAMPLES = 48


def policy_checks(page):
    # A 200 ms stall, a paused menu, or a handful of slow callbacks should
    # not permanently select a smaller drawing buffer.
    trace = page.evaluate("""async () => {
        const {frameBudget}=await import("./quality.js");
        const choose=frameBudget();
        const quality=[];
        let now=1;
        function run(n,dt,choice=3,active=true){
            let picked;
            while(n-->0)picked=choose(now+=dt,choice,active);
            quality.push(picked.quality);
            return picked.limit;
        }
        run(1,16);
        run(6,80);
        run(4,16);
        run(1,200);
        run(9,16);
        run(6,80);
        run(4,80,3,false);
        run(5,80);
        run(6,80);
        run(10,80);
        const limit=run(10,80);
        run(199,16);
        const recovered=run(1,16);
        run(200,16);
        run(200,16);
        run(100,80,2);
        run(300,16,0);
        run(100,80,1);
        return {quality,limit,recovered};
    }""")
    assert trace["quality"] == [2,2,2,2,2,2,2,2,1,0,0,0,0,1,2,2,0,1], trace
    assert trace["limit"] < trace["recovered"], trace
    return trace


def orbit(browser, url, touch, auto):
    size = {"width": 390, "height": 844} if touch else {"width": 1200, "height": 750}
    page = browser.new_page(viewport=size, is_mobile=touch, has_touch=touch, device_scale_factor=1)
    errors = []
    page.on("pageerror", lambda err: errors.append(str(err)))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    try:
        page.goto(url + "?metrics")
        page.locator('[data-action="settings"]:visible').first.click()
        assert page.locator("#quality").input_value() == "3"
        trace = policy_checks(page)
        if not auto:
            page.locator("#quality").select_option("2")
        page.locator('dialog [data-action="close"]:visible').first.click()
        page.locator('[data-action="enter"]:visible').first.click()
        page.keyboard.down("ArrowRight")
        renderer = page.evaluate("""() => {
            window.orbit=[];
            document.addEventListener("duskvale-frame",e=>{
                const {timestamp,quality,surface,yaw}=e.detail;
                window.orbit.push({timestamp,quality,surface,angle:yaw});
            },true);
            const gl=document.querySelector("#valley").getContext("webgl2");
            const debug=gl.getExtension("WEBGL_debug_renderer_info");
            return debug ? gl.getParameter(debug.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
        }""")
        n = WARMUP + SAMPLES + 1
        page.wait_for_function("n => window.orbit.length >= n", arg=n, timeout=120_000)
        page.keyboard.up("ArrowRight")
        frames = page.evaluate("n => window.orbit.slice(0,n)", n)
        assert not errors, errors
        for before, after in zip(frames, frames[1:]):
            after["ms"] = round(after["timestamp"] - before["timestamp"], 3)
        window = frames[WARMUP+1:]
        assert max(f["angle"] for f in window) - min(f["angle"] for f in window) > .1
        if not auto:
            assert all(f["quality"] == 2 and f["surface"] == list(size.values()) for f in frames)
        return {
            "renderer": renderer, "viewport": size, "touch_emulated": touch,
            "chromium": browser.version, "device_scale": 1,
            "quality": "Auto" if auto else "Full", "control": "hold ArrowRight",
            "measurement": "Live requestAnimationFrame intervals including HUD, no readback",
            "warmup": WARMUP, "distribution_ms": distribution(window, "ms"), "frames": frames,
            "policy_checks": trace, "captured_utc": datetime.now(timezone.utc).isoformat(),
            "wasm_sha256": sha256((APP / "dist" / "duskvale.wasm").read_bytes()).hexdigest(),
        }
    finally:
        page.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openvoxel-quality")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            try:
                url = f"http://127.0.0.1:{server.server_port}/"
                for name, touch in [("desktop", False), ("touch", True)]:
                    for auto in [False, True]:
                        result = orbit(browser, url, touch, auto)
                        output = args.out / f"{name}-{result['quality'].lower()}.json"
                        output.write_text(json.dumps(result, indent=2) + "\n")
                        print(output.name, result["frames"][-1]["surface"], result["distribution_ms"])
            finally:
                browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
