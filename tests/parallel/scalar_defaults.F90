!@ title: scalars are firstprivate by default; `defaultmap(tofrom: scalar)` makes them shared with the host
!@ spec: 4.5
!@ instead: never assign to an unmapped scalar inside `target`; list it `private`, or map it and mean it (no test of this alternative yet)
!@ trace: launches >= 1
program t
  use tk
  implicit none
  real(dp) :: x, y, seen
  x = 1.0_dp
  seen = 0.0_dp
  !$omp target map(tofrom: seen)
  seen = x
  x = 99.0_dp
  !$omp end target
  call tk_check('default-device-sees-host-value', seen == 1.0_dp, tk_s(seen))
  call tk_check('default-scalar-not-copied-back', x == 1.0_dp, tk_s(x))
  y = 1.0_dp
  !>>>
  !$omp target defaultmap(tofrom: scalar)
  y = y + 41.0_dp
  !$omp end target
  !<<<
  call tk_check('defaultmap-tofrom-scalar-copied-back', y == 42.0_dp, tk_s(y))
  call tk_done()
end program
