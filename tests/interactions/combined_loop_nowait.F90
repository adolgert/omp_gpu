!@ title: `nowait` on the combined `target teams distribute parallel do`, completed by `taskwait`
!@ spec: 4.5
!@ instead: portable/persistent_data_update: synchronous kernels and data directives, no `nowait` or `depend`
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:)
  integer :: i, nbad
  allocate(a(n))
  a = 0.0_dp
  !>>>
  !$omp target teams distribute parallel do nowait map(tofrom: a)
  do i = 1, n
     a(i) = real(i, dp)
  end do
  !$omp taskwait
  !<<<
  nbad = 0
  do i = 1, n
     if (a(i) /= real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values-after-taskwait', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
