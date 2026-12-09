!@ title: `depend(out:)` then `depend(in:)` on two `target nowait` regions runs them in order
!@ spec: 4.5
!@ trace: launches >= 2
program t
  use tk
  implicit none
  real(dp) :: a(1), b, x
  integer(8) :: k, n
  a = 0.0_dp
  b = -1.0_dp
  n = 200000000_8
  !$omp parallel num_threads(2)
  !$omp single
  !>>>
  !$omp target nowait depend(out: a) map(tofrom: a) firstprivate(n) private(x)
  x = 0.3_dp
  do k = 1, n                       ! slow first task
     x = 3.7_dp*x*(1.0_dp - x)
  end do
  a(1) = 1.0_dp + 0.0_dp*x
  !$omp end target
  !$omp target nowait depend(in: a) map(to: a) map(tofrom: b)
  b = a(1) + 1.0_dp
  !$omp end target
  !<<<
  !$omp end single
  !$omp end parallel
  call tk_check('second-task-saw-first-tasks-result', b == 2.0_dp, 'b='//tk_s(b)//' (1.0 means it ran first)')
  call tk_done()
end program
