-- Subconsultas en FROM — Tablas derivadas (2/2)
-- Pregunta: ¿Cuántas citas tienen cobertura parcial de resultados (50%) frente a cobertura total (100%), calculando primero el avance por cita en una tabla derivada?
SELECT avance_cita.porcentaje_cobertura,
       COUNT(*) AS total_citas
FROM (
    SELECT c.id_cita,
           COUNT(DISTINCT oe.id_estudio) AS prescritos,
           COUNT(DISTINCT r.id_resultado) AS emitidos,
           ROUND(100.0 * COUNT(DISTINCT r.id_resultado) / COUNT(DISTINCT oe.id_estudio), 0) AS porcentaje_cobertura
    FROM cita c
    JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
    LEFT JOIN resultado r ON c.id_cita = r.id_cita AND oe.id_estudio = r.id_estudio
    GROUP BY c.id_cita
) AS avance_cita
GROUP BY avance_cita.porcentaje_cobertura
ORDER BY avance_cita.porcentaje_cobertura ASC;
