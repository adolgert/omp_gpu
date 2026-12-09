!@ title: `omp_target_associate_ptr` makes a later `map` use caller-provided device memory
!@ spec: 5.0
!@ instead: portable/persistent_data_update: let `map` clauses own the device memory (`enter data`, `target update`)
!@ assumes: separate-memory
!@ trace: launches >= 1
program t
  use tk
  use iso_c_binding
  implicit none
  integer, parameter :: n = 10000
  real(dp), allocatable, target :: a(:), back(:)
  type(c_ptr) :: dptr
  integer :: i, dev, host
  integer(c_int) :: rc, rc2
  integer(c_size_t) :: nbytes
  allocate(a(n), back(n))
  a = 1.0_dp
  back = 0.0_dp
  dev = omp_get_default_device()
  host = omp_get_initial_device()
  nbytes = int(8*n, c_size_t)
  !>>>
  dptr = omp_target_alloc(nbytes, dev)
  rc = omp_target_associate_ptr(c_loc(a), dptr, nbytes, 0_c_size_t, dev)
  !$omp target map(alloc: a)
  do i = 1, n
     a(i) = 9.0_dp
  end do
  !$omp end target
  !<<<
  rc2 = omp_target_memcpy(c_loc(back), dptr, nbytes, 0_c_size_t, 0_c_size_t, host, dev)
  call tk_check('associate-returns-zero', rc == 0, tk_s(int(rc)))
  call tk_check('present-after-associate', omp_target_is_present(c_loc(a), dev) /= 0)
  call tk_check('kernel-wrote-into-provided-memory', rc2 == 0 .and. all(back == 9.0_dp), &
       'back(1)='//tk_s(back(1)))
  call tk_memory('host-array-untouched', all(a == 1.0_dp))
  rc = omp_target_disassociate_ptr(c_loc(a), dev)
  call omp_target_free(dptr, dev)
  call tk_done()
end program
