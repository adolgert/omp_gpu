! Test kit: every test reports through these routines. The harness parses lines starting "@@|".
!   tk_check    : correctness. A failure means the program computed the wrong thing.
!   tk_behavior : the feature's intended effect (e.g. asynchrony). Absence is legal but worth knowing.
!   tk_memory   : an observation that is true only when host and device hold distinct copies of the data.
!                 Wrong answer where the configuration promises separate memory; a measurement elsewhere.
!   tk_info     : a measured value to carry into the report.
module tk
  use omp_lib
  implicit none
  integer, parameter :: dp = kind(1.0d0)
  interface tk_s
     module procedure tk_s_i, tk_s_i8, tk_s_r, tk_s_l
  end interface
contains
  subroutine tk_emit(kind, name, state, detail)
    character(*), intent(in) :: kind, name, state
    character(*), intent(in), optional :: detail
    if (present(detail)) then
       write(*,'(a)') '@@|'//kind//'|'//name//'|'//state//'|'//detail
    else
       write(*,'(a)') '@@|'//kind//'|'//name//'|'//state//'|'
    end if
    flush(6)
  end subroutine
  subroutine tk_check(name, ok, detail)
    character(*), intent(in) :: name
    logical, intent(in) :: ok
    character(*), intent(in), optional :: detail
    if (ok) then
       call tk_emit('CHECK', name, 'PASS', detail)
    else
       call tk_emit('CHECK', name, 'FAIL', detail)
    end if
  end subroutine
  subroutine tk_behavior(name, observed, detail)
    character(*), intent(in) :: name
    logical, intent(in) :: observed
    character(*), intent(in), optional :: detail
    if (observed) then
       call tk_emit('BEHAVIOR', name, 'PRESENT', detail)
    else
       call tk_emit('BEHAVIOR', name, 'ABSENT', detail)
    end if
  end subroutine
  subroutine tk_memory(name, separate, detail)
    character(*), intent(in) :: name
    logical, intent(in) :: separate
    character(*), intent(in), optional :: detail
    if (separate) then
       call tk_emit('MEMORY', name, 'SEPARATE', detail)
    else
       call tk_emit('MEMORY', name, 'SHARED', detail)
    end if
  end subroutine
  subroutine tk_info(key, val)
    character(*), intent(in) :: key, val
    call tk_emit('INFO', key, val)
  end subroutine
  ! The machine cannot exercise this feature (e.g. needs two GPUs). Call instead of the checks, then tk_done.
  subroutine tk_skip(reason)
    character(*), intent(in) :: reason
    call tk_emit('SKIP', 'reason', reason)
  end subroutine
  subroutine tk_done()
    write(*,'(a)') '@@|DONE'
    flush(6)
  end subroutine
  function tk_s_i(i) result(r)
    integer, intent(in) :: i
    character(:), allocatable :: r
    character(32) :: b
    write(b,'(i0)') i
    r = trim(b)
  end function
  function tk_s_i8(i) result(r)
    integer(8), intent(in) :: i
    character(:), allocatable :: r
    character(32) :: b
    write(b,'(i0)') i
    r = trim(b)
  end function
  function tk_s_r(x) result(r)
    real(dp), intent(in) :: x
    character(:), allocatable :: r
    character(32) :: b
    write(b,'(es14.6)') x
    r = trim(adjustl(b))
  end function
  function tk_s_l(l) result(r)
    logical, intent(in) :: l
    character(:), allocatable :: r
    if (l) then
       r = 'T'
    else
       r = 'F'
    end if
  end function
end module tk
