!@ title: `declare variant ... match(device={kind(gpu)})` substitutes the variant when the call is compiled for the GPU
!@ spec: 5.0
!@ assumes: offload
!@ trace: launches >= 1
module m
  use tk
  implicit none
contains
  !>>>
  function which() result(r)
    !$omp declare variant(which_target) match(device={kind(gpu)})
    integer :: r
    r = 1
  end function
  function which_target() result(r)
    !$omp declare target
    integer :: r
    r = 2
  end function
  !<<<
end module
program t
  use m
  implicit none
  integer :: on_host, in_target
  on_host = which()
  in_target = 0
  !$omp target map(tofrom: in_target)
  in_target = which()
  !$omp end target
  call tk_check('base-called-on-host', on_host == 1, 'returned '//tk_s(on_host))
  call tk_check('variant-called-inside-target', in_target == 2, 'returned '//tk_s(in_target))
  call tk_done()
end program
