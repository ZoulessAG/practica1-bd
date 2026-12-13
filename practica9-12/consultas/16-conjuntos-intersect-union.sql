-- Operaciones de conjuntos (2/2)
-- Pregunta: ¿Qué estudios clínicos aparecen prescritos tanto en citas 'CONFIRMADA' como en citas 'ASISTIO' (INTERSECT entre dos proyecciones compatibles)?
(
    SELECT oe.id_estudio, e.nombre_estudio
    FROM cita c
    JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
    JOIN estudio e ON oe.id_estudio = e.id_estudio
    WHERE c.estatus_asistencia = 'CONFIRMADA'
)
INTERSECT
(
    SELECT oe.id_estudio, e.nombre_estudio
    FROM cita c
    JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
    JOIN estudio e ON oe.id_estudio = e.id_estudio
    WHERE c.estatus_asistencia = 'ASISTIO'
)
ORDER BY id_estudio ASC;
