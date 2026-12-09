!@ title: `target teams distribute parallel do` computes correctly and really uses more than one thread
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:), b(:)
  integer :: i, nteams, nthreads, nbad
  allocate(a(n), b(n))
  do i = 1, n
     b(i) = real(i, dp)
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
  nbad = count(a /= 2.0_dp*b + 1.0_dp)
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_behavior('more-than-one-gpu-thread', nteams*nthreads > 1, &
       'teams='//tk_s(nteams)//' threads/team='//tk_s(nthreads))
  call tk_done()
end program
