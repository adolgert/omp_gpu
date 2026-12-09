!@ title: `declare target link(var)`: module array gets device storage only when mapped, and device routines see it
!@ spec: 4.5
!@ trace: launches >= 1
module tables
  use tk
  implicit none
  !>>>
  real(dp) :: table(1000)
  !$omp declare target link(table)
contains
  function lookup(i) result(r)
    !$omp declare target
    integer, intent(in) :: i
    real(dp) :: r
    r = table(i)
  end function
  !<<<
end module
program t
  use tables
  implicit none
  real(dp) :: seen
  integer :: i
  do i = 1, 1000
     table(i) = real(i, dp)
  end do
  seen = 0.0_dp
  !$omp target map(to: table) map(tofrom: seen)
  seen = lookup(7) + lookup(1000)
  !$omp end target
  call tk_check('device-routine-sees-mapped-link-variable', seen == 1007.0_dp, tk_s(seen))
  call tk_done()
end program
