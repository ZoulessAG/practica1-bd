# Parte 4 (Ejercicio 4.2): Disparadores del Proyecto Propio (*CitasMed*)
## Práctica 12 (ISC): "Creación de Disparadores y Procedimientos Almacenados"
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Equipo de Trabajo:** Ian Andrew Aguilar García, Kevin Edú Vega Treviño, Alondra Quintanar Sánchez, Joel Sánchez Palma  
**Grupo:** `3CV2` — Ingeniería en Sistemas Computacionales (ESCOM IPN)  
**Semestre:** `2027-1`

> **Nota sobre el Ejercicio 4.1 (`universidad_avanzada`):** Como se documentó en la Parte 3, la Práctica 5.1 fue evaluada en nuestro grupo mediante *landing page*, por lo que el mantenimiento del dato derivado y sus pruebas de integridad tras altas, bajas y modificaciones se aplicaron íntegramente sobre el dominio propio *CitasMed* (`cita.total_resultados_emitidos`).

---

## Principio de Diseño: ¿Cuándo Usar un Disparador Frente a Restricciones Declarativas?

Un disparador ejecuta código procedural oculto para quien solo lee la capa de aplicación, por lo que en *CitasMed* toda regla local de formato, nulidad, rango, unicidad e integridad referencial se declaró con `DOMAIN`, `NOT NULL`, `CHECK`, `UNIQUE` y `FOREIGN KEY`. Únicamente se emplearon disparadores en los casos donde **las restricciones declarativas de SQL son expresivamente insuficientes**:
1. Validaciones de negocio que exigen **consultar atributos de otras tablas** antes de aceptar una fila (`BEFORE`).
2. **Efectos secundarios de auditoría** que insertan rastros históricos en una tabla de bitácora (`AFTER`).
3. **Sincronización automática de agregados derivados** entre tablas padre e hija (`AFTER`).

Todos los disparadores nuevos se implementaron en la migración numerada [`migraciones/007-disparadores.sql`](./migraciones/007-disparadores.sql) y se verifican automáticamente en [`pruebas/03-disparadores-y-procedimientos.sql`](./pruebas/03-disparadores-y-procedimientos.sql).

---

## Disparador 1 (`BEFORE` — Regla del Negocio Cruzada): `trg_validar_emision_resultado` (y `trg_validar_anticipacion_cita`)

*(Nota: El esquema base también cuenta con `trg_validar_anticipacion_cita` `BEFORE INSERT OR UPDATE ON cita`, que exige entre 15 y 30 días entre `cita.fecha_hora_laboratorio` y `orden_medica.fecha_cita_medico`. Aquí detallamos el nuevo disparador clínico de validación de dictámenes de laboratorio agregado en la migración `007`).*

* **Regla del dominio:** Un químico clínico jamás puede emitir un resultado (`resultado`) si la cita de toma de muestra (`cita`) se encuentra en estado `'CANCELADA'` o `'NO_ASISTIO'`, ni puede reportar un estudio (`id_estudio`) que el médico tratante no haya prescrito explícitamente en `orden_estudio` para el folio de esa cita.
* **¿Por qué no bastaban `CHECK`, `UNIQUE` o `FOREIGN KEY`?**
  * `CHECK` sobre `resultado` en PostgreSQL solo puede inspeccionar columnas de la propia fila entrante; prohíbe subconsultas hacia `cita` u `orden_estudio`.
  * Una `FOREIGN KEY` compuesta directa hacia `orden_estudio(folio_orden, id_estudio)` tampoco basta porque `resultado` almacena `(id_cita, id_estudio)` (normalizado en 3FN/BCNF sin repetir `folio_orden`), y además ninguna `FOREIGN KEY` puede condicionar la inserción al valor dinámico `cita.estatus_asistencia NOT IN ('CANCELADA', 'NO_ASISTIO')`.
* **Definición SQL (`FOR EACH ROW`):**
```sql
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
        SELECT 1 FROM orden_estudio oe
         WHERE oe.folio_orden = v_folio AND oe.id_estudio = NEW.id_estudio
    ) THEN
        RAISE EXCEPTION 'Regla clinica violada: el estudio % no esta prescrito en la orden % de la cita %',
            NEW.id_estudio, v_folio, NEW.id_cita;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_emision_resultado
    BEFORE INSERT OR UPDATE OF id_cita, id_estudio ON resultado
    FOR EACH ROW
    EXECUTE FUNCTION fn_validar_emision_resultado();
```
* **Prueba en que SÍ actúa (rechaza violaciones):**
  1. Intentar emitir resultado para `id_cita = 4` (`estatus_asistencia = 'NO_ASISTIO'`):
     `ERROR: Regla clinica violada: no se pueden emitir resultados para la cita 4 con estatus NO_ASISTIO`
  2. Intentar emitir `id_estudio = 15` (*Rotavirus*) en `id_cita = 2` (`ORD-2026-0002`, que solo prescribió `{2, 3}`):
     `ERROR: Regla clinica violada: el estudio 15 no esta prescrito en la orden ORD-2026-0002 de la cita 2`
