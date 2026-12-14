"""Assemble issue-level evidence from verified Open Apps captures.

Only application screenshots and continuous intervals from the AWS walkthrough
are eligible. Third-party artwork, tokens, diagnostics and acquisition caches
never enter this directory. No Linear credentials are required for planning.
"""
from __future__ import annotations

import argparse
import hashlib
from html import escape
import json
from pathlib import Path
import re
import subprocess

ROOT=Path(__file__).resolve().parents[1]


def read(path,default=None):
    return json.loads(path.read_text()) if path.is_file() else default


def sha(path):
    with path.open("rb") as handle:
        return hashlib.file_digest(handle,"sha256").hexdigest()


def clock(value):
    m,s=divmod(int(value),60)
    return f"{m}:{s:02d}"


def validate_run(name):
    if not re.fullmatch(r"[a-z]+-[0-9]{2,3}(?:-[a-z0-9]+)?", name):
        raise ValueError("Unexpected run name")
    folder = ROOT / "checkpoints" / name
    info = read(folder/"comparison.json")
    meta = read(folder/"capture.json")
    if not info or not meta or info["run"] != name or meta["name"] != name or info["scheme"] != meta["scheme"]:
        raise ValueError("Mismatched evidence manifest")
    if info["recording"] != meta["video"] or meta["video"]["file"] != "flow.mp4" or sha(folder/"flow.mp4") != meta["video"]["sha256"]:
        raise ValueError("Recording failed validation")
    signed = {row["name"]:row for row in meta["captures"]}
    if len(signed) != len(info["screens"]) or len({s["name"] for s in info["screens"]}) != len(signed):
        raise ValueError("Capture count changed")
    last = -1
    for s in info["screens"]:
        if not re.fullmatch(r"[a-zA-Z0-9._-]+",s["name"]):
            raise ValueError("Unsafe screen name")
        if not re.fullmatch(r"screens/[A-Za-z0-9._-]+\.(png|jpe?g)",s["file"]) or not (folder/s["file"]).resolve().is_relative_to((folder/"screens").resolve()):
            raise ValueError("Ineligible screenshot")
        row = signed[s["name"]]
        for field in ("file","test","sha256","elapsed"):
            if row[field] != s[field]:
                raise ValueError("Capture identity changed")
        if sha(folder / s["file"]) != s["sha256"]:
            raise ValueError("Capture digest mismatch")
        if s["elapsed"] is None or s["elapsed"] < last:
            raise ValueError("Invalid screen times")
        last = s["elapsed"]
    return folder, info


def referenced(issue, sources, flows):
    """Use screen links named on the issue. Fall back to flow links only when needed."""
    body = issue["description"]+"\n"+issue["reference"]
    direct = {r for r, url in sources.items() if url and url in body}
    native = set(re.findall(r"(?:/references/|^)([A-Za-z0-9-]+\.png)",body))
    declared = [f for f in flows if f["url"] in body]
    if not direct:
        direct = {s for f in declared for s in f["sequence"]}
    return direct, native


def segment(rows, references, names=(), seconds=85):
    """Find an uncut span containing the most distinct declared checkpoints.

    Do not use image score, color error or successful test status to select the
    span. Prefer earlier and shorter intervals for ties. Large gaps or tests in
    between matches split an interval.
    """
    candidates=[]
    for idx, first in enumerate(rows):
        if first.get("exclusionReason"):
            continue
        if first.get("reference") not in references and first["name"] not in names:
            continue
        matching=[]
        independent=set()
        for j in range(idx,len(rows)):
            row=rows[j]
            if row.get("exclusionReason") or row.get("timingReview") or (j>idx and row.get("clockJump")):
                break
            if row["test"] != first["test"] or row["elapsed"]-first["elapsed"]>seconds:
                break
            if row.get("reference") in references or row["name"] in names:
                if matching and j-matching[-1]>4:
                    break
                matching.append(j)
                independent.add(row.get("reference") or row["name"])
                candidates.append(((len(independent),len(matching),-(j-idx+1-len(matching)),-idx),list(matching)))
    return max(candidates,default=((),[]),key=lambda entry:entry[0])[1]


