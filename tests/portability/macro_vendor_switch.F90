!@ title: per-compiler directive chosen with #if on vendor macros (__NVCOMPILER / __flang__)
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: a(n)
  integer :: i
  character(:), allocatable :: branch
  a = 0.0_dp
  !>>>
#if defined(__NVCOMPILER)
  !$omp target teams loop map(from: a)
#elif defined(__flang__)
  !$omp target teams distribute parallel do map(from: a)
#else
  !$omp target teams distribute parallel do simd map(from: a)
#endif
  do i = 1, n
     a(i) = real(i, dp)
  end do
  !<<<
#if defined(__NVCOMPILER)
  branch = '__NVCOMPILER'
#elif defined(__flang__)
  branch = '__flang__'
#else
  branch = 'neither macro defined'
#endif
  call tk_info('branch_taken', branch)
  call tk_check('a-vendor-macro-is-defined', branch /= 'neither macro defined', branch)
  call tk_check('values', a(1) == 1.0_dp .and. a(n) == real(n, dp))
  call tk_done()
end program
