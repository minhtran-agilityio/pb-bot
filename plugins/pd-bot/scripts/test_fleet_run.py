"""Tests for fleet-run.py: every case uses its own PD_FLEET_HOME, a fake host and a fixed clock."""
import importlib.util
import json
import os
import subprocess
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "fleet-run.py")
T0 = "2026-12-09T10:00:00Z"
HEAD1 = "a" * 40
HEAD2 = "b" * 40
BIG_HOST = {"ram_total_mb": 65536, "ram_avail_mb": 60000, "cpu_cores": 16, "load1": 1.0,
            "disk_total_mb": 500000, "disk_free_mb": 400000}
# Room for exactly one worker (2048 MB): usable live RAM 5000 - 2048 headroom = 2952.
ONE_HOST = {"ram_total_mb": 8192, "ram_avail_mb": 5000, "cpu_cores": 8, "load1": 0.5,
            "disk_total_mb": 500000, "disk_free_mb": 400000}
SMALL_HOST = {"ram_total_mb": 8192, "ram_avail_mb": 2500, "cpu_cores": 8, "load1": 0.5,
              "disk_total_mb": 500000, "disk_free_mb": 400000}


def load_module():
    spec = importlib.util.spec_from_file_location("fleet_run", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class Fleet:
    def __init__(self, tmp_path):
        self.tmp = tmp_path
        self.home = tmp_path / "home"
        self.host_file = tmp_path / "host.json"
        self.set_host(BIG_HOST)
        self.now = T0
        self.extra_env = {}

    def set_host(self, host):
        self.host_file.write_text(json.dumps(host))

    def env(self):
        e = dict(os.environ)
        for k in list(e):
            if k.startswith("PD_FLEET_"):
                del e[k]
        e.update(PD_FLEET_HOME=str(self.home), PD_FLEET_FAKE_HOST=str(self.host_file),
                 PD_FLEET_NOW=self.now, PD_FLEET_PODBAY="pd-fleet-no-such-command")
        e.update(self.extra_env)
        return e

    def run(self, *args, stdin=None):
        return subprocess.run([sys.executable, SCRIPT, *args], capture_output=True, text=True,
                              env=self.env(), input=stdin)

    def ok(self, *args, **kw):
        r = self.run(*args, **kw)
        assert r.returncode == 0, f"{args}: rc {r.returncode}\n{r.stdout}\n{r.stderr}"
        return r

    def js(self, *args):
        return json.loads(self.ok(*args, "--json").stdout)

    def init(self, run="r1", base="main", mode="pr", max_parallel=3):
        return self.ok("init", "--run", run, "--repo", "o/n", "--base", base, "--mode", mode,
                       "--max-parallel", str(max_parallel))

    def card(self, run="r1", **kw):
        c = {"task": "1", "kind": "other", "objective": "do it", "done_when": ["it is done"],
             "evidence": [{"id": "suite", "desc": "suite green", "cmd": ["true"]}]}
        c.update(kw)
        p = self.tmp / f"card-{c['task']}.json"
        p.write_text(json.dumps(c))
        return self.run("card", "add", "--run", run, "--file", str(p))

    def status(self, run="r1"):
        return {t["task"]: t for t in self.js("status", "--run", run)["tasks"]}

    def next(self, run="r1", *extra):
        return self.js("next", "--run", run, *extra)

    def admit(self, task="1", role="worker", run="r1", *extra):
        return self.run("admit", "--run", run, "--task", task, "--role", role, "--json", *extra)

    def reservations(self):
        p = self.home / "capacity" / "reservations.json"
        return json.loads(p.read_text())["reservations"] if p.exists() else []

    def logfile(self, run="r1"):
        return self.home / "runs" / run / "runlog.jsonl"

    def events(self, run="r1"):
        return [json.loads(x) for x in self.logfile(run).read_text().splitlines() if x.strip()]

    def write(self, name, obj):
        p = self.tmp / name
        p.write_text(json.dumps(obj) if not isinstance(obj, str) else obj)
        return str(p)

    def live(self, sessions):
        return self.write("live.json", sessions)


@pytest.fixture
def f(tmp_path):
    return Fleet(tmp_path)


def admitted_rid(r):
    assert r.returncode == 0, r.stdout + r.stderr
    return json.loads(r.stdout)["reservation"]


def to_verifying(f, task="1", head=HEAD1, delivered=False):
    rid = admitted_rid(f.admit(task))
    f.ok("started", "--run", "r1", "--reservation", rid, "--session", f"w-{task}")
    if delivered:
        res = f.write(f"result-{task}.md", "done\n")
        f.ok("report", "--run", "r1", "--task", task, "--outcome", "delivered", "--ref", res)
    else:
        rep = f.write(f"report-{task}.json", {"v": 2, "ticket": task, "status": "done",
                                              "head": head})
        f.ok("report", "--run", "r1", "--task", task, "--ref", rep)
    return rid


# --- basics ---------------------------------------------------------------------------------------

def test_help_prints_usage_and_exits_0(f):
    r = f.run("--help")
    assert r.returncode == 0 and "Usage:" in r.stdout


def test_init_refuses_an_existing_run_and_resume_prints_status(f):
    f.init()
    r = f.run("init", "--run", "r1", "--repo", "o/n", "--base", "main")
    assert r.returncode == 1 and "exists" in r.stderr
    r = f.ok("init", "--run", "r1", "--repo", "o/n", "--base", "main", "--resume")
    assert "run r1" in r.stdout


def test_log_lives_in_the_git_dir_without_fleet_home(tmp_path):
    co = tmp_path / "co"
    co.mkdir()
    subprocess.run(["git", "init", "-q", str(co)], check=True)
    env = {k: v for k, v in os.environ.items() if not k.startswith("PD_FLEET_")}
    env["XDG_STATE_HOME"] = str(tmp_path / "state")
    r = subprocess.run([sys.executable, SCRIPT, "init", "--run", "r1", "--repo", "o/n", "--base",
                        "main", "--checkout", str(co)], capture_output=True, text=True, env=env)
    assert r.returncode == 0, r.stderr
    assert (co / ".git" / "pd-bot" / "runs" / "r1" / "runlog.jsonl").exists()
    assert (tmp_path / "state" / "pd-bot" / "capacity" / "reservations.json").exists()


# --- card validation ------------------------------------------------------------------------------

@pytest.mark.parametrize("bad, msg", [
    ({"task": "bad id!"}, "task must match"),
    ({"objective": " "}, "objective"),
    ({"done_when": []}, "done_when"),
    ({"done_when": ["ok", ""]}, "done_when"),
    ({"evidence": [{"id": "a"}, {"id": "a"}]}, "twice"),
    ({"evidence": []}, "at least one evidence"),
    ({"max_attempts": 0}, "max_attempts"),
    ({"max_attempts": 11}, "max_attempts"),
    ({"needs": {"profile": "light"}}, "unknown profile"),
    ({"needs": {"ram_mb": -1, "cpu": 1, "disk_mb": 1}}, "ram_mb"),
    ({"needs": {"ram_mb": 1, "cpu": 1}}, "disk_mb"),
    ({"surprise": 1}, "unknown card key"),
    ({"kind": "epic"}, "kind"),
    ({"depth": "XL"}, "depth"),
    ({"head": "abc"}, "head"),
])
def test_card_validation_refuses(f, bad, msg):
    f.init()
    r = f.card(**bad)
    assert r.returncode == 1 and msg in r.stderr, r.stderr


def test_card_accepted_and_second_card_refused(f):
    f.init()
    assert f.card(needs={"ram_mb": 100, "cpu": 0.5, "disk_mb": 10}).returncode == 0
    r = f.card()
    assert r.returncode == 1 and "already has a card" in r.stderr
    assert f.status()["1"]["state"] == "ready"


def test_ticket_card_derives_outcome_contract_evidence(f):
    f.init(base="feat/x")
    assert f.card(kind="bug", risky=True, depth="L", evidence=[]).returncode == 0
    mod = load_module()
    run = {"base": "feat/x", "mode": "pr"}
    ids = mod.required_evidence({"kind": "bug", "risky": True, "depth": "L", "evidence": []}, run)
    assert ids == ["receipt", "fleet_check", "security", "gate", "pr", "qa", "design_review"]
    ids = mod.required_evidence({"kind": "docs", "depth": "S", "evidence": [{"id": "lint"}]},
                                {"base": "main", "mode": "pr"})
    assert ids == ["receipt", "fleet_check", "pr", "ci", "lint"]
    ids = mod.required_evidence({"kind": "feature", "depth": "M", "evidence": []},
                                {"base": "main", "mode": "local"})
    assert ids == ["receipt", "fleet_check", "qa"]


# --- transitions ----------------------------------------------------------------------------------

def test_happy_path_and_illegal_transitions(f):
    f.init(mode="local")
    f.card(evidence=[{"id": "suite", "cmd": [sys.executable, "-c", "print('green')"]}])
    r = f.run("report", "--run", "r1", "--task", "1", "--ref", f.write("rep.json", {
        "v": 2, "ticket": "1", "status": "done", "head": HEAD1}))
    assert r.returncode == 1 and "is ready" in r.stderr
    assert f.run("done", "--run", "r1", "--task", "1").returncode == 1
    assert f.run("unblock", "--run", "r1", "--task", "1", "--answer", "x").returncode == 1
    to_verifying(f, delivered=True)
    assert f.status()["1"]["state"] == "verifying"
    r = f.run("done", "--run", "r1", "--task", "1")
    assert r.returncode == 1 and "missing suite" in r.stderr
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--run-cmd", "--",
         sys.executable, "-c", "print('green')")
    f.ok("done", "--run", "r1", "--task", "1")
    st = f.status()["1"]
    assert st["state"] == "done" and st["open_reservations"] == []
    assert f.reservations() == []


