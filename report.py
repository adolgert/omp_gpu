"""Render results as one Markdown report aimed at a reader choosing which OpenMP constructs to use."""
import re

SHORT = {"PASS": "ok", "DEGRADED": "DEGRADED", "WRONG": "WRONG", "HOST": "HOST", "CRASH": "CRASH",
         "TIMEOUT": "TIMEOUT", "COMPILE_FAIL": "NOCOMPILE", "BUILD_ONLY": "built", "SKIPPED": "skipped",
         "NA": "n/a", "OBS_SEPARATE": "obs:separate", "OBS_SHARED": "obs:shared", "OBS_MIXED": "obs:mixed",
         None: "-"}

KEY = """| Status | Meaning |
|---|---|
| ok | Compiled, ran in this configuration, every check passed, intended behaviour observed. |
| DEGRADED | Correct results, but the feature's intended effect was absent (for example `nowait` ran synchronously). |
| WRONG | Ran and produced values that contradict the OpenMP semantics the test encodes. |
| HOST | An offloading configuration ran the test, but the runtime trace shows no kernel was launched: silent host fallback. |
| CRASH / TIMEOUT | Run-time failure. |
| NOCOMPILE | Compiler or linker rejected the program. |
| skipped | The test ran and found the machine cannot exercise the feature (reason given under Feature tests). |
| built | Compiled and linked; not run because this machine has no matching GPU. Says nothing about run-time behaviour. |
| n/a | The test checks that code ran on a device other than the host, and this configuration does not offload. Still compiled. |
| obs:separate / obs:shared / obs:mixed | Not pass or fail. The test checks an effect that exists only when host and device hold distinct copies (or is a `portable/trap_*` pattern), and this is what was observed: distinct copies, one copy, or some of each. |"""

FAIL = ("DEGRADED", "WRONG", "HOST", "CRASH", "TIMEOUT", "COMPILE_FAIL")
OBS = ("OBS_SEPARATE", "OBS_SHARED", "OBS_MIXED")


def col_name(run):
    return f"{run.get('config', run['compiler'])}@{run['label']}"


def evidence(rec):
    """One line saying why a test is not ok."""
    st, b, r = rec["status"], rec["build"], rec["run"]
    if st == "COMPILE_FAIL":
        lines = [l.strip() for l in b["output"].splitlines() if l.strip()]
        key = [l for l in lines if any(w in l.lower() for w in ("error", "not yet implemented", "failed to translate", "-s-"))]
        return "compiler: `" + " / ".join((key or lines[-3:])[:3])[:400] + "`"
    if r is None:
        return ""
    parts = []
    if st == "TIMEOUT":
        parts.append("no result within the time limit")
    if st == "CRASH":
        tail = [l.strip() for l in (r["stderr"] + "\n" + r["stdout_other"]).splitlines() if l.strip()]
        key = [l for l in tail if "error" in l.lower()] or tail[-2:]
        parts.append(f"exit code {r['rc']}" + (f": `{' / '.join(key[:2])[:300]}`" if key else ""))
    if st == "HOST":
        parts.append("runtime trace recorded 0 kernel launches")
    for c in r["checks"]:
        if not c["ok"]:
            parts.append(f"check `{c['name']}` failed" + (f" ({c['detail']})" if c["detail"] else ""))
    if st == "WRONG":
        for m in r.get("memory", []):
            if not m["separate"]:
                parts.append(f"check `{m['name']}` failed: host and device shared one copy" +
                             (f" ({m['detail']})" if m["detail"] else ""))
    for bh in r["behaviors"]:
        if not bh["ok"]:
            parts.append(f"behaviour `{bh['name']}` absent" + (f" ({bh['detail']})" if bh["detail"] else ""))
    for a in r["trace_asserts"]:
        if a["ok"] is False:
            parts.append(f"trace expected `{a['expr']}`, measured {a['actual']}")
    return "; ".join(parts)


