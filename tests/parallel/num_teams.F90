!@ title: `num_teams(4)` limits and (ideally) sets the number of teams
!@ spec: 4.5
!@ trace: launches >= 1
program t
  use tk
  implicit none
  integer :: nteams
  nteams = -1
  !>>>
  !$omp target teams num_teams(4) map(tofrom: nteams)
  if (omp_get_team_num() == 0) nteams = omp_get_num_teams()
  !$omp end target teams
  !<<<
  call tk_check('at-most-requested', nteams >= 1 .and. nteams <= 4, 'teams='//tk_s(nteams))
  call tk_behavior('exactly-requested', nteams == 4, 'teams='//tk_s(nteams))
  call tk_done()
end program
