#!/usr/bin/env python3
"""Tests for the MLIR -> LLVM -> ELF pipeline itself.

* the custom `vl.syscall` op is fully lowered to inline assembly,
* the compiler rejects arity violations,
* sources can be split into fragments that form one module,
* the produced object links without libc and executes raw syscalls.
"""

import argparse
import errno
import os
import pty
import re
import struct
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VLC = os.environ.get("VLC", os.path.join(ROOT, "build", "tools", "vlc"))
LD = os.environ.get("LINKER", "ld.lld")


def run(argv, **kwargs):
    return subprocess.run(argv, cwd=ROOT, capture_output=True, **kwargs)


def check(condition, message):
    if not condition:
        raise AssertionError(message)


def test_lowering():
    args = [f"%arg{i}" for i in range(6)]
    signature = ", ".join(f"{arg}: i64" for arg in ["%nr", *args])
    source = "\n".join(
        f"llvm.func @syscall{arity}({signature}) -> i64 {{\n"
        f"  %result = vl.syscall %nr({', '.join(args[:arity])}) : i64\n"
        "  llvm.return %result : i64\n"
        "}"
        for arity in range(7)
    )
    result = run([VLC, "-", "-o", os.devnull, "--print-mlir"], input=source.encode())
    check(result.returncode == 0, f"vlc failed: {result.stderr.decode()}")
    output = result.stdout.decode()
    check("llvm.inline_asm" in output, "syscall was not lowered to inline asm")
    check("vl.syscall" not in output, "vl.syscall survived the lowering pipeline")
    check(re.search(r'asm_dialect = intel "syscall"', output) is not None,
          "lowered asm is not the x86-64 syscall instruction")
    # Unused syscall arguments must not force register setup in emitted code.
    registers = ["{rdi}", "{rsi}", "{rdx}", "{r10}", "{r8}", "{r9}"]
    clobbers = ["~{rcx}", "~{r11}", "~{flags}", "~{memory}"]
    constraints = re.findall(r'asm_dialect = intel "syscall", "([^"]+)"', output)
    expected = [
        ",".join(["={rax}", "0", *registers[:arity], *clobbers])
        for arity in range(7)
    ]
    check(constraints == expected, f"incorrect syscall register constraints: {constraints!r}")


def test_arity_diagnostic():
    for options in (["-verify"], ["-no-verify", "-o", os.devnull]):
        result = run([VLC, "tests/mlir/too_many_args.mlir", *options])
        check(result.returncode == 1
              and re.search(rb"^tests/mlir/too_many_args\.mlir:[1-9][0-9]*:[1-9][0-9]*: error:.*"
                            rb"at most 6 syscall arguments", result.stderr, re.MULTILINE),
              f"missing arity diagnostic with {options}: {result.stderr!r}")


def test_syscall_placement():
    source = b"""%nr = llvm.mlir.constant(39 : i64) : i64
    %pid = vl.syscall %nr() : i64
    """
    initializer = (b"llvm.mlir.global internal @pid() : i64 {\n" + source
                   + b"llvm.return %pid : i64\n}")
    for invalid in (source, initializer):
        for flags in (["-verify"], ["-no-verify", "-o", "-"]):
            result = run([VLC, "-", *flags], input=invalid)
            check(result.returncode == 1 and not result.stdout
                  and b"'vl.syscall' op must be in a function body" in result.stderr,
                  f"non-function syscall was not rejected with {flags}: {result.stderr!r}")

    nested = b"""func.func @conditional_syscall(%condition: i1, %nr: i64) {
      scf.if %condition {
        %pid = vl.syscall %nr() : i64
        scf.yield
      }
      return
    }
    """
    result = run([VLC, "-", "-o", "-", "-no-verify"], input=nested)
    check(result.returncode == 0 and result.stdout.startswith(b"\x7fELF"),
          f"syscall inside a nested function region failed to compile: {result.stderr!r}")