def measured(rec):
    """Measurements worth showing even when the test passes."""
    r = rec["run"]
    if not r:
        return ""
    bits = [f"{k}={v}" for k, v in r["info"].items()]
    bits += [f"{b['name']}: {b['detail']}" for b in r["behaviors"] if b["ok"] and b["detail"]]
    return "; ".join(bits)


def combo_groups(cbad, cols, by, meta, status):
    """Clause-combination failures that share configuration, status, directive and (normalised) evidence."""
    groups = {}
    for i in cbad:
        for c in cols:
            if i in by[c] and status(c, i) in FAIL:
                ev = re.sub(r"\S*combo/\S+?\.F90", "<file>", evidence(by[c][i]))
                ev = re.sub(r"nvkernel_\w+|/tmp/\S+|\b\d+:\d+\b|: \d+\)|=\s*-?\d\.\d+E[+-]\d+", "..", ev)
                groups.setdefault((c, status(c, i), meta[i].get("base", ""), ev), []).append(i)
    lines = []
    for (c, st, base, ev), members in groups.items():
        sets = [set(meta[i]["clauses"].split()) for i in members]
        common = sorted(set.intersection(*sets))
        line = f"- **{c}: {SHORT[st]}** in {len(members)} programs on `{base}`"
        if common:
            line += ", all containing " + " + ".join(f"`{n}`" for n in common)
        if len(members) <= 4:
            line += " (" + "; ".join(meta[i]["clauses"] for i in members) + ")"
        lines.append((line, ev))
    return lines


