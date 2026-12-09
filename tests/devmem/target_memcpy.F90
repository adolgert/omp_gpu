!@ title: `omp_target_memcpy` host->device->host round trip through `omp_target_alloc` memory
!@ spec: 5.0
!@ instead: portable/persistent_data_update: let `map` clauses own the device memory (`enter data`, `target update`)
!@ host-expected
program t
  use tk
  use iso_c_binding
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable, target :: src(:), dst(:)
  type(c_ptr) :: dptr
  integer :: i, dev, host
  integer(c_int) :: rc1, rc2
  integer(c_size_t) :: nbytes
  allocate(src(n), dst(n))
  do i = 1, n
     src(i) = real(i, dp)
  end do
  dst = 0.0_dp
  dev = omp_get_default_device()
  host = omp_get_initial_device()
  nbytes = int(8*n, c_size_t)
  !>>>
  dptr = omp_target_alloc(nbytes, dev)
  rc1 = omp_target_memcpy(dptr, c_loc(src), nbytes, 0_c_size_t, 0_c_size_t, dev, host)
  rc2 = omp_target_memcpy(c_loc(dst), dptr, nbytes, 0_c_size_t, 0_c_size_t, host, dev)
  call omp_target_free(dptr, dev)
  !<<<
  call tk_info('initial_device_number', tk_s(host))
  call tk_check('memcpy-return-codes-zero', rc1 == 0 .and. rc2 == 0, tk_s(int(rc1))//','//tk_s(int(rc2)))
  call tk_check('round-trip-values', all(dst == src), 'mismatches='//tk_s(count(dst /= src)))
  call tk_done()
end program
