# Parte 4 (Ejercicios 4.3 y 4.4): Procedimientos Almacenados y Permisos `SECURITY DEFINER`
## Práctica 12 (ISC): Encapsulamiento Transaccional y Mínimo Privilegio
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Equipo de Trabajo:** Ian Andrew Aguilar García, Kevin Edú Vega Treviño, Alondra Quintanar Sánchez, Joel Sánchez Palma  
**Grupo:** `3CV2` — Ingeniería en Sistemas Computacionales (ESCOM IPN)  
**Semestre:** `2027-1`

---

## Ejercicio 4.3. Dos Procedimientos Almacenados en `PL/pgSQL`

Ambos procedimientos fueron declarados en la migración numerada [`migraciones/008-procedimientos-y-permisos.sql`](./migraciones/008-procedimientos-y-permisos.sql) y verificados en [`pruebas/03-disparadores-y-procedimientos.sql`](./pruebas/03-disparadores-y-procedimientos.sql).

### 1. Procedimiento 1: `sp_agendar_orden_y_cita` (Alta Integral Tocando 3 Tablas)

* **Operación real del dominio:** Registra en un solo paso atómico una orden médica nueva (`orden_medica`), vincula el arreglo de estudios solicitados por el médico (`orden_estudio`) y agenda la toma de muestra en laboratorio (`cita`).
* **Validaciones y atomicidad:** Verifica que el paciente exista, que su vigencia de derechos esté activa (`estatus_vigencia = TRUE`), que el arreglo de estudios no sea vacío y que cada `id_estudio` exista en el catálogo, además de activar las validaciones de horario laboral y anticipación (`15` a `30` días). Si falla cualquier validación en el paso 1, 2 o 3, `RAISE EXCEPTION` aborta la ejecución completa dejando las tres tablas exactamente como estaban.

```sql
CREATE OR REPLACE PROCEDURE sp_agendar_orden_y_cita(
    p_folio_orden VARCHAR(20),
    p_nss_paciente VARCHAR(15),
    p_medico_emisor VARCHAR(100),
    p_fecha_cita_medico DATE,
    p_fecha_hora_agendamiento TIMESTAMP WITH TIME ZONE,
    p_fecha_hora_laboratorio TIMESTAMP WITH TIME ZONE,
    p_estudios INT[]
)
LANGUAGE plpgsql AS $$
DECLARE
    v_vigente BOOLEAN;
    v_id_estudio INT;
BEGIN
    SELECT estatus_vigencia INTO v_vigente FROM paciente WHERE nss = p_nss_paciente;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Error al agendar: no existe paciente con NSS %', p_nss_paciente;
    END IF;
    IF v_vigente IS NOT TRUE THEN
        RAISE EXCEPTION 'Error al agendar: el derechohabiente % tiene vigencia de derechos suspendida', p_nss_paciente;
    END IF;
    IF p_estudios IS NULL OR COALESCE(array_length(p_estudios, 1), 0) = 0 THEN
        RAISE EXCEPTION 'Error al agendar: la orden % debe incluir al menos un estudio clinico', p_folio_orden;
    END IF;

    INSERT INTO orden_medica (folio_orden, fecha_cita_medico, medico_emisor, nss_paciente)
    VALUES (p_folio_orden, p_fecha_cita_medico, p_medico_emisor, p_nss_paciente);

    FOREACH v_id_estudio IN ARRAY p_estudios LOOP
        IF NOT EXISTS (SELECT 1 FROM estudio WHERE id_estudio = v_id_estudio) THEN
            RAISE EXCEPTION 'Error al agendar: el id_estudio % no existe en el catalogo institucional', v_id_estudio;
        END IF;
        INSERT INTO orden_estudio (folio_orden, id_estudio) VALUES (p_folio_orden, v_id_estudio);
    END LOOP;

    INSERT INTO cita (fecha_hora_agendamiento, fecha_hora_laboratorio, estatus_asistencia, folio_orden)
    VALUES (p_fecha_hora_agendamiento, p_fecha_hora_laboratorio, 'PROGRAMADA', p_folio_orden);
END;
$$;
```

#### Evidencia de Llamada Exitosa vs. Llamada Rechazada con Conteos Reales