def test_driver_options():
    hello = "tests/mlir/hello.mlir"
    result = run([VLC, hello, "-verify"])
    check(result.returncode == 0, f"verify-only requires an output: {result.stderr!r}")
    result = run([VLC, hello])
    check(result.returncode == 1 and b"specify an output object" in result.stderr,
          f"missing output was not diagnosed: {result.stderr!r}")
    for option in ("-O=4", "-O4", "-cg-opt=-1"):
        result = run([VLC, hello, "-o", os.devnull, option])
        check(result.returncode == 1 and b"between 0 and 3" in result.stderr,
              f"invalid {option} was not diagnosed: {result.stderr!r}")
    for option, diagnostic in (
        ("-licm-cap=-2", b"must be -1 or nonnegative"),
        ("-cpu=invalid-vlc-cpu", b"unknown x86-64 CPU"),
    ):
        result = run([VLC, hello, "-o", os.devnull, option])
        check(result.returncode == 1 and diagnostic in result.stderr,
              f"invalid {option} was not diagnosed: {result.stderr!r}")
    for flag in ("--print-mlir", "--emit-llvm"):
        result = run([VLC, hello, "-o", "-", flag])
        check(result.returncode == 1 and not result.stdout
              and b"cannot print IR and write the object to stdout together" in result.stderr,
              f"{flag} was mixed with binary stdout: {result.stderr!r}")


def test_object_stdout(tmp):
    args = [VLC, "tests/mlir/hello.mlir", "-o", "-"]
    piped = run(args)
    check(piped.returncode == 0 and piped.stdout.startswith(b"\x7fELF"),
          f"object was not emitted to stdout: {piped.stderr!r}")

    path = os.path.join(tmp, "stdout.o")
    for mode, prefix in (("ab", b""), ("r+b", b"existing bytes\n")):
        with open(path, "wb") as handle:
            handle.write(prefix)
        with open(path, mode) as stdout:
            stdout.seek(0, os.SEEK_END)
            result = subprocess.run(args, cwd=ROOT, stdout=stdout, stderr=subprocess.PIPE)
        check(result.returncode == 0, f"object write to {mode} stdout failed: {result.stderr!r}")
        with open(path, "rb") as handle:
            check(handle.read() == prefix + piped.stdout,
                  f"object write to {mode} stdout corrupted the file")


def test_object_reuses_closed_descriptor(tmp):
    source = "tests/mlir/hello.mlir"
    expected = run([VLC, source, "-o", "-"])
    check(expected.returncode == 0, f"could not generate reference object: {expected.stderr!r}")
    path = os.path.join(tmp, "low-descriptor.o")
    for fd in range(3):
        result = subprocess.run([VLC, source, "-o", path], cwd=ROOT,
                                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                stderr=subprocess.PIPE, preexec_fn=lambda: os.close(fd),
                                timeout=5)
        check(result.returncode == 0, f"output could not reuse descriptor {fd}: {result.stderr!r}")
        with open(path, "rb") as output:
            check(output.read() == expected.stdout, f"corrupt object on descriptor {fd}")


def test_codegen_diagnostic(tmp):
    source = b"""llvm.func @bad_asm() {
      llvm.inline_asm has_side_effects asm_dialect = att "not_a_vlc_instruction", "" : () -> ()
      llvm.return
    }
    """
    result = run([VLC, "-", "-o", "-"], input=source)
    check(result.returncode == 1 and b"error:" in result.stderr
          and b"not_a_vlc_instruction" in result.stderr,
          f"assembler error did not fail compilation: {result.returncode}, {result.stderr!r}")
    check(not result.stdout, "failed code generation emitted bytes to stdout")
    output = os.path.join(tmp, "codegen-failed.o")
    failed = run([VLC, "-", "-o", output], input=source)
    check(failed.returncode == 1 and not os.path.exists(output),
          f"failed code generation created {output}: {failed.stderr!r}")
    previous = b"previous object contents"
    with open(output, "wb") as handle:
        handle.write(previous)
    failed = run([VLC, "-", "-o", output], input=source)
    check(failed.returncode == 1, f"assembler error did not fail compilation: {failed.stderr!r}")
    with open(output, "rb") as handle:
        check(handle.read() == previous, "failed code generation clobbered an existing file")

    warning = source.replace(b"not_a_vlc_instruction", b".warning")
    args = [VLC, "-", "-o", "-"]
    reported = run(args, input=warning)
    check(reported.returncode == 0 and reported.stdout.startswith(b"\x7fELF")
          and b"warning:" in reported.stderr and b".warning directive" in reported.stderr,
          f"assembler warning was not reported without failing: {reported.stderr!r}")
    with open("/dev/full", "wb") as stderr:
        unavailable = subprocess.run(args, cwd=ROOT, input=warning,
                                     stdout=subprocess.PIPE, stderr=stderr, timeout=5)
    check(unavailable.returncode == 0 and unavailable.stdout == reported.stdout,
          "an unwritable stderr turned a nonfatal warning into a compilation failure")


