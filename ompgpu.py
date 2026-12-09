#!/usr/bin/env python3
"""Build, run and report OpenMP GPU-offload feature tests.

    python3 ompgpu.py run    [--config ID] [--filter TEXT] [--label NAME] [-j N]
    python3 ompgpu.py report
    python3 ompgpu.py list

A configuration (one table in compilers.toml) = compiler + flags + environment + how it is launched.
`run` writes results/<config>--<label>.json. `report` merges every results file
into results/REPORT.md, one column per file.
"""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys
import textwrap
import tomllib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import combos
import matrix
import perf
import report as report_mod

ROOT = Path(__file__).resolve().parent
TESTS = ROOT / "tests"
BUILD = ROOT / "build"
RESULTS = ROOT / "results"
RUN_TIMEOUT = 60
NOISE = re.compile(r"Wgcc-install-dir-libstdcxx")


# ---------------------------------------------------------------- test discovery
def parse_test(path, category):
    text = path.read_text()
    meta = {"trace": [], "env": {}, "flags": {}}
    for m in re.finditer(r"^[ \t]*!@[ \t]*([\w\-\[\]]+)[ \t]*:?[ \t]*(.*)$", text, re.M):
        key, val = m.group(1), m.group(2).strip()
        if key == "trace":
            meta["trace"].append(val)
        elif key == "env":
            k, _, v = val.partition("=")
            meta["env"][k.strip()] = v.strip()
        elif key.startswith("flags["):
            meta["flags"][key[6:-1]] = val.split()
        else:
            meta[key] = val or True
    # `!@ assumes: separate-memory offload`: what the checks need in order to mean anything.
    # `!@ trap`: a pattern whose answer depends on the memory mode; reported as observed, never pass/fail.
    # `!@ instead: [<test id>:] text`: what to write when this construct fails somewhere.
    meta["assumes"] = sorted(set(str(meta.get("assumes", "")).replace(",", " ").split()) - {"True"})
    unknown = set(meta["assumes"]) - {"separate-memory", "offload"}
    if unknown:
        sys.exit(f"{path}: unknown `!@ assumes` value(s) {sorted(unknown)}")
    snip = re.search(r"^[ \t]*!>>>[^\n]*\n(.*?)^[ \t]*!<<<", text, re.S | re.M)
    return {
        "id": f"{category}/{path.stem}",
        "category": category,
        "path": str(path),
        "title": meta.get("title", path.stem),
        "spec": meta.get("spec", ""),
        "meta": meta,
        "snippet": textwrap.dedent(snip.group(1)).rstrip() if snip else "",
    }


def load_tests(filt=None):
    tests = []
    for p in sorted(TESTS.rglob("*.F90")):
        if p.parent.name not in ("common", "extra"):  # extra/ holds additional compilation units
            tests.append(parse_test(p, p.parent.name))
    for p in matrix.generate(BUILD / "gen" / "matrix"):
        tests.append(parse_test(p, "matrix"))
    for p in combos.generate(BUILD / "gen" / "combo"):
        tests.append(parse_test(p, "combo"))
    for p in perf.generate(BUILD / "gen" / "perf"):
        tests.append(parse_test(p, "perf"))
    if filt:
        tests = [t for t in tests if filt in t["id"]]
    return tests


# ---------------------------------------------------------------- helpers
def sh(cmd, cwd, env=None, timeout=None):
    try:
        p = subprocess.run(cmd, cwd=cwd, env=env, timeout=timeout, capture_output=True, text=True, errors="replace")
        return p.returncode, p.stdout, p.stderr, False
    except subprocess.TimeoutExpired as e:
        dec = lambda b: b.decode(errors="replace") if isinstance(b, bytes) else (b or "")
        return -1, dec(e.stdout), dec(e.stderr), True
    except FileNotFoundError as e:
        return 127, "", str(e), False


def clean(text):
    """Drop known-noise lines and make paths repo-relative so results carry no machine-specific prefix."""
    text = text.replace(str(ROOT) + "/", "").replace(str(Path.home()), "~")
    return "\n".join(l for l in text.splitlines() if not NOISE.search(l))


