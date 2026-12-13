-- ==============================================================================
-- Prácticas 9–12 — Parte 4 (Ejercicio 4.2): Disparadores del Proyecto Propio
-- Migración 007:
--   1) BEFORE (negocio): trg_validar_emision_resultado (+ trg_validar_anticipacion_cita de P3)
--   2) AFTER  (auditoría): trg_auditoria_resultado -> bitacora_auditoria_resultados
--   3) AFTER  (dato derivado): trg_mantener_resultados_cita -> cita.total_resultados_emitidos
-- ==============================================================================

BEGIN;

-- Sincronizar secuencias SERIAL tras carga con IDs explícitos en 02-datos.sql
SELECT setval(pg_get_serial_sequence('cita', 'id_cita'), COALESCE((SELECT MAX(id_cita) FROM cita), 1));
SELECT setval(pg_get_serial_sequence('estudio', 'id_estudio'), COALESCE((SELECT MAX(id_estudio) FROM estudio), 1));
SELECT setval(pg_get_serial_sequence('resultado', 'id_resultado'), COALESCE((SELECT MAX(id_resultado) FROM resultado), 1));

-- ------------------------------------------------------------------------------
-- A. COLUMNA DERIVADA EN cita Y RECÁLCULO INICIAL COHERENTE
-- ------------------------------------------------------------------------------
ALTER TABLE cita
    ADD COLUMN IF NOT EXISTS total_resultados_emitidos INT NOT NULL DEFAULT 0
    CONSTRAINT chk_total_resultados_no_negativo CHECK (total_resultados_emitidos >= 0);

UPDATE cita c
   SET total_resultados_emitidos = (
       SELECT COUNT(*)
         FROM resultado r
        WHERE r.id_cita = c.id_cita
   );

-- ------------------------------------------------------------------------------
-- B. TABLA DE AUDITORÍA NORMATIVA (NOM-004-SSA3 Expediente Clínico)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bitacora_auditoria_resultados (
    id_evento BIGSERIAL PRIMARY KEY,
    tabla_afectada VARCHAR(40) NOT NULL,
    operacion VARCHAR(10) NOT NULL,
    id_resultado INT NOT NULL,
    id_cita INT NOT NULL,
    usuario_sesion TEXT NOT NULL,
    rol_activo TEXT NOT NULL,
    valores_anteriores JSONB,
    valores_nuevos JSONB,
    fecha_hora_evento TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT clock_timestamp()
);

-- ------------------------------------------------------------------------------
-- 1. DISPARADOR BEFORE DE REGLA DE NEGOCIO: trg_validar_emision_resultado
--    Regla: No se puede emitir ni reasignar un resultado clínico si:
--      a) La cita está en estatus 'CANCELADA' o 'NO_ASISTIO', o
--      b) El estudio reportado (NEW.id_estudio) no fue prescrito en la orden
--         médica asociada a dicha cita (orden_estudio).
--    Por qué no basta CHECK / FK: requiere consultar cita y orden_estudio.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_validar_emision_resultado()
RETURNS TRIGGER AS $$
DECLARE
    v_folio dom_folio_orden;
    v_estatus enum_estatus_asistencia;
BEGIN
    SELECT folio_orden, estatus_asistencia
      INTO v_folio, v_estatus
      FROM cita
     WHERE id_cita = NEW.id_cita;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe la cita de laboratorio con id_cita = %', NEW.id_cita;
    END IF;

    IF v_estatus IN ('CANCELADA', 'NO_ASISTIO') THEN
        RAISE EXCEPTION 'Regla clinica violada: no se pueden emitir resultados para la cita % con estatus %',
            NEW.id_cita, v_estatus;
    END IF;

    IF NOT EXISTS (
        SELECT 1
          FROM orden_estudio oe
         WHERE oe.folio_orden = v_folio
           AND oe.id_estudio = NEW.id_estudio
    ) THEN
        RAISE EXCEPTION 'Regla clinica violada: el estudio % no esta prescrito en la orden % de la cita %',
            NEW.id_estudio, v_folio, NEW.id_cita;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_validar_emision_resultado ON resultado;
CREATE TRIGGER trg_validar_emision_resultado
    BEFORE INSERT OR UPDATE OF id_cita, id_estudio ON resultado
    FOR EACH ROW
    EXECUTE FUNCTION fn_validar_emision_resultado();

-- ------------------------------------------------------------------------------
-- 2. DISPARADOR AFTER DE AUDITORÍA: trg_auditoria_resultado
--    Regla: Registrar quién, qué operación, valores previos/nuevos y cuándo
--    sobre cada alta, modificación o baja en resultado.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_auditoria_resultado()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO bitacora_auditoria_resultados (
            tabla_afectada, operacion, id_resultado, id_cita,
            usuario_sesion, rol_activo, valores_anteriores, valores_nuevos
        ) VALUES (
            TG_TABLE_NAME, TG_OP, NEW.id_resultado, NEW.id_cita,
            session_user, current_user, NULL, to_jsonb(NEW)
        );
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO bitacora_auditoria_resultados (
            tabla_afectada, operacion, id_resultado, id_cita,
            usuario_sesion, rol_activo, valores_anteriores, valores_nuevos
        ) VALUES (
            TG_TABLE_NAME, TG_OP, NEW.id_resultado, NEW.id_cita,
            session_user, current_user, to_jsonb(OLD), to_jsonb(NEW)
        );
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO bitacora_auditoria_resultados (
            tabla_afectada, operacion, id_resultado, id_cita,
            usuario_sesion, rol_activo, valores_anteriores, valores_nuevos
        ) VALUES (
            TG_TABLE_NAME, TG_OP, OLD.id_resultado, OLD.id_cita,
            session_user, current_user, to_jsonb(OLD), NULL
        );
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_auditoria_resultado ON resultado;
CREATE TRIGGER trg_auditoria_resultado
    AFTER INSERT OR UPDATE OR DELETE ON resultado
    FOR EACH ROW
    EXECUTE FUNCTION fn_auditoria_resultado();

-- ------------------------------------------------------------------------------
-- 3. DISPARADOR AFTER DE DATO DERIVADO: trg_mantener_resultados_cita
--    Mantiene al día cita.total_resultados_emitidos en altas, bajas y cambios
--    de cita sobre la tabla resultado.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_mantener_resultados_cita()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE cita
           SET total_resultados_emitidos = total_resultados_emitidos + 1
         WHERE id_cita = NEW.id_cita;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE cita
           SET total_resultados_emitidos = total_resultados_emitidos - 1
         WHERE id_cita = OLD.id_cita;
        RETURN OLD;
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.id_cita <> NEW.id_cita THEN
            UPDATE cita
               SET total_resultados_emitidos = total_resultados_emitidos - 1
             WHERE id_cita = OLD.id_cita;
            UPDATE cita
               SET total_resultados_emitidos = total_resultados_emitidos + 1
             WHERE id_cita = NEW.id_cita;
        END IF;
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_mantener_resultados_cita ON resultado;
CREATE TRIGGER trg_mantener_resultados_cita
    AFTER INSERT OR DELETE OR UPDATE OF id_cita ON resultado
    FOR EACH ROW
    EXECUTE FUNCTION fn_mantener_resultados_cita();

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_consulta') THEN
        GRANT SELECT ON bitacora_auditoria_resultados TO rol_consulta;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app') THEN
        GRANT SELECT, INSERT ON bitacora_auditoria_resultados TO rol_app;
        GRANT USAGE, SELECT ON SEQUENCE bitacora_auditoria_resultados_id_evento_seq TO rol_app;
    END IF;
END $$;

COMMIT;
