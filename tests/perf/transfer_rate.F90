!@ title: host->device and device->host transfer rate for a 400 MB array via `target update`
!@ spec: 4.5
!@ trace: h2d_bytes >= 400000000
!@ host-expected
program t
  use tk
  implicit none
  integer, parameter :: n = 50000000     ! 400 MB
  real(dp), allocatable :: a(:)
  real(dp) :: t0, t_to, t_from
  integer :: r
  allocate(a(n))
  a = 1.0_dp
  t_to = huge(1.0_dp)
  t_from = huge(1.0_dp)
  !$omp target enter data map(to: a)
  do r = 1, 4
     !>>>
     t0 = omp_get_wtime()
     !$omp target update to(a)
     t_to = min(t_to, omp_get_wtime() - t0)
     t0 = omp_get_wtime()
     !$omp target update from(a)
     t_from = min(t_from, omp_get_wtime() - t0)
     !<<<
  end do
  !$omp target exit data map(delete: a)
  call tk_info('host_to_device_GB_per_s', tk_s(8.0e-9_dp*n/t_to))
  call tk_info('device_to_host_GB_per_s', tk_s(8.0e-9_dp*n/t_from))
  call tk_check('data-intact', a(1) == 1.0_dp .and. a(n) == 1.0_dp)
  call tk_done()
end program
