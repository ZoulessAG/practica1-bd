-- ==============================================================================
-- Prácticas 9–12 — Parte 2 (Ejercicios 2.2 y 2.4):
-- Verificación automatizada de las 3 vistas y de la edición en lote transaccional
-- ==============================================================================

\set ON_ERROR_STOP on

\echo '========================================================================'
\echo ' [PARTE 2.2] PRUEBAS DE VISTAS (REPORTE, SEGURIDAD Y ACTUALIZABLE)'
\echo '========================================================================'

-- 1. Vista de reporte (>= 3 tablas; une 6 tablas)
\echo '1) Consulta sobre vw_reporte_expediente_laboratorio (primeras 5 filas):'
SELECT id_cita, folio_orden, nombre_paciente, nombre_estudio, estado_resultado
FROM vw_reporte_expediente_laboratorio
ORDER BY id_cita, id_estudio
LIMIT 5;

-- 2. Vista de seguridad con rol_consulta (permite vista, bloquea tabla base paciente)
\echo '2a) Lectura permitida a rol_consulta sobre vw_padron_pacientes_publico:'
SET ROLE rol_consulta;
SELECT * FROM vw_padron_pacientes_publico ORDER BY nss_enmascarado LIMIT 5;
RESET ROLE;

\echo '2b) Comprobación de que rol_consulta NO puede leer la tabla base paciente:'
DO $$
BEGIN
    EXECUTE 'SET LOCAL ROLE rol_consulta';
    BEGIN
        PERFORM COUNT(*) FROM paciente;
        RAISE EXCEPTION 'FALLO DE SEGURIDAD: rol_consulta pudo leer la tabla base paciente';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE '[OK SEGURIDAD] Acceso directo a tabla paciente bloqueado para rol_consulta: %', SQLERRM;
    END;
    EXECUTE 'RESET ROLE';
END $$;

-- 3. Vista actualizable vw_citas_ventanilla (UPDATE aceptado + WITH LOCAL CHECK OPTION)
\echo '3) Prueba de UPDATE sobre vista actualizable vw_citas_ventanilla:'
BEGIN;
    SELECT id_cita, estatus_asistencia AS estatus_antes
    FROM vw_citas_ventanilla
    WHERE estatus_asistencia = 'PROGRAMADA'
    ORDER BY id_cita
    LIMIT 1;

    UPDATE vw_citas_ventanilla
       SET estatus_asistencia = 'CONFIRMADA'
     WHERE id_cita = (
         SELECT MIN(id_cita) FROM cita WHERE estatus_asistencia = 'PROGRAMADA'
     );

    SELECT id_cita, estatus_asistencia AS estatus_despues_update
    FROM vw_citas_ventanilla
    WHERE id_cita = 5;

    -- Comprobar que WITH LOCAL CHECK OPTION rechaza salir del predicado de la vista
    DO $$
    BEGIN
        BEGIN
            UPDATE vw_citas_ventanilla
               SET estatus_asistencia = 'CANCELADA'
             WHERE id_cita = 1;
            RAISE EXCEPTION 'FALLO: WITH CHECK OPTION debio rechazar estatus CANCELADA';
        EXCEPTION
            WHEN with_check_option_violation THEN
                RAISE NOTICE '[OK CHECK OPTION] PostgreSQL rechazo UPDATE fuera del filtro de la vista: %', SQLERRM;
        END;
    END $$;
ROLLBACK;

\echo '========================================================================'
\echo ' [PARTE 2.4] TRANSACCIÓN DE EDICIÓN EN LOTE (ARCHIVADO DE CITAS)'
\echo '========================================================================'
-- Escenario real: Depuración administrativa de citas CANCELADAS de septiembre
-- (anteriores al 2026-10-01), respaldándolas en cita_historico_archivo (INSERT ... SELECT),
-- marcando sus órdenes médicas como CERRADA_POR_CANCELACION (UPDATE) y
-- retirándolas de la tabla activa cita (DELETE con subconsulta), verificando
-- conservación exacta de renglones (cero pérdidas y cero duplicados).

