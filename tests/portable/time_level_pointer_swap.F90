!@ title: two time levels held in mapped pointer arrays and swapped on the host each step
!@ spec: 4.5
program t
  use tk
  implicit none
  integer, parameter :: n = 10000, nsteps = 5
  real(dp), pointer :: uold(:), unew(:), tmp(:)
  integer :: i, step, nbad
  allocate(uold(n), unew(n))
  do i = 1, n
     uold(i) = real(i, dp)
     unew(i) = 0.0_dp
  end do
  !>>>
  !$omp target enter data map(to: uold, unew)
  do step = 1, nsteps
     !$omp target teams distribute parallel do
     do i = 1, n
        unew(i) = uold(i) + 1.0_dp
     end do
     tmp => uold                     ! swap on the host: no data moves
     uold => unew
     unew => tmp
  end do
  !$omp target update from(uold)     ! the newest level, whichever array holds it
  !$omp target exit data map(delete: uold, unew)
  !<<<
  nbad = 0
  do i = 1, n
     if (uold(i) /= real(i + nsteps, dp)) nbad = nbad + 1
  end do
  call tk_check('newest-level-after-odd-number-of-swaps', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