```text
-- Conteos iniciales antes de invocar el procedimiento:
 ordenes_antes | prescripciones_antes | citas_antes 
---------------+----------------------+-------------
           220 |                  440 |         220

-- A) LLAMADA EXITOSA (paciente vigente 11000000001, 20 días de anticipación, estudios {1, 7}):
CALL sp_agendar_orden_y_cita(
    'ORD-2026-9001', '11000000001', 'Dra. Elena Martínez (Ced. 23456789)',
    DATE '2026-11-25', TIMESTAMPTZ '2026-11-01 09:00:00-06',
    TIMESTAMPTZ '2026-11-05 08:30:00-06', ARRAY[1, 7]
);

 ordenes_tras_exito | prescripciones_tras_exito | citas_tras_exito 
--------------------+---------------------------+------------------
                221 |                       442 |              221

-- B) LLAMADA RECHAZADA (paciente 11000000015 con vigencia suspendida):
CALL sp_agendar_orden_y_cita(
    'ORD-2026-9002', '11000000015', 'Dr. Roberto Gómez (Ced. 12345678)',
    DATE '2026-11-25', TIMESTAMPTZ '2026-11-01 09:00:00-06',
    TIMESTAMPTZ '2026-11-05 09:00:00-06', ARRAY[2]
);
-- Respuesta del gestor:
NOTICE:  [OK 4.3 RECHAZADA] Procedimiento aborto limpio: Error al agendar: el derechohabiente 11000000015 tiene vigencia de derechos suspendida
NOTICE:  [OK 4.3 ATOMICIDAD] Conteos intactos tras rechazo (221 ordenes, 442 prescripciones, 221 citas).
```

---

### 2. Procedimiento 2: `sp_registrar_resultado_validado` (`SECURITY DEFINER`, Toca 3 Tablas)

* **Operación real del dominio:** Emite un resultado clínico validado (`resultado`), actualiza el estatus de asistencia de la cita a `'ASISTIO'` si seguía en `'PROGRAMADA'`/`'CONFIRMADA'` (`cita`) y, cuando el contador derivado `cita.total_resultados_emitidos` alcanza el total de estudios prescritos en la orden, cierra automáticamente `orden_medica.estatus_orden = 'CONCLUIDA'`.
* Se declara con **`SECURITY DEFINER`** y **`SET search_path = public, pg_temp`** (buena práctica defensiva en PostgreSQL para impedir secuestro de objetos vía esquemas temporales cuando un procedimiento corre con privilegios elevados).

---

### 3. Notas de Portabilidad: ¿Qué Habría que Reescribir en MariaDB 11.8 (Gestor del Ejercicio 2.3)?

El lenguaje procedural **`PL/pgSQL` no es portable a MariaDB/MySQL** (que implementan una variante de **ANSI SQL/PSM**). Para llevar `sp_agendar_orden_y_cita` y `sp_registrar_resultado_validado` a MariaDB 11.8 habría que reescribir:

1. **Delimitador y encabezado:** Sustituir `LANGUAGE plpgsql AS $$ ... $$` por `DELIMITER // CREATE PROCEDURE nombre(IN p_folio VARCHAR(20), ...) BEGIN ... END // DELIMITER ;`.
2. **Arreglo `INT[]` y ciclo `FOREACH`:** MariaDB **no tiene tipo de dato arreglo nativo (`INT[]`)**; habría que recibir `p_estudios_json JSON` y recorrerlo con `JSON_LENGTH(p_estudios_json)` + `JSON_EXTRACT()` en un ciclo `WHILE` (o usar `JSON_TABLE` en MariaDB 10.6+).
3. **Verificación `IF NOT FOUND`:** En SQL/PSM no existe la variable implícita `FOUND` tras un `SELECT INTO`; debe declararse `DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_no_encontrado = 1;` o evaluar `IF v_vigente IS NULL`.
4. **Manejo de errores y atomicidad:** Cambiar `RAISE EXCEPTION '...', var;` por `SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '...';` y declarar explícitamente `DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;` junto con `START TRANSACTION; ... COMMIT;`, porque en MariaDB con `autocommit = 1` una falla a mitad de un procedimiento **no revierte automáticamente** los `INSERT` previos si no se abrió una transacción explícita.
5. **Contexto de ejecución (`SECURITY DEFINER`):** En MariaDB se escribe `SQL SECURITY DEFINER` antes de `BEGIN` (y es el comportamiento por omisión, al revés de PostgreSQL donde el valor por omisión es `SECURITY INVOKER`).

---

## Ejercicio 4.4. Permisos sobre Procedimientos (`SECURITY DEFINER`) y Matriz Actualizada

En [`migraciones/008-procedimientos-y-permisos.sql`](./migraciones/008-procedimientos-y-permisos.sql) se aplicó encapsulamiento estricto sobre la tabla clínica más delicada (`resultado`):

