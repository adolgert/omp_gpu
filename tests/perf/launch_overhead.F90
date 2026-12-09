!@ title: cost of launching one small kernel on already-mapped data (2000 launches, trace disabled for timing)
!@ spec: 4.5
!@ assumes: offload
!@ no-trace
program t
  use tk
  implicit none
  integer, parameter :: n = 1024, reps = 2000
  real(dp) :: a(n), t0, dt
  integer :: i, r
  logical :: on_host
  a = 0.0_dp
  on_host = .true.
  !$omp target map(tofrom: on_host)
  on_host = omp_is_initial_device()
  !$omp end target
  !>>>
  !$omp target data map(tofrom: a)
  t0 = omp_get_wtime()
  do r = 1, reps
     !$omp target teams distribute parallel do
     do i = 1, n
        a(i) = a(i) + 1.0_dp
     end do
  end do
  dt = omp_get_wtime() - t0
  !$omp end target data
  !<<<
  call tk_info('microseconds_per_launch', tk_s(1.0e6_dp*dt/reps))
  call tk_check('ran-on-device', .not. on_host)
  call tk_check('all-launches-executed', all(a == real(reps, dp)), 'a(1)='//tk_s(a(1)))
  call tk_done()
end program
