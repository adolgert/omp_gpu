!@ title: polymorphic `class(base_t), allocatable` variable mapped; kernel reads a base-type component
!@ spec: 5.0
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
  seen = 0.0_dp
  !>>>
  !$omp target map(to: obj) map(tofrom: seen)
  seen = obj%a
  !$omp end target
  !<<<
  call tk_check('base-component-read-on-device', seen == 5.0_dp, tk_s(seen))
  call tk_done()
end program
