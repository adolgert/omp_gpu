!@ title: `target teams loop` computes correctly
!@ spec: 5.0
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:), b(:)
  integer :: i, nbad
  allocate(a(n), b(n))
  do i = 1, n
     b(i) = real(i, dp)
  end do
  !>>>
  !$omp target teams loop map(to: b) map(from: a)
  do i = 1, n
     a(i) = 2.0_dp*b(i) + 1.0_dp
  end do
  !<<<
  nbad = count(a /= 2.0_dp*b + 1.0_dp)
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
