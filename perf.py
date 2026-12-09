"""Generate the stencil timing tests: the same 7-point sweep under each directive form."""
from pathlib import Path

# id -> (description, directive before k loop, directive before j loop, directive before i loop)
FORMS = {
    "tdpd_collapse3": ("`target teams distribute parallel do collapse(3)`",
                       "!$omp target teams distribute parallel do collapse(3)", "", ""),
    "tdpd_simd_collapse3": ("`target teams distribute parallel do simd collapse(3)`",
                            "!$omp target teams distribute parallel do simd collapse(3)", "", ""),
    "loop_collapse3": ("`target teams loop collapse(3)`", "!$omp target teams loop collapse(3)", "", ""),
    "tdpd_outer_only": ("`target teams distribute parallel do` on the outer loop only, inner loops serial",
                        "!$omp target teams distribute parallel do private(j, i)", "", ""),
    "split_teams_parallel": ("`target teams distribute` on k, `parallel do collapse(2)` on j,i",
                             "!$omp target teams distribute", "!$omp parallel do collapse(2)", ""),
    "tdpd_collapse2_inner_simd": ("`target teams distribute parallel do collapse(2)` on k,j, `simd` on i",
                                  "!$omp target teams distribute parallel do collapse(2)", "", "!$omp simd"),
    "target_parallel_do_collapse3": ("`target parallel do collapse(3)` (no teams)",
                                     "!$omp target parallel do collapse(3)", "", ""),
}

TEMPLATE = """!@ title: 7-point stencil sweep on 256^3 timed with {desc}
!@ spec: {spec}
!@ form: {form}
!@ trace: launches >= 5
program t
  use tk
  implicit none
  integer, parameter :: n = 256, reps = 10
  real(dp), allocatable :: u(:,:,:), v(:,:,:), vh(:,:,:)
  real(dp) :: t0, best, thost, worst
  integer :: i, j, k, r
  allocate(u(n, n, n), v(n, n, n), vh(n, n, n))
  do k = 1, n
     do j = 1, n
        do i = 1, n
           u(i, j, k) = real(mod(i*7 + j*13 + k*17, 101), dp)
        end do
     end do
  end do
  v = 0.0_dp
  vh = 0.0_dp
  t0 = omp_get_wtime()
  do k = 2, n - 1
     do j = 2, n - 1
        do i = 2, n - 1
           vh(i, j, k) = 0.125_dp*(u(i-1, j, k) + u(i+1, j, k) + u(i, j-1, k) + u(i, j+1, k) &
                + u(i, j, k-1) + u(i, j, k+1) - 6.0_dp*u(i, j, k))
        end do
     end do
  end do
  thost = omp_get_wtime() - t0
  best = huge(1.0_dp)
  !$omp target data map(to: u) map(from: v)
  do r = 1, reps + 2            ! first two sweeps are warm-up
     t0 = omp_get_wtime()
     !>>>
     {dk}
     do k = 2, n - 1
        {dj}
        do j = 2, n - 1
           {di}
           do i = 2, n - 1
              v(i, j, k) = 0.125_dp*(u(i-1, j, k) + u(i+1, j, k) + u(i, j-1, k) + u(i, j+1, k) &
                   + u(i, j, k-1) + u(i, j, k+1) - 6.0_dp*u(i, j, k))
           end do
        end do
     end do
     !<<<
     if (r > 2) best = min(best, omp_get_wtime() - t0)
  end do
  !$omp end target data
  worst = maxval(abs(v - vh))
  call tk_info('ms_per_sweep', tk_s(1000.0_dp*best))
  call tk_info('million_cells_per_s', tk_s(real(n - 2, dp)**3/best/1.0e6_dp))
  call tk_info('one_host_core_ms', tk_s(1000.0_dp*thost))
  call tk_info('speedup_vs_one_host_core', tk_s(thost/best))
  call tk_check('matches-host-result', worst < 1.0e-10_dp, 'max abs diff='//tk_s(worst))
  call tk_behavior('faster-than-one-host-core', best < thost, &
       tk_s(1000.0_dp*best)//' ms in the target region vs '//tk_s(1000.0_dp*thost)//' ms on one host core')
  call tk_done()
end program
"""


def generate(outdir):
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    paths = []
    for form, (desc, dk, dj, di) in FORMS.items():
        src = TEMPLATE.format(desc=desc, form=form, dk=dk, dj=dj, di=di, spec="5.0" if "loop" in form else "4.5")
        src = "\n".join(l for l in src.splitlines() if l.strip()) + "\n"   # drop empty directive lines
        p = outdir / f"stencil_{form}.F90"
        if not p.exists() or p.read_text() != src:
            p.write_text(src)
        paths.append(p)
    return paths
