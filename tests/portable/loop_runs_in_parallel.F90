!@ title: the standard kernel loop gives right answers and runs on more than one thread, on a GPU or on the CPU
!@ spec: 4.5
program t
  use tk
  implicit none
  integer, parameter :: n = 200000
  real(dp), allocatable :: a(:), b(:)
  integer :: i, nteams, nthreads, nbad
  allocate(a(n), b(n))
  do i = 1, n
     b(i) = real(i, dp)
     a(i) = 0.0_dp
  end do
  nteams = 0
  nthreads = 0
  !>>>
  !$omp target teams distribute parallel do map(to: b) map(from: a) reduction(max: nteams, nthreads)
  do i = 1, n
     a(i) = 2.0_dp*b(i) + 1.0_dp
     nteams = max(nteams, omp_get_num_teams())
     nthreads = max(nthreads, omp_get_num_threads())
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (a(i) /= 2.0_dp*real(i, dp) + 1.0_dp) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_info('teams', tk_s(nteams))
  call tk_info('threads_per_team', tk_s(nthreads))
  call tk_behavior('more-than-one-thread', nteams*nthreads > 1, &
       'teams='//tk_s(nteams)//' threads/team='//tk_s(nthreads))
  call tk_done()
end program
