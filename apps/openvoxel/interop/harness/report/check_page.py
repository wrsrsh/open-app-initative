"""Verify the standalone result page against its sealed review input in Chromium.

Run with this repository's Playwright environment and the Chromium browser cache.
Pass --source /path/to/aggregate.json to also compare it byte for byte.
"""
import argparse
import hashlib
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

PAGE = Path(__file__).resolve().parents[2] / "docs" / "results.html"
DIGEST = "04cb6666abef0ebceb191d0741cc543356d8f1c78bf4f873934d831b655b80e9"


def verify_input(source):
    marker = b'<script type="application/json" id="evidence">'
    html = PAGE.read_bytes()
    assert html.count(marker) == 1
    raw = html.split(marker, 1)[1].split(b"</script>", 1)[0]
    assert b"<" not in raw and hashlib.sha256(raw).hexdigest() == DIGEST
    if source:
        assert raw == source.read_bytes()
    report = json.loads(raw)
    assert report["schema"] == 1 and report["checks"] == 1255
    assert len(report["sources"]) == 20
    assert {"protocol39", "protocol39Audit", "protocol47", "protocol47Audit",
            "sweep", "sweepAudit"} <= report["sources"].keys()
    assert report["protocol47"] == dict(cases=154, connected=86, beforeConnect=72,
                                        challenges=4, disconnects=4, play=24, auth=24)
    assert report["sweep"] == dict(cases=792, connections=960, stops=208, positions=336,
                                   playEchoes=336, earlyEchoes=14,
                                   perName=dict(status=6, login=6, play=8))
    focus = report["protocol39"]
    assert focus == dict(cases=162, selectors=["1.3.1", "1.3.2", "39"], challenges=18,
                         disconnects=6, prefixes=126, timeouts=12, budgetMs=1800,
                         closeMs=focus["closeMs"])
    low, high = focus["closeMs"]
    assert 1400 <= low <= high <= 2450
    assert report["greeting"] == dict(cases=284, connected=262, beforeConnect=22,
                                      selectors=22, exchanges=88)
    return report


def verify_size(page):
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
    assert page.evaluate("""() => [...document.querySelectorAll(
      'button,td,th,input,dd,h1,h2,h3,p'
    )].every(x => x.hidden || x.scrollWidth <= x.clientWidth + 1)""")


