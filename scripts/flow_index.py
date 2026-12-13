"""Match visible Mobbin flow previews to the independently downloaded app archive.

Flow thumbnails are compared at the same scale as each set's phone viewport.
Only a frame number and error are stored. No login state or signed URLs are saved.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

# Read rendered previews, ignoring the attribution strip and surrounding web chrome.
SAMPLE = """(imgs, ratio) => imgs.map(el=>{
    if (!el.complete || el.naturalWidth < 80) return null;
    const canvas=document.createElement('canvas');
    canvas.width=32; canvas.height=64;
    const ctx=canvas.getContext('2d');
    ctx.imageSmoothingQuality='high';
    const height=Math.min(el.naturalHeight,el.naturalWidth*ratio);
    // Use the full source. With a responsive srcset, naturalWidth is density
    // corrected but the nine-argument canvas crop is in bitmap coordinates.
    ctx.drawImage(el,0,0,32,64*el.naturalHeight/height);
    return Array.from(ctx.getImageData(0,0,32,64).data);
})"""


def read_frames(page, row, ratio):
    # Horizontal preview rows use lazy loading. Scroll them in display order.
    frames = row.locator("a img")
    n = frames.count()
    if not n:
        return []
    for i in range(0,n,4):
        frames.nth(i).evaluate("el=>el.scrollIntoView({block:'nearest',inline:'start',behavior:'instant'})")
        page.wait_for_timeout(60)
    for _ in range(10):
        if frames.evaluate_all("xs=>xs.every(x=>x.complete)"):
            break
        page.wait_for_timeout(190)
    return frames.evaluate_all(SAMPLE,ratio)


def match(page, slug, resume=True):
    refs=ROOT/"apps"/slug/"references"
    index=json.loads((refs/"flows.json").read_text())
    screen_dir=refs/"mobbin"/"screens"
    output=refs/"flow-frames.json"
    matches=json.loads(output.read_text()) if resume and output.exists() else {}
    first=Image.open(screen_dir/"001.png")
    # Mobbin's export adds a branded strip at the bottom. Keep it intact on disk.
    ratio=round((first.height-0.102*first.width)/first.width,3)
    if first.width==1179: ratio=852/393
    def sample(file):
        with Image.open(file) as im:
            return np.asarray(im.convert("RGB").resize((32,64),Image.Resampling.LANCZOS,
                box=(0,0,im.width,min(im.height,round(im.width*ratio)))),dtype=np.float32)
    templates=np.stack([sample(p) for p in sorted(screen_dir.glob("*.png"))])
    page.goto(index["url"],wait_until="domcontentloaded",timeout=120_000)
    grid=page.locator('main [data-sentry-component="FlowsGrid"] > ol').last
    grid.locator("li").first.wait_for(timeout=90_000)
    box=grid.evaluate("e=>[e.getBoundingClientRect().top+window.scrollY,e.getBoundingClientRect().height]")
    wanted={r["url"].split("/")[-1]: r for r in index["flows"]}
    print(slug,"matching",len(wanted),"flows",len(templates),"screens",flush=True)
    for y in range(round(box[0])-180,round(sum(box))+750,670):
        page.evaluate("y=>window.scrollTo({top:y,behavior:'instant'})",y)
        page.wait_for_timeout(195)
        ids=grid.locator("li[data-sentry-component=FlowCell]").evaluate_all(
            """xs=>xs.map(e=>e.querySelector("a[href^='/flows/']")?.pathname.split('/').pop()).filter(Boolean)""")
        for uid in ids:
            if uid not in wanted:
                continue
            f=wanted[uid]
            old=matches.get(uid,[])
            if old and len(old)==f["count"] and all(old):
                continue
            row=grid.locator('li[data-sentry-component=FlowCell]').filter(has=page.locator('a[href="/flows/'+uid+'"]')).first
            try:
                raw=read_frames(page,row,ratio)
            except Exception as exc:
                print("Row changed",uid,type(exc).__name__,flush=True)
                continue
            out=[]
            for i,sample_data in enumerate(raw):
                if sample_data is None:
                    out.append(old[i] if len(old)>i else None)
                    continue
                preview=np.array(sample_data,dtype=np.float32).reshape(64,32,4)[:,:,:3]
                delta=np.abs(templates-preview).mean(axis=(1,2,3))
                best=int(np.argmin(delta))
                out.append({"screen":best+1, "mae":round(float(delta[best]),3),
                            "margin":round(float(np.partition(delta,1)[1]-delta[best]),3)})
            if out:
                matches[uid]=out
                output.write_text(json.dumps(matches,indent=2)+"\n")
                print(f["number"], f["name"], sum(bool(s) for s in out),"/",f["count"],flush=True)
    print("Flow review",slug,len(matches),"of",len(wanted),flush=True)
    return matches
