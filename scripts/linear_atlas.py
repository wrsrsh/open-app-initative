"""Publish narrated Markdown chapters with public source links, without private media."""
import re
import json
from linear_sync import ROOT, PROJECTS, collect, call, uid, hashed, atomic_json

REPOSITORY = "https://github.com/wrsrsh/open-app-initative"


def source_url(refdir, href):
    """Allow only public source files and curated manifests. Never link private capture trees."""
    if not re.fullmatch(r"[a-zA-Z0-9_./-]+", href):
        return None
    root = refdir.parent.resolve()
    if root.parent != (ROOT / "apps").resolve() or root.name not in PROJECTS:
        return None
    path = (root / "docs" / href).resolve()
    if not path.is_relative_to(root) or not path.is_file():
        return None
    relative = path.relative_to(root).as_posix()
    patterns = (
        r"(?:Sources|Widgets|UITests|Tests)/[\w-]+\.swift",
        r"(?:tools/|media/)?[\w-]+\.(?:py|swift|txt)",
        r"(?:docs/)?[\w-]+\.(?:md|json|sha256)",
        r"references/(?:flows|screens|flow-frames|listing|motion|rea|binary|manifest|checkpoints|fixture|public)\.json",
        r"Sources/Resources/(?:EveningIntro\.mp4|EveningPoster\.jpg|narration\.json|alternate\.json|"
        r"(?:voice|alternate)_[a-zA-Z_0-9-]+\.m4a)",
    )
    if not any(re.fullmatch(pattern, relative) for pattern in patterns):
        return None
    return f"{REPOSITORY}/blob/main/apps/{root.name}/{relative}"


def public_markdown(text,refdir):
    def urls(kind):
        file=refdir/(kind+".json")
        return {item["number"]:item["url"] for item in json.loads(file.read_text())[kind]} if file.exists() else {}
    screens=urls("screens")
    flows=urls("flows")
    def rewrite(match):
        title,href=match.groups()
        if href.startswith("https://"):return match[0]
        if href in ("#capture-index", "#flow-index"):
            guide = source_url(refdir, "atlas.md")
            return f"[{title}]({guide}{href})" if guide else title
        if href.startswith("#"):
            m=re.fullmatch(r'#(?:s|screen-)(\d+)',href)
            if m and int(m[1]) in screens:
                return f"[{title}]({screens[int(m[1])]})"
            m=re.fullmatch(r'#(?:f|flow-)(\d+)',href)
            if m and int(m[1]) in flows:
                return f"[{title}]({flows[int(m[1])]})"
            return title
        if title in ("Local PNG","PNG"): return ""
        source=source_url(refdir,href)
        if source:
            return f"[{title}]({source})"
        if href.endswith(".swift"):return f"{title} (\x60{href.removeprefix('../')}\x60)"
        return title
    text=re.sub('<a id="[^"]+"></a>','',text)
    text=re.sub(r"\[([^\]\n]+)\]\(([^)\n]+)\)",rewrite,text)
    text=text.replace(' ·  · ',' · ').replace(' ·  · ',' · ')
    text=re.sub(r'(\n\s*){3,}',"\n\n",text)
    if re.search(r'/Users/[^ ]+|file://|localhost:\d+|X-Amz-Signature=|127\.0\.0\.1:',text):
        raise ValueError("Local or authenticated link in document")
    return text.strip()

def chapters(slug):
    directory=ROOT/'apps'/slug
    text=(directory/'docs/atlas.md').read_text()
    title=PROJECTS[slug]['name']
    header,sep,body=text.partition('\n## Screen')
    if not sep:
        return [(title+" · Research and interaction guide",public_markdown(text,directory/'references'))]
    # The Books capture table grows with each UI test. Keep the research
    # chapter and the full numbered flow list at their existing document URL.
    before, capture, remaining = header.partition('\n## Capture index')
    table, flows, after = remaining.partition('\n## Flow index')
    if capture and flows:
        header = before + flows + after
    out=[(title+' · Research and flow index',public_markdown(header,directory/'references'))]
    if capture and flows:
        out.append((title+' · Capture index',public_markdown(capture+table,directory/'references')))
    # Preserve the screen IDs and section titles in their original order.
    pattern=r'(?m)^(?:(?:<a id="s(\d{3})"></a>)|(?:<a id="screen-(\d{3})"></a>)|(?:\*\*\[(\d{3}) · ))'
    positions=[(int(next(v for v in m.groups() if v)),m.start()) for m in re.finditer(pattern,body)]
    assert positions and [p[0] for p in positions]==list(range(1,1+len(positions))), slug
    n=len(positions)
    size=72
    if n <= 150: size=80
    for i in range(0,n,size):
        group=positions[i:i+size]
        start=group[0][1] if i else 0
        end=positions[i+size][1] if i+size<n else len(body)
        # Move the preceding subsection heading into the following chapter.
        def adjust(index):
            match=re.search(r"(?m)\n### [^\n]+\s*\Z",body[:index])
            return match.start() if match else index
        part=body[adjust(start):adjust(end)]
        if not i:part="## Screen"+part
        out.append((f"{title} · Screens {group[0][0]:03d}–{group[-1][0]:03d}",public_markdown(part,directory/'references')))
    return out

async def upload_chapters(sync,slug):
    project=sync.ledger[slug]
    pid=project['uuid']
    session=sync.session
    full=await call(session,'get_project',query=pid)
    sync.verify(full,project["name"])
    existing={doc["title"]:doc for doc in await collect(session,"list_documents",projectId=pid,limit=50,fields=['id','title','url','project'])}
    docs=project.setdefault("documents",{})
    for title,body in chapters(slug):
        fp=hashed(body)
        if title in existing:
            row=existing[title]
            if title in docs and docs[title]['contentHash']!=fp:
                if uid(row)!=docs[title]['id']:raise ValueError("Document ID changed")
                row=await call(session,'save_document',id=uid(row),content=body)
        else:
            if title in docs:raise ValueError('Existing guide moved')
            row=await call(session,'save_document',project=pid,title=title,content=body)
        if not row.get('url',"").startswith(sync.prefix) or title!=row["title"]:
            print('Document fields',list(row.keys()),flush=True)
            raise ValueError("No verifiable document link")
        docs[title]={"id":uid(row),"url":row["url"],"contentHash":fp}
        sync.save()
        print(title,len(body),row['url'],flush=True)
    verified=await collect(session,"list_documents",projectId=pid,limit=50,fields=['id','title','url'])
    if not set(d['id'] for d in docs.values()).issubset({uid(x) for x in verified}): raise ValueError("Documents absent from project")
    print("Verified project documents",slug,len(docs),flush=True)

if __name__=='__main__':
    for slug in PROJECTS:
        if not (ROOT/"apps"/slug/"docs/atlas.md").exists(): continue
        for title,body in chapters(slug):
            print(title,len(body),body.count("mobbin.com/screens/"))
