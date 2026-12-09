!@ title: derived type holding allocatable fields: each field mapped by component, on `enter data` and again on every kernel
!@ spec: 4.5
module field_m
  use tk
  implicit none
  type :: block_t
     integer :: n = 0
     real(dp), allocatable :: rho(:), e(:)
  end type
end module
program t
  use field_m
  implicit none
  type(block_t) :: blk
  integer :: i, n, nbad
  n = 50000
  blk%n = n
  allocate(blk%rho(n), blk%e(n))
  do i = 1, n
     blk%rho(i) = real(i, dp)
     blk%e(i) = 0.0_dp
  end do
  !>>>
  !$omp target enter data map(to: blk%rho, blk%e)
  !$omp target teams distribute parallel do map(alloc: blk%rho, blk%e)   ! name the fields on every kernel
  do i = 1, n
     blk%e(i) = 2.5_dp*blk%rho(i)
  end do
  !$omp target update from(blk%e)
  !$omp target exit data map(delete: blk%rho, blk%e)
  !<<<
  nbad = 0
  do i = 1, n
     if (blk%e(i) /= 2.5_dp*real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('field-computed-from-other-field', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_check('unwritten-field-intact', blk%rho(1) == 1.0_dp .and. blk%rho(n) == real(n, dp))
  call tk_done()
end program
