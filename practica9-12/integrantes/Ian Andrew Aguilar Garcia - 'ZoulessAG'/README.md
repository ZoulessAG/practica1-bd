# Reporte de Trabajo Individual — Prácticas 9, 10, 11 y 12
## Bases de Datos (ISC — ESCOM IPN)

**Alumno:** Ian Andrew Aguilar García  
**Boleta:** `2026630300`  
**Grupo:** `3CV2`  
**Usuario de GitHub:** `ZoulessAG`  
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Fecha:** Diciembre de 2026  

---

## 1. Consultas Propias sobre *CitasMed*

Las siguientes tres consultas responden preguntas operativas reales del laboratorio clínico, no repiten las consultas generales del equipo e incluyen subconsultas correlacionadas (`NOT EXISTS` y `EXISTS`), cálculo relacional de tuplas (TRC) con variables atadas y álgebra relacional extendida. Todos los resultados corresponden a la ejecución sobre la base poblada `citas_medicas_p4` (`220` pacientes, `220` órdenes, `220` citas, `440` estudios prescritos y `220` resultados).

---

### Consulta Individual 1: Muestras Sanguíneas Tomadas sin Resultado Emitido (Subconsulta Correlacionada con ¬∃ / `NOT EXISTS`)

* **Pregunta del dominio:** ¿Cuáles son los estudios de sangre prescritos en citas donde el paciente sí acudió a la toma de muestra (`estatus_asistencia = 'ASISTIO'`), pero el laboratorio aún no ha registrado el resultado correspondiente para ese estudio en esa cita?
* **Por qué requiere correlación:** Una reunión externa simple entre `cita` y `resultado` solo detecta citas sin ningún resultado emitido. Cuando una orden médica incluye dos estudios y el químico solo ha capturado uno, la subconsulta correlacionada verifica el par exacto `(c.id_cita, oe.id_estudio)` fila por fila.

* **Expresión en Cálculo Relacional de Tuplas (TRC):**

$$\{ c.\text{id}\textunderscore\text{cita},\, o.\text{folio}\textunderscore\text{orden},\, p.\text{nss},\, p.\text{nombre},\, e.\text{nombre}\textunderscore\text{estudio},\, ps.\text{color}\textunderscore\text{tapon} \mid \text{cita}(c) \land \text{orden}\textunderscore\text{medica}(o) \land \text{paciente}(p) \land \text{orden}\textunderscore\text{estudio}(oe) \land \text{estudio}(e) \land \text{prueba}\textunderscore\text{sangre}(ps) \land c.\text{folio}\textunderscore\text{orden} = o.\text{folio}\textunderscore\text{orden} \land o.\text{nss}\textunderscore\text{paciente} = p.\text{nss} \land oe.\text{folio}\textunderscore\text{orden} = o.\text{folio}\textunderscore\text{orden} \land oe.\text{id}\textunderscore\text{estudio} = e.\text{id}\textunderscore\text{estudio} \land ps.\text{id}\textunderscore\text{estudio} = e.\text{id}\textunderscore\text{estudio} \land c.\text{estatus}\textunderscore\text{asistencia} = \text{'ASISTIO'} \land \neg \exists r\, (\text{resultado}(r) \land r.\text{id}\textunderscore\text{cita} = c.\text{id}\textunderscore\text{cita} \land r.\text{id}\textunderscore\text{estudio} = oe.\text{id}\textunderscore\text{estudio}) \}$$

* **Sintaxis TRC compatible con RelaX (`grupo.txt`):**
```text
{ c.id_cita, o.folio_orden, p.nss, p.nombre, e.nombre_estudio, ps.color_tapon |
  cita(c) and orden_medica(o) and paciente(p) and orden_estudio(oe)
  and estudio(e) and prueba_sangre(ps)
  and c.folio_orden = o.folio_orden
  and o.nss_paciente = p.nss
  and oe.folio_orden = o.folio_orden
  and oe.id_estudio = e.id_estudio
  and ps.id_estudio = e.id_estudio
  and c.estatus = 'ASISTIO'
  and not exists r (
    resultado(r) and r.id_cita = c.id_cita and r.id_estudio = oe.id_estudio
  )
}
```

* **Sentencia SQL en PostgreSQL:**
```sql
SELECT c.id_cita,
       o.folio_orden,
       p.nss,
       p.nombre,
       e.nombre_estudio,
       ps.color_tapon
FROM cita c
JOIN orden_medica o   ON c.folio_orden = o.folio_orden
JOIN paciente p       ON o.nss_paciente = p.nss
JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
JOIN estudio e        ON oe.id_estudio = e.id_estudio
JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
WHERE c.estatus_asistencia = 'ASISTIO'
  AND NOT EXISTS (
      SELECT 1
      FROM resultado r
      WHERE r.id_cita = c.id_cita
        AND r.id_estudio = oe.id_estudio
  )
ORDER BY c.id_cita ASC;
```

