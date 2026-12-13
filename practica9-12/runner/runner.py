#!/usr/bin/env python3
"""
Automated Single-Command Verification Suite — Practices 9, 10, 11 & 12
1. Rebuilds the database from scratch twice consecutively (Exercise 2.1: views, indexes, triggers, procedures).
2. Executes all 27 Part 3 SQL queries in order, printing the domain question and result.
3. Executes all Part 2 & Part 4 automated test suites, exiting with non-zero code on any failure.
4. Finishes autonomously with zero user prompts.
"""

import glob
import os
import re
import subprocess
import sys

def run_checked(cmd, env, label):
    proc = subprocess.run(cmd, env=env, capture_output=True, text=True, encoding="utf-8")
    if proc.returncode != 0:
        print(f"\n[FAIL] {label} exited with code {proc.returncode}", file=sys.stderr)
        if proc.stdout:
            print(proc.stdout, file=sys.stderr)
        if proc.stderr:
            print(proc.stderr, file=sys.stderr)
        sys.exit(proc.returncode)
    return proc

def parse_query_header(sql_path):
    cat = "Consulta SQL"
    question = ""
    with open(sql_path, encoding="utf-8") as f:
        for line in f:
            s = line.strip()
            if s.startswith("-- Pregunta:"):
                question = s.replace("-- Pregunta:", "").strip()
            elif s.startswith("--"):
                cat = s[2:].strip()
            else:
                break
    return cat, question

def main():
    repo_root = os.getenv("REPO_ROOT", "/repo")
    p912_dir = os.path.join(repo_root, "practica9-12")

    pghost = os.getenv("PGHOST", "localhost")
    pgport = os.getenv("PGPORT", "5432")
    pguser = os.getenv("PGUSER", "admin_lab")
    pgpass = os.getenv("PGPASSWORD", "laboratorio_p912_test_pass")
    target_db = os.getenv("TARGET_DB", "citas_medicas_p4")

    env = os.environ.copy()
    env["PGHOST"] = pghost
    env["PGPORT"] = str(pgport)
    env["PGUSER"] = pguser
    env["PGPASSWORD"] = pgpass
    env["TARGET_DB"] = target_db

    rebuild_script = os.path.join(p912_dir, "reconstruir.sh")

    print("========================================================================")
    print(" STEP 1/3: IDEMPOTENT FULL DATABASE REBUILD (2 CONSECUTIVE RUNS)")
    print("========================================================================")
    run_checked(["sh", rebuild_script], env, "Rebuild Run #1")
    res_run2 = run_checked(["sh", rebuild_script], env, "Rebuild Run #2")
    print(res_run2.stdout.strip())

    print("\n========================================================================")
    print(" STEP 2/3: SEQUENTIAL EXECUTION OF PART 3 DOMAIN QUERIES (27 QUERIES)")
    print("========================================================================")
    sql_files = sorted(glob.glob(os.path.join(p912_dir, "consultas", "*.sql")))
    if len(sql_files) < 27:
        print(f"[FAIL] Expected at least 27 SQL queries in consultas/, found {len(sql_files)}", file=sys.stderr)
        sys.exit(1)

    for idx, sql_path in enumerate(sql_files, 1):
        fname = os.path.basename(sql_path)
        cat, question = parse_query_header(sql_path)
        print(f"\n------------------------------------------------------------------------")
        print(f" [QUERY {idx:02d}/{len(sql_files)}] {fname} — {cat}")
        print(f" QUESTION: {question}")
        print(f"------------------------------------------------------------------------")
        res = run_checked(
            ["psql", "-h", pghost, "-p", str(pgport), "-U", pguser, "-d", target_db, "-v", "ON_ERROR_STOP=1", "-f", sql_path],
            env,
            f"Query {fname}"
        )
        lines = res.stdout.strip().splitlines()
        if len(lines) > 22:
            print("\n".join(lines[:16]))
            print(f" ... [{len(lines) - 17} intermediate rows omitted in console] ...")
            print(lines[-1])
        else:
            print(res.stdout.strip())

    print("\n========================================================================")
    print(" STEP 3/3: AUTOMATED VERIFICATION SUITES (VIEWS, BATCH, TRIGGERS, PROCS)")
    print("========================================================================")
    test_suites = [
        os.path.join(p912_dir, "pruebas", "01-vistas-y-lote.sql"),
        os.path.join(p912_dir, "pruebas", "03-disparadores-y-procedimientos.sql"),
    ]
    for suite_path in test_suites:
        sname = os.path.basename(suite_path)
        print(f"\n-> Executing test suite: {sname}")
        res = run_checked(
            ["psql", "-h", pghost, "-p", str(pgport), "-U", pguser, "-d", target_db, "-v", "ON_ERROR_STOP=1", "-f", suite_path],
            env,
            f"Test suite {sname}"
        )
        print(res.stdout.strip())
        if res.stderr:
            for line in res.stderr.strip().splitlines():
                if "NOTICE:" in line:
                    print("  ", line)

    print("\n========================================================================")
    print(" [SUCCESS] ALL REBUILDS, 27 QUERIES, AND PART 4 TESTS PASSED CLEANLY!")
    print("========================================================================")

if __name__ == "__main__":
    main()
