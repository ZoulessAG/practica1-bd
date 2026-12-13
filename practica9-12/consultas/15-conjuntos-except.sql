-- Operaciones de conjuntos (1/2)
-- Pregunta: ¿Qué asegurados titulares vigentes NO tienen ningún beneficiario registrado a su cargo (diferencia de conjuntos EXCEPT)?
SELECT nss
FROM paciente
WHERE nss_titular IS NULL
  AND estatus_vigencia = TRUE
EXCEPT
SELECT nss_titular AS nss
FROM paciente
WHERE nss_titular IS NOT NULL
ORDER BY nss ASC;