def plan_issue(folder, report, issue, number, ticket, sources, prefixes, duration):
    app=report["app"]
    rows=report["screens"]
    target, native=referenced(issue,sources,report["flows"])
    explicit=prefixes.get(issue["title"])
    if explicit is not None and (not isinstance(explicit, list) or not explicit or
                                 any(not isinstance(x, str) or not re.fullmatch(r"[A-Za-z0-9._-]+",x) for x in explicit) or
                                 len(set(explicit)) != len(explicit)):
        raise ValueError("Expected distinct checkpoint names for " + issue["title"])
    manual=set(explicit or [])
    # A source reused in two different situations is not evidence for both.
    # Several preview frames can share one URL. Require individual action
    # mappings for those pages and for the Flighty public source library.
    if app=="openflighty" or report.get("summary",{}).get("referenceSet")=="public preview":
        target=set()
        native=set()
    # Explicit actions take precedence over broad or shared reference links. If
    # the named actions did not run, never replace them with an adjacent feature.
    matched=segment(rows, set() if manual else target, manual)
    if not manual and not matched and native:
        matched=segment(rows,native)
    outputs=[]
    all_rows=[s for s in rows if not s.get("exclusionReason") and
              (s.get("reference") in target|native or s["name"] in manual)]
    result=dict(ticket=ticket["id"],url=ticket["url"],title=issue["title"],number=number,reference=issue["reference"],
        target=sorted(target),native=sorted(native),declared=sorted(manual),captures=[r["name"] for r in all_rows],
        missing=sorted(target-{x["reference"] for x in all_rows}),
        missingDeclared=sorted(manual-{x["name"] for x in all_rows}),window=[],outputs=outputs)
    if not matched:
        return result
    first,last=matched[0],matched[-1]
    result["window"]=[rows[i]["name"] for i in matched]
    result["test"]=rows[first]["test"]
    endpoints=[first,last] if last!=first else [first]
    for i in endpoints:
        screen=rows[i]
        outputs.append(dict(kind="screen",file=screen["file"],name=screen["name"],sha256=screen["sha256"],
            time=screen["elapsed"],ref=screen.get("reference"),score=screen.get("score")))
    if last>first:
        # Keep context on each side but do not cross into a separate test.
        lower=rows[first-1]["elapsed"] if first>0 else 0
        upper=rows[last+1]["elapsed"] if last+1<len(rows) else duration
        start=round(max(lower,rows[first]["elapsed"]-0.42),3)
        end=round(min(duration,upper,rows[last]["elapsed"]+0.55),3)
        if end > start and end >= rows[last]["elapsed"]:
            outputs.append(dict(kind="video",file=f'issues/{ticket["id"]}.mp4',start=start,end=end,
                               frames=len(matched),test=rows[first]["test"]))
    return result


def extract(folder, item):
    from motion import movie_info
    if item["kind"]!="video":
        return
    dest=folder/item["file"]
    temp=dest.with_suffix(".partial.mp4")
    length=round(item["end"]-item["start"],3)
    cmd=["ffmpeg","-nostdin","-y","-v","error","-ss",str(item["start"]),"-i",str(folder/"flow.mp4"),
         "-t",str(length),"-map","0:v:0","-c:v","libx264","-threads","2","-pix_fmt","yuv420p",
         "-crf","19","-preset","veryfast","-map_metadata","-1","-movflags","+faststart",str(temp)]
    try:
        subprocess.run(cmd,check=True)
        rate,frames=movie_info(temp)
        if abs(frames/rate-length)>.12 or frames<2:
            raise ValueError("Truncated issue recording")
        temp.replace(dest)
    finally:
        temp.unlink(missing_ok=True)
    item.update(sha256=sha(dest),duration=round(frames/rate,3))


def index(folder, report, tickets):
    intro=f"{escape(report['run'])} · {escape(report['scheme'])} · {escape(report['status'])}"
    html=["<!doctype html><html lang=en><meta charset=utf-8><meta name=viewport content='width=device-width,initial-scale=1'>",
          "<title>"+intro+"</title><style>body{margin:36px auto;padding:0 4vw;max-width:1090px;font:16px/1.5 system-ui;color:#14151c}",
          "a{color:#304fa1}section{border-top:1px solid #d4d7df;margin:2em 0;padding-top:10px}.frames{display:flex;flex-wrap:wrap;gap:22px}",
          "figure{margin:0;width:min(280px,85vw)} img,video{max-width:100%;border-radius:12px;box-shadow:0 5px 16px #2436591e}figcaption{font-size:.8em}",
          "</style><body><a href=../index.html>Full walkthrough and ranking</a><h1>"+intro+"</h1>",
          "<p>Each clip is one continuous interval in the AWS test recording. The two stills mark the first and last selected checkpoints. A match documents an observed state. It does not close acceptance checks. The signed-in reference stays on the original site.</p>"]
    for r in tickets:
        html.append(f'<section id="{r["ticket"]}"><h2><a href="{escape(r["url"])}">{r["ticket"]}</a> · {escape(r["title"])}</h2>')
        html.append(f'<p><a href="{escape(r["reference"])}">Reference</a> · {len(r["captures"])} linked captures · {len(r["window"])} selected in one test</p>')
        if r["missing"]:
            html.append("<p>Uncaptured references · "+", ".join(r["missing"])+"</p>")
        if r.get("missingDeclared"):
            html.append("<p>Missing actions · "+escape(", ".join(r["missingDeclared"]))+"</p>")
        if not r["outputs"]:
            html.append("<p>No eligible step in this run.</p>")
        html.append('<div class="frames">')
        for item in r["outputs"]:
            url="../"+item["file"]
            if item["kind"]=="video":
                label=clock(item["start"])+" – "+clock(item["end"])
                if "sha256" in item:
                    html.append(f'<figure><video src="{url}" playsinline preload="none" controls></video><figcaption>Excerpt · {label}</figcaption></figure>')
                else:
                    html.append(f'<a href="../flow.mp4#t={item["start"]},{item["end"]}">Walkthrough · {label}</a>')
            else:
                label=escape(item["name"])+" · "+clock(item["time"])
                if item["score"] is not None: label+=" · "+str(item["score"])
                html.append(f'<figure><a href="{url}"><img src="{url}" alt="{label}" loading="lazy"></a><figcaption>{label}</figcaption></figure>')
        html.append("</div></section>")
    html.append("</body></html>")
    (folder/"issues"/"index.html").write_text("\n".join(html))


