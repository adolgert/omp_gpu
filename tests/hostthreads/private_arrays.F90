!@ title: 4 host threads each launch 50 kernels on their own thread-private arrays concurrently
!@ spec: 4.5
!@ trace: launches >= 200
program t
  use tk
  implicit none
  integer, parameter :: n = 20000, nthr = 4, reps = 50
  real(dp), allocatable :: w(:)
  integer :: i, r, tid, bad(nthr), got(nthr)
  bad = 0
  got = 0
  !>>>
  !$omp parallel num_threads(nthr) private(w, i, r, tid)
  tid = omp_get_thread_num() + 1
  allocate(w(n))
  w = 0.0_dp
  do r = 1, reps
     !$omp target teams distribute parallel do map(tofrom: w) firstprivate(tid)
     do i = 1, n
        w(i) = w(i) + real(tid, dp)
     end do
  end do
  !<<<
  bad(tid) = count(w /= real(tid*reps, dp))
  got(tid) = 1
  deallocate(w)
  !$omp end parallel
  call tk_info('host_threads_that_ran', tk_s(sum(got)))
  call tk_check('four-host-threads', sum(got) == nthr, tk_s(sum(got)))
  call tk_check('every-thread-got-its-own-results', sum(bad) == 0, 'wrong elements='//tk_s(sum(bad)))
  call tk_done()
end program