def expand(p):
    return str(Path(p).expanduser())


# ---------------------------------------------------------------- run-time evidence
def parse_trace(kind, stderr):
    """Normalise a runtime's own account of what it did. None = no evidence available."""
    if kind == "nvnotify":
        t = {"launches": 0, "h2d_bytes": 0, "d2h_bytes": 0, "h2d_count": 0, "d2h_count": 0, "gpu_threads": 0}
        for line in stderr.splitlines():
            if line.startswith("launch CUDA kernel"):
                t["launches"] += 1
                m = re.search(r"grid=<<<(\d+),(\d+),(\d+)>>> block=<<<(\d+),(\d+),(\d+)>>>", line)
                if m:
                    g = [int(x) for x in m.groups()]
                    t["gpu_threads"] = max(t["gpu_threads"], g[0] * g[1] * g[2] * g[3] * g[4] * g[5])
            elif line.startswith(("upload CUDA data", "download CUDA data")):
                m = re.search(r"bytes=(\d+)", line)
                key = "h2d" if line.startswith("upload") else "d2h"
                t[key + "_bytes"] += int(m.group(1)) if m else 0
                t[key + "_count"] += 1
        return t
    if kind == "ompt":
        if "@@OMPT|init" not in stderr:
            return None
        t = {"launches": 0, "h2d_bytes": 0, "d2h_bytes": 0, "h2d_count": 0, "d2h_count": 0}
        for line in stderr.splitlines():
            f = line.split("|")
            if line.startswith("@@OMPT|submit"):
                t["launches"] += 1
            elif line.startswith("@@OMPT|dataop") and len(f) >= 4:
                op, nbytes = int(f[2]), int(f[3])
                if op in (2, 18):
                    t["h2d_bytes"] += nbytes
                    t["h2d_count"] += 1
                elif op in (3, 19):
                    t["d2h_bytes"] += nbytes
                    t["d2h_count"] += 1
        return t
    return None


OPS = {"<": lambda a, b: a < b, "<=": lambda a, b: a <= b, ">": lambda a, b: a > b,
       ">=": lambda a, b: a >= b, "==": lambda a, b: a == b, "!=": lambda a, b: a != b}


def eval_trace_asserts(exprs, trace):
    out = []
    for e in exprs:
        m = re.fullmatch(r"(\w+)\s*(<=|>=|==|!=|<|>)\s*(\d+)", e)
        if not m or trace is None or m.group(1) not in trace:
            out.append({"expr": e, "ok": None, "actual": None})
            continue
        actual = trace[m.group(1)]
        out.append({"expr": e, "ok": OPS[m.group(2)](actual, int(m.group(3))), "actual": actual})
    return out


def parse_stdout(stdout):
    r = {"checks": [], "behaviors": [], "memory": [], "info": {}, "done": False, "skip": ""}
    for line in stdout.splitlines():
        if not line.startswith("@@|"):
            continue
        f = line.split("|", 4)
        if f[1] == "DONE":
            r["done"] = True
        elif f[1] == "CHECK" and len(f) >= 4:
            r["checks"].append({"name": f[2], "ok": f[3] == "PASS", "detail": f[4] if len(f) > 4 else ""})
        elif f[1] == "BEHAVIOR" and len(f) >= 4:
            r["behaviors"].append({"name": f[2], "ok": f[3] == "PRESENT", "detail": f[4] if len(f) > 4 else ""})
        elif f[1] == "MEMORY" and len(f) >= 4:
            r["memory"].append({"name": f[2], "separate": f[3] == "SEPARATE", "detail": f[4] if len(f) > 4 else ""})
        elif f[1] == "SKIP" and len(f) >= 4:
            r["skip"] = f[3]
        elif f[1] == "INFO" and len(f) >= 4:
            r["info"][f[2]] = f[3]
    return r


# ---------------------------------------------------------------- per-configuration setup
MEMORY_MODES = ("separate", "shared", "host")


