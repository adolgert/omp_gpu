!@ title: `target data if(cond)`: when false no device copy is kept, so an inner `target` maps and copies back itself
!@ spec: 4.5
!@ assumes: separate-memory
!@ trace: launches >= 2
program t
  use tk
  implicit none
  integer, parameter :: n = 1000
  real(dp) :: a(n)
  logical :: flag
  integer :: i
  a = 1.0_dp
  flag = .false.
  !>>>
  !$omp target data if(flag) map(tofrom: a)
  !$omp target map(tofrom: a)
  do i = 1, n
     a(i) = a(i) + 1.0_dp
  end do
  !$omp end target
  !<<<
  call tk_check('if-false-inner-target-copies-back-immediately', all(a == 2.0_dp), 'a(1)='//tk_s(a(1)))
  !$omp end target data
  a = 1.0_dp
  flag = .true.
  !$omp target data if(flag) map(tofrom: a)
  !$omp target map(tofrom: a)
  do i = 1, n
     a(i) = a(i) + 1.0_dp
  end do
  !$omp end target
  call tk_memory('if-true-copy-back-deferred-to-region-end', all(a == 1.0_dp), 'a(1)='//tk_s(a(1)))
  !$omp end target data
  call tk_check('if-true-copied-back-at-region-end', all(a == 2.0_dp), 'a(1)='//tk_s(a(1)))
  call tk_done()
end program
