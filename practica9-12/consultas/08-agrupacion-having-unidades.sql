-- Agrupación GROUP BY y HAVING vs. WHERE (1/3)
-- Pregunta: ¿Qué unidades médicas concentran más de 35 pacientes vigentes (filtrando la vigencia fila por fila en WHERE y el tamaño del grupo en HAVING)?
SELECT unidad_medica_adscripcion,
       COUNT(*) AS pacientes_vigentes
FROM paciente
WHERE estatus_vigencia = TRUE
GROUP BY unidad_medica_adscripcion
HAVING COUNT(*) > 35
ORDER BY pacientes_vigentes DESC, unidad_medica_adscripcion ASC;