def test_cpu_override():
    source = b"""llvm.func @count_bits(%value: i64) -> i64 {
      %count = llvm.intr.ctpop(%value) : (i64) -> i64
      llvm.return %count : i64
    }
    """
    args = [VLC, "-", "-o", "-", "-cpu=generic"]
    generic = run(args, input=source)
    non_native = run(args + ["-native=false"], input=source)
    check(generic.returncode == non_native.returncode == 0,
          f"generic CPU compile failed: {generic.stderr!r}, {non_native.stderr!r}")
    check(generic.stdout == non_native.stdout, "-cpu=generic enabled host CPU features")

    configured = source.replace(b" -> i64 {", b' -> i64 attributes {target_cpu = "generic"} {', 1)
    native = run([VLC, "-", "-o", "-"], input=configured)
    non_native = run([VLC, "-", "-o", "-", "-native=false"], input=configured)
    check(native.returncode == non_native.returncode == 0,
          f"function CPU override failed: {native.stderr!r}, {non_native.stderr!r}")
    check(native.stdout == non_native.stdout == generic.stdout,
          "function target_cpu=generic inherited autodetected host features")

    empty_features = run([VLC, "-", "-o", os.devnull, "-O0", "--emit-llvm", "-features="],
                         input=configured)
    check(empty_features.returncode == 0 and b'"target-cpu"="generic"' in empty_features.stdout
          and b'"target-features"' not in empty_features.stdout,
          f"an explicit empty feature list still applied host features: "
          f"{empty_features.stdout!r}, {empty_features.stderr!r}")


def test_target_features():
    hello = "tests/mlir/hello.mlir"
    args = [VLC, hello, "-cpu=generic", "-o", "-"]
    valid = run([*args, "-features=+popcnt,-avx"])
    check(valid.returncode == 0 and valid.stdout.startswith(b"\x7fELF"),
          f"valid features failed: {valid.stderr!r}")
    for features, diagnostic in (
        ("popcnt", b"-features expects"),
        ("+popcnt,+not-a-vlc-feature", b"unknown x86-64 feature 'not-a-vlc-feature'"),
        ("-64bit-mode,+32bit-mode", b"cannot override the Linux x86-64 ABI"),
        ("+x32", b"cannot override the Linux x86-64 ABI"),
    ):
        result = run([*args, f"-features={features}"])
        check(result.returncode == 1 and not result.stdout and diagnostic in result.stderr,
              f"invalid features {features!r} were not diagnosed: {result.stderr!r}")


def test_function_target_options():
    args = [VLC, "-", "-cpu=generic", "-o", "-"]
    template = 'llvm.func @configured() attributes {{{}}} {{ llvm.return }}'
    result = run(args, input=template.format(
        'target_cpu = "x86-64", tune_cpu = "generic", '
        'target_features = #llvm.target_features<["+popcnt"]>'
    ).encode())
    check(result.returncode == 0 and result.stdout.startswith(b"\x7fELF"),
          f"valid function target options failed: {result.stderr!r}")

    for attrs, diagnostic in (
        ('target_cpu = "i386"', b"unknown x86-64 CPU 'i386'"),
        ('tune_cpu = "not-a-vlc-cpu"', b"unknown x86 tuning CPU 'not-a-vlc-cpu'"),
        ('passthrough = [["tune-cpu", "not-a-vlc-cpu"]]',
         b"unknown x86 tuning CPU 'not-a-vlc-cpu'"),
        ('target_features = #llvm.target_features<["+not-a-vlc-feature"]>',
         b"unknown x86-64 feature 'not-a-vlc-feature'"),
        ('passthrough = [["target-features", "+x32"]]',
         b"cannot override the Linux x86-64 ABI"),
    ):
        result = run(args, input=template.format(attrs).encode())
        check(result.returncode == 1 and not result.stdout
              and b"on function 'configured'" in result.stderr and diagnostic in result.stderr,
              f"invalid function target options {attrs!r} were not diagnosed: {result.stderr!r}")


