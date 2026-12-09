!@ title: manual deep copy: `enter data map(to: s)` then `map(to: s%a)` attaches the component; kernels use `s%a`
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  type :: block_t
     integer :: n = 0
     real(dp), allocatable :: a(:)
  end type
  type(block_t), allocatable :: blk(:)
  integer :: ib, i, nbad
  allocate(blk(4))
  do ib = 1, 4
     blk(ib)%n = 250*ib
     allocate(blk(ib)%a(blk(ib)%n))
     blk(ib)%a = real(ib, dp)
  end do
  !>>>
  !$omp target enter data map(to: blk)
  do ib = 1, 4
     !$omp target enter data map(to: blk(ib)%a)
  end do
  do ib = 1, 4
     !$omp target teams distribute parallel do
     do i = 1, blk(ib)%n
        blk(ib)%a(i) = blk(ib)%a(i) + real(i, dp)
     end do
  end do
  do ib = 1, 4
     !$omp target exit data map(from: blk(ib)%a)
  end do
  !$omp target exit data map(delete: blk)
  !<<<
  nbad = 0
  do ib = 1, 4
     do i = 1, blk(ib)%n
        if (blk(ib)%a(i) /= real(ib, dp) + real(i, dp)) nbad = nbad + 1
     end do
  end do
  call tk_check('all-blocks-round-trip', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
