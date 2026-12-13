-- Reuniones: interna, externa, autorreunión y multitabla (4/4)
-- Pregunta: ¿Cuáles son los resultados emitidos para pruebas coprológicas en citas donde el paciente sí asistió, reuniendo 5 tablas (resultado, cita, orden_medica, estudio y prueba_fecal)?
SELECT r.id_resultado,
       c.id_cita,
       o.folio_orden,
       e.nombre_estudio,
       pf.tipo_frasco,
       r.valor_obtenido
FROM resultado r
INNER JOIN cita c         ON r.id_cita = c.id_cita
INNER JOIN orden_medica o ON c.folio_orden = o.folio_orden
INNER JOIN estudio e      ON r.id_estudio = e.id_estudio
INNER JOIN prueba_fecal pf ON e.id_estudio = pf.id_estudio
WHERE c.estatus_asistencia = 'ASISTIO'
ORDER BY r.id_resultado ASC;
