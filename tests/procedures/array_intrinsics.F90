!@ title: array intrinsics on small private arrays in a kernel: matmul, dot_product, sum, maxval, array constructor
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 5000
  real(dp) :: m(3, 3), v(3), w(3), r(n), ri
  integer :: i, nbad
  !>>>
  !$omp target teams distribute parallel do private(m, v, w) map(from: r)
  do i = 1, n
     v = [1.0_dp, 2.0_dp, 3.0_dp]*real(i, dp)
     m = 0.0_dp
     m(1, 1) = 1.0_dp
     m(2, 2) = 2.0_dp
     m(3, 3) = 3.0_dp
     w = matmul(m, v)
     r(i) = sum(w) + maxval(v) + dot_product(v, v)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     ri = real(i, dp)
     if (r(i) /= 14.0_dp*ri + 3.0_dp*ri + 14.0_dp*ri*ri) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
