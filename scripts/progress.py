"""Build a reviewed run history from private result bundles and update project journals.

The public input only contains project notes. Live links are checked against the
Hug ledger, and the issue and project must both still be in the expected team.
"""
from __future__ import annotations

import json
from pathlib import Path
import re

from linear_sync import ROOT, PROJECTS, call, collect, hashed, uid
from linear_atlas import REPOSITORY

def data(p):
    return Path(p).read_text(encoding="utf8")


def recording_verified(folder: Path, details: dict, meta: dict, attachment: dict | None) -> bool:
    """Match a Linear video to the original capture or its verified tablet export."""
    if not attachment or not attachment.get("id"):
        return False
    expected = meta["video"]["sha256"]
    actual = attachment.get("sha256")
    if not (isinstance(expected, str) and re.fullmatch(r"[a-f0-9]{64}", expected)):
        return False
    if actual == expected:
        return True
    if expected != details.get("recording", {}).get("sha256"):
        return False
    # The upright film and every still must trace back to the scored sources.
    # Import only for a rotated review. Plain journals need no media helpers.
    from portfolio import sha, upright
    presentations = upright(folder, details)
    if not presentations:
        return False
    _, film = next(iter(presentations.values()))
    return sha(film) == actual


def report(slug: str, plan: dict, ledger: dict | None = None):
    title = PROJECTS[slug]["name"] + " · Builds and verification"
    ticket = plan["issue"]
    if not re.fullmatch(r"HUG-\d+", ticket):
        raise ValueError(ticket)
    check_url = "https://linear.app/taicu/issue/" + ticket
    if ledger is not None:
        matches = [row for row in ledger["issues"].values() if row["id"] == ticket]
        if len(matches) != 1 or not matches[0]["url"].startswith(check_url + "/"):
            raise ValueError("Review issue changed")
        check_url = matches[0]["url"]
    lines = [
        plan["status"], "",
        f"[Watch the recordings and download rankings on {ticket}]({check_url}) · "
        f"[Browse the source]({REPOSITORY}/tree/main/apps/{slug})",
        "", "## Build history", "",
        "| AWS run | Tests passed | Scored / captured | Mean score | Reference screens | Ordered flows |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    findings = []
    for run, note in plan["runs"].items():
        if not re.fullmatch(r"[a-z]+-\d{2,3}", run):
            raise ValueError(run)
        folder = ROOT / "checkpoints" / run
        details, checks, meta = (json.loads(data(folder / f"{key}.json"))
                                 for key in ("comparison", "summary", "capture"))
        if details["run"] != run or details["app"] != slug or meta["name"] != run:
            raise ValueError("Unexpected run identity")
        if ledger is not None:
            attachment = ledger["attachments"].get(f"{ticket}/{details['scheme']} · {run} · Walkthrough")
            if not recording_verified(folder, details, meta, attachment):
                raise ValueError(f"Recording not verified in Linear for {run}")
        s = details["summary"]
        total = checks["passedTests"] + checks["failedTests"] + checks.get("skippedTests", 0)
        refs = f"{s['archiveMatched']}/{s['archiveTotal']}" if s["archiveTotal"] else ("Public images" if s["paired"] else "Unpaired")
        flows = f"{s['completeOrderedFlows']}/{s['flows']}" if s["flows"] else "Unmeasured"
        label = " · retest" if meta.get("selected") else ""
        if meta.get("selected") and s["paired"] == 0:
            # A diagnostic can exercise behavior without a corresponding
            # archive frame. This says nothing about full-suite coverage.
            refs = flows = "—"
        mean = f"{s['mean']:.2f}" if s["mean"] is not None else "—"
        lines.append(f"| {run}{label} | {checks['passedTests']}/{total} | {s['paired']}/{s['captures']} | {mean} | {refs} | {flows} |")
        if len(s["bySource"]) > 1:
            split = " · ".join(f"{source} {values['mean']:.2f} over {values['n']}" for source, values in s["bySource"].items())
            note = note.rstrip() + " " + split + "."
        findings.append(f"- **{run}** {note}")
    lines.extend(["", "## What changed", "", *reversed(findings), "", "## Source milestones", ""])
    for key, note in reversed(list(plan["commits"].items())):
        if not re.fullmatch(r"[0-9a-f]{7,40}", key):
            raise ValueError("Invalid commit hash")
        lines.append(f"- [{key}]({REPOSITORY}/commit/{key}) {note}")
    lines.extend(["", "## How to read these results", "",
        "Each row describes one recording. A retest covers only the listed branch. A dash means there were no comparable reference states in that retest. An ordered flow requires every expected state in sequence during the same test. The visual score combines luminance structure and RGB agreement on explicitly paired states. Screens with no reference have no score. Different runs may cover different scenes.",
        "", "Each source link opens a GitHub commit. A run may predate that change. Each recording has its own score."])
    return title, "\n".join(lines)


def snapshot(root=ROOT):
    notes = json.loads(data(root / "docs/checkpoints.json"))
    body = ["# Verification history", "", "These journals follow the iOS test runs on the AWS Mac. Each recording uses an isolated example profile. The table for each app links to its source and the review ticket in Hug.", ""]
    for key, plan in notes.items():
        title, content = report(key, plan)
        body.append("## " + title + "\n\n" + content.replace("\n## ", "\n### ") + "\n")
    return "\n".join(body).rstrip() + "\n"


async def publish(sync, slug):
    import linear_media
    plan = json.loads(data(ROOT / "docs/checkpoints.json"))[slug]
    project = sync.ledger[slug]
    pid = project["uuid"]
    title, body = report(slug, plan, project)
    sync.verify(await call(sync.session, "get_project", query=pid), project["name"])
    issue = await linear_media.check_issue(sync, slug, plan["issue"])
    for run in plan["runs"]:
        label = f"{project['name']} · {run} · Walkthrough"
        headline = f"{plan['issue']}/{label}"
        matches = await linear_media.attachment_matches(sync, slug, issue, label)
        if len(matches) != 1 or project["attachments"][headline]["id"] != matches[0]["id"]:
            raise ValueError("Recording missing from review issue")
    docs = await collect(sync.session, "list_documents", projectId=pid, limit=50, fields=["id", "title", "url"])
    matched = [row for row in docs if row["title"] == title]
    link = project.get("journal")
    if len(matched) > 1 or (link and (not matched or uid(matched[0]) != link["id"])):
        raise ValueError("Journal ownership or title changed")
    if matched:
        current = await call(sync.session, "get_document", id=uid(matched[0]))
        if not link:
            if not all(run in current["content"] for run in plan["runs"]) or plan["status"] not in current["content"]:
                raise ValueError("Existing journal has unrecognized content")
        elif hashed(current["content"]) != link["verifiedHash"]:
            raise ValueError("Preserving a journal changed by a collaborator")
        if link and link["sourceHash"] != hashed(body):
            await call(sync.session, "save_document", id=uid(matched[0]), content=body)
        identifier = uid(matched[0])
    else:
        created = await call(sync.session, "save_document", project=pid, title=title, content=body)
        identifier = uid(created)
    verified = await call(sync.session, "get_document", id=identifier)
    actual = verified["content"]
    if (verified["title"] != title or not verified["url"].startswith(sync.prefix) or
            not all(token in actual for token in [*plan["runs"], *plan["commits"], plan["issue"]])):
        raise ValueError("Verification failed for build journal")
    project["journal"] = dict(id=identifier, url=verified["url"], sourceHash=hashed(body), verifiedHash=hashed(actual))
    sync.save()
    print("Verified", title, verified["url"], flush=True)


if __name__ == "__main__":
    (ROOT / "docs/verification.md").write_text(snapshot(), encoding="utf8")
