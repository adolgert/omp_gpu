!@ title: character(1) arrays and a character(len=8) scalar map to the device and compare/assign in a kernel
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 2600
  character(1) :: c(n), d(n)
  character(len=8) :: tag
  integer :: i, cnt, tag_ok, nbad
  do i = 1, n
     c(i) = achar(97 + mod(i, 26))
  end do
  d = ' '
  tag = 'upwind  '
  cnt = 0
  tag_ok = 0
  !>>>
  !$omp target map(to: c, tag) map(from: d) map(tofrom: cnt, tag_ok)
  do i = 1, n
     if (c(i) == 'a') cnt = cnt + 1
     d(i) = achar(iachar(c(i)) - 32)
  end do
  if (tag == 'upwind') tag_ok = 1
  !$omp end target
  !<<<
  nbad = 0
  do i = 1, n
     if (d(i) /= achar(65 + mod(i, 26))) nbad = nbad + 1
  end do
  call tk_check('character-compare-on-device', cnt == n/26, tk_s(cnt))
  call tk_check('character-assign-on-device', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_check('string-compare-on-device', tag_ok == 1)
  call tk_done()
end program