```sql
REVOKE INSERT, UPDATE, DELETE ON TABLE resultado FROM rol_app;
REVOKE ALL ON PROCEDURE sp_registrar_resultado_validado(INT, INT, VARCHAR, VARCHAR, VARCHAR, TEXT) FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE sp_registrar_resultado_validado(INT, INT, VARCHAR, VARCHAR, VARCHAR, TEXT) TO rol_app;
```

### Demostración Real en PostgreSQL con `SET ROLE rol_app`

1. **Intento de escritura directa sobre `resultado` por `rol_app` (DENEGADO):**
```text
SET LOCAL ROLE rol_app;
INSERT INTO resultado (valor_obtenido, unidad_medida, id_cita, id_estudio)
VALUES ('190.0', 'mg/dL', 2, 3);
-- Respuesta de PostgreSQL:
ERROR:  permission denied for table resultado
```

2. **Llamada al procedimiento `SECURITY DEFINER` por el mismo `rol_app` (PERMITIDO):**
```text
SET LOCAL ROLE rol_app;
CALL sp_registrar_resultado_validado(
    2, 3, '176.5', 'mg/dL', '< 200.0',
    'Capturado por rol_app via procedimiento SECURITY DEFINER'
);
RESET ROLE;

SELECT c.id_cita, c.total_resultados_emitidos, o.folio_orden, o.estatus_orden
FROM cita c JOIN orden_medica o ON c.folio_orden = o.folio_orden
WHERE c.id_cita = 2;

 id_cita | total_resultados_emitidos |  folio_orden  | estatus_orden 
---------+---------------------------+---------------+---------------
       2 |                         2 | ORD-2026-0002 | CONCLUIDA
(1 row)
```

### Matriz de Permisos Actualizada (Evolución respecto a la Práctica 4)

| Objeto Relacional | Tipo | `rol_consulta` (`usr_consulta`) | `rol_app` (`usr_app`) | `rol_admin_bd` (`usr_admin`) | Cambio aplicado en Prácticas 9–12 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `paciente` | Tabla | *(Sin acceso — `REVOKE SELECT`)* | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` | Se retiró `SELECT` directo a `rol_consulta` (Ej. 2.2). |
| `paciente_telefono` | Tabla | *(Sin acceso — `REVOKE SELECT`)* | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` | Se retiró `SELECT` directo con PII a `rol_consulta` (Ej. 2.2). |
| `orden_medica` | Tabla | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` | Se conserva para consultas y cierres. |
| `cita` | Tabla | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` | Incluye columna derivada `total_resultados_emitidos`. |
| `orden_estudio` | Tabla | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` | Sin cambio. |
| `resultado` | Tabla | `SELECT` | **`SELECT` únicamente** (`REVOKE INSERT, UPDATE, DELETE`) | `ALL PRIVILEGES` | **Escritura directa revocada a `rol_app`** (Ej. 4.4). |
| `estudio`, `prueba_*` | Tablas catálogo | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` | Sin cambio. |
| `cita_historico_archivo` | Tabla histórica | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` | Nueva tabla para lote transaccional (Ej. 2.4). |
| `bitacora_auditoria_resultados` | Tabla auditoría | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` | Nueva bitácora poblada por trigger `AFTER` (Ej. 4.2). |
| `vw_padron_pacientes_publico` | Vista seguridad | **`SELECT`** | `SELECT` | `ALL PRIVILEGES` | Sustituye lectura directa de `paciente` para `rol_consulta` (Ej. 2.2). |
| `vw_reporte_expediente_laboratorio` | Vista reporte | `SELECT` | `SELECT` | `ALL PRIVILEGES` | Nueva vista de reunión de 6 tablas (Ej. 2.2). |
| `vw_citas_ventanilla` | Vista actualizable | *(Sin acceso)* | `SELECT, UPDATE` | `ALL PRIVILEGES` | Nueva vista actualizable con `CHECK OPTION` (Ej. 2.2). |
| `sp_agendar_orden_y_cita` | Procedimiento | *(Sin acceso)* | **`EXECUTE`** | `EXECUTE` | Nuevo procedimiento transaccional (Ej. 4.3). |
| `sp_registrar_resultado_validado` | Procedimiento (`SECURITY DEFINER`) | *(Sin acceso)* | **`EXECUTE`** | `EXECUTE` | **Única vía autorizada de escritura en `resultado` para `rol_app`** (Ej. 4.4). |
