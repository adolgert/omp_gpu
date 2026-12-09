!@ title: reference counts: `release` decrements, `delete` removes; verified with omp_target_is_present
!@ spec: 4.5
!@ assumes: offload
!@ host-expected
program t
  use tk
  use iso_c_binding
  implicit none
  real(dp), allocatable, target :: a(:)
  integer :: dev
  allocate(a(1000))
  a = 1.0_dp
  dev = omp_get_default_device()
  call tk_check('absent-before', omp_target_is_present(c_loc(a), dev) == 0)
  !>>>
  !$omp target enter data map(to: a)
  !$omp target enter data map(to: a)
  !$omp target exit data map(release: a)
  !<<<
  call tk_check('present-after-2-enter-1-release', omp_target_is_present(c_loc(a), dev) /= 0)
  !$omp target exit data map(release: a)
  call tk_check('absent-after-2nd-release', omp_target_is_present(c_loc(a), dev) == 0)
  !$omp target enter data map(to: a)
  !$omp target enter data map(to: a)
  !$omp target exit data map(delete: a)
  call tk_check('absent-after-delete-despite-count-2', omp_target_is_present(c_loc(a), dev) == 0)
  call tk_done()
end program
