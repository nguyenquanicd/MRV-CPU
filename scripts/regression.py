#!/usr/bin/env python3
"""Build and run the three MRV-CPU regressions in isolated directories."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent.parent
TOP = "m_vlsit_mrv_cpu"
LEGACY_TESTS = ("instructions_test", "fibonacci", "sort_dmem", "legacy_corner")


def rtl_files(directory):
    if directory.name == "configurable_cpu":
        return [(directory / line.strip()).resolve()
                for line in (directory / "filelist.f").read_text().splitlines()
                if line.strip() and not line.lstrip().startswith("//")]
    return sorted((directory / "rtl").glob("*.sv"))


def tool_env(bin_dir):
    env = os.environ.copy()
    if bin_dir:
        env["PATH"] = os.pathsep.join(map(str, (bin_dir, bin_dir.parent / "lib", env["PATH"])))
    return env


def run(log, args, work, env, timeout=60):
    executable = shutil.which(str(args[0]), path=env["PATH"])
    if executable is None:
        raise FileNotFoundError(args[0])
    if os.name == "nt" and Path(executable).suffix.lower() == ".exe":
        executable = str(Path(executable).with_suffix(".exe"))
    try:
        result = subprocess.run([executable, *map(str, args[1:])], cwd=work, env=env,
                                capture_output=True, text=True, errors="replace", timeout=timeout)
        output = result.stdout + result.stderr
        log.write_text(output, encoding="utf-8")
        if result.returncode:
            with log.open("a", encoding="utf-8") as handle:
                handle.write(f"\nExit status: {result.returncode}\n")
        return result.returncode, output
    except subprocess.TimeoutExpired as error:
        output = error.stdout or b""
        if isinstance(output, bytes):
            output = output.decode(errors="replace")
        output += f"\nTIMEOUT ({timeout} s)\n"
        log.write_text(output, encoding="utf-8")
        return 124, output


def compile_vvp(work, args, env):
    # Isolate the compiler's working files. Some Windows development builds
    # sporadically fail on exit; only use an image from a successful compile.
    for _ in range(5 if os.name == "nt" else 1):
        with TemporaryDirectory(prefix="mrv-iv-") as scratch:
            scratch = Path(scratch)
            status, _ = run(work / "compile.log",
                            ["iverilog", "-g2012", "-s", "tb", "-o", "sim.vvp", *args],
                            scratch, env)
            if status == 0:
                shutil.copyfile(scratch / "sim.vvp", work / "sim.vvp")
                return 0
            if status != 0xC0000005:
                return status
    return status


def verilate(work, sources, defines, parameters, env, waves):
    native = shutil.which("verilator_bin", path=env["PATH"])
    if not native or not shutil.which("g++", path=env["PATH"]):
        return None
    support = Path(env.get("VERILATOR_ROOT", Path(native).parent.parent / "share/verilator"))
    include = support / "include"
    if not (include / "verilated_timing.cpp").is_file():
        return None
    env = env | {"VERILATOR_ROOT": str(support)}
    generated = work / "obj_dir"
    status, _ = run(work / "verilator.log",
                    [native, "--cc", "--main", "--timing", "--top-module", "tb",
                     "--Mdir", generated, "-Wno-fatal",
                     *(["--trace-vcd"] if waves else []), *defines, *parameters, *sources],
                    work, env)
    if status:
        return []
    cpp = sorted(generated.glob("*.cpp"))
    runtime = [include / f"verilated{name}.cpp" for name in ("", "_timing", "_threads")]
    if waves:
        runtime.append(include / "verilated_vcd_c.cpp")
    binary = work / ("sim.exe" if os.name == "nt" else "sim")
    status, _ = run(work / "cxx.log", ["g++", "-std=c++20", "-O0", "-pthread",
                    "-DVL_TIME_CONTEXT", "-DVM_TIMING=1", f"-DVM_TRACE={int(waves)}",
                    f"-DVM_TRACE_VCD={int(waves)}", "-I", include, "-I", include / "vltstd",
                    "-I", generated, "-o", binary, *cpp, *runtime], work, env, timeout=160)
    return [] if status else [binary]


def simulate(work, sources, defines, parameters, env, waves, simulator):
    if simulator != "verilator":
        status = compile_vvp(work, [*defines, *(f"-Ptb.{p}" for p in parameters), *sources], env)
        if not status:
            return run(work / "sim.log", ["vvp", "sim.vvp", *(["+wave"] if waves else [])],
                       work, env)
        if simulator == "iverilog" or status != 0xC0000005:
            return status, (work / "compile.log").read_text(encoding="utf-8")
    command = verilate(work, sources, defines, [f"-G{p}" for p in parameters], env, waves)
    if not command:
        logs = [work / name for name in ("verilator.log", "cxx.log", "compile.log")]
        return 1, next((log.read_text(encoding="utf-8") for log in reversed(logs[:2]) if log.exists()),
                       "Native Verilator, its runtime headers, and g++ are required for this fallback.")
    return run(work / "sim.log", [*command, *(["+wave"] if waves else [])], work, env)


def legacy_job(variant, test, output, env, waves, simulator):
    directory = ROOT / variant
    work = output / variant / test
    work.mkdir(parents=True, exist_ok=True)
    files = rtl_files(directory)
    if test == "legacy_corner":
        files.append(ROOT / "scripts/legacy_corner.sv")
        define = ["-DMRV_LEGACY_MULTI"] if variant == "multi_cycle" else []
        expected = "LEGACY CORNER PASS"
    else:
        source = directory / "sim/tests" / test
        shutil.copyfile(source / "imem.hex", work / "imem.hex")
        files += sorted((directory / "sim/lib").glob("*.sv")) + [source / "tb.sv"]
        define = ["-DVERILATOR"]  # Select the historical benches' portable VCD path.
        expected = "ALL TESTS PASSED!"
    status, result = simulate(work, files, define, [], env, waves, simulator)
    (work / "sim.log").write_text(result, encoding="utf-8")
    passed = status == 0 and expected in result and "FAIL" not in result
    return f"{variant}/{test}", passed, work / "sim.log"


def new_profile(schedule, via_biu, macro, output, env, waves, simulator):
    directory = ROOT / "configurable_cpu"
    label = f"S{schedule}-B{via_biu}-R{macro}"
    work = output / directory.name / label
    work.mkdir(parents=True, exist_ok=True)
    files = rtl_files(directory) + [directory / "sim/mrv_rom_model.sv", directory / "sim/tb.sv"]
    parameters = [f"SCHEDULE={schedule}", f"VIA_BIU={via_biu}", f"ROM_SYNC={macro}"]
    status, result = simulate(work, files, [], parameters, env, waves, simulator)
    (work / "sim.log").write_text(result, encoding="utf-8")
    return label, status == 0 and "HDS PASS" in result, work / "sim.log"


def m2_boot_rom_job(output, env, waves, simulator):
    directory = ROOT / "configurable_cpu"
    label = "m2-boot-rom"
    fixture = directory / "sim/tests/m2_boot_rom"
    work = output / directory.name / label
    work.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(fixture / "imem.hex", work / "imem.hex")
    files = rtl_files(directory) + [directory / "sim/mrv_rom_model.sv", fixture / "tb.sv"]
    status, result = simulate(work, files, [], [], env, waves, simulator)
    log = work / "sim.log"
    log.write_text(result, encoding="utf-8")
    return label, status == 0 and "M2 BOOT ROM PASS" in result, log


def illegal_profile(label, parameters, output, env, diagnostics=(
        "m_mrv_cpu_invalid_schedule", "MRV-CPU: ROM macro requires multi-cycle")):
    directory = ROOT / "configurable_cpu"
    work = output / directory.name / label
    work.mkdir(parents=True, exist_ok=True)
    status, result = run(work / "elaboration.log",
                         ["slang", "--top", TOP, *parameters, *rtl_files(directory)], work, env)
    passed = status == 1 and any(diagnostic in result for diagnostic in diagnostics)
    return label, passed, work / "elaboration.log"


def execute(options, output, env):
    jobs = {}
    if options.suite != "hds":
        jobs.update({f"{variant}/{test}": (legacy_job, (variant, test, output, env, options.waves,
                                                        options.simulator))
                     for variant in ("single_cycle", "multi_cycle") for test in LEGACY_TESTS})
    if options.suite != "legacy":
        jobs.update({f"S{schedule}-B{via_biu}-R{macro}":
                     (new_profile, (schedule, via_biu, macro, output, env, options.waves,
                                    options.simulator))
                     for schedule in (1, 2, 3, 4) for via_biu in (0, 1) for macro in (0, 1)
                     if schedule != 1 or macro == 0})
        jobs["m2-boot-rom"] = (m2_boot_rom_job, (output, env, options.waves, options.simulator))
        for via_biu in (0, 1):
            label = f"illegal-S1-B{via_biu}-R1"
            jobs[label] = (illegal_profile, (label, ["-GPARA_ROM_SYNC=1",
                            f"-GPARA_FETCH_VIA_BIU={via_biu}"], output, env))
        for schedule in (1, 5):
            label = f"illegal-M{schedule}"
            jobs[label] = (illegal_profile, (label, ["-GPARA_MULTI_CYCLE=1",
                            f"-GPARA_MULTI_CYCLES={schedule}"], output, env))
        for label, parameters in (
            ("illegal-trap-below-rom", ["-GPARA_ROM_BASE=4096", "-GPARA_ROM_BYTES=4096"]),
            ("illegal-trap-at-rom-end", ["-GPARA_ROM_BYTES=1024",
                                         "-GPARA_RESET_VECTOR=256", "-GPARA_INT_VECTOR=1024"]),
        ):
            jobs[label] = (illegal_profile, (label, parameters, output, env,
                                            ("m_mrv_cpu_invalid_address_map",)))
    unknown = set(options.only) - jobs.keys()
    if unknown:
        raise SystemExit(f"Unknown regression labels: {', '.join(sorted(unknown))}")
    selected = [jobs[label] for label in options.only] if options.only else list(jobs.values())
    if options.jobs == 1:
        results = [job(*arguments) for job, arguments in selected]
    else:
        with ThreadPoolExecutor(max_workers=options.jobs) as pool:
            results = list(pool.map(lambda item: item[0](*item[1]), selected))
    for label, passed, log in results:
        print(f"{'PASS' if passed else 'FAIL'} {label}")
        if not passed:
            print(log.read_text(encoding="utf-8")[-3000:])
    failed = sum(not item[1] for item in results)
    print(f"{len(results) - failed}/{len(results)} runs passed")
    return bool(failed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", choices=["all", "legacy", "hds"], default="all")
    parser.add_argument("--tool-bin", type=Path)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--jobs", type=int, default=1)
    parser.add_argument("--only", action="append", default=[], metavar="LABEL")
    parser.add_argument("--simulator", choices=["auto", "iverilog", "verilator"], default="auto")
    parser.add_argument("--waves", action="store_true")
    options = parser.parse_args()
    suite = Path.home() / "Tools/oss-cad-suite/bin"
    env = tool_env(options.tool_bin or (suite if suite.is_dir() else None))
    required = (["verilator_bin", "g++"] if options.simulator == "verilator" else
                ["iverilog", "vvp"])
    if options.suite != "legacy":
        required.append("slang")
    for tool in required:
        if not shutil.which(tool, path=env["PATH"]):
            parser.error(f"{tool} is missing; use --tool-bin or PATH")
    if options.out:
        return execute(options, options.out.resolve(), env)
    with TemporaryDirectory(prefix="mrv-regression-") as work:
        return execute(options, Path(work), env)


if __name__ == "__main__":
    raise SystemExit(main())
