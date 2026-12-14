"""Rank confirmed screenshot pairs, and score visual coverage in reference order.

Only the explicit mapping between a test step and its reference is scored.
Video links use calibrated positions when available and omit uncertain matches.
Reference files are read locally and are never bundled into the team export.
"""
from __future__ import annotations

import argparse
import csv
from collections import Counter, defaultdict
from functools import lru_cache
from hashlib import file_digest
from html import escape
import json
import os
from pathlib import Path
import re
import statistics
import zipfile

import numpy as np
from PIL import Image, ImageOps
from skimage.metrics import structural_similarity

ROOT = Path(__file__).resolve().parents[1]
SCHEMES = {v["name"]: k for k, v in json.loads((ROOT / "docs/projects.json").read_text()).items()}
METHOD = ("Both screens are resampled to 393 × 852 points. The archive attribution strip is "
          "excluded from measurement only. The two top status corners are masked. "
          "Visual score = 100 × (0.70 × luminance SSIM + 0.30 × (1 − RGB MAE / 255)), "
          "floored at zero. Same-state pairings are declared before scoring. "
          "An ordered flow counts only captures in sequence within one recorded test. "
          "Missing steps count as zero in that score. Coverage and paired similarity are shown separately. "
          "Screens with different photos, language, dates, user data or platform versions may score lower. "
          "The scores do not test behavior, accessibility, timing or medical accuracy.")


def read(path, default=None):
    return json.loads(path.read_text()) if path.is_file() else default


def sha(path):
    with path.open("rb") as f:
        return file_digest(f, "sha256").hexdigest()


def mean(values):
    vals = list(values)
    return round(statistics.fmean(vals), 2) if vals else None


def compare_geometry(actual: Path, reference: Path, target: str):
    """Use 9:16 only for an identified publisher preview and a same-shape device."""
    if target.startswith("store/"):
        with Image.open(reference) as picture:
            compact = picture.size == (392, 696)
        if compact:
            with Image.open(actual) as capture:
                w, h = capture.size
            # SE screens are 750 × 1334. Keep full-height devices linked for
            # inspection, with no score, instead of stretching a short preview.
            if abs(w / h - 375 / 667) > 0.004:
                return None
            return 375, 667
    return 393, 852


def normalize(path, archive, size=(393, 852)):
    if size not in ((393, 852), (375, 667)) or (archive and size != (393, 852)):
        raise ValueError("Unknown screen geometry")
    with Image.open(path) as raw:
        im = ImageOps.exif_transpose(raw).convert("RGB")
        if archive:
            if im.width not in (1179, 1180) or im.height != 2676:
                raise ValueError(f"Unrecognized archive layout {im.size} for {path.name}")
            im = im.crop((0, 0, im.width, 2556))
        if abs(im.width / im.height - size[0] / size[1]) > 0.025:
            raise ValueError(f"Reference is framed or a different aspect ratio {path.name}")
        return np.asarray(im.resize(size, Image.Resampling.LANCZOS), dtype=np.float32)


def measure(a, b):
    if a.shape != b.shape or a.shape not in ((852, 393, 3), (667, 375, 3)):
        raise ValueError("Normalize both images before comparison")
    weights = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    h, w = a.shape[:2]
    keep = np.ones((h, w), dtype=bool)
    if h == 667:
        keep[:20, :] = False
    else:
        keep[:49, :120] = False
        keep[:49, -120:] = False
    # Equalize status corners before SSIM windows extend into neighboring pixels.
    lum_a, lum_b = a @ weights, b @ weights
    lum_a[~keep] = lum_b[~keep] = 128.0
    _, ss = structural_similarity(lum_a, lum_b, data_range=255.0, full=True)
    mae = np.abs(a - b).mean(axis=2)
    structural = float(ss[keep].mean())
    color = float(mae[keep].mean())
    score = max(0, 100 * (0.70 * structural + 0.30 * (1 - color / 255)))
    bands = {}
    first, last = round(200 * h / 852), round(646 * h / 852)
    for name, start, stop in (("top", 0, first), ("middle", first, last), ("bottom", last, h)):
        mask = keep[start:stop]
        bands[name] = round(float(mae[start:stop][mask].mean()), 2)
    return dict(score=round(score, 2), ssim=round(structural, 5), mae=round(color, 3),
                biggestColorGap=max(bands, key=bands.get), bandMAE=bands)


