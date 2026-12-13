-- ==============================================================================
-- Prácticas 9–12 — Ejercicio 3.4: Tres Consultas Analíticas sobre el Almacén
-- Asignado de Sismos (sismos_p4_5) comparadas con el Manuscrito R3 y Tablero
-- ==============================================================================

\echo '=== SISMOS 1: Serie anual 2016-2025 (M >= 3.5) con acumulado y variacion interanual (Ventana SUM OVER + LAG OVER) ==='
WITH sismos_anuales AS (
    SELECT t.anio,
           COUNT(*) AS eventos_m35,
           ROUND(AVG(s.magnitud)::NUMERIC, 2) AS mag_promedio,
           MAX(s.magnitud) AS mag_maxima
    FROM dim_sismos s
    JOIN dim_tiempo t ON s.id_sismo = t.id_tiempo
    WHERE t.anio BETWEEN 2016 AND 2025
      AND s.magnitud >= 3.5
    GROUP BY t.anio
)
SELECT anio,
       eventos_m35,
       LAG(eventos_m35) OVER (ORDER BY anio) AS anio_previo,
       eventos_m35 - COALESCE(LAG(eventos_m35) OVER (ORDER BY anio), eventos_m35) AS variacion_anual,
       SUM(eventos_m35) OVER (ORDER BY anio ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS acumulado_2016_2025,
       mag_promedio,
       mag_maxima
FROM sismos_anuales
ORDER BY anio ASC;

\echo '=== SISMOS 2: Top 10 entidades por eventos imputados, impacto economico y participacion nacional (DENSE_RANK + SUM OVER) ==='
WITH impacto_estatal AS (
    SELECT z.nom_ent AS entidad_federativa,
           z.pobtot AS poblacion_censo,
           COUNT(*) AS eventos_con_impacto,
           ROUND(AVG(f.impacto_economico)::NUMERIC, 2) AS impacto_econ_promedio,
           ROUND(SUM(f.impacto_economico)::NUMERIC, 2) AS impacto_econ_total,
           ROUND(MAX(f.indice_zscore)::NUMERIC, 3) AS max_zscore
    FROM fact_impacto_sismos_imputed f
    JOIN dim_zonas z    ON f.id_zonas = z.id_zonas
    JOIN dim_economia e ON f.id_economia = e.id_economia
    GROUP BY z.nom_ent, z.pobtot
)
SELECT DENSE_RANK() OVER (ORDER BY eventos_con_impacto DESC) AS ranking_sismico,
       entidad_federativa,
       eventos_con_impacto,
       ROUND(100.0 * eventos_con_impacto / SUM(eventos_con_impacto) OVER (), 2) AS pct_nacional,
       impacto_econ_promedio,
       max_zscore
FROM impacto_estatal
ORDER BY ranking_sismico ASC
LIMIT 10;

\echo '=== SISMOS 3: Sismos fuertes (M >= 4.5, 2016-2025) por regimen de profundidad y trimestre con clasificacion RANK OVER PARTITION ==='
WITH fuertes_regimen AS (
    SELECT CASE
               WHEN s.profundidad < 40.0 THEN '1_Somero_Cortical (<40 km)'
               WHEN s.profundidad <= 100.0 THEN '2_Subduccion_Intermedia (40-100 km)'
               ELSE '3_Intraplaca_Profundo (>100 km)'
           END AS regimen_profundidad,
           t.trimestre,
           COUNT(*) AS eventos_m45,
           ROUND(AVG(s.profundidad)::NUMERIC, 1) AS prof_media_km,
           MAX(s.magnitud) AS mag_pico
    FROM dim_sismos s
    JOIN dim_tiempo t ON s.id_sismo = t.id_tiempo
    WHERE t.anio BETWEEN 2016 AND 2025
      AND s.magnitud >= 4.5
    GROUP BY regimen_profundidad, t.trimestre
)
SELECT regimen_profundidad,
       trimestre,
       eventos_m45,
       SUM(eventos_m45) OVER (PARTITION BY regimen_profundidad) AS subtotal_regimen,
       SUM(eventos_m45) OVER () AS total_m45_2016_2025,
       RANK() OVER (PARTITION BY regimen_profundidad ORDER BY eventos_m45 DESC) AS rango_trimestral,
       prof_media_km,
       mag_pico
FROM fuertes_regimen
ORDER BY regimen_profundidad ASC, trimestre ASC;