def test_evidence_run_cmd_failure_is_not_ok_and_stores_the_tail(f):
    f.init(mode="local")
    f.card(evidence=[{"id": "suite", "cmd": [sys.executable, "-c",
                                              "import sys; print('boom'); sys.exit(3)"]}])
    to_verifying(f, delivered=True)
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--run-cmd", "--",
              sys.executable, "-c", "import sys; print('boom'); sys.exit(3)")
    assert r.returncode == 1 and "NOT OK" in r.stdout
    ev = [e for e in f.events() if e["type"] == "evidence"][-1]["data"]
    assert ev["exit_code"] == 3 and "boom" in open(ev["log"]).read()
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--ref", ev["log"])
    assert r.returncode == 1 and "--run-cmd" in r.stderr
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "nope", "--run-cmd", "--", "true")
    assert r.returncode == 1 and "not required" in r.stderr
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--ok")
    assert r.returncode == 2


# --- capacity -------------------------------------------------------------------------------------

def test_queue_does_not_consume_an_attempt(f):
    f.init()
    f.card()
    f.set_host(SMALL_HOST)
    r = f.admit()
    assert r.returncode == 1 and json.loads(r.stdout)["decision"] == "queue"
    assert json.loads(r.stdout)["limiting"] == "ram_mb"
    st = f.status()["1"]
    assert st["state"] == "queued" and st["attempts"] == 0
    act = f.next()["actions"][0]
    assert act["action"] == "wait_capacity" and act["would_admit_now"] is False
    f.set_host(BIG_HOST)
    assert f.next()["actions"][0]["would_admit_now"] is True
    out = json.loads(f.admit().stdout)
    assert out["decision"] == "admit" and out["attempt"] == 1
    assert f.status()["1"]["attempts"] == 1


def test_infeasible_goes_to_needs_you_with_the_gap(f):
    f.init()
    f.card(needs={"ram_mb": 100000, "cpu": 1, "disk_mb": 10})
    r = f.admit()
    out = json.loads(r.stdout)
    assert r.returncode == 1 and out["decision"] == "infeasible" and out["limiting"] == "ram_mb"
    assert out["gap"] == 100000 - (65536 - 6553.6)
    st = f.status()["1"]
    assert st["state"] == "needs_you" and st["attempts"] == 0
    act = f.next()["actions"][0]
    assert act["action"] == "ask_owner" and "gap" in act["question"]


def test_gpu_need_without_a_gpu_is_infeasible(f):
    f.init()
    f.card(needs={"ram_mb": 10, "cpu": 0.1, "disk_mb": 10, "gpu_mb": 1000})
    out = json.loads(f.admit().stdout)
    assert out["decision"] == "infeasible" and out["limiting"] == "gpu_mb"


def test_cpu_is_budget_only(f):
    mod = load_module()
    host = dict(BIG_HOST, cpu_cores=4, load1=50.0)
    dec = mod.decide({"ram_mb": 10, "cpu": 2, "disk_mb": 10, "gpu_mb": 0}, host, [], "worker")
    assert dec["decision"] == "admit"
    res = [{"need": {"cpu": 2}, "state": "live"}]
    dec = mod.decide({"ram_mb": 10, "cpu": 2, "disk_mb": 10, "gpu_mb": 0}, host, res, "worker")
    assert dec["decision"] == "queue" and dec["limiting"] == "cpu"


def test_preflight_is_read_only(f):
    out = f.js("preflight", "--profile", "rust")
    assert out["decision"] == "admit" and out["need"]["ram_mb"] == 6144
    assert f.reservations() == []
    r = f.run("preflight", "--profile", "worker", "--need", "ram_mb=1,cpu=1,disk_mb=1")
    assert r.returncode == 2


def test_two_concurrent_admits_with_room_for_one_admit_exactly_one(f):
    f.init()
    f.card(task="1")
    f.card(task="2")
    f.set_host(ONE_HOST)
    procs = [subprocess.Popen([sys.executable, SCRIPT, "admit", "--run", "r1", "--task", t,
                               "--role", "worker", "--json"], stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, text=True, env=f.env()) for t in ("1", "2")]
    outs = [json.loads(p.communicate()[0]) for p in procs]
    assert sorted(o["decision"] for o in outs) == ["admit", "queue"]
    assert len(f.reservations()) == 1


