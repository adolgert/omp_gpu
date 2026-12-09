! Decides whether this machine can run tests for a configuration, and measures its memory mode:
! the device overwrites data mapped `to`, and the host looks at whether its own copy changed.
! Static and allocatable arrays are probed separately because some runtimes share only the heap.
program probe
  use omp_lib
  implicit none
  integer, parameter :: n = 4096
  logical :: on_host
  real(8) :: fixed(n)
  real(8), allocatable :: heap(:)
  character(8) :: ms, ma
  integer :: i
  allocate(heap(n))
  fixed = 1.0d0
  heap = 1.0d0
  on_host = .true.
  !$omp target map(tofrom: on_host) map(to: fixed, heap)
  on_host = omp_is_initial_device()
  do i = 1, n
     fixed(i) = 2.0d0
     heap(i) = 2.0d0
  end do
  !$omp end target
  ms = merge('separate', 'shared  ', all(fixed == 1.0d0))
  ma = merge('separate', 'shared  ', all(heap == 1.0d0))
  write(*,'(a,i0,a,l1,4a)') '@@|PROBE|', omp_get_num_devices(), '|', .not. on_host, &
       '|static=', trim(ms), '|alloc=', trim(ma)
end program
