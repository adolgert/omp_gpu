!@ title: `if(target: cond)` on a combined loop directive selects host or device for the whole construct
!@ spec: 4.5
!@ assumes: offload
!@ trace: launches == 1
program t
  use tk
  implicit none
  integer, parameter :: n = 1000
  real(dp) :: a(n)
  logical :: flag, all_host_f, all_host_t
  flag = .false.
  call run(all_host_f)
  flag = .true.
  call run(all_host_t)
  call tk_check('if-false-runs-on-host', all_host_f)
  call tk_check('if-true-runs-on-device', .not. all_host_t)
  call tk_check('values', all(a == 1.0_dp))
  call tk_done()
contains
  subroutine run(all_host)
    logical, intent(out) :: all_host
    integer :: i
    all_host = .true.
    !>>>
    !$omp target teams distribute parallel do if(target: flag) map(from: a) reduction(.and.: all_host)
    do i = 1, n
       a(i) = 1.0_dp
       all_host = all_host .and. omp_is_initial_device()
    end do
    !<<<
  end subroutine
end program
