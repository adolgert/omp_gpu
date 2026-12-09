!@ title: halo-style `target update` of a non-contiguous face `q(1,:,:)` in both directions
!@ spec: 5.0
!@ assumes: separate-memory
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer, parameter :: ni = 20, nj = 30, nk = 10
  real(dp), allocatable :: q(:,:,:)
  real(dp) :: tot_face, tot_rest
  integer :: i, j, k, nbad
  allocate(q(ni, nj, nk))
  q = 1.0_dp
  !$omp target enter data map(to: q)
  !$omp target
  do k = 1, nk
     do j = 1, nj
        do i = 1, ni
           q(i, j, k) = 2.0_dp
        end do
     end do
  end do
  !$omp end target
  !>>>
  !$omp target update from(q(1, :, :))
  !<<<
  nbad = count(q(1, :, :) /= 2.0_dp)
  call tk_check('from-face-updated', nbad == 0, 'stale='//tk_s(nbad))
  nbad = count(q(2:ni, :, :) /= 1.0_dp)
  call tk_memory('from-interior-untouched', nbad == 0, 'overwritten='//tk_s(nbad))
  q = 7.0_dp
  !$omp target update to(q(ni, :, :))
  tot_face = 0.0_dp
  tot_rest = 0.0_dp
  !$omp target map(tofrom: tot_face, tot_rest)
  do k = 1, nk
     do j = 1, nj
        tot_face = tot_face + q(ni, j, k)
        do i = 1, ni - 1
           tot_rest = tot_rest + q(i, j, k)
        end do
     end do
  end do
  !$omp end target
  call tk_check('to-face-updated', tot_face == 7.0_dp*nj*nk, tk_s(tot_face))
  call tk_memory('to-interior-untouched', tot_rest == 2.0_dp*(ni - 1)*nj*nk, tk_s(tot_rest))
  !$omp target exit data map(delete: q)
  call tk_done()
end program
