"""Exercise the browser controller reader against synthetic standard samples."""

from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread

from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent

CHECK = """async () => {
    const {gamepad,padMenu} = await import("./gamepad.js");
    let lost=0;
    const reader=gamepad(() => lost++);
    function step(held=[],axes=[],dt=.016,mapping="standard"){
        controllerSample({held,axes,mapping});
        return reader.poll(dt);
    }
    function check(value,label){if(!value)throw Error(label);}
    check(!reader.poll(.016),"empty ports");
    check(!step([0],[1,0],.016,""),"unmapped pad");
    check(!step([],[.12,.14,.1,-.1]),"stick drift");
    const first=step([0],[1,1,0,-1]);
    check(first.pressed(0)&&first.down(0)&&first.ry===-1,"first press");
    check(Math.abs(Math.hypot(first.x,first.y)-1)<.00001,"diagonal speed");
    const hold=step([0]);
    check(hold.down(0)&&!hold.pressed(0),"no double press");
    reader.release();
    check(!step([0])&&!step([],[0,-1]),"held across screens");
    step();
    check(step([13]).direction==="down","first menu step");
    check(!step([13],[],.2).direction,"repeat delay");
    check(step([13],[],.2).direction==="down","menu repeat");
    check(step([14]).direction==="left","change direction");
    step();
    window.dispatchEvent(new Event("blur"));
    check(!step([1]),"unfocused");
    window.dispatchEvent(new Event("focus"));
    check(!step([1]),"held across focus");
    step();

    document.body.innerHTML='<button id="start">Start</button><button disabled>Locked</button>'+
        '<button hidden>Hidden</button><select><option>One</option><option>Two</option></select>'+
        '<input type="range" min=".1" max=".8" step=".1" value=".3"><input type="checkbox">';
    let cancelled=0, clicked=0, changed=0;
    const body=document.body, firstButton=body.firstElementChild;
    firstButton.addEventListener("click",()=>clicked++);
    body.addEventListener("change",()=>changed++);
    const press=(index)=>{
        step();
        padMenu(step([index]),body,()=>cancelled++,firstButton);
    };
    press(0);
    check(clicked===1,"primary action");
    press(13);
    check(document.activeElement.tagName==="SELECT","skip unavailable controls");
    press(15);
    check(document.activeElement.selectedIndex===1,"select next");
    press(13);
    press(14);
    check(document.activeElement.value==="0.2","slider");
    press(13);
    press(0);
    check(document.activeElement.checked && changed===3,"checkbox");
    press(1);
    check(cancelled===1,"back");
    controllerSample({disconnect:true});
    check(!reader.poll(.016)&&!reader.poll(.016)&&lost===1,"disconnect");
    check(!reader.using(),"restore pointer hints");
    step([0]);
    Object.defineProperty(navigator,"getGamepads",{value:() => {throw Error("restricted")}});
    check(!reader.poll(.016)&&lost===2,"API access withdrawn");
}"""


def main():
    handler = partial(SimpleHTTPRequestHandler, directory=HERE)
    server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
    Thread(target=server.serve_forever, daemon=True).start()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.add_init_script(path=HERE / "test-pad.js")
            page.goto(f"http://127.0.0.1:{server.server_port}/gamepad.js")
            page.evaluate(CHECK)
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Standard samples, release, focus, menus and disconnect passed.")


if __name__ == "__main__":
    main()
