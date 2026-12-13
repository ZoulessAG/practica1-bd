-- ==============================================================================
-- Prácticas 9–12 — Ejercicio 3.3: Experimento de Rendimiento (>= 100,000 filas)
-- Tabla de dominio: bitacora_lectura_equipo (150,000 lecturas de analizadores)
-- ==============================================================================

\timing on

DROP TABLE IF EXISTS bitacora_lectura_equipo CASCADE;

CREATE TABLE bitacora_lectura_equipo (
    id_lectura BIGSERIAL PRIMARY KEY,
    nss_paciente VARCHAR(15) NOT NULL,
    id_estudio INT NOT NULL,
    codigo_analizador VARCHAR(20) NOT NULL,
    fecha_lectura TIMESTAMP WITH TIME ZONE NOT NULL,
    valor_numerico NUMERIC(10,2) NOT NULL,
    alerta_calibracion BOOLEAN NOT NULL DEFAULT FALSE
);

\echo '=== 1) TIEMPO DE INSERT MASIVO DE 150,000 FILAS SIN INDICE SECUNDARIO ==='
EXPLAIN ANALYZE
INSERT INTO bitacora_lectura_equipo (
    nss_paciente, id_estudio, codigo_analizador, fecha_lectura, valor_numerico, alerta_calibracion
)
SELECT
    '1100' || LPAD(((g % 5000) + 1)::TEXT, 7, '0') AS nss_paciente,
    ((g % 15) + 1) AS id_estudio,
    'EQ-LAB-' || LPAD(((g % 8) + 1)::TEXT, 2, '0') AS codigo_analizador,
    TIMESTAMPTZ '2025-01-01 06:00:00-06' + ((g % 525600) || ' minutes')::INTERVAL AS fecha_lectura,
    ROUND((70.0 + ((g * 17) % 18000) / 100.0)::NUMERIC, 2) AS valor_numerico,
    (g % 47 = 0) AS alerta_calibracion
FROM generate_series(1, 150000) AS g;

ANALYZE bitacora_lectura_equipo;

SELECT COUNT(*) AS total_filas_generadas,
       pg_size_pretty(pg_table_size('bitacora_lectura_equipo')) AS tamano_tabla
FROM bitacora_lectura_equipo;

\echo '=== 2) EXPLAIN ANALYZE ANTES DEL INDICE (Seq Scan / Parallel Seq Scan) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_lectura, nss_paciente, id_estudio, codigo_analizador, fecha_lectura, valor_numerico
FROM bitacora_lectura_equipo
WHERE nss_paciente = '11000000042'
  AND fecha_lectura >= TIMESTAMPTZ '2025-01-10 00:00:00-06'
ORDER BY fecha_lectura DESC;

\echo '=== 3) CREACION DEL INDICE COMPUESTO Y ACTUALIZACION DE ESTADISTICAS ==='
CREATE INDEX idx_bitacora_nss_fecha
    ON bitacora_lectura_equipo (nss_paciente, fecha_lectura DESC);

ANALYZE bitacora_lectura_equipo;

\echo '=== 4) EXPLAIN ANALYZE DESPUES DEL INDICE (Index Scan / Bitmap Index Scan) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_lectura, nss_paciente, id_estudio, codigo_analizador, fecha_lectura, valor_numerico
FROM bitacora_lectura_equipo
WHERE nss_paciente = '11000000042'
  AND fecha_lectura >= TIMESTAMPTZ '2025-01-10 00:00:00-06'
ORDER BY fecha_lectura DESC;

\echo '=== 5) CONSULTA QUE NO APROVECHA EL INDICE (expresion no SARGable con funcion RIGHT) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_lectura, nss_paciente, valor_numerico
FROM bitacora_lectura_equipo
WHERE RIGHT(nss_paciente, 4) = '0042';

\echo '=== 6) COSTO EN DISCO DEL INDICE Y TIEMPO DE INSERT MASIVO CON EL INDICE ACTIVO ==='
SELECT pg_size_pretty(pg_table_size('bitacora_lectura_equipo')) AS tamano_tabla_datos,
       pg_size_pretty(pg_relation_size('bitacora_lectura_equipo_pkey')) AS tamano_indice_pk,
       pg_size_pretty(pg_relation_size('idx_bitacora_nss_fecha')) AS tamano_indice_nuevo,
       pg_size_pretty(pg_total_relation_size('bitacora_lectura_equipo')) AS tamano_total_con_indices;

TRUNCATE TABLE bitacora_lectura_equipo RESTART IDENTITY;

-- Ahora con idx_bitacora_nss_fecha ya creado, medimos el mismo INSERT de 150,000 filas:
EXPLAIN ANALYZE
INSERT INTO bitacora_lectura_equipo (
    nss_paciente, id_estudio, codigo_analizador, fecha_lectura, valor_numerico, alerta_calibracion
)
SELECT
    '1100' || LPAD(((g % 5000) + 1)::TEXT, 7, '0') AS nss_paciente,
    ((g % 15) + 1) AS id_estudio,
    'EQ-LAB-' || LPAD(((g % 8) + 1)::TEXT, 2, '0') AS codigo_analizador,
    TIMESTAMPTZ '2025-01-01 06:00:00-06' + ((g % 525600) || ' minutes')::INTERVAL AS fecha_lectura,
    ROUND((70.0 + ((g * 17) % 18000) / 100.0)::NUMERIC, 2) AS valor_numerico,
    (g % 47 = 0) AS alerta_calibracion
FROM generate_series(1, 150000) AS g;

DROP TABLE bitacora_lectura_equipo CASCADE;
