-- Subconsultas en WHERE (1/3)
-- Pregunta: ¿Qué citas se agendaron con el número máximo exacto de días de anticipación permitido observado en toda la base (subconsulta escalar de una sola fila)?
SELECT c.id_cita,
       c.folio_orden,
       (o.fecha_cita_medico - (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE) AS dias_anticipacion
FROM cita c
JOIN orden_medica o ON c.folio_orden = o.folio_orden
WHERE (o.fecha_cita_medico - (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE) = (
    SELECT MAX(o2.fecha_cita_medico - (c2.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE)
    FROM cita c2
    JOIN orden_medica o2 ON c2.folio_orden = o2.folio_orden
)
ORDER BY c.id_cita ASC;
