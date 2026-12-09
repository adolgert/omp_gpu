! Decides whether this machine can run offloaded tests for a compiler.
program probe
  use omp_lib
  implicit none
  logical :: on_host
  on_host = .true.
  !$omp target map(tofrom: on_host)
  on_host = omp_is_initial_device()
  !$omp end target
  write(*,'(a,i0,a,l1)') '@@|PROBE|', omp_get_num_devices(), '|', .not. on_host
end program
