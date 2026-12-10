#!/usr/bin/env python3
"""Leak audit for one replicate transcript (JSONL).

Reports what was preloaded into context (init event: skills, memory/instruction
files, MCP servers, model) and which inventory files the agent actually opened.
Understands Claude Code stream-json and Codex `exec --json`; for anything else
it falls back to scanning tool inputs and commands for inventory paths.

Exit code 1 when --forbid patterns match anything preloaded or opened, so a
leaky replicate can fail a script.
"""
import argparse, json, re, sys
from pathlib import PurePosixPath

READ_TOOLS = {"Read", "View", "NotebookRead", "read_file", "view", "open_file"}
SEARCH_TOOLS = {"Grep", "Glob", "LS", "grep", "glob", "list_dir", "search"}


def load_inventory(path):
    out = []
    with open(path) as f:
        for i, line in enumerate(f):
            cols = line.rstrip("\n").split("\t")
            if i == 0 or len(cols) < 4 or cols[3].startswith("TOTAL"):
                continue
            out.append(cols[3])
    return out


def walk_strings(obj):
    if isinstance(obj, str):
        yield obj
    elif isinstance(obj, dict):
        for v in obj.values():
            yield from walk_strings(v)
    elif isinstance(obj, list):
        for v in obj:
            yield from walk_strings(v)


def match_inventory(text, inventory):
    hits = set()
    for p in inventory:
        if p in text:
            hits.add(p)
            continue
        name = PurePosixPath(p).name
        # A bare basename counts only when no other inventory file shares it.
        if sum(PurePosixPath(q).name == name for q in inventory) == 1 and \
           re.search(r"(?<![\w.-])" + re.escape(name) + r"(?![\w.-])", text):
            hits.add(p)
    return hits


def tool_calls(ev):
    msg = ev.get("message") or {}
    content = msg.get("content")
    if isinstance(content, list):
        for block in content:
            if isinstance(block, dict) and block.get("type") == "tool_use":
                yield block.get("name", ""), block.get("input") or {}
    item = ev.get("item") or {}
    if item.get("type") in ("command_execution", "local_shell_call"):
        yield "Bash", {"command": item.get("command", "")}
    elif item.get("type") == "file_change":
        yield "Edit", item


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("transcript")
    ap.add_argument("--inventory", required=True, help="inventory.tsv from inventory.sh")
    ap.add_argument("--forbid", action="append", default=[],
                    help="regex; any preloaded or opened item matching it is a leak (repeatable)")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()

    inventory = load_inventory(a.inventory)
    pre = {"skills": [], "memory": [], "mcp_servers": [], "model": None}
    opened, searched, skills_used = {}, set(), []

    with open(a.transcript, errors="replace") as f:
        for n, line in enumerate(f, 1):
            line = line.strip()
            if not line.startswith("{"):
                continue
            try:
                ev = json.loads(line)
            except json.JSONDecodeError:
                continue

            if ev.get("type") == "system" and ev.get("subtype") == "init":
                pre["model"] = ev.get("model")
                pre["skills"] = ev.get("skills") or []
                pre["mcp_servers"] = [s.get("name", s) if isinstance(s, dict) else s
                                      for s in ev.get("mcp_servers") or []]
                for k in ("memory_paths", "memory_files", "claude_md", "instructions"):
                    v = ev.get(k)
                    if isinstance(v, dict):
                        pre["memory"] += [f"{key}:{val}" for key, val in v.items()]
                    elif v:
                        pre["memory"] += v if isinstance(v, list) else [v]

            for name, inp in tool_calls(ev):
                if name == "Skill":
                    skills_used.append(inp.get("skill") or inp.get("name") or str(inp))
                    continue
                kind = "read" if name in READ_TOOLS else "search" if name in SEARCH_TOOLS else name.lower()
                for p in match_inventory("\n".join(walk_strings(inp)), inventory):
                    if kind == "search":
                        searched.add(p)
                    else:
                        opened.setdefault(p, []).append(f"{kind}@{n}")

    never = [p for p in inventory if p not in opened and p not in searched]
    leaks = sorted({str(item) for rx in a.forbid
                    for item in pre["skills"] + pre["memory"] + pre["mcp_servers"] + skills_used + list(opened)
                    if re.search(rx, str(item))})
    report = {"preloaded": pre, "skills_invoked": skills_used, "opened": opened,
              "search_hits_only": sorted(searched - set(opened)), "never_opened": never, "leaks": leaks}

    if a.json:
        json.dump(report, sys.stdout, indent=2)
        print()
    else:
        print(f"model: {pre['model']}")
        print(f"preloaded skills ({len(pre['skills'])}): {', '.join(map(str, pre['skills'])) or '-'}")
        print(f"preloaded memory: {', '.join(map(str, pre['memory'])) or '- (not reported by this agent)'}")
        print(f"mcp servers: {', '.join(map(str, pre['mcp_servers'])) or '-'}")
        print(f"skills invoked: {', '.join(skills_used) or '-'}")
        print(f"opened ({len(opened)}):")
        for p, hits in sorted(opened.items()):
            print(f"  {p}  [{', '.join(hits[:5])}{' ...' if len(hits) > 5 else ''}]")
        if report["search_hits_only"]:
            print("search hits only: " + ", ".join(report["search_hits_only"]))
        print(f"never opened ({len(never)}): " + (", ".join(never) or "-"))
        if leaks:
            print("LEAKS: " + ", ".join(leaks))
    sys.exit(1 if leaks else 0)


if __name__ == "__main__":
    main()
