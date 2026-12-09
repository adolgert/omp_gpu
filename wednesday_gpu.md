# Plan for Wednesday 2026-12-09

## Goal

One Fortran 2008 source that runs correctly on:

1. NVIDIA GPU, separate memory (nvfortran)
2. AMD GPU, separate memory (amdflang)
3. GPUs that share memory with the CPU (either vendor)
4. NVIDIA GPU under MPS (several processes on one GPU)
5. CPU only (same source, no offload)

Decided on 2026-12-08:

- MPI is in the application from the start, so multi-process and GPU-aware MPI tests are
  core, not optional.
- The CPU target always runs with OpenMP on. No build with OpenMP switched off is needed.
- AMD machines available now: Instinct MI325X and MI300X. Both are discrete GPUs, so
  both are separate-memory targets.
- AMD machine available later: Instinct MI300A, which shares memory with the CPU. It is
  the AMD shared-memory target.

This repo exists so a developer can choose a design that works on all five before writing
the application, instead of discovering failures one machine at a time.

## Where things stand (end of Tuesday 2026-12-08)

- 753 tests. Last commit: `6a2829f`. Working tree clean except this file.
- nvfortran 26.11 ran everything on the RTX 4000 Ada: 625 pass, 128 not.
- amdflang drop 24.4.0 is compile-only here: 742 build, 11 rejected. Nothing has executed.
- Covered: target 1 well, target 2 at compile time only. Targets 3, 4 and 5 are not tested.
- Run with `python3 ompgpu.py run`; read `results/REPORT.md`; see `README.md` for test format.
- Compiler paths are in `compilers.toml`.

Known problem with the current tests: most data tests pass only when host and device memory
are separate (they make the two copies differ and check each side sees its own). On shared
memory or CPU those tests should fail, so their results there would be noise.

## Changes, in order of value

### 1. Make each column a configuration, not a compiler

Why first: everything below needs it, and it is small.

- A configuration = compiler + flags + environment + how it is launched.
- `compilers.toml` already has one table per entry; rename the concept, add fields:
  - `memory = "separate" | "shared" | "host"` (what the configuration is expected to be)
  - `offload = true | false`
- Result files and report columns are keyed by configuration id.
- Report header gets a row per configuration stating memory mode and whether it offloads.

### 2. CPU configurations (runnable here, both compilers)

Why: target 5, and the first run-time results of any kind for amdflang.

- Add `nvfortran-cpu` (`-mp=multicore`, or `-mp` without `gpu`) and `amdflang-cpu`
  (`-fopenmp` with no offload arch). Check the exact flags against each compiler's docs.
- The harness must stop treating "zero kernel launches" as HOST when `offload = false`.
- New checks that matter on CPU: answers are correct, and loops really use several threads
  (`omp_get_num_threads` in a reduction, as the GPU tests already do).

### 3. Tag tests by what they assume about memory

Why: without this, shared-memory and CPU columns are unreadable.

- Add `!@ assumes: separate-memory` to tests whose checks require two distinct copies.
  The matrix oracles `to`, `alloc_update`, `enter_exit` and most of `tests/data/` are in
  this class. `from`, `tofrom` and most of `parallel/`, `procedures/` are not.
- In a configuration with `memory != separate`, a tagged test is not pass/fail. Report it
  as "observed: separate" or "observed: shared" so the column shows which mode is in effect.
- Add a top-level probe per configuration that reports the observed memory mode, and flag
  a mismatch with the configured one.

### 4. Portable-pattern tests

Why: this is the direct answer to "what can I write that works everywhere".

- New category `portable/`. Each test is a pattern a real code would use, written so the
  answer is identical with separate memory, shared memory and on CPU. Examples:
  - persistent data with `enter data`, and `target update` before every cross-side read
  - time-level pointer swap with mapped arrays
  - halo exchange: update face from device, modify on host, update face to device
  - derived type holding allocatable fields, mapped by component (manual deep copy)
  - device routines taking plain array and scalar arguments (no type-bound calls)
  - reductions for residual norms and time-step limits
- These run in every configuration and must pass in all of them.
- Add the opposite too: `portable/trap_*` tests of patterns that give different answers by
  memory mode (for example, reading host data after a kernel without `update`), reported
  as "mode-dependent" so the report can list what to avoid.

### 5. "Portable subset" section at the top of the report

Why: it is the part a developer (or an AI designing code) reads first.

- Constructs that pass in every configuration that actually executed.
- Constructs that fail somewhere, with the configuration and the alternative that works.
- Constructs with no run-time evidence yet in some configuration, listed as unknown, not
  as working. `built` must never count as passing.

### 6. nvfortran shared-memory configurations (try here)

Why: target 3 on the hardware available now.

- `-gpu=mem:unified` failed on this machine: "platform does not support Unified Memory".
  Find out why (kernel, driver or GPU requirement) before assuming it cannot work.
