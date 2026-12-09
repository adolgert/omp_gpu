!@ title: `parallel workshare` nested in `target` runs whole-array assignment on the device
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 50000
  real(dp), allocatable :: a(:), b(:), c(:)
  allocate(a(n), b(n), c(n))
  b = 1.0_dp
  c = 2.0_dp
  a = 0.0_dp
  !>>>
  !$omp target map(to: b, c) map(from: a)
  !$omp parallel workshare
  a(:) = b(:) + 2.0_dp*c(:)
  !$omp end parallel workshare
  !$omp end target
  !<<<
  call tk_check('values', all(a == 5.0_dp), 'mismatches='//tk_s(count(a /= 5.0_dp)))
  call tk_done()
end program
