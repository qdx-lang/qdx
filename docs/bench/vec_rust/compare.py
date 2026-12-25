import os
import re
import subprocess
import tempfile
import time

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, "..", "..", ".."))
work = tempfile.mkdtemp()
lengths = [2, 10, 100, 1000]
rust_flags = ["-C", "opt-level=3", "-C", "target-cpu=x86-64-v3", "-C", "codegen-units=1"]
narrow_flags = ["-C", "no-vectorize-loops", "-C", "no-vectorize-slp"]


def built(name, command):
    path = os.path.join(work, name)
    subprocess.run(command + ["-o", path], check=True, cwd=root)
    return path


def fastest(program, operation, length, repeats):
    times = []
    for _ in range(5):
        started = time.perf_counter()
        subprocess.run([program, operation, str(length), str(repeats)], check=True, capture_output=True)
        times.append(time.perf_counter() - started)
    return min(times)


def nanoseconds(program, operation, length):
    repeats = 3_000_000 // (length + 4)
    if "text" in operation or "sort" in operation:
        repeats = repeats // 4
    spent = fastest(program, operation, length, repeats) - fastest(program, "none", length, repeats)
    return spent / repeats * 1e9


programs = {
    "qdx": built("qdx", ["bootstrap/qdx", "build", "docs/bench/vec_rust"]),
    "Rust": built("rust", ["rustc", os.path.join(here, "main.rs")] + rust_flags),
    "Rust, one at a time": built("narrow", ["rustc", os.path.join(here, "main.rs")] + rust_flags + narrow_flags),
}
with open(os.path.join(here, "main.qdx")) as source:
    operations = [name for name in re.findall(r'op == "([^"]+)"', source.read()) if name != "none"]
os.sched_setaffinity(0, {max(os.sched_getaffinity(0))})
print("| ns for each `Vec` | " + " | ".join(f"{n:,} items, {p}" for n in lengths for p in programs) + " |")
print("| --- |" + " ---: |" * len(lengths) * len(programs))
for operation in operations:
    row = [nanoseconds(program, operation, length) for length in lengths for program in programs.values()]
    print(f"| {operation} | " + " | ".join(f"{value:,.1f}" for value in row) + " |", flush=True)
