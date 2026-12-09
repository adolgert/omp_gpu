!@ title: kernel calls a module function from a different source file that has NO `declare target`
!@ spec: 5.0
!@ instead: procedures/separate_unit_declare_target: put `declare target` in the routine that the kernel calls
!@ extra: extra/eos_plain.F90
!@ trace: launches >= 1
program t
  use tk
  use eos_plain
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: p(n)
  integer :: i, nbad
  !>>>
  ! other file:  function pressure_plain(rho, e) ...  (no OpenMP directive)
  !$omp target teams distribute parallel do map(from: p)
  do i = 1, n
     p(i) = pressure_plain(real(i, dp), 2.0_dp)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (abs(p(i) - 0.8_dp*real(i, dp)) > 1.0e-12_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