* **Resultado obtenido en `citas_medicas_p4` (`15 filas`):**

| id_cita | folio_orden | nss | nombre | nombre_estudio | color_tapon |
| ---: | :--- | :--- | :--- | :--- | :--- |
| 2 | ORD-2026-0002 | 11000000002 | Diego López Treviño | Perfil Lipídico Completo | Amarillo |
| 17 | ORD-2026-0017 | 11000000017 | Luis Aguilar Treviño | Perfil Lipídico Completo | Amarillo |
| 32 | ORD-2026-0032 | 11000000032 | Andrés Flores Mendoza | Perfil Lipídico Completo | Amarillo |
| 47 | ORD-2026-0047 | 11000000047 | Kevin Ruiz Mendoza | Perfil Lipídico Completo | Amarillo |
| 62 | ORD-2026-0062 | 11000000062 | Lucía Sánchez Mendoza | Perfil Lipídico Completo | Amarillo |
| 77 | ORD-2026-0077 | 11000000077 | Mariana Cruz Vega | Perfil Lipídico Completo | Amarillo |
| 92 | ORD-2026-0092 | 11000000092 | Sebastián Treviño Treviño | Perfil Lipídico Completo | Amarillo |
| 107 | ORD-2026-0107 | 11000000107 | Diego López Pérez | Perfil Lipídico Completo | Amarillo |
| 122 | ORD-2026-0122 | 11000000122 | Valeria Mendoza Sánchez | Perfil Lipídico Completo | Amarillo |
| 137 | ORD-2026-0137 | 11000000137 | Juan Treviño García | Perfil Lipídico Completo | Amarillo |
| 152 | ORD-2026-0152 | 11000000152 | Sofía Vega Quintanar | Perfil Lipídico Completo | Amarillo |
| 167 | ORD-2026-0167 | 11000000167 | Andrés Treviño Treviño | Perfil Lipídico Completo | Amarillo |
| 182 | ORD-2026-0182 | 11000000182 | Mateo Sánchez Sánchez | Perfil Lipídico Completo | Amarillo |
| 197 | ORD-2026-0197 | 11000000197 | Alondra García Morales | Perfil Lipídico Completo | Amarillo |
| 212 | ORD-2026-0212 | 11000000212 | Diego Cruz Treviño | Perfil Lipídico Completo | Amarillo |

* **Verificación:** En `cita = 2` (`ORD-2026-0002`), la orden solicita dos estudios (`id_estudio = 2` y `id_estudio = 3`), pero la tabla `resultado` solo registra el estudio `2`; por eso aparece únicamente `Perfil Lipídico Completo` (`id_estudio = 3`) como muestra pendiente.

---

### Consulta Individual 2: Beneficiarios cuyo Asegurador Titular Tiene Vigencia Suspendida (Subconsulta Correlacionada con ∃ / `EXISTS`)

* **Pregunta del dominio:** ¿Cuáles son los derechohabientes registrados como beneficiarios cuyo asegurador titular (`nss_titular`) tiene actualmente suspendida su vigencia de derechos (`estatus_vigencia = FALSE`)?
* **Justificación:** Audita la relación recursiva `paciente(nss_titular) → paciente(nss)` mediante cuantificación existencial correlacionada sin duplicar filas en caso de cruzar con otras tablas.

* **Expresión en Cálculo Relacional de Tuplas (TRC):**

$$\{ b.\text{nss},\, b.\text{nombre},\, b.\text{unidad}\textunderscore\text{medica}\textunderscore\text{adscripcion},\, b.\text{nss}\textunderscore\text{titular} \mid \text{paciente}(b) \land b.\text{nss}\textunderscore\text{titular} \neq \text{NULL} \land \exists t\, (\text{paciente}(t) \land t.\text{nss} = b.\text{nss}\textunderscore\text{titular} \land t.\text{estatus}\textunderscore\text{vigencia} = \text{false}) \}$$

* **Sintaxis TRC compatible con RelaX (`grupo.txt`):**
```text
{ b.nss, b.nombre, b.unidad_medica, b.nss_titular |
  paciente(b) and b.nss_titular != 'null'
  and exists t (
    paciente(t) and t.nss = b.nss_titular and t.estatus_vigencia = 'false'
  )
}
```

