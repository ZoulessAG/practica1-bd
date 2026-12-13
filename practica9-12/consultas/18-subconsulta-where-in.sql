-- Subconsultas en WHERE (2/3)
-- Pregunta: ¿Qué resultados clínicos corresponden a estudios que requieren tubo con gel separador (subconsulta multifila con IN)?
SELECT id_resultado, id_cita, id_estudio, valor_obtenido, unidad_medida
FROM resultado
WHERE id_estudio IN (
    SELECT id_estudio
    FROM prueba_sangre
    WHERE tipo_tubo = 'Tubo con gel separador'
)
ORDER BY id_resultado ASC;
