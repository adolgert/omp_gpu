!@ title: logical arrays map in both directions and work as masks in a kernel
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  logical :: mask(n), out(n)
  integer :: i, cnt
  do i = 1, n
     mask(i) = mod(i, 3) == 0
  end do
  out = .false.
  cnt = 0
  !>>>
  !$omp target teams distribute parallel do map(to: mask) map(from: out) reduction(+: cnt)
  do i = 1, n
     if (mask(i)) cnt = cnt + 1
     out(i) = .not. mask(i)
  end do
  !<<<
  call tk_check('mask-read-on-device', cnt == count(mask), tk_s(cnt))
  call tk_check('logical-written-on-device', all(out .neqv. mask), 'mismatches='//tk_s(count(out .eqv. mask)))
  call tk_done()
end program
