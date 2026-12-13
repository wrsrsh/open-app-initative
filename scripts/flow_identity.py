"""Reconcile visually similar Mobbin frames using identical decoded thumbnails.

Draw a phone at the same size from each of the two visible lists. A digest is
calculated in the browser. No private media requests or session state are saved.
"""
from collections import defaultdict
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]

DIGEST = """async elements => Promise.all(elements.map(async el => {
    if (!el.complete || el.naturalWidth < 80) return null;
    try {
        const canvas = Object.assign(document.createElement('canvas'), {width:360, height:780});
        const ctx = canvas.getContext('2d');
        ctx.drawImage(el, 0, 0, 360, 780);
        const hash = await crypto.subtle.digest('SHA-256',ctx.getImageData(0,0,360,780).data);
        return [Array.from(new Uint8Array(hash)).map(x=>x.toString(16).padStart(2,'0')).join(''),el.alt];
    } catch (err) { return null; }
}))"""


def harvest(page, folder, kind):
    listing = json.loads((folder/(kind+'.json')).read_text())
    index = {x['url'].split('/')[-1]: x for x in listing[kind]}
    cell = kind.title()[:-1]+"Cell"
    cache=folder/"mobbin"/("identity-"+kind+".json")
    ready={}
    if cache.is_file():
        ready=json.loads(cache.read_text())
        if len(ready)==len(index) and all(k in index for k in ready):
            return ready
    for attempt in range(5):
        try:
            page.goto(listing["url"],wait_until="domcontentloaded",timeout=90000)
            break
        except Exception:
            if attempt==4:
                raise
            page.wait_for_timeout(2000)
    grid = page.locator(f'main [data-sentry-component="{kind.title()}Grid"] > ol').last
    items = grid.locator(f'li[data-sentry-component="{cell}"]')
    items.first.wait_for(timeout=60_000)
    bounds = grid.evaluate("e=>[e.getBoundingClientRect().top+window.scrollY,e.getBoundingClientRect().height]")
    out = {k:v for k,v in ready.items() if k in index}
    for step in (650,420):
        for y in range(round(bounds[0])-140,round(sum(bounds))+step,step):
            page.evaluate("y=>window.scrollTo({top:y,behavior:'instant'})",y)
            page.wait_for_timeout(280)
            ids = items.evaluate_all("""(xs,kind)=>xs.map(e=>e.querySelector('a[href^="/'+kind+'/"]')?.pathname.split('/').pop()).filter(Boolean)""",kind)
            for uid in ids:
                if uid not in index or uid in out:
                    continue
                row=items.filter(has=page.locator('a[href="/'+kind+'/'+uid+'"]')).first
                imgs=row.locator('a img')
                n=imgs.count()
                want=index[uid].get('count',1)
                if n!=want:
                    continue
                for i in range(0,n,5):
                    imgs.nth(i).evaluate("e=>e.scrollIntoView({block:'nearest',inline:'start',behavior:'instant'})")
                for _ in range(8):
                    if imgs.evaluate_all("xs=>xs.every(e=>e.complete&&e.naturalWidth>0)"):
                        break
                    page.wait_for_timeout(140)
                frames=imgs.evaluate_all(DIGEST)
                if len(frames)==want and all(frames):
                    out[uid]=frames
                    if len(out)%10==0:
                        cache.write_text(json.dumps(out,indent=2)+"\n")
            if len(out)==len(index):
                break
        if len(out)==len(index):
            break
    print(folder.parent.name,kind,len(out),len(index),flush=True)
    cache.write_text(json.dumps(out,indent=2)+"\n")
    return out


def reconcile(page, app):
    folder=ROOT/"apps"/app/"references"
    data = {kind:harvest(page,folder,kind) for kind in ("screens","flows")}
    screens=json.loads((folder/"screens.json").read_text())["screens"]
    by_hash=defaultdict(list)
    for screen in screens:
        uid=screen['url'].split('/')[-1]
        if uid in data['screens']:
            digest,alt=data['screens'][uid][0]
            by_hash[digest].append(screen['number'])
    matches=json.loads((folder/"flow-frames.json").read_text())
    changes=[]
    resolved=0
    for uid,imgs in data['flows'].items():
        if uid not in matches or len(imgs)!=len(matches[uid]):
            continue
        for i,(digest,alt) in enumerate(imgs):
            candidates=by_hash[digest]
            if len(candidates)!=1:
                continue
            row=matches[uid][i]
            if row["screen"]!=candidates[0]:
                changes.append([uid,i+1,row["screen"],candidates[0]])
                row['visualNearest']=row['screen']
            row['screen']=candidates[0]
            row['identity']="thumbnail"
            resolved+=1
    # An exported screen can be bit-for-bit identical to another screen even
    # though its URL is different (returning to a previous surface). When that
    # happens the release's sequence of first appearances distinguishes them.
    # Leave animation keyframes labeled as visual estimates. They use a
    # different preview element and can be unavailable for direct hashing.
    by_number={s['number']:s for s in screens}
    flows=json.loads((folder/"flows.json").read_text())["flows"]
    used=set()
    for flow in flows:
        uid=flow["url"].split("/")[-1]
        assert len(matches[uid])==flow['count']
        for i,row in enumerate(matches[uid]):
            expected=len(used)+1
            if uid in data["flows"]:
                digest=data["flows"][uid][i][0]
                candidates=by_hash[digest]
                if len(candidates)>1 and row['screen'] in candidates:
                    if expected in candidates:
                        if row['screen']!=expected:
                            row.setdefault('visualNearest',row['screen'])
                            row['screen']=expected
                        row['identity']="duplicate-resolved-by-order"
                    else:
                        row["identity"]="reused-duplicate"
            row.setdefault("identity","visually-matched")
            assert row['screen'] in by_number
            used.add(row['screen'])
    print(app,"screen coverage",len(used),"/",len(screens),flush=True)
    cache=folder/"mobbin"
    (cache/"identity.json").write_text(json.dumps(data,indent=2)+"\n")
    (folder/"flow-frames.json").write_text(json.dumps(matches,indent=2)+"\n")
    print(app,'identical',resolved,'changes',len(changes),changes[:12],flush=True)