class Config:
    def __init__(self, cid, cfg):
        self.id = cid
        self.family = cfg.get("compiler", cid)
        self.memory = cfg.get("memory", "separate")
        self.offload = cfg.get("offload", True)
        if self.memory not in MEMORY_MODES or not isinstance(self.offload, bool):
            sys.exit(f"{cid}: memory must be one of {MEMORY_MODES} and offload true or false")
        if (self.memory == "host") == self.offload:
            sys.exit(f"{cid}: memory = \"host\" goes with offload = false, and only with it")
        self.observed_memory = ""
        self.fc = expand(cfg["fc"])
        self.flags = cfg.get("flags", [])
        self.trace = cfg.get("trace", "none")
        self.env = dict(cfg.get("env", {}))
        self.cfg = cfg
        self.dir = BUILD / cid
        self.kit = self.dir / "_kit"
        self.version = ""
        self.can_run = False
        self.probe = ""
        self.device = ""

    def run_env(self, extra=None, trace=True):
        env = dict(os.environ)
        if trace:
            env.update(self.env)
        if trace and self.trace == "ompt" and (self.kit / "libompt_trace.so").exists():
            env["OMP_TOOL_LIBRARIES"] = str(self.kit / "libompt_trace.so")
        env.update(extra or {})
        return env

    def setup(self):
        self.kit.mkdir(parents=True, exist_ok=True)
        rc, out, err, _ = sh([self.fc, "--version"], self.kit)
        if rc != 0:
            sys.exit(f"{self.id}: cannot run {self.fc}: {err.strip()}")
        lines = [l.strip() for l in clean(out + "\n" + err).splitlines() if l.strip()]
        self.version = next((l for l in lines if re.search(r"\d+\.\d+", l)), lines[0])
        dist = next((l for l in lines if "Distribution" in l), "")
        if dist:
            self.version += " / " + dist.lstrip("-> ")
        rc, out, err, _ = sh([self.fc, *self.flags, "-c", str(TESTS / "common" / "tk.F90")], self.kit)
        if rc != 0:
            sys.exit(f"{self.id}: test kit failed to compile:\n{err}")
        if self.trace == "ompt":
            # Copy just omp-tools.h: putting the compiler's whole include dir on gcc's path shadows libc headers.
            hdr = Path(expand(self.cfg.get("ompt_include", "."))) / "omp-tools.h"
            if hdr.exists():
                (self.kit / "omp-tools.h").write_bytes(hdr.read_bytes())
            rc, out, err, _ = sh(["gcc", "-shared", "-fPIC", "-I", ".", str(TESTS / "common" / "ompt_trace.c"),
                                  "-o", "libompt_trace.so"], self.kit)
            if rc != 0:
                print(f"{self.id}: OMPT tool failed to build; no run-time trace.\n{err}", file=sys.stderr)
        rc, out, err, _ = sh([self.fc, *self.flags, str(TESTS / "common" / "probe.F90"), "-o", "probe"], self.kit)
        if rc == 0:
            rc, out, err, _ = sh(["./probe"], self.kit, self.run_env(), 60)
            m = re.search(r"@@\|PROBE\|(\d+)\|([TF])\|static=(\w+)\|alloc=(\w+)", out)
            self.probe = m.group(0) if m else f"probe failed rc={rc}"
            on_device = bool(m and m.group(2) == "T")
            # An offloading configuration that cannot reach its device is built only. A host
            # configuration runs wherever the executable does.
            self.can_run = bool(m) and (on_device or not self.offload)
            if m:
                static, alloc = m.group(3), m.group(4)
                if not on_device:
                    self.observed_memory = "host"
                elif static == alloc:
                    self.observed_memory = static
                else:
                    self.observed_memory = f"mixed (static arrays {static}, allocatables {alloc})"
                if not self.offload and on_device:
                    self.observed_memory += " (offloads, though offload = false)"
        if self.can_run and self.cfg.get("device_cmd"):
            rc, out, err, _ = sh(self.cfg["device_cmd"], self.kit, timeout=20)
            self.device = out.strip().splitlines()[0] if rc == 0 and out.strip() else ""


