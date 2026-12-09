!@ title: math intrinsics in a kernel agree with the host (sqrt exp log sin cos tanh atan2 ** abs sign mod min max)
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 64, nf = 14
  real(dp) :: d(nf, n), h(nf, n), x, err(nf)
  integer :: i, f
  character(*), parameter :: names = 'sqrt exp log sin cos tanh atan2 pow-real pow-int abs sign mod min max'
  !$omp target teams distribute parallel do private(x) map(from: d)
  do i = 1, n
     x = 0.1_dp + 0.05_dp*real(i, dp)
     d(1, i) = sqrt(x)
     d(2, i) = exp(x)
     d(3, i) = log(x)
     d(4, i) = sin(x)
     d(5, i) = cos(x)
     d(6, i) = tanh(x)
     d(7, i) = atan2(x, 2.0_dp)
     d(8, i) = x**1.7_dp
     d(9, i) = x**3
     d(10, i) = abs(-x)
     d(11, i) = sign(x, -1.0_dp)
     d(12, i) = mod(x, 0.3_dp)
     d(13, i) = min(x, 1.0_dp)
     d(14, i) = max(x, 1.0_dp)
  end do
  do i = 1, n
     x = 0.1_dp + 0.05_dp*real(i, dp)
     h(1, i) = sqrt(x)
     h(2, i) = exp(x)
     h(3, i) = log(x)
     h(4, i) = sin(x)
     h(5, i) = cos(x)
     h(6, i) = tanh(x)
     h(7, i) = atan2(x, 2.0_dp)
     h(8, i) = x**1.7_dp
     h(9, i) = x**3
     h(10, i) = abs(-x)
     h(11, i) = sign(x, -1.0_dp)
     h(12, i) = mod(x, 0.3_dp)
     h(13, i) = min(x, 1.0_dp)
     h(14, i) = max(x, 1.0_dp)
  end do
  do f = 1, nf
     err(f) = maxval(abs(d(f, :) - h(f, :))/max(abs(h(f, :)), 1.0e-30_dp))
  end do
  call tk_info('functions', names)
  call tk_info('max_relative_error', tk_s(maxval(err)))
  call tk_check('all-within-1e-12-of-host', maxval(err) < 1.0e-12_dp, &
       'worst function index='//tk_s(maxloc(err, 1))//' rel err='//tk_s(maxval(err)))
  call tk_done()
end program
