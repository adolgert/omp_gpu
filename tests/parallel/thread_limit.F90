!@ title: `thread_limit(8)` caps threads per team
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  integer :: i, nthreads
  real(dp) :: a(n)
  nthreads = 0
  !>>>
  !$omp target teams distribute parallel do thread_limit(8) map(from: a) reduction(max: nthreads)
  do i = 1, n
     a(i) = real(i, dp)
     nthreads = max(nthreads, omp_get_num_threads())
  end do
  !<<<
  call tk_check('values', a(n) == real(n, dp) .and. a(1) == 1.0_dp)
  call tk_check('threads-within-limit', nthreads >= 1 .and. nthreads <= 8, 'threads/team='//tk_s(nthreads))
  call tk_done()
end program
