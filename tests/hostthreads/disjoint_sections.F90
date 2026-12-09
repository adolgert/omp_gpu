!@ title: 4 host threads concurrently map and update disjoint columns of one shared array (multi-block pattern)
!@ spec: 4.5
!@ trace: launches >= 80
program t
  use tk
  implicit none
  integer, parameter :: n = 20000, nthr = 4, reps = 20
  real(dp), allocatable :: q(:,:)
  integer :: i, r, tid, nbad
  allocate(q(n, nthr))
  q = 0.0_dp
  !>>>
  !$omp parallel num_threads(nthr) private(i, r, tid)
  tid = omp_get_thread_num() + 1
  do r = 1, reps
     !$omp target teams distribute parallel do map(tofrom: q(:, tid)) firstprivate(tid)
     do i = 1, n
        q(i, tid) = q(i, tid) + real(tid, dp)
     end do
  end do
  !$omp end parallel
  !<<<
  nbad = 0
  do tid = 1, nthr
     nbad = nbad + count(q(:, tid) /= real(tid*reps, dp))
  end do
  call tk_check('every-column-correct', nbad == 0, 'wrong elements='//tk_s(nbad))
  call tk_done()
end program
