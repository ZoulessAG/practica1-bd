-- Consultas analíticas: CTE y funciones de ventana (1/3)
-- Pregunta: ¿Cuál es la tasa porcentual de asistencia efectiva frente a citas perdidas en cada unidad médica, estructurada mediante una expresión común de tabla (WITH / CTE)?
WITH resumen_unidad AS (
    SELECT p.unidad_medica_adscripcion,
           COUNT(c.id_cita) AS total_citas,
           COUNT(*) FILTER (WHERE c.estatus_asistencia = 'ASISTIO') AS citas_asistidas,
           COUNT(*) FILTER (WHERE c.estatus_asistencia IN ('CANCELADA', 'NO_ASISTIO')) AS citas_perdidas
    FROM paciente p
    JOIN orden_medica o ON o.nss_paciente = p.nss
    JOIN cita c         ON c.folio_orden = o.folio_orden
    GROUP BY p.unidad_medica_adscripcion
)
SELECT unidad_medica_adscripcion,
       total_citas,
       citas_asistidas,
       citas_perdidas,
       ROUND(100.0 * citas_asistidas / total_citas, 2) AS pct_asistencia,
       ROUND(100.0 * citas_perdidas / total_citas, 2) AS pct_perdida
FROM resumen_unidad
ORDER BY pct_asistencia DESC, unidad_medica_adscripcion ASC;
