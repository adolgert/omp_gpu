!@ title: `has_device_addr` on `target` accepts an address obtained with `use_device_addr`
!@ spec: 5.1
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable, target :: a(:)
  integer :: i
  allocate(a(n))
  a = 1.0_dp
  !>>>
  !$omp target data map(tofrom: a) use_device_addr(a)
  !$omp target has_device_addr(a)
  do i = 1, n
     a(i) = a(i) + real(i, dp)
  end do
  !$omp end target
  !$omp end target data
  !<<<
  call tk_check('device-writes-visible-after-region', a(1) == 2.0_dp .and. a(n) == 1.0_dp + real(n, dp), &
       'a(1)='//tk_s(a(1)))
  call tk_done()
end program
