!@ title: `atomic update` makes indirect-addressed accumulation (scatter) correct
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 200000, m = 100
  integer :: idx(n), i
  real(dp) :: acc(m)
  do i = 1, n
     idx(i) = 1 + mod(i - 1, m)
  end do
  acc = 0.0_dp
  !>>>
  !$omp target teams distribute parallel do map(to: idx) map(tofrom: acc)
  do i = 1, n
     !$omp atomic update
     acc(idx(i)) = acc(idx(i)) + 1.0_dp
  end do
  !<<<
  call tk_check('all-contributions-counted', all(acc == real(n/m, dp)), &
       'min='//tk_s(minval(acc))//' max='//tk_s(maxval(acc))//' expected='//tk_s(real(n/m, dp)))
  call tk_done()
end program
