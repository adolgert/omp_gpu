!@ title: the local part of an allocatable coarray is mapped and updated by a kernel (single image)
!@ spec: 4.5
!@ flags[amdflang]: -fcoarray
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  !>>>
  real(dp), allocatable :: a(:)[:]
  integer :: i, nbad
  allocate(a(n)[*])
  a = 1.0_dp
  !$omp target teams distribute parallel do map(tofrom: a)
  do i = 1, n
     a(i) = a(i) + real(i, dp)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (a(i) /= 1.0_dp + real(i, dp)) nbad = nbad + 1
  end do
  call tk_info('num_images', tk_s(num_images()))
  call tk_check('round-trip', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
