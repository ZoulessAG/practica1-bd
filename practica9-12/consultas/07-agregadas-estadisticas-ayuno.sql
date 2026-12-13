-- Funciones agregadas y efecto de NULL (2/2)
-- Pregunta: ¿Cuál es la suma total, el promedio, el mínimo y el máximo de horas de ayuno requeridas en el catálogo de pruebas de sangre?
SELECT COUNT(*) AS estudios_sangre,
       SUM(ayuno_horas) AS suma_horas_ayuno,
       ROUND(AVG(ayuno_horas), 2) AS promedio_horas_ayuno,
       MIN(ayuno_horas) AS minimo_horas_ayuno,
       MAX(ayuno_horas) AS maximo_horas_ayuno
FROM prueba_sangre;
