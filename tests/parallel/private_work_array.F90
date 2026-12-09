!@ title: `private` small work array per iteration, and `firstprivate` array initialised from the host
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 20000
  real(dp) :: w(5), w0(5), r(n), r0(n)
  integer :: i, k, nbad
  w = -1.0_dp
  w0 = [1.0_dp, 2.0_dp, 3.0_dp, 4.0_dp, 5.0_dp]
  !>>>
  !$omp target teams distribute parallel do private(w, k) firstprivate(w0) map(from: r, r0)
  do i = 1, n
     do k = 1, 5
        w(k) = real(i*k, dp)
     end do
     r(i) = w(1) + w(2) + w(3) + w(4) + w(5)
     w0(1) = w0(1) + real(i, dp)
     r0(i) = w0(1) + w0(5)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (r(i) /= 15.0_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('private-array-per-iteration', nbad == 0, 'mismatches='//tk_s(nbad))
  nbad = 0
  do i = 1, n
     if (r0(i) /= 6.0_dp + real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('firstprivate-array-initialised-per-thread-copy', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_check('host-arrays-untouched', all(w == -1.0_dp) .and. w0(1) == 1.0_dp)
  call tk_done()
end program
