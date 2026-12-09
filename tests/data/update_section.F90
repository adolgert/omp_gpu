!@ title: `target update from(a(lo:hi))` moves only the named contiguous section
!@ spec: 4.5
!@ assumes: separate-memory
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 1000
  real(dp), allocatable :: a(:)
  integer :: i, nbad
  allocate(a(n))
  a = 1.0_dp
  !$omp target enter data map(to: a)
  !$omp target
  do i = 1, n
     a(i) = 2.0_dp
  end do
  !$omp end target
  !>>>
  !$omp target update from(a(101:200))
  !<<<
  nbad = count(a(101:200) /= 2.0_dp)
  call tk_check('section-updated', nbad == 0, 'stale='//tk_s(nbad))
  nbad = count(a(1:100) /= 1.0_dp) + count(a(201:n) /= 1.0_dp)
  call tk_memory('rest-untouched', nbad == 0, 'overwritten='//tk_s(nbad))
  !$omp target exit data map(delete: a)
  call tk_done()
end program