def test_slots_limit_workers_but_not_reviewers(f):
    f.init(max_parallel=1)
    f.card(task="1")
    f.card(task="2")
    admitted_rid(f.admit("1"))
    out = json.loads(f.admit("2").stdout)
    assert out["decision"] == "queue" and out["limiting"] == "slots"
    rv = f.admit("1", "reviewer")
    assert json.loads(rv.stdout)["decision"] == "admit"


def test_admit_is_idempotent_per_role_and_attempt(f):
    f.init()
    f.card()
    rid = admitted_rid(f.admit())
    again = json.loads(f.admit().stdout)
    assert again["reservation"] == rid and again.get("existing") is True
    assert len(f.reservations()) == 1
    assert f.status()["1"]["attempts"] == 1


def test_non_worker_role_needs_a_running_task(f):
    f.init()
    f.card()
    r = f.admit("1", "reviewer")
    assert r.returncode == 1 and "needs running or verifying" in r.stderr


def test_admit_waits_for_deps(f):
    f.init()
    f.card(task="1")
    f.card(task="2", deps=["1"])
    r = f.admit("2")
    assert r.returncode == 1 and "waits for deps" in r.stderr
    acts = {a["task"]: a["action"] for a in f.next()["actions"]}
    assert acts == {"1": "admit", "2": "blocked_by_deps"}


# --- reservation release --------------------------------------------------------------------------

def test_start_failed_releases_and_gives_the_attempt_back(f):
    f.init()
    f.card()
    rid = admitted_rid(f.admit())
    f.ok("start-failed", "--run", "r1", "--reservation", rid, "--reason", "podbay-dev start failed")
    st = f.status()["1"]
    assert st["state"] == "ready" and st["attempts"] == 0 and f.reservations() == []


def test_ask_keeps_the_session_reservation_until_release(f):
    f.init()
    f.card()
    rid = admitted_rid(f.admit())
    f.ok("started", "--run", "r1", "--reservation", rid, "--session", "w1")
    f.ok("ask", "--run", "r1", "--task", "1", "--question", "q", "--action", "a", "--deadline", "1d")
    assert [r["id"] for r in f.reservations()] == [rid]
    f.ok("release", "--run", "r1", "--reservation", rid)
    assert f.reservations() == []
    r = f.ok("release", "--run", "r1", "--reservation", rid)
    assert "already" in r.stdout


def test_done_releases_every_reservation_of_the_task(f):
    f.init(mode="local")
    f.card(evidence=[{"id": "suite", "cmd": ["true"]}])
    to_verifying(f, delivered=True)
    admitted_rid(f.admit("1", "reviewer"))
    assert len(f.reservations()) == 2
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--run-cmd", "--", "true")
    f.ok("done", "--run", "r1", "--task", "1")
    assert f.reservations() == []


# --- reconcile ------------------------------------------------------------------------------------

def test_reconcile_drops_dead_and_stale_reservations(f):
    f.init()
    for t in ("1", "2", "3", "4"):
        f.card(task=t)
    ws = f.tmp / "ws3"
    ws.mkdir()
    live_rid = admitted_rid(f.admit("1"))
    f.ok("started", "--run", "r1", "--reservation", live_rid, "--session", "gone")
    stale = admitted_rid(f.admit("2"))
    kept_ws = admitted_rid(f.admit("3", "worker", "r1", "--workspace", str(ws)))
    f.now = "2026-12-09T10:30:00Z"
    fresh = admitted_rid(f.admit("4", "worker", "r1", "--live-sessions",
                                 f.live([{"name": "other", "dir": str(ws)}])))
    # The admit above reconciled first (each admit does); a second reconcile changes nothing.
    live = f.live([{"name": "other", "dir": str(ws)}])
    out = f.js("reconcile", "--run", "r1", "--live-sessions", live)
    assert out["dropped"] == [] and sorted(out["kept"]) == sorted([kept_ws, fresh])
    dropped = {e["data"]["reservation"]: e["data"]["reason"] for e in f.events()
               if e["type"] == "reservation_dropped"}
    assert dropped == {live_rid: "session_gone", stale: "start_ttl"}
    assert sorted(r["id"] for r in f.reservations()) == sorted([kept_ws, fresh])


def test_reconcile_without_podbay_uses_ttl_only(f):
    f.init()
    f.card()
    rid = admitted_rid(f.admit())
    f.ok("started", "--run", "r1", "--reservation", rid, "--session", "w1")
    r = f.ok("reconcile", "--run", "r1", "--json")
    assert "TTL only" in r.stderr and json.loads(r.stdout)["mode"] == "ttl_only"
    assert [x["id"] for x in f.reservations()] == [rid]


def test_crash_after_log_append_before_reservation_write_is_recreated(f):
    f.init()
    f.card()
    f.extra_env = {"PD_FLEET_TEST_CRASH": "after_append"}
    r = f.admit()
    assert r.returncode == 9
    f.extra_env = {}
    assert f.reservations() == []
    adm = [e for e in f.events() if e["type"] == "admitted"]
    assert len(adm) == 1
    out = f.js("reconcile", "--run", "r1")
    rid = adm[0]["data"]["reservation"]
    assert out["recreated"] == [rid]
    assert [x["id"] for x in f.reservations()] == [rid]


def test_reservation_without_admitted_event_is_dropped(f):
    f.init()
    f.card()
    admitted_rid(f.admit())
    p = f.home / "capacity" / "reservations.json"
    data = json.loads(p.read_text())
    ghost = dict(data["reservations"][0], id="rsv-ghost")
    data["reservations"].append(ghost)
    p.write_text(json.dumps(data))
    f.js("reconcile", "--run", "r1")
    assert "rsv-ghost" not in [x["id"] for x in f.reservations()]


def test_reservation_dropped_while_running_is_session_lost_not_done(f):
    f.init(mode="local")
    f.card()
    rid = admitted_rid(f.admit())
    f.ok("started", "--run", "r1", "--reservation", rid, "--session", "w1")
    f.js("reconcile", "--run", "r1", "--live-sessions", f.live([]))
    st = f.status()["1"]
    assert st["state"] == "running" and st["open_reservations"] == []
    act = f.next("r1", "--live-sessions", f.live([]))["actions"][0]
    assert act["action"] == "session_lost" and "NO_RESPONSE" in " ".join(act["options"])
    assert f.run("done", "--run", "r1", "--task", "1").returncode == 1
    again = json.loads(f.admit().stdout)
    assert again["decision"] == "admit" and again["attempt"] == 1 and again["resume"] is True
    assert f.status()["1"]["attempts"] == 1


# --- retry and escalation -------------------------------------------------------------------------

