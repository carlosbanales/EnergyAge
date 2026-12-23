# Counts the messages you sent to Claude Code for this project and the tokens used, and saves the totals in STATS.md.
#   python3 tools/chat_stats.py
# It reads Claude Code's own chat logs on this computer. Sessions already in STATS.md stay there even after their log is deleted,
# so run it now and then. Only numbers are saved, never what was said.
import datetime
import glob
import json
import os
import re

PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOGS = os.path.expanduser("~/.claude/projects/" + re.sub(r"[^A-Za-z0-9]", "-", PROJECT))
STATS = os.path.join(PROJECT, "STATS.md")
FIELDS = ["messages", "input", "cache_write", "cache_read", "output"]


def typed_by_you(entry):
    """The id of a message you sent, or None for tool results, notifications and other automatic entries."""
    queued = entry.get("attachment") or {}
    if entry.get("type") == "attachment" and queued.get("type") == "queued_command":   # sent while Claude was working
        return queued.get("source_uuid") if (queued.get("origin") or {}).get("kind") == "human" else None
    if entry.get("type") != "user" or entry.get("isMeta") or entry.get("isSidechain") or entry.get("isCompactSummary"):
        return None
    if entry.get("origin"):
        return entry["uuid"] if entry["origin"].get("kind") == "human" else None
    content = entry["message"]["content"]   # older logs do not say who wrote it
    if not isinstance(content, str):
        if any(part.get("type") == "tool_result" for part in content):
            return None
        content = " ".join(part.get("text", "") for part in content)
    return None if content.lstrip().startswith(("<", "[Request interrupted")) else entry["uuid"]


rows = {}
if os.path.exists(STATS):
    for line in open(STATS):
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) == 7 and re.fullmatch(r"\d{4}-\d\d-\d\d", cells[0]):
            rows[cells[1]] = dict(zip(FIELDS, (int(c.replace(",", "")) for c in cells[2:])), date=cells[0])

seen = set()   # a continued chat can repeat older entries
logs = []
for path in glob.glob(os.path.join(LOGS, "*.jsonl")):
    entries = []
    for line in open(path):
        try:
            entries.append(json.loads(line))
        except ValueError:
            pass   # a line that is still being written
    times = [e["timestamp"] for e in entries if e.get("timestamp")]
    if times:
        logs.append((min(times), path, entries))
for start, path, entries in sorted(logs, key=lambda log: log[0]):
    row = dict.fromkeys(FIELDS, 0)
    replies = {}
    for entry in entries:
        key = typed_by_you(entry)
        if key and key not in seen:
            seen.add(key)
            row["messages"] += 1
        if entry.get("type") == "assistant" and entry["message"].get("usage"):
            replies[entry["message"]["id"]] = entry["message"]["usage"]   # one reply is spread over several lines: keep the last
    for key, usage in replies.items():
        if key in seen:
            continue
        seen.add(key)
        row["input"] += usage.get("input_tokens") or 0
        row["cache_write"] += usage.get("cache_creation_input_tokens") or 0
        row["cache_read"] += usage.get("cache_read_input_tokens") or 0
        row["output"] += usage.get("output_tokens") or 0
    if not any(row.values()):
        continue
    row["date"] = datetime.datetime.fromisoformat(start.replace("Z", "+00:00")).astimezone().strftime("%Y-%m-%d")
    name = os.path.basename(path)[:8]
    if name not in rows or sum(row[f] for f in FIELDS) >= sum(rows[name][f] for f in FIELDS):
        rows[name] = row

total = {f: sum(r[f] for r in rows.values()) for f in FIELDS}
tokens = sum(total[f] for f in FIELDS[1:])
text = f"""# How this game was made: chat statistics

Made by `python3 tools/chat_stats.py`; run it again to update. Last update: {datetime.date.today()}.

- **Messages sent to Claude:** {total["messages"]:,} in {len(rows)} sessions
- **Tokens written by Claude:** {total["output"]:,}
- **Tokens in total:** {tokens:,} (of which {total["cache_read"]:,} are cache reads: the same conversation being read again at every step)

| Started | Session | Messages | New input | Cache write | Cache read | Output |
|---|---|---:|---:|---:|---:|---:|
"""
for name, row in sorted(rows.items(), key=lambda item: item[1]["date"]):
    text += f"| {row['date']} | {name} | " + " | ".join(f"{row[f]:,}" for f in FIELDS) + " |\n"
open(STATS, "w").write(text)
print(text)
