-- ==============================================================================
-- Prácticas 9–12 — Parte 4 (Ejercicios 4.3 y 4.4):
-- Procedimientos almacenados PL/pgSQL y encapsulamiento con SECURITY DEFINER
-- Migración 008: sp_agendar_orden_y_cita, sp_registrar_resultado_validado y REVOKE/GRANT
-- ==============================================================================

BEGIN;

-- ------------------------------------------------------------------------------
-- 1. PROCEDIMIENTO 1: sp_agendar_orden_y_cita
--    Toca 3 tablas (orden_medica, orden_estudio, cita), valida existencia y
--    vigencia activa del paciente, lista no vacía de estudios válidos y delega
--    validación temporal al esquema/disparadores. Si cualquier paso falla, la
--    ejecución aborta de forma atómica dejando la base intacta.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_agendar_orden_y_cita(
    p_folio_orden VARCHAR(20),
    p_nss_paciente VARCHAR(15),
    p_medico_emisor VARCHAR(100),
    p_fecha_cita_medico DATE,
    p_fecha_hora_agendamiento TIMESTAMP WITH TIME ZONE,
    p_fecha_hora_laboratorio TIMESTAMP WITH TIME ZONE,
    p_estudios INT[]
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_vigente BOOLEAN;
    v_id_estudio INT;
BEGIN
    -- Validar existencia y vigencia activa del derechohabiente
    SELECT estatus_vigencia
      INTO v_vigente
      FROM paciente
     WHERE nss = p_nss_paciente;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Error al agendar: no existe paciente con NSS %', p_nss_paciente;
    END IF;

    IF v_vigente IS NOT TRUE THEN
        RAISE EXCEPTION 'Error al agendar: el derechohabiente % tiene vigencia de derechos suspendida', p_nss_paciente;
    END IF;

    -- Validar que se indique al menos un estudio clínico existente
    IF p_estudios IS NULL OR COALESCE(array_length(p_estudios, 1), 0) = 0 THEN
        RAISE EXCEPTION 'Error al agendar: la orden % debe incluir al menos un estudio clinico', p_folio_orden;
    END IF;

    -- 1) Registrar la orden médica
    INSERT INTO orden_medica (folio_orden, fecha_cita_medico, medico_emisor, nss_paciente)
    VALUES (p_folio_orden, p_fecha_cita_medico, p_medico_emisor, p_nss_paciente);

    -- 2) Vincular cada estudio solicitado en orden_estudio
    FOREACH v_id_estudio IN ARRAY p_estudios LOOP
        IF NOT EXISTS (SELECT 1 FROM estudio WHERE id_estudio = v_id_estudio) THEN
            RAISE EXCEPTION 'Error al agendar: el id_estudio % no existe en el catalogo institucional', v_id_estudio;
        END IF;

        INSERT INTO orden_estudio (folio_orden, id_estudio)
        VALUES (p_folio_orden, v_id_estudio);
    END LOOP;

    -- 3) Programar la cita de laboratorio (valida horario laboral y anticipación 15..30 días)
    INSERT INTO cita (fecha_hora_agendamiento, fecha_hora_laboratorio, estatus_asistencia, folio_orden)
    VALUES (p_fecha_hora_agendamiento, p_fecha_hora_laboratorio, 'PROGRAMADA', p_folio_orden);
END;
$$;

