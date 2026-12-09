!@ title: OpenMP version the compiler claims (_OPENMP macro and openmp_version constant)
!@ spec: 4.5
!@ host-expected
program t
  use tk
  implicit none
  integer :: macro
  macro = 0
#ifdef _OPENMP
  macro = _OPENMP
#endif
  call tk_info('_OPENMP', tk_s(macro))
  call tk_info('openmp_version', tk_s(openmp_version))
  call tk_check('_OPENMP-defined', macro > 0)
  call tk_check('macro-matches-module-constant', macro == openmp_version)
  call tk_done()
end program
