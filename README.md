# OpenMP GPU offload feature tests for Fortran compilers

Tests what `nvfortran` and `amdflang` actually do with each OpenMP `target` feature, on a GPU and on
the CPU, and writes a report meant to be read by whoever (or whatever) is designing code that must
run from one source on all of them.

A test passes only if the feature is observed to work. Compiling is not enough.

## Configurations

Each report column is a configuration: compiler + flags + environment. `compilers.toml` has one
table per configuration, and the table name is its id. Besides the compiler and flags, each states
what it is expected to be:

- `memory = "separate" | "shared" | "host"`: distinct host and device copies, a device that addresses
  host memory, or target regions running on the CPU itself.
- `offload = true | false`: whether target regions are expected to leave the host.

Before the tests, a probe program measures the memory mode (the device overwrites `map(to:)` data and
the host looks at its own copy). The report shows configured and observed side by side and marks a
mismatch. Configurations defined now: `nvfortran` and `amdflang` (GPU, separate memory),
`nvfortran-cpu` (`-mp=multicore`) and `amdflang-cpu` (`-fopenmp` with no offload architecture).

## Use

    python3 ompgpu.py run                       # every configuration in compilers.toml, then the report
    python3 ompgpu.py run --config nvfortran    # one configuration
    python3 ompgpu.py run --filter nowait       # tests whose id contains "nowait"
    python3 ompgpu.py report                    # rebuild results/REPORT.md from results/*.json
    python3 ompgpu.py list

Needs Python 3.11+ (standard library only) and `gcc` (to build the OMPT trace tool).

Output:

- `results/REPORT.md`: the report. First the portable subset (what works in every configuration that
  executed, what fails somewhere and what to write instead, what depends on the memory mode, what has
  no run-time evidence), then findings, the feature table, the data-mapping matrix, and working code
  for every feature that passed.
- `results/<config>--<label>.json`: full evidence per test (compiler output, checks, trace counts).

## Running on another machine (the AMD GPU)

1. Copy the repository (not `build/`).
2. Edit `compilers.toml`: set `fc` and `ompt_include` to the local install and `--offload-arch` to the GPU.
3. `python3 ompgpu.py run --config amdflang --label <machine-name>`
4. Copy `results/amdflang--<machine-name>.json` back here and run `python3 ompgpu.py report`.
   Each results file becomes one column.

If an offloading configuration finds no usable GPU, tests are built but not run and are reported as
`built`. A configuration with `offload = false` runs wherever its executables do.

## How a test is judged

Each test is one program that prints its own checks. The harness combines three sources of evidence:

1. **Checks inside the program.** Mostly host/device divergence: make the two copies differ, then
   see which values each side observes. Timing for asynchrony. `omp_target_is_present`, thread and
   team counts where they apply.
2. **The runtime's trace**, collected outside the program: kernel launches and bytes moved in each
   direction. nvfortran: `NV_ACC_NOTIFY`. amdflang: an OMPT tool (`tests/common/ompt_trace.c`).
   In an offloading configuration, a run with zero launches is reported as `HOST` regardless of what
   the program printed. Configurations with `offload = false` have no trace and no `HOST` verdict.
3. **Compiler and linker output** for anything rejected.

Statuses, in the order they are decided: `COMPILE_FAIL`, `BUILD_ONLY`, `NA` (the test is about a
device other than the host and the configuration does not offload), `TIMEOUT`, `CRASH`, `SKIPPED`,
`HOST`, `WRONG` (a correctness check failed), `DEGRADED` (correct, but the intended effect such as
asynchrony was absent, or the trace contradicts the expectation), `OBS_SEPARATE` / `OBS_SHARED` /
`OBS_MIXED` (below), `PASS`.

### Checks that depend on the memory mode

Many data tests prove a mapping behaviour by making the host and device copies differ. Such a check
can only hold when there are two copies. It is written with `tk_memory` instead of `tk_check`, and the
test carries `!@ assumes: separate-memory`.

- Where the configuration says `memory = "separate"`, a `tk_memory` observation of one shared copy is
  `WRONG`, as before.
