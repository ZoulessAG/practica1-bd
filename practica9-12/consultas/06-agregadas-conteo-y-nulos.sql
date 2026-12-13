-- Funciones agregadas y efecto de NULL (1/2)
-- Pregunta: ¿Cuántos pacientes totales existen frente a cuántos tienen nss_titular no nulo, y cuántos titulares únicos aseguran a esos beneficiarios?
SELECT COUNT(*) AS total_filas_paciente,
       COUNT(nss_titular) AS beneficiarios_con_titular_no_nulo,
       COUNT(*) - COUNT(nss_titular) AS titulares_con_null_ignorado,
       COUNT(DISTINCT nss_titular) AS titulares_distintos_referenciados
FROM paciente;
