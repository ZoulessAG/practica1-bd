# Reporte de Trabajo Individual — Prácticas 9, 10, 11 y 12
## Bases de Datos (ISC — ESCOM IPN)

**Alumna:** Alondra Quintanar Sánchez  
**Boleta:** `2026630237`  
**Grupo:** `3CV2`  
**Usuario de GitHub:** `AlooXoX`  
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Fecha:** Diciembre de 2026  

---

## 1. Consultas propias sobre *CitasMed*

Las tres consultas responden preguntas que se hacen en la operación diaria del laboratorio y **no repiten** ninguna de las 27 consultas del equipo ni las de mis compañeros. Una es correlacionada con un agregado (`MAX`), otra agrupa y filtra con `HAVING`, y otra combina dos `EXISTS` correlacionados. Todos los resultados salen de ejecutarlas sobre la base poblada `citas_medicas_p4` (`220` pacientes, `220` órdenes médicas, `220` citas, `440` estudios prescritos y `220` resultados).

| # | Tema | Técnica | Expresión formal | ¿Correlacionada? |
| :-: | :--- | :--- | :--- | :-: |
| 1 | Cita de laboratorio más tardía de cada unidad médica | Subconsulta con `MAX` | Álgebra relacional extendida (γ + reunión) | **Sí** |
| 2 | Unidades con mayor espera entre agendar y tomar la muestra | `GROUP BY` + `HAVING` + aritmética de fechas | Álgebra relacional extendida (π, γ, σ, τ) | No |
| 3 | Órdenes que piden muestra de sangre **y** de orina | Dos `EXISTS` | Cálculo relacional de tuplas (∃, ∃) | **Sí** |

**Notación de las expresiones:** `π` proyección, `σ` selección, `⋈` reunión (con su condición entre corchetes), `γ` agrupación y funciones agregadas, `τ` ordenamiento, `←` asignación a una relación intermedia, `→` renombre de una columna calculada, `∧` y, `∃` existe.

---

### Consulta individual 1: Última cita de laboratorio programada en cada unidad médica (subconsulta correlacionada con `MAX`)

* **Pregunta del dominio:** ¿Cuál es la cita de laboratorio más tardía (la de fecha más lejana) de los pacientes de cada unidad médica de adscripción, a quién pertenece y en qué estatus está?
* **Por qué es correlacionada:** la subconsulta usa `p.unidad_medica_adscripcion` de la consulta externa. Para cada cita candidata, PostgreSQL calcula el `MAX` de las citas de *esa misma unidad* y compara. No es el máximo global del catálogo, sino un máximo distinto por cada grupo.
* **Diferencia con la consulta 17 del equipo:** la 17 busca un único máximo para toda la base (subconsulta escalar sin correlación). Aquí hay un máximo por unidad.

* **Álgebra relacional extendida.** La subconsulta correlacionada equivale a calcular el máximo por grupo y reunirlo de nuevo con la relación base:

```text
B ← π[unidad_medica_adscripcion, nombre, id_cita, fecha_hora_laboratorio, estatus_asistencia](
        paciente ⋈[nss = nss_paciente] orden_medica ⋈[folio_orden] cita
    )
```

```text
U ← γ[unidad_medica_adscripcion ; max(fecha_hora_laboratorio) → ultima](B)
```

```text
R ← π[unidad_medica_adscripcion, nombre, id_cita, fecha_hora_laboratorio, estatus_asistencia](
        B ⋈[B.unidad_medica_adscripcion = U.unidad_medica_adscripcion ∧ B.fecha_hora_laboratorio = U.ultima] U
    )
```

* **Sentencia SQL en PostgreSQL:**

```sql
SELECT p.unidad_medica_adscripcion,
       p.nombre AS paciente,
       c.id_cita,
       c.fecha_hora_laboratorio,
       c.estatus_asistencia
FROM cita c
JOIN orden_medica o ON o.folio_orden = c.folio_orden
JOIN paciente p     ON p.nss = o.nss_paciente
WHERE c.fecha_hora_laboratorio = (
      SELECT MAX(c2.fecha_hora_laboratorio)
      FROM cita c2
      JOIN orden_medica o2 ON o2.folio_orden = c2.folio_orden
      JOIN paciente p2     ON p2.nss = o2.nss_paciente
      WHERE p2.unidad_medica_adscripcion = p.unidad_medica_adscripcion
  )
ORDER BY p.unidad_medica_adscripcion;
```

