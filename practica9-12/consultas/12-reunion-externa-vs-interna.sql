-- Reuniones: interna, externa, autorreunión y multitabla (2/4)
-- Pregunta: ¿Cuántos estudios prescritos en orden_estudio tienen resultado emitido y cuántos quedarían ocultos si se usara INNER JOIN en vez de LEFT OUTER JOIN contra resultado?
SELECT COUNT(*) AS total_prescripciones_con_left_join,
       COUNT(r.id_resultado) AS prescripciones_que_veria_inner_join,
       COUNT(*) - COUNT(r.id_resultado) AS filas_que_perderia_inner_join
FROM cita c
INNER JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
LEFT OUTER JOIN resultado r  ON c.id_cita = r.id_cita AND oe.id_estudio = r.id_estudio;