* **Sentencia SQL en PostgreSQL:**
```sql
SELECT b.nss,
       b.nombre AS beneficiario,
       b.unidad_medica_adscripcion AS clinica_beneficiario,
       b.nss_titular
FROM paciente b
WHERE b.nss_titular IS NOT NULL
  AND EXISTS (
      SELECT 1
      FROM paciente t
      WHERE t.nss = b.nss_titular
        AND t.estatus_vigencia = FALSE
  )
ORDER BY b.nss ASC;
```

* **Resultado obtenido en `citas_medicas_p4` (`6 filas`):**

| nss | beneficiario | clinica_beneficiario | nss_titular |
| :--- | :--- | :--- | :--- |
| 11000000135 | Mariana Aguilar López | UMF No. 20 Vallejo | 11000000015 |
| 11000000150 | Alondra Mendoza Sánchez | HGR No. 2 Villa Coapa | 11000000030 |
| 11000000165 | Andrés Vega Aguilar | HGZ No. 24 Insurgentes | 11000000045 |
| 11000000180 | Carlos Torres López | HGZ No. 24 Insurgentes | 11000000060 |
| 11000000195 | Mariana Pérez Ruiz | UMF No. 10 Chuviscar | 11000000075 |
| 11000000210 | Camila Mendoza Mendoza | HGZ No. 1 Gabriel Mancera | 11000000090 |

* **Verificación:** Los titulares sin vigencia en el catálogo son aquellos con terminación múltiplo de 15 (`11000000015`, `...030`, `...045`, `...060`, `...075`, `...090`), y cada uno tiene exactamente un beneficiario vinculado (`+120` en el consecutivo de NSS), sumando las `6` filas devueltas.

---

### Consulta Individual 3: Demanda en Pacientes Vigentes de Estudios Hematológicos con Ayuno Superior al Promedio (Álgebra Extendida γ y Subconsulta Escalar)

* **Pregunta del dominio:** ¿Qué pruebas de sangre exigen más horas de ayuno que el promedio de ayuno de todo el catálogo hematológico (`6.0 horas`), y cuántas veces han sido prescritas a pacientes con vigencia activa?
* **Expresión en Álgebra Relacional Extendida:**

$$\text{PromAyuno} \leftarrow \gamma_{\text{avg}(\text{ayuno}\textunderscore\text{horas}) \rightarrow \text{prom}}(\text{prueba}\textunderscore\text{sangre})$$

$$\text{Base} \leftarrow \sigma_{\text{estatus}\textunderscore\text{vigencia} = \text{true}}(\text{paciente}) \bowtie_{\text{nss} = \text{nss}\textunderscore\text{paciente}} \text{orden}\textunderscore\text{medica} \bowtie \text{orden}\textunderscore\text{estudio} \bowtie \text{estudio} \bowtie \text{prueba}\textunderscore\text{sangre}$$

$$\text{Filtrada} \leftarrow \sigma_{\text{ayuno}\textunderscore\text{horas} > \text{prom}}(\text{Base} \times \text{PromAyuno})$$

$$\text{Resultado} = \gamma_{\text{id}\textunderscore\text{estudio},\, \text{nombre}\textunderscore\text{estudio},\, \text{color}\textunderscore\text{tapon},\, \text{ayuno}\textunderscore\text{horas};\, \text{count}(\text{folio}\textunderscore\text{orden}) \rightarrow \text{ordenes}\textunderscore\text{pacientes}\textunderscore\text{vigentes}}(\text{Filtrada})$$

* **Sentencia SQL en PostgreSQL:**
```sql
SELECT e.id_estudio,
       e.nombre_estudio,
       ps.color_tapon,
       ps.ayuno_horas,
       COUNT(oe.folio_orden) AS ordenes_pacientes_vigentes
FROM estudio e
JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
JOIN orden_estudio oe ON e.id_estudio = oe.id_estudio
JOIN orden_medica om  ON oe.folio_orden = om.folio_orden
JOIN paciente p       ON om.nss_paciente = p.nss
WHERE p.estatus_vigencia = TRUE
  AND ps.ayuno_horas > (
      SELECT AVG(ps2.ayuno_horas)
      FROM prueba_sangre ps2
  )
GROUP BY e.id_estudio, e.nombre_estudio, ps.color_tapon, ps.ayuno_horas
ORDER BY ps.ayuno_horas DESC, ordenes_pacientes_vigentes DESC, e.id_estudio ASC;
```

* **Resultado obtenido en `citas_medicas_p4` (`4 filas`):**

| id_estudio | nombre_estudio | color_tapon | ayuno_horas | ordenes_pacientes_vigentes |
| ---: | :--- | :--- | ---: | ---: |
| 3 | Perfil Lipídico Completo | Amarillo | 12 | 30 |
| 5 | Pruebas de Función Hepática | Rojo | 8 | 30 |
| 6 | Electrolitos Séricos (Na, K, Cl) | Verde | 8 | 30 |
| 1 | Química Sanguínea 6 Elementos | Rojo / Oro | 8 | 15 |

