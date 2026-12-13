-- ==============================================================================
-- Prácticas 9–12 — Parte 4 (Ejercicios 4.2, 4.3 y 4.4):
-- Suite automatizada de pruebas positivas y negativas para disparadores,
-- procedimientos almacenados y permisos SECURITY DEFINER.
-- Termina con código de error distinto de cero si cualquier aserción falla.
-- ==============================================================================

\set ON_ERROR_STOP on

\echo '========================================================================'
\echo ' [PARTE 4.2] PRUEBAS DE DISPARADORES (NEGOCIO, AUDITORIA Y DERIVADO)'
\echo '========================================================================'

BEGIN;

-- Verificar punto de partida coherente: 0 citas descuadradas entre cita.total_resultados_emitidos y COUNT(resultado)
SELECT COUNT(*) AS citas_descuadradas_iniciales
FROM cita c
WHERE c.total_resultados_emitidos <> (
    SELECT COUNT(*) FROM resultado r WHERE r.id_cita = c.id_cita
);

-- 1A) Prueba NEGATIVA (debe actuar y rechazar) de trg_validar_emision_resultado:
--     En cita 4 ('NO_ASISTIO') o con estudio no prescrito (estudio 15 en cita 2)
DO $$
BEGIN
    BEGIN
        INSERT INTO resultado (valor_obtenido, unidad_medida, id_cita, id_estudio)
        VALUES ('110.0', 'mg/dL', 4, 5);
        RAISE EXCEPTION 'FALLO: trg_validar_emision_resultado permitio insertar en cita NO_ASISTIO';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM LIKE 'FALLO:%' THEN RAISE; END IF;
            RAISE NOTICE '[OK 4.2-1a NEGATIVA] Rechazo en cita NO_ASISTIO: %', SQLERRM;
    END;

    BEGIN
        INSERT INTO resultado (valor_obtenido, unidad_medida, id_cita, id_estudio)
        VALUES ('Negativo', 'cualitativo', 2, 15);
        RAISE EXCEPTION 'FALLO: trg_validar_emision_resultado permitio estudio no prescrito';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM LIKE 'FALLO:%' THEN RAISE; END IF;
            RAISE NOTICE '[OK 4.2-1b NEGATIVA] Rechazo por estudio no prescrito: %', SQLERRM;
    END;
END $$;

-- 1B, 2 y 3) Prueba POSITIVA (no rechaza en BEFORE, registra en bitácora AFTER y
--            actualiza columna derivada en INSERT, UPDATE y DELETE):
--            La cita 2 ('ASISTIO', ORD-2026-0002) tiene prescritos {2, 3} y solo
--            tiene emitido el 2; insertamos el estudio 3, lo editamos y lo borramos.
SELECT id_cita, estatus_asistencia, total_resultados_emitidos AS contador_antes
FROM cita WHERE id_cita = 2;

INSERT INTO resultado (valor_obtenido, unidad_medida, rango_referencia, observaciones, id_cita, id_estudio)
VALUES ('178.4', 'mg/dL', '< 200.0', 'Colesterol total normal', 2, 3);

SELECT id_cita, total_resultados_emitidos AS contador_tras_insert
FROM cita WHERE id_cita = 2;

UPDATE resultado
   SET valor_obtenido = '181.0',
       observaciones  = 'Recalibracion control interno'
 WHERE id_cita = 2 AND id_estudio = 3;

DELETE FROM resultado
 WHERE id_cita = 2 AND id_estudio = 3;

SELECT id_cita, total_resultados_emitidos AS contador_tras_delete
FROM cita WHERE id_cita = 2;

-- Mostrar los 3 eventos registrados por trg_auditoria_resultado (INSERT, UPDATE, DELETE)
SELECT operacion,
       id_cita,
       usuario_sesion,
       valores_anteriores->>'valor_obtenido' AS valor_antes,
       valores_nuevos->>'valor_obtenido' AS valor_despues
FROM bitacora_auditoria_resultados
WHERE id_cita = 2
ORDER BY id_evento ASC;

-- Comprobar con aserción que 0 citas quedaron descuadradas tras INSERT, UPDATE y DELETE
DO $$
DECLARE
    v_descuadradas INT;
    v_eventos INT;
BEGIN
    SELECT COUNT(*) INTO v_descuadradas
    FROM cita c
    WHERE c.total_resultados_emitidos <> (
        SELECT COUNT(*) FROM resultado r WHERE r.id_cita = c.id_cita
    );
    IF v_descuadradas <> 0 THEN
        RAISE EXCEPTION 'FALLO: % citas quedaron descuadradas en total_resultados_emitidos', v_descuadradas;
    END IF;

    SELECT COUNT(*) INTO v_eventos FROM bitacora_auditoria_resultados WHERE id_cita = 2;
    IF v_eventos <> 3 THEN
        RAISE EXCEPTION 'FALLO: Se esperaban 3 eventos de auditoria y hay %', v_eventos;
    END IF;
    RAISE NOTICE '[OK 4.2] 0 citas descuadradas y 3 eventos auditados (INSERT, UPDATE, DELETE).';
END $$;

ROLLBACK;

\echo '========================================================================'
\echo ' [PARTE 4.3] PRUEBAS DE PROCEDIMIENTOS ALMACENADOS (EXITOSA Y RECHAZADA)'
\echo '========================================================================'

