!@ title: `associate` construct inside a kernel loop body
!@ spec: 4.5
!@ instead: parallel/private_work_array: assign to a `private` temporary instead of associating a name
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: n = 10000
  real(dp) :: a(n), b(n)
  integer :: i
  b = 3.0_dp
  !>>>
  !$omp target teams distribute parallel do map(to: b) map(from: a)
  do i = 1, n
     associate (u => 2.0_dp*b(i))
       a(i) = u + 1.0_dp
     end associate
  end do
  !<<<
  call tk_check('values', all(a == 7.0_dp), 'mismatches='//tk_s(count(a /= 7.0_dp)))
  call tk_done()
end program
