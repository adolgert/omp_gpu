!@ title: `use_device_addr` exposes the device address (for GPU-aware MPI or CUDA/HIP interop)
!@ spec: 5.0
!@ assumes: separate-memory
!@ host-expected
program t
  use tk
  use iso_c_binding
  implicit none
  real(dp), allocatable, target :: a(:)
  type(c_ptr) :: host_ptr, dev_ptr
  allocate(a(1000))
  a = 1.0_dp
  host_ptr = c_loc(a)
  dev_ptr = c_null_ptr
  !>>>
  !$omp target data map(tofrom: a) use_device_addr(a)
  dev_ptr = c_loc(a)
  !$omp end target data
  !<<<
  call tk_check('address-returned', c_associated(dev_ptr))
  call tk_memory('address-differs-from-host', .not. c_associated(dev_ptr, host_ptr))
  call tk_done()
end program
