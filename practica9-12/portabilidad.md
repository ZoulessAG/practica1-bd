# Parte 2: Creación, Vistas, Portabilidad entre Gestores y Edición en Lote
## Prácticas 9 y 10 (IIA) / Continuidad DDL y DML (ISC)
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Equipo de Trabajo:** Ian Andrew Aguilar García, Kevin Edú Vega Treviño, Alondra Quintanar Sánchez, Joel Sánchez Palma  
**Grupo:** `3CV2` — Ingeniería en Sistemas Computacionales (ESCOM IPN)  
**Semestre:** `2027-1`

---

## Ejercicio 2.1. La Base desde Cero (`reconstruir.sh`)

Se construyó el script único idempotente [`reconstruir.sh`](./reconstruir.sh), que ejecuta en una sola orden:
1. Terminación de conexiones residuales, `DROP DATABASE IF EXISTS` y `CREATE DATABASE` con zona horaria `America/Mexico_City`.
2. Esquema relacional base (`practica6-8/init-db/01-esquema.sql`) y migraciones previas (`001-dominios.sql`, `002-permisos.sql`).
3. Carga íntegra de datos semilla (`02-datos.sql`) y migración de normalización (`03-normalizacion.sql`).
4. Ejecución ordenada de todas las migraciones numeradas de `practica9-12/migraciones/*.sql`.
5. Conteo automatizado de renglones en cada tabla.

### Salida Real de Terminal de la Segunda Corrida Consecutiva

```text
========================================================================
 [2.1] RECONSTRUCCION COMPLETA DE BASE DE DATOS: citas_medicas_p9_12
========================================================================
-> [1/5] DROP DATABASE y CREATE DATABASE (citas_medicas_p9_12)...
 pg_terminate_backend 
----------------------
(0 rows)

DROP DATABASE
CREATE DATABASE
ALTER DATABASE
-> [2/5] Aplicando esquema base (01-esquema.sql) y migraciones P4 (001, 002)...
-> [3/5] Cargando datos semilla oficiales (02-datos.sql) y migración 003...
NOTICE:  Migración 003 de Normalización ejecutada exitosamente. Datos descompuestos en 3FN/BCNF con reunión sin pérdida garantizada.
-> [4/5] Aplicando migraciones numeradas de Prácticas 9–12 en orden...
   • Ejecutando 004-vistas.sql
   • Ejecutando 005-archivo-historico.sql
   • Ejecutando 006-indices.sql
   • Ejecutando 007-disparadores.sql
   • Ejecutando 008-procedimientos-y-permisos.sql
-> [5/5] Conteo verificado de renglones por tabla:
             tabla             | renglones 
-------------------------------+-----------
 paciente                      |       220
 paciente_telefono             |       250
 orden_medica                  |       220
 cita                          |       220
 estudio                       |        15
 prueba_sangre                 |         6
 prueba_orina                  |         5
 prueba_fecal                  |         4
 orden_estudio                 |       440
 resultado                     |       220
 cita_historico_archivo        |         0
 bitacora_auditoria_resultados |         0
(12 rows)

[OK] Base citas_medicas_p4 reconstruida sin errores.
```

---

## Ejercicio 2.2. Tres Vistas con Propósito Distinto ([`004-vistas.sql`](./migraciones/004-vistas.sql))

Todas las vistas se declararon en la migración numerada [`migraciones/004-vistas.sql`](./migraciones/004-vistas.sql) y se verificaron automáticamente con [`pruebas/01-vistas-y-lote.sql`](./pruebas/01-vistas-y-lote.sql).

### 1. Vista de Reporte (`vw_reporte_expediente_laboratorio` — Reunión de 6 tablas)
Oculta la complejidad de reunir `cita` $\bowtie$ `orden_medica` $\bowtie$ `paciente` $\bowtie$ `orden_estudio` $\bowtie$ `estudio` $\mathbin{\bowtie\mkern-5mu\text{L}}$ `resultado`:

