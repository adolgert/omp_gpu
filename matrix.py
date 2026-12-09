"""Generate the data-mapping matrix: every kind of Fortran object x every mapping behaviour.

Each generated program proves the behaviour by making the host and device copies
differ and checking which values each side sees. Checks that can only hold when the two
copies are distinct report through tk_memory, and the behaviours that have such checks
(SEPARATE below) are tagged `assumes: separate-memory`.
"""
import re
from pathlib import Path

N = 1000

DT = """  type :: dt_t
     integer :: n = 0
     real(dp), allocatable :: a(:)
  end type"""

# Fields: desc, decl (shown in report), item (what goes in the map clause), acc (element i),
# and where the declarations/setup go. `implicit` = host sees device writes with no map clause.
KINDS = {
    "scalar": dict(desc="real scalar", local="real(dp) :: x", item="x", acc="x", n=1, implicit=False),
    "fixed_array": dict(desc="fixed-size array", local=f"real(dp) :: a({N})", item="a", acc="a({i})"),
    "alloc_1d": dict(desc="allocatable 1-D", local="real(dp), allocatable :: a(:)", setup="allocate(a(n))",
                     item="a", acc="a({i})"),
    "alloc_3d": dict(desc="allocatable 3-D", local="real(dp), allocatable :: q(:,:,:)",
                     setup="allocate(q(10,10,10))", item="q",
                     acc="q(1+mod({i}-1,10), 1+mod(({i}-1)/10,10), 1+({i}-1)/100)"),
    "pointer_alloc": dict(desc="pointer array, allocated through the pointer", local="real(dp), pointer :: p(:)",
                          setup="allocate(p(n))", item="p", acc="p({i})"),
    "pointer_assoc": dict(desc="pointer associated with a target array",
                          local="real(dp), allocatable, target :: store(:)\n    real(dp), pointer :: p(:)",
                          setup="allocate(store(n))\n    p => store", item="p", acc="p({i})"),
    "dummy_assumed_shape": dict(desc="assumed-shape dummy argument", dummies="a",
                                dummy_decl="real(dp), intent(inout) :: a(:)", decl="real(dp), intent(inout) :: a(:)",
                                main_decl="real(dp), allocatable :: arr(:)", main_setup=f"allocate(arr({N}))",
                                actuals="arr", item="a", acc="a({i})"),
    "dummy_explicit_shape": dict(desc="explicit-shape dummy argument", dummies="a, m",
                                 dummy_decl="integer, intent(in) :: m\n    real(dp), intent(inout) :: a(m)",
                                 decl="real(dp), intent(inout) :: a(m)",
                                 main_decl="real(dp), allocatable :: arr(:)", main_setup=f"allocate(arr({N}))",
                                 actuals=f"arr, {N}", item="a", acc="a({i})"),
    "module_alloc": dict(desc="module-level allocatable", mod="real(dp), allocatable :: ma(:)",
                         decl="real(dp), allocatable :: ma(:)   ! module variable", setup="allocate(ma(n))",
                         item="ma", acc="ma({i})"),
    "alloc_1d_integer": dict(desc="allocatable integer array", local="integer, allocatable :: a(:)",
                             setup="allocate(a(n))", item="a", acc="a({i})", val="int({x})", toreal="real({x}, dp)"),
    "alloc_1d_integer8": dict(desc="allocatable integer(8) array", local="integer(8), allocatable :: a(:)",
                              setup="allocate(a(n))", item="a", acc="a({i})", val="int({x}, 8)",
                              toreal="real({x}, dp)"),
    "alloc_1d_real4": dict(desc="allocatable real(4) array", local="real(4), allocatable :: a(:)",
                           setup="allocate(a(n))", item="a", acc="a({i})", val="real({x}, 4)",
                           toreal="real({x}, dp)"),
    "alloc_1d_complex": dict(desc="allocatable complex(8) array", local="complex(dp), allocatable :: a(:)",
                             setup="allocate(a(n))", item="a", acc="a({i})", val="cmplx({x}, -({x}), dp)",
                             toreal="real({x}, dp)"),
    "section": dict(desc="contiguous section of an allocatable", local="real(dp), allocatable :: a(:)",
                    setup="allocate(a(2*n))", item="a(501:1500)", acc="a(500+{i})", skip=("implicit",)),
    "dt_fixed_comp": dict(desc="derived type with fixed-size array component, mapped whole",
                          mod=f"type :: st_t\n     real(dp) :: v({N})\n  end type", local="type(st_t) :: s",
                          decl="type(st_t) :: s   ! component: real(dp) :: v(1000)", item="s", acc="s%v({i})"),
    "dt_alloc_comp": dict(desc="allocatable component, mapped by component", mod=DT, local="type(dt_t) :: s",
                          decl="type(dt_t) :: s   ! component: real(dp), allocatable :: a(:)",
                          setup="allocate(s%a(n))", item="s%a", acc="s%a({i})"),
    "dt_whole": dict(desc="derived type with allocatable component, mapped whole", mod=DT, local="type(dt_t) :: s",
                     decl="type(dt_t) :: s   ! component: real(dp), allocatable :: a(:)",
                     setup="allocate(s%a(n))", item="s", acc="s%a({i})", skip=("alloc_update",)),
    "dt_array_alloc_comp": dict(desc="allocatable component of one element of an array of derived types",
                                mod=DT, local="type(dt_t), allocatable :: blk(:)",
                                decl="type(dt_t), allocatable :: blk(:)   ! component: real(dp), allocatable :: a(:)",
                                setup="allocate(blk(3))\n    do i = 1, 3\n       allocate(blk(i)%a(n))\n    end do",
                                item="blk(2)%a", acc="blk(2)%a({i})"),
    "dt_nested_alloc_comp": dict(desc="allocatable component of a nested derived type",
                                 mod=DT + "\n  type :: outer_t\n     type(dt_t) :: inner\n  end type",
                                 local="type(outer_t) :: s", decl="type(outer_t) :: s   ! s%inner%a allocatable",
                                 setup="allocate(s%inner%a(n))", item="s%inner%a", acc="s%inner%a({i})"),
    "dt_pointer_comp": dict(desc="pointer component of a derived type",
                            mod="type :: pt_t\n     real(dp), pointer :: p(:) => null()\n  end type",
                            local="type(pt_t) :: s", decl="type(pt_t) :: s   ! component: real(dp), pointer :: p(:)",
                            setup="allocate(s%p(n))", item="s%p", acc="s%p({i})", skip=("implicit",)),
}


