# Plan: run the amdflang tests on a DigitalOcean AMD GPU Droplet

Written 2026-12-08. Goal: run this harness on real AMD hardware, verify the OMPT trace against an
independent trace, finish whatever development the first GPU run exposes, bring the results back,
and destroy the droplet.

## Status when this was written

- [x] `doctl` 2.15.1 installed at `~/.local/bin/doctl`
- [ ] `doctl` authenticated (`doctl account get` currently fails: no access token)
- [ ] MI300X size confirmed available to this account
- [ ] Local `gfx942` build pass
- [ ] `cloud/` scripts written
- [ ] Droplet created / tests run / results copied back
- [ ] Droplet destroyed and verified gone

Nothing has been created on DigitalOcean and nothing has been spent.

## Facts gathered (from web search on 2026-12-08; re-check with doctl)

- Size: `gpu-mi300x1-192gb`, one AMD Instinct MI300X, about $2.59/hour on demand. MI300X is
  `gfx942`; `compilers.toml` currently says `gfx90a`.
- Image: `gpu-amd-base` (Ubuntu 24.04, ROCm 7.0.2). The docs also name an older
  `digitaloceanai-rocmjupyter` image (ROCm 6.4.0). Slug not yet confirmed with doctl.
- Billing runs from create to destroy. Powering off does NOT stop charges.
- Risk: community threads report the MI300X size listing no regions for some accounts. GPU
  droplets may also need access enabled on the account (not confirmed).
- Expected cost: 3-4 hours, roughly $8-11, plus upload time (below).

Sources:
- https://www.digitalocean.com/pricing/gpu-droplets
- https://docs.digitalocean.com/products/droplets/details/pricing/
- https://docs.digitalocean.com/products/amd/how-to/create/
- https://docs.digitalocean.com/products/droplets/getting-started/recommended-gpu-setup/
- https://www.digitalocean.com/community/questions/gpu-mi300x1-192gb-droplet-size-has-empty-regions

## Decisions made

- Claude Code stays on this machine and drives the droplet over `ssh`/`rsync`. No Claude login or
  credentials on the droplet; the repo and results live here, so teardown loses nothing.
- The compiler is uploaded from the local copy, not downloaded on the droplet:
  `~/share/amd/therock-afar-24.4.0-multiarch-10.3.0-a71da8f.tar.bz2` (11 GB).
  The upload happens on the meter: about 15 min at 100 Mbit/s up, about 75 min (~$3) at 20 Mbit/s.
  Use `rsync --partial` and start it as soon as SSH is up.
- No snapshot at teardown. Nothing on the droplet is worth keeping.

## Next step: authenticate doctl

1. DigitalOcean control panel: API -> Tokens -> Generate New Token.
2. Custom scopes: `droplet` (create, read, delete), `ssh_key` (create, read), `tag` (create, read,
   delete), read on `sizes`, `images`, `regions`, `account`. Short expiry (7 days).
3. In the Claude Code session: `! doctl auth init`, paste the token.
4. `! doctl account get` to confirm.

## Sequence

### 1. Before the meter starts (free, local)

- Availability check:
  `doctl compute size list --format Slug,PriceHourly,Regions | grep -i mi3`
  `doctl compute image list --public --format Slug,Name | grep -i -E "amd|rocm"`
  If the size lists no regions, stop: the account needs GPU access requested from DigitalOcean.
- Set `--offload-arch=gfx942` in `compilers.toml` and run
  `python3 ompgpu.py run --compiler amdflang` locally. Every test should reach `BUILD_ONLY`.
  Fix compile failures here, not on the droplet.
- Write the scripts:
  - `cloud/up.sh`: register `~/.ssh/id_ed25519.pub` if needed, create the droplet tagged `ompgpu`,
    wait for SSH, start the dead-man timer.
  - `cloud/sync.sh`: rsync the repo to the droplet (excluding `build/`, `__pycache__/`), and
    rsync `results/` back.
  - `cloud/down.sh`: destroy by tag, then list droplets and volumes and fail loudly if any remain.

### 2. Create

    doctl compute droplet create ompgpu-mi300x \
      --size gpu-mi300x1-192gb --image gpu-amd-base --region <region from size list> \
      --ssh-keys <key id> --tag-name ompgpu --wait

### 3. Toolchain

- `rsync --partial --progress` the tarball to the droplet, unpack to the same path as here
  (`~/share/amd/therock-afar-24.4.0-multiarch-10.3.0-a71da8f/`) so `compilers.toml` needs no path
  edits.
- Check `amd-smi static --asic` sees the GPU and `offload-arch` prints `gfx942`.
- Open question: whether the TheRock userspace runtime works against the image's kernel driver
  (ROCm 7.0.2). If not, fall back to the image's own ROCm runtime libraries at run time.
- Needs `gcc` and Python 3.11+ (Ubuntu 24.04 ships 3.12).

### 4. Run

    python3 ompgpu.py run --compiler amdflang --label do-mi300x

Copy `results/amdflang--do-mi300x.json` back after every run.

### 5. Verify the trace

The OMPT tool (`tests/common/ompt_trace.c`) is the AMD counterpart of `NV_ACC_NOTIFY`, but its
launch and transfer counts have never been checked on hardware (see README "Known gaps").
Cross-check on a handful of tests against a source that does not go through the OpenMP runtime:

- `rocprofv3 --kernel-trace` (in the TheRock install): kernel dispatch count at the HSA level
  should equal the OMPT `submit` count.
- `LIBOMPTARGET_KERNEL_TRACE=1` or `LIBOMPTARGET_INFO`: cheaper check from the offload runtime;
  find out which this build honours.

Agreement on the sample means the OMPT counts can be trusted for the full run. Disagreement is a
finding for the report. Also confirm the `@@OMPT|init|submit=1|dataop=1` line and that the
`device` callback fires.

### 6. Develop

Fix what the first GPU run exposes (harness or tests), re-run, copy results back each time.
Candidates already listed in README "Known gaps".

### 7. Teardown

    doctl compute droplet delete --tag-name ompgpu --force
    doctl compute droplet list        # must be empty of ompgpu
    doctl compute volume list
    doctl compute snapshot list

Then revoke the API token in the control panel.

### 8. Report (after the droplet is gone)

    python3 ompgpu.py report

Update the README "Known gaps" entry about the unverified OMPT path.

## Guarding against a forgotten droplet

- `cloud/up.sh` starts a local timer that runs `cloud/down.sh` after a fixed limit (5 hours)
  unless cancelled. It only works while this machine stays on and online.
- Set a billing alert in the DigitalOcean control panel as a second backstop.
