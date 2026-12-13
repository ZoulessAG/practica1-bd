-- Subconsultas correlacionadas — Universal «todos» (3/3)
-- Pregunta: ¿Qué órdenes médicas prescriben TODOS los estudios fecales que requieren medio de transporte especial (división relacional con doble NOT EXISTS)?
SELECT o.folio_orden, o.nss_paciente, o.medico_emisor
FROM orden_medica o
WHERE NOT EXISTS (
    SELECT 1
    FROM prueba_fecal pf
    WHERE pf.requiere_medio_transporte = TRUE
      AND NOT EXISTS (
          SELECT 1
          FROM orden_estudio oe
          WHERE oe.folio_orden = o.folio_orden
            AND oe.id_estudio = pf.id_estudio
      )
)
ORDER BY o.folio_orden ASC;
