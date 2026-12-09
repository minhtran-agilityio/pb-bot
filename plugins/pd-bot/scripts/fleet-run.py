#!/usr/bin/env python3
"""The fleet orchestrator's durable memory: an append-only run log, hand-off cards, host capacity.

The orchestrator asks one question, `next`, and routes the work it names. Every fact lives in the
run log, not in the session: a fresh process (after a crash or a context summary) folds the same
events and prints the same actions.

Run log. `<absolute git dir of --checkout>/pd-bot/runs/<run>/runlog.jsonl` (default checkout: the
current directory), so it survives `git clean` and is never committed. With PD_FLEET_HOME=<dir> it
is `<dir>/runs/<run>/runlog.jsonl`. One JSON event per line:
  {"v":1,"seq":n,"ts":"<ISO UTC>","type":"...","task":"<id>|null","data":{...}[,"key":"..."]}
No event is ever rewritten. State is a pure fold of the events; a command folds, checks the
transition and appends, all under one exclusive lock on `runlog.lock` beside the log. A trailing
line without a newline (a torn write) is ignored with a warning and cut off (kept in
`runlog.jsonl.torn`) before the next append; a corrupt line in the middle is exit 3.
`--key K` on a mutating command: when an event with that key is in the log already, print
"already recorded" and exit 0 without a second event (safe re-run after a crash).

Host capacity (per physical host, every run): `$XDG_STATE_HOME/pd-bot/capacity/` (default
`~/.local/state/pd-bot/capacity/`; `<PD_FLEET_HOME>/capacity` when set) holds `host.lock` and
`reservations.json`. Lock order is always host.lock, then runlog.lock. A reservation belongs to one
session (worker, reviewer, tester or advisor) of one task. `admit` appends `admitted` first and then
writes the reservation, so the run logs are the truth: `reconcile` recreates a reservation that an
`admitted` event holds open and drops one that the log closed or never admitted.

Task states: ready -> running -> verifying -> done, plus queued, needs_you, dead_letter, skipped.
Terminal: done, dead_letter, skipped. A task that reaches a terminal state releases every
reservation it holds; nothing else releases a reservation except `release`, `start-failed` and
`reconcile`.

Admission (both checks per resource, infeasible checked first):
  infeasible  need > usable total (total - headroom)
  slots       the run's open worker reservations >= --max-parallel of `init` (default 3)
  budget      usable total - sum(all active reservations on the host) >= need
  live        measured free - headroom - sum(reservations still starting) >= need (RAM, disk, GPU;
              CPU is budget-only because load1 lags)
Headroom kept back: RAM max(2048 MB, 10%), CPU max(1, 10% of cores), disk max(5 GiB, 5%); override
with PD_FLEET_HEADROOM_RAM_MB, PD_FLEET_HEADROOM_CPU, PD_FLEET_HEADROOM_DISK_MB. GPU is measured
(nvidia-smi) only when the need has gpu_mb > 0.
Profiles (estimates): worker, reviewer, tester 2048 MB RAM, 1 cpu, 2048 MB disk; rust 6144 MB,
2 cpu, 8192 MB disk; advisor 1024 MB, 0.5 cpu, 512 MB disk. GPU 0.

Attempt plan (role worker): depth S/M 1 sonnet/medium, 2 sonnet/high, 3+ opus/high (escalated,
only after a failed Sonnet attempt: the fleet-settings.py worker rule); depth L 1 opus/medium,
2 opus/high, 3+ opus/xhigh with the advisor. `--model` opus/fable for a worker at S/M is refused
unless a Sonnet worker attempt of the task failed. Reviewer: sonnet/high, opus/medium at L or risky.

Test seams: PD_FLEET_HOME (state roots), PD_FLEET_FAKE_HOST=<json file> (every host measurement:
ram_total_mb, ram_avail_mb, cpu_cores, load1, disk_total_mb, disk_free_mb, gpu_total_mb,
gpu_free_mb), PD_FLEET_NOW=<ISO time>, PD_FLEET_START_TTL=<seconds> (default 600),
PD_FLEET_PODBAY=<command> (default podbay-dev; `ls` prints a JSON array of {name, dir}),
`--live-sessions FILE|-` (the same JSON array).

Usage:
  fleet-run.py init --run R --repo OWNER/NAME --base B [--mode pr|local] [--max-parallel N] [--resume]
  fleet-run.py card add --run R --file CARD.json|-
  fleet-run.py preflight [--profile P | --need ram_mb=N,cpu=N,disk_mb=N[,gpu_mb=N]] [--run R] [--json]
  fleet-run.py admit --run R --task T --role worker|reviewer|tester|advisor [--profile P | --need ...]
                     [--workspace DIR] [--model M] [--effort E] [--live-sessions FILE|-]
  fleet-run.py started --run R --reservation ID --session NAME
  fleet-run.py start-failed --run R --reservation ID --reason TEXT
  fleet-run.py release --run R --reservation ID [--reason TEXT]
  fleet-run.py report --run R --task T --ref REPORT.json [--deadline D]
  fleet-run.py findings --run R --task T --summary TEXT [--ref PATH]
  fleet-run.py fail --run R --task T --code CODE --summary TEXT [--evidence-ref PATH] [--deadline D]
  fleet-run.py evidence --run R --task T --id ID (--ref FILE [--advisor-seq N] | --run-cmd [--cwd DIR] -- CMD...)
  fleet-run.py effect --run R --task T --kind KIND --ref REF
  fleet-run.py head --run R --task T --sha SHA
  fleet-run.py ask --run R --task T --question TEXT --action TEXT --deadline D
  fleet-run.py unblock --run R --task T --answer TEXT [--extra-attempts N]
  fleet-run.py close --run R --task T --reason TEXT
  fleet-run.py skip --run R --task T [--reason TEXT]
  fleet-run.py done --run R --task T
  fleet-run.py next --run R [--json] [--live-sessions FILE|-] [--no-reconcile]
  fleet-run.py status --run R [--json]
  fleet-run.py log --run R [--task T] [--json]
  fleet-run.py reconcile [--run R] [--live-sessions FILE|-] [--json]
Every run command takes --checkout DIR (where the log lives; default the current directory);
every mutating command takes --key K. D is an ISO time or a span such as 24h, 7d, 90m.
Exit: 0 ok; 1 refused (the reason on stderr: an invalid transition, a gate not met, a queue or
infeasible admit decision, evidence that is not ok); 2 usage error; 3 corrupt run log.
"""
from __future__ import annotations

import argparse
import datetime
import fcntl
import hashlib
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from typing import Any, Dict, List, Optional, Tuple

PROG = "fleet-run"
ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$")
EVID_RE = re.compile(r"^[a-z][a-z0-9_]{0,31}$")
KEY_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._:/@#-]{0,199}$")
SHA_RE = re.compile(r"^(?:[0-9a-f]{40}|[0-9a-f]{64})$")
MODEL_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._:@\[\]-]{0,99}$")
EFFECT_RE = re.compile(r"^[a-z][a-z0-9_]{0,31}$")
SPAN_RE = re.compile(r"^(\d{1,4})([mhd])$")
SONNETISH = re.compile(r"sonnet|haiku", re.I)  # the fleet-settings.py worker model rule

KINDS = ("bug", "feature", "docs", "review", "research", "preflight", "other")
TICKET_KINDS = ("bug", "feature", "docs")
ROLES = ("worker", "reviewer", "tester", "advisor")
DEPTHS = ("S", "M", "L")
EFFORTS = ("low", "medium", "high", "xhigh", "max")
APPS = ("none", "fe", "be", "fe+be")
TERMINAL = ("done", "dead_letter", "skipped")
CODES = ("BRIEF_INVALID", "BLOCKED", "TEST_FAILED", "REPRO_NOT_FAILING", "REVIEW_ROUNDS", "BUDGET",
         "PERMISSION_WAIT", "NO_RESPONSE", "CHECK_FAILED", "CI_FAILED", "START_FAILED", "OTHER")
CARD_KEYS = ("task", "title", "kind", "depth", "risky", "app", "objective", "context", "done_when",
             "evidence", "deps", "max_attempts", "needs", "role", "head", "budget_min")
RESOURCES = ("ram_mb", "cpu", "disk_mb", "gpu_mb")
PROFILES = {
    "worker": {"ram_mb": 2048, "cpu": 1.0, "disk_mb": 2048, "gpu_mb": 0},
    "reviewer": {"ram_mb": 2048, "cpu": 1.0, "disk_mb": 2048, "gpu_mb": 0},
    "tester": {"ram_mb": 2048, "cpu": 1.0, "disk_mb": 2048, "gpu_mb": 0},
    "rust": {"ram_mb": 6144, "cpu": 2.0, "disk_mb": 8192, "gpu_mb": 0},
    "advisor": {"ram_mb": 1024, "cpu": 0.5, "disk_mb": 512, "gpu_mb": 0},
}
# Evidence ids the script reads from a file; every other id is checked by running a command.
PARSED_IDS = ("receipt", "fleet_check", "security", "gate", "ci", "design_review")
# Evidence that does not belong to one head: everything else must have been recorded on the
# task's current head.
UNBOUND_IDS = ("design_review", "pr")
OUTPUT_TAIL = 40
DEFAULT_DEADLINE = "7d"


class Refuse(Exception):
    pass


class Corrupt(Exception):
    pass


class Usage(Exception):
    pass


def warn(msg: str) -> None:
    print(f"{PROG}: {msg}", file=sys.stderr)


# --- time -----------------------------------------------------------------------------------------

def parse_iso(text: str) -> datetime.datetime:
    t = text.strip()
    if t.endswith("Z") or t.endswith("z"):
        t = t[:-1] + "+00:00"
    d = datetime.datetime.fromisoformat(t)
    if d.tzinfo is None:
        d = d.replace(tzinfo=datetime.timezone.utc)
    return d.astimezone(datetime.timezone.utc)


def now() -> datetime.datetime:
    fake = os.environ.get("PD_FLEET_NOW")
    if fake:
        try:
            return parse_iso(fake)
        except ValueError:
            raise Usage(f"PD_FLEET_NOW is not an ISO time: {fake}")
    return datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0)


def iso(d: datetime.datetime) -> str:
    return d.astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_deadline(text: str) -> str:
    m = SPAN_RE.match(text.strip())
    if m:
        n, unit = int(m.group(1)), m.group(2)
        delta = {"m": datetime.timedelta(minutes=n), "h": datetime.timedelta(hours=n),
                 "d": datetime.timedelta(days=n)}[unit]
        return iso(now() + delta)
    try:
        return iso(parse_iso(text))
    except ValueError:
        raise Usage(f"--deadline must be an ISO time or a span such as 24h, 7d: {text}")


def start_ttl() -> int:
    raw = os.environ.get("PD_FLEET_START_TTL", "600")
    try:
        return max(0, int(raw))
    except ValueError:
        raise Usage(f"PD_FLEET_START_TTL is not a number: {raw}")