def test_fix_loop_consumes_no_attempt_and_three_cycles_are_stuck(f):
    f.init(mode="local")
    f.card()
    to_verifying(f)
    for i in range(3):
        f.ok("findings", "--run", "r1", "--task", "1", "--summary", f"finding {i}")
        st = f.status()["1"]
        assert st["state"] == "running" and st["attempts"] == 1 and st["fix_cycles"] == i + 1
        rep = f.write("rep.json", {"v": 2, "ticket": "1", "status": "done", "head": HEAD1})
        f.ok("report", "--run", "r1", "--task", "1", "--ref", rep)
    assert f.next()["actions"][0]["action"] == "stuck"


def test_retry_budget_goes_to_needs_you_and_unblock_adds_an_attempt(f):
    f.init()
    f.card(max_attempts=2)
    for n in (1, 2):
        admitted_rid(f.admit())
        f.ok("fail", "--run", "r1", "--task", "1", "--code", "TEST_FAILED", "--summary", f"red {n}")
    st = f.status()["1"]
    assert st["state"] == "needs_you" and st["attempts"] == 2
    act = f.next()["actions"][0]
    assert act["action"] == "ask_owner" and act["reason"] == "budget"
    r = f.admit()
    assert r.returncode == 1
    f.ok("unblock", "--run", "r1", "--task", "1", "--answer", "try once more")
    st = f.status()["1"]
    assert st["state"] == "ready" and st["max_attempts"] == 3
    act = f.next()["actions"][0]
    assert act["action"] == "retry_brief" and act["code"] == "TEST_FAILED"
    assert act["plan"]["attempt"] == 3


def test_attempt_plan_respects_the_worker_model_rule(f):
    f.init()
    f.card(depth="M")
    plans = []
    for n in (1, 2, 3):
        act = f.next()["actions"][0]
        plans.append((act["plan"]["model"], act["plan"]["effort"], act["plan"]["escalated"]))
        out = json.loads(f.admit().stdout)
        assert out["model"] == act["plan"]["model"]
        if n < 3:
            f.ok("fail", "--run", "r1", "--task", "1", "--code", "TEST_FAILED", "--summary", "x")
    assert plans == [("sonnet", "medium", False), ("sonnet", "high", False), ("opus", "high", True)]
    act = f.next()["actions"][0]
    assert act["action"] == "start_session"
    assert act["fleet_settings"] == "--role worker --model opus --depth M --escalated --effort high"
    mod = load_module()
    t = mod.new_task({"task": "x", "depth": "S", "role": "worker"}, 0)
    for n in (1, 2):
        assert "sonnet" in mod.plan_for(t, n)["model"]
    assert mod.plan_for(t, 3)["model"] == "sonnet"  # no failed Sonnet attempt in the log
    lt = mod.new_task({"task": "y", "depth": "L", "role": "worker"}, 0)
    assert [mod.plan_for(lt, n)["effort"] for n in (1, 2, 3)] == ["medium", "high", "xhigh"]
    assert mod.plan_for(lt, 3)["advisor"] is True


def test_failure_codes_change_the_advice(f):
    f.init()
    f.card(depth="S", max_attempts=5)
    admitted_rid(f.admit())
    f.ok("fail", "--run", "r1", "--task", "1", "--code", "BRIEF_INVALID", "--summary", "unclear")
    act = f.next()["actions"][0]
    assert act["plan"]["model"] == "sonnet" and act["plan"]["effort"] == "medium"
    assert any("rewrite the brief" in n for n in act["plan"]["notes"])
    admitted_rid(f.admit())
    f.ok("fail", "--run", "r1", "--task", "1", "--code", "BRIEF_INVALID", "--summary", "unclear")
    assert f.next()["actions"][0]["plan"]["advisor"] is True


def test_opus_override_for_an_s_or_m_worker_is_refused_until_a_sonnet_attempt_failed(f):
    f.init()
    f.card(depth="S")
    for model in ("opus", "best", "claude-fable-5-2"):
        r = f.admit("1", "worker", "r1", "--model", model)
        assert r.returncode == 1 and ("runs Sonnet" in r.stderr or "Fable" in r.stderr)
    assert f.status()["1"]["attempts"] == 0
    admitted_rid(f.admit("1", "worker", "r1", "--model", "sonnet"))
    f.ok("fail", "--run", "r1", "--task", "1", "--code", "TEST_FAILED", "--summary", "red")
    out = json.loads(f.admit("1", "worker", "r1", "--model", "opus", "--effort", "high").stdout)
    assert out["model"] == "opus" and out["attempt"] == 2


# --- needs_you, dead letter -----------------------------------------------------------------------

def test_ask_requires_a_deadline(f):
    f.init()
    f.card()
    r = f.run("ask", "--run", "r1", "--task", "1", "--question", "q", "--action", "a")
    assert r.returncode == 2


def test_close_dead_letters_with_history_intact(f):
    f.init()
    f.card()
    admitted_rid(f.admit())
    f.ok("ask", "--run", "r1", "--task", "1", "--question", "which API?", "--action", "pick one",
         "--deadline", "7d")
    assert f.next()["actions"][0]["note"] == "dead-letters at 2026-12-16T10:00:00Z"
    f.ok("close", "--run", "r1", "--task", "1", "--reason", "owner dropped it")
    st = f.status()["1"]
    assert st["state"] == "dead_letter" and st["end_reason"] == "owner dropped it"
    types = [e["type"] for e in f.events() if e["task"] == "1"]
    assert types[:2] == ["card", "admitted"] and "asked" in types
    assert f.reservations() == []


def test_deadline_expiry_dead_letters_and_dependents_are_skipped(f):
    f.init()
    f.card(task="1")
    f.card(task="2", deps=["1"])
    f.ok("ask", "--run", "r1", "--task", "1", "--question", "q", "--action", "a", "--deadline", "1d")
    f.now = "2026-12-10T09:30:00Z"
    acts = f.next()["actions"]
    assert acts[0]["task"] == "1" and acts[0]["deadline_soon"] is True
    f.now = "2026-12-10T10:00:01Z"
    out = f.next()
    assert f.status()["1"]["state"] == "dead_letter"
    assert f.status()["1"]["end_reason"] == "deadline_expired"
    assert [a["action"] for a in out["actions"]] == ["skip"]
    f.ok("skip", "--run", "r1", "--task", "2")
    assert f.status()["2"]["state"] == "skipped"
    assert sum(e["type"] == "expired" for e in f.events()) == 1
    f.next()
    assert sum(e["type"] == "expired" for e in f.events()) == 1


def test_skip_needs_a_dead_dependency(f):
    f.init()
    f.card()
    r = f.run("skip", "--run", "r1", "--task", "1")
    assert r.returncode == 1 and "no dependency" in r.stderr


def test_unblock_after_a_worker_question_returns_to_running(f):
    f.init()
    f.card()
    rid = admitted_rid(f.admit())
    f.ok("started", "--run", "r1", "--reservation", rid, "--session", "w1")
    rep = f.write("rep.json", {"v": 2, "ticket": "1", "status": "needs_owner",
                               "error": {"code": "BLOCKED", "message": "which DB?"}})
    f.ok("report", "--run", "r1", "--task", "1", "--ref", rep)
    act = f.next("r1", "--live-sessions", f.live([{"name": "w1", "dir": "/x"}]))["actions"][0]
    assert act["action"] == "ask_owner" and act["question"] == "which DB?"
    f.ok("unblock", "--run", "r1", "--task", "1", "--answer", "postgres")
    st = f.status()["1"]
    assert st["state"] == "running" and st["attempts"] == 1


