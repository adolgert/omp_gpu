!@ title: `nowait` + `depend` + `map(always, ...)` on data already present in a `target data` region
!@ spec: 4.5
!@ instead: portable/persistent_data_update: synchronous kernels and data directives, no `nowait` or `depend`
!@ trace: launches >= 2
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: a(n), b(n)
  integer :: i
  a = 1.0_dp
  b = 0.0_dp
  !$omp target data map(to: a) map(alloc: b)
  a = 2.0_dp
  !$omp parallel num_threads(2)
  !$omp single
  !>>>
  !$omp target nowait depend(out: b) map(always, to: a) map(alloc: b)
  do i = 1, n
     b(i) = a(i) + 1.0_dp
  end do
  !$omp end target
  !$omp target nowait depend(in: b) map(always, from: b)
  do i = 1, n
     b(i) = 2.0_dp*b(i)
  end do
  !$omp end target
  !<<<
  !$omp end single
  !$omp end parallel
  !$omp end target data
  call tk_check('always-to-uploaded-and-order-kept-and-always-from-downloaded', all(b == 6.0_dp), &
       'b(1)='//tk_s(b(1))//' (expected 6)')
  call tk_done()
end program
