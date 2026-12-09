!@ title: `if` clause on `target` selects host or device at run time
!@ spec: 4.5
!@ assumes: offload
!@ trace: launches == 1
program t
  use tk
  implicit none
  logical :: on_host_false, on_host_true, flag
  on_host_false = .false.
  on_host_true = .true.
  flag = .false.
  !>>>
  !$omp target if(flag) map(tofrom: on_host_false)
  on_host_false = omp_is_initial_device()
  !$omp end target
  !<<<
  flag = .true.
  !$omp target if(flag) map(tofrom: on_host_true)
  on_host_true = omp_is_initial_device()
  !$omp end target
  call tk_check('if-false-runs-on-host', on_host_false)
  call tk_check('if-true-runs-on-device', .not. on_host_true)
  call tk_done()
end program
