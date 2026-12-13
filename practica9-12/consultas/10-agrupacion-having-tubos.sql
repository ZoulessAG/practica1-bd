-- Agrupación GROUP BY y HAVING vs. WHERE (3/3)
-- Pregunta: ¿Qué tipos de tubo de recolección para estudios con ayuno obligatorio (WHERE ayuno_horas > 0) se emplean en 2 o más pruebas distintas (HAVING COUNT(*) >= 2)?
SELECT tipo_tubo,
       COUNT(*) AS cantidad_estudios,
       SUM(ayuno_horas) AS horas_ayuno_acumuladas
FROM prueba_sangre
WHERE ayuno_horas > 0
GROUP BY tipo_tubo
HAVING COUNT(*) >= 2
ORDER BY cantidad_estudios DESC;
