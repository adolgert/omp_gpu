!@ title: swapping two mapped pointers on the host (time-level swap): kernels follow the new association
!@ spec: 4.5
!@ trace: launches >= 2
program t
  use tk
  implicit none
  integer, parameter :: n = 1000
  real(dp), pointer :: p(:), q(:), tmp(:)
  real(dp) :: seen_p, seen_q
  integer :: i
  allocate(p(n), q(n))
  p = 1.0_dp
  q = 2.0_dp
  !$omp target enter data map(to: p, q)
  !$omp target
  do i = 1, n
     p(i) = 10.0_dp
     q(i) = 20.0_dp
  end do
  !$omp end target
  !>>>
  tmp => p
  p => q
  q => tmp
  seen_p = 0.0_dp
  seen_q = 0.0_dp
  !$omp target map(tofrom: seen_p, seen_q)
  seen_p = p(1)
  seen_q = q(n)
  !$omp end target
  !<<<
  call tk_check('p-now-sees-old-q-device-data', seen_p == 20.0_dp, 'p(1) on device='//tk_s(seen_p))
  call tk_check('q-now-sees-old-p-device-data', seen_q == 10.0_dp, 'q(n) on device='//tk_s(seen_q))
  !$omp target exit data map(delete: p, q)
  call tk_done()
end program