def test_optimization_levels():
    source = b"""func.func @double_values(%in: !llvm.ptr {llvm.noalias},
                                           %out: !llvm.ptr {llvm.noalias}) {
      %start = arith.constant 0 : index
      %end = arith.constant 256 : index
      %step = arith.constant 1 : index
      scf.for %i = %start to %end step %step {
        %offset = arith.index_cast %i : index to i64
        %src = llvm.getelementptr %in[%offset] : (!llvm.ptr, i64) -> !llvm.ptr, i32
        %dst = llvm.getelementptr %out[%offset] : (!llvm.ptr, i64) -> !llvm.ptr, i32
        %value = llvm.load %src : !llvm.ptr -> i32
        %doubled = arith.addi %value, %value : i32
        llvm.store %doubled, %dst : i32, !llvm.ptr
      }
      return
    }
    """
    args = [VLC, "-", "-cpu=generic", "-cg-opt=0", "-o", os.devnull, "--emit-llvm"]
    for level in (1, 2):
        result = run([*args, f"-O{level}"], input=source)
        check(result.returncode == 0, f"-O{level} failed: {result.stderr!r}")
        vectorized = re.search(rb"store <[0-9]+ x i32>", result.stdout) is not None
        check(vectorized == (level == 2),
              f"unexpected loop vectorization at -O{level}: {result.stdout!r}")


def test_call_graph_profile():
    source = b"""llvm.func @external_callee()
    llvm.func @profiled_caller() attributes {
      function_entry_count = #llvm.function_entry_count<entry_count = 100>
    } {
      llvm.call @external_callee() : () -> ()
      llvm.return
    }
    """
    args = [VLC, "-", "-cpu=generic", "-O2", "-o", os.devnull, "--emit-llvm"]
    for enabled in ("true", "false"):
        result = run([*args, f"-cg-profile={enabled}"], input=source)
        check(result.returncode == 0, f"-cg-profile={enabled} failed: {result.stderr!r}")
        check((b'!"CG Profile"' in result.stdout) == (enabled == "true"),
              f"unexpected call graph profile at -cg-profile={enabled}: {result.stdout!r}")


def test_output_write_error(tmp):
    hello = "tests/mlir/hello.mlir"
    result = run([VLC, hello, "-o", "/dev/full"])
    check(result.returncode == 1 and b"cannot write '/dev/full'" in result.stderr,
          f"object write error was not reported: {result.returncode}, {result.stderr!r}")

    obj = os.path.join(tmp, "ir-write-failed.o")
    with open("/dev/full", "wb") as stdout:
        result = subprocess.run([VLC, hello, "-o", "-"], cwd=ROOT,
                                stdout=stdout, stderr=subprocess.PIPE)
        check(result.returncode == 1 and b"cannot write object to stdout" in result.stderr,
              f"binary stdout write error was not reported: {result.returncode}, {result.stderr!r}")
        for flag in ("--print-mlir", "--emit-llvm"):
            result = subprocess.run([VLC, hello, "-o", obj, flag], cwd=ROOT,
                                    stdout=stdout, stderr=subprocess.PIPE)
            check(result.returncode == 1 and b"cannot write IR to stdout" in result.stderr,
                  f"{flag} write error was not reported: {result.returncode}, {result.stderr!r}")
            check(not os.path.exists(obj), f"{flag} emitted an object despite the write error")