- Anywhere else the test is not pass/fail. It reports `obs:separate`, `obs:shared` or `obs:mixed`,
  which shows the memory mode actually in effect for that kind of data. Its ordinary `tk_check`s
  still have to pass.

`!@ assumes: offload` marks a test whose checks are "this ran on a device other than the host". It is
still compiled where `offload = false`, and reported `n/a`. Use it only for that: a construct that
stops working on the CPU (for example the `omp_target_alloc` family) is a finding, not `n/a`.

### Portable patterns and traps

`tests/portable/` holds patterns a real code would use, written so the answer is the same with
separate memory, shared memory and on the CPU. They must be `ok` in every configuration.

`tests/portable/trap_*.F90` carry `!@ trap`: plausible code whose answer depends on the memory mode.
They are never pass/fail; every configuration reports what it observed, and the report lists them
as things to avoid together with their `!@ instead` text.

## Writing a test

Put `tests/<category>/<name>.F90`. Use module `tk` (`tests/common/tk.F90`):

    !@ title: one line saying what is verified
    !@ spec: 5.0
    !@ trace: launches >= 1           (optional, repeatable; also h2d_bytes, d2h_bytes, h2d_count, d2h_count)
    !@ env: NAME=value                (optional)
    !@ host-expected                  (optional: zero launches is not a failure)
    !@ flags[amdflang]: -some-flag    (optional extra flags; the name is a compiler family or a configuration id)
    !@ assumes: separate-memory       (optional; also `offload`; see above)
    !@ trap                           (optional: answer depends on the memory mode by design)
    !@ instead: <test id>: text       (optional: what to write if this construct fails somewhere; the report
                                       shows how the named test fared. The test id may be left out.)
    !@ extra: extra/mod.F90           (optional further source files, compiled as separate units)
    program t
      use tk
      ...
      !>>>
      ... the lines shown in the report as the code example ...
      !<<<
      call tk_check('name', condition, 'detail')        ! wrong answer if false
      call tk_memory('name', condition, 'detail')       ! true only with distinct host and device copies
      call tk_behavior('name', condition, 'detail')     ! DEGRADED if false
      call tk_info('key', 'value')
      call tk_done()
    end program

One feature per test. Keep arrays large relative to scalars when asserting on transfer bytes.

The data-mapping matrix (`matrix.py`) generates one program per (kind of Fortran object) x
(mapping behaviour). Add a kind or a behaviour there and every combination is generated.

`combos.py` generates every three-way combination of clauses on each combined target loop directive.
`perf.py` generates the same stencil sweep under each directive form, with timings.

A test that cannot be exercised on the machine (for example it needs two GPUs) calls
`tk_skip('reason')` and is reported as `skipped`.

## Known gaps

- The OMPT trace path for amdflang has only been exercised without a GPU (the tool loads and
  registers its callbacks). Its launch and transfer counts are unverified until run on AMD hardware.
- Not covered, and needed before the results can guide a design for every target: a GPU that shares
  memory with the host, several processes on one GPU (MPI ranks, NVIDIA MPS), GPU-aware MPI.
- Shared memory is represented only by the two CPU configurations, where every map is a no-op. A GPU
  runtime with shared memory may still differ (presence bookkeeping, partial sharing of heap only).
- Tests were tagged `assumes: separate-memory` from what failed in the CPU configurations. A test that
  compiles in neither CPU configuration has not been examined that way.
- `!@ flags[nvfortran]` applies to every nvfortran configuration, so the unified-memory test is built
  with `-gpu=mem:unified` in `nvfortran-cpu` too (it is `n/a` there).
- Timing tests (`perf/`) measure one small problem on one machine; use them to compare directive
  forms within a column, not as benchmarks.
- `basics/multiple_devices` skips itself on machines with one GPU.
- The unified-shared-memory test needs platform support. On the first NVIDIA machine the runtime
  reported that the platform has none, so that feature is untested there rather than failed.
- Matrix expectations follow my reading of OpenMP 5.2 (for example: mapping a derived-type variable
  also maps its allocatable components). A `WRONG` or `CRASH` there means "do not rely on this".