def portable_subset(runs, cols, by, meta, ids, status):
    """What a single source can rely on. Only tests that executed count as evidence; `built` never does."""
    ran = [c for c, r in zip(cols, runs) if r["ran"]]
    idle = [c for c, r in zip(cols, runs) if not r["ran"]]
    cell = lambda c, i: SHORT[status(c, i)]

    def kind_of(i):
        sts = [status(c, i) for c in cols]
        if any(s in FAIL for s in sts):
            return "fail"
        live = [status(c, i) for c in ran]
        if meta[i].get("trap") or any(s in OBS for s in live):
            return "mode"
        return "pass" if "PASS" in live else "unknown"

    def gaps(i):
        """Configurations where this test produced no run-time evidence."""
        return [f"{c}: {cell(c, i)}" for c in cols if status(c, i) in ("BUILD_ONLY", "SKIPPED", "NA", None)]

    def instead(i):
        text = meta[i].get("instead") or ""
        if not text or text is True:
            return "no tested alternative"
        m = re.match(r"([\w\-]+/[\w\-+]+):\s*(.*)", text)
        if not m:
            return text
        ref, what = m.groups()
        if ref not in meta:
            return f"{what} (`{ref}`: no result)"
        sts = [status(c, ref) for c in ran]
        if sts and all(s == "PASS" for s in sts):
            verdict = "ok in every executed configuration"
        else:
            verdict = "; ".join(f"{c}: {cell(c, ref)}" for c in ran)
        return f"{what} (`{ref}`: {verdict})"

    k = {i: kind_of(i) for i in ids}
    hand = [i for i in ids if meta[i]["category"] not in ("matrix", "combo", "perf")]
    port = [i for i in hand if meta[i]["category"] == "portable" and not meta[i].get("trap")]
    traps = [i for i in hand if meta[i].get("trap")]
    mat = [i for i in ids if meta[i]["category"] == "matrix"]
    combo = [i for i in ids if meta[i]["category"] == "combo"]
    out = ["## Portable subset", "",
           "What one source can use in every configuration, judged only from tests that executed. "
           "Timing tests are left out (see Performance measurements)."]
    modes = {}
    for c, r in zip(cols, runs):
        if r["ran"]:
            modes.setdefault(r.get("observed_memory") or "not measured", []).append(c)
    out += ["", "Run-time evidence comes from: " +
            "; ".join(f"{m} memory ({', '.join(cs)})" for m, cs in modes.items()) + "."]
    if not any(m.startswith(("shared", "mixed")) for m in modes):
        out.append("No configuration with a device that shares host memory has run, so that mode is covered only "
                   "by the host configurations, where every map is also a no-op.")
    for c in idle:
        n_rej = sum(1 for i in ids if status(c, i) == "COMPILE_FAIL")
        out.append(f"**{c} executed nothing** ({sum(1 for i in ids if status(c, i) == 'BUILD_ONLY')} programs "
                   f"built, {n_rej} rejected). Everything below is unverified for it except the rejections.")

    # ---- patterns written to be portable
    out += ["", "### Patterns written to work everywhere (`portable/`)", "",
            "Each must be `ok` in every configuration. Code is under Verified patterns, or under Findings if it failed.",
            "", "| Pattern | " + " | ".join(cols) + " | What it does |", "|---|" + "---|" * len(cols) + "---|"]
    for i in port:
        mark = "**" if k[i] == "fail" else ""
        out.append(f"| {mark}{i}{mark} | " + " | ".join(cell(c, i) for c in cols) + f" | {meta[i]['title']} |")

    # ---- fails somewhere
    fails = [i for i in hand if k[i] == "fail"]
    out += ["", f"### Fails in at least one configuration ({len(fails)} feature tests)", "",
            "Do not build a design on these. Evidence for each is under Findings.", "",
            "| Construct | Not ok in | ok in | Use instead |", "|---|---|---|---|"]
    for i in fails:
        no = "; ".join(f"{c}: {cell(c, i)}" for c in cols if status(c, i) in FAIL)
        yes = ", ".join(c for c in ran if status(c, i) == "PASS") or "-"
        out.append(f"| `{i}`: {meta[i]['title']} | {no} | {yes} | {instead(i)} |")
    mfail = [i for i in mat if k[i] == "fail"]
    if mat:
        rows = {}
        for i in mfail:
            for c in cols:
                if status(c, i) in FAIL:
                    rows.setdefault((meta[i]["kind"], c, status(c, i)), []).append(meta[i]["oracle"])
        kinds = list(dict.fromkeys(meta[i]["kind"] for i in mat))
        clean = [kd for kd in kinds if all(k[i] != "fail" for i in mat if meta[i]["kind"] == kd)]
        out += ["", f"Data-mapping matrix: {len(mfail)} of {len(mat)} cells fail somewhere."]
        out += [f"- `{kd}` with {', '.join(f'`{o}`' for o in os)}: **{c}: {SHORT[st]}**" for (kd, c, st), os in rows.items()]
        out.append("- Kinds of object with no failing cell: " + ", ".join(f"`{kd}`" for kd in clean) + ".")
    cfail = [i for i in combo if k[i] == "fail"]
    if combo:
        out += ["", f"Clause combinations: {len(cfail)} of {len(combo)} programs fail somewhere."]
        out += [line for line, ev in combo_groups(cfail, cols, by, meta, status)]

    # ---- depends on the memory mode
    out += ["", "### Answer depends on the memory mode", "",
            "These patterns compile and run everywhere and give different answers depending on whether host and "
            "device share memory. `obs:separate` = two copies were observed; `obs:shared` = one.", ""]
    for i in traps:
        out.append(f"- **{meta[i]['title'].replace('TRAP: ', '')}** (`{i}`). " +
                   "; ".join(f"{c}: {cell(c, i)}" for c in cols) + f". Write instead: {instead(i)}.")
        if meta[i]["snippet"]:
            out += ["", "  ```fortran"] + ["  " + l for l in meta[i]["snippet"].splitlines()] + ["  ```", ""]
    dep = [i for i in ids if k[i] == "mode" and not meta[i].get("trap")]
    if dep:
        names = {}
        for i in dep:
            for c in ran:
                r = by[c][i]["run"] if i in by[c] else None
                for m in (r or {}).get("memory", []):
                    key = (i if meta[i]["category"] != "matrix" else f"matrix `{meta[i]['oracle']}` (every kind of object)")
                    names.setdefault(key, {}).setdefault(m["name"], {}).setdefault(c, set()).add(
                        "separate" if m["separate"] else "shared")
        out += ["", f"{len(dep)} further tests pass with separate memory and contain a check that can hold only "
                "there. The checked effect, and what each executed configuration showed:", ""]
        for key, checks in names.items():
            for name, per in checks.items():
                seen = "; ".join(f"{c}: {'/'.join(sorted(v))}" for c, v in per.items())
                out.append(f"- {key if key.startswith('matrix') else '`' + key + '`'}: `{name}` ({seen})")

    # ---- passes wherever it ran
    good = [i for i in hand if k[i] == "pass" and i not in port]
    out += ["", f"### ok in every configuration that executed ({len(good)} feature tests)", "",
            "A configuration named after a test produced no run-time evidence for it.", ""]
    for i in good:
        g = [x for x in gaps(i) if not x.startswith(tuple(idle))]
        out.append(f"- `{i}`: {meta[i]['title']}" + (f" [{'; '.join(g)}]" if g else ""))
    if mat:
        n = sum(1 for i in mat if k[i] == "pass")
        out += ["", f"Data-mapping matrix: {n} of {len(mat)} cells are ok in every configuration that executed "
                f"({sum(1 for i in mat if k[i] == 'mode')} more are memory-mode dependent, above)."]
    if combo:
        n = sum(1 for i in combo if k[i] == "pass")
        out.append(f"Clause combinations: {n} of {len(combo)} programs are ok in every configuration that executed.")

    # ---- unknown
    out += ["", "### No run-time evidence", ""]
    for c in idle:
        out.append(f"- {c}: all {sum(1 for i in ids if i in by[c])} programs. `built` is not a pass.")
    for c in ran:
        for i in hand:
            st = status(c, i)
            if st == "SKIPPED":
                out.append(f"- {c}: `{i}` skipped itself: {by[c][i]['run']['skip']}")
            elif st == "NA":
                out.append(f"- {c}: `{i}` needs a device other than the host")
            elif st is None:
                out.append(f"- {c}: `{i}` not in the results file")
    unknown = [i for i in ids if k[i] == "unknown"]
    if unknown:
        out.append(f"- Executed nowhere: " + ", ".join(f"`{i}`" for i in unknown))
    return out


