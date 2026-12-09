!@ title: TRAP: the host reads persistent data after a kernel wrote it, with no `target update from`
!@ spec: 4.5
!@ trap
!@ instead: portable/persistent_data_update: `target update from(u)` before the host reads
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
  nstale = count(u == 1.0_dp)        ! host read, no update: old values or new ones?
  !<<<
  !$omp target exit data map(delete: u)
  call tk_memory('host-still-has-old-values', nstale == n, 'old values seen by host: '//tk_s(nstale)//' of '//tk_s(n))
  call tk_done()
end program
