!@ title: parameterized derived type with a `kind` parameter (precision-generic vector), used in a kernel
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  !>>>
  type :: vec_t(k)
     integer, kind :: k = dp
     real(k) :: x(3)
  end type
  type(vec_t(dp)) :: a
  type(vec_t(kind(1.0))) :: b
  !<<<
  real(dp) :: seen
  a%x = [1.0_dp, 2.0_dp, 3.0_dp]
  b%x = [4.0, 5.0, 6.0]
  seen = 0.0_dp
  !$omp target map(to: a, b) map(tofrom: seen)
  seen = a%x(1) + a%x(2) + a%x(3) + real(b%x(1) + b%x(2) + b%x(3), dp)
  !$omp end target
  call tk_check('both-kinds-read-on-device', seen == 21.0_dp, tk_s(seen))
  call tk_done()
end program