* **Verificación:** Los 6 estudios de `prueba_sangre` tienen horas de ayuno `{8, 0, 12, 0, 8, 8}`, cuyo promedio exacto es `36 / 6 = 6.0` horas. Se descartan `Biometría Hemática Completa` (`0 h`) y `Hemoglobina Glucosilada` (`0 h`), quedando las `4` pruebas de `8` y `12` horas; en `Química Sanguínea 6 Elementos` (`id_estudio = 1`), `14` de sus `29` órdenes corresponden a pacientes sin vigencia, por lo que el conteo en pacientes vigentes baja exactamente a `15`.

---

## 2. Explicación en Mis Palabras de un Disparador del Equipo: `trg_validar_anticipacion_cita`

En nuestro esquema de *CitasMed* tenemos el disparador `trg_validar_anticipacion_cita` asociado a la función `fn_validar_anticipacion_cita()` sobre la tabla `cita`:

```sql
CREATE OR REPLACE FUNCTION fn_validar_anticipacion_cita()
RETURNS TRIGGER AS $$
DECLARE
    v_fecha_cita_medico DATE;
    v_dias_anticipacion INT;
BEGIN
    SELECT fecha_cita_medico
      INTO v_fecha_cita_medico
      FROM orden_medica
     WHERE folio_orden = NEW.folio_orden;

    v_dias_anticipacion := v_fecha_cita_medico
        - (NEW.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE;

    IF v_dias_anticipacion < 15 OR v_dias_anticipacion > 30 THEN
        RAISE EXCEPTION 'La cita de laboratorio debe programarse entre 15 y 30 días antes de la consulta médica (anticipación actual: % días)', v_dias_anticipacion;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_anticipacion_cita
    BEFORE INSERT OR UPDATE ON cita
    FOR EACH ROW
    EXECUTE FUNCTION fn_validar_anticipacion_cita();
```

### ¿Qué regla del negocio resuelve y por qué no bastaba un `CHECK` o una `FOREIGN KEY`?
En el laboratorio de la unidad médica, los análisis clínicos no se pueden tomar el día anterior a la consulta con el médico (porque cultivos o perfiles especiales aún no estarían listos), ni con más de un mes de anticipación (porque los valores metabólicos del paciente ya habrían cambiado). Por regla operativa, la toma de muestra debe agendarse entre **15 y 30 días antes** de `fecha_cita_medico`.

No podíamos resolver esto con una restricción declarativa `CHECK` porque en PostgreSQL un `CHECK` sobre `cita` solo puede evaluar columnas de esa misma fila y no tiene permitido consultar otra tabla (`orden_medica`). Tampoco bastaba la clave foránea `fk_cita_orden`, que únicamente garantiza que el `folio_orden` exista en `orden_medica`, sin comparar fechas.

### ¿Cómo funciona paso a paso?
1. Se declara **`BEFORE INSERT OR UPDATE`** y **`FOR EACH ROW`** en `cita`, de modo que intercepta tanto citas nuevas como reprogramaciones antes de escribir nada en disco.
2. Toma el folio de la fila entrante (`NEW.folio_orden`) y consulta en `orden_medica` la fecha programada con el médico tratante (`v_fecha_cita_medico`).
3. Convierte `NEW.fecha_hora_laboratorio` a fecha local de la Ciudad de México y calcula los días de diferencia (`v_fecha_cita_medico - fecha_laboratorio`).
4. Si la diferencia es menor a `15` o mayor a `30`, ejecuta `RAISE EXCEPTION` con el número exacto de días calculado y PostgreSQL aborta la sentencia automáticamente. Si está dentro del rango `[15, 30]`, devuelve `RETURN NEW` y el registro se guarda.

### ¿Qué pasaría en una carga masiva de 100,000 citas?
Como el disparador es por fila (`FOR EACH ROW`), insertar 100,000 renglones hace que PostgreSQL invoque `fn_validar_anticipacion_cita()` 100,000 veces y ejecute 100,000 lecturas puntuales `SELECT` contra el índice primario de `orden_medica`. Aunque `folio_orden` está indexado como clave primaria (`O(log N)` por búsqueda), el cambio de contexto entre el motor SQL y PL/pgSQL fila por fila añade una sobrecarga notable frente a una inserción limpia; si se hiciera una migración histórica auditada en lote, convendría validar primero con una sola reunión masiva en una tabla temporal.

---

**Firma de autoría:** *Ian Andrew Aguilar García (`ZoulessAG`) — Boleta `2026630300`*