# --- files and locks ------------------------------------------------------------------------------

def fleet_home() -> Optional[str]:
    h = os.environ.get("PD_FLEET_HOME")
    return os.path.abspath(h) if h else None


def git_dir(checkout: str) -> str:
    if not os.path.isdir(checkout):
        raise Usage(f"--checkout is not a directory: {checkout}")
    try:
        r = subprocess.run(["git", "-C", checkout, "rev-parse", "--absolute-git-dir"],
                           capture_output=True, text=True)
    except FileNotFoundError:
        raise Refuse("git is not installed (or set PD_FLEET_HOME)")
    if r.returncode != 0 or not r.stdout.strip():
        raise Refuse(f"{checkout} is not a git checkout (or set PD_FLEET_HOME)")
    return r.stdout.strip()


def log_path(run: str, checkout: Optional[str]) -> str:
    home = fleet_home()
    if home:
        return os.path.join(home, "runs", run, "runlog.jsonl")
    return os.path.join(git_dir(checkout or os.getcwd()), "pd-bot", "runs", run, "runlog.jsonl")


def cap_dir() -> str:
    home = fleet_home()
    if home:
        return os.path.join(home, "capacity")
    state = os.environ.get("XDG_STATE_HOME") or os.path.join(os.path.expanduser("~"), ".local", "state")
    return os.path.join(state, "pd-bot", "capacity")


@contextmanager
def flocked(path: str):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd = os.open(path, os.O_RDWR | os.O_CREAT, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        os.close(fd)


def host_lock():
    return flocked(os.path.join(cap_dir(), "host.lock"))


def run_lock(log: str):
    return flocked(os.path.join(os.path.dirname(log), "runlog.lock"))


def write_atomic(path: str, text: str) -> None:
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".fleet-run.")
    try:
        with os.fdopen(fd, "w") as f:
            f.write(text)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, path)
    except BaseException:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise
    try:
        dfd = os.open(d, os.O_RDONLY)
        try:
            os.fsync(dfd)
        finally:
            os.close(dfd)
    except OSError:
        pass


def file_sha(path: str) -> Optional[str]:
    try:
        with open(path, "rb") as f:
            return hashlib.sha256(f.read()).hexdigest()
    except OSError:
        return None


# --- the run log ----------------------------------------------------------------------------------

def read_events(path: str) -> List[dict]:
    if not os.path.exists(path):
        return []
    with open(path, "rb") as f:
        data = f.read()
    lines = data.split(b"\n")
    tail = lines.pop()
    if tail.strip():
        warn(f"{path}: ignoring a torn last line ({len(tail)} bytes without a newline)")
    events: List[dict] = []
    for i, raw in enumerate(lines, 1):
        try:
            ev = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, ValueError):
            raise Corrupt(f"{path}:{i}: corrupt event (not JSON)")
        if not isinstance(ev, dict) or ev.get("v") != 1 or not isinstance(ev.get("type"), str) \
                or not isinstance(ev.get("data"), dict):
            raise Corrupt(f"{path}:{i}: corrupt event (not a v1 event object)")
        if ev.get("seq") != len(events) + 1:
            raise Corrupt(f"{path}:{i}: corrupt event (seq {ev.get('seq')!r}, want {len(events) + 1})")
        events.append(ev)
    return events


def cut_torn(path: str) -> None:
    if not os.path.exists(path):
        return
    with open(path, "rb") as f:
        data = f.read()
    if not data or data.endswith(b"\n"):
        return
    keep = data.rfind(b"\n") + 1
    with open(path + ".torn", "ab") as f:
        f.write(data[keep:] + b"\n")
    os.truncate(path, keep)


def append_events(path: str, last_seq: int, items: List[Tuple[str, Optional[str], dict]],
                  key: Optional[str] = None) -> List[dict]:
    """Append events; the caller holds runlog.lock and folded the log just before."""
    cut_torn(path)
    out = []
    seq = last_seq
    ts = iso(now())
    for i, (typ, task, data) in enumerate(items):
        seq += 1
        ev = {"v": 1, "seq": seq, "ts": ts, "type": typ, "task": task, "data": data}
        if key and i == 0:
            ev["key"] = key
        out.append(ev)
    if not out:
        return out
    text = "".join(json.dumps(e, sort_keys=True, separators=(",", ":")) + "\n" for e in out)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "a") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    return out


# --- fold -----------------------------------------------------------------------------------------

def new_task(card: dict, order: int) -> dict:
    depth = card.get("depth", "S")
    return {"id": card["task"], "card": card, "order": order, "state": "ready", "attempts": 0,
            "max_attempts": card.get("max_attempts", 3), "fix_cycles": 0, "head": card.get("head"),
            "failures": [], "evidence": {}, "effects": [], "ask": None, "answers": [], "queue": None,
            "report": None, "attempt_at": None, "models": {}, "findings": [], "end_reason": None,
            "budget_min": card.get("budget_min") or (120 if depth == "L" else 60), "last": None}


def fold(events: List[dict]) -> dict:
    st = {"run": None, "tasks": {}, "res": {}, "keys": set(), "last_seq": 0, "events": events}
    for ev in events:
        apply_event(st, ev)
    return st


def apply_event(st: dict, ev: dict) -> None:
    st["last_seq"] = ev["seq"]
    if ev.get("key"):
        st["keys"].add(ev["key"])
    typ, d = ev["type"], ev["data"]
    if typ == "run_started":
        st["run"] = d
        return
    if typ == "card":
        card = d["card"]
        st["tasks"][card["task"]] = new_task(card, len(st["tasks"]))
    t = st["tasks"].get(ev.get("task") or "")
    if t is None:
        return
    t["last"] = {"seq": ev["seq"], "type": typ, "ts": ev["ts"]}
    if typ == "admitted":
        st["res"][d["reservation"]] = {
            "id": d["reservation"], "task": t["id"], "role": d["role"], "attempt": d.get("attempt"),
            "resume": d.get("resume", False), "model": d.get("model"), "effort": d.get("effort"),
            "need": d.get("need"), "workspace": d.get("workspace"), "state": "starting",
            "session": None, "open": True, "at": ev["ts"], "seq": ev["seq"], "end": None}
        if d.get("starts_attempt"):
            t["attempts"] = d["attempt"]
            t["attempt_at"] = ev["ts"]
            t["models"][str(d["attempt"])] = {"model": d.get("model"), "effort": d.get("effort")}
            t["queue"] = None
    elif typ in ("queued", "infeasible"):
        t["queue"] = d
    elif typ == "started":
        r = st["res"].get(d.get("reservation"))
        if r:
            r["state"], r["session"] = "live", d.get("session")
    elif typ in ("start_failed", "released", "reservation_dropped"):
        r = st["res"].get(d.get("reservation"))
        if r and r["open"]:
            r["open"] = False
            r["end"] = typ if typ != "reservation_dropped" else "dropped:" + str(d.get("reason"))
        if typ == "start_failed" and "attempts" in d:
            t["attempts"] = d["attempts"]
    elif typ == "reported":
        t["report"] = d
        if d.get("head"):
            t["head"] = d["head"]
    elif typ == "findings":
        t["fix_cycles"] += 1
        t["findings"].append(d)
    elif typ == "failed":
        t["failures"].append(d)
    elif typ == "evidence":
        t["evidence"][d["id"]] = dict(d, seq=ev["seq"])
    elif typ == "effect":
        t["effects"].append(dict(d, seq=ev["seq"]))
    elif typ == "head":
        t["head"] = d["sha"]
    elif typ == "unblocked":
        t["max_attempts"] = d.get("max_attempts", t["max_attempts"])
        t["answers"].append(d.get("answer"))
        t["ask"] = None
    if "ask" in d and typ in ("asked", "failed", "infeasible", "reported_needs_owner"):
        t["ask"] = d["ask"]
    if "to" in d and d["to"]:
        t["state"] = d["to"]
        if d["to"] in TERMINAL:
            t["end_reason"] = d.get("reason") or typ
            t["ask"] = None
            for r in st["res"].values():
                if r["task"] == t["id"] and r["open"]:
                    r["open"], r["end"] = False, "terminal"


def open_res(st: dict, task: str, role: Optional[str] = None) -> List[dict]:
    return [r for r in st["res"].values()
            if r["task"] == task and r["open"] and (role is None or r["role"] == role)]


def attempt_role(t: dict) -> str:
    return t["card"].get("role", "worker")


# --- cards ----------------------------------------------------------------------------------------

def is_int(v: Any) -> bool:
    return isinstance(v, int) and not isinstance(v, bool)


def is_num(v: Any) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def parse_need_obj(needs: Any, where: str) -> dict:
    if not isinstance(needs, dict) or not needs:
        raise Refuse(f"{where}: needs must be {{\"profile\": name}} or {{ram_mb, cpu, disk_mb[, gpu_mb]}}")
    if "profile" in needs:
        if set(needs) != {"profile"}:
            raise Refuse(f"{where}: needs with a profile takes no other key")
        if needs["profile"] not in PROFILES:
            raise Refuse(f"{where}: unknown profile {needs['profile']!r} (known: {', '.join(PROFILES)})")
        return dict(PROFILES[needs["profile"]])
    extra = set(needs) - set(RESOURCES)
    if extra:
        raise Refuse(f"{where}: unknown need key(s): {', '.join(sorted(extra))}")
    for k in ("ram_mb", "cpu", "disk_mb"):
        if k not in needs:
            raise Refuse(f"{where}: needs is missing {k}")
    out = {}
    for k in RESOURCES:
        v = needs.get(k, 0)
        ok = is_num(v) if k == "cpu" else is_int(v)
        if not ok or v < 0:
            raise Refuse(f"{where}: {k} must be a number >= 0" if k == "cpu" else
                         f"{where}: {k} must be a whole number >= 0")
        out[k] = v
    return out


def required_evidence(card: dict, run: dict) -> List[str]:
    """The outcome contract's evidence ids for this card (protocol.md); a card may add ids."""
    ids: List[str] = []
    if card.get("kind") in TICKET_KINDS:
        base = str(run.get("base", ""))
        local = run.get("mode") == "local"
        feat = base.startswith("feat/")
        ids += ["receipt", "fleet_check"]
        if card.get("risky"):
            ids.append("security")
        if feat:
            ids.append("gate")
        if not local:
            ids.append("pr")
        if not feat and not local:
            ids.append("ci")
        if card.get("depth") == "L":
            ids.append("design_review")
    for e in card.get("evidence", []):
        if e["id"] not in ids:
            ids.append(e["id"])
    return ids


