!@ title: halo exchange on a non-contiguous face: `target update` of `q(1, :)`-style sections in both directions
!@ spec: 5.0
!@ instead: portable/halo_exchange_packed_buffer: pack the face into a contiguous buffer in a kernel and update the buffer
program t
  use tk
  implicit none
  integer, parameter :: ni = 200, nj = 100
  real(dp), allocatable :: q(:,:)
  real(dp) :: halo_sum, expect
  integer :: i, j, nbad
  allocate(q(0:ni + 1, nj))
  q = 0.0_dp
  !$omp target enter data map(to: q)
  !$omp target teams distribute parallel do collapse(2)
  do j = 1, nj
     do i = 1, ni
        q(i, j) = real(i + 1000*j, dp)
     end do
  end do
  !>>>
  !$omp target update from(q(1, :), q(ni, :))        ! edge rows (strided in memory): device -> host
  q(ni + 1, :) = q(1, :)
  q(0, :) = q(ni, :)
  !$omp target update to(q(0, :), q(ni + 1, :))      ! halo rows: host -> device
  !<<<
  halo_sum = 0.0_dp
  !$omp target teams distribute parallel do reduction(+: halo_sum)
  do j = 1, nj
     halo_sum = halo_sum + q(0, j) + q(ni + 1, j)
  end do
  !$omp target update from(q)
  !$omp target exit data map(delete: q)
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
