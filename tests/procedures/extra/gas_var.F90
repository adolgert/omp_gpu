module gas_var
  implicit none
  real(8) :: gamma_x = 1.4d0
  !$omp declare target(gamma_x)
contains
  function gm1_x() result(r)
    !$omp declare target
    real(8) :: r
    r = gamma_x - 1.0d0
  end function
end module
