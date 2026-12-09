!@ title: `target teams distribute parallel do simd` computes correctly
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:)
  integer :: i, nbad
  allocate(a(n))
  !>>>
  !$omp target teams distribute parallel do simd map(from: a)
  do i = 1, n
     a(i) = 0.5_dp*real(i, dp)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (a(i) /= 0.5_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
