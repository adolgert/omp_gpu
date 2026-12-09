!@ title: device routine with an automatic (stack) work array sized by an argument, called per line
!@ spec: 4.5
!@ trace: launches >= 1
module lines
  use tk
  implicit none
contains
  !>>>
  subroutine prefix_sum(m, x, total)
    !$omp declare target
    integer, intent(in) :: m
    real(dp), intent(in) :: x(m)
    real(dp), intent(out) :: total
    real(dp) :: work(m)          ! automatic array on the device stack
    integer :: k
    work(1) = x(1)
    do k = 2, m
       work(k) = work(k - 1) + x(k)
    end do
    total = work(m)
  end subroutine
  !<<<
end module
program t
  use lines
  implicit none
  integer, parameter :: nl = 500, m = 64
  real(dp), allocatable :: q(:,:), tot(:)
  integer :: j, nbad
  allocate(q(m, nl), tot(nl))
  do j = 1, nl
     q(:, j) = real(j, dp)
  end do
  !$omp target teams distribute parallel do map(to: q) map(from: tot)
  do j = 1, nl
     call prefix_sum(m, q(:, j), tot(j))
  end do
  nbad = 0
  do j = 1, nl
     if (tot(j) /= real(m*j, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