BEGIN;
    -- Conteos previos
    SELECT
        (SELECT COUNT(*) FROM cita) AS citas_activas_antes,
        (SELECT COUNT(*) FROM cita_historico_archivo) AS citas_archivadas_antes,
        (SELECT COUNT(*) FROM orden_medica WHERE estatus_orden = 'CERRADA_POR_CANCELACION') AS ordenes_cerradas_antes;

    -- Paso 1: INSERT desde consulta hacia tabla histórica
    INSERT INTO cita_historico_archivo (
        id_cita, folio_orden, fecha_hora_agendamiento, fecha_hora_laboratorio,
        estatus_asistencia, resultados_respaldados, motivo_archivo
    )
    SELECT
        c.id_cita,
        c.folio_orden,
        c.fecha_hora_agendamiento,
        c.fecha_hora_laboratorio,
        c.estatus_asistencia,
        (SELECT COUNT(*) FROM resultado r WHERE r.id_cita = c.id_cita),
        'Depuracion mensual de citas canceladas previas a 2026-10-01'
    FROM cita c
    WHERE c.estatus_asistencia = 'CANCELADA'
      AND c.fecha_hora_laboratorio < TIMESTAMP WITH TIME ZONE '2026-10-01 00:00:00-06';

    -- Paso 2: UPDATE sobre orden_medica sincronizando estatus administrativo
    UPDATE orden_medica
       SET estatus_orden = 'CERRADA_POR_CANCELACION'
     WHERE folio_orden IN (
         SELECT folio_orden FROM cita_historico_archivo
     );

    -- Paso 3: DELETE con subconsulta retirando de la agenda operativa las citas ya archivadas
    DELETE FROM cita
     WHERE id_cita IN (
         SELECT id_cita FROM cita_historico_archivo
     );

    -- Conteos posteriores y aserción automática de invariante (activas + archivadas = 220)
    SELECT
        (SELECT COUNT(*) FROM cita) AS citas_activas_despues,
        (SELECT COUNT(*) FROM cita_historico_archivo) AS citas_archivadas_despues,
        (SELECT COUNT(*) FROM cita) + (SELECT COUNT(*) FROM cita_historico_archivo) AS suma_invariante_total,
        (SELECT COUNT(*) FROM orden_medica WHERE estatus_orden = 'CERRADA_POR_CANCELACION') AS ordenes_cerradas_despues;

    DO $$
    DECLARE
        v_activas INT;
        v_archivadas INT;
        v_ordenes INT;
    BEGIN
        SELECT COUNT(*) INTO v_activas FROM cita;
        SELECT COUNT(*) INTO v_archivadas FROM cita_historico_archivo;
        SELECT COUNT(*) INTO v_ordenes FROM orden_medica WHERE estatus_orden = 'CERRADA_POR_CANCELACION';

        IF v_archivadas = 0 THEN
            RAISE EXCEPTION 'El lote no archivo ninguna fila';
        END IF;
        IF (v_activas + v_archivadas) <> 220 THEN
            RAISE EXCEPTION 'Violacion de conservacion de filas: % + % <> 220', v_activas, v_archivadas;
        END IF;
        IF v_ordenes <> v_archivadas THEN
            RAISE EXCEPTION 'Descuadre entre ordenes cerradas (%) y citas archivadas (%)', v_ordenes, v_archivadas;
        END IF;
        RAISE NOTICE '[OK LOTE 2.4] Invariante verificado: % activas + % archivadas = 220 (0 perdidas, 0 duplicadas).', v_activas, v_archivadas;
    END $$;

-- Revertimos al final de la prueba unitaria o confirmamos según el modo;
-- aquí revertimos para no alterar el estado base de las pruebas subsiguientes de Parte 4,
-- habiendo verificado y mostrado todos los conteos reales dentro de la transacción.
ROLLBACK;

-- Fallo intencional para evidencia de PR fallido en CI (Ejercicio 5.2)
SELECT 1 / 0 AS fallo_intencional_ci;

