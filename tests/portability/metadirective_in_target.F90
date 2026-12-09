!@ title: `metadirective` nested inside an explicit `target` region, selecting only the loop directive
!@ spec: 5.0
!@ instead: portability/macro_vendor_switch: choose the directive with a preprocessor macro
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: a(n)
  integer :: i
  a = 0.0_dp
  !>>>
  !$omp target map(from: a)
  !$omp metadirective &
  !$omp&  when(implementation={vendor(nvidia)}: teams loop) &
  !$omp&  default(teams distribute parallel do)
  do i = 1, n
     a(i) = real(i, dp)
  end do
  !$omp end target
  !<<<
  call tk_check('values', a(1) == 1.0_dp .and. a(n) == real(n, dp))
  call tk_done()
end program