def render(runs):
    cols = [col_name(r) for r in runs]
    by = {c: {t["id"]: t for t in r["tests"]} for c, r in zip(cols, runs)}
    ids, meta = [], {}
    for r in runs:
        for t in r["tests"]:
            if t["id"] not in meta:
                ids.append(t["id"])
                meta[t["id"]] = t
    ids.sort()
    status = lambda c, i: by[c][i]["status"] if i in by[c] else None
    hand = [i for i in ids if meta[i]["category"] not in ("matrix", "combo")]
    perf = [i for i in ids if meta[i]["category"] == "perf"]
    combo = [i for i in ids if meta[i]["category"] == "combo"]
    mat = [i for i in ids if meta[i]["category"] == "matrix"]
    out = ["# OpenMP offload from one Fortran source: what each configuration actually does", "",
           "Generated by `python3 ompgpu.py run`. Each row is one program that tests one feature and "
           "verifies it by observation (host/device value divergence, timing, the runtime's own "
           "launch/transfer trace), not by successful compilation. Each column is one configuration: "
           "compiler + flags + environment.", "", "## Configurations", "",
           "| Column | Compiler | Flags | Offloads | Memory: configured | Memory: observed | Executed on | Date |",
           "|---|---|---|---|---|---|---|---|"]
    for c, r in zip(cols, runs):
        offload = r.get("offload", True)
        if not r["ran"]:
            where = "not executed (no matching GPU): build results only"
        else:
            where = (r["device"] or "GPU") if offload else "host CPU"
        want, seen = r.get("memory", "separate"), r.get("observed_memory", "")
        if not r["ran"]:
            seen = "-"
        elif seen != want:
            seen = f"**{seen or 'not measured'} (MISMATCH)**"
        out.append(f"| {c} | {r['version']} | `{' '.join(r['flags'])}` | {'yes' if offload else 'no'} | {want} | "
                   f"{seen} | {where} | {r['date']} |")
    out += ["", "Memory observed: a probe program lets the device overwrite data mapped `to` and looks at whether "
            "the host's copy changed. `host` = the target region ran on the CPU itself.", ""]
    out += portable_subset(runs, cols, by, meta, ids, status)
    out += ["", "## Status key", "", KEY, "", "## Totals", "", "| Column | " + " | ".join(SHORT[s] for s in SHORT if s) + " |",
            "|---|" + "---|" * (len(SHORT) - 1)]
    for c in cols:
        cnt = {}
        for i in ids:
            cnt[status(c, i)] = cnt.get(status(c, i), 0) + 1
        out.append(f"| {c} | " + " | ".join(str(cnt.get(s, 0)) for s in SHORT if s) + " |")

    # ---- problems first: that is what changes a design decision
    bad = [i for i in ids if any(status(c, i) in FAIL for c in cols)]
    out += ["", f"## Findings: {len(bad)} tests not ok in at least one configuration", ""]
    if not bad:
        out.append("None.")
    for i in [i for i in bad if i in hand]:
        m = meta[i]
        out.append(f"### {i}")
        out.append(f"Tested: {m['title']}." + (f" (OpenMP {m['spec']})" if m["spec"] else ""))
        for c in cols:
            if i in by[c]:
                ev = evidence(by[c][i])
                out.append(f"- **{c}: {SHORT[status(c, i)]}**" + (f": {ev}" if ev else ""))
        if m["snippet"]:
            out += ["", "```fortran", m["snippet"], "```"]
        out.append("")
    mbad = [i for i in bad if meta[i]["category"] == "matrix"]
    if mbad:
        out += ["### Data-mapping matrix cells",
                "Code for each behaviour and declaration for each kind are listed under the matrix below.", ""]
        for i in mbad:
            m = meta[i]
            for c in cols:
                if i in by[c] and status(c, i) in FAIL:
                    out.append(f"- `{m['kind']}` x `{m['oracle']}` (item `{m['item']}`), **{c}: "
                               f"{SHORT[status(c, i)]}**: {evidence(by[c][i])}")
        out.append("")

    cbad = [i for i in bad if meta[i]["category"] == "combo"]
    if cbad:
        out += ["### Clause combinations", "Grouped by identical failure. Template under Clause combinations below.", ""]
        out += [f"{line}: {ev}" for line, ev in combo_groups(cbad, cols, by, meta, status)]
        out.append("")

    # ---- feature tests
    out += ["## Feature tests", "", "| Test | OpenMP | " + " | ".join(cols) + " | What is verified |",
            "|---|---|" + "---|" * len(cols) + "---|"]
    for i in hand:
        m = meta[i]
        out.append(f"| {i} | {m['spec']} | " + " | ".join(SHORT[status(c, i)] for c in cols) + f" | {m['title']} |")
    skips = [(i, c, by[c][i]["run"]["skip"]) for i in hand for c in cols
             if i in by[c] and status(c, i) == "SKIPPED"]
    if skips:
        out += ["", "Skipped:"] + [f"- {i} on {c}: {why}" for i, c, why in skips]

    # ---- performance
    if perf:
        out += ["", "## Performance measurements", "",
                "Timings from this run on the hardware named under Runs. Compare forms within a column; "
                "do not compare columns from different machines.", ""]
        for i in perf:
            out.append(f"- **{i}**: {meta[i]['title']}")
            for c in cols:
                r = by[c][i]["run"] if i in by[c] else None
                if r and r["info"]:
                    out.append(f"  - {c}: " + "; ".join(f"{k}={v}" for k, v in r["info"].items()))
                elif i in by[c]:
                    out.append(f"  - {c}: {SHORT[status(c, i)]}")

    # ---- clause combinations
    if combo:
        bases = []
        for i in combo:
            if meta[i].get("base", "") not in bases:
                bases.append(meta[i].get("base", ""))
        out += ["", "## Clause combinations", "",
                f"Every 3-way combination of the clauses legal on each combined loop directive ({len(combo)} programs, "
                "`combo/<directive>__<a>+<b>+<c>`). `simd` means the `... do simd` form; `enclosing_data` means the "
                "arrays are mapped by a surrounding `target data`. Failures are grouped under Findings.", ""]
        for bname in bases:
            mem = [i for i in combo if meta[i].get("base", "") == bname]
            names = sorted({n for i in mem for n in meta[i]["clauses"].split()})
            out.append(f"- `{bname}` ({len(mem)} programs): " + ", ".join(f"`{n}`" for n in names))
        out += ["", "| Column | Directive | " + " | ".join(SHORT[s] for s in SHORT if s) + " |",
                "|---|---|" + "---|" * (len(SHORT) - 1)]
        for c in cols:
            for bname in bases:
                cnt = {}
                for i in combo:
                    if meta[i].get("base", "") == bname:
                        cnt[status(c, i)] = cnt.get(status(c, i), 0) + 1
                out.append(f"| {c} | `{bname}` | " + " | ".join(str(cnt.get(s, 0)) for s in SHORT if s) + " |")
        ex = next((i for i in combo if meta[i].get("clauses") == "collapse reduction private"), combo[0])
        out += ["", f"Example (`{meta[ex].get('clauses')}` on `{meta[ex].get('base')}`):", "", "```fortran",
                meta[ex]["snippet"], "```"]

    # ---- matrix
    if mat:
        kinds, oracles = [], []
        for i in mat:
            if meta[i]["kind"] not in kinds:
                kinds.append(meta[i]["kind"])
            if meta[i]["oracle"] not in oracles:
                oracles.append(meta[i]["oracle"])
        cell = {(meta[i]["kind"], meta[i]["oracle"]): i for i in mat}
        out += ["", "## Data-mapping matrix", "",
                "Rows: kind of Fortran object. Columns: mapping behaviour. Each cell is a separate program "
                "(`matrix/<kind>__<behaviour>`). `-` = combination not generated.", ""]
        for c in cols:
            out += [f"**{c}**", "", "| Kind | Mapped item | " + " | ".join(oracles) + " |",
                    "|---|---|" + "---|" * len(oracles)]
            for k in kinds:
                any_id = next(cell[(k, o)] for o in oracles if (k, o) in cell)
                row = [SHORT[status(c, cell[(k, o)])] if (k, o) in cell else "-" for o in oracles]
                out.append(f"| {k} | `{meta[any_id]['item']}` | " + " | ".join(row) + " |")
            out.append("")
        out += ["Declarations used:", ""]
        for k in kinds:
            any_id = next(cell[(k, o)] for o in oracles if (k, o) in cell)
            out.append(f"- {k}: `{meta[any_id]['decl']}`")
        out += ["", "What each behaviour column runs (shown for `alloc_1d`, item `a`):", ""]
        for o in oracles:
            i = cell.get(("alloc_1d", o))
            if i:
                out += [f"`{o}`: {meta[i]['title'].split(':')[0]}", "", "```fortran", meta[i]["snippet"], "```", ""]

    # ---- patterns that work, with code
    good = [i for i in hand if i not in bad and i not in perf and not meta[i].get("trap")]
    out += ["## Verified patterns", "",
            "Feature tests with no failure on any column. A column marked `built` above has only been compiled. "
            "`obs:` and `n/a` are explained in the status key.", ""]
    for i in good:
        m = meta[i]
        cols_state = ", ".join(f"{c}: {SHORT[status(c, i)]}" for c in cols)
        out.append(f"### {i}")
        out.append(f"{m['title']}. [{cols_state}]")
        for c in cols:
            ms = measured(by[c][i]) if i in by[c] else ""
            if ms:
                out.append(f"- {c} measured: {ms}")
        if m["snippet"]:
            out += ["", "```fortran", m["snippet"], "```"]
        out.append("")
    return "\n".join(out) + "\n"
