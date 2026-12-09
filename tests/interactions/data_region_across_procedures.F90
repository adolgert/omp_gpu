!@ title: data mapped in one procedure (`enter data`) is found present by a kernel in another, via assumed-shape dummies
!@ spec: 4.5
!@ assumes: separate-memory
!@ trace: launches >= 3
!@ trace: h2d_bytes < 1600000
!@ trace: d2h_bytes < 1600000
module solver
  use tk
  implicit none
contains
  !>>>
  subroutine to_device(q)
    real(dp), intent(in) :: q(:,:)
    !$omp target enter data map(to: q)
  end subroutine
  subroutine step(q)
    real(dp), intent(inout) :: q(:,:)
    integer :: i, j
    !$omp target teams distribute parallel do collapse(2)
    do j = 1, size(q, 2)
       do i = 1, size(q, 1)
          q(i, j) = q(i, j) + 1.0_dp
       end do
    end do
  end subroutine
  subroutine from_device(q)
    real(dp), intent(inout) :: q(:,:)
    !$omp target exit data map(from: q)
  end subroutine
  !<<<
end module
program t
  use solver
  implicit none
  real(dp), allocatable :: q(:,:)
  integer :: k
  allocate(q(1000, 100))      ! 800000 bytes
  q = 0.0_dp
  call to_device(q)
  do k = 1, 3
     call step(q)
  end do
  call tk_memory('host-copy-untouched-between-steps', all(q == 0.0_dp), 'q(1,1)='//tk_s(q(1, 1)))
  call from_device(q)
  call tk_check('three-steps-accumulated-on-device', all(q == 3.0_dp), 'q(1,1)='//tk_s(q(1, 1)))
  call tk_done()
end program
