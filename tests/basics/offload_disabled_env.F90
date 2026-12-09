!@ title: OMP_TARGET_OFFLOAD=DISABLED forces host execution
!@ spec: 5.0
!@ env: OMP_TARGET_OFFLOAD=DISABLED
!@ host-expected
!@ trace: launches == 0
program t
  use tk
  implicit none
  logical :: on_host
  on_host = .false.
  !$omp target map(tofrom: on_host)
  on_host = omp_is_initial_device()
  !$omp end target
  call tk_check('runs-on-host-when-disabled', on_host)
  call tk_done()
end program