def ordered(steps, captures):
    """Longest ordered exact-ID alignment, tie-broken by sum of score."""
    @lru_cache(maxsize=None)
    def best(i, j):
        if i == len(steps) or j == len(captures):
            return (0, 0.0, ())
        choices = [best(i + 1, j), best(i, j + 1)]
        if steps[i] == captures[j]["reference"]:
            n, points, pairs = best(i + 1, j + 1)
            choices.append((n + 1, points + captures[j]["score"], ((i, j),) + pairs))
        return max(choices, key=lambda x: x[:2])
    return best(0, 0)


def preview_catalog(refs):
    """Retain the ordinal of each publicly visible frame, including partial flows.

    A preview page is a source for several states. Only a complete sequence can
    be used for flow scoring. Never overlay these ordinals on a full archive.
    """
    if (refs / "screens.json").is_file():
        return {}, [], {}
    records, flows, index = {}, [], {}
    for page in read(refs / "previews.json", []):
        address = page["url"]
        if not re.fullmatch(r"https://mobbin\.com/explore/(?:screens|flows)/[a-f0-9-]{36}", address):
            raise ValueError("Unexpected public preview address")
        key = address.rsplit("/", 1)[-1]
        steps = []
        frames = page["frames"]
        for frame in frames:
            n = len(records) + 1
            if not re.fullmatch(r"[a-f0-9-]{36}-\d{3}\.png", frame["file"]) or not re.fullmatch(r"[a-f0-9]{64}", frame["sha256"]):
                raise ValueError("Unexpected public preview file or digest")
            if frame["file"] != f"{key}-{frame['position']:03d}.png":
                raise ValueError("Frame identity differs from preview")
            records[f"{n:03d}"] = dict(frame, url=address)
            steps.append(dict(screen=n, identity="public preview"))
        if page["kind"] != "flows" or not page.get("completePreview") or not steps:
            continue
        if key in index or any(f["position"] != i or f["total"] != len(frames) for i, f in enumerate(frames, 1)):
            raise ValueError("Incomplete or duplicate public flow")
        index[key] = steps
        flows.append(dict(number=len(flows)+1, name=page["title"], count=len(steps), url=address))
    return records, flows, index


def flows_for(refs, matched):
    source = read(refs / "flows.json", {"flows": []})["flows"]
    index = read(refs / "flow-frames.json", {})
    if not (refs / "flows.json").exists():
        _, source, index = preview_catalog(refs)
    tests = defaultdict(list)
    for cap in matched:
        tests[cap["test"]].append(cap)
    # Use the mean when more than one intentional capture has the same reference.
    per_ref = defaultdict(list)
    for item in matched:
        per_ref[item["reference"]].append(item["score"])
    out = []
    for flow in source:
        key = flow["url"].rsplit("/", 1)[-1]
        frames = index[key]
        steps = [f"{item['screen']:03d}" for item in frames]
        if len(steps) != flow["count"]:
            raise ValueError(f"Frame count changed for {key}")
        result = [(ordered(steps, series), name, series) for name, series in tests.items()]
        (n, score, pairs), test, items = max(result, default=((0, 0, ()), None, []), key=lambda p: p[0][:2])
        seen = [s for s in steps if s in per_ref]
        rows = [{"step": i+1, "screen": steps[i], "capture": items[j]["name"], "elapsed": items[j]["elapsed"]}
                for i, j in pairs]
        out.append({**flow, "sequence": steps, "matched": len(seen), "coverage": round(100*len(seen)/len(steps), 1),
                    "pairedMean": mean(mean(per_ref[s]) for s in seen),
                    "inOrder": n, "orderedScore": round(score / len(steps), 2) if n else None,
                    "test": test if n else None, "alignment": rows, "missing": [s for s in steps if s not in per_ref],
                    "visualSourceMatches": sum(i.get("identity") != "thumbnail" for i in frames)})
    return out