def build_one(comp, test):
    d = comp.dir / test["id"]
    d.mkdir(parents=True, exist_ok=True)
    # `!@ flags[x]` applies when x is the compiler family or this configuration's id.
    flags = comp.flags + test["meta"]["flags"].get(comp.family, [])
    if comp.id != comp.family:
        flags = flags + test["meta"]["flags"].get(comp.id, [])
    # `!@ extra: extra/foo.F90` names further compilation units (modules first), relative to the test.
    extras = [str(Path(test["path"]).parent / e) for e in str(test["meta"].get("extra", "")).split() if e != "True"]
    cmd = [comp.fc, *flags, "-I", str(comp.kit), *extras, test["path"], str(comp.kit / "tk.o"), "-o", "test.exe"]
    exe = d / "test.exe"
    if exe.exists():
        exe.unlink()
    rc, out, err, timed_out = sh(cmd, d, timeout=600)
    return {"ok": rc == 0 and exe.exists(), "rc": rc, "flags": flags, "output": clean(out + err)[-6000:]}


def run_one(comp, test):
    d = comp.dir / test["id"]
    # `!@ no-trace`: run without the trace (it perturbs timing); the test must prove offload itself.
    traced = "no-trace" not in test["meta"]
    rc, out, err, timed_out = sh(["./test.exe"], d, comp.run_env(test["meta"]["env"], traced), RUN_TIMEOUT)
    r = parse_stdout(out)
    trace = parse_trace(comp.trace, err) if traced else None
    user_err = "\n".join(l for l in clean(err).splitlines()
                         if not l.startswith(("@@OMPT", "launch CUDA", "upload CUDA", "download CUDA")))
    r.update({"rc": rc, "timeout": timed_out, "trace": trace,
              "trace_asserts": eval_trace_asserts(test["meta"]["trace"], trace),
              "stderr": user_err[-2000:], "stdout_other": "\n".join(
                  l for l in out.splitlines() if not l.startswith("@@|"))[-1000:]})
    return r


def judge(test, comp, build, run):
    """Order matters: the earliest explanation that applies wins."""
    if not build["ok"]:
        return "COMPILE_FAIL"
    if run is None:
        return "BUILD_ONLY"
    assumes = test["meta"]["assumes"]
    if "offload" in assumes and not comp.offload:
        return "NA"  # the test is about a device other than the host; this configuration has none
    if run["timeout"]:
        return "TIMEOUT"
    if run["rc"] != 0 or not run["done"]:
        return "CRASH"
    if run["skip"]:
        return "SKIPPED"
    host_expected = "host-expected" in test["meta"]
    if comp.offload and run["trace"] is not None and run["trace"]["launches"] == 0 and not host_expected:
        return "HOST"
    if any(not c["ok"] for c in run["checks"]):
        return "WRONG"
    # Memory observations (tk_memory) hold only when host and device keep distinct copies. They are
    # pass/fail where the configuration promises separate memory, and a measurement everywhere else.
    mem = run["memory"]
    observing = bool(mem) and ("trap" in test["meta"] or
                               ("separate-memory" in assumes and comp.memory != "separate"))
    if mem and not observing and any(not m["separate"] for m in mem):
        return "WRONG"
    if any(not b["ok"] for b in run["behaviors"]):
        return "DEGRADED"
    if not observing and any(a["ok"] is False for a in run["trace_asserts"]):
        return "DEGRADED"  # transfer counts are not comparable once memory may be shared
    if observing:
        seen = {m["separate"] for m in mem}
        return "OBS_MIXED" if len(seen) == 2 else "OBS_SEPARATE" if seen == {True} else "OBS_SHARED"
    return "PASS"


