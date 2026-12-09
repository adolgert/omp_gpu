!@ title: procedure pointer (run-time selected flux function) called inside a kernel
!@ spec: 5.0
!@ instead: portable/device_routine_plain_args: call a plain `declare target` module procedure by name, passing scalars and arrays
!@ trace: launches >= 1
module fn_m
  use tk
  implicit none
  abstract interface
     function fn_i(x) result(y)
       import :: dp
       real(dp), intent(in) :: x
       real(dp) :: y
     end function
  end interface
contains
  function twice(x) result(y)
    !$omp declare target
    real(dp), intent(in) :: x
    real(dp) :: y
    y = 2.0_dp*x
  end function
end module
program t
  use fn_m
  implicit none
  procedure(fn_i), pointer :: f
  real(dp) :: seen
  f => twice
  seen = 0.0_dp
  !>>>
  !$omp target map(tofrom: seen)
  seen = f(21.0_dp)
  !$omp end target
  !<<<
  call tk_check('indirect-call-on-device', seen == 42.0_dp, tk_s(seen))
  call tk_done()
end program
