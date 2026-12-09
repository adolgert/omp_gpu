!@ title: halo exchange through contiguous buffers: a kernel packs the face, the host exchanges, a kernel unpacks
!@ spec: 4.5
program t
  use tk
  implicit none
  integer, parameter :: ni = 200, nj = 100
  real(dp), allocatable :: q(:,:), sendbuf(:), recvbuf(:)
  real(dp) :: halo_sum, expect
  integer :: i, j, nbad
  allocate(q(0:ni + 1, nj), sendbuf(2*nj), recvbuf(2*nj))
  q = 0.0_dp
  sendbuf = 0.0_dp
  recvbuf = 0.0_dp
  !$omp target enter data map(to: q, sendbuf, recvbuf)
  !$omp target teams distribute parallel do collapse(2)
  do j = 1, nj
     do i = 1, ni
        q(i, j) = real(i + 1000*j, dp)
     end do
  end do
  !>>>
  !$omp target teams distribute parallel do          ! pack the two edge rows on the device
  do j = 1, nj
     sendbuf(j) = q(1, j)
     sendbuf(nj + j) = q(ni, j)
  end do
  !$omp target update from(sendbuf)
  recvbuf(1:nj) = sendbuf(nj + 1:2*nj)               ! periodic neighbour; an MPI exchange goes here
  recvbuf(nj + 1:2*nj) = sendbuf(1:nj)
  !$omp target update to(recvbuf)
  !$omp target teams distribute parallel do          ! unpack into the halo rows on the device
  do j = 1, nj
     q(0, j) = recvbuf(j)
     q(ni + 1, j) = recvbuf(nj + j)
  end do
  !<<<
  halo_sum = 0.0_dp
  !$omp target teams distribute parallel do reduction(+: halo_sum)
  do j = 1, nj
     halo_sum = halo_sum + q(0, j) + q(ni + 1, j)
  end do
  !$omp target update from(q)
  !$omp target exit data map(delete: q, sendbuf, recvbuf)
  expect = real(nj, dp)*real(ni + 1, dp) + 1000.0_dp*real(nj*(nj + 1), dp)
  call tk_check('kernel-sees-halo', halo_sum == expect, 'sum='//tk_s(halo_sum)//' expected='//tk_s(expect))
  nbad = 0
  do j = 1, nj
     do i = 0, ni + 1
        if (q(i, j) /= real(1 + modulo(i - 1, ni) + 1000*j, dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('whole-field-consistent-on-host', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
