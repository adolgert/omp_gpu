!@ title: preprocessor macros expand inside `!$omp` lines (whole directive and a function-like clause macro)
!@ spec: 4.5
!@ trace: launches >= 1
#define OMP_KERNEL_LOOP target teams distribute parallel do
#define MAP_IN(v) map(to: v)
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: a(n), b(n)
  integer :: i
  b = 2.0_dp
  a = 0.0_dp
  !>>>
  ! #define OMP_KERNEL_LOOP target teams distribute parallel do
  ! #define MAP_IN(v) map(to: v)
  !$omp OMP_KERNEL_LOOP MAP_IN(b) map(from: a)
  do i = 1, n
     a(i) = b(i) + 1.0_dp
  end do
  !<<<
  call tk_check('values', all(a == 3.0_dp))
  call tk_done()
end program