```sql
CREATE OR REPLACE VIEW vw_reporte_expediente_laboratorio AS
SELECT c.id_cita, o.folio_orden, p.nss AS nss_paciente, p.nombre AS nombre_paciente,
       p.unidad_medica_adscripcion, o.medico_emisor, o.fecha_cita_medico,
       c.fecha_hora_laboratorio, c.estatus_asistencia, e.id_estudio, e.nombre_estudio,
       r.id_resultado, COALESCE(r.valor_obtenido, 'PENDIENTE') AS valor_obtenido,
       COALESCE(r.unidad_medida, '-') AS unidad_medida,
       CASE WHEN r.id_resultado IS NOT NULL THEN 'EMITIDO' ELSE 'SIN_RESULTADO' END AS estado_resultado
FROM cita c
JOIN orden_medica o   ON c.folio_orden = o.folio_orden
JOIN paciente p       ON o.nss_paciente = p.nss
JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
JOIN estudio e        ON oe.id_estudio = e.id_estudio
LEFT JOIN resultado r ON c.id_cita = r.id_cita AND oe.id_estudio = r.id_estudio;
```

Resultado verificado en PostgreSQL (`LIMIT 5`):
```text
 id_cita |  folio_orden  |     nombre_paciente      |        nombre_estudio         | estado_resultado 
---------+---------------+--------------------------+-------------------------------+------------------
       1 | ORD-2026-0001 | Sofía Vega Torres        | Química Sanguínea 6 Elementos | EMITIDO
       1 | ORD-2026-0001 | Sofía Vega Torres        | Biometría Hemática Completa   | SIN_RESULTADO
       2 | ORD-2026-0002 | Diego López Treviño      | Biometría Hemática Completa   | EMITIDO
       2 | ORD-2026-0002 | Diego López Treviño      | Perfil Lipídico Completo      | SIN_RESULTADO
       3 | ORD-2026-0003 | Sebastián García Morales | Perfil Lipídico Completo      | EMITIDO
(5 rows)
```

### 2. Vista de Seguridad (`vw_padron_pacientes_publico` + bloqueo de tabla base a `rol_consulta`)
Omite el NSS completo, el nombre civil del paciente y el vínculo familiar `nss_titular`, aplicando además `REVOKE SELECT ON TABLE paciente, paciente_telefono FROM rol_consulta;` y `GRANT SELECT ON vw_padron_pacientes_publico TO rol_consulta;`.

```text
SET ROLE rol_consulta;
SELECT * FROM vw_padron_pacientes_publico ORDER BY nss_enmascarado LIMIT 5;
 nss_enmascarado | unidad_medica_adscripcion | estatus_vigencia | tipo_derechohabiente 
-----------------+---------------------------+------------------+----------------------
 *******0001     | HGR No. 2 Villa Coapa     | t                | TITULAR
 *******0002     | HGZ No. 1 Gabriel Mancera | t                | TITULAR
 *******0003     | UMF No. 41 Magdalena      | t                | TITULAR
 *******0004     | HGZ No. 1 Gabriel Mancera | t                | TITULAR
 *******0005     | HGZ No. 24 Insurgentes    | t                | TITULAR
(5 rows)

-- Intento de lectura directa sobre la tabla original paciente con rol_consulta:
SELECT COUNT(*) FROM paciente;
ERROR:  permission denied for table paciente
```

### 3. Vista Actualizable (`vw_citas_ventanilla` con `WITH LOCAL CHECK OPTION`)
```sql
CREATE OR REPLACE VIEW vw_citas_ventanilla AS
SELECT id_cita, folio_orden, fecha_hora_agendamiento, fecha_hora_laboratorio, estatus_asistencia
FROM cita
WHERE estatus_asistencia IN ('PROGRAMADA', 'CONFIRMADA')
WITH LOCAL CHECK OPTION;
```

* **¿La acepta PostgreSQL como actualizable y por qué?**  
  **Sí la acepta automáticamente** para `INSERT`, `UPDATE` y `DELETE` sin necesidad de un disparador `INSTEAD OF`, porque cumple las reglas de vistas simples actualizables de PostgreSQL (inspiradas en SQL:1999): tiene exactamente **una tabla base** (`cita`) en su cláusula `FROM`, no contiene `JOIN`, `DISTINCT`, `GROUP BY`, `HAVING`, `UNION` ni funciones agregadas o de ventana, y cada columna proyectada mapea directamente a una columna física modificable de `cita`.  
  En contraste, `vw_reporte_expediente_laboratorio` **no es automáticamente actualizable** porque reúne 6 tablas.
