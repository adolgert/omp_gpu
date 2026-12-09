!@ title: with two or more GPUs, `device(d)` selects each one and each keeps its own copy of mapped data
!@ spec: 4.5
!@ assumes: offload
!@ trace: launches >= 2
program t
  use tk
  implicit none
  integer, parameter :: maxdev = 16
  integer :: ndev, d, nbad
  real(dp) :: x, seen(0:maxdev - 1)
  logical :: on_host(0:maxdev - 1)
  ndev = min(omp_get_num_devices(), maxdev)
  call tk_info('num_devices', tk_s(ndev))
  if (ndev < 2) then
     call tk_skip('needs at least 2 offload devices; this machine has '//tk_s(ndev))
     call tk_done()
     stop
  end if
  x = 0.0_dp
  !>>>
  do d = 0, ndev - 1
     x = real(100 + d, dp)
     !$omp target enter data device(d) map(to: x)
  end do
  x = -1.0_dp
  do d = 0, ndev - 1
     !$omp target device(d) map(to: x) map(from: seen(d), on_host(d))
     seen(d) = x
     on_host(d) = omp_is_initial_device()
     !$omp end target
  end do
  !<<<
  nbad = 0
  do d = 0, ndev - 1
     if (seen(d) /= real(100 + d, dp)) nbad = nbad + 1
     !$omp target exit data device(d) map(delete: x)
  end do
  call tk_check('all-devices-offload', .not. any(on_host(0:ndev - 1)))
  call tk_check('each-device-has-its-own-copy', nbad == 0, 'devices with wrong value='//tk_s(nbad))
  call tk_done()
end program
