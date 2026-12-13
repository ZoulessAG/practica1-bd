-- Condiciones: LIKE, BETWEEN, IN y NULL (3/3)
-- Pregunta: ¿Cuáles son los asegurados titulares que tienen vigencia suspendida (nss_titular IS NULL y estatus_vigencia = FALSE), mostrando una etiqueta explícita en lugar de NULL?
SELECT nss,
       nombre,
       unidad_medica_adscripcion,
       COALESCE(nss_titular::TEXT, 'TITULAR_DIRECTO') AS relacion_aseguramiento
FROM paciente
WHERE nss_titular IS NULL
  AND estatus_vigencia = FALSE
ORDER BY nss ASC;
