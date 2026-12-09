!@ title: `collapse(2)` with the `simd` combined form
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: ni = 300, nj = 200
  real(dp), allocatable :: a(:,:)
  integer :: i, j, nbad
  allocate(a(ni, nj))
  !>>>
  !$omp target teams distribute parallel do simd collapse(2) map(from: a)
  do j = 1, nj
     do i = 1, ni
        a(i, j) = real(i + 1000*j, dp)
     end do
  end do
  !<<<
  nbad = 0
  do j = 1, nj
     do i = 1, ni
        if (a(i, j) /= real(i + 1000*j, dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
