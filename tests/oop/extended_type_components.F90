!@ title: non-polymorphic variable of an extended type: parent and child components both reach the kernel
!@ spec: 4.5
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
  type(child_t) :: c
  real(dp) :: seen
  c%a = 3.0_dp
  c%b = 4.0_dp
  seen = 0.0_dp
  !>>>
  !$omp target map(to: c) map(tofrom: seen)
  seen = c%a + 10.0_dp*c%b + 100.0_dp*c%base_t%a
  !$omp end target
  !<<<
  call tk_check('parent-and-child-components', seen == 343.0_dp, tk_s(seen))
  call tk_done()
end program