BEGIN;

SELECT
    (SELECT COUNT(*) FROM orden_medica) AS ordenes_antes,
    (SELECT COUNT(*) FROM orden_estudio) AS prescripciones_antes,
    (SELECT COUNT(*) FROM cita) AS citas_antes;

-- 4.3-A) Llamada EXITOSA a sp_agendar_orden_y_cita (paciente vigente 11000000001, 20 días anticipación)
CALL sp_agendar_orden_y_cita(
    'ORD-2026-9001',
    '11000000001',
    'Dra. Elena Martínez (Ced. 23456789)',
    DATE '2026-11-25',
    TIMESTAMPTZ '2026-11-01 09:00:00-06',
    TIMESTAMPTZ '2026-11-05 08:30:00-06',
    ARRAY[1, 7]
);

SELECT
    (SELECT COUNT(*) FROM orden_medica) AS ordenes_tras_exito,
    (SELECT COUNT(*) FROM orden_estudio) AS prescripciones_tras_exito,
    (SELECT COUNT(*) FROM cita) AS citas_tras_exito;

-- 4.3-B) Llamada RECHAZADA a sp_agendar_orden_y_cita (paciente 11000000015 sin vigencia)
--        Usamos subtransacción (EXCEPTION block) para comprobar que la base queda idéntica:
DO $$
DECLARE
    v_ord_antes INT;
    v_ord_despues INT;
BEGIN
    SELECT COUNT(*) INTO v_ord_antes FROM orden_medica;
    BEGIN
        CALL sp_agendar_orden_y_cita(
            'ORD-2026-9002',
            '11000000015',
            'Dr. Roberto Gómez (Ced. 12345678)',
            DATE '2026-11-25',
            TIMESTAMPTZ '2026-11-01 09:00:00-06',
            TIMESTAMPTZ '2026-11-05 09:00:00-06',
            ARRAY[2]
        );
        RAISE EXCEPTION 'FALLO: sp_agendar_orden_y_cita debio rechazar paciente sin vigencia';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM LIKE 'FALLO:%' THEN RAISE; END IF;
            RAISE NOTICE '[OK 4.3 RECHAZADA] Procedimiento aborto limpio: %', SQLERRM;
    END;
    SELECT COUNT(*) INTO v_ord_despues FROM orden_medica;
    IF v_ord_antes <> v_ord_despues THEN
        RAISE EXCEPTION 'FALLO: El conteo de orden_medica cambio tras llamada fallida (% vs %)', v_ord_antes, v_ord_despues;
    END IF;
    RAISE NOTICE '[OK 4.3 ATOMICIDAD] Conteos intactos tras rechazo (% ordenes).', v_ord_despues;
END $$;

ROLLBACK;

\echo '========================================================================'
\echo ' [PARTE 4.4] PRUEBA DE PERMISOS CON rol_app Y SECURITY DEFINER'
\echo '========================================================================'

BEGIN;

-- 4.4-A) Demostrar que rol_app YA NO PUEDE escribir directamente en la tabla resultado
DO $$
BEGIN
    EXECUTE 'SET LOCAL ROLE rol_app';
    BEGIN
        INSERT INTO resultado (valor_obtenido, unidad_medida, id_cita, id_estudio)
        VALUES ('190.0', 'mg/dL', 2, 3);
        RAISE EXCEPTION 'FALLO DE PERMISOS: rol_app pudo hacer INSERT directo en resultado';
    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE '[OK 4.4 DENEGADO DIRECTO] Escritura directa en resultado bloqueada para rol_app: %', SQLERRM;
    END;
    EXECUTE 'RESET ROLE';
END $$;

-- 4.4-B) Demostrar que el mismo rol_app SÍ PUEDE modificar resultado invocando
--        CALL sp_registrar_resultado_validado(...) con SECURITY DEFINER
SET LOCAL ROLE rol_app;
CALL sp_registrar_resultado_validado(
    2,
    3,
    '176.5',
    'mg/dL',
    '< 200.0',
    'Capturado por rol_app via procedimiento SECURITY DEFINER'
);
RESET ROLE;

-- Verificar que el resultado quedó guardado, el contador derivado subió a 2 y la orden pasó a CONCLUIDA
SELECT c.id_cita,
       c.total_resultados_emitidos,
       o.folio_orden,
       o.estatus_orden
FROM cita c
JOIN orden_medica o ON c.folio_orden = o.folio_orden
WHERE c.id_cita = 2;

DO $$
DECLARE
    v_cont INT;
    v_est VARCHAR(30);
BEGIN
    SELECT c.total_resultados_emitidos, o.estatus_orden
      INTO v_cont, v_est
      FROM cita c
      JOIN orden_medica o ON c.folio_orden = o.folio_orden
     WHERE c.id_cita = 2;

    IF v_cont <> 2 OR v_est <> 'CONCLUIDA' THEN
        RAISE EXCEPTION 'FALLO 4.4: Estado inesperado tras CALL (contador=%, estatus_orden=%)', v_cont, v_est;
    END IF;
    RAISE NOTICE '[OK 4.4 SECURITY DEFINER] rol_app registro resultado validado (contador=%, estatus_orden=%).', v_cont, v_est;
END $$;

ROLLBACK;
