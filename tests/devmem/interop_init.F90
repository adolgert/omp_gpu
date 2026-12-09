!@ title: `interop init(targetsync: obj)` yields a usable interop object and reports the foreign runtime
!@ spec: 5.1
!@ host-expected
program t
  use tk
  implicit none
  integer(omp_interop_kind) :: obj
  integer(omp_interop_rc_kind) :: rc
  integer :: fr, dev
  dev = omp_get_default_device()
  obj = omp_interop_none
  !>>>
  !$omp interop init(targetsync: obj) device(dev)
  fr = int(omp_get_interop_int(obj, omp_ipr_fr_id, rc))
  !<<<
  call tk_info('foreign_runtime_id', tk_s(fr)//' (1=cuda 2=cuda_driver 3=opencl 4=sycl 5=hip 6=level_zero)')
  call tk_check('object-initialised', obj /= omp_interop_none)
  call tk_check('foreign-runtime-id-query-succeeds', rc == omp_irc_success, 'rc='//tk_s(int(rc)))
  !$omp interop destroy(obj)
  call tk_done()
end program