* **Comprobación con `UPDATE` real:**
  1. Actualizar `id_cita = 5` de `'PROGRAMADA'` a `'CONFIRMADA'` a través de `vw_citas_ventanilla` tiene éxito (`UPDATE 1`) y modifica la fila subyacente en `cita`.
  2. Intentar cambiar `estatus_asistencia = 'CANCELADA'` a través de `vw_citas_ventanilla` es rechazado gracias a `WITH LOCAL CHECK OPTION`:
     `ERROR: new row violates check option for view "vw_citas_ventanilla"`.

---

## Ejercicio 2.3. Esquema y Cinco Consultas en un Segundo Gestor (MariaDB 11.8 vs. PostgreSQL 15)

Se portó el esquema completo de 10 tablas ([`portabilidad/esquema-mariadb.sql`](./portabilidad/esquema-mariadb.sql)), los `1,130` registros semilla y cinco consultas analíticas/relacionales ([`portabilidad/consultas-mariadb.sql`](./portabilidad/consultas-mariadb.sql)) a **`11.8.10-MariaDB-ubu2404`** ejecutado en contenedor oficial `mariadb:11`.

### 1. Registro Completo de Cambios Sintácticos y Semánticos

| Elemento en PostgreSQL 15 | Adaptación en MariaDB 11.8 | ¿Estándar ANSI o Extensión? | Hallazgo al Ejecutar |
| :--- | :--- | :--- | :--- |
| `CREATE DOMAIN dom_nss AS VARCHAR(15) CHECK (VALUE ~ '...')` | `VARCHAR(15)` + validación `REGEXP` | `CREATE DOMAIN` es ANSI SQL-92 (no soportado por MySQL/MariaDB); `~` es extensión POSIX de PG; `REGEXP` es extensión de MySQL/MariaDB. | Hubo que expandir el dominio en cada tabla que lo usaba. |
| `CHECK` sobre columnas con `FOREIGN KEY ... ON UPDATE CASCADE` (`nss_titular`, `folio_orden`) | Trasladado a disparadores `BEFORE INSERT` (`trg_dom_paciente_bi`, `trg_dom_orden_bi`) | Restricción interna del motor **InnoDB**. | MariaDB rechazó el DDL inicial con `ERROR 1901 (HY000): Function or expression 'nss_titular' cannot be used in the CHECK clause` porque InnoDB prohíbe `CHECK` sobre columnas sujetas a acciones referenciales `CASCADE`. |
| `CREATE TYPE enum_estatus_asistencia AS ENUM (...)` | `ENUM('PROGRAMADA', ...)` en línea dentro de la columna `cita.estatus_asistencia` | Ambos son **extensiones no estándar** (el estándar ANSI usa `CHECK (col IN (...))`). | En PostgreSQL el tipo vive en el catálogo del esquema; en MariaDB pertenece solo a la columna. |
| `SERIAL` | `INT NOT NULL AUTO_INCREMENT` | Ambos son **extensiones propietarias** (el estándar ANSI SQL:2003 es `GENERATED ALWAYS AS IDENTITY`). | Comportamiento equivalente de secuencia entera autoincremental. |
| `TIMESTAMP WITH TIME ZONE` y `EXTRACT(HOUR FROM col AT TIME ZONE 'America/Mexico_City')` | `DATETIME` y `HOUR(fecha_hora_laboratorio)` | `TIMESTAMP WITH TIME ZONE` y `EXTRACT` son **ANSI SQL**; `DATETIME` y `HOUR()` son extensiones MySQL/MariaDB. | `TIMESTAMP` en MariaDB sufre límite de 32 bits en 2038 en versiones antiguas y depende de `time_zone` de sesión; `DATETIME` preserva la hora local literal. |
| Concatenación `p.nss \|\| ' - ' \|\| p.nombre` | `CONCAT(p.nss, ' - ', p.nombre)` | `\|\|` es **estándar ANSI SQL**; `CONCAT()` es función extendida ampliamente soportada. | **Trampa silenciosa crítica** (ver prueba abajo): en MariaDB sin `PIPES_AS_CONCAT`, `\|\|` es `OR` lógico y devuelve `0` o `1` sin lanzar error. |
| Resta de fechas `fecha_a - fecha_b` (entero de días) | `DATEDIFF(fecha_a, DATE(fecha_b))` | El estándar ANSI resta fechas generando `INTERVAL`; `DATEDIFF` es extensión de MySQL/MariaDB/T-SQL. | En MariaDB `fecha_a - fecha_b` resta enteros `AAAAMMDD` dando resultados erróneos entre cambios de mes (ej. `20261001 - 20260920 = 81` en vez de `11` días). |
| `STRING_AGG(col::TEXT, ', ' ORDER BY ...)` | `GROUP_CONCAT(col ORDER BY ... SEPARATOR ', ')` | `LISTAGG` es ANSI SQL:2016; `STRING_AGG` (PG/SQL Server) y `GROUP_CONCAT` (MariaDB/MySQL) son extensiones. | Ambos produjeron exactamente las mismas cadenas ordenadas. |
| `DENSE_RANK() OVER (ORDER BY ...)` | Sin cambios (`DENSE_RANK() OVER (...)`) | **Estándar ANSI SQL:2003**. | 100% portable sin tocar un solo carácter. |
| `INSERT ... ON CONFLICT DO NOTHING` | `INSERT IGNORE INTO ...` | Ambos son extensiones (ANSI SQL:2003 usa `MERGE`). | Carga idempotente de las `1,130` tuplas semilla. |
| Disparador en `PL/pgSQL` (`CREATE FUNCTION ... RETURNS TRIGGER` + `RAISE EXCEPTION`) | Cuerpo directo en `CREATE TRIGGER` con `DELIMITER //`, `DECLARE` y `SIGNAL SQLSTATE '45000'` | `SIGNAL SQLSTATE` pertenece a **ANSI SQL/PSM** (usado por MariaDB/MySQL/DB2); `PL/pgSQL` se inspira en Ada/Oracle PL/SQL. | En MariaDB el código va incrustado en el trigger, sin función separada. |

