#!/bin/sh
# ==============================================================================
# Prácticas 9–12 — Ejercicio 2.1: Reconstrucción completa e idempotente desde cero
# Ejecuta DROP DATABASE + CREATE DATABASE + esquema base + migraciones en orden
# + carga de datos semilla + reporte de conteos por tabla.
# ==============================================================================
set -eu

PGHOST="${PGHOST:-localhost}"
PGPORT="${PGPORT:-5432}"
PGUSER="${PGUSER:-admin_lab}"
PGPASSWORD="${PGPASSWORD:-password123}"
TARGET_DB="${TARGET_DB:-citas_medicas_p9_12}"
APP_PASS="${APP_PASS:-app_p912_pass}"
CONSULTA_PASS="${CONSULTA_PASS:-consulta_p912_pass}"
ADMIN_PASS="${ADMIN_PASS:-admin_p912_pass}"
export PGPASSWORD

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"

echo "========================================================================"
echo " [2.1] RECONSTRUCCION COMPLETA DE BASE DE DATOS: ${TARGET_DB}"
echo "========================================================================"

echo "-> [1/5] DROP DATABASE y CREATE DATABASE (${TARGET_DB})..."
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d postgres -v ON_ERROR_STOP=1 <<SQL
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = '${TARGET_DB}' AND pid <> pg_backend_pid();
DROP DATABASE IF EXISTS ${TARGET_DB};
CREATE DATABASE ${TARGET_DB};
ALTER DATABASE ${TARGET_DB} SET timezone TO 'America/Mexico_City';
SQL

echo "-> [2/5] Aplicando esquema base (01-esquema.sql) y migraciones P4 (001, 002)..."
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 -q \
    -f "$REPO_ROOT/practica6-8/init-db/01-esquema.sql"
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 -q \
    -f "$REPO_ROOT/practica4/migraciones/001-dominios.sql"
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 -q \
    -v app_pass="$APP_PASS" -v consulta_pass="$CONSULTA_PASS" -v admin_pass="$ADMIN_PASS" \
    -f "$REPO_ROOT/practica4/migraciones/002-permisos.sql"

echo "-> [3/5] Cargando datos semilla oficiales (02-datos.sql) y migración 003..."
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 -q \
    -f "$REPO_ROOT/practica6-8/init-db/02-datos.sql"
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 -q \
    -f "$REPO_ROOT/practica6-8/init-db/03-normalizacion.sql"

echo "-> [4/5] Aplicando migraciones numeradas de Prácticas 9–12 en orden..."
for mig in "$SCRIPT_DIR"/migraciones/*.sql; do
    if [ -f "$mig" ]; then
        echo "   • Ejecutando $(basename "$mig")"
        psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 -q -f "$mig"
    fi
done

echo "-> [5/5] Conteo verificado de renglones por tabla:"
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$TARGET_DB" -v ON_ERROR_STOP=1 <<'SQL'
SELECT tabla, renglones
FROM (
    SELECT 1 AS ord, 'paciente' AS tabla, COUNT(*) AS renglones FROM paciente
    UNION ALL SELECT 2, 'paciente_telefono', COUNT(*) FROM paciente_telefono
    UNION ALL SELECT 3, 'orden_medica', COUNT(*) FROM orden_medica
    UNION ALL SELECT 4, 'cita', COUNT(*) FROM cita
    UNION ALL SELECT 5, 'estudio', COUNT(*) FROM estudio
    UNION ALL SELECT 6, 'prueba_sangre', COUNT(*) FROM prueba_sangre
    UNION ALL SELECT 7, 'prueba_orina', COUNT(*) FROM prueba_orina
    UNION ALL SELECT 8, 'prueba_fecal', COUNT(*) FROM prueba_fecal
    UNION ALL SELECT 9, 'orden_estudio', COUNT(*) FROM orden_estudio
    UNION ALL SELECT 10, 'resultado', COUNT(*) FROM resultado
    UNION ALL SELECT 11, 'cita_historico_archivo', COUNT(*) FROM cita_historico_archivo
    UNION ALL SELECT 12, 'bitacora_auditoria_resultados', COUNT(*) FROM bitacora_auditoria_resultados
) t
ORDER BY ord;
SQL

echo "[OK] Base ${TARGET_DB} reconstruida sin errores."