def build(name,render=False,only=None):
    from compare import write_csv
    from motion import movie_info
    folder,report=validate_run(name)
    app=report["app"]
    root=ROOT/"apps"/app
    doc=read(root/"docs/issues.json")
    custom=read(root/"docs/issue-captures.json",{})
    linked=read(ROOT/".work/linear-state.json")[app]["issues"]
    refs=read(root/"references/screens.json",{"screens":[]})
    sources={f'{r["number"]:03d}':r["url"] for r in refs["screens"]}
    rate,frames=movie_info(folder/"flow.mp4")
    tickets=[]
    if not set(custom).issubset({x["title"] for x in doc}):
        raise ValueError("Issue title changed")
    output=folder/"issues"
    output.mkdir(exist_ok=True)
    prior=read(output/"index.json",{})
    checked={ (r["ticket"],a.get("start"),a.get("end")):a for r in prior.get("issues",[]) for a in r["outputs"] if a["kind"]=="video" and a.get("sha256") }
    for i,row in enumerate(doc[:-1],1):
        ticket=linked[row["title"]]
        if not re.fullmatch(r"HUG-[0-9]+",ticket["id"]) or not ticket["url"].startswith("https://linear.app/taicu/issue/"+ticket["id"]+"/"):
            raise ValueError("Unknown destination")
        info=plan_issue(folder,report,row,i,ticket,sources,custom,frames/rate)
        for item in info["outputs"]:
            if item["kind"]=="video":
                stored=checked.get((ticket["id"],item["start"],item["end"]))
                if (stored and prior.get("sourceSHA256")==report["recording"]["sha256"] and
                    (folder/item["file"]).is_file() and sha(folder/item["file"])==stored["sha256"]):
                    item.update(sha256=stored["sha256"],duration=stored["duration"])
                elif render and (not only or ticket["id"] in only):
                    extract(folder,item)
        tickets.append(info)
    data={"run":name,"app":app,"scheme":report["scheme"],"sourceSHA256":report["recording"]["sha256"],"status":report["status"],"issues":tickets}
    (output/"index.json").write_text(json.dumps(data,indent=2,ensure_ascii=False)+"\n")
    write_csv(output/"coverage.csv",tickets,["ticket","title","target","native","declared","captures","missing","missingDeclared","test","window","reference","url"])
    index(folder,report,tickets)
    print(name,sum(bool(t["outputs"]) for t in tickets),"/",len(tickets),"issues with evidence",
          sum(o["kind"]=="video" and "sha256" in o for t in tickets for o in t["outputs"]),"verified excerpts")
    return data


async def publish(sync,name,identifiers,*,include_images=True):
    """Upload an explicit set of inspected tickets only, leaving prior versions intact."""
    import linear_media
    folder,report=validate_run(name)
    data=read(folder/"issues/index.json")
    if data["app"] != report["app"] or data["sourceSHA256"]!=report["recording"]["sha256"]:
        raise ValueError("Issue plan is stale")
    requested=set(identifiers)
    if not requested or not requested.issubset({r["ticket"] for r in data["issues"]}):
        raise ValueError("Specify known issues for this run")
    for ticket in data["issues"]:
        key=ticket["ticket"]
        if key not in requested: continue
        if sync.ledger[data["app"]]["issues"][ticket["title"]]["id"]!=key:
            raise ValueError("Issue link changed")
        for item in ticket["outputs"]:
            video=item["kind"]=="video"
            if not video and not include_images: continue
            file=(folder/item["file"]).resolve(strict=True)
            if not file.is_relative_to(folder.resolve()) or sha(file)!=item["sha256"]:
                raise ValueError("File identity changed")
            if video:
                if file != (folder/"issues"/(key+".mp4")).resolve():raise ValueError("Unexpected movie")
                label="Recorded steps"
                note=f'{item["frames"]} related checkpoints · {clock(item["start"])} – {clock(item["end"])} · {report["status"]}'
            else:
                row=next(r for r in report["screens"] if r["name"]==item["name"])
                if row["sha256"]!=item["sha256"] or file!=(folder/row["file"]).resolve():raise ValueError("Unverified screen")
                label=item["name"]
                score=f' · visual score {item["score"]}' if item["score"] is not None else " · unscored"
                note=f'AWS walkthrough at {clock(item["time"])}'+score
            title=data["scheme"]+" · "+name+" · "+label
            await linear_media.attach(sync,data["app"],key,file,title,note,filename=name+"-"+file.name)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run")
    parser.add_argument("--render",action="store_true")
    parser.add_argument("--ticket",action="append")
    args=parser.parse_args()
    build(args.run,args.render,args.ticket)
