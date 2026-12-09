!@ title: control for type_bound_procedure: same routine with a `class` dummy, called directly by name in the kernel
!@ spec: 4.5
!@ instead: portable/device_routine_plain_args: call a plain `declare target` module procedure by name, passing scalars and arrays
!@ trace: launches >= 1
module gas_m
  use tk
  implicit none
  !>>>
  type :: gas_t
     real(dp) :: gamma = 1.4_dp
   contains
     procedure :: pressure
  end type
contains
  function pressure(this, rho, e) result(p)
    !$omp declare target
    class(gas_t), intent(in) :: this
    real(dp), intent(in) :: rho, e
    real(dp) :: p
    p = (this%gamma - 1.0_dp)*rho*e
  end function
  !<<<
end module
program t
  use gas_m
  implicit none
  integer, parameter :: n = 5000
  type(gas_t) :: gas
  real(dp) :: p(n)
  integer :: i, nbad
  gas%gamma = 1.5_dp
  !$omp target teams distribute parallel do map(to: gas) map(from: p)
  do i = 1, n
     p(i) = pressure(gas, real(i, dp), 2.0_dp)
  end do
  nbad = 0
  do i = 1, n
     if (p(i) /= real(i, dp)) nbad = nbad + 1
  end do
  call tk_check('values', nbad == 0, 'mismatches='//tk_s(nbad))
  call tk_done()
end program