* **Resultado obtenido en `citas_medicas_p4` (`6 filas`, una por unidad):**

| unidad_medica_adscripcion | paciente | id_cita | fecha_hora_laboratorio | estatus_asistencia |
| :--- | :--- | ---: | :--- | :--- |
| HGR No. 2 Villa Coapa | Mateo Sánchez Treviño | 159 | 2026-10-19 11:45 | NO_ASISTIO |
| HGZ No. 1 Gabriel Mancera | Fernanda Ramírez Palma | 199 | 2026-10-19 09:45 | NO_ASISTIO |
| HGZ No. 24 Insurgentes | Diego Flores Cruz | 38 | 2026-10-17 16:30 | CANCELADA |
| UMF No. 10 Chuviscar | Valeria Quintanar Sánchez | 78 | 2026-10-17 14:30 | CANCELADA |
| UMF No. 20 Vallejo | Sofía Treviño Ruiz | 198 | 2026-10-17 08:30 | CANCELADA |
| UMF No. 41 Magdalena | Luis Ruiz Aguilar | 39 | 2026-10-19 17:45 | NO_ASISTIO |

* **Lectura del resultado:** hay seis unidades médicas y exactamente seis filas, así que ninguna unidad tiene empate en su última cita. Ninguna de esas seis citas llegó a realizarse (`NO_ASISTIO` o `CANCELADA`).

---

### Consulta individual 2: Unidades médicas con mayor espera entre agendar la cita y tomar la muestra (`GROUP BY`, `HAVING` y aritmética de fechas)

* **Pregunta del dominio:** ¿Qué unidades médicas hacen esperar a sus pacientes, en promedio, **más de 5.5 días** entre el día en que se agenda la cita (`fecha_hora_agendamiento`) y el día de la toma de muestra (`fecha_hora_laboratorio`), cuántas citas tienen y cuál es su espera máxima?
* **Por qué es útil:** la regla de las ventanillas es atender rápido; si una unidad concentra esperas largas, hay que revisar su agenda. No es la misma medida que la anticipación respecto al médico (15 a 30 días), que controla el disparador `trg_validar_anticipacion_cita`.
* **Por qué `HAVING` y no `WHERE`:** la condición `> 5.5` es sobre el promedio de un grupo, que solo existe después de agrupar. `WHERE` filtra filas antes de agrupar y no puede ver `AVG`.
* **Conversión de zona horaria:** ambas columnas son `TIMESTAMP WITH TIME ZONE`; se convierten a fecha local con `AT TIME ZONE 'America/Mexico_City'` para contar días calendario de la Ciudad de México.

* **Álgebra relacional extendida:**

```text
E ← π[unidad_medica_adscripcion, espera ← fecha(fecha_hora_laboratorio) − fecha(fecha_hora_agendamiento)](
        paciente ⋈[nss = nss_paciente] orden_medica ⋈[folio_orden] cita
    )
```

```text
G ← γ[unidad_medica_adscripcion ; count(*) → citas, avg(espera) → espera_promedio, max(espera) → espera_maxima](E)
```

```text
R ← τ[espera_promedio ↓]( σ[espera_promedio > 5.5](G) )
```

* **Sentencia SQL en PostgreSQL:**

```sql
SELECT p.unidad_medica_adscripcion,
       COUNT(*) AS citas,
       ROUND(AVG(
           (c.fecha_hora_laboratorio  AT TIME ZONE 'America/Mexico_City')::date
         - (c.fecha_hora_agendamiento AT TIME ZONE 'America/Mexico_City')::date
       ), 2) AS espera_promedio_dias,
       MAX(
           (c.fecha_hora_laboratorio  AT TIME ZONE 'America/Mexico_City')::date
         - (c.fecha_hora_agendamiento AT TIME ZONE 'America/Mexico_City')::date
       ) AS espera_maxima_dias
FROM cita c
JOIN orden_medica o ON o.folio_orden = c.folio_orden
JOIN paciente p     ON p.nss = o.nss_paciente
GROUP BY p.unidad_medica_adscripcion
HAVING AVG(
           (c.fecha_hora_laboratorio  AT TIME ZONE 'America/Mexico_City')::date
         - (c.fecha_hora_agendamiento AT TIME ZONE 'America/Mexico_City')::date
       ) > 5.5
ORDER BY espera_promedio_dias DESC;
```

* **Resultado obtenido en `citas_medicas_p4` (`3 filas`):**