def store_catalog(refs):
    """Only allow the images named in the captured US listing as direct sources."""
    files = {}
    for item in read(refs / "listing.json", {}).get("marketing", []):
        filename, source, expected = item["file"], item["url"], item["sha256"]
        target = "store/" + filename
        if (not re.fullmatch(r"[0-9]{3}\.jpg", filename) or target in files
                or not re.fullmatch(r"https://[a-z0-9.-]+\.mzstatic\.com/[^\s]+", source)
                or not re.fullmatch(r"[a-f0-9]{64}", expected)):
            raise ValueError("Invalid App Store reference")
        files[target] = item
    return files


def catalog(refs):
    sources = {f"{x['number']:03d}": x["url"] for x in read(refs / "screens.json", {"screens": []})["screens"]}
    sources.update({k: v["url"] for k, v in preview_catalog(refs)[0].items()})
    sources.update({k: v["url"] for k, v in store_catalog(refs).items()})
    for row in read(refs / "public.json", {}).get("images", []):
        sources[row["file"]] = row["origin"]
    for group, filename in [("official", "sources.json"), ("official/media", "metadata.json"),
                             ("official/extra", "sources.json")]:
        data = read(refs / group / filename, [])
        if isinstance(data, list):
            for row in data:
                if "file" in row:
                    sources[group + "/" + row["file"]] = row.get("source") or row.get("url", "")
    return sources


def locate(refs, target):
    archive = bool(re.fullmatch(r"\d{3}", target))
    if archive and not (refs / "screens.json").exists() and (refs / "previews.json").is_file():
        frame = preview_catalog(refs)[0].get(target)
        if not frame:
            raise ValueError(f"No public reference for {target}")
        root = refs / "mobbin" / "previews"
        path = root / frame["file"]
        if not path.resolve().is_relative_to(refs.resolve()) or sha(path) != frame["sha256"]:
            raise ValueError("Public preview digest mismatch")
        # Previews have no separate footer. Leave all on-screen content intact.
        return path, False
    path = refs / "mobbin" / "screens" / (target + ".png") if archive else refs / target
    if not path.resolve().is_relative_to(refs.resolve()):
        raise ValueError("Reference escapes project directory")
    if target.startswith("store/"):
        record = store_catalog(refs).get(target)
        if not record or path.is_symlink() or sha(path) != record["sha256"]:
            raise ValueError("Listing image does not match the declared source")
    return path, archive


def exclusions(app, run, captures, pairs):
    """Review may disqualify a mislabeled state, never substitute a better-scoring one."""
    entries = read(app / "docs" / "excluded-comparisons.json", {}).get(run.name, {})
    by_name = {row["name"]: row["sha256"] for row in captures}
    for key, entry in entries.items():
        if (key not in by_name or by_name[key] != entry["sha256"] or pairs.get(key) != entry["reference"]
                or not entry["reason"].strip()):
            raise ValueError("Exclusion does not match this recording and reference")
    return entries


def visual_only(app, pairs, links):
    """Document useful visual examples without adding them to scored alignments."""
    notes = read(app / "docs" / "visual-references.json", {})
    if set(pairs) & set(notes):
        raise ValueError("A scored pairing cannot also be visual-only")
    for name, note in notes.items():
        target = note.get("reference")
        if (not isinstance(note.get("reason"), str) or not note["reason"].strip()
                or not links.get(target, "").startswith("https://")):
            raise ValueError("Missing visual reference link or reason for " + name)
    return notes


