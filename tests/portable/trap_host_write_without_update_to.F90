!@ title: TRAP: the host changes persistent data and a kernel reads it, with no `target update to`
!@ spec: 4.5
!@ trap
!@ instead: portable/persistent_data_update: `target update to(u)` after the host writes
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable :: u(:)
  real(dp) :: tot
  integer :: i
  allocate(u(n))
  u = 1.0_dp
  tot = 0.0_dp
  !>>>
  !$omp target enter data map(to: u)
  u = 2.0_dp                         ! host write, no update
  !$omp target teams distribute parallel do reduction(+: tot)
  do i = 1, n
     tot = tot + u(i)                ! old values or new ones?
  end do
  !<<<
  !$omp target exit data map(delete: u)
  call tk_memory('kernel-still-has-old-values', tot == real(n, dp), 'kernel sum='//tk_s(tot)// &
       ' (old values give '//tk_s(real(n, dp))//')')
  call tk_done()
end program
