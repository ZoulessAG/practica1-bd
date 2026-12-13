-- Subconsultas en FROM — Tablas derivadas (1/2)
-- Pregunta: ¿Cuál es el promedio y el máximo de estudios prescritos por paciente dentro de cada unidad médica (agregación de segundo nivel sobre tabla derivada)?
SELECT conteo_por_paciente.unidad_medica_adscripcion,
       COUNT(*) AS pacientes_evaluados,
       ROUND(AVG(conteo_por_paciente.estudios_paciente), 2) AS promedio_estudios_por_paciente,
       MAX(conteo_por_paciente.estudios_paciente) AS max_estudios_en_un_paciente
FROM (
    SELECT p.nss,
           p.unidad_medica_adscripcion,
           COUNT(oe.id_estudio) AS estudios_paciente
    FROM paciente p
    LEFT JOIN orden_medica o   ON p.nss = o.nss_paciente
    LEFT JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
    GROUP BY p.nss, p.unidad_medica_adscripcion
) AS conteo_por_paciente
GROUP BY conteo_por_paciente.unidad_medica_adscripcion
ORDER BY pacientes_evaluados DESC;
