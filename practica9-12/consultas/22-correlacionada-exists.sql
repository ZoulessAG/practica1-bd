-- Subconsultas correlacionadas (1/3)
-- Pregunta: ¿Qué pacientes vigentes cuentan con al menos una cita 'CONFIRMADA' que incluye algún estudio urológico (EXISTS correlacionado)?
SELECT p.nss, p.nombre, p.unidad_medica_adscripcion
FROM paciente p
WHERE p.estatus_vigencia = TRUE
  AND EXISTS (
      SELECT 1
      FROM orden_medica o
      JOIN cita c           ON c.folio_orden = o.folio_orden
      JOIN orden_estudio oe ON oe.folio_orden = o.folio_orden
      JOIN prueba_orina po  ON po.id_estudio = oe.id_estudio
      WHERE o.nss_paciente = p.nss
        AND c.estatus_asistencia = 'CONFIRMADA'
  )
ORDER BY p.nss ASC;
