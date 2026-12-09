"""Generate every three-way combination of clauses on each combined target loop directive.

All programs compute the same 2-D field; which checks apply depends on the clauses chosen.
"""
import itertools
from pathlib import Path

# name -> text added to the directive ("" where the clause changes the program some other way)
CLAUSES = {
    "collapse": "collapse(2)",
    "reduction": "reduction(+: s)",
    "private": "private(tmp)",
    "firstprivate": "firstprivate(scale)",
    "if": "if(target: flag)",
    "nowait": "nowait",
    "schedule": "schedule(static, 1)",
    "dist_schedule": "dist_schedule(static, 64)",
    "num_teams": "num_teams(8)",
    "thread_limit": "thread_limit(32)",
    "simd": "",          # uses the `... do simd` form
    "device": "device(dev)",
    "enclosing_data": "",  # arrays mapped by an enclosing `target data` instead of on the directive
}
COMMON = ["collapse", "reduction", "private", "firstprivate", "if", "nowait", "device", "enclosing_data"]
# base id -> (directive, clauses that are legal on it)
BASES = {
    "tdpd": ("target teams distribute parallel do", list(CLAUSES)),
    "loop": ("target teams loop", COMMON + ["num_teams", "thread_limit"]),
    "tpd": ("target parallel do", COMMON + ["schedule", "simd"]),
}

TEMPLATE = """!@ title: clauses together on `{directive}`: {names}
!@ spec: {spec}
!@ base: {directive}
!@ clauses: {names}
!@ trace: launches >= 1
{flags}program t
  use tk
  implicit none
  integer, parameter :: ni = 200, nj = 100
  real(dp), allocatable :: a(:,:), b(:,:)
  real(dp) :: tmp, scale, s
  integer :: i, j, nbad, dev
  logical :: flag
  allocate(a(ni, nj), b(ni, nj))
  a = 0.0_dp
  b = 1.0_dp
  scale = 3.0_dp
  s = 0.0_dp
  tmp = -1.0_dp
  flag = .true.
  dev = omp_get_default_device()
  !>>>
{pre}  !$omp {directive}{simd} {clauses}
  do j = 1, nj
     do i = 1, ni
{body}
     end do
  end do
{post}  !<<<
  nbad = 0
  do j = 1, nj
     do i = 1, ni
        if (a(i, j) /= 3.0_dp + real(i + 1000*j, dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
{checks}  call tk_done()
end program
"""


def generate(outdir):
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    paths = []
    for base, (directive, allowed) in BASES.items():
        for combo in itertools.combinations([k for k in CLAUSES if k in allowed], 3):
            c = set(combo)
            clauses = [CLAUSES[k] for k in combo if CLAUSES[k]]
            if "enclosing_data" not in c:
                clauses.append("map(to: b) map(from: a)")
            expr = "scale*b(i, j) + real(i + 1000*j, dp)"
            if "private" in c:
                body = [f"tmp = {expr}", "a(i, j) = tmp"]
                val = "tmp"
            else:
                body = [f"a(i, j) = {expr}"]
                val = "a(i, j)"
            if "reduction" in c:
                body.append(f"s = s + {val}")
            pre = "  !$omp target data map(to: b) map(from: a)\n" if "enclosing_data" in c else ""
            post = "  !$omp taskwait\n" if "nowait" in c else ""
            post += "  !$omp end target data\n" if "enclosing_data" in c else ""
            checks = ""
            if "reduction" in c:
                checks += "  call tk_check('reduction', s == sum(a), 'device='//tk_s(s)//' host='//tk_s(sum(a)))\n"
            if "private" in c:
                checks += "  call tk_check('private-not-copied-back', tmp == -1.0_dp)\n"
            src = TEMPLATE.format(
                directive=directive, spec="5.0" if base == "loop" else "4.5",
                names=" ".join(combo), clauses=" ".join(clauses), simd=" simd" if "simd" in c else "",
                body="\n".join("        " + l for l in body), pre=pre, post=post, checks=checks,
                # amdflang accepts nowait on a combined target loop only from OpenMP 6.0 (see interactions/)
                flags="!@ flags[amdflang]: -fopenmp-version=60\n" if "nowait" in c else "")
            p = outdir / (base + "__" + "+".join(combo) + ".F90")
            if not p.exists() or p.read_text() != src:
                p.write_text(src)
            paths.append(p)
    keep = {p.name for p in paths}
    for old in outdir.glob("*.F90"):
        if old.name not in keep:
            old.unlink()
    return paths