def verify_browser(browser, report, width):
    url = PAGE.as_uri()
    page = browser.new_page(viewport={"width": width, "height": 950}, offline=True)
    errors, requests = [], []
    page.set_default_timeout(4500)
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("request", lambda r: requests.append(r.url))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    page.goto(url)
    cards = page.locator(".version")
    detail = page.locator("#detail")
    search = page.locator("#release")
    assert cards.count() == 104
    assert page.locator("#rail i").count() == 104
    assert page.locator("#count").inner_text() == "1,255"
    verify_size(page)
    for stage, count in (("status", 13), ("login", 7), ("play", 84), ("all", 104)):
        page.locator(f"#stages [data-value={stage}]").click()
        assert cards.count() == count
        assert page.locator(".version[aria-pressed=true]").count() == 1
        if stage != "all":
            assert detail.get_attribute("data-stage") == stage
    search.fill("ID 39")
    assert cards.count() == 2
    for label in ("1.3.1", "1.3.2"):
        search.fill(label)
        assert cards.count() == 1 and detail.get_attribute("data-stage") == "status"
        assert label + " · ID 39" in detail.inner_text()
        text = page.locator(".focus39").inner_text()
        for phrase in ("162 separate checks", "18 challenges", "6 disconnects",
                       "126 incomplete", "12 slow", "1800 ms", "outside the 1,255"):
            assert phrase in text
        verify_size(page)
    search.fill("ID 47")
    assert page.locator(".focus39").count() == 0
    assert cards.count() == 11
    cards.last.click()
    focus = page.locator(".focus47")
    for phrase in ("154 separate checks", "early handshake", "4 challenges", "4 disconnects",
                   "86 checks connected", "72 stopped before TCP", "outside the 1,255"):
        assert phrase in focus.inner_text()
    assert page.locator(".replay code").inner_text() == "./demo --check 1.4.2"
    assert detail.get_attribute("data-stage") == "status"
    assert "1.4.2 · ID 47" in detail.inner_text()
    assert "Challenge and disconnect" in detail.inner_text()
    assert "No reply sent" in detail.inner_text()
    page.keyboard.press("Home")
    assert "1.8.9 · ID 47" in detail.inner_text()
    assert detail.get_attribute("data-stage") == "play"
    page.keyboard.press("ArrowRight")
    assert "1.8.8 · ID 47" in detail.inner_text()
    for phrase in ("framed packets", "24 Play sessions", "24 authentication stops"):
        assert phrase in focus.inner_text()
    assert page.locator(".replay code").inner_text() == "./demo --check 1.8.8"
    verify_size(page)
    page.keyboard.press("End")
    assert "1.4.2 · ID 47" in detail.inner_text()
    assert "Challenge and disconnect" in detail.inner_text()
    assert "No reply sent" in detail.inner_text()
    verify_size(page)
    search.fill("v1.2.5")
    assert cards.count() == 1 and detail.get_attribute("data-stage") == "login"
    assert "placeholder" in detail.inner_text()
    assert focus.count() == 0 and "6 checks passed" in page.locator(".replay").inner_text()
    for phrase in ("./demo --all", "792 checks", "960 loopback", "336 position replies",
                   "336 Play echoes", "14 early echoes", "208 stops"):
        assert phrase in page.locator("#sweep").inner_text()
    search.fill("1.2")
    assert "1.20" in page.locator("#rows").inner_text()
    search.fill("unmapped")
    assert cards.count() == 0 and not detail.is_visible() and page.locator("#nothing").is_visible()
    page.locator("#clear").click()
    assert cards.count() == 104 and page.evaluate("document.activeElement.id") == "release"
    assert "26.4 · ID 778" in detail.inner_text()
    page.keyboard.press("Tab")
    assert page.evaluate("document.activeElement.tagName === 'BUTTON'")
    if width in (320, 1440):
        expected = [
            [label, str(row["id"]), row["stage"], "./demo --check " + label,
             str(report["sweep"]["perName"][row["stage"]])]
            for row in reversed(report["rows"]) for label in reversed(row["releases"])
        ]
        actual = cards.evaluate_all("""cards => cards.map(card => {
          card.click()
          let info = document.querySelector('#detail')
          if (!info.innerText.includes('undefined') && card.getAttribute('aria-pressed') === 'true') {
            return [...info.querySelector('h3').textContent.split(' · ID '), info.dataset.stage,
                    info.querySelector('.replay code').textContent,
                    info.querySelector('.replay p').textContent.split(' ')[0]]
          }
        })""")
        assert actual == expected
    for operation in ("join", "status", "keepalive", "soak"):
        page.locator(f"#operations [data-value={operation}]").click()
        assert page.locator("#samples tr").count() == 5
        for i, row in enumerate(report["timing"]["groups"]):
            target = page.locator("#samples tr").nth(i)
            assert str(row["id"]) in target.locator("th").inner_text()
            values = target.locator("td").all_text_contents()[:3]
            for value, us in zip(values, row[operation], strict=True):
                amount, unit = value.replace(",", "").split()
                assert abs(float(amount) * {"ms": 1000, "µs": 1}[unit] - us) <= 5
        verify_size(page)
    speeds = sorted(100 * (1 - after / before) for before, after, _ in
                    (row["stream"]["session_us"] for row in report["stream"]))
    assert page.locator("#delta").inner_text() == "–".join(dict.fromkeys(f"{n:.1f}" for n in speeds)) + "%"
    assert page.locator("#peak").inner_text() == f'{report["timing"]["peak"]:,} KiB'
    assert f'{report["timing"]["startup"] / 1000:.3f} ms' in page.locator("#startup").inner_text()
    page.locator("summary").click()
    assert page.locator("#digests code").all_text_contents() == [
        report["client"], report["stream"][0]["baseline"], *report["sources"].values()]
    verify_size(page)
    page.emulate_media(media="print")
    assert page.locator("#list").evaluate("node => node.scrollHeight <= node.clientHeight + 1")
    assert not errors, errors
    assert set(requests) <= {url}, requests
    page.close()
    print(f"Verified {width}px, all filters, timings, navigation, printing and offline access")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path)
    parser.add_argument("--chromium", type=Path, help="Use a local headless Chromium executable")
    args = parser.parse_args()
    data = verify_input(args.source)
    with sync_playwright() as playwright:
        chromium = playwright.chromium.launch(headless=True, executable_path=args.chromium)
        for size in (320, 375, 530, 768, 851, 1024, 1440):
            verify_browser(chromium, data, size)
        chromium.close()
