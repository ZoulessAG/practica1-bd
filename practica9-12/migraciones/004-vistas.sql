-- ==============================================================================
-- Prácticas 9–12 — Parte 2 (Ejercicio 2.2): Vistas (Reporte, Seguridad, Actualizable)
-- Migración 004: Creación de vistas y ajuste de mínimo privilegio para rol_consulta
-- ==============================================================================

BEGIN;

-- ------------------------------------------------------------------------------
-- 1. VISTA DE REPORTE (Reunión de 6 tablas: cita, orden_medica, paciente,
--    orden_estudio, estudio y resultado)
--    Propósito: Entregar al personal clínico el expediente consolidado de cada
--    estudio prescrito en citas de laboratorio sin escribir 5 JOINs manuales.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_reporte_expediente_laboratorio AS
SELECT
    c.id_cita,
    o.folio_orden,
    p.nss AS nss_paciente,
    p.nombre AS nombre_paciente,
    p.unidad_medica_adscripcion,
    o.medico_emisor,
    o.fecha_cita_medico,
    c.fecha_hora_laboratorio,
    c.estatus_asistencia,
    e.id_estudio,
    e.nombre_estudio,
    r.id_resultado,
    COALESCE(r.valor_obtenido, 'PENDIENTE') AS valor_obtenido,
    COALESCE(r.unidad_medida, '-') AS unidad_medida,
    CASE
        WHEN r.id_resultado IS NOT NULL THEN 'EMITIDO'
        ELSE 'SIN_RESULTADO'
    END AS estado_resultado
FROM cita c
JOIN orden_medica o   ON c.folio_orden = o.folio_orden
JOIN paciente p       ON o.nss_paciente = p.nss
JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
JOIN estudio e        ON oe.id_estudio = e.id_estudio
LEFT JOIN resultado r ON c.id_cita = r.id_cita AND oe.id_estudio = r.id_estudio;

-- ------------------------------------------------------------------------------
-- 2. VISTA DE SEGURIDAD (Oculta columnas sensibles de identificación personal:
--    NSS completo, nombre legal completo y vínculo familiar nss_titular)
--    Propósito: Permitir auditoría estadística de padrón a rol_consulta sin
--    exponer datos personales identificables (PII) de la tabla base paciente.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_padron_pacientes_publico AS
SELECT
    '*******' || RIGHT(nss::TEXT, 4) AS nss_enmascarado,
    unidad_medica_adscripcion,
    estatus_vigencia,
    CASE
        WHEN nss_titular IS NULL THEN 'TITULAR'
        ELSE 'BENEFICIARIO'
    END AS tipo_derechohabiente
FROM paciente;

-- Retirar acceso directo a tablas con PII para rol_consulta y otorgarlo solo a las vistas seguras
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_consulta') THEN
        REVOKE SELECT ON TABLE paciente, paciente_telefono FROM rol_consulta;
        GRANT SELECT ON vw_padron_pacientes_publico TO rol_consulta;
        GRANT SELECT ON vw_reporte_expediente_laboratorio TO rol_consulta;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app') THEN
        GRANT SELECT ON vw_padron_pacientes_publico, vw_reporte_expediente_laboratorio TO rol_app;
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 3. VISTA ACTUALIZABLE (Updatable View con WITH LOCAL CHECK OPTION)
--    Propósito: Permitir a recepción actualizar estatus u horario de citas en
--    trámite ('PROGRAMADA' o 'CONFIRMADA') sobre una única tabla base sin JOIN.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_citas_ventanilla AS
SELECT
    id_cita,
    folio_orden,
    fecha_hora_agendamiento,
    fecha_hora_laboratorio,
    estatus_asistencia
FROM cita
WHERE estatus_asistencia IN ('PROGRAMADA', 'CONFIRMADA')
WITH LOCAL CHECK OPTION;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app') THEN
        GRANT SELECT, UPDATE ON vw_citas_ventanilla TO rol_app;
    END IF;
END $$;

COMMIT;
