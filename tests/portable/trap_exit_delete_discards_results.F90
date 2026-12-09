!@ title: TRAP: results left on the device are dropped with `exit data map(delete:)` and the host copy is used
!@ spec: 4.5
!@ trap
!@ instead: portable/persistent_data_update: `target update from(u)` first, or `target exit data map(from: u)`
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable :: u(:)
  integer :: i, nstale
  allocate(u(n))
  u = 1.0_dp
  !>>>
  !$omp target enter data map(to: u)
  !$omp target teams distribute parallel do
  do i = 1, n
     u(i) = 2.0_dp
  end do
  !$omp target exit data map(delete: u)
  nstale = count(u == 1.0_dp)        ! host: results lost, or there anyway?
  !<<<
  call tk_memory('host-lost-kernel-results', nstale == n, 'old values seen by host: '//tk_s(nstale)//' of '//tk_s(n))
  call tk_done()
end program
