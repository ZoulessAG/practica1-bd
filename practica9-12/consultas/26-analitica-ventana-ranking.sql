-- Consultas analíticas: CTE y funciones de ventana (2/3)
-- Pregunta: ¿Cuáles son los 2 estudios más prescritos dentro de cada categoría clínica (Sangre, Orina, Fecal) usando funciones de ventana particionadas (DENSE_RANK y ROW_NUMBER)?
WITH demanda_categoria AS (
    SELECT CASE
               WHEN ps.id_estudio IS NOT NULL THEN 'Sangre'
               WHEN po.id_estudio IS NOT NULL THEN 'Orina'
               WHEN pf.id_estudio IS NOT NULL THEN 'Fecal'
               ELSE 'General'
           END AS categoria,
           e.id_estudio,
           e.nombre_estudio,
           COUNT(oe.folio_orden) AS prescripciones
    FROM estudio e
    LEFT JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
    LEFT JOIN prueba_orina po  ON e.id_estudio = po.id_estudio
    LEFT JOIN prueba_fecal pf  ON e.id_estudio = pf.id_estudio
    LEFT JOIN orden_estudio oe ON e.id_estudio = oe.id_estudio
    GROUP BY categoria, e.id_estudio, e.nombre_estudio
),
clasificados AS (
    SELECT categoria,
           id_estudio,
           nombre_estudio,
           prescripciones,
           DENSE_RANK() OVER (PARTITION BY categoria ORDER BY prescripciones DESC) AS rango_denso,
           ROW_NUMBER() OVER (PARTITION BY categoria ORDER BY prescripciones DESC, id_estudio ASC) AS pos_categoria
    FROM demanda_categoria
)
SELECT categoria, id_estudio, nombre_estudio, prescripciones, rango_denso, pos_categoria
FROM clasificados
WHERE pos_categoria <= 2
ORDER BY categoria ASC, pos_categoria ASC;
