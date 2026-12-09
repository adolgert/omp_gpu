module eos_declared
  implicit none
contains
  function pressure_dt(rho, e) result(p)
    !$omp declare target
    real(8), intent(in) :: rho, e
    real(8) :: p
    p = 0.4d0*rho*e
  end function
end module