def hostset(expr):
    return f"do i = 1, n\n   ACC(i) = VAL({expr})\nend do"


def hostcheck(name, expr):
    return (f"nbad = 0\ndo i = 1, n\n   if (ACC(i) /= VAL({expr})) nbad = nbad + 1\nend do\n"
            f"call tk_check('{name}', nbad == 0, 'mismatches='//tk_s(nbad))")


def memcheck(name, expr):
    """Like hostcheck, for a condition that holds only when host and device copies are distinct."""
    return (f"nbad = 0\ndo i = 1, n\n   if (ACC(i) /= VAL({expr})) nbad = nbad + 1\nend do\n"
            f"call tk_memory('{name}', nbad == 0, 'mismatches='//tk_s(nbad))")


SEPARATE = ("to", "alloc_update", "enter_exit")
SUM = "0.5_dp*real(n,dp)*real(n+1,dp)"

# Each oracle: title, body. ITEM and ACC(i) are substituted per kind. `!>>>`/`!<<<` mark the report snippet.
ORACLES = {
    "to": ("map(to:) sends host values to the device and does not copy device writes back", f"""
{hostset("real(i,dp)")}
tot = 0.0_dp
!>>>
!$omp target map(to: ITEM) map(tofrom: tot)
do i = 1, n
   tot = tot + TOREAL(ACC(i))
   ACC(i) = VAL(-1.0_dp)
end do
!$omp end target
!<<<
call tk_check('device-reads-host-values', tot == {SUM}, 'sum='//tk_s(tot))
{memcheck("device-writes-not-copied-back", "real(i,dp)")}
"""),
    "from": ("map(from:) copies device values back to the host", f"""
{hostset("0.0_dp")}
!>>>
!$omp target map(from: ITEM)
do i = 1, n
   ACC(i) = VAL(2.0_dp*real(i,dp))
end do
!$omp end target
!<<<
{hostcheck("host-receives-device-values", "2.0_dp*real(i,dp)")}
"""),
    "tofrom": ("map(tofrom:) round-trips values", f"""
{hostset("real(i,dp)")}
!>>>
!$omp target map(tofrom: ITEM)
do i = 1, n
   ACC(i) = VAL(TOREAL(ACC(i)) + 1.0_dp)
end do
!$omp end target
!<<<
{hostcheck("round-trip", "real(i,dp) + 1.0_dp")}
"""),
    "alloc_update": ("map(alloc:) transfers nothing; target update to/from moves data on request", f"""
{hostset("real(i,dp)")}
tot = 0.0_dp
!>>>
!$omp target data map(alloc: ITEM)
!$omp target map(alloc: ITEM)
do i = 1, n
   ACC(i) = VAL(3.0_dp*real(i,dp))
end do
!$omp end target
!<<<
{memcheck("host-unchanged-before-update", "real(i,dp)")}
!$omp target update from(ITEM)
{hostcheck("update-from-brings-device-values", "3.0_dp*real(i,dp)")}
{hostset("5.0_dp*real(i,dp)")}
!$omp target update to(ITEM)
!$omp target map(alloc: ITEM) map(tofrom: tot)
do i = 1, n
   tot = tot + TOREAL(ACC(i))
   ACC(i) = VAL(-1.0_dp)
end do
!$omp end target
!$omp end target data
call tk_check('update-to-sends-host-values', tot == 5.0_dp*{SUM}, 'sum='//tk_s(tot))
{memcheck("no-copy-back-at-region-end", "5.0_dp*real(i,dp)")}
"""),
    "enter_exit": ("target enter data keeps a separate device copy alive until target exit data", f"""
{hostset("real(i,dp)")}
tot = 0.0_dp
!>>>
!$omp target enter data map(to: ITEM)
!<<<
{hostset("-real(i,dp)")}
!$omp target map(alloc: ITEM) map(tofrom: tot)
do i = 1, n
   tot = tot + TOREAL(ACC(i))
   ACC(i) = VAL(7.0_dp*real(i,dp))
end do
!$omp end target
call tk_memory('device-copy-persists-and-is-separate', tot == {SUM}, 'sum='//tk_s(tot))
{memcheck("host-unchanged-while-mapped", "-real(i,dp)")}
!$omp target exit data map(from: ITEM)
{hostcheck("exit-data-from-copies-back", "7.0_dp*real(i,dp)")}
"""),
    "implicit": ("no map clause: arrays are implicitly tofrom, scalars implicitly firstprivate", f"""
{hostset("real(i,dp)")}
tot = 0.0_dp
!>>>
!$omp target map(tofrom: tot)
do i = 1, n
   tot = tot + TOREAL(ACC(i))
   ACC(i) = VAL(2.0_dp*real(i,dp))
end do
!$omp end target
!<<<
call tk_check('device-reads-host-values', tot == {SUM}, 'sum='//tk_s(tot))
{{IMPLICIT_CHECK}}
"""),
}