### 2. Demostración Real de la Trampa Silenciosa de `||` en MariaDB 11.8

Ejecutado directamente en `11.8.10-MariaDB-ubu2404` sin activar `PIPES_AS_CONCAT`:
```text
SELECT ('PAC' || ' - ' || 'LAB') AS doble_barra_devuelve_cero,
       CONCAT('PAC', ' - ', 'LAB') AS concat_estandar;
+---------------------------+-----------------+
| doble_barra_devuelve_cero | concat_estandar |
+---------------------------+-----------------+
|                         0 | PAC - LAB       |
+---------------------------+-----------------+

SELECT ('ORD' || '-' || '2026') AS resultado_con_doble_barra_en_mariadb,
       CONCAT('ORD', '-', '2026') AS resultado_portable_con_concat;
+--------------------------------------+-------------------------------+
| resultado_con_doble_barra_en_mariadb | resultado_portable_con_concat |
+--------------------------------------+-------------------------------+
|                                    1 | ORD-2026                      |
+--------------------------------------+-------------------------------+
```
MariaDB convierte silenciosamente `'PAC'` $\to 0$, `' - '` $\to 0$, `'LAB'` $\to 0$ y evalúa `0 OR 0 OR 0 = 0` (y cuando un operando empieza con dígitos distintos de cero como `'2026'`, devuelve `1`), corrompiendo reportes sin abortar la consulta.

### 3. Paridad de las Cinco Consultas entre PostgreSQL 15 y MariaDB 11.8

Tras cargar las mismas filas en ambos gestores (`220` pacientes, `250` teléfonos, `220` órdenes, `220` citas, `15` estudios, `440` `orden_estudio`, `220` resultados), las **5 consultas de [`portabilidad/consultas-mariadb.sql`](./portabilidad/consultas-mariadb.sql)** devolvieron **exactamente las mismas filas y cifras**:

