"""Measure weather inside a roofed room and outside on the same frame."""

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
                const { weatherSound } = await import("./device.js");
                const engine = await createEngine();
                const canvas = document.createElement("canvas");
                canvas.width=600; canvas.height=375;
                const render = renderView(canvas,engine);
                const gl = canvas.getContext("webgl2");
                const draw = gl.drawArraysInstanced.bind(gl);
                let skip=false;
                gl.drawArraysInstanced = (...a) => { if(!skip || a[2]!==6) draw(...a); };

                engine.start(7031,1);
                const room=engine.proposal(3);
                if(room.turn!==0||room.status!==0)throw Error("Cabin plan changed");
                engine.construct(room);
                engine.review(false);
                engine.visitHaven(engine.havens()[0].key);
                const pixelCount = canvas.width*canvas.height;
                function frame(state,withoutWeather) {
                    const rgb=new Uint8Array(pixelCount*4);
                    skip=withoutWeather;
                    render(state,1.2,{hideAim:true, fov:state.pitch>1 ? 30 : 65});
                    gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,rgb);
                    if(gl.getError()) throw Error("WebGL weather pass failed");
                    return rgb;
                }
                function particles(state) {
                    const a=frame(state,true), b=frame(state,false);
                    let changed=0;
                    for(let i=0;i<a.length;i+=4){
                        if(a[i]!==b[i]||a[i+1]!==b[i+1]||a[i+2]!==b[i+2])changed++;
                    }
                    return changed;
                }
                async function level(state) {
                    const audio=new OfflineAudioContext(1,22050,22050);
                    const ambience=weatherSound(audio,audio.destination);
                    ambience(state);
                    const clip=await audio.startRendering();
                    const wave=clip.getChannelData(0);
                    let sum=0,peak=0;
                    for(const sample of wave) {
                        sum+=sample*sample;
                        peak=Math.max(peak,Math.abs(sample));
                    }
                    if(peak>=1)throw Error("Clipped audio");
                    return Math.sqrt(sum/wave.length);
                }
                const scores=[];
                for(const phase of ["dry","rain","snow"]){
                    if(phase!=="dry")engine.wake(4);
                    const state=engine.state();
                    const inside={...state,eye:[room.x+.5,state.eye[1],room.z-1.5],pitch:1.56};
                    const outside={...state,eye:[72.5,15.6,96.5],pitch:-.21,shelter:0};
                    scores.push({phase,indoorPixels:particles(inside),outdoorPixels:particles(outside),
                        outdoorRms:await level(outside),indoorRms:await level(inside),
                        underwaterRms:await level({...outside,underwater:true})});
                }
                return scores;
            }""")
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    dry, rain, snow = result
    for row in result:
        print(row)
        assert row["indoorPixels"] == row["underwaterRms"] == 0
    assert dry["outdoorPixels"] == dry["outdoorRms"] == dry["indoorRms"] == 0
    for row in (rain, snow):
        assert row["outdoorPixels"] > 300
        assert 0 < row["indoorRms"] < row["outdoorRms"] < 1
    assert snow["outdoorRms"] < rain["outdoorRms"]


if __name__ == "__main__":
    main()
