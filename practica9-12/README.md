# Practices 9, 10, 11 & 12: Relational Calculus, Views, Portability, Analytical SQL, Indexing, Triggers, and Stored Procedures

![CI Practices 9-12 PostgreSQL Verification](https://github.com/ZoulessAG/practica1-bd/actions/workflows/ci-practica9-12.yml/badge.svg)

Run the entire database rebuild, all 27 domain SQL queries, and the automated trigger/procedure verification suites from a clean machine with a single command:

```bash
cd practica9-12
docker compose up --build
```

*(To stop automatically with the runner's exit code in CI/terminal evaluations: `docker compose up --build --abort-on-container-exit --exit-code-from runner`).*

---

## 1. What the Single Command Executes

Without any manual prompt or user input, `docker compose up --build` performs the following sequence:

1. **PostgreSQL 15 Service (`citasmed-p912-db`)**:
   - Starts an isolated `postgres:15-alpine` instance mapped to host port `5434` (preserving `practica6-8/compose.yaml` untouched on port `5433`) with timezone `America/Mexico_City`.
   - Passes the `pg_isready` healthcheck before launching the runner.
2. **Automated Verification Runner (`citasmed-p912-runner`)**:
   - **Step 1 — Idempotent Double Rebuild ([`reconstruir.sh`](./reconstruir.sh)):** Runs `DROP DATABASE` + `CREATE DATABASE`, applies base DDL (`01-esquema.sql`), Practice 4–8 migrations (`001`–`003`), loads the 1,130 seed rows (`02-datos.sql`), applies all Practice 9–12 numbered migrations (`004-vistas.sql` through `008-procedimientos-y-permisos.sql`), and executes a second consecutive rebuild reporting exact row counts across all 12 tables.
   - **Step 2 — Part 3 SQL Query Suite ([`consultas/`](./consultas/)):** Executes all **27 domain SQL queries** in numerical order, printing each clinical question and the formatted tabular output returned by PostgreSQL.
   - **Step 3 — Part 2 & Part 4 Automated Test Suites ([`pruebas/`](./pruebas/)):** Verifies view reporting, `rol_consulta` PII isolation, updatable view `WITH LOCAL CHECK OPTION`, atomic batch archiving (`220 = 196 + 24`), `BEFORE`/`AFTER`/derived-column triggers, `PL/pgSQL` stored procedures (both accepted and rejected calls), and `SECURITY DEFINER` encapsulation for `rol_app`. Any assertion failure exits immediately with a non-zero exit code.

---

## 2. Team & Project Information

* **Institution:** Instituto Politécnico Nacional — Escuela Superior de Cómputo (ESCOM)
* **Course:** Database Systems (*Bases de Datos*, Plan 2020 — Group `3CV2`, Semester `2027-1`)
* **Own Domain Project (OLTP):** *CitasMed* — Clinical Laboratory & Medical Appointments Management System (`citas_medicas_p4`)
* **Assigned Project (OLAP):** Mexican Seismic Data Warehouse & Sequence Observatory (`sismos_p4_5` / *Manuscript R3*, `Seismic_Data_Geosciences`)

| Team Member | Student ID | GitHub Handle | Individual Report |
| :--- | :--- | :--- | :--- |
| Ian Andrew Aguilar García | `2026630300` | `ZoulessAG` | [`integrantes/Ian Andrew Aguilar Garcia - 'ZoulessAG'/README.md`](./integrantes/Ian%20Andrew%20Aguilar%20Garcia%20-%20'ZoulessAG'/README.md) |
| Joel Sánchez Palma | `2026630122` | `alcatel04` | [`integrantes/Joel Sanchez Palma - 'alcatel04'/README.md`](./integrantes/Joel%20Sanchez%20Palma%20-%20'alcatel04'/README.md) |
| Alondra Quintanar Sánchez | `2026630237` | `AlooXoX` | [`integrantes/Alondra Quintanar Sanchez - 'AlooXoX'/README.md`](./integrantes/Alondra%20Quintanar%20Sanchez%20-%20'AlooXoX'/README.md) |
| Kevin Edú Vega Treviño | `2026630108` | `ElSlowee` | [`integrantes/Kevin Edú Vega Treviño - 'ElSlowee'/README.md`](./integrantes/Kevin%20Ed%C3%BA%20Vega%20Trevi%C3%B1o%20-%20'ElSlowee'/README.md) |

---

## 3. Repository Deliverables Map

```text
practica9-12/
├── compose.yaml                                # Single-command Docker Compose orchestration
├── .env.example                                # Safe test credentials template (no real secrets)
├── README.md                                   # Main documentation (English)
├── reconstruir.sh                              # Exercise 2.1: Idempotent full DB rebuild script
├── calculo.md                                  # Part 1: 5 TRC queries + RelaX TRC + 1 DRC + 3-language division
├── portabilidad.md                             # Part 2: Double rebuild, 3 views, MariaDB 11.8 port, batch DML
├── consultas.md                                # Part 3: 27 CitasMed SQL queries + 3 Seismic OLAP window queries
├── rendimiento.md                              # Exercise 3.3: 150,000-row B-Tree index benchmark (44.70x speedup)
├── disparadores.md                             # Exercise 4.2: BEFORE, AFTER audit, and derived-column triggers
├── procedimientos.md                           # Exercises 4.3 & 4.4: PL/pgSQL procedures & SECURITY DEFINER matrix
├── cuestionario-21-40.sql                      # Scope note on Practice 5.1 (graded via landing page in 3CV2)
├── migraciones/                                # Numbered schema migrations
│   ├── 004-vistas.sql                          # Reporting, security, and updatable views
│   ├── 005-archivo-historico.sql               # Historical archive table & order status column
│   ├── 006-indices.sql                         # Secondary composite B-Tree indexes
│   ├── 007-disparadores.sql                    # Business-rule, audit-log, and derived-counter triggers
│   └── 008-procedimientos-y-permisos.sql       # Stored procedures & SECURITY DEFINER privilege revocation
├── portabilidad/                               # Exercise 2.3 second DBMS artifacts (MariaDB 11.8)
│   ├── esquema-mariadb.sql                     # Full 10-table CitasMed schema ported to MariaDB/InnoDB
│   └── consultas-mariadb.sql                   # 5 cross-engine queries + '||' logical-OR silent trap proof
├── consultas/                                  # 27 standalone SQL query files executed by the runner
│   ├── 01-proyeccion.sql ... 27-analitica-ventana-acumulado.sql
├── consultas-sismos/                           # Exercise 3.4 analytical queries on sismos_p4_5
│   └── sismos-analiticas.sql
├── pruebas/                                    # Automated assertion suites (non-zero exit on failure)
│   ├── 01-vistas-y-lote.sql                    # Views, rol_consulta denial, CHECK OPTION, batch archiving
│   ├── 02-rendimiento-150k.sql                 # Reproducible 150,000-row EXPLAIN ANALYZE benchmark
│   └── 03-disparadores-y-procedimientos.sql    # Triggers, stored procedures, and rol_app SECURITY DEFINER tests
├── evidencias/
│   └── relax-trc/                              # Verified RelaX TRC screenshots (trc-01.png .. trc-06-division.png)
└── integrantes/                                # Individual signed reports per student
```

---

## 4. Test Credentials & Continuity Notes

* All container credentials are isolated test values defined in [`.env.example`](./.env.example) (never real or production secrets).
* **Continuity with Practices 6–8:** `practica6-8/compose.yaml` remains 100% functional on host port `5433`, while `practica9-12/compose.yaml` uses its own volume (`pgdata_p912`) and host port `5434`.
* **Scope Note on Practice 5.1 (`universidad_avanzada`):** In group `3CV2`, Practice 5.1 was evaluated via static landing page deployment; consequently, derived-column trigger verification and multi-operation consistency proofs were implemented directly on *CitasMed* (`cita.total_resultados_emitidos`).

---

## 5. Generative AI Usage Declaration

In accordance with ESCOM-IPN academic integrity guidelines, generative AI tools (Google DeepMind Antigravity) were used as engineering assistance for:
- Formatting formal Tuple and Domain Relational Calculus expressions in KaTeX-compatible LaTeX.
- Verifying cross-engine DDL/SQL syntax differences between PostgreSQL 15 (`PL/pgSQL`) and MariaDB 11.8 (`SQL/PSM` / InnoDB `ERROR 1901`).
- Structuring automated Python/PostgreSQL assertion runners and the GitHub Actions CI workflow (`.github/workflows/ci-practica9-12.yml`).

All clinical domain rules, database queries, execution plans, and empirical outputs reported in this repository come directly from live executions on the team's PostgreSQL 15 and MariaDB 11.8 instances.
