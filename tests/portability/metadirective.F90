!@ title: `metadirective` selecting a loop directive by `implementation={vendor(...)}`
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
  !$omp metadirective &
  !$omp&  when(implementation={vendor(nvidia)}: target teams loop map(from: a)) &
  !$omp&  default(target teams distribute parallel do map(from: a))
  do i = 1, n
     a(i) = real(i, dp)
  end do
  !<<<
  call tk_check('values', a(1) == 1.0_dp .and. a(n) == real(n, dp))
  call tk_done()
end program
