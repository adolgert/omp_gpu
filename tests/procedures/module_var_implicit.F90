!@ title: module scalar, module parameter and module array used directly in a kernel with no directive on them
!@ spec: 4.5
!@ trace: launches >= 1
module cfg
  use tk
  implicit none
  real(dp), parameter :: cfl = 0.5_dp
  real(dp) :: dt = 0.25_dp
  real(dp) :: coef(3) = [1.0_dp, 2.0_dp, 3.0_dp]
end module
program t
  use cfg
  implicit none
  integer, parameter :: n = 1000
  real(dp) :: r(n)
  integer :: i
  dt = 0.125_dp
  coef(2) = 20.0_dp
  !>>>
  !$omp target teams distribute parallel do map(from: r)
  do i = 1, n
     r(i) = cfl*dt + coef(2)      ! cfl: parameter, dt: module scalar, coef: module array
  end do
  !<<<
  call tk_check('kernel-sees-current-host-values', all(r == 0.5_dp*0.125_dp + 20.0_dp), 'r(1)='//tk_s(r(1)))
  call tk_done()
end program
