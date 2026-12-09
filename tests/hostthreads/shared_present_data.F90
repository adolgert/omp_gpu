!@ title: 4 host threads concurrently launch kernels that read one array mapped once by `enter data`
!@ spec: 4.5
!@ trace: launches >= 200
!@ trace: h2d_bytes < 1600000
program t
  use tk
  implicit none
  integer, parameter :: n = 100000, nthr = 4, reps = 50   ! 800000 bytes
  real(dp), allocatable :: a(:), w(:)
  real(dp) :: tot(nthr)
  integer :: i, r, tid
  allocate(a(n))
  a = 1.0_dp
  tot = 0.0_dp
  !>>>
  !$omp target enter data map(to: a)
  !$omp parallel num_threads(nthr) private(i, r, tid, w)
  tid = omp_get_thread_num() + 1
  allocate(w(n))
  do r = 1, reps
     !$omp target teams distribute parallel do map(from: w)
     do i = 1, n
        w(i) = a(i)
     end do
     tot(tid) = tot(tid) + sum(w)
  end do
  deallocate(w)
  !$omp end parallel
  !$omp target exit data map(delete: a)
  !<<<
  call tk_check('every-kernel-saw-the-shared-device-copy', all(tot == real(n*reps, dp)), &
       'min='//tk_s(minval(tot))//' expected='//tk_s(real(n*reps, dp)))
  call tk_done()
end program
