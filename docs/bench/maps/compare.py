import os
import subprocess
import sys
import tempfile
import time

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, "..", "..", ".."))
work = tempfile.mkdtemp()
kinds = [
    ("qdx `Map`", "qdx", "map"),
    ("`HashMap`", "rust", "std"),
    ("`HashMap`, our hash", "rust", "same hash"),
    ("Go `map`", "go", "go"),
    ("Chez hashtable", "chez", "chez"),
    ("our `Map` in Rust", "rust", "plain"),
    ("tagged", "rust", "tagged"),
    ("grouped", "rust", "grouped"),
    ("grouped, narrow", "rust", "narrow"),
    ("grouped, apart", "rust", "apart"),
    ("qdx `OrderedMap`", "qdx", "ordered"),
    ("our `OrderedMap` in Rust", "rust", "tree"),
    ("`BTreeMap`", "rust", "btree"),
    ("shared B-tree", "rust", "shared btree"),
]
operations = ["find", "miss", "build", "build and remove", "walk", "change a copy"]
lengths = [int(n) for n in sys.argv[2].split(",")] if len(sys.argv) > 2 else [8, 100, 1000, 10000, 100000]
keys = sys.argv[1].split(",") if len(sys.argv) > 1 else ["number", "text"]
long_enough = 0.03
if len(sys.argv) > 3:
    kinds = [kind for kind in kinds if kind[2] in sys.argv[3].split(",")]


def built(name, command):
    path = os.path.join(work, name)
    subprocess.run(command + ["-o", path], check=True, cwd=root)
    return path


programs = {
    "qdx": built("qdx", ["bootstrap/qdx", "build", "docs/bench/maps"]),
    "rust": built("rust", ["rustc", "--edition", "2021", os.path.join(here, "main.rs"), "-C", "opt-level=3", "-C", "target-cpu=x86-64-v3", "-C", "codegen-units=1"]),
    "go": os.path.join(work, "go"),
    "chez": os.path.join(work, "chez.so"),
}
subprocess.run(["go", "build", "-o", programs["go"], os.path.join(here, "main.go")], check=True, env={**os.environ, "GOAMD64": "v3"})
compiling = f'(optimize-level 3) (compile-program "{os.path.join(here, "main.ss")}" "{programs["chez"]}")'
subprocess.run(["scheme", "-q"], input=compiling, text=True, check=True, stdout=subprocess.DEVNULL)


def seconds(program, kind, key, operation, length, repeats, tries):
    command = ["scheme", "--program", programs[program]] if program == "chez" else [programs[program]]
    times = []
    for _ in range(tries):
        started = time.perf_counter()
        subprocess.run(command + [kind, key, operation, str(length), str(repeats)], check=True, capture_output=True)
        times.append(time.perf_counter() - started)
    return min(times)


def nanoseconds(program, kind, key, operation, length):
    start = seconds(program, kind, key, "none", length, 1, 3)
    repeats = max(1, 200_000 // length)
    spent = seconds(program, kind, key, operation, length, repeats, 1) - start
    while spent < long_enough:
        repeats = int(repeats * min(20, max(2, long_enough * 1.3 / max(spent, 1e-4))))
        spent = seconds(program, kind, key, operation, length, repeats, 1) - start
    spent = min(spent, seconds(program, kind, key, operation, length, repeats, 2) - start)
    return spent / repeats * 1e9 / (1 if operation == "change a copy" else length)


os.sched_setaffinity(0, {max(os.sched_getaffinity(0))})
for key in keys:
    for operation in operations:
        print(f"\n**{operation}, {key} keys**, ns for each " + ("change" if operation == "change a copy" else "key") + "\n")
        print("| | " + " | ".join(f"{n:,}" for n in lengths) + " |")
        print("| --- |" + " ---: |" * len(lengths))
        for name, program, kind in kinds:
            if kind in ["ordered", "tree", "shared btree"] and operation == "build and remove":
                continue
            row = [nanoseconds(program, kind, key, operation, n) for n in lengths]
            print(f"| {name} | " + " | ".join(f"{v:,.1f}" for v in row) + " |", flush=True)
