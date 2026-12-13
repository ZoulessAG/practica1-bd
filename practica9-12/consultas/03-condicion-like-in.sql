-- Condiciones: LIKE, BETWEEN, IN y NULL (1/3)
-- Pregunta: ¿Qué derechohabientes cuyo nombre inicia con 'Alondra' o 'Sebastián' están adscritos a clínicas de Medicina Familiar (UMF No. 10, 20 o 41)?
SELECT nss, nombre, unidad_medica_adscripcion, estatus_vigencia
FROM paciente
WHERE (nombre LIKE 'Alondra %' OR nombre LIKE 'Sebastián %')
  AND unidad_medica_adscripcion IN (
      'UMF No. 10 Chuviscar',
      'UMF No. 20 Vallejo',
      'UMF No. 41 Magdalena'
  )
ORDER BY unidad_medica_adscripcion ASC, nss ASC;
