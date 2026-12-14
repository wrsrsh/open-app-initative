"""Use the real joystick and jump button together, then start a regular race."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Session, host


class School(Session):
    def points(self, action, *targets):
        contacts = []
        for index, target in enumerate(targets, 1):
            box = self.page.locator("#" + target).bounding_box()
            assert box
            y = .15 if target == "joystick" else .5
            contacts.append({
                "id": index, "x": box["x"] + box["width"] / 2, "y": box["y"] + box["height"] * y,
            })
        self.touch.send("Input.dispatchTouchEvent", {"type": action, "touchPoints": contacts})

    def walk(self):
        if self.mobile:
            self.points("touchStart", "joystick")
        else:
            self.page.keyboard.down("w")

    def jump(self, hold):
        if self.mobile:
            self.points("touchStart", "joystick", "jump")
            if not hold:
                self.points("touchEnd")
                self.walk()
        elif hold:
            self.page.keyboard.down("Space")
        else:
            self.page.keyboard.press("Space")

    def release(self):
        if self.mobile:
            self.points("touchEnd")
        else:
            self.page.keyboard.up("Space")
            self.page.keyboard.up("w")

    def travel(self, frames):
        for _ in range(frames):
            self.step(120)

    def observe(self, name, instruction):
        state = self.mark()
        assert state["learning"] and state["falls"] == 0, state
        title = self.page.inner_text("#lesson-title")
        assert instruction in title, (state, title)
        self.still(name)
        self.evidence[name] = {
            "stage": title,
            "instruction": self.page.inner_text("#lesson-step"),
            **{k: state[k] for k in ["position", "ground", "gliding", "flags", "ribbons", "falls"]},
        }
        return state

    def run(self):
        if self.mobile:
            self.touch = self.page.context.new_cdp_session(self.page)
        self.evidence["input"] = "two touch contacts" if self.mobile else "W and Space"
        self.still("01-gallery")
        self.act("school")
        self.observe("02-ribbon", "ribbon")
        self.walk()
        self.travel(15)
        state = self.observe("03-jump", "Jump")
        assert state["ribbons"] == 1 and state["ground"] == 1
        # The entire tap happens between two animation frames.
        self.jump(False)
        self.travel(3)
        assert self.observe("04-leap", "flag")["ground"] == -1
        self.travel(12)
        state = self.observe("05-checkpoint", "Glide")
        assert state["flags"] == 1 and state["ground"] == 2
        self.jump(True)
        self.travel(6)
        assert self.observe("06-glide", "Wings open")["gliding"]
        self.travel(6)
        self.release()
        state = self.mark()
        assert state["complete"] and state["falls"] == 0, state
        self.travel(9)
        assert "Ready to race" in self.page.inner_text("dialog h2")
        self.still("07-wings")
        self.act("start-race")
        state = self.mark()
        assert not state["learning"] and state["ground"] == 0 and state["count"] == 10
        assert self.page.locator("#lesson").is_hidden()
        assert self.page.locator("#onboard").is_visible()
        self.still("08-sunfish")
        self.act("pause")
        self.act("home")
        assert self.page.inner_text("#course-name") == "Sunfish Pier"
        assert self.page.inner_text("#personal") == ""
        self.evidence["normal_race"] = True
        if self.mobile:
            self.touch.detach()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-school")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            for name, mobile in [("touch", True), ("desktop", False)]:
                out = args.out.resolve() / name
                out.mkdir(exist_ok=True, parents=True)
                session = School(browser, f"http://127.0.0.1:{server.server_port}/", mobile, out, args.record)
                try:
                    session.run()
                    session.finish()
                except Exception:
                    session.still("failure")
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Both flight lessons passed.")


if __name__ == "__main__":
    main()