def validate_card(card: Any, st: dict) -> dict:
    if not isinstance(card, dict):
        raise Refuse("the card is not a JSON object")
    unknown = set(card) - set(CARD_KEYS)
    if unknown:
        raise Refuse(f"unknown card key(s): {', '.join(sorted(unknown))}")
    task = card.get("task")
    if not isinstance(task, str) or not ID_RE.match(task):
        raise Refuse("task must match ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$")
    if task in st["tasks"]:
        raise Refuse(f"task {task} already has a card in this run")
    c = dict(card)
    c.setdefault("kind", "other")
    if c["kind"] not in KINDS:
        raise Refuse(f"kind must be one of {', '.join(KINDS)}")
    c.setdefault("depth", "S")
    if c["depth"] not in DEPTHS:
        raise Refuse("depth must be S, M or L")
    c.setdefault("risky", False)
    if not isinstance(c["risky"], bool):
        raise Refuse("risky must be true or false")
    c.setdefault("app", "none")
    if c["app"] not in APPS:
        raise Refuse(f"app must be one of {', '.join(APPS)}")
    c.setdefault("role", "worker")
    if c["role"] not in ROLES:
        raise Refuse(f"role must be one of {', '.join(ROLES)}")
    for k in ("title", "context"):
        if k in c and not isinstance(c[k], str):
            raise Refuse(f"{k} must be a string")
    if not isinstance(c.get("objective"), str) or not c["objective"].strip():
        raise Refuse("objective must be a non-empty string")
    dw = c.get("done_when")
    if not isinstance(dw, list) or not dw or not all(isinstance(x, str) and x.strip() for x in dw):
        raise Refuse("done_when must be a non-empty list of non-empty strings")
    ev = c.get("evidence", [])
    if not isinstance(ev, list):
        raise Refuse("evidence must be a list of {\"id\", \"desc\"}")
    seen = set()
    norm = []
    for e in ev:
        if isinstance(e, str):
            e = {"id": e}
        if not isinstance(e, dict) or not isinstance(e.get("id"), str) or not EVID_RE.match(e["id"]):
            raise Refuse("each evidence item needs an id matching ^[a-z][a-z0-9_]{0,31}$")
        if set(e) - {"id", "desc"}:
            raise Refuse("an evidence item takes only id and desc")
        if e["id"] in seen:
            raise Refuse(f"evidence id {e['id']} is listed twice")
        seen.add(e["id"])
        norm.append(e)
    c["evidence"] = norm
    deps = c.get("deps", [])
    if not isinstance(deps, list) or not all(isinstance(x, str) and ID_RE.match(x) for x in deps):
        raise Refuse("deps must be a list of task ids")
    if task in deps:
        raise Refuse("a task cannot depend on itself")
    c["deps"] = deps
    ma = c.get("max_attempts", 3)
    if not is_int(ma) or not 1 <= ma <= 10:
        raise Refuse("max_attempts must be a whole number from 1 to 10")
    c["max_attempts"] = ma
    bm = c.get("budget_min")
    if bm is not None and (not is_int(bm) or not 1 <= bm <= 1440):
        raise Refuse("budget_min must be a whole number of minutes from 1 to 1440")
    if "needs" in c:
        parse_need_obj(c["needs"], "card")
    else:
        c["needs"] = {"profile": c["role"]}
    h = c.get("head")
    if h is not None:
        if not isinstance(h, str) or not SHA_RE.match(h.lower()):
            raise Refuse("head must be null or a full 40 or 64 hex commit id")
        c["head"] = h.lower()
    if not required_evidence(c, st["run"] or {}):
        raise Refuse("this card needs at least one evidence id (kind "
                     f"{c['kind']} derives none from the outcome contract)")
    return c


# --- attempt plan ---------------------------------------------------------------------------------

def sonnet_failed(t: dict) -> bool:
    return any(f.get("role", "worker") == "worker" and SONNETISH.search(str(f.get("model") or ""))
               for f in t["failures"])


def plan_for(t: dict, attempt: Optional[int] = None, role: Optional[str] = None) -> dict:
    card = t["card"]
    role = role or attempt_role(t)
    attempt = attempt if attempt is not None else t["attempts"] + 1
    depth, risky = card.get("depth", "S"), card.get("risky", False)
    notes: List[str] = []
    advisor = False
    if role == "worker":
        if depth == "L":
            model, effort = [("opus", "medium"), ("opus", "high")][attempt - 1] if attempt <= 2 \
                else ("opus", "xhigh")
            advisor = attempt >= 3
        elif attempt <= 1:
            model, effort = "sonnet", "medium"
        elif attempt == 2 or not sonnet_failed(t):
            model, effort = "sonnet", "high"
            if attempt > 2:
                notes.append("no failed Sonnet attempt in the log: the worker stays on Sonnet")
        else:
            model, effort = "opus", "high"
            notes.append("escalated: a Sonnet worker failed on this task")
    elif role == "reviewer":
        model, effort = ("opus", "medium") if depth == "L" or risky else ("sonnet", "high")
    elif role == "tester":
        model, effort = "sonnet", "medium"
    else:
        model, effort = "opus", "medium"
    fails = t["failures"]
    if role == attempt_role(t) and fails and attempt > 1:
        last = fails[-1]
        if last.get("code") == "BRIEF_INVALID":
            notes.append("rewrite the brief before the next attempt (no model raise)")
            model, effort = last.get("model") or model, last.get("effort") or effort
        elif last.get("code") in ("PERMISSION_WAIT", "NO_RESPONSE"):
            notes.append("same model; check the session (permission mode, idle, crashed)")
            model, effort = last.get("model") or model, last.get("effort") or effort
        if len(fails) >= 2 and fails[-1].get("code") == fails[-2].get("code"):
            advisor = True
            notes.append(f"two failures in a row with {last.get('code')}: ask pd-bot:advisor "
                         "before the next attempt")
    escalated = role == "worker" and depth != "L" and not SONNETISH.search(model)
    return {"attempt": attempt, "role": role, "model": model, "effort": effort,
            "escalated": escalated, "advisor": advisor, "notes": notes,
            "fleet_settings": fs_flags(role, model, effort, depth)}


def fs_flags(role: str, model: str, effort: str, depth: str) -> str:
    """The fleet-settings.py flags for one session (its --effort has no `max`)."""
    flags = ["--role", role, "--model", model, "--depth", depth]
    if role == "worker" and depth != "L" and not SONNETISH.search(model):
        flags.append("--escalated")
    flags += ["--effort", effort if effort != "max" else "xhigh"]
    return " ".join(flags)


def check_model_override(t: dict, role: str, model: str) -> None:
    if not MODEL_RE.match(model):
        raise Usage("--model is not a model id")
    depth = t["card"].get("depth", "S")
    if role == "worker" and depth != "L" and not SONNETISH.search(model) and not sonnet_failed(t):
        raise Refuse(f"a worker at depth {depth} runs Sonnet; {model} needs an earlier failed Sonnet "
                     "worker attempt on this task (the fleet-settings.py worker rule)")


# --- host measurement -----------------------------------------------------------------------------

def parse_vm_stat(text: str) -> Tuple[int, int]:
    """(page size, available bytes) from `vm_stat` output: (free + inactive + speculative) pages."""
    m = re.search(r"page size of (\d+) bytes", text)
    page = int(m.group(1)) if m else 4096
    counts: Dict[str, int] = {}
    for line in text.splitlines():
        mm = re.match(r"^\s*Pages ([A-Za-z -]+?):\s+(\d+)\.?\s*$", line)
        if mm:
            counts[mm.group(1).strip().lower()] = int(mm.group(2))
    pages = sum(counts.get(k, 0) for k in ("free", "inactive", "speculative"))
    return page, pages * page


def mac_avail_bytes(memsize: int, level: Optional[int], vm_stat_text: str) -> int:
    if level is not None and 0 < level <= 100:
        return memsize * level // 100
    return parse_vm_stat(vm_stat_text)[1]


def _cmd(args: List[str]) -> Optional[str]:
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return r.stdout if r.returncode == 0 else None


def measure_host(path: str, need_gpu: bool) -> dict:
    fake = os.environ.get("PD_FLEET_FAKE_HOST")
    if fake:
        try:
            with open(fake) as f:
                h = json.load(f)
        except (OSError, ValueError) as e:
            raise Refuse(f"PD_FLEET_FAKE_HOST {fake}: {e}")
        out = {k: h.get(k) for k in ("ram_total_mb", "ram_avail_mb", "cpu_cores", "load1",
                                      "disk_total_mb", "disk_free_mb", "gpu_total_mb", "gpu_free_mb")}
        if not need_gpu:
            out["gpu_total_mb"] = out["gpu_free_mb"] = None
        out["source"] = "fake"
        return out
    out: Dict[str, Any] = {"source": sys.platform}
    if sys.platform == "darwin":
        memsize = int((_cmd(["sysctl", "-n", "hw.memsize"]) or "0").strip() or 0)
        lvl_raw = (_cmd(["sysctl", "-n", "kern.memorystatus_level"]) or "").strip()
        level = int(lvl_raw) if lvl_raw.isdigit() else None
        vm = _cmd(["vm_stat"]) or ""
        out["ram_total_mb"] = memsize // (1024 * 1024)
        out["ram_avail_mb"] = mac_avail_bytes(memsize, level, vm) // (1024 * 1024)
    else:
        info: Dict[str, int] = {}
        try:
            with open("/proc/meminfo") as f:
                for line in f:
                    k, _, v = line.partition(":")
                    parts = v.split()
                    if parts and parts[0].isdigit():
                        info[k.strip()] = int(parts[0])
        except OSError:
            pass
        out["ram_total_mb"] = info.get("MemTotal", 0) // 1024
        out["ram_avail_mb"] = info.get("MemAvailable", info.get("MemFree", 0)) // 1024
    out["cpu_cores"] = os.cpu_count() or 1
    try:
        out["load1"] = round(os.getloadavg()[0], 2)
    except OSError:
        out["load1"] = None
    p = path if os.path.isdir(path) else os.getcwd()
    du = shutil.disk_usage(p)
    out["disk_total_mb"], out["disk_free_mb"] = du.total // (1024 * 1024), du.free // (1024 * 1024)
    out["gpu_total_mb"] = out["gpu_free_mb"] = None
    if need_gpu:
        txt = _cmd(["nvidia-smi", "--query-gpu=memory.total,memory.free",
                    "--format=csv,noheader,nounits"])
        if txt:
            tot = free = 0
            for line in txt.strip().splitlines():
                a = [x.strip() for x in line.split(",")]
                if len(a) == 2 and a[0].isdigit() and a[1].isdigit():
                    tot += int(a[0])
                    free += int(a[1])
            out["gpu_total_mb"], out["gpu_free_mb"] = tot, free
    return out


def env_num(name: str) -> Optional[float]:
    v = os.environ.get(name)
    if v is None or v == "":
        return None
    try:
        return float(v)
    except ValueError:
        raise Usage(f"{name} is not a number: {v}")


