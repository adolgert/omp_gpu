!@ title: dynamic dispatch: overridden type-bound procedure called through a polymorphic variable in a kernel
!@ spec: 5.0
!@ instead: portable/device_routine_plain_args: call a plain `declare target` module procedure by name, passing scalars and arrays
!@ trace: launches >= 1
module flux_m
  use tk
  implicit none
  !>>>
  type :: flux_t
   contains
     procedure :: eval => eval_base
  end type
  type, extends(flux_t) :: upwind_t
   contains
     procedure :: eval => eval_upwind
  end type
contains
  function eval_base(this, x) result(y)
    !$omp declare target
    class(flux_t), intent(in) :: this
    real(dp), intent(in) :: x
    real(dp) :: y
    y = x
  end function
  function eval_upwind(this, x) result(y)
    !$omp declare target
    class(upwind_t), intent(in) :: this
    real(dp), intent(in) :: x
    real(dp) :: y
    y = 2.0_dp*x
  end function
  !<<<
end module
program t
  use flux_m
  implicit none
  class(flux_t), allocatable :: f
  real(dp) :: seen
  allocate(upwind_t :: f)
  seen = 0.0_dp
  !$omp target map(to: f) map(tofrom: seen)
  seen = f%eval(21.0_dp)
  !$omp end target
  call tk_check('override-selected-on-device', seen == 42.0_dp, tk_s(seen)//' (21 means the base version ran)')
  call tk_done()
end program