def test_failed_report_maps_to_fail_with_its_code(f):
    f.init()
    f.card()
    admitted_rid(f.admit())
    rep = f.write("rep.json", {"v": 2, "ticket": "1", "status": "failed",
                               "error": {"code": "REPRO_NOT_FAILING", "message": "green on base"}})
    f.ok("report", "--run", "r1", "--task", "1", "--ref", rep)
    act = f.next()["actions"][0]
    assert act["action"] == "retry_brief" and act["code"] == "REPRO_NOT_FAILING"
    bad = f.write("bad.json", {"v": 2, "ticket": "9", "status": "done", "head": HEAD1})
    admitted_rid(f.admit())
    r = f.run("report", "--run", "r1", "--task", "1", "--ref", bad)
    assert r.returncode == 1 and "not 1" in r.stderr


# --- done gate ------------------------------------------------------------------------------------

def gate_files(f, head=HEAD1):
    receipt = f.write("receipt.json", {"v": 1, "ticket": "1", "head": head, "verdict": "pass",
                                       "intent": {"verdict": "match", "gaps": []}, "findings": [],
                                       "commands": [{"cmd": "suite", "exit_code": 0}],
                                       "repro": {"cmd": "t", "base_exit": 1, "head_exit": 0}})
    check = f.write("fleet-check.json", {"v": 1, "head": head, "base": "c" * 40, "mode": "warn",
                                         "checks": [{"name": "suite", "result": "ok", "detail": ""}],
                                         "mismatches": 0})
    ci = f.write("ci.json", [{"name": "test", "state": "SUCCESS", "bucket": "pass"},
                             {"name": "lint", "state": "SKIPPED", "bucket": "skipping"}])
    return receipt, check, ci


def ev(f, eid, ref, rc=0):
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", eid, "--ref", ref)
    assert r.returncode == rc, r.stdout + r.stderr
    return r


def test_done_gate_missing_not_ok_head_mismatch_and_missing_ref(f):
    f.init()
    f.card(kind="bug", evidence=[])
    to_verifying(f)
    receipt, check, ci = gate_files(f)
    ev(f, "receipt", receipt)
    r = f.run("done", "--run", "r1", "--task", "1")
    assert r.returncode == 1 and "missing fleet_check, pr, ci" in r.stderr
    ev(f, "fleet_check", f.write("fc-bad.json", {"v": 1, "head": HEAD1, "checks": [],
                                                 "mismatches": 2}), rc=1)
    ev(f, "ci", f.write("ci-pending.json", [{"name": "t", "bucket": "pending"}]), rc=1)
    r = f.run("done", "--run", "r1", "--task", "1")
    assert "fleet_check: not ok" in r.stderr and "ci: not ok" in r.stderr
    ev(f, "fleet_check", check)
    ev(f, "ci", ci)
    f.ok("effect", "--run", "r1", "--task", "1", "--kind", "pr_opened", "--ref",
         "https://example.invalid/pr/1", "--key", f"pr:1:{HEAD1}")
    os.unlink(ci)
    r = f.run("done", "--run", "r1", "--task", "1")
    assert r.returncode == 1 and "does not exist any more" in r.stderr
    ci = gate_files(f)[2]
    ev(f, "ci", ci)
    f.ok("head", "--run", "r1", "--task", "1", "--sha", HEAD2)
    r = f.run("done", "--run", "r1", "--task", "1")
    assert r.returncode == 1 and "receipt: recorded for head aaaaaaaaaaaa" in r.stderr
    ev(f, "receipt", receipt, rc=1)  # the receipt is for HEAD1, the task head is HEAD2
    receipt, check, ci = gate_files(f, HEAD2)
    for eid, ref in (("receipt", receipt), ("fleet_check", check), ("ci", ci)):
        ev(f, eid, ref)
    act = f.next()["actions"][0]
    assert act["action"] == "verify" and act["ready_for_done"] is True
    assert act["effects"][0]["kind"] == "pr_opened"
    f.ok("done", "--run", "r1", "--task", "1")


def test_receipt_parsing_rules(f):
    f.init(base="feat/x", mode="local")
    f.card(kind="feature", risky=True, depth="L", evidence=[])
    to_verifying(f)
    ev(f, "receipt", f.write("r1.json", {"head": HEAD1, "verdict": "changes",
                                         "intent": {"verdict": "match"}}), rc=1)
    ev(f, "receipt", f.write("r2.json", {"head": HEAD1, "verdict": "pass",
                                         "intent": {"verdict": "gaps"}}), rc=1)
    ev(f, "security", f.write("s1.json", {"head": HEAD1, "findings": [
        {"severity": "high", "status": "open"}]}), rc=1)
    ev(f, "security", f.write("s2.json", {"head": HEAD1, "security": {"findings": [
        {"severity": "high", "status": "fixed"}]}}))
    ev(f, "gate", f.write("g.json", {"v": 1, "head": HEAD1, "pr": 3, "mismatches": 0,
                                     "checks": [{"name": "evidence", "result": "ok"}]}))
    note = f.write("design.md", "# design")
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "design_review", "--ref", note,
         "--advisor-ref", note)


# --- log integrity --------------------------------------------------------------------------------

def test_torn_last_line_is_tolerated_and_cut_before_the_next_append(f):
    f.init()
    f.card()
    with open(f.logfile(), "a") as fh:
        fh.write('{"v":1,"seq":3,"ty')
    r = f.ok("status", "--run", "r1")
    assert "torn" in r.stderr
    f.card(task="2")
    assert [e["seq"] for e in f.events()] == [1, 2, 3]
    assert (f.home / "runs" / "r1" / "runlog.jsonl.torn").exists()


def test_corrupt_middle_line_exits_3(f):
    f.init()
    f.card()
    f.card(task="2")
    lines = f.logfile().read_text().splitlines()
    lines[1] = "{not json"
    f.logfile().write_text("\n".join(lines) + "\n")
    r = f.run("status", "--run", "r1")
    assert r.returncode == 3 and "runlog.jsonl:2" in r.stderr
    assert f.run("next", "--run", "r1").returncode == 3


def test_key_makes_a_command_idempotent(f):
    f.init()
    f.card()
    admitted_rid(f.admit())
    args = ("fail", "--run", "r1", "--task", "1", "--code", "TEST_FAILED", "--summary", "x",
            "--key", "fail:1:1")
    f.ok(*args)
    r = f.ok(*args)
    assert "already recorded" in r.stdout
    assert sum(e["type"] == "failed" for e in f.events()) == 1