def headroom(h: dict) -> dict:
    ram_t = h.get("ram_total_mb") or 0
    cores = h.get("cpu_cores") or 0
    disk_t = h.get("disk_total_mb") or 0
    ram = env_num("PD_FLEET_HEADROOM_RAM_MB")
    cpu = env_num("PD_FLEET_HEADROOM_CPU")
    disk = env_num("PD_FLEET_HEADROOM_DISK_MB")
    return {"ram_mb": ram if ram is not None else max(2048, ram_t * 0.10),
            "cpu": cpu if cpu is not None else max(1, cores * 0.10),
            "disk_mb": disk if disk is not None else max(5120, disk_t * 0.05),
            "gpu_mb": 0}


def decide(need: dict, h: dict, reservations: List[dict], role: str,
           open_workers: Optional[int] = None, max_parallel: Optional[int] = None) -> dict:
    hr = headroom(h)
    total = {"ram_mb": h.get("ram_total_mb"), "cpu": h.get("cpu_cores"),
             "disk_mb": h.get("disk_total_mb"), "gpu_mb": h.get("gpu_total_mb")}
    free = {"ram_mb": h.get("ram_avail_mb"), "cpu": None, "disk_mb": h.get("disk_free_mb"),
            "gpu_mb": h.get("gpu_free_mb")}
    active = {r: 0.0 for r in RESOURCES}
    starting = {r: 0.0 for r in RESOURCES}
    for res in reservations:
        n = res.get("need") or {}
        for r in RESOURCES:
            v = n.get(r, 0) or 0
            active[r] += v
            if res.get("state") == "starting":
                starting[r] += v
    checked = [r for r in RESOURCES if r != "gpu_mb" or (need.get("gpu_mb") or 0) > 0]
    usable: Dict[str, Any] = {}
    available: Dict[str, Any] = {}
    out = {"need": need, "usable": usable, "available": available, "headroom": hr,
           "measurements": h, "limiting": None, "gap": None}
    for r in checked:
        if total[r] is None:
            out.update(decision="infeasible", limiting=r, gap=need.get(r, 0),
                       reason=f"{r}: cannot measure it on this host")
            return out
        usable[r] = round(total[r] - hr[r], 2)
        budget = usable[r] - active[r]
        if r == "cpu" or free[r] is None:
            available[r] = round(budget, 2)
        else:
            available[r] = round(min(budget, free[r] - hr[r] - starting[r]), 2)
    for r in checked:
        if need.get(r, 0) > usable[r]:
            gap = round(need[r] - usable[r], 2)
            out.update(decision="infeasible", limiting=r, gap=gap,
                       reason=f"{r}: need {need[r]} > usable {usable[r]} even when the host is idle")
            return out
    if role == "worker" and max_parallel is not None and open_workers is not None \
            and open_workers >= max_parallel:
        out.update(decision="queue", limiting="slots",
                   reason=f"slots: {open_workers} worker session(s) of {max_parallel} in use")
        return out
    for r in checked:
        if need.get(r, 0) > available[r]:
            out.update(decision="queue", limiting=r,
                       reason=f"{r}: need {need[r]}, available {available[r]}")
            return out
    out["decision"] = "admit"
    out["reason"] = "fits"
    return out


# --- reservations ---------------------------------------------------------------------------------

def res_path() -> str:
    return os.path.join(cap_dir(), "reservations.json")


def load_res() -> dict:
    p = res_path()
    if not os.path.exists(p):
        return {"v": 1, "reservations": [], "logs": []}
    try:
        with open(p) as f:
            data = json.load(f)
    except (OSError, ValueError) as e:
        raise Refuse(f"{p} cannot be read ({e}); move it aside and run reconcile")
    if not isinstance(data, dict) or not isinstance(data.get("reservations"), list):
        raise Refuse(f"{p} has an unexpected shape; move it aside and run reconcile")
    data.setdefault("logs", [])
    return data


def save_res(data: dict) -> None:
    write_atomic(res_path(), json.dumps(data, indent=2, sort_keys=True) + "\n")


def register_log(data: dict, log: str) -> bool:
    if log not in data["logs"]:
        data["logs"].append(log)
        return True
    return False


def sync_file(data: dict, log: str, st: dict) -> bool:
    """Make the reservations of one run log match its fold. Returns whether `data` changed."""
    changed = register_log(data, log)
    run = (st["run"] or {}).get("run")
    by_id = {r["id"]: r for r in data["reservations"]}
    for rid, r in st["res"].items():
        task = st["tasks"].get(r["task"])
        is_open = r["open"] and task is not None and task["state"] not in TERMINAL
        if is_open:
            want = {"id": rid, "run": run, "task": r["task"], "role": r["role"],
                    "attempt": r["attempt"], "need": r["need"], "workspace": r["workspace"],
                    "state": r["state"], "session": r["session"], "at": r["at"], "log": log}
            if by_id.get(rid) != want:
                data["reservations"] = [x for x in data["reservations"] if x["id"] != rid] + [want]
                changed = True
        elif rid in by_id:
            data["reservations"] = [x for x in data["reservations"] if x["id"] != rid]
            changed = True
    known = set(st["res"])
    stray = [x for x in data["reservations"] if x.get("log") == log and x["id"] not in known]
    if stray:
        data["reservations"] = [x for x in data["reservations"] if x not in stray]
        changed = True
    return changed


def load_live(arg: Optional[str]) -> Optional[List[dict]]:
    """The live sessions as [{name, dir}], or None when nobody can say (reconcile by TTL only)."""
    if arg:
        try:
            text = sys.stdin.read() if arg == "-" else open(arg).read()
            data = json.loads(text)
        except (OSError, ValueError) as e:
            raise Usage(f"--live-sessions: {e}")
    else:
        cmd = os.environ.get("PD_FLEET_PODBAY", "podbay-dev")
        if not cmd or not shutil.which(cmd):
            warn(f"{cmd or 'podbay-dev'} not found and no --live-sessions: reconcile by TTL only")
            return None
        try:
            r = subprocess.run([cmd, "ls"], capture_output=True, text=True, timeout=20)
            data = json.loads(r.stdout) if r.returncode == 0 else None
        except (OSError, subprocess.TimeoutExpired, ValueError):
            data = None
        if data is None:
            warn(f"`{cmd} ls` failed or printed no JSON: reconcile by TTL only")
            return None
    if not isinstance(data, list):
        raise Usage("the live session list must be a JSON array of {name, dir}")
    return [x for x in data if isinstance(x, dict)]


def norm_dir(p: Any) -> Optional[str]:
    return os.path.realpath(p) if isinstance(p, str) and p else None


def reconcile_locked(live_arg: Optional[str], extra_logs: List[str]) -> dict:
    """Host lock held, no run lock held. The run logs are the truth (R3); then liveness (R4)."""
    data = load_res()
    logs = list(dict.fromkeys(list(data["logs"]) + [r.get("log") for r in data["reservations"]
                                                     if r.get("log")] + list(extra_logs)))
    summary = {"recreated": [], "dropped": [], "kept": [], "mode": "sessions", "skipped_logs": []}
    before = {r["id"] for r in data["reservations"]}
    folds: Dict[str, dict] = {}
    for lg in logs:
        if not os.path.exists(lg):
            data["reservations"] = [x for x in data["reservations"] if x.get("log") != lg]
            if lg in data["logs"]:
                data["logs"].remove(lg)
            continue
        try:
            st = fold(read_events(lg))
        except Corrupt as e:
            warn(f"reconcile skips a corrupt run log: {e}")
            summary["skipped_logs"].append(lg)
            continue
        folds[lg] = st
        sync_file(data, lg, st)
    after = {r["id"] for r in data["reservations"]}
    summary["recreated"] = sorted(after - before)
    for rid in sorted(before - after):
        summary["dropped"].append({"reservation": rid, "reason": "closed_in_log"})
    live = load_live(live_arg)
    if live is None:
        summary["mode"] = "ttl_only"
    names = {x.get("name") for x in live or []}
    dirs = {norm_dir(x.get("dir")) for x in live or []} - {None}
    ttl = start_ttl()
    t_now = now()
    drops: Dict[str, List[Tuple[str, str]]] = {}
    for r in list(data["reservations"]):
        reason = None
        if r.get("state") == "live":
            if live is not None and r.get("session") not in names:
                reason = "session_gone"
        else:
            try:
                age = (t_now - parse_iso(r.get("at", ""))).total_seconds()
            except ValueError:
                age = ttl + 1
            if age > ttl and not (live is not None and norm_dir(r.get("workspace")) in dirs):
                reason = "start_ttl"
        if reason:
            drops.setdefault(r.get("log", ""), []).append((r["id"], reason))
            summary["dropped"].append({"reservation": r["id"], "reason": reason,
                                       "task": r.get("task"), "run": r.get("run")})
        else:
            summary["kept"].append(r["id"])
    for lg, items in drops.items():
        ids = {i for i, _ in items}
        if lg and os.path.exists(lg):
            with run_lock(lg):
                st = fold(read_events(lg))
                evs = [("reservation_dropped", st["res"][i]["task"], {"reservation": i, "reason": why})
                       for i, why in items if i in st["res"] and st["res"][i]["open"]]
                append_events(lg, st["last_seq"], evs)
        data["reservations"] = [x for x in data["reservations"] if x["id"] not in ids]
    save_res(data)
    return summary


# --- evidence files -------------------------------------------------------------------------------

def load_doc(path: str) -> Any:
    try:
        with open(path) as f:
            text = f.read()
    except OSError as e:
        raise Refuse(f"cannot read {path}: {e}")
    i = min([p for p in (text.find("{"), text.find("[")) if p >= 0] or [-1])
    if i < 0:
        raise Refuse(f"{path} holds no JSON")
    try:
        doc, _ = json.JSONDecoder().raw_decode(text[i:])
    except ValueError as e:
        raise Refuse(f"{path} is not valid JSON: {e}")
    return doc


def head_problem(value: Any, head: Optional[str]) -> Optional[str]:
    if not head:
        return "the task has no head yet (report or head --sha)"
    if not isinstance(value, str) or value.lower() != head:
        return f"head {str(value)[:64]!r} is not the task head {head[:12]}"
    return None


def open_severe(findings: Any) -> int:
    if not isinstance(findings, list):
        return -1
    return sum(1 for f in findings if isinstance(f, dict) and f.get("status") == "open"
               and f.get("severity") in ("critical", "high"))


def ci_problems(doc: Any) -> List[str]:
    if not isinstance(doc, list) or not doc:
        return ["the CI check list is empty or not a list"]
    alias = {"success": "pass", "failure": "fail", "error": "fail", "cancelled": "cancel",
             "pending": "pending", "in_progress": "pending", "queued": "pending",
             "skipped": "skipping", "neutral": "skipping"}
    counts: Dict[str, int] = {}
    for c in doc:
        b = c.get("bucket") if isinstance(c, dict) else None
        if not b and isinstance(c, dict):
            b = alias.get(str(c.get("state", "")).lower(), "fail")
        b = b if b in ("pass", "fail", "pending", "skipping", "cancel") else "fail"
        counts[b] = counts.get(b, 0) + 1
    probs = []
    if counts.get("fail") or counts.get("cancel"):
        probs.append(f"{counts.get('fail', 0) + counts.get('cancel', 0)} check(s) failed or cancelled")
    if counts.get("pending"):
        probs.append(f"{counts['pending']} check(s) pending")
    if not counts.get("pass") and not probs:
        probs.append("every check was skipped")
    return probs


