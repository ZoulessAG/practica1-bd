-- Subconsultas en WHERE (3/3)
-- Pregunta: ¿Qué estudios de sangre exigen un ayuno mayor o igual que TODOS los demás estudios sanguíneos del catálogo (cuantificador ALL respetando empates)?
SELECT e.id_estudio, e.nombre_estudio, ps.ayuno_horas
FROM estudio e
JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
WHERE ps.ayuno_horas >= ALL (
    SELECT ps2.ayuno_horas
    FROM prueba_sangre ps2
)
ORDER BY e.id_estudio ASC;
