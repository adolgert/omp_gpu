!@ title: `collapse(3)` on a triple loop nest visits every cell exactly once
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: ni = 40, nj = 30, nk = 20
  real(dp), allocatable :: q(:,:,:)
  integer, allocatable :: hits(:,:,:)
  integer :: i, j, k, nbad
  allocate(q(ni, nj, nk), hits(ni, nj, nk))
  hits = 0
  q = 0.0_dp
  !>>>
  !$omp target teams distribute parallel do collapse(3) map(tofrom: q, hits)
  do k = 1, nk
     do j = 1, nj
        do i = 1, ni
           q(i, j, k) = real(i + 100*j + 10000*k, dp)
           hits(i, j, k) = hits(i, j, k) + 1
        end do
     end do
  end do
  !<<<
  nbad = 0
  do k = 1, nk
     do j = 1, nj
        do i = 1, ni
           if (q(i, j, k) /= real(i + 100*j + 10000*k, dp) .or. hits(i, j, k) /= 1) nbad = nbad + 1
        end do
     end do
  end do
  call tk_check('every-cell-once', nbad == 0, 'bad cells='//tk_s(nbad))
  call tk_done()
end program