def test_ir_output_alias(tmp):
    hello = "tests/mlir/hello.mlir"
    path = os.path.join(tmp, "same-output")
    alias = os.path.join(tmp, "same-output-link")
    previous = b"existing output\n"
    with open(path, "wb") as output:
        output.write(previous)
    os.link(path, alias)
    diagnostic = b"cannot write IR and the object to the same destination"

    for flag in ("--print-mlir", "--emit-llvm"):
        with open(path, "r+b") as stdout:
            result = subprocess.run([VLC, hello, "-o", alias, flag], cwd=ROOT,
                                    stdout=stdout, stderr=subprocess.PIPE, timeout=5)
            check(result.returncode == 1 and diagnostic in result.stderr,
                  f"{flag} did not reject a hard-linked output: {result.stderr!r}")
            stdout.seek(0)
            check(stdout.read() == previous, f"{flag} overwrote the existing output")

    fifo = os.path.join(tmp, "shared-output-pipe")
    os.mkfifo(fifo)
    with open(fifo, "r+b", buffering=0) as stdout:
        result = subprocess.run([VLC, hello, "-o", fifo, "--emit-llvm"], cwd=ROOT,
                                stdout=stdout, stderr=subprocess.PIPE, timeout=5)
    check(result.returncode == 1 and diagnostic in result.stderr,
          f"IR and the object shared a pipe: {result.stderr!r}")

    master, slave = pty.openpty()
    try:
        result = subprocess.run([VLC, hello, "-o", os.ttyname(slave), "--emit-llvm"], cwd=ROOT,
                                stdout=slave, stderr=subprocess.PIPE, timeout=5)
        check(result.returncode == 1 and diagnostic in result.stderr,
              f"IR and the object shared a terminal: {result.stderr!r}")
    finally:
        os.close(slave)
        os.close(master)


def test_input_diagnostics(tmp):
    hello = "tests/mlir/hello.mlir"
    missing = os.path.join(tmp, "missing.mlir")
    for path, error in ((missing, b"No such file or directory"), (tmp, b"Is a directory")):
        result = run([VLC, hello, path, "-o", "-"], env={**os.environ, "LC_ALL": "C"})
        diagnostic = f"cannot read '{path}': ".encode() + error
        check(result.returncode == 1 and not result.stdout and diagnostic in result.stderr,
              f"failed read was not diagnosed for {path!r}: {result.stderr!r}")

    result = run([VLC, "-", hello, "-", "-o", "-"], input=b"llvm.func @stdin_fragment()")
    check(result.returncode == 1 and not result.stdout
          and b"standard input ('-') may only be specified once" in result.stderr,
          f"duplicate stdin was not diagnosed: {result.stderr!r}")

    broken = os.path.join(tmp, "broken-fragment.mlir")
    with open(broken, "wb") as handle:
        handle.write(b"// comment\nllvm.func @incomplete(\n")
    result = run([VLC, hello, broken, "-o", "-"])
    location = rb'^' + re.escape(os.fsencode(broken)) + rb':2:[1-9][0-9]*: error:'
    check(result.returncode == 1 and not result.stdout
          and re.search(location, result.stderr, re.MULTILINE),
          f"missing source location for syntax error: {result.stderr!r}")

    # procfs reports zero size for a regular file that contains non-MLIR text.
    result = run([VLC, "/proc/self/status", "-verify"])
    check(result.returncode == 1 and b"/proc/self/status:1:" in result.stderr,
          f"zero-size pseudo-file was not parsed: {result.stderr!r}")


def test_input_output_alias(tmp):
    path = os.path.join(tmp, "source.mlir")
    source = b"llvm.func @still_source() { llvm.return }"
    with open(path, "wb") as handle:
        handle.write(source)
    alias = os.path.join(tmp, "source-link.o")
    os.link(path, alias)
    with open(path, "rb") as stdin:
        for infile, outfile in ((path, path), (path, alias), ("-", alias)):
            result = run([VLC, infile, "-o", outfile], stdin=stdin)
            check(result.returncode == 1 and b"is the same file as input" in result.stderr,
                  f"input/output alias not rejected: {infile!r}, {outfile!r}: {result.stderr!r}")
    separate = os.path.join(tmp, "separate.o")
    for infile, flags in (
        (path, ["-o", "-"]), ("-", ["-o", "-"]),
        (path, ["-o", separate, "--print-mlir"]),
        (path, ["-o", separate, "--emit-llvm"]),
    ):
        with open(path, "rb") as stdin, open(alias, "r+b") as stdout:
            result = subprocess.run([VLC, infile, *flags], cwd=ROOT, stdin=stdin,
                                    stdout=stdout, stderr=subprocess.PIPE, timeout=5)
        check(result.returncode == 1 and b"stdout is the same file as input" in result.stderr,
              f"stdout alias not rejected: {infile!r}, {flags!r}: {result.stderr!r}")
        check(not os.path.exists(separate), "stdout alias failed after publishing an object")
    with open(path, "rb") as handle:
        check(handle.read() == source, "object emission clobbered the input source")


