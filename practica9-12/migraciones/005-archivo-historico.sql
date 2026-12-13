-- ==============================================================================
-- Prácticas 9–12 — Parte 2 (Ejercicio 2.4): Soporte de esquema para edición en lote
-- Migración 005: Tabla histórica de citas archivadas y estado administrativo de orden
-- ==============================================================================

BEGIN;

-- Columna de seguimiento administrativo en orden_medica para cierre por lote
ALTER TABLE orden_medica
    ADD COLUMN IF NOT EXISTS estatus_orden VARCHAR(30) NOT NULL DEFAULT 'ACTIVA'
    CONSTRAINT chk_estatus_orden_valido
    CHECK (estatus_orden IN ('ACTIVA', 'CERRADA_POR_CANCELACION', 'CONCLUIDA'));

-- Tabla histórica para resguardar citas canceladas depuradas de la agenda operativa
CREATE TABLE IF NOT EXISTS cita_historico_archivo (
    id_cita INT PRIMARY KEY,
    folio_orden dom_folio_orden NOT NULL,
    fecha_hora_agendamiento TIMESTAMP WITH TIME ZONE NOT NULL,
    fecha_hora_laboratorio TIMESTAMP WITH TIME ZONE NOT NULL,
    estatus_asistencia enum_estatus_asistencia NOT NULL,
    resultados_respaldados INT NOT NULL DEFAULT 0,
    fecha_hora_archivado TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    motivo_archivo VARCHAR(120) NOT NULL,
    CONSTRAINT fk_archivo_orden FOREIGN KEY (folio_orden)
        REFERENCES orden_medica (folio_orden)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
);

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_consulta') THEN
        GRANT SELECT ON cita_historico_archivo TO rol_consulta;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app') THEN
        GRANT SELECT, INSERT ON cita_historico_archivo TO rol_app;
    END IF;
END $$;

COMMIT;