- Try `-gpu=mem:managed` as a separate configuration. It covers dynamically allocated
  data only, so expect a mixed mode: allocatables shared, static arrays separate. The
  tagging from step 3 should show exactly that.

### 7. Several processes on one GPU: MPI ranks and MPS

Why: target 4, and MPI is in the application, so every production run is multi-process.

- Add a launch mode: run a test as N MPI ranks (start with 4) and collect each rank's result.
  The NVIDIA HPC SDK ships an MPI under `comm_libs/` in its install directory; check that it
  is built with GPU support and use its `mpifort`/`mpirun` for the nvfortran configurations.
  Find the equivalent for amdflang before the AMD run.
- Run the portable tests and timing tests in three settings: one rank, N ranks without MPS,
  N ranks with the MPS daemon running.
- Record correctness per rank and total throughput against the single-rank figure.
- Starting the MPS daemon may need the GPU in a particular compute mode; check what this
  machine allows without root.
- The same N-rank mode applies unchanged on AMD, which has no MPS.

### 8. GPU-aware MPI

Why: halo exchange is where MPI and offload meet, and it differs by memory mode.

- Two ranks exchange a halo three ways, each its own test:
  1. portable baseline: `target update from` the face, MPI on host buffers, `target update to`
  2. device buffers: pass the address from `use_device_addr` straight to MPI send/receive
  3. the same on a non-contiguous face, packed into a device buffer by a kernel first
- Run in every configuration. On shared memory, 1 and 2 should both work and 2 should move
  no data; on separate memory, 2 works only if the MPI library is GPU-aware.
- The report should say which of the three is safe everywhere and what the others cost.

### 9. Run on AMD hardware

Why: largest remaining unknown. Access now exists for the two discrete machines.

Now, on MI300X and MI325X (separate memory):

- Steps are in `README.md` under "Running on another machine". Use a different `--label`
  per machine so each gets its own column.
- `--offload-arch`: I believe both are `gfx942`, and amdflang here does build the tests
  for `gfx942`. Confirm on each machine with the `amdgpu-arch` (or `offload-arch`) tool
  that ships next to `amdflang`; do not rely on my recollection.
- Verify the OMPT trace first: `basics/offload_basic` should show launches >= 1. The trace
  tool has only ever loaded, never seen a kernel. If counts look wrong, compare against
  the raw runtime output with `LIBOMPTARGET_INFO=-1` before trusting any HOST verdict.
- One of the two is enough for the first pass. Running both mainly shows whether results
  differ between models; expect them not to, and treat any difference as a finding.
- Do the first run as soon as steps 1-3 are done. It does not need steps 4-8.

Later, on MI300A (shared memory):

- Most useful after step 4, when the portable tests and memory-mode tagging exist.
- Find the runtime's settings for shared memory from AMD's documentation; there may be
  more than one mode (for example with and without `requires unified_shared_memory`),
  and each is its own configuration.
- Until then, the only shared-memory evidence comes from nvfortran's modes in step 6.
  That is one vendor only, so the portable subset stays provisional for AMD shared memory.

### 10. A small representative solver

- One mini-app (structured-grid explicit flow step with MPI halo exchange) written using
  only the portable subset, run through the same harness in every configuration.
- Catches what single-feature tests cannot: compiler failures on larger modules, memory
  limits, performance cliffs.

## Smaller items

- `interactions/combined_loop_nowait_depend_chain` hangs on nvfortran and costs 60 s per
  run. Add a per-test timeout override (`!@ timeout: 10`).
- A full run takes several minutes, mostly the 526 clause combinations. Add a way to skip
  generated categories (`--skip combo`) for quick iterations.
- Results files are overwritten per run. To see what changes when a compiler is upgraded,
  key them by compiler version as well as label.
- The 36 `private`-on-`target teams loop` failures have no detail text. Add the observed
  host value to the check message to confirm what leaked back.
- Only 5 tests assert on transfer sizes from the trace. Add byte assertions to the matrix
  where the expected size is unambiguous.

## Still to find out

- The exact `--offload-arch` for MI300X, MI325X and MI300A (check on each machine).
- When MI300A access starts.
- Which MPI library goes with amdflang on those machines, and whether it is GPU-aware.
- Whether the MPI in the NVIDIA HPC SDK install here is GPU-aware as shipped.

## Suggested stopping points for Wednesday

- Minimum useful: steps 1-3. After that the report is honest for every target.
- Good day: steps 1-6. After that there is a first portable subset backed by nvfortran GPU,
  both CPU builds, and whatever shared-memory mode works here.
- The first AMD run (step 9, MI300X or MI325X) can happen any time after steps 1-3 and is
  worth interrupting the sequence for.
- Steps 7-8 (MPI) are the next block and should not slip far: the application cannot be
  designed without them.