| # | Consulta probada | Filas en PG 15 | Filas en MariaDB 11.8 | ¿Resultados idénticos? |
| :-: | :--- | ---: | ---: | :--- |
| **P1** | Pacientes totales y vigentes por unidad médica (`GROUP BY` + `CASE`) | `6` | `6` | **Sí** (`HGR No. 2 Villa Coapa: 45/42`, ..., `UMF No. 20 Vallejo: 27/24`). |
| **P2** | Primeros 5 titulares con $\ge 2$ teléfonos (`CONCAT` vs. `\|\|`, `EXISTS` anidado) | `5` | `5` | **Sí** (`11000000001 - Sofía Vega Torres` a `11000000005`). |
| **P3** | Promedio de días de anticipación por médico (`DATEDIFF` vs. resta `DATE`) | `5` | `5` | **Sí, exactitud al centésimo** (`22.23`, `23.17`, `22.56`, `21.58`, `22.79`). |
| **P4** | Claves concatenadas por subtipo (`GROUP_CONCAT` vs. `STRING_AGG`) | `3` | `3` | **Sí** (`Fecal: 4 [12..15]`, `Orina: 5 [7..11]`, `Sangre: 6 [1..6]`). |
| **P5** | Clasificación de demanda de estudios con `DENSE_RANK() OVER (...)` | `15` | `15` | **Sí** (rangos `1` con `30` órdenes, `2` con `29` y `3` con `28`). |

---

## Ejercicio 2.4. Edición de Valores en Lote dentro de una Transacción

* **Situación real del dominio resuelta:** Cierre mensual de agenda del laboratorio para septiembre de 2026. Las citas con estatus `'CANCELADA'` cuya fecha de laboratorio es anterior al `2026-10-01` deben moverse a la tabla histórica `cita_historico_archivo` (creada en [`migraciones/005-archivo-historico.sql`](./migraciones/005-archivo-historico.sql)) para aligerar la agenda activa, marcando simultáneamente sus órdenes médicas como `'CERRADA_POR_CANCELACION'` sin perder ni duplicar un solo registro.
* **Script verificable:** [`pruebas/01-vistas-y-lote.sql`](./pruebas/01-vistas-y-lote.sql).

### Sentencias Combinadas en la Transacción (`INSERT ... SELECT` + `UPDATE` + `DELETE` con subconsulta)

```sql
BEGIN;
    -- 1. INSERT desde consulta hacia la tabla histórica
    INSERT INTO cita_historico_archivo (
        id_cita, folio_orden, fecha_hora_agendamiento, fecha_hora_laboratorio,
        estatus_asistencia, resultados_respaldados, motivo_archivo
    )
    SELECT c.id_cita, c.folio_orden, c.fecha_hora_agendamiento, c.fecha_hora_laboratorio,
           c.estatus_asistencia,
           (SELECT COUNT(*) FROM resultado r WHERE r.id_cita = c.id_cita),
           'Depuracion mensual de citas canceladas previas a 2026-10-01'
    FROM cita c
    WHERE c.estatus_asistencia = 'CANCELADA'
      AND c.fecha_hora_laboratorio < TIMESTAMP WITH TIME ZONE '2026-10-01 00:00:00-06';

    -- 2. UPDATE sincronizando el estado administrativo en orden_medica
    UPDATE orden_medica
       SET estatus_orden = 'CERRADA_POR_CANCELACION'
     WHERE folio_orden IN (SELECT folio_orden FROM cita_historico_archivo);

    -- 3. DELETE con subconsulta depurando la tabla operativa cita
    DELETE FROM cita
     WHERE id_cita IN (SELECT id_cita FROM cita_historico_archivo);
COMMIT;
```

### Conteos Reales Antes y Después (Invariante de Conservación `220 = 196 + 24`)

```text
 citas_activas_antes | citas_archivadas_antes | ordenes_cerradas_antes 
---------------------+------------------------+------------------------
                 220 |                      0 |                      0
(1 row)

INSERT 0 24
UPDATE 24
DELETE 24

 citas_activas_despues | citas_archivadas_despues | suma_invariante_total | ordenes_cerradas_despues 
-----------------------+--------------------------+-----------------------+--------------------------
                   196 |                       24 |                   220 |                       24
(1 row)

NOTICE:  [OK LOTE 2.4] Invariante verificado: 196 activas + 24 archivadas = 220 (0 perdidas, 0 duplicadas).
```

Además, como `cita_historico_archivo.id_cita` es `PRIMARY KEY` y el `DELETE` sobre `cita` filtra exactamente `WHERE id_cita IN (SELECT id_cita FROM cita_historico_archivo)` dentro del mismo bloque atómico `BEGIN ... COMMIT`, es imposible borrar una fila que no haya sido respaldada o duplicar un `id_cita` histórico.
