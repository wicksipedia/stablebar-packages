#!/usr/bin/env python3
"""The StableBar widget for your open GitHub pull requests.

github.py reads them from GitHub. This file sorts them into stages, as
PRReport.swift in omacchiato does: a PR in a stack waits on the worst stage
of the PR below it.

`prs.py --mark-read <owner/repo#number> <updatedAt> [<thread id>]` hides a PR
until it changes again. `prs.py --refresh` reads past the cache.
"""

import json
import os
import shlex
import contextlib
import io
import shutil
import sys
from datetime import datetime, timezone

STAGES = [  # order, from the most urgent
    ("needs", "Needs You"),
    ("running", "Checks Running"),
    ("review", "In Review"),
    ("ready", "Ready to Merge"),
    ("draft", "Drafts"),
    ("done", "Done"),
]
RANK = {key: i for i, (key, _) in enumerate(STAGES)}
TITLES = dict(STAGES)


def own_stage(pr):
    if pr.get("state", "open") != "open":
        return "done"
    if pr.get("draft"):
        return "draft"
    if pr.get("checks") == "failed" or pr.get("conflicts") or pr.get("review") == "changes" or pr.get("threads", 0) > 0:
        return "needs"
    if pr.get("checks") == "running":
        return "running"
    return "ready" if pr.get("review") == "approved" else "review"


def roll_up(prs):
    """Sets stage and blocked_by on each PR. The PRs come by repository, each stack base first."""
    chains = {}
    for pr in prs:
        pr["own"] = own_stage(pr)
        pr["stage"] = pr["own"]
        depth = pr.get("depth", 0)
        chain = {d: p for d, p in chains.get(pr["repo"], {}).items() if d < depth}
        parent = chain.get(depth - 1) if depth > 0 else None
        chain[depth] = pr
        chains[pr["repo"]] = chain
        if (parent and RANK[parent["own"]] < RANK["draft"] and RANK[pr["own"]] < RANK["draft"]
                and RANK[parent["stage"]] < RANK[pr["own"]]):
            pr["stage"] = parent["stage"]
            pr["blocked_by"] = parent.get("blocked_by") or parent["number"]


def note(pr):
    """Only what the stage does not already say."""
    if pr.get("state") == "merged":
        return "Merged"
    if pr.get("state") == "closed":
        return "Closed without merging"
    parts = []
    if pr.get("conflicts"):
        parts.append("Merge conflicts")
    if pr.get("checks") == "failed":
        n = (pr.get("check_counts") or {}).get("failed", 0)
        parts.append("%d check%s failed" % (n, "" if n == 1 else "s") if n else "Checks failed")
    if pr.get("review") == "changes":
        parts.append("Changes requested")
    if pr.get("threads", 0):
        n = pr["threads"]
        parts.append("%d thread%s to resolve" % (n, "" if n == 1 else "s"))
    if pr.get("blocked_by"):
        parts.append("Waits on #%d" % pr["blocked_by"])
    return " · ".join(parts) or TITLES[pr["stage"]]


def mark(pr):
    """Names the symbol the row shows. Keep in step with icon() in omacchiato-github-prs."""
    if pr.get("state") == "merged":
        return "merged"
    if pr.get("state") == "closed":
        return "closed"
    if pr.get("draft"):
        return "draft"
    if pr.get("checks") == "failed" or pr.get("conflicts"):
        return "problem"
    if pr.get("checks") == "running":
        return "running"
    if pr.get("review") == "changes" or pr.get("threads", 0):
        return "talk"
    return "approved" if pr.get("review") == "approved" else "waiting"


def parse_time(text):
    try:
        return datetime.strptime(text, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
    except (TypeError, ValueError):
        return None


def age(when, now):
    if not when:
        return ""
    s = max(0, (now - when).total_seconds())
    if s < 60:
        return "now"
    if s < 3600:
        return "%dm" % (s // 60)
    if s < 86400:
        return "%dh" % (s // 3600)
    if s < 86400 * 30:
        return "%dd" % (s // 86400)
    return "%dmo" % (s // (86400 * 30))


def row(pr, now):
    return {
        "repo": pr["repo"],
        "title": "#%d %s" % (pr["number"], pr["title"]),
        "note": note(pr),
        "stage": pr["stage"],
        "mark": mark(pr),
        "stacked": "true" if pr.get("depth", 0) > 0 else "false",
        "unread": "true" if pr.get("unread") else "false",
        "age": age(parse_time(pr.get("updated")), now),
        "url": pr.get("url") or "",
        "markRead": pr.get("mark_read") or "",
        "subtitle": " · ".join(x for x in (pr["repo"].split("/")[-1], note(pr)) if x),
    }


def widget(report, now):
    panel = report.get("panel") or {}
    prs = panel.get("prs") or []
    roll_up(prs)
    rows = [row(pr, now) for pr in prs]
    lists = {"all": []}
    last_repo = None
    for r in rows:
        if r["repo"] != last_repo:
            lists["all"].append({"kind": "repo", "repo": r["repo"]})
            last_repo = r["repo"]
        lists["all"].append(dict(r, kind="pr"))
    counts = {key: 0 for key, _ in STAGES}
    for r in rows:
        counts[r["stage"]] += 1
        lists.setdefault(r["stage"], []).append(dict(r, kind="pr"))
    open_count = sum(n for key, n in counts.items() if key != "done")
    updated = panel.get("updated")
    updated = datetime.fromtimestamp(updated, timezone.utc) if isinstance(updated, (int, float)) else None
    fields = {"count": str(open_count) if open_count else "", "problem": panel.get("problem") or "",
              "updated": ("Updated just now" if age(updated, now) == "now" else "Updated %s ago" % age(updated, now)) if updated else "",
              "alert": "true" if counts["needs"] else "false",
              "empty": "" if rows else "No open pull requests"}
    fields.update({"n_" + key: str(n) for key, n in counts.items()})
    return {"text": fields["count"], "fields": fields, "lists": lists}


STATE = os.path.expanduser("~/.local/state/stablebar-github-prs")
OMACCHIATO_READ = os.path.expanduser("~/.config/omacchiato/github-prs-read.json")


def load_github():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    sys.dont_write_bytecode = True  # keep the package folder as installed
    import github
    os.makedirs(STATE, exist_ok=True)
    github.CACHE = os.path.join(STATE, "cache.json")
    github.READ = os.path.join(STATE, "read.json")
    # Keeps the PRs that were marked read in omacchiato's bar hidden here too.
    if not os.path.exists(github.READ) and os.path.exists(OMACCHIATO_READ):
        shutil.copy(OMACCHIATO_READ, github.READ)
    return github


def main():
    github = load_github()
    args = sys.argv[1:]
    if args[:1] == ["--mark-read"]:
        github.mark_read(*args[1:4])
        return 0
    if args == ["--refresh"]:
        try:
            os.remove(github.CACHE)
        except OSError:
            pass
        return 0
    # github.main reads the search qualifiers from the command line, and builds
    # the mark-read command from sys.argv[0], which is this file.
    sys.argv = [os.path.abspath(__file__)] + shlex.split(os.environ.get("PRS_QUERY") or "")
    captured = io.StringIO()
    with contextlib.redirect_stdout(captured):
        try:
            github.main()
        except SystemExit:  # github.out() ends the run after it prints
            pass
    try:
        report = json.loads(captured.getvalue())
    except ValueError:
        print(json.dumps({"text": "", "fields": {"problem": "Could not read the pull requests"}}))
        return 0
    print(json.dumps(widget(report, datetime.now(timezone.utc))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