def test_retargeted_output_alias(tmp):
    source = os.path.join(tmp, "retarget-input.mlir")
    stored = os.path.join(tmp, "original-input.mlir")
    output = os.path.join(tmp, "retarget-output.o")
    fragment = os.path.join(tmp, "next-fragment")
    original = b"llvm.func @first_fragment() { llvm.return }\n"
    with open(source, "wb") as handle:
        handle.write(original)
    os.mkfifo(fragment)

    # The driver must have opened the first source before it reaches the FIFO.
    with subprocess.Popen([VLC, source, fragment, "-o", output], cwd=ROOT,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE) as process:
        try:
            deadline = time.monotonic() + 5
            while True:
                try:
                    writer = os.open(fragment, os.O_WRONLY | os.O_NONBLOCK)
                    break
                except OSError as exc:
                    if exc.errno != errno.ENXIO:
                        raise
                    check(process.poll() is None and time.monotonic() < deadline,
                          "compiler did not reach the second input")
                    time.sleep(0.01)
            with os.fdopen(writer, "wb") as fifo:
                os.rename(source, stored)
                with open(source, "wb") as handle:
                    handle.write(b"llvm.func @replacement_input()\n")
                os.symlink(stored, output)
                fifo.write(b"llvm.func @second_fragment()\n")
            _, stderr = process.communicate(timeout=5)
        finally:
            if process.poll() is None:
                process.kill()
    check(process.returncode == 1 and b"is the same file as input" in stderr,
          f"retargeted output alias not rejected: {process.returncode}, {stderr!r}")
    with open(stored, "rb") as handle:
        check(handle.read() == original, "compiler overwrote the original input inode")


def test_fragments(tmp):
    """Separate files form one module, with symbols resolving across them."""
    caller = os.path.join(tmp, "caller.mlir")
    callee = os.path.join(tmp, "callee.mlir")
    with open(caller, "w") as handle:
        handle.write(
            'llvm.func @frag_caller() -> i64 {\n'
            '  %x = llvm.call @frag_callee() : () -> i64\n'
            '  llvm.return %x : i64\n'
            '}\n')
    callee_source = (b'llvm.func @frag_callee() -> i64 {\n'
                     b'  %c = llvm.mlir.constant(7 : i64) : i64\n'
                     b'  llvm.return %c : i64\n'
                     b'}\n')
    with open(callee, "wb") as handle:
        handle.write(callee_source)
    for second in (callee, "-"):
        result = run([VLC, caller, second, "-o", os.devnull, "--print-mlir"],
                     input=callee_source if second == "-" else None)
        check(result.returncode == 0, f"fragment compile failed: {result.stderr.decode()}")
        check(b"@frag_caller" in result.stdout, "first fragment was not included")
        check(b"@frag_callee" in result.stdout, "second fragment was not included")


def test_wrapped_module(tmp):
    source = b"""module @wrapped attributes {llvm.target_triple = "x86_64-pc-linux-gnu"} {
      func.func @sum(%n: index) -> index {
        %zero = arith.constant 0 : index
        %one = arith.constant 1 : index
        %total = scf.for %i = %zero to %n step %one iter_args(%acc = %zero) -> index {
          %next = arith.addi %acc, %i : index
          scf.yield %next : index
        }
        return %total : index
      }
      func.func @main(%argc: i32) -> i32 {
        %n = arith.index_cast %argc : i32 to index
        %sum = func.call @sum(%n) : (index) -> index
        %status = arith.index_cast %sum : index to i32
        return %status : i32
      }
    }
    """
    obj = os.path.join(tmp, "wrapped.o")
    exe = os.path.join(tmp, "wrapped")
    result = run([VLC, "-", "-o", obj, "-O0", "--emit-llvm"], input=source)
    check(result.returncode == 0, f"wrapped module compile failed: {result.stderr!r}")
    check(b'target triple = "x86_64-pc-linux-gnu"' in result.stdout,
          f"explicit module target triple was lost: {result.stdout!r}")
    linked = run(["clang", f"--ld-path={LD}", "-pie", "-o", exe, obj])
    check(linked.returncode == 0, f"link failed: {linked.stderr.decode()}")
    for argc, status in ((1, 0), (5, 10)):
        result = run([exe, *(["arg"] * (argc - 1))])
        check(result.returncode == status,
              f"sum for argc={argc} exited with {result.returncode}, expected {status}")


