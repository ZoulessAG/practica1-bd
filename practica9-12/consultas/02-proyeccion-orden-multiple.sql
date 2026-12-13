-- Proyección, duplicados y orden (2/2)
-- Pregunta: ¿Cuál es el catálogo de estudios de sangre ordenado primero de mayor a menor exigencia de ayuno y, en caso de empate, alfabéticamente por color de tapón y clave?
SELECT id_estudio, tipo_tubo, color_tapon, ayuno_horas
FROM prueba_sangre
ORDER BY ayuno_horas DESC, color_tapon ASC, id_estudio ASC;
