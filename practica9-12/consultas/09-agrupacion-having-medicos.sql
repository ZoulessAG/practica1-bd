-- Agrupación GROUP BY y HAVING vs. WHERE (2/3)
-- Pregunta: ¿Qué médicos emisores acumulan al menos 85 estudios individuales prescritos y cuál es su primera y última fecha de consulta programada?
SELECT o.medico_emisor,
       COUNT(DISTINCT o.folio_orden) AS total_ordenes,
       COUNT(oe.id_estudio) AS total_estudios_prescritos,
       MIN(o.fecha_cita_medico) AS primera_consulta,
       MAX(o.fecha_cita_medico) AS ultima_consulta
FROM orden_medica o
JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
GROUP BY o.medico_emisor
HAVING COUNT(oe.id_estudio) >= 85
ORDER BY total_estudios_prescritos DESC;
