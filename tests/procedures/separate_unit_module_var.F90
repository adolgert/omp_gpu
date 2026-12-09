!@ title: `declare target` module variable and its accessor live in a different source file
!@ spec: 4.5
!@ extra: extra/gas_var.F90
!@ trace: launches >= 2
program t
  use tk
  use gas_var
  implicit none
  real(dp) :: seen
  seen = 0.0_dp
  !$omp target map(tofrom: seen)
  seen = gm1_x()
  !$omp end target
  call tk_check('static-initial-value-on-device', abs(seen - 0.4_dp) < 1.0e-14_dp, tk_s(seen))
  gamma_x = 1.6_dp
  !>>>
  !$omp target update to(gamma_x)
  !$omp target map(tofrom: seen)
  seen = gm1_x()
  !$omp end target
  !<<<
  call tk_check('update-to-refreshes-device-copy', abs(seen - 0.6_dp) < 1.0e-14_dp, tk_s(seen))
  call tk_done()
end program