-- ------------------------------------------------------------------------------
-- 2. PROCEDIMIENTO 2 (SECURITY DEFINER — Ejercicio 4.4):
--    sp_registrar_resultado_validado
--    Toca 3 tablas (resultado, cita, orden_medica), valida reglas clínicas y
--    permite que rol_app registre resultados únicamente a través de esta interfaz
--    controlada tras revocarle INSERT/UPDATE/DELETE directos sobre resultado.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_registrar_resultado_validado(
    p_id_cita INT,
    p_id_estudio INT,
    p_valor_obtenido VARCHAR(100),
    p_unidad_medida VARCHAR(30),
    p_rango_referencia VARCHAR(100),
    p_observaciones TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_folio dom_folio_orden;
    v_prescritos INT;
    v_emitidos INT;
BEGIN
    IF p_valor_obtenido IS NULL OR LENGTH(TRIM(p_valor_obtenido)) = 0 THEN
        RAISE EXCEPTION 'El valor obtenido del resultado clinico no puede estar vacio';
    END IF;

    SELECT folio_orden
      INTO v_folio
      FROM cita
     WHERE id_cita = p_id_cita;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe la cita con id_cita = %', p_id_cita;
    END IF;

    -- 1) Insertar resultado (dispara trg_validar_emision_resultado, auditoría y contador derivado)
    INSERT INTO resultado (
        valor_obtenido, unidad_medida, rango_referencia, observaciones, id_cita, id_estudio
    ) VALUES (
        TRIM(p_valor_obtenido),
        NULLIF(TRIM(COALESCE(p_unidad_medida, '')), ''),
        NULLIF(TRIM(COALESCE(p_rango_referencia, '')), ''),
        COALESCE(NULLIF(TRIM(COALESCE(p_observaciones, '')), ''), 'Validado mediante sp_registrar_resultado_validado'),
        p_id_cita,
        p_id_estudio
    );

    -- 2) Si la cita estaba CONFIRMADA o PROGRAMADA al capturar muestra, marcar ASISTIO
    UPDATE cita
       SET estatus_asistencia = 'ASISTIO'
     WHERE id_cita = p_id_cita
       AND estatus_asistencia IN ('PROGRAMADA', 'CONFIRMADA');

    -- 3) Si todos los estudios prescritos en la orden ya tienen resultado, cerrar orden como CONCLUIDA
    SELECT COUNT(*) INTO v_prescritos FROM orden_estudio WHERE folio_orden = v_folio;
    SELECT total_resultados_emitidos INTO v_emitidos FROM cita WHERE id_cita = p_id_cita;

    IF v_emitidos >= v_prescritos THEN
        UPDATE orden_medica
           SET estatus_orden = 'CONCLUIDA'
         WHERE folio_orden = v_folio;
    END IF;
END;
$$;

-- ------------------------------------------------------------------------------
-- 3. EJERCICIO 4.4: REVOCAR ESCRITURA DIRECTA EN resultado A rol_app Y OTORGAR
--    EXCLUSIVAMENTE EXECUTE SOBRE EL PROCEDIMIENTO SECURITY DEFINER
-- ------------------------------------------------------------------------------
REVOKE ALL ON PROCEDURE sp_agendar_orden_y_cita(VARCHAR, VARCHAR, VARCHAR, DATE, TIMESTAMPTZ, TIMESTAMPTZ, INT[]) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_registrar_resultado_validado(INT, INT, VARCHAR, VARCHAR, VARCHAR, TEXT) FROM PUBLIC;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app') THEN
        -- Retirar permiso directo de escritura en la tabla crítica resultado
        REVOKE INSERT, UPDATE, DELETE ON TABLE resultado FROM rol_app;

        -- Otorgar EXECUTE sobre los procedimientos almacenados
        GRANT EXECUTE ON PROCEDURE sp_agendar_orden_y_cita(VARCHAR, VARCHAR, VARCHAR, DATE, TIMESTAMPTZ, TIMESTAMPTZ, INT[]) TO rol_app;
        GRANT EXECUTE ON PROCEDURE sp_registrar_resultado_validado(INT, INT, VARCHAR, VARCHAR, VARCHAR, TEXT) TO rol_app;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_admin_bd') THEN
        GRANT EXECUTE ON PROCEDURE sp_agendar_orden_y_cita(VARCHAR, VARCHAR, VARCHAR, DATE, TIMESTAMPTZ, TIMESTAMPTZ, INT[]) TO rol_admin_bd;
        GRANT EXECUTE ON PROCEDURE sp_registrar_resultado_validado(INT, INT, VARCHAR, VARCHAR, VARCHAR, TEXT) TO rol_admin_bd;
    END IF;
END $$;

COMMIT;