* **Prueba en que NO debe rechazar (operación válida):**
  * Insertar `id_estudio = 3` (*Perfil Lipídico Completo*) en `id_cita = 2` (`estatus_asistencia = 'ASISTIO'`, orden `ORD-2026-0002` con estudios `{2, 3}`): retorna `NEW` y procede con `INSERT 0 1`.
* **Nivel fila vs. sentencia e impacto en `100,000` filas:**
  * Es **`FOR EACH ROW`** porque cada fila insertada puede apuntar a un `(id_cita, id_estudio)` distinto.
  * Si una carga masiva inserta `100,000` resultados, PostgreSQL invocará `fn_validar_emision_resultado()` `100,000` veces, ejecutando `200,000` búsquedas indexadas (`100,000` en `pk_cita` y `100,000` en `pk_orden_estudio`). Aunque cada búsqueda B-Tree es $O(\log N)$ en memoria caché, el cambio de contexto repetido entre el ejecutor SQL y el intérprete PL/pgSQL añade varios cientos de milisegundos; para cargas masivas en lote sería más veloz un disparador `AFTER INSERT ... REFERENCING NEW TABLE AS nuevas FOR EACH STATEMENT` que valide las `100,000` filas en un solo `Anti Join` vectorial.

---

## Disparador 2 (`AFTER` — Auditoría Clínica): `trg_auditoria_resultado`

* **Regla del dominio:** Por trazabilidad médico-legal del expediente clínico (NOM-004-SSA3-2012), todo resultado clínico dado de alta, rectificado o eliminado debe quedar registrado con sello de tiempo exacto, usuario de sesión, rol efectivo y carga JSON de los valores previos y nuevos en `bitacora_auditoria_resultados`.
* **¿Por qué no bastaban `CHECK`, `UNIQUE` o `FOREIGN KEY`?**  
  Las restricciones declarativas solo validan predicados booleanos sobre la tabla modificada; ninguna restricción declarativa puede insertar filas de bitácora en una segunda tabla ni capturar metadatos de sesión (`session_user`, `current_user`, `clock_timestamp()`).
* **Definición SQL (`FOR EACH ROW`):**
```sql
CREATE TRIGGER trg_auditoria_resultado
    AFTER INSERT OR UPDATE OR DELETE ON resultado
    FOR EACH ROW
    EXECUTE FUNCTION fn_auditoria_resultado();
```
* **Prueba en que actúa (`INSERT`, `UPDATE`, `DELETE` sobre `resultado`):**
  Al insertar el resultado del estudio `3` en la cita `2` (`'178.4'`), recalibrarlo a `'181.0'` y eliminarlo:
```text
 operacion | id_cita | usuario_sesion | valor_antes | valor_despues 
-----------+---------+----------------+-------------+---------------
 INSERT    |       2 | admin_lab      |             | 178.4
 UPDATE    |       2 | admin_lab      | 178.4       | 181.0
 DELETE    |       2 | admin_lab      | 181.0       | 
(3 rows)
```
* **Prueba en que NO debe actuar:**
  * Consultas `SELECT` sobre `resultado` o actualizaciones sobre otras tablas (`paciente`, `cita`) — o un `INSERT` abortado previamente por `trg_validar_emision_resultado` en fase `BEFORE` — generan **`0` filas** en `bitacora_auditoria_resultados` (porque al fallar en `BEFORE`, la fase `AFTER` jamás se dispara).
* **Nivel fila vs. sentencia e impacto en `100,000` filas:**
  * Es **`FOR EACH ROW`** para capturar individualmente los pares exactos `(to_jsonb(OLD), to_jsonb(NEW))` de cada dictamen modificado.
  * En una carga masiva de `100,000` resultados, este disparador **duplica el volumen de escrituras físicas**: genera `100,000` inserciones adicionales en `bitacora_auditoria_resultados`, serializa `100,000` objetos `JSONB`, actualiza la secuencia `id_evento` `100,000` veces y multiplica los registros WAL. Si se requiriera auditar cargas masivas, podría optimizarse con tablas de transición (`REFERENCING NEW TABLE AS filas_nuevas FOR EACH STATEMENT`) insertando las `100,000` filas de auditoría en un solo `INSERT INTO bitacora ... SELECT ... FROM filas_nuevas`.

