!@ title: persistent device data: `enter data` once, then `target update` before every read on the other side
!@ spec: 4.5
program t
  use tk
  implicit none
  integer, parameter :: n = 100000
  real(dp), allocatable :: u(:)
  real(dp) :: tot, expect
  integer :: i, step, nbad
  allocate(u(n))
  do i = 1, n
     u(i) = real(i, dp)
  end do
  !>>>
  !$omp target enter data map(to: u)
  do step = 1, 3
     !$omp target teams distribute parallel do
     do i = 1, n
        u(i) = u(i) + 1.0_dp
     end do
  end do
  !$omp target update from(u)        ! the host is about to read u
  nbad = 0
  do i = 1, n
     if (u(i) /= real(i + 3, dp)) nbad = nbad + 1
  end do
  do i = 1, n                        ! the host changes u ...
     u(i) = 2.0_dp*u(i)
  end do
  !$omp target update to(u)          ! ... and says so before the next kernel
  tot = 0.0_dp
  !$omp target teams distribute parallel do reduction(+: tot)
  do i = 1, n
     tot = tot + u(i)
  end do
  !$omp target exit data map(delete: u)
  !<<<
  call tk_check('host-reads-kernel-results-after-update-from', nbad == 0, 'mismatches='//tk_s(nbad))
  expect = 2.0_dp*(0.5_dp*real(n, dp)*real(n + 1, dp) + 3.0_dp*real(n, dp))
  call tk_check('kernel-reads-host-values-after-update-to', tot == expect, 'sum='//tk_s(tot))
  call tk_check('host-values-intact-after-delete', u(1) == 8.0_dp .and. u(n) == 2.0_dp*real(n + 3, dp))
  call tk_done()
end program
