"""Check desktop navigation and win the second tour with real touch controls."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Session, host
from routes import Routes


def offset(state, rendered=None):
    """Horizontal distance of the next marker from the camera center line."""
    # Facing uses the position at activation. Momentum can move the bird
    # between the tap and the following rendered frame.
    axis = (rendered or state)["view"]["across"]
    marker = [p for p in state["pads"] if p["kind"] in (3, 8)][state["flags"]]
    x, _, z = state["position"]
    return axis[0]*(marker["x"]-x) + axis[2]*(marker["z"]-z)


class Gallery(Session):
    def run(self):
        self.act("tour", 1)
        self.still("01-wind")
        self.act("trail", 6)
        self.still("02-koi")
        self.act("tour", 0)
        self.act("trail", 2)
        self.act("tour", 1)
        assert self.page.inner_text("#course-name") == "Koi Narrows"
        self.act("play")
        start = self.mark()
        self.still("03-start")
        self.page.keyboard.down("e")
        for _ in range(6):
            self.step(100)
        self.page.keyboard.up("e")
        turned = self.mark()
        self.still("04-turned")
        assert abs(offset(turned)) > 1
        self.key("f")
        facing = self.mark()
        self.still("05-face")
        assert abs(offset(facing)) < .02
        assert start["position"] == turned["position"] == facing["position"]
        assert start["seconds"] == turned["seconds"] == facing["seconds"] == 0
        self.evidence["offsets"] = [offset(turned), offset(facing)]
        self.key("Escape")
        self.act("home")
        for w, h in [(320,568), (390,844), (569,320), (768,1024), (844,390),
                     (915,412), (1024,768), (1200,750)]:
            self.page.set_viewport_size({"width":w, "height":h})
            self.step()
            for tour in (0, 1):
                self.act("tour", tour)
                conflicts = self.page.evaluate("""()=>{
                    const boxes=[];
                    for(const name of ["#poster","#collections",".brand","#lobby nav","#lobby footer"]){
                        const b=document.querySelector(name).getBoundingClientRect();
                        if(b.left<0||b.right>innerWidth||b.top<0||b.bottom>innerHeight)return name;
                        for(const a of boxes){
                            if(a.left<b.right&&a.top<b.bottom&&a.right>b.left&&a.bottom>b.top){
                                return [name,a.name];
                            }
                        }
                        boxes.push({...b.toJSON(),name});
                    }
                }""")
                assert not conflicts, (w,h,tour,conflicts)
            self.evidence.setdefault("sizes", []).append([w,h])


class Races(Routes):
    def wardrobe(self, allowed):
        self.act("outfit")
        assert self.page.locator(".livery").count() == 10
        for i in range(4, 10):
            node = self.page.locator(f'.livery[data-v="{i}"]')
            assert node.is_enabled() == (7 <= i < 9 and allowed), i

    def after_flag(self, index, state):
        if index < 2:
            return state
        self.contact("touchEnd")
        self.pressed = self.held = False
        self.act("face")
        aimed = self.mark()
        assert abs(offset(state, aimed)) < .02, aimed
        self.still(f"{index+1}-0{2+state['flags']}-turn")
        return aimed

    def run(self):
        self.touch = self.page.context.new_cdp_session(self.page)
        self.act("tour", 1)
        assert self.page.inner_text("#course-name") == "Pinwheel Bay"
        self.still("0-01-wind")
        self.wardrobe(False)
        self.act("close")
        self.evidence["input"] = "two CDP touch contacts, 135 ms clock steps"
        results = []
        for i, count in enumerate([(3,2),(4,2),(4,2),(8,3)]):
            result = self.course(i, count)
            assert result["gusts"] == result["ribbons"]
            results.append(result)
        assert [r["name"] for r in results] == [
            "Pinwheel Bay", "Tangerine Run", "Koi Narrows", "Comet Relay"
        ]
        self.evidence["races"] = results
        self.act("home")
        self.touch.detach()
        self.act("logbook")
        assert self.page.locator(".flight-row time").count() == 4
        assert self.page.locator(".postcard i").count() == 4
        assert "Wind Tour" in self.page.inner_text(".flight-total")
        self.still("5-01-seals")
        self.act("close")
        self.wardrobe(True)
        self.still("5-02-prizes")
        self.act("suit", 7)
        assert self.mark()["outfit"] == 7
        self.act("trail", 4)
        self.still("5-03-pinwheel")
        self.wardrobe(True)
        self.act("suit", 8)
        assert self.mark()["outfit"] == 8
        self.act("trail", 7)
        self.still("5-04-moonbeam")
        self.act("tour", 0)
        assert self.page.locator("#cards .clean").count() == 0
        self.act("tour", 1)
        assert self.page.inner_text("#course-name") == "Comet Relay"
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=lobby]")
        self.step()
        assert self.mark()["outfit"] == 8
        self.act("tour", 1)
        assert self.page.locator("#cards .clean").count() == 4
        self.wardrobe(True)
        self.act("close")
        self.act("remix")
        self.still("5-05-remix")
        assert self.mark()["mode"] == 2
        self.act("test")
        assert sum(p["kind"] == 12 for p in self.mark()["pads"]) == 3
        self.act("back-edit")
        self.act("home")
        self.act("tour", 1)
        self.act("logbook")
        assert self.page.locator(".postcard i").count() == 4
        self.evidence["prizes"] = ["Pinwheel","Moonbeam"]


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openplay-wind"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            for device, journey in (("desktop", Gallery), ("touch", Races)):
                out = args.out.resolve() / device
                out.mkdir(exist_ok=True, parents=True)
                run = journey(browser, url, device == "touch", out, args.record)
                try:
                    run.run()
                    run.finish()
                except Exception:
                    run.still("failure")
                    print(run.mark())
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("All Wind Tour routes and both awards verified.")


if __name__ == "__main__":
    main()
