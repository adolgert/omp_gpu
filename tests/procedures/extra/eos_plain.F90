module eos_plain
  implicit none
contains
  function pressure_plain(rho, e) result(p)
    real(8), intent(in) :: rho, e
    real(8) :: p
    p = 0.4d0*rho*e
  end function
end module
