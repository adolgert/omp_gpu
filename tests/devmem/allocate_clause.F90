!@ title: `allocate(allocator: list)` clause with `uses_allocators` for a private array on a target loop
!@ spec: 5.0
!@ instead: parallel/private_work_array: an ordinary `private` work array on the directive
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 2000
  real(dp) :: w(8), r(n)
  integer :: i, k, nbad
  !>>>
  !$omp target teams distribute parallel do private(w, k) map(from: r) &
  !$omp&   uses_allocators(omp_default_mem_alloc) allocate(omp_default_mem_alloc: w)
  do i = 1, n
     do k = 1, 8
        w(k) = real(i*k, dp)
     end do
     r(i) = w(1) + w(8)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (r(i) /= 9.0_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
