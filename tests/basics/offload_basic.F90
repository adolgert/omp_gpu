!@ title: `target` region executes on the GPU, not the host
!@ spec: 4.5
!@ assumes: offload
!@ trace: launches >= 1
program t
  use tk
  implicit none
  logical :: on_host
  on_host = .true.
  !>>>
  !$omp target map(tofrom: on_host)
  on_host = omp_is_initial_device()
  !$omp end target
  !<<<
  call tk_check('omp_get_num_devices>0', omp_get_num_devices() > 0, 'ndev='//tk_s(omp_get_num_devices()))
  call tk_check('omp_is_initial_device-false-in-target', .not. on_host)
  call tk_done()
end program