---

## Disparador 3 (`AFTER` — Mantenimiento de Dato Derivado): `trg_mantener_resultados_cita`

* **Regla del dominio y justificación de almacenar el dato derivado (`cita.total_resultados_emitidos`):**  
  En el módulo de recepción y consulta rápida de agenda de *CitasMed* (cuya meta de nivel de servicio es atender cada ventanilla en menos de `2` minutos), el tablero muestra en cada fila de `cita` cuántos resultados clínicos ya fueron liberados (`total_resultados_emitidos`). Calcularlo al vuelo obligaría a ejecutar `LEFT JOIN resultado GROUP BY cita.id_cita` en cada listado de agenda; almacenarlo en `cita` tras recalcular el punto de partida coherente permite leer la agenda en una sola tabla y comparar instantáneamente contra estudios prescritos en `sp_registrar_resultado_validado`.
* **¿Por qué no bastaban `CHECK`, `UNIQUE`, `FOREIGN KEY` o `GENERATED ALWAYS AS`?**  
  Las columnas generadas (`GENERATED ALWAYS AS (...) STORED`) en PostgreSQL solo pueden depender de columnas de la **misma fila**, nunca de un `COUNT(*)` sobre otra tabla (`resultado`).
* **Definición SQL cubriendo alta (`INSERT`), baja (`DELETE`) y cambio de cita (`UPDATE OF id_cita`):**
```sql
CREATE OR REPLACE FUNCTION fn_mantener_resultados_cita()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE cita SET total_resultados_emitidos = total_resultados_emitidos + 1
         WHERE id_cita = NEW.id_cita;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE cita SET total_resultados_emitidos = total_resultados_emitidos - 1
         WHERE id_cita = OLD.id_cita;
        RETURN OLD;
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.id_cita <> NEW.id_cita THEN
            UPDATE cita SET total_resultados_emitidos = total_resultados_emitidos - 1
             WHERE id_cita = OLD.id_cita;
            UPDATE cita SET total_resultados_emitidos = total_resultados_emitidos + 1
             WHERE id_cita = NEW.id_cita;
        END IF;
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_mantener_resultados_cita
    AFTER INSERT OR DELETE OR UPDATE OF id_cita ON resultado
    FOR EACH ROW
    EXECUTE FUNCTION fn_mantener_resultados_cita();
```
* **Pruebas en que actúa y en que NO debe actuar:**
  1. **Sí actúa (`INSERT` y `DELETE`):** En `id_cita = 2`, `total_resultados_emitidos` inicia en `1`; tras insertar el resultado del estudio `3` sube a **`2`**; tras eliminarlo regresa exactamente a **`1`**.
  2. **No actúa (`UPDATE` de columnas distintas de `id_cita`):** Al ejecutar `UPDATE resultado SET valor_obtenido = '181.0' WHERE id_cita = 2 AND id_estudio = 3;`, gracias a la cláusula `UPDATE OF id_cita`, **el disparador ni siquiera se invoca** y el contador permanece en `2` sin bloqueos innecesarios sobre `cita`.
  3. **Verificación global de cuadre (`0` descuadres):**
```text
SELECT COUNT(*) AS citas_descuadradas
FROM cita c
WHERE c.total_resultados_emitidos <> (SELECT COUNT(*) FROM resultado r WHERE r.id_cita = c.id_cita);
-- Resultado verificado: 0
```
* **Nivel fila vs. sentencia e impacto en `100,000` filas:**
  * Es **`FOR EACH ROW`**, por lo que insertar `100,000` resultados dispararía `100,000` sentencias `UPDATE cita SET total_resultados_emitidos = total_resultados_emitidos + 1`. En el modelo MVCC de PostgreSQL, si muchos resultados pertenecen a las mismas citas, cada `UPDATE` genera una nueva versión física de tupla (*dead tuple*) en `cita` y retiene bloqueos exclusivos de fila hasta el `COMMIT`, incrementando la presión sobre `AUTOVACUUM` y el riesgo de contención. En un escenario de ingesta masiva por lotes, debería reemplazarse por un trigger `FOR EACH STATEMENT` con tablas de transición (`NEW TABLE` / `OLD TABLE`) que agrupe deltas `GROUP BY id_cita` y ejecute un único `UPDATE` consolidado por cita afectada.
