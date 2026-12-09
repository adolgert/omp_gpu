!@ title: `omp_get_mapped_ptr` returns the device address of mapped data and null when unmapped
!@ spec: 5.1
!@ assumes: separate-memory
!@ host-expected
program t
  use tk
  use iso_c_binding
  implicit none
  real(dp), allocatable, target :: a(:)
  type(c_ptr) :: before, during, via_clause
  integer :: dev
  allocate(a(1000))
  a = 1.0_dp
  dev = omp_get_default_device()
  before = omp_get_mapped_ptr(c_loc(a), dev)
  !>>>
  !$omp target enter data map(to: a)
  during = omp_get_mapped_ptr(c_loc(a), dev)
  !<<<
  !$omp target data use_device_addr(a)
  via_clause = c_loc(a)
  !$omp end target data
  !$omp target exit data map(delete: a)
  call tk_memory('null-when-unmapped', .not. c_associated(before))
  call tk_check('non-null-when-mapped', c_associated(during))
  call tk_check('agrees-with-use_device_addr', c_associated(during, via_clause))
  call tk_done()
end program
