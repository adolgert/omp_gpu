!@ title: `map(alloc:)` moves no array data in either direction (checked against the runtime's transfer trace)
!@ spec: 4.5
!@ assumes: separate-memory
!@ trace: launches >= 1
!@ trace: h2d_bytes < 800000
!@ trace: d2h_bytes < 800000
program t
  use tk
  implicit none
  integer, parameter :: n = 100000   ! 800000 bytes
  real(dp), allocatable :: a(:)
  real(dp) :: tot
  integer :: i
  allocate(a(n))
  a = 1.0_dp
  tot = 0.0_dp
  !>>>
  !$omp target teams distribute parallel do map(alloc: a) map(tofrom: tot) reduction(+: tot)
  do i = 1, n
     a(i) = 2.0_dp
     tot = tot + a(i)
  end do
  !<<<
  call tk_check('device-scratch-usable', tot == 2.0_dp*n, tk_s(tot))
  call tk_memory('host-unchanged', all(a == 1.0_dp))
  call tk_done()
end program
