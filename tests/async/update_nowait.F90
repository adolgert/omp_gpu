!@ title: `target update to(...) nowait` completes by `taskwait`
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 1000000
  real(dp), allocatable :: a(:)
  real(dp) :: tot
  integer :: i
  allocate(a(n))
  a = 1.0_dp
  !$omp target enter data map(to: a)
  a = 2.0_dp
  !>>>
  !$omp target update to(a) nowait
  !$omp taskwait
  !<<<
  tot = 0.0_dp
  !$omp target teams distribute parallel do reduction(+: tot)
  do i = 1, n
     tot = tot + a(i)
  end do
  !$omp target exit data map(delete: a)
  call tk_check('device-has-updated-values', tot == 2.0_dp*n, tk_s(tot))
  call tk_done()
end program
