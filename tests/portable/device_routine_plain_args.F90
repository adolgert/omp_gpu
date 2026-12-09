!@ title: `declare target` module procedures taking scalars and explicit-shape arrays, called from a kernel
!@ spec: 4.5
module flux_m
  use tk
  implicit none
contains
  !>>>
  function pressure(rho, e, gm1) result(p)
    !$omp declare target
    real(dp), intent(in) :: rho, e, gm1
    real(dp) :: p
    p = gm1*rho*e
  end function
  subroutine scale_column(col, m, factor)
    !$omp declare target
    integer, intent(in) :: m
    real(dp), intent(inout) :: col(m)
    real(dp), intent(in) :: factor
    integer :: k
    do k = 1, m
       col(k) = factor*col(k)
    end do
  end subroutine
  !<<<
end module
program t
  use flux_m
  implicit none
  integer, parameter :: ni = 64, nj = 500
  real(dp), allocatable :: q(:,:), p(:)
  real(dp) :: gm1
  integer :: i, j, nbad
  allocate(q(ni, nj), p(nj))
  do j = 1, nj
     do i = 1, ni
        q(i, j) = real(i + j, dp)
     end do
  end do
  gm1 = 0.5_dp
  !$omp target teams distribute parallel do map(tofrom: q) map(from: p)
  do j = 1, nj
     call scale_column(q(:, j), ni, 2.0_dp)
     p(j) = pressure(q(1, j), q(ni, j), gm1)
  end do
  nbad = 0
  do j = 1, nj
     do i = 1, ni
        if (q(i, j) /= 2.0_dp*real(i + j, dp)) nbad = nbad + 1
     end do
     if (p(j) /= 0.5_dp*(2.0_dp*real(1 + j, dp))*(2.0_dp*real(ni + j, dp))) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
