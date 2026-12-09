!@ title: `collapse(3)` together with `reduction(+)` and `reduction(max)` (residual norm pattern)
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: ni = 40, nj = 30, nk = 20
  real(dp), allocatable :: q(:,:,:)
  real(dp) :: s, vmax
  integer :: i, j, k
  allocate(q(ni, nj, nk))
  do k = 1, nk
     do j = 1, nj
        do i = 1, ni
           q(i, j, k) = real(i + 2*j + 3*k, dp)
        end do
     end do
  end do
  s = 0.0_dp
  vmax = -huge(1.0_dp)
  !>>>
  !$omp target teams distribute parallel do collapse(3) map(to: q) reduction(+: s) reduction(max: vmax)
  do k = 1, nk
     do j = 1, nj
        do i = 1, ni
           s = s + q(i, j, k)
           vmax = max(vmax, q(i, j, k))
        end do
     end do
  end do
  !<<<
  call tk_check('sum', s == sum(q), 'device='//tk_s(s)//' host='//tk_s(sum(q)))
  call tk_check('max', vmax == maxval(q), tk_s(vmax))
  call tk_done()
end program
