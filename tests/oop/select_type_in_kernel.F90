!@ title: `select type` on a mapped polymorphic variable inside a kernel
!@ spec: 5.0
!@ instead: portable/device_routine_plain_args: call a plain `declare target` module procedure by name, passing scalars and arrays
!@ trace: launches >= 1
program t
  use tk
  implicit none
  type :: base_t
     real(dp) :: a = 0.0_dp
  end type
  type, extends(base_t) :: child_t
     real(dp) :: b = 0.0_dp
  end type
  class(base_t), allocatable :: obj
  real(dp) :: seen
  allocate(child_t :: obj)
  obj%a = 5.0_dp
  select type (obj)
  type is (child_t)
     obj%b = 6.0_dp
  end select
  seen = 0.0_dp
  !>>>
  !$omp target map(to: obj) map(tofrom: seen)
  select type (obj)
  type is (child_t)
     seen = obj%a + 10.0_dp*obj%b
  class default
     seen = -1.0_dp
  end select
  !$omp end target
  !<<<
  call tk_check('dynamic-type-resolved-on-device', seen == 65.0_dp, tk_s(seen))
  call tk_done()
end program
