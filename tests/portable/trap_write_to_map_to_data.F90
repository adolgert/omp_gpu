!@ title: TRAP: a kernel uses a `map(to:)` array as scratch and the host expects its own values afterwards
!@ spec: 4.5
!@ trap
!@ instead: parallel/private_work_array: give the kernel a `private` work array, or a separate array mapped `alloc`
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable :: coef(:), out(:)
  integer :: i, nkept
  allocate(coef(n), out(n))
  coef = 3.0_dp
  !>>>
  !$omp target teams distribute parallel do map(to: coef) map(from: out)
  do i = 1, n
     coef(i) = coef(i)*coef(i)       ! overwrites an input
     out(i) = coef(i) + 1.0_dp
  end do
  nkept = count(coef == 3.0_dp)      ! host: is the input still what it was?
  !<<<
  call tk_check('kernel-result', all(out == 10.0_dp))
  call tk_memory('host-input-unchanged', nkept == n, 'inputs unchanged on host: '//tk_s(nkept)//' of '//tk_s(n))
  call tk_done()
end program
