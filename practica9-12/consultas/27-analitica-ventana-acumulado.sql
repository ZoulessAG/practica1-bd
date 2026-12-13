-- Consultas analíticas: CTE y funciones de ventana (3/3)
-- Pregunta: ¿Cómo evoluciona el acumulado diario y la variación respecto al día previo (SUM OVER y LAG OVER) de consultas médicas programadas durante los primeros 10 días de octubre de 2026?
WITH diario AS (
    SELECT fecha_cita_medico,
           COUNT(*) AS ordenes_dia
    FROM orden_medica
    WHERE fecha_cita_medico BETWEEN DATE '2026-10-01' AND DATE '2026-10-10'
    GROUP BY fecha_cita_medico
)
SELECT fecha_cita_medico,
       ordenes_dia,
       LAG(ordenes_dia) OVER (ORDER BY fecha_cita_medico ASC) AS ordenes_dia_anterior,
       ordenes_dia - COALESCE(LAG(ordenes_dia) OVER (ORDER BY fecha_cita_medico ASC), ordenes_dia) AS variacion_diaria,
       SUM(ordenes_dia) OVER (
           ORDER BY fecha_cita_medico ASC
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS acumulado_octubre
FROM diario
ORDER BY fecha_cita_medico ASC;
