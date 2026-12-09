!@ title: `target parallel do` (no teams) computes correctly and uses more than one thread
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:)
  integer :: i, nthreads, nbad
  allocate(a(n))
  nthreads = 0
  !>>>
  !$omp target parallel do map(from: a) reduction(max: nthreads)
  do i = 1, n
     a(i) = 3.0_dp*real(i, dp)
     nthreads = max(nthreads, omp_get_num_threads())
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (a(i) /= 3.0_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_behavior('more-than-one-gpu-thread', nthreads > 1, 'threads='//tk_s(nthreads))
  call tk_done()
end program