| unidad_medica_adscripcion | citas | espera_promedio_dias | espera_maxima_dias |
| :--- | ---: | ---: | ---: |
| HGZ No. 24 Insurgentes | 43 | 5.93 | 9 |
| UMF No. 20 Vallejo | 27 | 5.81 | 9 |
| HGR No. 2 Villa Coapa | 45 | 5.56 | 9 |

* **Verificación:** sin el `HAVING` el catálogo tiene `6` unidades; las otras tres quedan fuera porque su promedio es `5.35` (UMF No. 41 Magdalena), `5.15` (HGZ No. 1 Gabriel Mancera) y `5.03` (UMF No. 10 Chuviscar). Las `43 + 27 + 45 = 115` citas de las tres unidades salen de las `220` totales junto con las `105` de las otras tres (`34 + 40 + 31`).

---

### Consulta individual 3: Órdenes médicas que exigen muestra de sangre y de orina (cálculo relacional de tuplas con dos `EXISTS` correlacionados)

* **Pregunta del dominio:** ¿Cuáles son las órdenes médicas que incluyen al mismo tiempo al menos un estudio de sangre y al menos un estudio de orina, con su paciente y su médico emisor?
* **Para qué sirve:** esos pacientes necesitan dos tipos de recolección en la misma visita (tubo de sangre y frasco de orina), y conviene preparar el material de ambos de antemano.
* **Por qué es correlacionada:** cada `EXISTS` usa `o.folio_orden` de la orden que se está evaluando en la consulta externa. Se necesitan **dos** cuantificadores existenciales independientes porque una sola reunión con `prueba_sangre` y `prueba_orina` exigiría que el *mismo* estudio fuera de sangre y de orina, lo cual es imposible.

* **Expresión en cálculo relacional de tuplas (TRC), con todas las variables atadas a su relación:**

```text
{ o.folio_orden, p.nss, p.nombre, o.medico_emisor |
  orden_medica(o) ∧ paciente(p) ∧ o.nss_paciente = p.nss
  ∧ ∃ oe1 ( orden_estudio(oe1) ∧ oe1.folio_orden = o.folio_orden
            ∧ ∃ ps ( prueba_sangre(ps) ∧ ps.id_estudio = oe1.id_estudio ) )
  ∧ ∃ oe2 ( orden_estudio(oe2) ∧ oe2.folio_orden = o.folio_orden
            ∧ ∃ po ( prueba_orina(po) ∧ po.id_estudio = oe2.id_estudio ) )
}
```

* **Misma expresión en la sintaxis de TRC de RelaX (estilo usado por el equipo en `calculo.md`):**

```text
{ o.folio_orden, p.nss, p.nombre, o.medico_emisor |
  orden_medica(o) and paciente(p) and o.nss_paciente = p.nss
  and exists oe1 (
    orden_estudio(oe1) and oe1.folio_orden = o.folio_orden
    and exists ps (prueba_sangre(ps) and ps.id_estudio = oe1.id_estudio)
  )
  and exists oe2 (
    orden_estudio(oe2) and oe2.folio_orden = o.folio_orden
    and exists po (prueba_orina(po) and po.id_estudio = oe2.id_estudio)
  )
}
```

* **Sentencia SQL en PostgreSQL:**

```sql
SELECT o.folio_orden,
       p.nss,
       p.nombre,
       o.medico_emisor
FROM orden_medica o
JOIN paciente p ON p.nss = o.nss_paciente
WHERE EXISTS (
        SELECT 1
        FROM orden_estudio oe
        JOIN prueba_sangre ps ON ps.id_estudio = oe.id_estudio
        WHERE oe.folio_orden = o.folio_orden
      )
  AND EXISTS (
        SELECT 1
        FROM orden_estudio oe
        JOIN prueba_orina po ON po.id_estudio = oe.id_estudio
        WHERE oe.folio_orden = o.folio_orden
      )
ORDER BY o.folio_orden;
```

* **Resultado obtenido en `citas_medicas_p4` (`15 filas`):**

