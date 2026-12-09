!@ title: kernel calls an internal (contained) procedure and a module elemental function
!@ spec: 4.5
!@ trace: launches >= 1
module fx
  use tk
  implicit none
contains
  elemental function sq(x) result(y)
    !$omp declare target
    real(dp), intent(in) :: x
    real(dp) :: y
    y = x*x
  end function
end module
program t
  use fx
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: r(n)
  integer :: i, nbad
  !>>>
  !$omp target teams distribute parallel do map(from: r)
  do i = 1, n
     r(i) = sq(real(i, dp)) + half(real(i, dp))
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (r(i) /= real(i, dp)**2 + 0.5_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
contains
  function half(x) result(y)
    !$omp declare target
    real(dp), intent(in) :: x
    real(dp) :: y
    y = 0.5_dp*x
  end function
end program
