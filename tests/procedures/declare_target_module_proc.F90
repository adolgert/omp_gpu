!@ title: module function marked `declare target` is callable from a kernel
!@ spec: 4.5
!@ trace: launches >= 1
module eos
  use tk
  implicit none
contains
  !>>>
  function pressure(rho, e) result(p)
    !$omp declare target
    real(dp), intent(in) :: rho, e
    real(dp) :: p
    p = 0.4_dp*rho*e
  end function
  !<<<
end module
program t
  use eos
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: p(n)
  integer :: i, nbad
  !$omp target teams distribute parallel do map(from: p)
  do i = 1, n
     p(i) = pressure(real(i, dp), 2.0_dp)
  end do
  nbad = 0
  do i = 1, n
     if (abs(p(i) - 0.8_dp*real(i, dp)) > 1.0e-12_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
