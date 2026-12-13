-- Condiciones: LIKE, BETWEEN, IN y NULL (2/3)
-- Pregunta: ¿Cuáles son las órdenes médicas cuya consulta con el médico tratante está programada en la primera quincena de octubre de 2026 (del 1 al 15 de octubre inclusive)?
SELECT folio_orden, fecha_cita_medico, medico_emisor, nss_paciente
FROM orden_medica
WHERE fecha_cita_medico BETWEEN DATE '2026-10-01' AND DATE '2026-10-15'
ORDER BY fecha_cita_medico ASC, folio_orden ASC;