# ---------------------------------------------------------------- commands
def cmd_run(args):
    cfg = tomllib.loads((ROOT / "compilers.toml").read_text())
    ids = [args.config] if args.config else list(cfg)
    tests = load_tests(args.filter)
    if not tests:
        sys.exit("no tests match")
    RESULTS.mkdir(exist_ok=True)
    for cid in ids:
        if cid not in cfg:
            sys.exit(f"unknown configuration {cid}; have {list(cfg)}")
        comp = Config(cid, cfg[cid])
        comp.setup()
        where = (comp.device or "device") if comp.offload else "the host CPU"
        print(f"[{cid}] {comp.version}\n[{cid}] probe: {comp.probe}; "
              f"{'running tests on ' + where if comp.can_run else 'no usable device: build only'}")
        if comp.can_run and comp.observed_memory != comp.memory:
            print(f"[{cid}] MEMORY MODE MISMATCH: configured {comp.memory}, observed {comp.observed_memory}")
        with ThreadPoolExecutor(args.jobs) as ex:
            builds = list(ex.map(lambda t: build_one(comp, t), tests))
        records, counts = [], {}
        for test, build in zip(tests, builds):
            run = run_one(comp, test) if (build["ok"] and comp.can_run) else None  # serial: timing tests
            status = judge(test, comp, build, run)
            counts[status] = counts.get(status, 0) + 1
            if status not in ("PASS", "BUILD_ONLY", "SKIPPED", "NA") and not status.startswith("OBS_"):
                print(f"[{cid}] {status:12s} {test['id']}")
            records.append({k: test[k] for k in ("id", "category", "title", "spec", "snippet")}
                           | {"kind": test["meta"].get("kind", ""), "oracle": test["meta"].get("oracle", ""),
                              "item": test["meta"].get("item", ""), "decl": test["meta"].get("decl", ""),
                              "clauses": test["meta"].get("clauses", ""), "base": test["meta"].get("base", ""),
                              "assumes": test["meta"]["assumes"], "trap": "trap" in test["meta"],
                              "instead": test["meta"].get("instead", ""),
                              "status": status, "build": build, "run": run})
        out = {"config": cid, "compiler": comp.family, "label": args.label, "version": comp.version,
               "flags": comp.flags, "memory": comp.memory, "offload": comp.offload,
               "observed_memory": comp.observed_memory if comp.can_run else "", "trace": comp.trace,
               "ran": comp.can_run, "device": comp.device, "probe": comp.probe,
               "date": datetime.date.today().isoformat(), "partial": bool(args.filter), "tests": records}
        dest = RESULTS / f"{cid}--{args.label}.json"
        if args.filter and dest.exists():  # merge a filtered run into the existing file
            old = json.loads(dest.read_text())
            new_ids = {r["id"] for r in records}
            live = {t["id"] for t in load_tests()}  # drop records of tests that no longer exist
            out["tests"] = sorted([r for r in old["tests"] if r["id"] not in new_ids and r["id"] in live] + records,
                                  key=lambda r: r["id"])
            out["partial"] = old.get("partial", False)
        dest.write_text(json.dumps(out, indent=1))
        print(f"[{cid}] {counts} -> {dest.relative_to(ROOT)}")
    cmd_report(args)


def cmd_report(args):
    runs = [json.loads(p.read_text()) for p in sorted(RESULTS.glob("*--*.json"))]
    # Columns that executed come first, offloading ones before host ones.
    runs.sort(key=lambda r: (not r["ran"], not r.get("offload", True)))
    if not runs:
        sys.exit("no results; run first")
    dest = RESULTS / "REPORT.md"
    dest.write_text(report_mod.render(runs))
    print(f"report -> {dest.relative_to(ROOT)}")


def cmd_list(args):
    for t in load_tests(args.filter):
        print(f"{t['id']:48s} {t['title']}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name, fn in (("run", cmd_run), ("report", cmd_report), ("list", cmd_list)):
        p = sub.add_parser(name)
        p.set_defaults(fn=fn)
        p.add_argument("--filter", help="only tests whose id contains this text")
        if name == "run":
            p.add_argument("--config", "--compiler", dest="config",
                           help="one configuration id from compilers.toml (default: all)")
            p.add_argument("--label", default="local", help="names this machine in the results file")
            p.add_argument("-j", "--jobs", type=int, default=8, help="parallel compiles")
    args = ap.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()
