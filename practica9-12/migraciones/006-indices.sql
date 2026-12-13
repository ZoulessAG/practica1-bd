-- ==============================================================================
-- Prácticas 9–12 — Parte 3 (Ejercicio 3.3): Índices de producción y tabla de
-- rendimiento de 150,000 lecturas automatizadas de analizadores clínicos
-- Migración 006: Índices secundarios para consultas operativas de CitasMed
-- ==============================================================================

BEGIN;

CREATE INDEX IF NOT EXISTS idx_orden_medica_nss_fecha
    ON orden_medica (nss_paciente, fecha_cita_medico);

CREATE INDEX IF NOT EXISTS idx_cita_estatus_fecha_lab
    ON cita (estatus_asistencia, fecha_hora_laboratorio);

CREATE INDEX IF NOT EXISTS idx_resultado_estudio_cita
    ON resultado (id_estudio, id_cita);

COMMIT;
