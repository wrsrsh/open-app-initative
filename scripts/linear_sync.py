"""Publish the Open Apps research plan through an already authorized Linear MCP session.

No persisted OAuth tokens. A project is reused only when it belongs to exactly
the chosen team and carries the initiative marker. A read precedes every batch
so retrying after a lost acknowledgement never depends on the local ledger.
"""
import argparse
import asyncio
import csv
import hashlib
import json
import os
from pathlib import Path
import re
from urllib.parse import urlparse

ROOT=Path(__file__).resolve().parents[1]
PROJECTS=json.loads((ROOT/"docs/projects.json").read_text())
MARKER="Open Apps Initiative · "
BASELINE="Run on the AWS Mac with controlled data. Keep named screenshots, the recording, device and build metadata, and screen-level results. Report unpaired states separately and retain the step order when assessing a flow."

def plan(slug):
    data=PROJECTS[slug]
    app=ROOT/"apps"/slug
    refs=app/"references"
    original=data.get("original",False)
    links=[]
    if original:
        credit=data["creator"]+" · Original Rust game"
        evidence="Run the playable build on obl with a known seed or saved course. Keep the build revision, viewport, actions, recording and actual results. Record behavior checks separately from visual changes."
    else:
        store=json.loads((refs/"listing.json").read_text())
        links.append({"title":"App Store","url":store["trackViewUrl"].split("?")[0]})
        credit=f"{data['creator']} · US App Store release {store['version']}"
        evidence=BASELINE
    if (refs/"screens.json").is_file():
        screens=json.loads((refs/"screens.json").read_text())
        flows=json.loads((refs/"flows.json").read_text())
        links+=[{"title":"Mobbin screens","url":screens['url']},{"title":"Mobbin flows","url":flows['url']}]
        baseline=f"Index all {screens['count']} screens and {flows['count']} flows from the selected iOS release. Keep direct links to both the screen and its place in each flow. Distinguish changes of content, navigation, permission state and motion."
    else:
        if data.get("mobbin"):
            links.append({"title":"Mobbin gallery","url":data["mobbin"]})
        baseline=data['baseline']
    links.extend(dict(title=name,url=url) for name,url in data["sources"])
    research=" · ".join(f"[{x['title']}]({x['url']})" for x in links)
    description=f"""## {data['reference']}

{credit}

{research}

## Product philosophy

{data['purpose']}

## Visual and interaction design

{data['experience']}

## Method

{data['method']}

{baseline}

## Evidence

{evidence}"""
    path=app/"docs/issues.json"
    issues=json.loads(path.read_text()) if path.is_file() else []
    assert len({i["title"] for i in issues})==len(issues)
    for issue in issues:
        assert issue["milestone"] and issue["title"] and issue["description"]
        assert urlparse(issue["reference"]).scheme=="https"
    return dict(name=data["name"],summary=MARKER+data["summary"],description=description,
                color=data["color"],links=links,issues=issues,evidence=evidence)

def atomic_json(path,data):
    path.parent.mkdir(exist_ok=True,parents=True)
    tmp=path.with_suffix('.tmp')
    tmp.write_text(json.dumps(data,indent=2,ensure_ascii=False)+"\n")
    tmp.replace(path)

def offline(out):
    out.mkdir(exist_ok=True,parents=True)
    plans={slug:plan(slug) for slug in PROJECTS}
    atomic_json(out/"plan.json",plans)
    with (out/"issues.csv").open("w",newline="",encoding="utf-8") as f:
        writer=csv.writer(f)
        writer.writerow(["Project","Milestone","Title","Description","Reference"])
        for p in plans.values():
            for i in p["issues"]:
                writer.writerow([p["name"],i["milestone"],i["title"],i["description"],i["reference"]])
    print(len(plans),"projects",sum(len(p["issues"]) for p in plans.values()),"issues")

async def call(session,tool,**params):
    name=tool
    result=await session.call_tool(tool,params)
    value=result.structuredContent or (result.content[0].text if result.content else None)
    if result.isError:
        # Never include signed upload URLs in diagnostics.
        print("Linear error",name,re.sub(r'https?://\S+',"[URL]",str(value)[:240]),flush=True)
        raise ValueError(name)
    if isinstance(value,str):
        try:value=json.loads(value)
        except ValueError:
            print("Unexpected response",name,re.sub(r'https?://\S+',"[URL]",value[:120]),flush=True)
            raise
    if not isinstance(value,dict): raise ValueError(name)
    return value

async def collect(session,resource,**params):
    out=[]
    key=resource.replace('list_','')
    while True:
        data=await call(session,resource,**params)
        out+=data[key]
        if not data.get("hasNextPage"): return out
        if not data.get("cursor") or params.get("cursor")==data["cursor"]:
            raise ValueError("Linear pagination incomplete")
        params['cursor']=data["cursor"]

def uid(item):return item.get("uuid") or item["id"]

def unique(items,key):
    mapped={item[key]:item for item in items}
    if len(mapped)!=len(items):raise ValueError(f"Ambiguous match for {key}")
    return mapped

def hashed(obj):
    return hashlib.sha256(json.dumps(obj,sort_keys=True,ensure_ascii=False).encode()).hexdigest()

