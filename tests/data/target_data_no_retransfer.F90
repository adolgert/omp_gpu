!@ title: inside `target data`, repeated kernels do not re-transfer the mapped array (transfer trace)
!@ spec: 4.5
!@ trace: launches >= 10
!@ trace: h2d_bytes < 1600000
!@ trace: d2h_bytes < 1600000
program t
  use tk
  implicit none
  integer, parameter :: n = 100000   ! 800000 bytes
  real(dp), allocatable :: a(:)
  integer :: i, step
  allocate(a(n))
  a = 0.0_dp
  !>>>
  !$omp target data map(tofrom: a)
  do step = 1, 10
     !$omp target teams distribute parallel do
     do i = 1, n
        a(i) = a(i) + 1.0_dp
     end do
  end do
  !$omp end target data
  !<<<
  call tk_check('ten-steps-accumulated', all(a == 10.0_dp), 'a(1)='//tk_s(a(1)))
  call tk_done()
end program
