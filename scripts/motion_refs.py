"""Capture timestamped, rendered animation references from visible Mobbin screens.

The viewer exports PNGs. To preserve timing for motion comparisons, also sample
the displayed player without storing cookies, embedded object URLs or account data.
"""
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def collect(page, slug):
    folder=ROOT/'apps'/slug/'references'
    source=json.loads((folder/'screens.json').read_text())
    observed=json.loads((folder/'flow-frames.json').read_text())
    wanted={item['screen'] for flow in observed.values() for item in flow if item.get('identity')=='visually-matched'}
    index=folder/'motion.json'
    done=json.loads(index.read_text()) if index.exists() else {}
    for screen in source['screens']:
        number=screen['number']
        if number not in wanted:
            continue
        key=f'{number:03d}'
        target=folder/'mobbin/motion'/key
        if key in done and len(list(target.glob('*.png')))==len(done[key]['frames']):
            continue
        try:
            if page.url!=screen['url']:
                page.goto(screen['url'],wait_until="commit",timeout=35_000)
            video=page.locator('video').first
            video.wait_for(state="visible",timeout=25_000)
            video.evaluate("v=>v.pause()")
            page.wait_for_function("()=>{let v=document.querySelector('video');return v && v.readyState>=2 && v.duration>0 && isFinite(v.duration)}",timeout=25_000)
            metadata=video.evaluate("v=>[v.duration,v.videoWidth,v.videoHeight,v.getBoundingClientRect().width]")
            duration,width,height,box=metadata
            if not (0.05<=duration<=180 and box>260 and height/width>1.65):
                print(slug,number,"review player",metadata,flush=True);continue
            target.mkdir(exist_ok=True,parents=True)
            n=min(18,max(5,round(2*duration)))
            frames=[]
            for i in range(n):
                seconds=max(0.0,(duration-0.09)*i/(n-1))
                video.evaluate("(v,t)=>{v.pause();v.currentTime=t}",seconds)
                page.wait_for_function("()=>{let v=document.querySelector('video');return v && v.readyState>=2 && !v.seeking}",timeout=15_000)
                page.wait_for_timeout(70)
                filename=f"{i:03d}.png"
                video.screenshot(path=target/filename,timeout=12_000)
                actual=video.evaluate('v=>v.currentTime')
                frames.append({'file':filename,'seconds':round(actual,4)})
            done[key]={'url':screen['url'],'durationSeconds':round(duration,4),'width':width,'height':height,'frames':frames}
            index.write_text(json.dumps(done,indent=2,sort_keys=True)+"\n")
            print(slug,key,'sampled',len(frames),round(duration,2),'s',flush=True)
        except Exception as exc:
            print(slug,key,type(exc).__name__,flush=True)
    print(slug,len(done),'of',len(wanted),'candidate animations',flush=True)
