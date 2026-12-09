!@ title: a `map` on already-present data transfers nothing; the `always` modifier forces the transfer
!@ spec: 4.5
!@ assumes: separate-memory
!@ trace: launches >= 3
program t
  use tk
  implicit none
  integer, parameter :: n = 1000
  real(dp) :: a(n), seen
  integer :: i
  a = 1.0_dp
  seen = 0.0_dp
  !$omp target data map(tofrom: a)
  !$omp target map(tofrom: a)
  do i = 1, n
     a(i) = 5.0_dp
  end do
  !$omp end target
  call tk_memory('present-tofrom-does-not-copy-back', all(a == 1.0_dp), 'host a(1)='//tk_s(a(1)))
  a = 3.0_dp
  !$omp target map(to: a) map(tofrom: seen)
  seen = a(1)
  !$omp end target
  call tk_memory('present-to-does-not-re-upload', seen == 5.0_dp, 'device saw '//tk_s(seen))
  !>>>
  !$omp target map(always, to: a) map(tofrom: seen)
  seen = a(1)
  !$omp end target
  !<<<
  call tk_check('always-to-uploads', seen == 3.0_dp, 'device saw '//tk_s(seen))
  !$omp target map(always, from: a)
  do i = 1, n
     a(i) = 6.0_dp
  end do
  !$omp end target
  call tk_check('always-from-downloads', all(a == 6.0_dp), 'host a(1)='//tk_s(a(1)))
  !$omp end target data
  call tk_done()
end program
