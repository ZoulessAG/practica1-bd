-- Subconsultas correlacionadas (2/3)
-- Pregunta: ¿Qué pacientes con teléfono registrado NO son titulares de ningún otro derechohabiente en el sistema (NOT EXISTS correlacionado)?
SELECT p.nss, p.nombre, p.unidad_medica_adscripcion
FROM paciente p
WHERE EXISTS (
    SELECT 1 FROM paciente_telefono pt WHERE pt.nss = p.nss
)
AND NOT EXISTS (
    SELECT 1 FROM paciente b WHERE b.nss_titular = p.nss
)
ORDER BY p.nss ASC;
