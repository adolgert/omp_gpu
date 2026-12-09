!@ title: parameterized derived type with a `len` parameter sizing an array component, mapped whole
!@ spec: 5.0
!@ instead: portable/derived_type_fields_by_component: a plain derived type whose allocatable fields are mapped one by one
!@ trace: launches >= 1
program t
  use tk
  implicit none
  !>>>
  type :: field_t(n)
     integer, len :: n
     real(dp) :: v(n)
  end type
  type(field_t(1000)) :: f
  !<<<
  integer :: i, nbad
  f%v = 1.0_dp
  !$omp target map(tofrom: f)
  do i = 1, 1000
     f%v(i) = f%v(i) + real(i, dp)
  end do
  !$omp end target
  nbad = 0
  do i = 1, 1000
     if (f%v(i) /= 1.0_dp + real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('round-trip', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
