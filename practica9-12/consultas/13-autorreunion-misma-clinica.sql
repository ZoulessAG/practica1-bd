-- Reuniones: interna, externa, autorreunión y multitabla (3/4)
-- Pregunta: ¿Qué parejas de titular vigente y beneficiario vigente comparten exactamente la misma unidad médica de adscripción?
SELECT t.nss AS nss_titular,
       t.nombre AS nombre_titular,
       b.nss AS nss_beneficiario,
       b.nombre AS nombre_beneficiario,
       t.unidad_medica_adscripcion AS unidad_compartida
FROM paciente t
INNER JOIN paciente b ON b.nss_titular = t.nss
WHERE t.estatus_vigencia = TRUE
  AND b.estatus_vigencia = TRUE
  AND t.unidad_medica_adscripcion = b.unidad_medica_adscripcion
ORDER BY t.nss ASC, b.nss ASC;
