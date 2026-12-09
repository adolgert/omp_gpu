!@ title: kernel calls a `declare target` module function compiled in a different source file
!@ spec: 4.5
!@ extra: extra/eos_declared.F90
!@ trace: launches >= 1
program t
  use tk
  use eos_declared
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: p(n)
  integer :: i, nbad
  !>>>
  ! other file:  function pressure_dt(rho, e) ...  !$omp declare target
  !$omp target teams distribute parallel do map(from: p)
  do i = 1, n
     p(i) = pressure_dt(real(i, dp), 2.0_dp)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (abs(p(i) - 0.8_dp*real(i, dp)) > 1.0e-12_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
