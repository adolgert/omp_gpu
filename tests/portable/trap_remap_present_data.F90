!@ title: TRAP: `map(to:)` on a `target` inside a data region is expected to send the host's new values
!@ spec: 4.5
!@ trap
!@ instead: portable/persistent_data_update: `target update to(a)`; a `map` of data that is already present moves nothing
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable :: a(:)
  real(dp) :: tot
  integer :: i
  allocate(a(n))
  a = 1.0_dp
  tot = 0.0_dp
  !>>>
  !$omp target data map(to: a)
  a = 2.0_dp
  !$omp target teams distribute parallel do map(to: a) reduction(+: tot)
  do i = 1, n
     tot = tot + a(i)                ! 1.0 everywhere (already present: no transfer) or 2.0?
  end do
  !$omp end target data
  !<<<
  call tk_memory('kernel-still-has-old-values', tot == real(n, dp), 'kernel sum='//tk_s(tot)// &
       ' (old values give '//tk_s(real(n, dp))//')')
  call tk_done()
end program