def compare(run):
    meta = read(run / "capture.json")
    slug = SCHEMES[meta["scheme"]]
    app = ROOT / "apps" / slug
    refs = app / "references"
    links = catalog(refs)
    preview = bool(preview_catalog(refs)[0])
    pairs = {}
    for p in sorted((app / "docs").glob("*pairs.json")):
        more = read(p)
        if set(pairs) & set(more):
            raise ValueError("Duplicate pairing in " + p.name)
        pairs.update(more)
    examples = visual_only(app, pairs, links)
    rejected = exclusions(app, run, meta["captures"], pairs)
    screens = []
    compact = False
    for cap in meta["captures"]:
        actual = run / cap["file"]
        if sha(actual) != cap["sha256"]:
            raise ValueError("Capture changed since export")
        row = dict(cap, reference=None, score=None, source=None)
        target = pairs.get(cap["name"])
        if cap["name"] in rejected:
            row.update(rejectedReference=target, exclusionReason=rejected[cap["name"]]["reason"])
        elif cap["name"] in examples:
            example = examples[cap["name"]]
            ref = example["reference"]
            path, _ = locate(refs, ref)
            row.update(visualReference=ref, visualReason=example["reason"],
                       source=links[ref], referenceSHA256=sha(path))
        elif target:
            path, archive = locate(refs, target)
            size = compare_geometry(actual, path, target)
            if size is None:
                row.update(visualReference=target, source=links[target], referenceSHA256=sha(path),
                           visualReason="9:16 publisher example. This test used a taller display.")
            else:
                row.update(reference=target, source=links.get(target), referenceSHA256=sha(path),
                           **measure(normalize(actual, False, size), normalize(path, archive, size)))
                if size == (375, 667):
                    compact = True
        screens.append(row)
    matched = [row for row in screens if row["score"] is not None]
    flows = flows_for(refs, matched)
    groups = defaultdict(list)
    for row in matched:
        group = ("Mobbin public preview" if preview else "Mobbin") if row["reference"].isdigit() else ("First-party and public images" if "/" in row["reference"] else "Apple Photos runtime")
        groups[group].append(row["score"])
    all_archive = {k for k in links if k.isdigit()}
    seen = {item["reference"] for item in matched} & all_archive
    summary = {"captures": len(screens), "paired": len(matched), "unpaired": len(screens)-len(matched),
               "recordingFrames": sum(s.get("origin") == "recording" for s in screens),
               "mean": mean(x["score"] for x in matched), "bySource": {k: {"n": len(v), "mean": mean(v)} for k,v in groups.items()},
               "referenceSet": "public preview" if preview else ("archive" if all_archive else "other"),
               "archiveMatched": len(seen), "archiveTotal": len(all_archive),
               "flows": len(flows), "flowsWithCaptures": sum(f["matched"] > 0 for f in flows),
               "completeOrderedFlows": sum(f["inOrder"] == f["count"] for f in flows),
               "unmatchedArchive": sorted(all_archive - seen),
               "uncapturedPairs": sorted(set(pairs) - {r["name"] for r in screens})}
    method = METHOD
    if compact:
        method = method.replace("393 × 852 points", "375 × 667 points for 9:16 publisher pairs")
        method = method.replace("The archive attribution strip is excluded from measurement only. "
                                "The two top status corners are masked.",
                                "The full publisher image is used. The 20-point status bar is masked.")
    if preview:
        method = method.replace("The archive attribution strip is excluded from measurement only.",
                                "Public previews use their full image. Only complete public flows are eligible.")
    return {"run": run.name, "app": slug, "scheme": meta["scheme"], "status": meta["status"],
            "device": meta["device"], "method": method, "summary": summary,
            "recording": meta["video"], "alignment": meta.get("alignment"), "screens": screens, "flows": flows}


def write_csv(file, rows, columns):
    with file.open("w", newline="") as f:
        out = csv.DictWriter(f, fieldnames=columns, extrasaction="ignore")
        out.writeheader()
        for r in rows:
            line = {k: " ".join(map(str, v)) if isinstance(v, list) else v for k, v in r.items() if k in columns}
            out.writerow(line)


def label(value):
    return f"{value:.1f}" if value is not None else "—"


def clock(seconds):
    if seconds is None:
        return ""
    s = int(max(0, seconds))
    return f"{s//60}:{s%60:02d}"


def report(run, result, local=True):
    title = escape(f"{result['scheme']} / {run.name}")
    summary = result["summary"]
    refs = ROOT / "apps" / result["app"] / "references"
    video = '<video preload="metadata" controls playsinline src="flow.mp4"></video>' if result["recording"] else ""
    controls = " · ".join(f'{escape(src)} {m["n"]} pairs, mean {label(m["mean"])}' for src,m in summary["bySource"].items())
    head = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title}</title><style>
