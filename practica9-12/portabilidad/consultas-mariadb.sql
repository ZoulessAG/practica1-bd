-- ==============================================================================
-- Prácticas 9–12 — Ejercicio 2.3: Cinco Consultas y Prueba de Trampa '||' en MariaDB 11
-- ==============================================================================

SET NAMES utf8mb4;

-- Demostración de trampa silenciosa: en MariaDB/MySQL sin PIPES_AS_CONCAT,
-- el operador '||' actúa como OR lógico booleano y devuelve 1 o 0 en vez de texto:
SELECT 'TRAMPA_OR_LOGICO_SIN_ERROR' AS prueba,
       ('ORD' || '-' || '2026') AS resultado_con_doble_barra_en_mariadb,
       CONCAT('ORD', '-', '2026') AS resultado_portable_con_concat;

-- Consulta P1: Conteo y tasa porcentual de vigencia por unidad médica (GROUP BY + CASE)
SELECT unidad_medica_adscripcion,
       COUNT(*) AS total_pacientes,
       SUM(CASE WHEN estatus_vigencia = TRUE THEN 1 ELSE 0 END) AS vigentes
FROM paciente
GROUP BY unidad_medica_adscripcion
ORDER BY total_pacientes DESC, unidad_medica_adscripcion ASC;

-- Consulta P2: Etiqueta formateada de titulares con 2 teléfonos (CONCAT en vez de ||, EXISTS)
SELECT CONCAT(p.nss, ' - ', p.nombre) AS etiqueta_titular,
       p.unidad_medica_adscripcion
FROM paciente p
WHERE p.nss_titular IS NULL
  AND EXISTS (
      SELECT 1
      FROM paciente_telefono t1
      WHERE t1.nss = p.nss
        AND EXISTS (
            SELECT 1
            FROM paciente_telefono t2
            WHERE t2.nss = p.nss AND t1.telefono <> t2.telefono
        )
  )
ORDER BY p.nss ASC
LIMIT 5;

-- Consulta P3: Días de anticipación promedio por médico emisor (DATEDIFF vs resta DATE en PG)
SELECT o.medico_emisor,
       COUNT(c.id_cita) AS total_citas,
       ROUND(AVG(DATEDIFF(o.fecha_cita_medico, DATE(c.fecha_hora_laboratorio))), 2) AS promedio_dias_anticipacion
FROM orden_medica o
JOIN cita c ON o.folio_orden = c.folio_orden
GROUP BY o.medico_emisor
ORDER BY o.medico_emisor ASC;

-- Consulta P4: Lista agregada de estudios por categoría usando GROUP_CONCAT (vs STRING_AGG en PG)
SELECT CASE
           WHEN ps.id_estudio IS NOT NULL THEN 'Sangre'
           WHEN po.id_estudio IS NOT NULL THEN 'Orina'
           WHEN pf.id_estudio IS NOT NULL THEN 'Fecal'
           ELSE 'General'
       END AS categoria,
       COUNT(*) AS num_estudios,
       GROUP_CONCAT(e.id_estudio ORDER BY e.id_estudio SEPARATOR ', ') AS claves_estudios
FROM estudio e
LEFT JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
LEFT JOIN prueba_orina po  ON e.id_estudio = po.id_estudio
LEFT JOIN prueba_fecal pf  ON e.id_estudio = pf.id_estudio
GROUP BY categoria
ORDER BY categoria ASC;

-- Consulta P5: Función de ventana (ANSI SQL:2003) — Ranking de estudios más prescritos
SELECT sub.id_estudio,
       sub.nombre_estudio,
       sub.total_ordenes,
       DENSE_RANK() OVER (ORDER BY sub.total_ordenes DESC) AS rango_demanda
FROM (
    SELECT e.id_estudio,
           e.nombre_estudio,
           COUNT(oe.folio_orden) AS total_ordenes
    FROM estudio e
    LEFT JOIN orden_estudio oe ON e.id_estudio = oe.id_estudio
    GROUP BY e.id_estudio, e.nombre_estudio
) AS sub
ORDER BY rango_demanda ASC, sub.id_estudio ASC;
