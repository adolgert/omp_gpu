!@ title: one directive with collapse(2), private, firstprivate, reduction and map together
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: ni = 200, nj = 100
  real(dp), allocatable :: a(:,:), b(:,:)
  real(dp) :: tmp, scale, s
  integer :: i, j, nbad
  allocate(a(ni, nj), b(ni, nj))
  b = 1.0_dp
  scale = 3.0_dp
  s = 0.0_dp
  tmp = -1.0_dp
  !>>>
  !$omp target teams distribute parallel do collapse(2) private(tmp) firstprivate(scale) &
  !$omp&   reduction(+: s) map(to: b) map(from: a)
  do j = 1, nj
     do i = 1, ni
        tmp = scale*b(i, j) + real(i, dp)
        a(i, j) = tmp
        s = s + tmp
     end do
  end do
  !<<<
  nbad = 0
  do j = 1, nj
     do i = 1, ni
        if (a(i, j) /= 3.0_dp + real(i, dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_check('reduction', s == sum(a), 'device='//tk_s(s)//' host='//tk_s(sum(a)))
  call tk_check('private-not-copied-back', tmp == -1.0_dp)
  call tk_done()
end program