class Sync:
    def __init__(self,session,team_id,team_key,workspace,ledger_path):
        self.session=session
        self.team_id=team_id
        self.team_key=team_key
        self.prefix=f"https://linear.app/{workspace}/"
        self.ledger_path=Path(ledger_path)
        self.ledger=json.loads(self.ledger_path.read_text()) if self.ledger_path.exists() else {}
    def save(self):
        atomic_json(self.ledger_path,self.ledger)
    async def confirm_team(self):
        team=await call(self.session,"get_team",query=self.team_id)
        if team["id"]!=self.team_id or team['key']!=self.team_key:raise ValueError("Team mismatch")
    def verify(self,p,name):
        if (p.get('name')!=name or not p.get('url','').startswith(self.prefix+'project/') or
            {v['id'] for v in p.get('teams',[])}!={self.team_id} or
            not (p.get("summary") or "").startswith(MARKER)):
            raise ValueError(f"Project ownership or scope mismatch for {name}")
    async def projects(self,slugs):
        await self.confirm_team()
        rows=await collect(self.session,'list_projects',team=self.team_id,query='Open',limit=50,
                           includeArchived=True,fields=['id','uuid','name','summary','url','teams','trashed'])
        existing=unique([x for x in rows if x["name"] in {PROJECTS[k]["name"] for k in slugs}],"name")
        for slug in slugs:
            p=plan(slug)
            name=p['name']
            entry=self.ledger.setdefault(slug,{})
            payload={k:p[k] for k in ('name','summary','description','color')}
            fingerprint=hashed(payload)
            if name in existing:
                current=existing[name]
                self.verify(current,name)
                if current.get("trashed") or (entry.get("uuid") and entry["uuid"]!=uid(current)):
                    raise ValueError("Existing project has changed")
                if entry.get('projectHash')!=fingerprint:
                    full=await call(self.session,"get_project",query=uid(current),includeResources=True)
                    known={x.get('url') for x in full.get("resources",[]) if isinstance(x,dict)}
                    if not full.get('resourceCount'):
                        payload['links']=[x for x in p['links'] if x['url'] not in known]
                    await call(self.session,"save_project",id=uid(current),**payload)
            else:
                if entry.get("uuid"):raise ValueError("Previously linked project absent")
                current=await call(self.session,"save_project",addTeams=[self.team_id],links=p["links"],**payload)
            full=await call(self.session,"get_project",query=uid(current))
            self.verify(full,name)
            if '##' not in full.get("description","") and 'Product philosophy' not in full.get('description',''):
                raise ValueError("Project description not verified")
            entry.update({k:full[k] for k in ['name','uuid','id','url']})
            entry['projectHash']=fingerprint
            self.save()
            print('Verified',full["id"],full["name"],full["url"],flush=True)

    async def issues(self,slug,limit=None):
        p=plan(slug)
        entry=self.ledger[slug]
        pid=entry['uuid']
        full=await call(self.session,"get_project",query=pid)
        self.verify(full,p['name'])
        milestones=entry.setdefault("milestones",{})
        mrows=await collect(self.session,"list_milestones",project=pid)
        existing=unique(mrows,"name")
        for m in dict.fromkeys(i['milestone'] for i in p['issues']):
            if m not in existing:
                if m in milestones:raise ValueError("Previously linked milestone absent")
                scope='\n'.join("- "+i["title"] for i in p["issues"] if i["milestone"]==m)
                existing[m]=await call(self.session,"save_milestone",project=pid,name=m,description=f"{scope}\n\n{p['evidence']}")
            if not existing[m].get("id"): raise ValueError('Milestone did not save')
            milestones[m]=uid(existing[m])
            self.save()
        print('Milestones',p['name'],len(milestones),flush=True)
        fields=['id','uuid','title','url','projectMilestone','teamId','projectId']
        rows=await collect(self.session,"list_issues",project=pid,team=self.team_id,limit=50,includeArchived=True,fields=fields)
        existing=unique(rows,'title')
        issues=entry.setdefault('issues',{})
        for i in p['issues'][:limit]:
            title=i['title']
            content=i['description'].strip()
            if i['reference'] not in content:content+='\n\n[Primary reference]('+i['reference']+')'
            if title not in existing:
                if title in issues:raise ValueError("Previously linked issue absent or renamed")
                row=await call(self.session,"save_issue",team=self.team_id,project=pid,milestone=milestones[i["milestone"]],title=title,description=content)
            else:row=existing[title]
            if not row.get("url","").startswith(self.prefix+'issue/'+self.team_key+'-'):
                raise ValueError("Unexpected issue destination")
            issues[title]={k:row.get(k) for k in ['id','uuid','url']}
            issues[title]["milestone"]=i["milestone"]
            self.save()
            print(p['name'],row['id'],title,flush=True)
        check=await collect(self.session,"list_issues",project=pid,team=self.team_id,limit=50,fields=fields)
        confirmed={row["title"]:row for row in check}
        for i in p["issues"][:limit]:
            row=confirmed[i['title']]
            m=row.get('projectMilestone')
            if not isinstance(m,dict) or m.get('name')!=i['milestone']:
                print('Milestone schema',str(m)[:110],flush=True)
                raise ValueError("Issue milestone association not verified")
        print('Verified issue links',slug,len(confirmed),flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description="Export the local plan. This command does not write to Linear.")
    parser.add_argument("--out",type=Path,default=ROOT/"checkpoints/linear")
    offline(parser.parse_args().out)
