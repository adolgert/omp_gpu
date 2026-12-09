!@ title: `reduction` with +, max, min, integer + and .or. on a combined target loop
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:)
  real(dp) :: s, vmax, vmin
  integer :: i, cnt
  logical :: any_neg
  allocate(a(n))
  do i = 1, n
     a(i) = real(mod(i*37, 1001), dp) - 500.0_dp
  end do
  s = 0.0_dp
  vmax = -huge(1.0_dp)
  vmin = huge(1.0_dp)
  cnt = 0
  any_neg = .false.
  !>>>
  !$omp target teams distribute parallel do map(to: a) &
  !$omp&   reduction(+: s, cnt) reduction(max: vmax) reduction(min: vmin) reduction(.or.: any_neg)
  do i = 1, n
     s = s + a(i)
     vmax = max(vmax, a(i))
     vmin = min(vmin, a(i))
     if (a(i) > 0.0_dp) cnt = cnt + 1
     any_neg = any_neg .or. (a(i) < 0.0_dp)
  end do
  !<<<
  call tk_check('sum', s == sum(a), 'device='//tk_s(s)//' host='//tk_s(sum(a)))
  call tk_check('max', vmax == maxval(a), tk_s(vmax))
  call tk_check('min', vmin == minval(a), tk_s(vmin))
  call tk_check('integer-count', cnt == count(a > 0.0_dp), tk_s(cnt))
  call tk_check('logical-or', any_neg .eqv. any(a < 0.0_dp))
  call tk_done()
end program
