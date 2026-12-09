!@ title: `allocate`/`deallocate` of a private allocatable work array inside the kernel loop body
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 2000
  real(dp), allocatable :: w(:)
  real(dp) :: r(n)
  integer :: i, k, nbad
  !>>>
  !$omp target teams distribute parallel do private(w, k) map(from: r)
  do i = 1, n
     allocate(w(8))
     do k = 1, 8
        w(k) = real(i*k, dp)
     end do
     r(i) = w(1) + w(8)
     deallocate(w)
  end do
  !<<<
  nbad = 0
  do i = 1, n
     if (r(i) /= 9.0_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