def test_nested_module_diagnostic():
    source = b"module { module @nested { func.func @ignored() { return } } }"
    verified = run([VLC, "-", "-verify"], input=source)
    check(verified.returncode == 0, f"valid nested module failed verification: {verified.stderr!r}")
    result = run([VLC, "-", "-o", os.devnull], input=source)
    check(result.returncode == 1 and b"nested modules cannot be emitted" in result.stderr,
          f"nested module was not diagnosed: {result.stderr!r}")

    malformed = source.replace(b"@nested {", b"@nested attributes {llvm.target_triple = 1 : i64} {")
    for flags in (["-verify"], ["-o", "-"]):
        result = run([VLC, "-", *flags], input=malformed)
        check(result.returncode == 1 and not result.stdout
              and b"expected 'llvm.target_triple' to be a string" in result.stderr,
              f"malformed nested target triple was not diagnosed with {flags}: {result.stderr!r}")


def test_target_layout():
    # In the native x86-64 layout, address space 270 has 32-bit pointers.
    source = b"""llvm.func @offset() -> i64 {
      %base = llvm.mlir.zero : !llvm.ptr<270>
      %step = llvm.mlir.constant(4294967296 : i64) : i64
      %next = llvm.getelementptr %base[%step] : (!llvm.ptr<270>, i64) -> !llvm.ptr<270>, i8
      %value = llvm.ptrtoint %next : !llvm.ptr<270> to i64
      llvm.return %value : i64
    }
    """
    args = [VLC, "-", "-o", os.devnull, "--emit-llvm"]
    result = run(args, input=source)
    check(result.returncode == 0 and b"ret i64 0\n" in result.stdout,
          f"32-bit pointer addition did not wrap: {result.stdout!r}, {result.stderr!r}")
    for attributes, diagnostic in (
        (b'llvm.data_layout = "e-p270:64:64"', b"LLVM data layout is incompatible"),
        (b'llvm.target_triple = "x86_64-pc-linux-gnux32"', b"expected a Linux x86-64 ELF target"),
        (b'llvm.target_triple = "x86_64_lfi-pc-linux-gnu"', b"expected a Linux x86-64 ELF target"),
        (b'llvm.target_triple = 1 : i64', b"expected 'llvm.target_triple' to be a string"),
    ):
        wrapped = b"module attributes {" + attributes + b"} {\n" + source + b"}"
        result = run(args, input=wrapped)
        check(result.returncode == 1 and diagnostic in result.stderr,
              f"incompatible module target was not diagnosed: {result.stderr!r}")

    result = run([VLC, "-", "-verify"],
                 input=b"module attributes {llvm.target_triple = 1 : i64} {}")
    check(result.returncode == 1 and b"expected 'llvm.target_triple' to be a string" in result.stderr,
          f"malformed target triple passed verification: {result.stderr!r}")

    # mlir-opt --emit-bytecode --emit-bytecode-producer=vimlite-test
    # on `module attributes {llvm.data_layout = "e-p:64:64"} {}`.
    bytecode = (
        b"ML\xefR\rvimlite-test\0\x01\r\x03\x01\x03\x01\x03\x07\x03\x13"
        b"\x0b\x01\x01\x0b\x13\x0b\x0b\x13\x0b\x02\x1d\x03\x03\x03\x05"
        b"\x05\x05\x05\x07\x17\t\x03\x03\x05\t\x04\x19\x05\x01Q\x07"
        b"\x01\x01\x07\x04\x07\x03\x01\x01\x06\x03\x01\x05\x01\x00q"
        b"\x0b\x11\x15#\x0f\x11builtin\0module\0llvm.data_layout\0"
        b"e-p:64:64\0<stdin>\0\x08\t\x03\x05\x01\x01"
    )
    result = run([VLC, "-", "-verify"], input=bytecode)
    check(result.returncode == 0, f"valid bytecode failed verification: {result.stderr!r}")
    broken = bytecode.replace(b"e-p:64:64", b"x-p:64:64")
    for flags in (["-verify"], ["-o", "-"]):
        result = run([VLC, "-", *flags], input=broken)
        check(result.returncode == 1 and not result.stdout
              and b"invalid data layout descriptor" in result.stderr,
              f"malformed bytecode layout was not diagnosed with {flags}: {result.stderr!r}")


