!@ title: `target update from(a(1:n:2))` with a stride moves only every other element
!@ spec: 5.0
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
  !$omp target update from(a(1:n:2))
  !<<<
  nbad = count(a(1:n:2) /= 2.0_dp)
  call tk_check('odd-elements-updated', nbad == 0, 'stale='//tk_s(nbad))
  nbad = count(a(2:n:2) /= 1.0_dp)
  call tk_check('even-elements-untouched', nbad == 0, 'overwritten='//tk_s(nbad))
  !$omp target exit data map(delete: a)
  call tk_done()
end program
