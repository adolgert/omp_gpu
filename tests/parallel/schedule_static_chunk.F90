!@ title: `schedule(static, 4)` on a combined target loop is accepted and every iteration runs once
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  integer :: i, hits(n)
  hits = 0
  !>>>
  !$omp target teams distribute parallel do schedule(static, 4) map(tofrom: hits)
  do i = 1, n
     hits(i) = hits(i) + 1
  end do
  !<<<
  call tk_check('every-iteration-once', all(hits == 1), 'bad='//tk_s(count(hits /= 1)))
  call tk_done()
end program