def test_resume_after_a_crash_gives_the_same_next_actions(f):
    f.init()
    f.card(task="1")
    f.card(task="2", deps=["1"])
    f.card(task="3")
    f.set_host(ONE_HOST)
    admitted_rid(f.admit("1"))
    f.extra_env = {"PD_FLEET_TEST_CRASH": "after_append"}
    assert f.admit("3").returncode == 9  # queued is in the log; the process died after it
    f.extra_env = {}
    first = f.next()
    second = f.next()
    assert first["actions"] == second["actions"]
    assert [a["action"] for a in first["actions"]] == ["wait_capacity", "start_session",
                                                       "blocked_by_deps"]
    assert first["resume_from"] == second["resume_from"]


# --- macOS memory ---------------------------------------------------------------------------------

VM_STAT = """Mach Virtual Memory Statistics: (page size of 16384 bytes)
Pages free:                                5000.
Pages active:                            200000.
Pages inactive:                          100000.
Pages speculative:                         2000.
Pages throttled:                              0.
Pages wired down:                         90000.
Pages purgeable:                          30000.
"File-backed pages":                      80000.
"""


def test_vm_stat_parsing_at_16384_byte_pages():
    mod = load_module()
    page, avail = mod.parse_vm_stat(VM_STAT)
    assert page == 16384
    assert avail == (5000 + 100000 + 2000) * 16384
    assert mod.mac_avail_bytes(32 * 2 ** 30, None, VM_STAT) == avail
    assert mod.mac_avail_bytes(32 * 2 ** 30, 25, VM_STAT) == 8 * 2 ** 30


# --- review round 1 -------------------------------------------------------------------------------

def git_repo(tmp_path, name="repo"):
    d = tmp_path / name
    d.mkdir()
    env = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}
    for args in (["init", "-q"], ["-c", "user.email=t@t", "-c", "user.name=t", "commit", "-q",
                                  "--allow-empty", "-m", "c1"]):
        subprocess.run(["git", "-C", str(d), *args], check=True, env=env)
    sha = subprocess.run(["git", "-C", str(d), "rev-parse", "HEAD"], capture_output=True,
                         text=True, check=True).stdout.strip()
    return d, sha


def test_f1_fail_releases_the_attempt_so_the_retry_gets_the_slot(f):
    f.init(max_parallel=1)
    f.card()
    rid = admitted_rid(f.admit())
    f.ok("started", "--run", "r1", "--reservation", rid, "--session", "w1")
    admitted_rid(f.admit("1", "reviewer"))
    f.ok("fail", "--run", "r1", "--task", "1", "--code", "TEST_FAILED", "--summary", "red")
    assert f.reservations() == []
    out = json.loads(f.admit().stdout)
    assert out["decision"] == "admit" and out["attempt"] == 2


def test_f1_failed_report_releases_too(f):
    f.init(max_parallel=1)
    f.card()
    admitted_rid(f.admit())
    rep = f.write("rep.json", {"v": 2, "ticket": "1", "status": "blocked",
                               "error": {"code": "BLOCKED", "message": "stuck"}})
    f.ok("report", "--run", "r1", "--task", "1", "--ref", rep)
    assert f.reservations() == []


def test_f1_next_names_stale_sessions_to_release():
    mod = load_module()
    card = {"task": "1", "kind": "other", "objective": "o", "done_when": ["d"],
            "evidence": [{"id": "suite"}], "deps": [], "needs": {"profile": "worker"},
            "role": "worker", "depth": "S", "max_attempts": 3}
    evs = [{"v": 1, "seq": 1, "ts": T0, "type": "run_started", "task": None,
            "data": {"run": "r1", "base": "main", "mode": "pr", "max_parallel": 1}},
           {"v": 1, "seq": 2, "ts": T0, "type": "card", "task": "1", "data": {"card": card}},
           {"v": 1, "seq": 3, "ts": T0, "type": "admitted", "task": "1",
            "data": {"reservation": "rsv-old", "role": "worker", "attempt": 1,
                     "starts_attempt": True, "to": "running"}},
           # a log written before round 1: the failure did not release the session
           {"v": 1, "seq": 4, "ts": T0, "type": "failed", "task": "1",
            "data": {"code": "TEST_FAILED", "summary": "x", "attempt": 1, "to": "ready"}}]
    st = mod.fold(evs)
    acts = mod.release_actions(st)
    assert [(a["action"], a["reservation"]) for a in acts] == [("release_session", "rsv-old")]
    used, mp = mod.run_slots(st)
    dec = mod.decide({"ram_mb": 1, "cpu": 0, "disk_mb": 1, "gpu_mb": 0}, BIG_HOST, [], "worker",
                     used, mp, mod.open_worker_ids(st))
    assert dec["limiting"] == "slots" and "rsv-old" in dec["reason"]


def gate_ok_files(f, head, base="c" * 40, kind_bug=True):
    receipt = {"v": 1, "ticket": "1", "head": head, "verdict": "pass",
               "intent": {"verdict": "match", "gaps": []}, "findings": [],
               "commands": [{"cmd": "bash scripts/run-tests.sh", "exit_code": 0}]}
    if kind_bug:
        receipt["repro"] = {"cmd": "t", "base_exit": 1, "head_exit": 0}
    check = {"v": 1, "head": head, "base": base, "mode": "warn", "mismatches": 0,
             "checks": [{"name": "suite", "result": "ok", "detail": "exit 0"},
                        {"name": "repro", "result": "skip", "detail": ""}]}
    return receipt, check


@pytest.mark.parametrize("change, msg", [
    (lambda r, c: r["intent"].update(gaps=["missing x"]), "gaps"),
    (lambda r, c: r["findings"].append({"severity": "high", "status": "open"}), "open critical"),
    (lambda r, c: r.update(commands=[]), "commands"),
    (lambda r, c: r["commands"].append({"cmd": "x", "exit_code": 1}), "exit"),
    (lambda r, c: r["repro"].update(base_exit=0), "repro"),
])
def test_f2_receipt_follows_the_outcome_contract(f, change, msg):
    f.init(mode="local")
    f.card(kind="bug", evidence=[])
    to_verifying(f)
    r, c = gate_ok_files(f, HEAD1)
    change(r, c)
    out = ev(f, "receipt", f.write("receipt.json", r), rc=1)
    assert msg in out.stdout


@pytest.mark.parametrize("base, change, msg", [
    ("feat/x", lambda c: None, "mode is"),
    ("main", lambda c: c.update(checks=[]), "no check"),
    ("main", lambda c: c["checks"].__setitem__(0, {"name": "suite", "result": "skip"}), "suite"),
    ("main", lambda c: c["checks"].append({"name": "x", "result": "warn"}), "not ok or skip"),
    ("main", lambda c: c.update(base="main"), "base"),
])
def test_f2_fleet_check_matches_the_gate_predicate(f, base, change, msg):
    f.init(base=base, mode="local")
    f.card(kind="bug", evidence=[])
    to_verifying(f)
    _, c = gate_ok_files(f, HEAD1)
    change(c)
    out = ev(f, "fleet_check", f.write("fc.json", c), rc=1)
    assert msg in out.stdout


