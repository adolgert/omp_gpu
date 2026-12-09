!@ title: `block` construct with a local variable inside a kernel loop body
!@ spec: 4.5
!@ instead: parallel/private_work_array: declare the temporaries outside the loop and list them `private`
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
     block
       real(dp) :: tmp
       tmp = 2.0_dp*b(i)
       a(i) = tmp + 1.0_dp
     end block
  end do
  !<<<
  call tk_check('values', all(a == 7.0_dp), 'mismatches='//tk_s(count(a /= 7.0_dp)))
  call tk_done()
end program
