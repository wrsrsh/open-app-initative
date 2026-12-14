"""Compare the cropped renderer with the complete scene at identical camera poses."""

from playwright.sync_api import sync_playwright
from play import host


def main():
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            page = browser.new_page()
            page.goto(f"http://127.0.0.1:{server.server_port}/engine.js")
            result = page.evaluate("""async () => {
                const { createEngine } = await import("./engine.js");
                const { renderView } = await import("./view.js");
                const engine = await createEngine();
                const canvas = document.createElement("canvas");
                const render = renderView(canvas,engine);
                const gl = canvas.getContext("webgl2");
                let calls = 0;
                const draw = gl.drawElements.bind(gl);
                gl.drawElements = (...a) => { calls++; draw(...a); };
                const views = [
                    ["camp", [72.5,19.6,112.5], 0,-.285,65],
                    ["arch", [70.5,21,103], -.58,-.143,64],
                    ["forest", [48,20.5,94], 1.19,-.12,95],
                    ["zenith", [72,20,110], 0,1.56,55],
                    ["ground", [72,20,110], 0,-1.56,65],
                    ["ridge", [73,44,98], -1.18,-.79,90],
                    ["south", [72,20,110], 3.13,-.21,65],
                    ["inlet", [71,12.4,67], 1.52,.04,55],
                    ["surface", [72.5,11.901,90], .35,-.18,95],
                    ["upstream", [63,12.1,73], 2.1,.23,65],
                    ["submerged", [72.5,10.8,90], .125,.225,65,true],
                    ["narrow", [92,22,88], .3,-.22,55],
                    ["one lamp", [72.5,19.6,112.5], 0,.2,65,false,4],
                    ["north lights", [72.5,19.6,112.5], 0,.2,65,false,7],
                    ["reflection", [70,16,99], -.33,-.05,95,false,7]
                ];
                const output=[];
                for (const [width,height] of [[512,320],[240,520]]) {
                    canvas.width = width; canvas.height = height;
                    // Warm the terrain uploads and shadow map before counting draws.
                    render(engine.state(),2);
                    for (const [name,eye,yaw,pitch,fov,underwater=false,signals=0] of views) {
                        const state = {...engine.state(),eye,yaw,pitch,underwater,signals};
                        if (signals) state.hour = 21;
                        const frame = (cull,lit=signals) => {
                            state.signals=lit;
                            const rgba = new Uint8Array(width*height*4);
                            calls = 0;
                            render(state,2,{cull,fov,hideAim:true});
                            gl.readPixels(0,0,width,height,gl.RGBA,gl.UNSIGNED_BYTE,rgba);
                            if(gl.getError()) throw Error("WebGL error at "+name);
                            return {rgba,calls};
                        };
                        const all = frame(false), cropped = frame(true);
                        let different = 0;
                        for (let i=0; i<all.rgba.length; i++) {
                            if (all.rgba[i]!==cropped.rgba[i]) different++;
                        }
                        if (signals) {
                            // The lens above High Bell is within view. The third
                            // signal must additionally change the northern sky.
                            const previous = frame(true, signals===4 ? 0 : 4);
                            let changed = 0;
                            for (let i=0; i<all.rgba.length; i+=4) {
                                if (all.rgba[i]!==previous.rgba[i]) changed++;
                            }
                            if (changed < (signals===4 ? 10 : 1000)) throw Error("No lights at "+name);
                        }
                        output.push({width,height,name,different,all:all.calls,cropped:cropped.calls});
                    }
                }
                return output;
            }""")
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    for view in result:
        assert view["different"] == 0, view
        assert view["cropped"] <= view["all"], view
    draws = sum(v["all"] for v in result)
    cropped = sum(v["cropped"] for v in result)
    assert cropped < draws
    print(f"{len(result)} identical views, {draws} → {cropped} indexed terrain draws")


if __name__ == "__main__":
    main()
