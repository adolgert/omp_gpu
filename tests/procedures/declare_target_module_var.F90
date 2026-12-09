!@ title: module variable with `declare target`: device copy is initialised, separate, and refreshed by `target update`
!@ spec: 4.5
!@ assumes: separate-memory
!@ trace: launches >= 3
module gas
  use tk
  implicit none
  !>>>
  real(dp) :: gamma = 1.4_dp
  !$omp declare target(gamma)
contains
  function gm1() result(r)
    !$omp declare target
    real(dp) :: r
    r = gamma - 1.0_dp
  end function
  !<<<
end module
program t
  use gas
  implicit none
  real(dp) :: seen
  seen = 0.0_dp
  !$omp target map(tofrom: seen)
  seen = gm1()
  !$omp end target
  call tk_check('static-initial-value-on-device', abs(seen - 0.4_dp) < 1.0e-14_dp, tk_s(seen))
  gamma = 1.6_dp
  !$omp target map(tofrom: seen)
  seen = gm1()
  !$omp end target
  call tk_memory('device-copy-separate-until-update', abs(seen - 0.4_dp) < 1.0e-14_dp, tk_s(seen))
  !$omp target update to(gamma)
  !$omp target map(tofrom: seen)
  seen = gm1()
  !$omp end target
  call tk_check('update-to-refreshes-device-copy', abs(seen - 0.6_dp) < 1.0e-14_dp, tk_s(seen))
  call tk_done()
end program