| folio_orden | nss | nombre | medico_emisor |
| :--- | :--- | :--- | :--- |
| ORD-2026-0006 | 11000000006 | Diego López Mendoza | Dr. Alejandro Navarro (Ced. 34567890) |
| ORD-2026-0021 | 11000000021 | Sebastián Aguilar Flores | Dra. Elena Martínez (Ced. 23456789) |
| ORD-2026-0036 | 11000000036 | Diego López Flores | Dr. Héctor Castillo (Ced. 56789012) |
| ORD-2026-0051 | 11000000051 | Sofía Vega Morales | Dr. Roberto Gómez (Ced. 12345678) |
| ORD-2026-0066 | 11000000066 | Joel Aguilar Torres | Dr. Roberto Gómez (Ced. 12345678) |
| ORD-2026-0081 | 11000000081 | Joel Pérez Torres | Dr. Alejandro Navarro (Ced. 34567890) |
| ORD-2026-0096 | 11000000096 | Lucía Ruiz Treviño | Dra. Patricia Morales (Ced. 45678901) |
| ORD-2026-0111 | 11000000111 | Mateo Quintanar Ruiz | Dr. Roberto Gómez (Ced. 12345678) |
| ORD-2026-0126 | 11000000126 | Fernanda Treviño Aguilar | Dra. Elena Martínez (Ced. 23456789) |
| ORD-2026-0141 | 11000000141 | Camila Flores Ramírez | Dra. Patricia Morales (Ced. 45678901) |
| ORD-2026-0156 | 11000000156 | Carlos Treviño Ruiz | Dr. Héctor Castillo (Ced. 56789012) |
| ORD-2026-0171 | 11000000171 | Sofía Flores Aguilar | Dr. Roberto Gómez (Ced. 12345678) |
| ORD-2026-0186 | 11000000186 | Luis Morales Quintanar | Dr. Alejandro Navarro (Ced. 34567890) |
| ORD-2026-0201 | 11000000201 | Lucía Vega Flores | Dra. Elena Martínez (Ced. 23456789) |
| ORD-2026-0216 | 11000000216 | Lucía Flores Vega | Dr. Alejandro Navarro (Ced. 34567890) |

* **Verificación:** cada orden tiene exactamente dos estudios. La orden `ORD-2026-0006` pide el estudio `6` (Electrolitos Séricos, sangre) y el `7` (Examen General de Orina, orina), por eso aparece. Las órdenes aparecen cada `15` folios (`6, 21, 36, …`), que es la repetición del catálogo de `15` estudios, y de ahí salen las `15` filas.

---

## 2. Explicación con mis palabras de un disparador del equipo: `trg_validar_emision_resultado`

Elegí este disparador porque tiene que ver con lo que hace el laboratorio al final del proceso: entregar el resultado de un estudio. Está en la migración `007-disparadores.sql` y es distinto de `trg_validar_anticipacion_cita`, que ya explicaron mis compañeros.

### Qué regla protege

Un químico solo puede capturar un resultado si se cumplen dos cosas:

1. **El paciente sí fue a la toma de muestra.** Si la cita está `CANCELADA` o `NO_ASISTIO`, no hay muestra, así que no puede haber resultado.
2. **El estudio fue pedido por el médico.** El estudio que se reporta tiene que estar en `orden_estudio` para el folio de esa cita. No se puede reportar un estudio que nadie prescribió.

### Cómo trabaja, paso a paso

* Se dispara **antes** (`BEFORE`) de cada `INSERT` en `resultado`, y también antes de un `UPDATE` que cambie `id_cita` o `id_estudio`. Lo hace **por cada fila** (`FOR EACH ROW`).
* Con el `id_cita` de la fila que quiere entrar, busca en `cita` su folio y su estatus. Si la cita no existe, lanza un error.
* Si el estatus es `CANCELADA` o `NO_ASISTIO`, lanza `RAISE EXCEPTION` y la fila no se guarda.
* Después busca con `NOT EXISTS` si el par (folio de la cita, estudio) está en `orden_estudio`. Si no está, lanza otro error.
* Si pasó las dos revisiones, `RETURN NEW` deja que la fila se guarde.

Como es `BEFORE`, un error aquí cancela la operación antes de que se escriba nada. Por eso tampoco se activa el disparador de auditoría, que es `AFTER`: nunca llega a ejecutarse.

### Por qué no bastaba un `CHECK` ni una `FOREIGN KEY`

* Un `CHECK` solo puede mirar columnas de la propia fila de `resultado`; no puede consultar el estatus de `cita`.
* Una llave foránea solo comprueba que algo exista en otra tabla. `resultado` guarda `id_cita` e `id_estudio`, pero no el folio, así que no se puede apuntar directamente a `orden_estudio(folio_orden, id_estudio)`. Además, ninguna llave foránea puede preguntar "¿y la cita no está cancelada?".

