!@ title: `reduction(+)`, `reduction(max)` and `reduction(min)` in one kernel: residual norm, peak and time-step limit
!@ spec: 4.5
program t
  use tk
  implicit none
  integer, parameter :: ni = 300, nj = 200
  real(dp), allocatable :: r(:,:), speed(:,:)
  real(dp) :: r2, rmax, dtmin, h_r2, h_rmax, h_dtmin
  integer :: i, j
  allocate(r(ni, nj), speed(ni, nj))
  do j = 1, nj
     do i = 1, ni
        r(i, j) = real(mod(i*7 + j*13, 101) - 50, dp)
        speed(i, j) = 1.0_dp + real(mod(i*3 + j*5, 97), dp)
     end do
  end do
  h_r2 = 0.0_dp
  h_rmax = 0.0_dp
  h_dtmin = huge(1.0_dp)
  do j = 1, nj
     do i = 1, ni
        h_r2 = h_r2 + r(i, j)**2
        h_rmax = max(h_rmax, abs(r(i, j)))
        h_dtmin = min(h_dtmin, 1.0_dp/speed(i, j))
     end do
  end do
  r2 = 0.0_dp
  rmax = 0.0_dp
  dtmin = huge(1.0_dp)
  !$omp target enter data map(to: r, speed)
  !>>>
  !$omp target teams distribute parallel do collapse(2) reduction(+: r2) reduction(max: rmax) reduction(min: dtmin)
  do j = 1, nj
     do i = 1, ni
        r2 = r2 + r(i, j)**2
        rmax = max(rmax, abs(r(i, j)))
        dtmin = min(dtmin, 1.0_dp/speed(i, j))
     end do
  end do
  !<<<
  !$omp target exit data map(delete: r, speed)
  ! The summands are whole numbers, so the sum is exact in any order.
  call tk_check('sum-of-squares', r2 == h_r2, 'kernel='//tk_s(r2)//' host='//tk_s(h_r2))
  call tk_check('max', rmax == h_rmax, 'kernel='//tk_s(rmax)//' host='//tk_s(h_rmax))
  call tk_check('min', dtmin == h_dtmin, 'kernel='//tk_s(dtmin)//' host='//tk_s(h_dtmin))
  call tk_done()
end program
