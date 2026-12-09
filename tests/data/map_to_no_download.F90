!@ title: `map(to:)` uploads once and downloads nothing; `map(from:)` uploads nothing (transfer trace)
!@ spec: 4.5
!@ trace: launches >= 1
!@ trace: h2d_bytes >= 800000
!@ trace: h2d_bytes < 1600000
!@ trace: d2h_bytes >= 800000
!@ trace: d2h_bytes < 1600000
program t
  use tk
  implicit none
  integer, parameter :: n = 100000   ! 800000 bytes per array
  real(dp), allocatable :: a(:), b(:)
  integer :: i
  allocate(a(n), b(n))
  a = 1.0_dp
  b = 0.0_dp
  !>>>
  !$omp target teams distribute parallel do map(to: a) map(from: b)
  do i = 1, n
     b(i) = a(i) + 1.0_dp
  end do
  !<<<
  call tk_check('values', all(b == 2.0_dp))
  call tk_done()
end program
