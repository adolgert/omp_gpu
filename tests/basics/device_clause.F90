!@ title: `device` clause: default device number offloads, initial device number stays on host
!@ spec: 5.0
!@ assumes: offload
!@ trace: launches == 1
program t
  use tk
  implicit none
  logical :: on_host_dev, on_host_init, on_host_ndev
  integer :: dev, host
  dev = omp_get_default_device()
  host = omp_get_initial_device()
  on_host_dev = .true.
  on_host_init = .false.
  on_host_ndev = .false.
  !>>>
  !$omp target device(dev) map(tofrom: on_host_dev)
  on_host_dev = omp_is_initial_device()
  !$omp end target
  !$omp target device(host) map(tofrom: on_host_init)
  on_host_init = omp_is_initial_device()
  !$omp end target
  !<<<
  !$omp target device(omp_get_num_devices()) map(tofrom: on_host_ndev)
  on_host_ndev = omp_is_initial_device()
  !$omp end target
  call tk_info('default_device', tk_s(dev))
  call tk_info('initial_device', tk_s(host))
  call tk_check('device(default)-runs-on-device', .not. on_host_dev)
  call tk_check('device(initial)-runs-on-host', on_host_init)
  call tk_check('device(omp_get_num_devices())-runs-on-host', on_host_ndev)
  call tk_done()
end program