def check_file(eid: str, path: str, t: dict, st: dict, advisor_seq: Optional[int]) -> List[str]:
    head = t["head"]
    if eid == "design_review":
        probs = [] if os.path.isfile(path) else [f"{path} does not exist"]
        if advisor_seq is None:
            probs.append("design_review needs --advisor-seq (the seq of the advisor's admitted event)")
        else:
            evs = [e for e in st["events"] if e["seq"] == advisor_seq]
            if not evs or evs[0]["task"] != t["id"] or evs[0]["type"] != "admitted" \
                    or evs[0]["data"].get("role") != "advisor":
                probs.append(f"event {advisor_seq} is not an advisor admitted for task {t['id']}")
        return probs
    doc = load_doc(path)
    probs: List[str] = []
    if eid == "ci":
        return ci_problems(doc)
    if not isinstance(doc, dict):
        return [f"{path} is not a JSON object"]
    if eid == "receipt":
        if doc.get("verdict") != "pass":
            probs.append(f"verdict is {doc.get('verdict')!r}, not pass")
        intent = doc.get("intent")
        if not isinstance(intent, dict) or intent.get("verdict") != "match":
            probs.append("intent.verdict is not match")
        if doc.get("ticket") is not None and str(doc.get("ticket")) != t["id"]:
            probs.append(f"ticket {doc.get('ticket')!r} is not task {t['id']}")
    elif eid in ("fleet_check", "gate"):
        mm = doc.get("mismatches")
        if not is_int(mm) or mm != 0:
            probs.append(f"mismatches is {mm!r}, not 0")
        checks = doc.get("checks")
        if not isinstance(checks, list):
            probs.append("checks is not a list")
        elif any(isinstance(c, dict) and c.get("result") == "mismatch" for c in checks):
            probs.append("a check is a mismatch")
    elif eid == "security":
        sec = doc.get("findings")
        if sec is None and isinstance(doc.get("security"), dict):
            sec = doc["security"].get("findings")
        n = open_severe(sec)
        if n < 0:
            probs.append("findings is not a list")
        elif n:
            probs.append(f"{n} open critical or high finding(s)")
    hp = head_problem(doc.get("head"), head)
    if hp:
        probs.append(hp)
    return probs


def gate(t: dict, st: dict) -> Tuple[List[str], List[str]]:
    """(missing ids, problems) for the done gate of task t."""
    missing: List[str] = []
    probs: List[str] = []
    for eid in required_evidence(t["card"], st["run"] or {}):
        if eid == "pr":
            if not any(e.get("kind") == "pr_opened" for e in t["effects"]):
                missing.append("pr")
            continue
        e = t["evidence"].get(eid)
        if e is None:
            missing.append(eid)
            continue
        if not e.get("ok"):
            probs.append(f"{eid}: not ok ({e.get('detail')})")
            continue
        if eid not in UNBOUND_IDS and (e.get("head") or None) != (t["head"] or None):
            probs.append(f"{eid}: recorded for head {str(e.get('head'))[:12]}, the task head is "
                         f"{str(t['head'])[:12]}: record it again")
        ref = e.get("ref")
        if ref and e.get("sha256"):
            sha = file_sha(ref)
            if sha is None:
                probs.append(f"{eid}: {ref} does not exist any more")
            elif sha != e["sha256"]:
                probs.append(f"{eid}: {ref} changed since it was recorded: record it again")
    return missing, probs


# --- command plumbing -----------------------------------------------------------------------------

def emit(a: argparse.Namespace, obj: dict, text: str) -> None:
    if getattr(a, "json", False):
        print(json.dumps(obj, sort_keys=True))
    else:
        print(text)


def run_log(a: argparse.Namespace, must_exist: bool = True) -> str:
    if not ID_RE.match(a.run):
        raise Usage("--run must be letters, digits, dot, dash or underscore")
    lg = log_path(a.run, getattr(a, "checkout", None))
    if must_exist and not os.path.exists(lg):
        raise Refuse(f"no run log for run {a.run} at {lg}: run init first")
    return lg


def task_of(st: dict, tid: str) -> dict:
    t = st["tasks"].get(tid)
    if t is None:
        raise Refuse(f"task {tid} has no card in this run")
    return t


def need_state(t: dict, allowed: Tuple[str, ...], what: str) -> None:
    if t["state"] not in allowed:
        raise Refuse(f"{what}: task {t['id']} is {t['state']}, needs {' or '.join(allowed)}")


def mutate(a: argparse.Namespace, build, reconcile_first: bool = False,
           live_arg: Optional[str] = None):
    """Host lock, then run lock: fold, build the events, append, then sync the reservations.
    `build(st)` returns (items, result) and may raise Refuse. Returns (result, new fold, events)."""
    lg = run_log(a)
    key = getattr(a, "key", None)
    if key is not None and not KEY_RE.match(key):
        raise Usage("--key has characters that are not allowed")
    with host_lock():
        if reconcile_first:
            reconcile_locked(live_arg, [lg])
        with run_lock(lg):
            st = fold(read_events(lg))
            if key and key in st["keys"]:
                return None, st, []
            items, result = build(st)
            evs = append_events(lg, st["last_seq"], items, key)
            for ev in evs:
                apply_event(st, ev)
            if os.environ.get("PD_FLEET_TEST_CRASH") == "after_append":
                os._exit(9)
            data = load_res()
            if sync_file(data, lg, st):
                save_res(data)
    return result, st, evs


def already(a: argparse.Namespace) -> int:
    emit(a, {"already_recorded": True, "key": a.key}, f"{PROG}: already recorded (key {a.key})")
    return 0


# --- commands -------------------------------------------------------------------------------------

def cmd_init(a: argparse.Namespace) -> int:
    lg = run_log(a, must_exist=False)
    if os.path.exists(lg):
        if a.resume:
            return cmd_status(a)
        raise Refuse(f"run {a.run} exists at {lg} (use --resume to see its status)")
    if not a.repo.strip() or not a.base.strip():
        raise Usage("--repo and --base must not be empty")
    if not 1 <= a.max_parallel <= 50:
        raise Usage("--max-parallel must be from 1 to 50")
    checkout = os.path.abspath(a.checkout or os.getcwd())
    data = {"run": a.run, "repo": a.repo, "base": a.base, "mode": a.mode,
            "max_parallel": a.max_parallel, "checkout": checkout, "log": lg}
    with host_lock():
        with run_lock(lg):
            if os.path.exists(lg) and read_events(lg):
                raise Refuse(f"run {a.run} exists at {lg}")
            append_events(lg, 0, [("run_started", None, data)])
        res = load_res()
        if register_log(res, lg):
            save_res(res)
    emit(a, {"run": a.run, "log": lg}, f"{PROG}: run {a.run} started, log {lg}")
    return 0


def cmd_card_add(a: argparse.Namespace) -> int:
    try:
        text = sys.stdin.read() if a.file == "-" else open(a.file).read()
        card = json.loads(text)
    except (OSError, ValueError) as e:
        raise Refuse(f"cannot read the card {a.file}: {e}")

    def build(st):
        c = validate_card(card, st)
        unknown = [d for d in c["deps"] if d not in st["tasks"]]
        return [("card", c["task"], {"card": c})], {"task": c["task"], "unknown_deps": unknown}

    res, st, _ = mutate(a, build)
    if res is None:
        return already(a)
    note = f" (deps not in the run yet: {', '.join(res['unknown_deps'])})" if res["unknown_deps"] else ""
    emit(a, res, f"{PROG}: card {res['task']} added, ready{note}")
    return 0


def parse_need_arg(a: argparse.Namespace, default_profile: Optional[str]) -> dict:
    if getattr(a, "need", None) and getattr(a, "profile", None):
        raise Usage("give --profile or --need, not both")
    if getattr(a, "need", None):
        obj: Dict[str, Any] = {}
        for part in a.need.split(","):
            k, sep, v = part.partition("=")
            if not sep:
                raise Usage(f"--need: {part!r} is not key=value")
            try:
                obj[k.strip()] = float(v) if k.strip() == "cpu" else int(v)
            except ValueError:
                raise Usage(f"--need: {part!r} is not a number")
        try:
            return parse_need_obj(obj, "--need")
        except Refuse as e:
            raise Usage(str(e))
    prof = getattr(a, "profile", None) or default_profile or "worker"
    if prof not in PROFILES:
        raise Usage(f"unknown profile {prof} (known: {', '.join(PROFILES)})")
    return dict(PROFILES[prof])


def run_slots(st: dict) -> Tuple[int, int]:
    used = sum(1 for r in st["res"].values() if r["open"] and r["role"] == "worker"
               and st["tasks"].get(r["task"], {}).get("state") not in TERMINAL)
    return used, int((st["run"] or {}).get("max_parallel", 3))


def cmd_preflight(a: argparse.Namespace) -> int:
    need = parse_need_arg(a, None)
    path = a.path or os.getcwd()
    data = load_res()
    used = mp = None
    if a.run:
        st = fold(read_events(run_log(a)))
        used, mp = run_slots(st)
    h = measure_host(path, (need.get("gpu_mb") or 0) > 0)
    dec = decide(need, h, data["reservations"], "worker", used, mp)
    emit(a, dec, f"{PROG}: preflight {dec['decision']}: {dec['reason']}; available "
         + ", ".join(f"{k} {v}" for k, v in dec["available"].items()))
    return 0