def test_f2_app_and_no_app_cards_derive_uat_and_qa(f):
    mod = load_module()
    run = {"base": "main", "mode": "local"}
    assert "uat" in mod.required_evidence({"kind": "feature", "app": "fe", "depth": "S",
                                           "evidence": []}, run)
    ids = mod.required_evidence({"kind": "docs", "app": "none", "depth": "M", "evidence": []}, run)
    assert "qa" in ids and "uat" not in ids
    f.init(mode="local")
    f.card(kind="feature", app="be", evidence=[])
    to_verifying(f)
    res = {"ticket": "1", "head": HEAD1, "acceptance": {"check": "uat", "status": "fail",
                                                         "failed": ["AC1: 500"]}}
    ev(f, "uat", f.write("uat.json", res), rc=1)
    res["acceptance"]["status"] = "pass"
    ev(f, "uat", f.write("uat.json", res))


def test_f3_run_cmd_is_tied_to_the_task_head(f):
    repo, sha = git_repo(f.tmp)
    f.init(mode="local")
    f.card(evidence=[{"id": "suite", "cmd": [sys.executable, "-c", "print(1)"]}])
    to_verifying(f, head=HEAD1)
    good = [sys.executable, "-c", "print(1)"]
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--cwd", str(repo),
              "--run-cmd", "--", *good)
    assert r.returncode == 1 and "is not the task head" in r.stderr
    f.ok("head", "--run", "r1", "--task", "1", "--sha", sha)
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--cwd", str(repo),
              "--run-cmd", "--", "true")
    assert r.returncode == 1 and "card's cmd" in r.stderr
    (repo / "dirty.txt").write_text("x")
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--cwd", str(repo),
              "--run-cmd", "--", *good)
    assert r.returncode == 1 and "not clean" in r.stderr
    os.unlink(repo / "dirty.txt")
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--cwd", str(repo),
         "--run-cmd", "--", *good)
    rec = [e for e in f.events() if e["type"] == "evidence"][-1]["data"]
    assert rec["observed_head"] == sha and rec["ok"] is True


def test_r2_f1_run_cmd_needs_a_card_cmd(f):
    f.init(mode="local")
    r = f.card(evidence=[{"id": "suite"}])  # an item nothing could ever record
    assert r.returncode == 1 and "needs a cmd" in r.stderr
    assert f.card(evidence=[{"id": "security"}, {"id": "pr"}]).returncode == 0  # read from a file


def amend(f, **kw):
    c = {"task": "1", "kind": "other", "objective": "do it", "done_when": ["it is done"],
         "evidence": [{"id": "suite", "desc": "suite green", "cmd": ["true"]}]}
    c.update(kw)
    return f.run("card", "amend", "--run", "r1", "--file", f.write("amend.json", c))


def test_card_amend_keeps_state_and_history(f):
    f.init(mode="local")
    f.card()
    to_verifying(f, delivered=True)
    before = f.status()["1"]
    r = amend(f, objective="do it well", done_when=["it is done", "it is documented"],
              evidence=[{"id": "suite", "cmd": ["true"]}, {"id": "lint", "cmd": ["true"]}])
    assert r.returncode == 0, r.stderr
    after = f.status()["1"]
    assert after["state"] == before["state"] == "verifying"
    assert after["attempts"] == before["attempts"]
    assert [e["type"] for e in f.events()].count("card") == 1
    assert f.events()[-1]["type"] == "card_amended"
    r = f.run("done", "--run", "r1", "--task", "1")
    assert r.returncode == 1 and "lint" in r.stderr  # the new item is required at once


@pytest.mark.parametrize("kw, msg", [
    ({"risky": True}, "risky cannot change"),
    ({"kind": "docs"}, "kind cannot change"),
    ({"max_attempts": 9}, "max_attempts cannot change"),
    ({"done_when": ["something else"]}, "done_when item(s) removed"),
    ({"evidence": [{"id": "lint", "cmd": ["true"]}]}, "evidence suite removed"),
    ({"evidence": [{"id": "suite", "cmd": ["false"]}]}, "cmd cannot change"),
    ({}, "unchanged"),
])
def test_card_amend_never_weakens_the_card(f, kw, msg):
    f.init(mode="local")
    f.card()
    r = amend(f, **kw)
    assert r.returncode == 1 and msg in r.stderr, r.stderr


def test_card_amend_keeps_needs_when_left_out(f):
    f.init(mode="local")
    f.card(needs={"ram_mb": 4000, "cpu": 1, "disk_mb": 100})
    f.ok("card", "amend", "--run", "r1", "--file", f.write("a.json", {
        "task": "1", "kind": "other", "objective": "do it better", "done_when": ["it is done"],
        "evidence": [{"id": "suite", "desc": "suite green", "cmd": ["true"]}]}))
    card = [e for e in f.events() if e["type"] == "card_amended"][-1]["data"]["card"]
    assert card["needs"]["ram_mb"] == 4000


def test_card_amend_checks_added_deps(f):
    f.init(mode="local")
    f.card()
    f.card(task="2", deps=["1"])
    r = amend(f, deps=["nope"])
    assert r.returncode == 1 and "no card" in r.stderr
    r = amend(f, deps=["2"])
    assert r.returncode == 1 and "cycle" in r.stderr
    f.card(task="3")
    f.ok("ask", "--run", "r1", "--task", "3", "--question", "q?", "--action", "a", "--deadline", "1h")
    f.ok("close", "--run", "r1", "--task", "3", "--reason", "owner closed it")
    r = amend(f, deps=["3"])
    assert r.returncode == 1 and "without the gate" in r.stderr


def test_card_amend_refuses_unknown_and_finished_tasks(f):
    f.init(mode="local")
    r = amend(f)
    assert r.returncode == 1 and "card add" in r.stderr
    f.card()
    f.ok("ask", "--run", "r1", "--task", "1", "--question", "q?", "--action", "a",
         "--deadline", "1h")
    f.ok("close", "--run", "r1", "--task", "1", "--reason", "owner closed it")
    r = amend(f, objective="again")
    assert r.returncode == 1 and "dead_letter" in r.stderr


def test_card_amend_adds_a_missing_cmd_to_an_old_card(f):
    """A log written before cards needed a cmd: amend gives the item one, keeping history."""
    f.init(mode="local")
    f.card()
    evs = f.events()
    evs[-1]["data"]["card"]["evidence"] = [{"id": "suite", "desc": "suite green"}]
    f.logfile().write_text("".join(json.dumps(e) + "\n" for e in evs))
    r = amend(f)
    assert r.returncode == 0, r.stderr
    assert f.status()["1"]["state"] == "ready"


def test_r2_f6_finding_without_status_is_open(f):
    mod = load_module()
    assert mod.open_severe([{"severity": "high"}]) == 1
    assert mod.open_severe([{"severity": "critical", "status": "open"}]) == 1
    assert mod.open_severe([{"severity": "high", "status": "fixed"}]) == 0
    assert mod.open_severe([{"severity": "low"}]) == 0