def link_native(obj, exe):
    result = run([LD, "-static", "-nostdlib", "-z", "noexecstack",
                  "--no-undefined", "-e", "_start", "-o", exe, obj])
    check(result.returncode == 0, f"link failed: {result.stderr.decode()}")


def test_native_binary(tmp):
    obj = os.path.join(tmp, "hello.o")
    exe = os.path.join(tmp, "hello")
    result = run([VLC, "tests/mlir/hello.mlir", "-o", obj])
    check(result.returncode == 0, f"compile failed: {result.stderr.decode()}")
    link_native(obj, exe)
    with open(exe, "rb") as handle:
        header = handle.read(64)
        check(len(header) == 64 and header[:7] == b"\x7fELF\x02\x01\x01" and
              struct.unpack_from("<HH", header, 16) == (2, 62),
              "output is not an x86-64 ELF executable")
        phoff, = struct.unpack_from("<Q", header, 32)
        phentsize, phnum = struct.unpack_from("<HH", header, 54)
        handle.seek(phoff)
        segments = [struct.unpack_from("<II", handle.read(phentsize)) for _ in range(phnum)]
    check(all(kind != 3 for kind, _ in segments), "freestanding ELF requests an interpreter")
    check((0x6474E551, 6) in segments, "ELF lacks a non-executable GNU stack")
    result = run([exe])
    check(result.returncode == 0, f"hello exited with {result.returncode}")
    check(result.stdout == b"mlir native\n",
          f"unexpected program output: {result.stdout!r}")


def main():
    parser = argparse.ArgumentParser(description="Run compiler pipeline regressions")
    parser.add_argument("tests", nargs="*", help="exact test labels (default: all)")
    requested = parser.parse_args().tests
    failures = 0
    with tempfile.TemporaryDirectory(prefix="vimlite-pipeline-") as tmp:
        tests = {
            "syscall lowering": test_lowering,
            "arity diagnostic": test_arity_diagnostic,
            "syscall placement": test_syscall_placement,
            "driver options": test_driver_options,
            "stdout object": lambda: test_object_stdout(tmp),
            "output reuses closed descriptor": lambda: test_object_reuses_closed_descriptor(tmp),
            "codegen diagnostic": lambda: test_codegen_diagnostic(tmp),
            "CPU override": test_cpu_override,
            "target features": test_target_features,
            "function target options": test_function_target_options,
            "optimization levels": test_optimization_levels,
            "call graph profile": test_call_graph_profile,
            "output write error": lambda: test_output_write_error(tmp),
            "IR/output alias": lambda: test_ir_output_alias(tmp),
            "input diagnostics": lambda: test_input_diagnostics(tmp),
            "input/output alias": lambda: test_input_output_alias(tmp),
            "retargeted output alias": lambda: test_retargeted_output_alias(tmp),
            "multi-source module": lambda: test_fragments(tmp),
            "wrapped standard dialects": lambda: test_wrapped_module(tmp),
            "nested module diagnostic": test_nested_module_diagnostic,
            "target data layout": test_target_layout,
            "native binary": lambda: test_native_binary(tmp),
        }
        for name in requested:
            if name not in tests:
                parser.error(f"unknown test {name!r}; choose from: {', '.join(tests)}")
        if not os.path.exists(VLC):
            print(f"missing {VLC}; run `make` first")
            return 1
        selected = requested or list(tests)
        for name in selected:
            try:
                tests[name]()
                print(f"ok   {name}")
            except AssertionError as exc:
                failures += 1
                print(f"FAIL {name}: {exc}")
    print(f"\n{len(selected) - failures}/{len(selected)} pipeline tests passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
