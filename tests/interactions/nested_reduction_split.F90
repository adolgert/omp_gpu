!@ title: reduction carried through the split form: `target teams distribute reduction` + inner `parallel do reduction`
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: ni = 500, nj = 200
  real(dp), allocatable :: q(:,:)
  real(dp) :: s
  integer :: i, j
  allocate(q(ni, nj))
  do j = 1, nj
     do i = 1, ni
        q(i, j) = real(mod(i + j, 7), dp)
     end do
  end do
  s = 0.0_dp
  !>>>
  !$omp target teams distribute map(to: q) reduction(+: s)
  do j = 1, nj
     !$omp parallel do reduction(+: s)
     do i = 1, ni
        s = s + q(i, j)
     end do
  end do
  !<<<
  call tk_check('sum', s == sum(q), 'device='//tk_s(s)//' host='//tk_s(sum(q)))
  call tk_done()
end program
