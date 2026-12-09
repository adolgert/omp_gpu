!@ title: `depend` chain where the middle task is a combined `target teams distribute parallel do nowait`
!@ flags[amdflang]: -fopenmp-version=60
!@ spec: 4.5
!@ instead: portable/persistent_data_update: synchronous kernels and data directives, no `nowait` or `depend`
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: a(:)
  integer :: i, nbad
  allocate(a(n))
  a = 1.0_dp
  !$omp parallel num_threads(2)
  !$omp single
  !>>>
  !$omp target enter data nowait map(to: a) depend(out: a)
  !$omp target teams distribute parallel do nowait depend(inout: a)
  do i = 1, n
     a(i) = a(i) + real(i, dp)
  end do
  !$omp target exit data nowait map(from: a) depend(in: a)
  !$omp taskwait
  !<<<
  !$omp end single
  !$omp end parallel
  nbad = 0
  do i = 1, n
     if (a(i) /= 1.0_dp + real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('chain-ran-in-order', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