### Lo que comprobé que hace

Probé las tres situaciones sobre la base completa, dentro de una transacción que luego deshice (`ROLLBACK`) para no alterar los datos:

| Intento | Resultado |
| :--- | :--- |
| Resultado para la cita `4` (`NO_ASISTIO`) | `ERROR: Regla clinica violada: no se pueden emitir resultados para la cita 4 con estatus NO_ASISTIO` |
| Estudio `15` (Rotavirus) en la cita `2`, cuya orden `ORD-2026-0002` solo prescribió los estudios `2` y `3` | `ERROR: Regla clinica violada: el estudio 15 no esta prescrito en la orden ORD-2026-0002 de la cita 2` |
| Estudio `3` (Perfil Lipídico) en la cita `2` (`ASISTIO`) | `INSERT 0 1`: se guarda sin problema |

### Lo que NO cubre (limitaciones)

* **Solo revisa filas nuevas o modificadas.** En los datos semilla ya hay resultados de citas `NO_ASISTIO` y `CANCELADA` (por ejemplo, la cita `4` ya tenía un resultado), porque se cargaron antes de crear el disparador.
* **No revisa cambios posteriores del estatus.** Si una cita con resultado pasa después a `CANCELADA`, el disparador no se entera, porque solo vigila la tabla `resultado`.
* **Costo en cargas grandes.** Al ser por fila, una carga de `100,000` resultados ejecuta la función `100,000` veces y hace dos búsquedas por índice en cada una. Para cargas masivas convendría validar todo en lote con un disparador `FOR EACH STATEMENT` y tablas de transición.

---

## 3. Preparación para modificar una consulta en clase

Cada consulta se puede cambiar con un ajuste pequeño. Estas variantes las ejecuté y funcionan:

| Si piden… | Qué cambio | Qué obtengo |
| :--- | :--- | :--- |
| **C1:** la cita *más temprana* de cada unidad | Cambiar `MAX` por `MIN` en la subconsulta | `6` filas; las citas `120`, `160`, `40`, `122`, `202` y `200` (todas entre el 3 y el 7 de septiembre) |
| **C1:** la última cita *a la que sí asistieron* | Agregar `c.estatus_asistencia = 'ASISTIO'` en la consulta externa **y** `AND c2.estatus_asistencia = 'ASISTIO'` en la subconsulta | `6` filas; citas `152`, `157`, `77`, `37`, `32` y `197`. Si solo se agrega el filtro afuera, salen `0` filas, porque la última cita de cada unidad no es `ASISTIO` |
| **C1:** el total de citas de cada unidad en lugar del máximo | Reemplazar la subconsulta por `GROUP BY` con `COUNT(*)`; ya no sería correlacionada | Es el cambio de "máximo por grupo" a "agregado por grupo" |
| **C2:** otro umbral de espera | Cambiar `5.5` en el `HAVING` | Con `5.2` salen `4` unidades (se suma UMF No. 41 Magdalena, `5.35`); con `6.0` no sale ninguna |
| **C2:** solo citas que sí se realizaron | Agregar `WHERE c.estatus_asistencia = 'ASISTIO'` antes del `GROUP BY` | Es un filtro por fila, por eso va en `WHERE` y no en `HAVING` |
| **C3:** sangre y heces, o orina y heces | Cambiar `prueba_orina` por `prueba_fecal` (o `prueba_sangre` por `prueba_fecal`) | `14` filas en cada caso |
| **C3:** sangre **o** orina | Cambiar el `AND` entre los dos `EXISTS` por `OR` | `178` órdenes, porque basta con cumplir una de las dos condiciones |
| **C3:** sangre **pero no** orina | Cambiar el segundo `EXISTS` por `NOT EXISTS` | `89` órdenes con sangre y sin orina |

**Ideas clave para explicar en voz alta:**

* Una subconsulta es **correlacionada** cuando menciona una columna de la consulta de afuera (`p.unidad_medica_adscripcion` en la C1, `o.folio_orden` en la C3) y por eso se vuelve a evaluar para cada fila externa.
* `WHERE` filtra filas **antes** de agrupar; `HAVING` filtra grupos **después** de agrupar.
* `EXISTS` solo pregunta si hay al menos una fila; no importa qué devuelva el `SELECT 1`.

---

**Firma de autoría:** *Alondra Quintanar Sánchez (`AlooXoX`) — Boleta `2026630237`*
