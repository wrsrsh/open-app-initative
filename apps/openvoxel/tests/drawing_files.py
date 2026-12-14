"""Check drawing file transfers and trial placements through the shipped Wasm."""

from playwright.sync_api import sync_playwright

from play import host


def verify(page):
    report = page.evaluate("""async () => {
        const {createEngine}=await import("./engine.js");
        const e=await createEngine();
        const same=(a,b)=>a.length===b.length && a.every((v,i)=>v===b[i]);
        function check(ok,step){ if(!ok)throw new Error(step); }
        const before=e.save(), custom=e.catalogue().length;
        check(e.sketch(-1)===0, "empty sheet");
        const title="Garden 🌼";
        check(e.sketchName(title)===0 && e.sketchInfo().name===title, "unicode");
        check(e.sketchName("a".repeat(25))!==0 && e.sketchInfo().name===title, "name rejected");
        check(e.sketchChange(0,0,7,1<<24,1<<16)===0, "two halves of brush");
        const copy=e.sketchFile();
        const {grid,pivot,undo,limit,side}=e.sketchInfo();
        check(grid[24]===7 && grid[48]===7 && pivot===24 && undo===1 && limit===128 && side===7,"grid");
        check(e.sketchChange(0,1,16,1,0)!==0, "protected block");
        check(e.sketchChange(0,1,1,0,1<<17)!==0, "outside grid");
        check(e.sketch(4)!==0, "locked observatory");
        check(e.sketch(-2)!==0, "no build in sight");
        for(let i=0;i<copy.length;i++){
            const corrupt=copy.slice();
            corrupt[i]^=1;
            check(e.sketchInfo(corrupt)===null && e.sketch(-3,corrupt)!==0, "damaged file "+i);
        }
        check(e.sketchInfo(copy).name===title && same(e.sketchFile(),copy), "thumbnail");
        check(e.sketchInfo().undo===1 && e.sketchChange(6)===0 && e.sketchInfo().count===0, "undo");
        check(e.sketchChange(7)===0 && same(e.sketchFile(),copy), "redo");
        check(e.sketch(0)===0 && e.sketchInfo().count===13,"arch");
        const p=e.proposal(custom);
        check(!p.status && e.construct(p)===0 && e.havens().length===1,"place");
        check(e.sketch(1)!==0 && e.sketchChange(5)!==0,"locked while reviewing");
        check(e.review(true) && same(before,e.save()),"refund");
        e.start(7099,1);
        check(e.sketch(-3,copy)===0 && same(e.sketchFile(),copy),"cross-world load");
        check(e.sketchInfo().undo===0, "history isolated");
        const counts=[];
        for(const spec of e.catalogue()){
            check(e.sketch(spec.id)===0, "unlocked "+spec.id);
            const info=e.sketchInfo();
            check(info.count===spec.count && JSON.stringify(info.cost)===JSON.stringify(spec.cost), "bill");
            const preview=e.proposal(custom);
            check(!preview.status && e.construct(preview)===0, "construct "+spec.id);
            check(e.review(true),"return "+spec.id);
            counts.push(info.count);
        }
        return {counts, damaged:copy.length, title};
    }""")
    print(report)


def main():
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.goto(f"http://127.0.0.1:{server.server_port}/engine.js")
            verify(page)
            browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
