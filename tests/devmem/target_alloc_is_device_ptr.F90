!@ title: `omp_target_alloc` memory used in a kernel through `is_device_ptr` and `c_f_pointer`
!@ spec: 5.0
!@ instead: portable/persistent_data_update: let `map` clauses own the device memory (`enter data`, `target update`)
!@ trace: launches >= 1
!@ trace: h2d_bytes < 80000
program t
  use tk
  use iso_c_binding
  implicit none
  integer, parameter :: n = 10000   ! 80000 bytes
  type(c_ptr) :: dptr
  real(dp), pointer :: v(:)
  real(dp) :: tot
  integer :: i, dev
  dev = omp_get_default_device()
  !>>>
  dptr = omp_target_alloc(int(8*n, c_size_t), dev)
  tot = 0.0_dp
  !$omp target is_device_ptr(dptr) map(tofrom: tot) private(v)
  call c_f_pointer(dptr, v, [n])
  do i = 1, n
     v(i) = real(i, dp)
  end do
  do i = 1, n
     tot = tot + v(i)
  end do
  !$omp end target
  call omp_target_free(dptr, dev)
  !<<<
  call tk_check('allocation-returned', c_associated(dptr))
  call tk_check('device-memory-usable', tot == 0.5_dp*n*(n + 1), tk_s(tot))
  call tk_done()
end program