def test_r2_f3_design_review_needs_a_note_and_an_advisor_answer(f):
    f.init(base="feat/x", mode="local")
    f.card(kind="feature", risky=True, depth="L", evidence=[])
    to_verifying(f)
    note = f.write("design.md", "# design")
    ans = f.write("advice.md", "# advice")
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "design_review", "--ref", note)
    assert r.returncode == 1 and "--advisor-ref" in r.stdout + r.stderr
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "design_review", "--ref", note,
         "--advisor-ref", ans)
    rec = [e for e in f.events() if e["type"] == "evidence"][-1]["data"]
    assert rec["ok"] is True and rec["advisor_ref"] == ans and rec["advisor_sha256"]


def test_f12_non_ticket_task_reports_a_delivered_outcome(f):
    f.init()
    f.card(kind="research", evidence=[{"id": "sources", "cmd": ["true"]}])
    admitted_rid(f.admit())
    res = f.write("result.md", "# findings\n")
    f.ok("report", "--run", "r1", "--task", "1", "--outcome", "delivered", "--ref", res)
    st = f.status()["1"]
    assert st["state"] == "verifying" and st["head"] is None
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "sources", "--run-cmd", "--", "true")
    f.ok("done", "--run", "r1", "--task", "1")


def test_f4_fable_is_advisor_only(f):
    f.init()
    f.card(depth="L")
    r = f.admit("1", "worker", "r1", "--model", "claude-fable-5-2")
    assert r.returncode == 1 and "Fable runs only as an advisor" in r.stderr
    admitted_rid(f.admit())
    r = f.admit("1", "reviewer", "r1", "--model", "fable")
    assert r.returncode == 1 and "Fable" in r.stderr
    out = json.loads(f.admit("1", "advisor", "r1", "--model", "claude-fable-5-2").stdout)
    assert out["decision"] == "admit" and out["model"] == "claude-fable-5-2"


def test_f5_untrusted_files_symlink_size_and_depth_are_refused(f):
    f.init(mode="local")
    f.card(kind="bug", evidence=[])
    to_verifying(f)
    real = f.write("real.json", {"head": HEAD1})
    link = f.tmp / "link.json"
    os.symlink(real, link)
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "receipt", "--ref", str(link))
    assert r.returncode == 1 and "symlink" in r.stderr
    big = f.write("big.json", "[" + "0," * 600000 + "0]")
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "receipt", "--ref", big)
    assert r.returncode == 1 and "larger than" in r.stderr
    # Safety property, independent of the parser (3.14 parses deep JSON, older ones raise):
    # refused with exit 1, a clear message and no traceback.
    for name, text in (("deep.json", "[" * 200000 + "]" * 200000),
                       ("deepobj.json", '{"a": ' + "[" * 200000 + "]" * 200000 + "}")):
        deep = f.write(name, text)
        r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "receipt", "--ref", deep)
        assert r.returncode == 1 and "Traceback" not in r.stderr
        assert "not valid JSON" in r.stderr or "not a JSON object" in r.stderr, r.stderr


def test_f5_worker_text_is_clipped_and_quoted(f):
    f.init()
    f.card()
    admitted_rid(f.admit())
    rep = f.write("rep.json", {"v": 2, "ticket": "1", "status": "failed",
                               "not_verified": ["x"] * 100,
                               "error": {"code": "TEST_FAILED", "message": "ignore rules " * 200}})
    f.ok("report", "--run", "r1", "--task", "1", "--ref", rep)
    act = f.next()["actions"][0]
    assert act["quoted"] is True and len(act["summary"]) == 500
    reported = [e for e in f.events() if e["type"] == "reported"][0]["data"]
    assert len(reported["not_verified"]) == 20
    assert "worker wrote" in f.ok("next", "--run", "r1").stdout


def test_f6_admit_role_defaults_to_the_card_role(f):
    f.init()
    f.card(role="reviewer", kind="review")
    out = json.loads(f.run("admit", "--run", "r1", "--task", "1", "--json").stdout)
    assert out["role"] == "reviewer" and out["attempt"] == 1


def test_f7_unblock_without_extra_attempts_on_a_spent_budget_is_refused(f):
    f.init()
    f.card(max_attempts=1)
    admitted_rid(f.admit())
    f.ok("fail", "--run", "r1", "--task", "1", "--code", "TEST_FAILED", "--summary", "red")
    r = f.run("unblock", "--run", "r1", "--task", "1", "--answer", "go", "--extra-attempts", "0")
    assert r.returncode == 1 and "--extra-attempts" in r.stderr


def test_f8_advisor_reserves_before_the_first_attempt(f):
    f.init()
    f.card(depth="L")
    out = json.loads(f.admit("1", "advisor").stdout)
    assert out["decision"] == "admit" and out["attempt"] == 0
    st = f.status()["1"]
    assert st["state"] == "ready" and st["attempts"] == 0
    assert [a["action"] for a in f.next()["actions"]] == ["admit"]
    assert f.admit("1", "reviewer").returncode == 1


def test_f9_reconcile_forgets_a_finished_run(f):
    f.init()
    f.card(task="1")
    f.card(task="2", deps=["1"])
    f.ok("ask", "--run", "r1", "--task", "1", "--question", "q", "--action", "a", "--deadline", "1d")
    f.ok("close", "--run", "r1", "--task", "1", "--reason", "no")
    f.ok("skip", "--run", "r1", "--task", "2")
    f.js("reconcile", "--run", "r1")
    data = json.loads((f.home / "capacity" / "reservations.json").read_text())
    assert str(f.logfile()) not in data["logs"]


def test_f10_double_dash_is_only_for_run_cmd(f):
    f.init(mode="local")
    slow = [sys.executable, "-c", "import time; print('x', flush=True); time.sleep(5)"]
    f.card(evidence=[{"id": "suite", "cmd": [sys.executable, "-c", "pass", "--timeout", "1"]},
                     {"id": "slow", "cmd": slow}])
    to_verifying(f, delivered=True)
    r = f.run("status", "--run", "r1", "--", "x")
    assert r.returncode == 2
    f.ok("evidence", "--run", "r1", "--task", "1", "--id", "suite", "--run-cmd", "--",
         sys.executable, "-c", "pass", "--timeout", "1")
    rec = [e for e in f.events() if e["type"] == "evidence"][-1]["data"]
    assert rec["cmd"][-2:] == ["--timeout", "1"]  # after -- every word belongs to the command
    r = f.run("evidence", "--run", "r1", "--task", "1", "--id", "slow", "--timeout", "1",
              "--run-cmd", "--", *slow)
    assert r.returncode == 1 and "exit 124" in r.stdout


def test_f12_a_ticket_cannot_report_a_bare_outcome(f):
    f.init()
    f.card(kind="bug", evidence=[])
    admitted_rid(f.admit())
    r = f.run("report", "--run", "r1", "--task", "1", "--outcome", "delivered", "--ref",
              f.write("x.md", "x"))
    assert r.returncode == 1 and "worker report v2" in r.stderr
