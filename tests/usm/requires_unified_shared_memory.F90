!@ title: `requires unified_shared_memory`: device reads host memory directly, no copies (trace + addresses)
!@ spec: 5.0
!@ assumes: offload
!@ flags[nvfortran]: -gpu=mem:unified
!@ trace: launches >= 1
!@ trace: h2d_bytes < 800000
!@ trace: d2h_bytes < 800000
program t
  use tk
  use iso_c_binding
  implicit none
  !>>>
  !$omp requires unified_shared_memory
  !<<<
  integer, parameter :: n = 100000   ! 800000 bytes
  real(dp), allocatable, target :: a(:)
  real(dp), target :: fixed(1000)
  real(dp) :: seen, seen_fixed
  type(c_ptr) :: hp, dptr
  integer :: i
  allocate(a(n))
  a = 1.0_dp
  fixed = 1.0_dp
  hp = c_loc(a)
  dptr = c_null_ptr
  seen = 0.0_dp
  seen_fixed = 0.0_dp
  !$omp target data map(to: a, fixed) use_device_addr(a)
  dptr = c_loc(a)
  !$omp end target data
  !$omp target data map(to: a, fixed)
  a = 2.0_dp          ! host write, no target update
  fixed = 2.0_dp
  !$omp target map(tofrom: seen, seen_fixed)
  seen = a(n)
  seen_fixed = fixed(1000)
  do i = 1, n
     a(i) = 3.0_dp
  end do
  !$omp end target
  !$omp end target data
  call tk_behavior('device-sees-host-write-allocatable', seen == 2.0_dp, 'device saw '//tk_s(seen))
  call tk_behavior('device-sees-host-write-fixed-array', seen_fixed == 2.0_dp, 'device saw '//tk_s(seen_fixed))
  call tk_behavior('host-sees-device-write-through-map(to)', a(1) == 3.0_dp, 'host a(1)='//tk_s(a(1)))
  call tk_behavior('device-address-equals-host-address', c_associated(dptr, hp))
  call tk_done()
end program
