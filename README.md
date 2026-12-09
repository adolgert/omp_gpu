# OpenMP GPU offload feature tests for Fortran compilers

Tests what `nvfortran` and `amdflang` actually do with each OpenMP `target` feature, and writes a
report meant to be read by whoever (or whatever) is designing the GPU code.

A test passes only if the feature is observed to work. Compiling is not enough.

## Use

    python3 ompgpu.py run                       # every compiler in compilers.toml, then the report
    python3 ompgpu.py run --compiler nvfortran  # one compiler
    python3 ompgpu.py run --filter nowait       # tests whose id contains "nowait"
    python3 ompgpu.py report                    # rebuild results/REPORT.md from results/*.json
    python3 ompgpu.py list

Needs Python 3.11+ (standard library only) and `gcc` (to build the OMPT trace tool).

Output:

- `results/REPORT.md`: the report. Findings first, then the feature table, the data-mapping matrix,
  and working code for every feature that passed.
- `results/<compiler>--<label>.json`: full evidence per test (compiler output, checks, trace counts).

## Running on another machine (the AMD GPU)

1. Copy the repository (not `build/`).
2. Edit `compilers.toml`: set `fc` and `ompt_include` to the local install and `--offload-arch` to the GPU.
3. `python3 ompgpu.py run --compiler amdflang --label <machine-name>`
4. Copy `results/amdflang--<machine-name>.json` back here and run `python3 ompgpu.py report`.
   Each results file becomes one column.

If the compiler finds no usable GPU, tests are built but not run and are reported as `built`.

## How a test is judged

Each test is one program that prints its own checks. The harness combines three sources of evidence:

1. **Checks inside the program.** Mostly host/device divergence: make the two copies differ, then
   see which values each side observes. Timing for asynchrony. `omp_target_is_present`, thread and
   team counts where they apply.
2. **The runtime's trace**, collected outside the program: kernel launches and bytes moved in each
   direction. nvfortran: `NV_ACC_NOTIFY`. amdflang: an OMPT tool (`tests/common/ompt_trace.c`).
   A run with zero launches is reported as `HOST` regardless of what the program printed.
3. **Compiler and linker output** for anything rejected.

Statuses, in the order they are decided: `COMPILE_FAIL`, `BUILD_ONLY`, `TIMEOUT`, `CRASH`, `HOST`,
`WRONG` (a correctness check failed), `DEGRADED` (correct, but the intended effect such as
asynchrony was absent, or the trace contradicts the expectation), `PASS`.

## Writing a test

Put `tests/<category>/<name>.F90`. Use module `tk` (`tests/common/tk.F90`):

    !@ title: one line saying what is verified
    !@ spec: 5.0
    !@ trace: launches >= 1           (optional, repeatable; also h2d_bytes, d2h_bytes, h2d_count, d2h_count)
    !@ env: NAME=value                (optional)
    !@ host-expected                  (optional: zero launches is not a failure)
    !@ flags[amdflang]: -some-flag    (optional per-compiler flags)
    !@ extra: extra/mod.F90           (optional further source files, compiled as separate units)
    program t
      use tk
      ...
      !>>>
      ... the lines shown in the report as the code example ...
      !<<<
      call tk_check('name', condition, 'detail')        ! wrong answer if false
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
- Not covered, and needed before the results can guide a design for every target: CPU-only builds,
  shared-memory configurations, several processes on one GPU (MPI ranks, NVIDIA MPS), GPU-aware MPI.
  Most data tests currently pass only when host and device memory are separate.
- Timing tests (`perf/`) measure one small problem on one machine; use them to compare directive
  forms within a column, not as benchmarks.
- `basics/multiple_devices` skips itself on machines with one GPU.
- The unified-shared-memory test needs platform support. On the first NVIDIA machine the runtime
  reported that the platform has none, so that feature is untested there rather than failed.
- Matrix expectations follow my reading of OpenMP 5.2 (for example: mapping a derived-type variable
  also maps its allocatable components). A `WRONG` or `CRASH` there means "do not rely on this".
