!@ title: `reduction` on a target loop whose reduction variable is private to an enclosing host `parallel` (1 host thread)
!@ spec: 4.5
!@ trace: launches >= 50
!@ trace: h2d_bytes < 1600000
program t
  use tk
  implicit none
  integer, parameter :: n = 100000, nthr = 1, reps = 50   ! 800000 bytes
  real(dp), allocatable :: a(:)
  real(dp) :: s, tot(nthr)
  integer :: i, r, tid
  allocate(a(n))
  a = 1.0_dp
  tot = 0.0_dp
  !>>>
  !$omp target enter data map(to: a)
  !$omp parallel num_threads(nthr) private(i, r, tid, s)
  tid = omp_get_thread_num() + 1
  do r = 1, reps
     s = 0.0_dp
     !$omp target teams distribute parallel do reduction(+: s)
     do i = 1, n
        s = s + a(i)
     end do
     tot(tid) = tot(tid) + s
  end do
  !$omp end parallel
  !$omp target exit data map(delete: a)
  !<<<
  call tk_check('reduction-result-returned-to-private-variable', all(tot == real(n*reps, dp)), &
       'min='//tk_s(minval(tot))//' expected='//tk_s(real(n*reps, dp)))
  call tk_done()
end program
