!@ title: `declare mapper` deep-copies a derived type's allocatable component when the variable is mapped whole
!@ spec: 5.0
!@ instead: portable/derived_type_fields_by_component: a plain derived type whose allocatable fields are mapped one by one
!@ trace: launches >= 1
module m
  use tk
  implicit none
  type :: field_t
     integer :: n = 0
     real(dp), allocatable :: v(:)
  end type
  !>>>
  !$omp declare mapper(field_t :: f) map(f, f%v)
  !<<<
end module
program t
  use m
  implicit none
  type(field_t) :: fld
  integer :: i, nbad
  fld%n = 1000
  allocate(fld%v(fld%n))
  fld%v = 1.0_dp
  !$omp target map(tofrom: fld)
  do i = 1, fld%n
     fld%v(i) = fld%v(i) + real(i, dp)
  end do
  !$omp end target
  nbad = 0
  do i = 1, fld%n
     if (fld%v(i) /= 1.0_dp + real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('component-round-trip', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
