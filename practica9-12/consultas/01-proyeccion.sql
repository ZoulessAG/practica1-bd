-- Proyección, duplicados y orden (1/2)
-- Pregunta: ¿Cuáles son las combinaciones únicas de médico emisor y estatus de orden registradas en el laboratorio, ordenadas alfabéticamente?
SELECT DISTINCT medico_emisor, estatus_orden
FROM orden_medica
ORDER BY medico_emisor ASC, estatus_orden ASC;
