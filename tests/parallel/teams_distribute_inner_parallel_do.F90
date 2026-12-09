!@ title: split form: `target teams distribute` outer loop with `parallel do` inner loop
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: nj = 200, ni = 500
  real(dp), allocatable :: a(:,:)
  integer :: i, j, nbad, inner_threads
  allocate(a(ni, nj))
  inner_threads = 0
  !>>>
  !$omp target teams distribute map(from: a) reduction(max: inner_threads)
  do j = 1, nj
     !$omp parallel do reduction(max: inner_threads)
     do i = 1, ni
        a(i, j) = real(i, dp) + 1000.0_dp*real(j, dp)
        inner_threads = max(inner_threads, omp_get_num_threads())
     end do
  end do
  !<<<
  nbad = 0
  do j = 1, nj
     do i = 1, ni
        if (a(i, j) /= real(i, dp) + 1000.0_dp*real(j, dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_behavior('inner-loop-is-parallel', inner_threads > 1, 'inner threads='//tk_s(inner_threads))
  call tk_done()
end program
