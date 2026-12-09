!@ title: the parallel loop form is much faster than the same loop in a serial `target` region (real GPU parallelism)
!@ spec: 4.5
!@ trace: launches >= 4
program t
  use tk
  implicit none
  integer, parameter :: n = 4000000
  real(dp), allocatable :: a(:), b(:)
  real(dp) :: t0, t_serial, t_par
  integer :: i, r
  allocate(a(n), b(n))
  do i = 1, n
     b(i) = real(i, dp)
  end do
  a = 0.0_dp
  t_serial = huge(1.0_dp)
  t_par = huge(1.0_dp)
  !$omp target data map(to: b) map(from: a)
  do r = 1, 3
     t0 = omp_get_wtime()
     !$omp target
     do i = 1, n
        a(i) = sqrt(b(i)) + 1.0_dp
     end do
     !$omp end target
     t_serial = min(t_serial, omp_get_wtime() - t0)
     t0 = omp_get_wtime()
     !>>>
     !$omp target teams distribute parallel do
     do i = 1, n
        a(i) = sqrt(b(i)) + 1.0_dp
     end do
     !<<<
     t_par = min(t_par, omp_get_wtime() - t0)
  end do
  !$omp end target data
  call tk_info('serial_target_ms', tk_s(1000.0_dp*t_serial))
  call tk_info('parallel_ms', tk_s(1000.0_dp*t_par))
  call tk_info('speedup', tk_s(t_serial/t_par))
  call tk_check('values', a(1) == 2.0_dp .and. abs(a(n) - (sqrt(real(n, dp)) + 1.0_dp)) < 1.0e-9_dp)
  call tk_behavior('at-least-10x-faster-than-serial-target', t_serial > 10.0_dp*t_par, &
       'speedup '//tk_s(t_serial/t_par))
  call tk_done()
end program
