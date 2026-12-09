!@ title: `map(present, to:)` is accepted when the data is already on the device and uses the device copy
!@ spec: 5.1
!@ assumes: separate-memory
!@ trace: launches >= 1
program t
  use tk
  implicit none
  real(dp), allocatable :: a(:)
  real(dp) :: seen
  allocate(a(1000))
  a = 1.0_dp
  seen = 0.0_dp
  !$omp target enter data map(to: a)
  a = 2.0_dp
  !>>>
  !$omp target map(present, to: a) map(tofrom: seen)
  seen = a(1)
  !$omp end target
  !<<<
  !$omp target exit data map(delete: a)
  call tk_memory('uses-existing-device-copy', seen == 1.0_dp, 'device saw '//tk_s(seen))
  call tk_done()
end program