def cmd_admit(a: argparse.Namespace) -> int:
    if a.effort and a.effort not in EFFORTS:
        raise Usage(f"--effort must be one of {', '.join(EFFORTS)}")

    def build(st):
        t = task_of(st, a.task)
        arole = attempt_role(t)
        starts = False
        resume = False
        if a.role == arole:
            if t["state"] in ("ready", "queued"):
                blocked = [d for d in t["card"]["deps"]
                           if st["tasks"].get(d, {}).get("state") != "done"]
                if blocked:
                    raise Refuse(f"admit: task {t['id']} waits for deps {', '.join(blocked)}")
                starts = True
                attempt = t["attempts"] + 1
                if attempt > t["max_attempts"]:
                    raise Refuse(f"admit: task {t['id']} used {t['attempts']} of "
                                 f"{t['max_attempts']} attempts")
            elif t["state"] in ("running", "verifying"):
                attempt = t["attempts"]
                resume = True
            else:
                need_state(t, ("ready", "queued", "running", "verifying"), "admit")
        else:
            need_state(t, ("running", "verifying"), f"admit --role {a.role}")
            attempt = t["attempts"]
        mine = [r for r in open_res(st, t["id"], a.role) if r["attempt"] == attempt]
        if mine and not starts:
            r = mine[0]
            return [], {"decision": "admit", "reservation": r["id"], "existing": True,
                        "attempt": attempt, "role": a.role, "model": r["model"],
                        "effort": r["effort"]}
        plan = plan_for(t, attempt, a.role)
        model, effort = plan["model"], plan["effort"]
        if a.model:
            check_model_override(t, a.role, a.model)
            model = a.model
        if a.effort:
            effort = a.effort
        default_prof = None
        if a.role == arole and "profile" in t["card"]["needs"]:
            default_prof = t["card"]["needs"]["profile"]
        if a.role == arole and not a.need and not a.profile and "profile" not in t["card"]["needs"]:
            need = parse_need_obj(t["card"]["needs"], "card")
        else:
            need = parse_need_arg(a, default_prof or a.role)
        used, mp = run_slots(st)
        path = a.workspace if a.workspace and os.path.isdir(a.workspace) else \
            (st["run"] or {}).get("checkout") or os.getcwd()
        h = measure_host(path, (need.get("gpu_mb") or 0) > 0)
        dec = decide(need, h, load_res()["reservations"], a.role, used, mp)
        base = {"role": a.role, "need": need, "limiting": dec["limiting"],
                "available": dec["available"], "measurements": h, "reason": dec["reason"]}
        if dec["decision"] == "admit":
            rid = "rsv-" + secrets.token_hex(6)
            data = dict(base, reservation=rid, attempt=attempt, starts_attempt=starts,
                        resume=resume, model=model, effort=effort, plan=plan,
                        workspace=os.path.abspath(a.workspace) if a.workspace else None,
                        log=run_log(a))
            if starts:
                data["to"] = "running"
            return [("admitted", t["id"], data)], dict(data, decision="admit")
        if dec["decision"] == "queue":
            data = dict(base)
            if a.role == arole and t["state"] in ("ready", "queued"):
                data["to"] = "queued"
            return [("queued", t["id"], data)], dict(data, decision="queue")
        data = dict(base, gap=dec["gap"])
        if a.role == arole and t["state"] in ("ready", "queued"):
            data["to"] = "needs_you"
            data["ask"] = {"question": f"task {t['id']} can never fit this host: {dec['reason']} "
                                       f"(gap {dec['gap']})",
                           "action": "lower the card's needs, free the host, or close the task",
                           "deadline": parse_deadline(DEFAULT_DEADLINE), "reason": "infeasible",
                           "from": t["state"]}
        return [("infeasible", t["id"], data)], dict(data, decision="infeasible")

    res, st, _ = mutate(a, build, reconcile_first=True, live_arg=a.live_sessions)
    if res is None:
        return already(a)
    if res["decision"] == "admit":
        what = "existing reservation" if res.get("existing") else "admitted"
        emit(a, res, f"{PROG}: {what} {res['reservation']} for {a.task} ({a.role}, attempt "
             f"{res['attempt']}, {res['model']}/{res['effort']})")
        return 0
    emit(a, res, f"{PROG}: {res['decision']} {a.task} ({a.role}): {res['reason']}")
    warn(f"{res['decision']}: {res['reason']}")
    return 1


def res_of(st: dict, rid: str) -> dict:
    r = st["res"].get(rid)
    if r is None:
        raise Refuse(f"reservation {rid} is not in run {(st['run'] or {}).get('run')}")
    return r


def cmd_started(a: argparse.Namespace) -> int:
    if not a.session.strip():
        raise Usage("--session must not be empty")

    def build(st):
        r = res_of(st, a.reservation)
        if not r["open"]:
            raise Refuse(f"reservation {a.reservation} is closed ({r['end']})")
        if r["state"] == "live":
            raise Refuse(f"reservation {a.reservation} is live already (session {r['session']})")
        return [("started", r["task"], {"reservation": r["id"], "session": a.session})], r

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, {"reservation": a.reservation, "session": a.session},
         f"{PROG}: {a.reservation} live in session {a.session}")
    return 0


def cmd_start_failed(a: argparse.Namespace) -> int:
    def build(st):
        r = res_of(st, a.reservation)
        if not r["open"]:
            raise Refuse(f"reservation {a.reservation} is closed ({r['end']})")
        if r["state"] == "live":
            raise Refuse(f"reservation {a.reservation} is live: use release")
        t = st["tasks"][r["task"]]
        data = {"reservation": r["id"], "reason": a.reason}
        # The attempt was never worked on: give it back and return the task to ready.
        started_attempt = [e for e in st["events"] if e["type"] == "admitted"
                           and e["data"].get("reservation") == r["id"]
                           and e["data"].get("starts_attempt")]
        if started_attempt and t["state"] == "running" and r["attempt"] == t["attempts"]:
            data["to"] = "ready"
            data["attempts"] = t["attempts"] - 1
        return [("start_failed", t["id"], data)], data

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.reservation} released (start failed)"
         + ("; task back to ready, attempt not consumed" if res.get("to") else ""))
    return 0


def cmd_release(a: argparse.Namespace) -> int:
    def build(st):
        r = res_of(st, a.reservation)
        if not r["open"]:
            return [], {"reservation": r["id"], "already": True, "end": r["end"]}
        return [("released", r["task"], {"reservation": r["id"], "reason": a.reason or "session ended"})], \
            {"reservation": r["id"]}

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.reservation} " + ("was released already" if res.get("already")
                                                 else "released"))
    return 0


def fail_items(t: dict, code: str, summary: str, ref: Optional[str], deadline: str,
               source: str = "fail") -> List[Tuple[str, Optional[str], dict]]:
    attempt = t["attempts"]
    used = t["models"].get(str(attempt), {})
    data = {"code": code, "summary": summary, "ref": os.path.abspath(ref) if ref else None,
            "attempt": attempt, "role": attempt_role(t), "model": used.get("model"),
            "effort": used.get("effort"), "source": source}
    probe = dict(t, failures=t["failures"] + [data])
    if attempt >= t["max_attempts"]:
        data["to"] = "needs_you"
        data["ask"] = {"question": f"task {t['id']} used {attempt} of {t['max_attempts']} attempts; "
                                   f"last failure {code}: {summary}",
                       "action": "unblock with an answer (and --extra-attempts), or close",
                       "deadline": deadline, "reason": "budget", "from": t["state"]}
    else:
        data["to"] = "ready"
        data["next_plan"] = plan_for(probe, attempt + 1)
    return [("failed", t["id"], data)]


def cmd_fail(a: argparse.Namespace) -> int:
    deadline = parse_deadline(a.deadline or DEFAULT_DEADLINE)

    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("running", "verifying"), "fail")
        items = fail_items(t, a.code, a.summary, a.evidence_ref, deadline)
        return items, items[0][2]

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} failed ({a.code}), now {res['to']}")
    return 0


def cmd_report(a: argparse.Namespace) -> int:
    doc = load_doc(a.ref)
    if not isinstance(doc, dict) or doc.get("v") != 2:
        raise Refuse(f"{a.ref} is not a v2 worker report")
    status = doc.get("status")
    if status not in ("done", "failed", "blocked", "needs_owner"):
        raise Refuse(f"report status {status!r} is not done, failed, blocked or needs_owner")
    if doc.get("ticket") is not None and str(doc["ticket"]) != a.task:
        raise Refuse(f"the report is for ticket {doc['ticket']!r}, not {a.task}")
    head = doc.get("head")
    if head is not None:
        if not isinstance(head, str) or not SHA_RE.match(head.lower()):
            raise Refuse("report head is not a full commit id")
        head = head.lower()
    if status == "done" and not head:
        raise Refuse("a done report needs a head")
    deadline = parse_deadline(a.deadline or DEFAULT_DEADLINE)
    ref = os.path.abspath(a.ref)
    err = doc.get("error") if isinstance(doc.get("error"), dict) else {}

    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("running",), "report")
        base = {"ref": ref, "sha256": file_sha(ref), "status": status, "head": head,
                "budget_used_min": doc.get("budget_used_min"),
                "not_verified": doc.get("not_verified"), "next": doc.get("next")}
        if status == "done":
            return [("reported", t["id"], dict(base, to="verifying"))], dict(base, to="verifying")
        items: List[Tuple[str, Optional[str], dict]] = [("reported", t["id"], base)]
        if status == "needs_owner":
            q = str(err.get("message") or "the worker needs the owner (see the report)")
            d = {"question": q, "action": f"answer the worker; report {ref}",
                 "ask": {"question": q, "action": f"answer the worker; report {ref}",
                         "deadline": deadline, "reason": "asked", "from": t["state"]},
                 "to": "needs_you"}
            items.append(("asked", t["id"], d))
            return items, d
        code = err.get("code") if err.get("code") in CODES else ("BLOCKED" if status == "blocked"
                                                                 else "OTHER")
        f = fail_items(t, code, str(err.get("message") or status), ref, deadline, source="report")
        return items + f, f[0][2]

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: report {status} for {a.task}, now {res['to']}")
    return 0


