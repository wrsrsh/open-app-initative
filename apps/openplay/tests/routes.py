"""Fly the published routes with two real touch contacts on the shipped controls."""

import argparse
from math import hypot, sin
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Session, host


def center(pad, seconds):
    x, z = pad["x"], pad["z"]
    if pad["kind"] == 2:
        ferry = 2 * sin(1.62 * seconds + x * .41)
        if pad["turn"] % 2:
            z += ferry
        else:
            x += ferry
    return x, z


def route_input(state, target, held):
    """Aim at the next pad, looking ahead a little on the moving ferries."""
    route = state["pads"]
    x, _, z = state["position"]
    grounded = state["ground"] >= 0
    goal = route[target]
    u, v = center(goal, state["seconds"] + (.7 if grounded else .12))
    if goal["kind"] == 12:
        # Aim through the hoop, keeping momentum across its plane.
        sx, sz = [(0,-1),(1,0),(0,1),(-1,0)][goal["turn"]]
        u += 4*sx
        v += 4*sz
    distance = hypot(u - x, v - z)
    dx = (u - x) / max(distance, .001)
    dz = (v - z) / max(distance, .001)
    jump = True
    if grounded:
        stand = route[state["ground"]]
        a, b = center(stand, state["seconds"])
        edge = abs(x + dx - a) > stand["w"] / 2 or abs(z + dz - b) > stand["d"] / 2
        jump = state["ground"] != target and not held and (edge or distance < 5.9)
    force = min(distance * .46, 1)
    right_x, _, right_z = state["view"]["across"]
    return (dx*right_x+dz*right_z)*force, (dz*right_x-dx*right_z)*force, jump


class Routes(Session):
    def contact(self, action, *points):
        self.touch.send("Input.dispatchTouchEvent", {"type": action, "touchPoints": list(points)})

    def steer(self, dx, dz, jump):
        if self.held and not jump:
            self.contact("touchEnd")
            self.pressed = self.held = False
        stick = {
            "id": 1, "x": self.x + self.radius * dx, "y": self.y + self.radius * dz,
        }
        if not self.pressed:
            self.contact("touchStart", stick)
            self.pressed = True
        elif self.held:
            self.contact("touchMove", stick, self.jump)
        else:
            self.contact("touchMove", stick)
        if jump and not self.held:
            self.contact("touchStart", stick, self.jump)
        self.held = jump

    def after_flag(self, index, state):
        return state

    def course(self, index, expected=(3, 2), *, running=False):
        if index and not running:
            self.act("next")
        name = self.page.locator("#course-name").text_content()
        if not running:
            self.act("play")
        self.pressed = self.held = False
        stick = self.page.locator("#joystick").bounding_box()
        button = self.page.locator("#jump").bounding_box()
        self.x = stick["x"] + stick["width"] / 2
        self.y = stick["y"] + stick["height"] / 2
        self.radius = stick["width"] * .30
        self.jump = {
            "id": 2, "x": button["x"] + button["width"] / 2,
            "y": button["y"] + button["height"] / 2,
        }
        self.still(f"{index+1}-01-start")
        state = self.mark()
        assert state["pads"][0]["kind"] == 7 and not state["learning"]
        target, ribbons, flags = 1, 0, 0
        glided = False
        events = set()
        gusts = 0
        for frame in range(350):
            self.steer(*route_input(state, target, self.held))
            self.step(135)
            state = self.mark()
            events.add(state["event"])
            if state["event"] == 13:
                gusts += 1
                if gusts == 1:
                    self.still(f"{index+1}-02-hoop")
            assert state["falls"] == 0, (name, target, state)
            if not glided and state["gliding"] and state["seconds"] > 2:
                self.still(f"{index+1}-02-glide")
                glided = True
            if state["flags"] > flags:
                flags = state["flags"]
                self.still(f"{index+1}-0{2+flags}-flag")
                state = self.after_flag(index, state)
            if state["complete"]:
                break
            goal = state["pads"][target]
            landed = state["ground"] == target and (not goal["ribbon"] or state["ribbons"] > ribbons)
            if landed or state["event"] in (5, 6, 13):
                target += 1
                ribbons = state["ribbons"]
        else:
            raise AssertionError(f"{name} did not finish at pad {target}")
        self.contact("touchEnd")
        assert glided and (state["ribbons"],state["flags"]) == expected
        assert gusts == sum(pad["kind"] == 12 for pad in state["pads"])
        for _ in range(6):
            self.step(180)
        assert self.page.locator("dialog").is_visible()
        self.still(f"{index+1}-05-finish")
        report = {
            "name": name, "events": sorted(events), "frames": frame + 1, "gusts": gusts,
            **{k: state[k] for k in ["seconds", "falls", "flags", "ribbons", "complete"]},
        }
        print(report, flush=True)
        return report

    def run(self):
        self.touch = self.page.context.new_cdp_session(self.page)
        self.evidence["input"] = "CDP touch stick and jump, 135 ms clock steps"
        self.evidence["courses"] = [self.course(i) for i in range(4)]
        self.act("home")
        self.touch.detach()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-routes")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    output = args.out.resolve() / "touch"
    output.mkdir(exist_ok=True, parents=True)
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            session = Routes(browser, f"http://127.0.0.1:{server.server_port}/", True, output, args.record)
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


if __name__ == "__main__":
    main()
