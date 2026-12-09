!@ title: `reduction(+: array)` on a small array (per-bin sums)
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000, nb = 8
  real(dp) :: bins(nb), ref(nb)
  integer :: i, b
  bins = 0.0_dp
  ref = 0.0_dp
  do i = 1, n
     ref(1 + mod(i, nb)) = ref(1 + mod(i, nb)) + real(i, dp)
  end do
  !>>>
  !$omp target teams distribute parallel do reduction(+: bins) private(b)
  do i = 1, n
     b = 1 + mod(i, nb)
     bins(b) = bins(b) + real(i, dp)
  end do
  !<<<
  call tk_check('bins', all(bins == ref), 'max abs diff='//tk_s(maxval(abs(bins - ref))))
  call tk_done()
end program
