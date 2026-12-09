!@ title: `target nowait` inside `parallel`+`single`: the encountering thread continues while the kernel runs (timed)
!@ spec: 4.5
!@ instead: portable/persistent_data_update: synchronous kernels and data directives, no `nowait` or `depend`
!@ trace: launches >= 3
program t
  use tk
  implicit none
  integer(8) :: n, k, cnt
  real(dp) :: x, t0, t1, t2, tcal
  ! warm up the device, then size the kernel to about one second
  n = 1000
  call spin_sync(n, x, cnt)
  n = 20000000_8
  t0 = omp_get_wtime()
  call spin_sync(n, x, cnt)
  tcal = max(omp_get_wtime() - t0, 1.0e-4_dp)
  n = int(real(n, dp)/tcal, 8)
  x = 0.3_dp
  cnt = 0
  t0 = omp_get_wtime()
  !>>>
  !$omp parallel num_threads(2)
  !$omp single
  t0 = omp_get_wtime()
  !$omp target nowait map(tofrom: x, cnt) firstprivate(n)
  do k = 1, n
     x = 3.7_dp*x*(1.0_dp - x)
     cnt = cnt + 1
  end do
  !$omp end target
  t1 = omp_get_wtime()      ! asynchronous if we get here long before the kernel finishes
  !$omp taskwait
  t2 = omp_get_wtime()
  !$omp end single
  !$omp end parallel
  !<<<
  call tk_info('kernel_seconds', tk_s(t2 - t0))
  call tk_info('seconds_until_host_continued', tk_s(t1 - t0))
  call tk_check('result-complete-after-taskwait', cnt == n .and. x > 0.0_dp .and. x < 1.0_dp, &
       'iterations='//tk_s(cnt)//' of '//tk_s(n))
  call tk_behavior('host-continues-while-kernel-runs', (t1 - t0) < 0.3_dp*(t2 - t0), &
       'host resumed after '//tk_s(t1 - t0)//' s of a '//tk_s(t2 - t0)//' s kernel')
  call tk_done()
contains
  subroutine spin_sync(n, x, cnt)
    integer(8), intent(in) :: n
    real(dp), intent(out) :: x
    integer(8), intent(out) :: cnt
    integer(8) :: k
    x = 0.3_dp
    cnt = 0
    !$omp target map(tofrom: x, cnt) firstprivate(n)
    do k = 1, n
       x = 3.7_dp*x*(1.0_dp - x)
       cnt = cnt + 1
    end do
    !$omp end target
  end subroutine
end program
