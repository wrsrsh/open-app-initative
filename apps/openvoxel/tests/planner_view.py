"""Verify the planner keeps its orbit while looking over trees and walls."""

from playwright.sync_api import sync_playwright

from play import host


def main():
    server=host()
    try:
        with sync_playwright() as playwright:
            browser=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            page=browser.new_page()
            page.goto(f"http://127.0.0.1:{server.server_port}/plans.js")
            result=page.evaluate("""async()=>{
                const {planView}=await import("./plans.js");
                const {createEngine}=await import("./engine.js");
                const engine=await createEngine();
                engine.start(7031,0);
                const proposal=engine.proposal(0);
                const camp=engine.survey();
                const flat=new Uint8Array(144*144*2);
                const cells=new Float32Array([70,17,72,1,74,21,72,1]);
                const ring=flat.slice();
                for(let z=0;z<144;z++)for(let x=0;x<144;x++){
                    // Four block high ring enclosing a level site.
                    if(Math.max(Math.abs(x-72),Math.abs(z-72))===3)ring[(z*144+x)*2+1]=22;
                }
                const output=[];
                for(const aspect of [1200/750,390/844]){
                    for(let i=0;i<8;i++){
                        const angle=Math.PI*i/4;
                        const pitch=-.58;
                        const v=s=>planView(cells,s,angle,pitch,aspect);
                        const a=v(flat),b=v(ring);
                        if(a.yaw!==b.yaw||b.yaw!==angle)throw Error("Different bearing");
                        if(Math.abs(a.pitch-pitch+(aspect<1?.085:.035))>1e-6)throw Error("Unnecessary correction");
                        if(!(b.eye[1]>a.eye[1]&&b.pitch<a.pitch))throw Error("Camera behind a wall");
                        const clear=planView(proposal.cells,flat,angle-.49,pitch,aspect);
                        const view=planView(proposal.cells,camp,angle-.49,pitch,aspect);
                        output.push({aspect,i,change:clear.pitch-view.pitch});
                    }
                }
                return output;
            }""")
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    assert all(v["change"]>=0 for v in result)
    assert any(v["change"]==0 for v in result)
    assert any(v["aspect"]<1 and v["i"]==2 and v["change"]>0 for v in result)
    print(f"{len(result)} bearings at camp, clear field and enclosed site passed.")
    print("Camp lift in radians", [round(v["change"],3) for v in result])


if __name__=="__main__":
    main()