:root{{color-scheme:light dark;--paper:#f3f4f4;--ink:#122123;--card:white;--line:#d8dedf;--accent:#00665c}}
@media(prefers-color-scheme:dark){{:root{{--paper:#131818;--ink:#f3fcfd;--card:#202727;--line:#3a4545;--accent:#71d9bd}}}}
*{{box-sizing:border-box}}body{{font:15px/1.5 system-ui,sans-serif;margin:0;background:var(--paper);color:var(--ink)}}
main{{margin:0 auto;max-width:1320px;padding:3vw}}h1{{font-size:clamp(2em,4vw,3.75em);line-height:1.1;letter-spacing:-.04em;margin:.36em 0}}a,button{{color:var(--accent)}}
#intro{{display:grid;grid-template-columns:1fr minmax(200px,23%);gap:4vw;align-items:center}}video{{max-height:435px;border-radius:18px;width:100%;background:black}}
nav{{display:flex;gap:14px;align-items:center;flex-wrap:wrap;margin:20px 0}}input,select,button{{border:1px solid var(--line);background:var(--card);padding:.55em .7em;border-radius:8px;font:inherit}}button{{cursor:pointer}}
.grid{{display:grid;gap:1em;grid-template-columns:repeat(auto-fill,minmax(min(100%,330px),1fr))}}article{{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:14px;overflow-wrap:anywhere}}
figure{{margin:0;flex:1}}figure img{{width:100%;border-radius:9px}}figcaption,small{{font-size:12px;opacity:.8}}.pair{{display:flex;gap:8px;align-items:start}}article strong{{float:right;color:var(--accent)}}table{{width:100%;border-collapse:collapse;text-align:left;font-variant-numeric:tabular-nums}}td,th{{padding:10px;border-bottom:1px solid var(--line)}}
details{{padding:16px;background:var(--card);margin:1em 0;border-radius:12px;overflow:auto}}summary{{cursor:pointer;font-weight:600}}[hidden]{{display:none}}article:target{{outline:3px solid var(--accent)}}code{{font-size:12px}}.metric{{font-size:22px;font-weight:500;letter-spacing:-.02em}}.tag{{font-size:12px;text-transform:uppercase;letter-spacing:.1em}}
@media(max-width:680px){{#intro{{display:block}}video{{margin-top:14px}}}} </style></head><body><main>
<section id="intro"><header><div class="tag">Recorded on EC2 Mac · {escape(result["status"])}</div>
<h1>{title}</h1><p class="metric">{summary['captures']} screens · {summary['paired']} paired · {label(summary['mean'])} mean visual score</p>
<p>{controls}</p>"""
    if summary["archiveTotal"]:
        head += f"""<p>{summary['archiveMatched']} / {summary['archiveTotal']} {escape(summary.get('referenceSet', 'archive'))} screens covered.
        {summary['completeOrderedFlows']} / {summary['flows']} flows captured in full reference order in a single test.</p>"""
    calibration = result.get("alignment")
    timing = escape(calibration["method"]) if calibration else "Video links seek to an approximate time in the original test sequence."
    if calibration:
        timing += f' {len(calibration["review"])} of {calibration["stills"]} test screenshots need timing review.'
    head += f"""<p>{escape(result.get("method", METHOD))}</p><p>{timing}</p>
<a href="screens.csv">Screen data</a> · <a href="flows.csv">Flow data</a> · <a href="comparison.json">Complete JSON</a></header>{video}</section>"""
    if result.get("motion",{}).get("intervals"):
        motion = result["motion"]
        head += '<details><summary>Motion comparisons</summary><p>' + escape(motion["method"]) + '</p>'
        head += '<a href="motion.csv">Motion data</a><table><thead><tr><th>Reference</th><th>Start</th><th>Frames</th><th>Frame mean</th><th>Change score</th><th>Seconds in recording</th><th>Reference seconds</th></tr></thead><tbody>'
        for interval in sorted(motion["intervals"],key=lambda x:-(x["frameMean"] or 0)):
            head += f"""<tr><td><a href="{escape(interval['source'])}">{interval['reference']}</a></td><td><a href="#{escape(interval['name'])}">{clock(interval['start'])}</a></td>
            <td>{interval['samples']}</td><td>{label(interval['frameMean'])}</td><td>{label(interval['changeScore'])}</td><td>{label(interval.get('recordedSeconds'))}</td><td>{label(interval['referenceSeconds'])}</td></tr>"""
        head += "</tbody></table></details>"
    if result["flows"]:
        head += '<details><summary>Ranked flows</summary><table><thead><tr><th>Reference</th><th>Paired</th><th>Mean</th><th>In order</th><th>Ordered score</th><th>Matched checkpoints</th></tr></thead><tbody>'
        for row in sorted(result["flows"], key=lambda f: (f["orderedScore"] is None, -(f["orderedScore"] or 0))):
            jumps = " ".join(f'<a href="#{a["capture"]}">{a["screen"]}</a>' for a in row["alignment"])
            head += f"""<tr><td><a href="{escape(row['url'])}">{escape(row["name"])}</a></td><td>{row['matched']}/{row['count']}</td><td>{label(row['pairedMean'])}</td><td>{row['inOrder']}/{row['count']}</td><td>{label(row['orderedScore'])}</td><td>{jumps}</td></tr>"""
        head += "</tbody></table></details>"
    head += """<nav><input aria-label="Filter by name or screen number" type="search" id="filter" placeholder="Name or screen number">
<select id="order" aria-label="Sort"><option value="index">Recorded order</option><option value="asc">Lowest first</option><option value="desc">Highest first</option><option value="missing">Unpaired</option></select>
<span id="count"></span></nav><section class="grid">"""
    parts = [head]
    for index, row in enumerate(result["screens"]):
        target = row["reference"]
        name = escape(row["name"])
        score = row["score"]
        ref = ""
        info = "No directly comparable reference"
        if row.get("exclusionReason"):
            reason = escape(row["exclusionReason"])
            rejected = row["rejectedReference"]
            info = (f"Excluded reference {escape(rejected)} · {reason}" if rejected else
                    f"Excluded from issue evidence · {reason}")
        if row.get("visualReference"):
            target = row["visualReference"]
        if target:
            if local:
                file, archive = locate(refs, target)
                path = escape(os.path.relpath(file, run))
                ref = f'<figure><figcaption>Reference</figcaption><a href="{path}"><img loading="lazy" alt="{escape(target)}" src="{path}"></a></figure>'
            anchor = f'<a href="{escape(row["source"])}">Source {escape(target)}</a>' if row["source"] else f"Reference {escape(target)}"
            if row.get("visualReference"):
                info = f"{anchor} · Unscored<br>{escape(row['visualReason'])}"
            else:
                info = f"{anchor} · SSIM {row['ssim']:.3f} · MAE {row['mae']:.1f}<br>Largest color gap in the {row['biggestColorGap']}"
        seek = f'<button data-seek="{row["elapsed"]}">▶ {clock(row["elapsed"])}</button>' if video and row["elapsed"] is not None else ""
        if row.get("timingReview"):
            seek = "Timing uncertain · still only"
        img = escape(row["file"])
        caption = "Remote build"
        if row.get("videoError") is not None:
            caption = f"Remote build · Frame {row['videoFrame']} · Timeline MAE {row['videoError']:.1f}"
            if row["videoError"] > 10:
                info += "<br>Check video alignment for this transition."
        if row.get("origin") == "recording":
            caption = f"Recording frame {row['frameIndex']} · {row['frameRate']:g} fps"
            info += f"<br>Fixed sample at {row['fraction'] * 100:g}% of the gesture interval"
        parts.append(f"""<article id="{name}" data-index="{index}" data-score="{score if score is not None else -1}">
        <strong>{label(score)}</strong><b>{name}</b><p>{info}</p>
        <div class="pair">{ref}<figure><figcaption>{caption}</figcaption><a href="{img}"><img loading="lazy" alt="{name}" src="{img}"></a></figure></div>
        <p>{seek} <small>{escape(row['test'].split('/')[-1])}</small></p></article>""")
    parts.append("""</section></main><script>
const $=s=>document.querySelector(s),grid=$('.grid'),entries=[...document.querySelectorAll('article')];
function update(){
const order=$('#order').value,search=$('#filter').value.toLowerCase();
const score=a=>Number(a.dataset.score),index=a=>Number(a.dataset.index);
entries.sort((a,b)=>{if(order==='index'||order==='missing')return index(a)-index(b);
if(score(a)<0||score(b)<0)return (score(a)<0)-(score(b)<0);
return (score(a)-score(b))*(order==='asc'?1:-1)});
let count=0;
for(let a of entries){a.hidden=(order==='missing'&&score(a)>=0)||!a.textContent.toLowerCase().includes(search);
if(!a.hidden) count++; grid.appendChild(a)} $('#count').textContent=count+' visible'}
$('#order').onchange=update;$('#filter').oninput=update;update();
for(let b of document.querySelectorAll('button[data-seek]'))b.onclick=()=>{let v=$('video');v.currentTime=Math.max(0,Number(b.dataset.seek)-.6);v.scrollIntoView({block:'center'});v.play()};
for(let link of document.querySelectorAll('a[href^="#"]'))link.onclick=()=>{$('#filter').value='';$('#order').value='index';update()};
</script></body></html>""")
    return "\n".join(parts)


def write(run, result, bundle=False):
    (run / "comparison.json").write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n")
    ranked = sorted(result["screens"], key=lambda a: (a["score"] is None, -(a["score"] or 0)))
    write_csv(run / "screens.csv", ranked, ["name", "reference", "score", "ssim", "mae", "biggestColorGap", "elapsed", "test", "source", "sha256",
                                             "origin", "frameIndex", "frameRate", "fromCapture", "toCapture", "fraction", "recordingSHA256",
                                             "testElapsed", "videoFrame", "initialVideoError", "videoError", "timingReview", "clockJump",
                                             "rejectedReference", "exclusionReason", "visualReference", "visualReason"])
    write_csv(run / "flows.csv", sorted(result["flows"], key=lambda a: -(a["orderedScore"] or 0)), [
        "number", "name", "count", "matched", "coverage", "pairedMean", "inOrder", "orderedScore", "sequence", "missing", "test", "url"])
    extra = []
    if result.get("motion",{}).get("intervals"):
        write_csv(run / "motion.csv", sorted(result["motion"]["intervals"], key=lambda a: -(a["frameMean"] or 0)), [
            "reference","name","next","frameMean","changeScore","samples","start","end","recordedSeconds",
            "referenceSeconds","durationRatio","test","source","reason"])
        extra.append("motion.csv")
    (run / "index.html").write_text(report(run, result))
    if bundle:
        with zipfile.ZipFile(run / (run.name + "-review.zip"), "w") as z:
            z.writestr("index.html", report(run, result, local=False), compress_type=zipfile.ZIP_DEFLATED)
            if result.get("alignment"):
                original = run / "capture-original.json"
                if sha(original) != result["alignment"]["rawManifestSHA256"]:
                    raise ValueError("Raw manifest changed")
                extra.append(original.name)
            for key in ["comparison.json", "screens.csv", "flows.csv", "capture.json", "flow.mp4", *extra]:
                if (run / key).is_file():
                    z.write(run / key, key)
            for shot in result["screens"]:
                z.write(run / shot["file"], shot["file"])
    print(run.name, {k: v for k, v in result["summary"].items() if not isinstance(v, list)})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    parser.add_argument("--bundle", action="store_true", help="Create a portable review ZIP without reference images")
    parser.add_argument("--motion", action="store_true", help="Compare declared motion intervals with FFmpeg")
    args = parser.parse_args()
    result = compare(args.run)
    refs = ROOT / "apps" / result["app"] / "references"
    if args.motion and result["recording"] and (refs / "motion.json").is_file():
        from motion import evaluate
        result["motion"] = evaluate(args.run, refs, result, measure, sha)
    write(args.run, result, args.bundle)
