!@ title: `target update` of a section of an allocatable component inside persistent derived-type data
!@ spec: 5.0
!@ assumes: separate-memory
!@ trace: launches >= 1
program t
  use tk
  implicit none
  type :: block_t
     real(dp), allocatable :: q(:,:)
  end type
  type(block_t) :: blk
  integer :: i, j
  allocate(blk%q(100, 50))
  blk%q = 1.0_dp
  !$omp target enter data map(to: blk%q)
  !$omp target teams distribute parallel do collapse(2) map(alloc: blk%q)
  do j = 1, 50
     do i = 1, 100
        blk%q(i, j) = 2.0_dp
     end do
  end do
  !>>>
  !$omp target update from(blk%q(:, 50))
  !<<<
  call tk_check('last-column-updated', all(blk%q(:, 50) == 2.0_dp))
  call tk_memory('other-columns-untouched', all(blk%q(:, 1:49) == 1.0_dp))
  !$omp target exit data map(delete: blk%q)
  call tk_done()
end program