TEMPLATE = """!@ title: {title}: {desc}
!@ spec: {spec}
!@ kind: {kind}
!@ oracle: {oracle}
!@ item: {item}
!@ decl: {decl}
{assumes}module m
  use tk
  implicit none
{mod}
contains
  subroutine run({dummies})
{dummy_decl}
{local}
    integer :: i, n, nbad
    real(dp) :: tot
    n = {n}
    {setup}
{body}
  end subroutine
end module
program t
  use m
  implicit none
  {main_decl}
  {main_setup}
  call run({actuals})
  call tk_done()
end program
"""


def expand_macro(text, name, fn):
    """Replace every NAME(arg) with fn(arg); arg may contain balanced parentheses."""
    out, pos = [], 0
    for m in re.finditer(r"\b" + name + r"\(", text):
        if m.start() < pos:
            continue
        depth, j = 1, m.end()
        while depth:
            depth += {"(": 1, ")": -1}.get(text[j], 0)
            j += 1
        out.append(text[pos:m.start()] + fn(expand_macro(text[m.end():j - 1], name, fn)))
        pos = j
    return "".join(out) + text[pos:]


def indent(text, n):
    return "\n".join((" " * n + l) if l else l for l in text.strip("\n").splitlines())


def generate(outdir):
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    paths = []
    for kname, k in KINDS.items():
        for oname, (title, body) in ORACLES.items():
            if oname in k.get("skip", ()):
                continue
            if oname == "implicit":
                copyback = k.get("implicit", True)
                chk = hostcheck("array-implicitly-tofrom", "2.0_dp*real(i,dp)") if copyback else \
                    hostcheck("scalar-implicitly-firstprivate", "real(i,dp)")
                body = body.replace("{IMPLICIT_CHECK}", chk)
            body = body.replace("ITEM", k["item"])
            body = expand_macro(body, "ACC", lambda a: k["acc"].format(i=a))
            body = expand_macro(body, "TOREAL", lambda a: k.get("toreal", "{x}").format(x=a))
            body = expand_macro(body, "VAL", lambda a: k.get("val", "{x}").format(x=a))
            local = k.get("local", "")
            src = TEMPLATE.format(
                title=title, desc=k["desc"], spec="5.0" if kname.startswith("dt_") else "4.5",
                assumes="!@ assumes: separate-memory\n" if oname in SEPARATE else "",
                kind=kname, oracle=oname, item=k["item"], decl=k.get("decl", local).replace("\n", "; "),
                mod=indent(k.get("mod", ""), 2), dummies=k.get("dummies", ""),
                dummy_decl=indent(k.get("dummy_decl", ""), 4), local=indent(local, 4), n=k.get("n", N),
                setup=k.get("setup", ""), body=indent(body, 4), main_decl=k.get("main_decl", ""),
                main_setup=k.get("main_setup", ""), actuals=k.get("actuals", ""))
            p = outdir / f"{kname}__{oname}.F90"
            if not p.exists() or p.read_text() != src:
                p.write_text(src)
            paths.append(p)
    return paths
