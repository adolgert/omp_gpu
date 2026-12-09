!@ title: halo exchange on a contiguous face: `update from` the edge column, fill the halo on the host, `update to` the halo
!@ spec: 4.5
program t
  use tk
  implicit none
  integer, parameter :: ni = 200, nj = 100
  real(dp), allocatable :: q(:,:)
  real(dp) :: halo_sum, expect
  integer :: i, j, nbad
  allocate(q(ni, 0:nj + 1))
  q = 0.0_dp
  !$omp target enter data map(to: q)
  !$omp target teams distribute parallel do collapse(2)
  do j = 1, nj
     do i = 1, ni
        q(i, j) = real(i + 1000*j, dp)
     end do
  end do
  !>>>
  !$omp target update from(q(:, 1), q(:, nj))        ! edge columns: device -> host
  q(:, nj + 1) = q(:, 1)                             ! periodic neighbour; an MPI exchange goes here
  q(:, 0) = q(:, nj)
  !$omp target update to(q(:, 0), q(:, nj + 1))      ! halo columns: host -> device
  !<<<
  halo_sum = 0.0_dp
  !$omp target teams distribute parallel do reduction(+: halo_sum)
  do i = 1, ni
     halo_sum = halo_sum + q(i, 0) + q(i, nj + 1)
  end do
  !$omp target update from(q)
  !$omp target exit data map(delete: q)
  expect = real(ni*(ni + 1), dp) + real(ni, dp)*1000.0_dp*real(nj + 1, dp)
  call tk_check('kernel-sees-halo', halo_sum == expect, 'sum='//tk_s(halo_sum)//' expected='//tk_s(expect))
  nbad = 0
  do j = 0, nj + 1
     do i = 1, ni
        if (q(i, j) /= real(i + 1000*(1 + modulo(j - 1, nj)), dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('whole-field-consistent-on-host', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