def cmd_findings(a: argparse.Namespace) -> int:
    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("verifying",), "findings")
        d = {"summary": a.summary, "ref": os.path.abspath(a.ref) if a.ref else None,
             "fix_cycle": t["fix_cycles"] + 1, "to": "running"}
        return [("findings", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} back to running (fix cycle {res['fix_cycle']}, no attempt used)")
    return 0


def cmd_evidence(a: argparse.Namespace) -> int:
    if not EVID_RE.match(a.id):
        raise Usage("--id must match ^[a-z][a-z0-9_]{0,31}$")
    if bool(a.ref) == bool(a.run_cmd):
        raise Usage("give --ref FILE or --run-cmd -- CMD...")
    if a.run_cmd and not a.cmd:
        raise Usage("--run-cmd needs the command after --")
    lg = run_log(a)
    if a.key is not None and not KEY_RE.match(a.key):
        raise Usage("--key has characters that are not allowed")
    st0 = fold(read_events(lg))
    if a.key and a.key in st0["keys"]:
        return already(a)
    t0 = task_of(st0, a.task)
    req = required_evidence(t0["card"], st0["run"] or {})
    if a.id == "pr":
        raise Refuse("pr is recorded with `effect --kind pr_opened`, not as evidence")
    if a.id not in req:
        raise Refuse(f"evidence id {a.id} is not required for task {a.task} (required: {', '.join(req)})")
    if a.id in PARSED_IDS and not a.ref:
        raise Refuse(f"{a.id} is read from a file: give --ref")
    if a.id not in PARSED_IDS and not a.run_cmd:
        raise Refuse(f"{a.id} is checked by running a command: give --run-cmd -- CMD...")
    run_out = None
    if a.run_cmd:
        cwd = a.cwd or (st0["run"] or {}).get("checkout") or os.getcwd()
        try:
            r = subprocess.run(a.cmd, cwd=cwd, capture_output=True, text=True, timeout=a.timeout)
            rc, out = r.returncode, (r.stdout or "") + (r.stderr or "")
        except FileNotFoundError:
            rc, out = 127, f"command not found: {a.cmd[0]}\n"
        except subprocess.TimeoutExpired as e:
            rc, out = 124, f"timed out after {a.timeout} s\n{e.stdout or ''}"
        tail = "\n".join(out.splitlines()[-OUTPUT_TAIL:]) + "\n"
        name = f"{a.task}.{a.id}.{iso(now()).replace(':', '')}.{secrets.token_hex(3)}.log"
        logf = os.path.join(os.path.dirname(lg), "evidence", name)
        write_atomic(logf, f"$ {' '.join(a.cmd)}\n(cwd {cwd}, exit {rc})\n" + tail)
        run_out = {"cmd": a.cmd, "cwd": cwd, "exit_code": rc, "log": logf}

    def build(st):
        t = task_of(st, a.task)
        if t["state"] in TERMINAL:
            raise Refuse(f"evidence: task {t['id']} is {t['state']}")
        d: Dict[str, Any] = {"id": a.id, "head": t["head"]}
        if run_out:
            d.update(run_out, ok=run_out["exit_code"] == 0,
                     detail=f"exit {run_out['exit_code']}")
        else:
            ref = os.path.abspath(a.ref)
            if not os.path.isfile(ref):
                raise Refuse(f"--ref {ref} does not exist")
            probs = check_file(a.id, ref, t, st, a.advisor_seq)
            d.update(ref=ref, sha256=file_sha(ref), ok=not probs,
                     detail="; ".join(probs) if probs else "ok")
            if a.advisor_seq is not None:
                d["advisor_seq"] = a.advisor_seq
        return [("evidence", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: evidence {a.id} for {a.task}: " + ("ok" if res["ok"] else
                                                               f"NOT OK: {res['detail']}"))
    if not res["ok"]:
        warn(f"evidence {a.id} is not ok: {res['detail']}")
        return 1
    return 0


def cmd_effect(a: argparse.Namespace) -> int:
    if not EFFECT_RE.match(a.kind):
        raise Usage("--kind must match ^[a-z][a-z0-9_]{0,31}$ (e.g. pr_opened, pushed, merged)")

    def build(st):
        t = task_of(st, a.task)
        d = {"kind": a.kind, "ref": a.ref}
        return [("effect", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: effect {a.kind} recorded for {a.task}: {a.ref}")
    return 0


def cmd_head(a: argparse.Namespace) -> int:
    sha = a.sha.lower()
    if not SHA_RE.match(sha):
        raise Usage("--sha must be a full 40 or 64 hex commit id")

    def build(st):
        t = task_of(st, a.task)
        if t["state"] in TERMINAL:
            raise Refuse(f"head: task {t['id']} is {t['state']}")
        return [("head", t["id"], {"sha": sha, "previous": t["head"]})], {"sha": sha}

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} head {sha[:12]} (evidence of an earlier head no longer counts)")
    return 0


def cmd_ask(a: argparse.Namespace) -> int:
    deadline = parse_deadline(a.deadline)

    def build(st):
        t = task_of(st, a.task)
        if t["state"] in TERMINAL or t["state"] == "needs_you":
            raise Refuse(f"ask: task {t['id']} is {t['state']}")
        ask = {"question": a.question, "action": a.action, "deadline": deadline,
               "reason": "asked", "from": t["state"]}
        d = {"question": a.question, "action": a.action, "ask": ask, "to": "needs_you"}
        return [("asked", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} needs you; dead-letters at {deadline}")
    return 0


def cmd_unblock(a: argparse.Namespace) -> int:
    if a.extra_attempts is not None and not 0 <= a.extra_attempts <= 10:
        raise Usage("--extra-attempts must be from 0 to 10")

    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("needs_you",), "unblock")
        ask = t["ask"] or {}
        exhausted = t["attempts"] >= t["max_attempts"]
        extra = a.extra_attempts if a.extra_attempts is not None else (1 if exhausted else 0)
        to = "ready"
        if ask.get("reason") == "asked" and ask.get("from") in ("running", "verifying"):
            to = ask["from"]
        d = {"answer": a.answer, "extra_attempts": extra,
             "max_attempts": t["max_attempts"] + extra, "to": to}
        return [("unblocked", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} unblocked, now {res['to']} "
         f"(attempt budget {res['max_attempts']})")
    return 0


def cmd_close(a: argparse.Namespace) -> int:
    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("needs_you",), "close")
        d = {"reason": a.reason, "to": "dead_letter"}
        return [("closed", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} dead-lettered; its card and history stay in the log")
    return 0


def cmd_skip(a: argparse.Namespace) -> int:
    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("ready", "queued"), "skip")
        dead = [d for d in t["card"]["deps"]
                if st["tasks"].get(d, {}).get("state") in ("dead_letter", "skipped")]
        if not dead:
            raise Refuse(f"skip: no dependency of {t['id']} is dead-lettered or skipped")
        d = {"reason": a.reason or f"dependency {', '.join(dead)} ended", "deps": dead,
             "to": "skipped"}
        return [("skipped", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} skipped ({res['reason']})")
    return 0


def cmd_done(a: argparse.Namespace) -> int:
    def build(st):
        t = task_of(st, a.task)
        need_state(t, ("verifying",), "done")
        missing, probs = gate(t, st)
        if missing or probs:
            raise Refuse("done gate not met: " + "; ".join(
                ([f"missing {', '.join(missing)}"] if missing else []) + probs))
        d = {"head": t["head"], "to": "done"}
        return [("done", t["id"], d)], d

    res, _, _ = mutate(a, build)
    if res is None:
        return already(a)
    emit(a, res, f"{PROG}: {a.task} done")
    return 0


# --- next / status / log --------------------------------------------------------------------------

RANK = {"verify": 1, "stuck": 1, "ask_owner": 2, "admit": 3, "retry_brief": 3, "wait_capacity": 4,
        "session_lost": 5, "check_overdue": 5, "start_session": 5, "await_report": 6,
        "blocked_by_deps": 7, "skip": 7}


def task_action(t: dict, st: dict, t_now: datetime.datetime, host_for_queue) -> dict:
    card, s = t["card"], t["state"]
    act: Dict[str, Any] = {"task": t["id"], "state": s, "attempts": t["attempts"],
                           "max_attempts": t["max_attempts"]}
    if t["effects"]:
        act["effects"] = [{"kind": e["kind"], "ref": e["ref"]} for e in t["effects"]]
    if s == "needs_you":
        ask = t["ask"] or {}
        act.update(action="ask_owner", question=ask.get("question"), owner_action=ask.get("action"),
                   deadline=ask.get("deadline"), reason=ask.get("reason"),
                   note=f"dead-letters at {ask.get('deadline')}")
        try:
            act["deadline_soon"] = (parse_iso(ask["deadline"]) - t_now).total_seconds() <= 86400
        except (KeyError, TypeError, ValueError):
            act["deadline_soon"] = False
        return act
    if s == "verifying":
        missing, probs = gate(t, st)
        if t["fix_cycles"] >= 3:
            act.update(action="stuck", fix_cycles=t["fix_cycles"],
                       note="3 fix cycles: climb the stuck.md ladder")
            return act
        act.update(action="verify", missing=missing, problems=probs, head=t["head"],
                   ready_for_done=not missing and not probs)
        return act
    arole = attempt_role(t)
    if s == "running":
        mine = [r for r in st["res"].values() if r["task"] == t["id"] and r["role"] == arole
                and r["attempt"] == t["attempts"]]
        open_mine = [r for r in mine if r["open"]]
        if t["fix_cycles"] >= 3:
            act.update(action="stuck", fix_cycles=t["fix_cycles"],
                       note="3 fix cycles: climb the stuck.md ladder")
        elif not open_mine:
            last = mine[-1] if mine else None
            act.update(action="session_lost", reservation=last and last["id"],
                       why=last and last["end"],
                       options=[f"admit --task {t['id']} --role {arole} (resume the attempt)",
                                f"fail --task {t['id']} --code NO_RESPONSE"])
        else:
            r = open_mine[-1]
            started = parse_iso(t["attempt_at"]) if t["attempt_at"] else t_now
            over = (t_now - started).total_seconds() / 60 > t["budget_min"]
            if over:
                act.update(action="check_overdue", reservation=r["id"], session=r["session"],
                           budget_min=t["budget_min"], since=t["attempt_at"],
                           note="ask the session for status, or fail --code BUDGET")
            elif r["state"] == "starting":
                act.update(action="start_session", reservation=r["id"], model=r["model"],
                           effort=r["effort"], workspace=r["workspace"],
                           fleet_settings=fs_flags(arole, r["model"], r["effort"],
                                                   card.get("depth", "S")))
            else:
                act.update(action="await_report", reservation=r["id"], session=r["session"])
        return act
    deps = card.get("deps", [])
    dead = [d for d in deps if st["tasks"].get(d, {}).get("state") in ("dead_letter", "skipped")]
    if dead:
        act.update(action="skip", deps=dead)
        return act
    waiting = [d for d in deps if st["tasks"].get(d, {}).get("state") != "done"]
    if waiting:
        act.update(action="blocked_by_deps", deps=waiting)
        return act
    plan = plan_for(t)
    if s == "queued":
        q = t["queue"] or {}
        act.update(action="wait_capacity", limiting=q.get("limiting"), need=q.get("need"),
                   available=q.get("available"), plan=plan)
        dec = host_for_queue(t)
        if dec is not None:
            act["would_admit_now"] = dec["decision"] == "admit"
            act["recheck"] = dec["reason"]
        return act
    if t["failures"]:
        f = t["failures"][-1]
        act.update(action="retry_brief", code=f.get("code"), summary=f.get("summary"),
                   ref=f.get("ref"), plan=plan)
        return act
    act.update(action="admit", plan=plan)
    return act


def cmd_next(a: argparse.Namespace) -> int:
    lg = run_log(a)
    t_now = now()
    with host_lock():
        if not a.no_reconcile:
            reconcile_locked(a.live_sessions, [lg])
        with run_lock(lg):
            st = fold(read_events(lg))
            items = []
            for t in st["tasks"].values():
                if t["state"] == "needs_you" and t["ask"] and t["ask"].get("deadline"):
                    try:
                        due = parse_iso(t["ask"]["deadline"]) <= t_now
                    except ValueError:
                        due = False
                    if due:
                        items.append(("expired", t["id"], {"reason": "deadline_expired",
                                                           "deadline": t["ask"]["deadline"],
                                                           "to": "dead_letter"}))
            for ev in append_events(lg, st["last_seq"], items):
                apply_event(st, ev)
            data = load_res()
            if sync_file(data, lg, st):
                save_res(data)
        reservations = data["reservations"]
    used, mp = run_slots(st)
    hosts: Dict[bool, dict] = {}

    def host_for_queue(t):
        try:
            need = parse_need_obj(t["card"]["needs"], "card")
            gpu = (need.get("gpu_mb") or 0) > 0
            if gpu not in hosts:
                hosts[gpu] = measure_host((st["run"] or {}).get("checkout") or os.getcwd(), gpu)
            return decide(need, hosts[gpu], reservations, attempt_role(t), used, mp)
        except Refuse:
            return None

    actions = [task_action(t, st, t_now, host_for_queue) for t in st["tasks"].values()
               if t["state"] not in TERMINAL]
    order = {t["id"]: t["order"] for t in st["tasks"].values()}
    actions.sort(key=lambda x: (0 if x.get("deadline_soon") else 1, RANK.get(x["action"], 9),
                                order[x["task"]]))
    counts: Dict[str, int] = {}
    for t in st["tasks"].values():
        counts[t["state"]] = counts.get(t["state"], 0) + 1
    out = {"run": a.run, "actions": actions, "summary": counts, "resume_from": st["last_seq"],
           "slots": {"used": used, "max": mp}}
    lines = [f"run {a.run}: " + ", ".join(f"{k} {v}" for k, v in sorted(counts.items()))
             + f"; worker slots {used}/{mp}; resume_from {st['last_seq']}"]
    for i, x in enumerate(actions, 1):
        extra = ""
        if x["action"] in ("admit", "retry_brief", "wait_capacity"):
            p = x["plan"]
            extra = f" attempt {p['attempt']} {p['model']}/{p['effort']} [{p['fleet_settings']}]"
            if p["notes"]:
                extra += " " + "; ".join(p["notes"])
        if x["action"] == "retry_brief":
            extra = f" last {x['code']}: {x['summary']};" + extra
        if x["action"] == "wait_capacity":
            extra = f" limiting {x['limiting']}" + (
                ", would admit now" if x.get("would_admit_now") else "") + ";" + extra
        if x["action"] == "verify":
            extra = (" ready for done" if x["ready_for_done"] else
                     f" missing {', '.join(x['missing']) or '-'}"
                     + (f"; {'; '.join(x['problems'])}" if x["problems"] else ""))
        if x["action"] == "ask_owner":
            extra = f" {x['question']} -> {x['owner_action']} ({x['note']})"
        if x["action"] in ("blocked_by_deps", "skip"):
            extra = f" deps {', '.join(x['deps'])}"
        if x["action"] in ("start_session",):
            extra = f" {x['reservation']} [{x['fleet_settings']}]"
        if x["action"] in ("await_report", "check_overdue"):
            extra = f" {x['reservation']} session {x.get('session')}"
        if x["action"] == "session_lost":
            extra = " options: " + " | ".join(x["options"])
        if x["action"] == "stuck":
            extra = f" {x['note']}"
        if x.get("effects"):
            extra += " effects: " + ", ".join(f"{e['kind']} {e['ref']}" for e in x["effects"])
        lines.append(f"{i}. {x['action']} {x['task']}:{extra}")
    emit(a, out, "\n".join(lines))
    return 0


def cmd_status(a: argparse.Namespace) -> int:
    st = fold(read_events(run_log(a)))
    rows = []
    for t in st["tasks"].values():
        rows.append({"task": t["id"], "state": t["state"], "attempts": t["attempts"],
                     "max_attempts": t["max_attempts"], "fix_cycles": t["fix_cycles"],
                     "head": t["head"], "last": t["last"],
                     "effects": [{"kind": e["kind"], "ref": e["ref"]} for e in t["effects"]],
                     "open_reservations": [r["id"] for r in open_res(st, t["id"])],
                     "end_reason": t["end_reason"]})
    out = {"run": st["run"], "tasks": rows, "last_seq": st["last_seq"]}
    lines = [f"run {a.run} ({(st['run'] or {}).get('repo')} -> {(st['run'] or {}).get('base')}, "
             f"mode {(st['run'] or {}).get('mode')}), {st['last_seq']} events"]
    lines.append(f"{'task':<16} {'state':<12} {'att':<5} {'fix':<3} last event")
    for r in rows:
        last = r["last"] or {}
        eff = (" effects: " + ", ".join(f"{e['kind']} {e['ref']}" for e in r["effects"])) \
            if r["effects"] else ""
        lines.append(f"{r['task']:<16} {r['state']:<12} {r['attempts']}/{r['max_attempts']:<3} "
                     f"{r['fix_cycles']:<3} #{last.get('seq')} {last.get('type')}{eff}")
    emit(a, out, "\n".join(lines))
    return 0


def cmd_log(a: argparse.Namespace) -> int:
    evs = read_events(run_log(a))
    if a.task:
        evs = [e for e in evs if e.get("task") == a.task]
    lines = [f"#{e['seq']} {e['ts']} {e['type']} {e.get('task') or '-'} "
             + json.dumps(e["data"], sort_keys=True)[:200] for e in evs]
    emit(a, {"events": evs}, "\n".join(lines) if lines else "(no events)")
    return 0


def cmd_reconcile(a: argparse.Namespace) -> int:
    extra = [run_log(a)] if a.run else []
    with host_lock():
        s = reconcile_locked(a.live_sessions, extra)
    emit(a, s, f"{PROG}: reconcile ({s['mode']}): kept {len(s['kept'])}, recreated "
         f"{len(s['recreated'])}, dropped {len(s['dropped'])}"
         + "".join(f"\n  dropped {d['reservation']}: {d['reason']}" for d in s["dropped"])
         + "".join(f"\n  recreated {r}" for r in s["recreated"]))
    return 0


# --- CLI ------------------------------------------------------------------------------------------

class Parser(argparse.ArgumentParser):
    def error(self, message):
        raise Usage(message)


def build_parser() -> argparse.ArgumentParser:
    p = Parser(prog="fleet-run.py", description=__doc__,
               formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", parser_class=Parser)

    def add(name, fn, run=True, mutating=True, json_out=True, run_required=True):
        sp = sub.add_parser(name)
        sp.set_defaults(fn=fn)
        if run:
            sp.add_argument("--run", required=run_required)
            sp.add_argument("--checkout")
        if mutating:
            sp.add_argument("--key")
        if json_out:
            sp.add_argument("--json", action="store_true")
        return sp

    sp = add("init", cmd_init)
    sp.add_argument("--repo", required=True)
    sp.add_argument("--base", required=True)
    sp.add_argument("--mode", choices=("pr", "local"), default="pr")
    sp.add_argument("--max-parallel", type=int, default=3)
    sp.add_argument("--resume", action="store_true")

    cp = sub.add_parser("card")
    csub = cp.add_subparsers(dest="card_cmd", parser_class=Parser)
    sp = csub.add_parser("add")
    sp.set_defaults(fn=cmd_card_add)
    sp.add_argument("--run", required=True)
    sp.add_argument("--checkout")
    sp.add_argument("--key")
    sp.add_argument("--json", action="store_true")
    sp.add_argument("--file", required=True)

    sp = add("preflight", cmd_preflight, mutating=False, run_required=False)
    sp.add_argument("--profile")
    sp.add_argument("--need")
    sp.add_argument("--path")

    sp = add("admit", cmd_admit)
    sp.add_argument("--task", required=True)
    sp.add_argument("--role", required=True, choices=ROLES)
    sp.add_argument("--profile")
    sp.add_argument("--need")
    sp.add_argument("--workspace")
    sp.add_argument("--model")
    sp.add_argument("--effort")
    sp.add_argument("--live-sessions")

    sp = add("started", cmd_started)
    sp.add_argument("--reservation", required=True)
    sp.add_argument("--session", required=True)

    sp = add("start-failed", cmd_start_failed)
    sp.add_argument("--reservation", required=True)
    sp.add_argument("--reason", required=True)

    sp = add("release", cmd_release)
    sp.add_argument("--reservation", required=True)
    sp.add_argument("--reason")

    sp = add("report", cmd_report)
    sp.add_argument("--task", required=True)
    sp.add_argument("--ref", required=True)
    sp.add_argument("--deadline")

    sp = add("findings", cmd_findings)
    sp.add_argument("--task", required=True)
    sp.add_argument("--summary", required=True)
    sp.add_argument("--ref")

    sp = add("fail", cmd_fail)
    sp.add_argument("--task", required=True)
    sp.add_argument("--code", required=True, choices=CODES)
    sp.add_argument("--summary", required=True)
    sp.add_argument("--evidence-ref")
    sp.add_argument("--deadline")

    sp = add("evidence", cmd_evidence)
    sp.add_argument("--task", required=True)
    sp.add_argument("--id", required=True)
    sp.add_argument("--ref")
    sp.add_argument("--advisor-seq", type=int)
    sp.add_argument("--run-cmd", action="store_true")
    sp.add_argument("--cwd")
    sp.add_argument("--timeout", type=int, default=3600)

    sp = add("effect", cmd_effect)
    sp.add_argument("--task", required=True)
    sp.add_argument("--kind", required=True)
    sp.add_argument("--ref", required=True)

    sp = add("head", cmd_head)
    sp.add_argument("--task", required=True)
    sp.add_argument("--sha", required=True)

    sp = add("ask", cmd_ask)
    sp.add_argument("--task", required=True)
    sp.add_argument("--question", required=True)
    sp.add_argument("--action", required=True)
    sp.add_argument("--deadline", required=True)

    sp = add("unblock", cmd_unblock)
    sp.add_argument("--task", required=True)
    sp.add_argument("--answer", required=True)
    sp.add_argument("--extra-attempts", type=int)

    sp = add("close", cmd_close)
    sp.add_argument("--task", required=True)
    sp.add_argument("--reason", required=True)

    sp = add("skip", cmd_skip)
    sp.add_argument("--task", required=True)
    sp.add_argument("--reason")

    sp = add("done", cmd_done)
    sp.add_argument("--task", required=True)

    sp = add("next", cmd_next, mutating=False)
    sp.add_argument("--live-sessions")
    sp.add_argument("--no-reconcile", action="store_true")

    add("status", cmd_status, mutating=False)

    sp = add("log", cmd_log, mutating=False)
    sp.add_argument("--task")

    sp = add("reconcile", cmd_reconcile, mutating=False, run_required=False)
    sp.add_argument("--live-sessions")
    return p


def main(argv: List[str]) -> int:
    cmd: List[str] = []
    if "--" in argv:
        i = argv.index("--")
        argv, cmd = argv[:i], argv[i + 1:]
    p = build_parser()
    try:
        a = p.parse_args(argv)
        if not hasattr(a, "fn"):
            p.print_help(sys.stderr)
            return 2
        a.cmd = cmd
        if cmd and a.fn is not cmd_evidence:
            raise Usage("`--` is only for evidence --run-cmd")
        for name in ("task",):
            v = getattr(a, name, None)
            if v is not None and not ID_RE.match(v):
                raise Usage(f"--{name} must be letters, digits, dot, dash or underscore")
        return a.fn(a)
    except Usage as e:
        print(f"{PROG}: usage: {e}", file=sys.stderr)
        return 2
    except Refuse as e:
        print(f"{PROG}: {e}", file=sys.stderr)
        return 1
    except Corrupt as e:
        print(f"{PROG}: {e}", file=sys.stderr)
        return 3


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
