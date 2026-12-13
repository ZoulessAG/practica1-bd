# Parte 3: Consultas Simples, Subconsultas y Analítica en SQL
## Prácticas 10 y 11 (ISC) / 11 y 12 (IIA)
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Proyecto Asignado:** Almacén Dimensional Sismológico (*Sismos* — `sismos_p4_5` y Manuscrito R3)  
**Equipo de Trabajo:** Ian Andrew Aguilar García, Kevin Edú Vega Treviño, Alondra Quintanar Sánchez, Joel Sánchez Palma  
**Grupo:** `3CV2` — Ingeniería en Sistemas Computacionales (ESCOM IPN)  
**Semestre:** `2027-1`

> **Nota sobre el Ejercicio 3.2 (`universidad_avanzada`):** Conforme a la evaluación de nuestro grupo, la Práctica 5.1 fue calificada mediante entrega de *landing page*, por lo que el cuestionario 21–40 de `universidad_avanzada` no aplica a este bloque.

---

## Ejercicio 3.1. Veintisiete Consultas Reales sobre *CitasMed*

Todas las consultas se encuentran como archivos independientes ejecutables en [`consultas/`](./consultas/) y fueron verificadas contra la instancia poblada de PostgreSQL 15 (`220` pacientes, `250` teléfonos, `220` órdenes, `220` citas, `15` estudios, `440` prescripciones `orden_estudio` y `220` resultados).

### Consulta 01 — Proyección, duplicados y orden (1/2)
1. **Pregunta del dominio:** ¿Cuáles son las combinaciones únicas de médico emisor y estatus de orden registradas en el laboratorio, ordenadas alfabéticamente?
2. **Archivo ejecutable:** [`consultas/01-proyeccion.sql`](./consultas/01-proyeccion.sql)
```sql
SELECT DISTINCT medico_emisor, estatus_orden
FROM orden_medica
ORDER BY medico_emisor ASC, estatus_orden ASC;
```
3. **Resultado devuelto por PostgreSQL (`(5 rows)`):**
```text
medico_emisor             | estatus_orden 
---------------------------------------+---------------
 Dr. Alejandro Navarro (Ced. 34567890) | ACTIVA
 Dr. Héctor Castillo (Ced. 56789012)   | ACTIVA
 Dr. Roberto Gómez (Ced. 12345678)     | ACTIVA
 Dra. Elena Martínez (Ced. 23456789)   | ACTIVA
 Dra. Patricia Morales (Ced. 45678901) | ACTIVA
(5 rows)
```
4. **Comprobación de exactitud:** En la base semilla existen exactamente 5 médicos adscritos y todas las órdenes inician con estatus_orden = 'ACTIVA', por lo que DISTINCT colapsa las 220 órdenes en exactamente 5 filas únicas.

---

### Consulta 02 — Proyección, duplicados y orden (2/2)
1. **Pregunta del dominio:** ¿Cuál es el catálogo de estudios de sangre ordenado primero de mayor a menor exigencia de ayuno y, en caso de empate, alfabéticamente por color de tapón y clave?
2. **Archivo ejecutable:** [`consultas/02-proyeccion-orden-multiple.sql`](./consultas/02-proyeccion-orden-multiple.sql)
```sql
SELECT id_estudio, tipo_tubo, color_tapon, ayuno_horas
FROM prueba_sangre
ORDER BY ayuno_horas DESC, color_tapon ASC, id_estudio ASC;
```
3. **Resultado devuelto por PostgreSQL (`(6 rows)`):**
```text
id_estudio |       tipo_tubo        | color_tapon | ayuno_horas 
------------+------------------------+-------------+-------------
          3 | Tubo seco con gel      | Amarillo    |          12
          5 | Tubo con gel separador | Rojo        |           8
          1 | Tubo con gel separador | Rojo / Oro  |           8
          6 | Tubo heparina litio    | Verde       |           8
          2 | Tubo EDTA K2           | Lila        |           0
          4 | Tubo EDTA              | Lila        |           0
(6 rows)
```
4. **Comprobación de exactitud:** Comprobado a mano sobre las 6 filas de prueba_sangre: primero aparece el estudio 3 (12 h, Amarillo), seguido de los tres estudios de 8 h ordenados por tapón (Rojo, Rojo / Oro, Verde) y al final los dos de 0 h (Lila, claves 2 y 4).

---

### Consulta 03 — Condiciones: LIKE, BETWEEN, IN y NULL (1/3)
1. **Pregunta del dominio:** ¿Qué derechohabientes cuyo nombre inicia con 'Alondra' o 'Sebastián' están adscritos a clínicas de Medicina Familiar (UMF No. 10, 20 o 41)?
2. **Archivo ejecutable:** [`consultas/03-condicion-like-in.sql`](./consultas/03-condicion-like-in.sql)
```sql
SELECT nss, nombre, unidad_medica_adscripcion, estatus_vigencia
FROM paciente
WHERE (nombre LIKE 'Alondra %' OR nombre LIKE 'Sebastián %')
  AND unidad_medica_adscripcion IN (
      'UMF No. 10 Chuviscar',
      'UMF No. 20 Vallejo',
      'UMF No. 41 Magdalena'
  )
ORDER BY unidad_medica_adscripcion ASC, nss ASC;
```
3. **Resultado devuelto por PostgreSQL (`(8 rows)`):**
```text
nss     |          nombre           | unidad_medica_adscripcion | estatus_vigencia 
-------------+---------------------------+---------------------------+------------------
 11000000016 | Alondra Pérez Flores      | UMF No. 10 Chuviscar      | t
 11000000131 | Sebastián Quintanar Pérez | UMF No. 10 Chuviscar      | t
 11000000174 | Sebastián Vega Sánchez    | UMF No. 10 Chuviscar      | t
 11000000209 | Alondra Ruiz Cruz         | UMF No. 10 Chuviscar      | t
 11000000092 | Sebastián Treviño Treviño | UMF No. 20 Vallejo        | t
 11000000128 | Sebastián Morales Morales | UMF No. 20 Vallejo        | t
 11000000003 | Sebastián García Morales  | UMF No. 41 Magdalena      | t
 11000000197 | Alondra García Morales    | UMF No. 41 Magdalena      | t
(8 rows)
```
4. **Comprobación de exactitud:** Verificado filtrando paciente por prefijo con LIKE y pertenencia exacta al subconjunto de las 3 UMF mediante IN (excluyendo HGZ y HGR).

---

### Consulta 04 — Condiciones: LIKE, BETWEEN, IN y NULL (2/3)
1. **Pregunta del dominio:** ¿Cuáles son las órdenes médicas cuya consulta con el médico tratante está programada en la primera quincena de octubre de 2026 (del 1 al 15 de octubre inclusive)?
2. **Archivo ejecutable:** [`consultas/04-condicion-between.sql`](./consultas/04-condicion-between.sql)
```sql
SELECT folio_orden, fecha_cita_medico, medico_emisor, nss_paciente
FROM orden_medica
WHERE fecha_cita_medico BETWEEN DATE '2026-10-01' AND DATE '2026-10-15'
ORDER BY fecha_cita_medico ASC, folio_orden ASC;
```
3. **Resultado devuelto por PostgreSQL (`(73 rows)`):**
```text
folio_orden  | fecha_cita_medico |             medico_emisor             | nss_paciente 
---------------+-------------------+---------------------------------------+--------------
 ORD-2026-0042 | 2026-10-02        | Dr. Héctor Castillo (Ced. 56789012)   | 11000000042
 ORD-2026-0050 | 2026-10-02        | Dra. Elena Martínez (Ced. 23456789)   | 11000000050
 ORD-2026-0122 | 2026-10-02        | Dr. Roberto Gómez (Ced. 12345678)     | 11000000122
 ORD-2026-0130 | 2026-10-02        | Dr. Héctor Castillo (Ced. 56789012)   | 11000000130
 ORD-2026-0202 | 2026-10-02        | Dra. Elena Martínez (Ced. 23456789)   | 11000000202
 ORD-2026-0210 | 2026-10-02        | Dr. Roberto Gómez (Ced. 12345678)     | 11000000210
 ORD-2026-0005 | 2026-10-03        | Dra. Patricia Morales (Ced. 45678901) | 11000000005
 ORD-2026-0085 | 2026-10-03        | Dr. Alejandro Navarro (Ced. 34567890) | 11000000085
 ORD-2026-0165 | 2026-10-03        | Dr. Roberto Gómez (Ced. 12345678)     | 11000000165
 ORD-2026-0008 | 2026-10-04        | Dra. Elena Martínez (Ced. 23456789)   | 11000000008
 ORD-2026-0016 | 2026-10-04        | Dr. Héctor Castillo (Ced. 56789012)   | 11000000016
 ORD-2026-0088 | 2026-10-04        | Dra. Patricia Morales (Ced. 45678901) | 11000000088
 ORD-2026-0096 | 2026-10-04        | Dra. Patricia Morales (Ced. 45678901) | 11000000096
 ORD-2026-0168 | 2026-10-04        | Dra. Patricia Morales (Ced. 45678901) | 11000000168
 ORD-2026-0176 | 2026-10-04        | Dra. Elena Martínez (Ced. 23456789)   | 11000000176
 ORD-2026-0043 | 2026-10-05        | Dra. Elena Martínez (Ced. 23456789)   | 11000000043
 ... [57 filas intermedias omitidas por brevedad] ...
(73 rows)
```
4. **Comprobación de exactitud:** BETWEEN en SQL es cerrado en ambos extremos [2026-10-01, 2026-10-15]; todas las filas devueltas tienen fecha_cita_medico dentro de esos 15 días exactos.

---

### Consulta 05 — Condiciones: LIKE, BETWEEN, IN y NULL (3/3)
1. **Pregunta del dominio:** ¿Cuáles son los asegurados titulares que tienen vigencia suspendida (nss_titular IS NULL y estatus_vigencia = FALSE), mostrando una etiqueta explícita en lugar de NULL?
2. **Archivo ejecutable:** [`consultas/05-condicion-manejo-null.sql`](./consultas/05-condicion-manejo-null.sql)
```sql
SELECT nss,
       nombre,
       unidad_medica_adscripcion,
       COALESCE(nss_titular::TEXT, 'TITULAR_DIRECTO') AS relacion_aseguramiento
FROM paciente
WHERE nss_titular IS NULL
  AND estatus_vigencia = FALSE
ORDER BY nss ASC;
```
3. **Resultado devuelto por PostgreSQL (`(8 rows)`):**
```text
nss     |          nombre           | unidad_medica_adscripcion | relacion_aseguramiento 
-------------+---------------------------+---------------------------+------------------------
 11000000015 | Mariana Flores Aguilar    | UMF No. 20 Vallejo        | TITULAR_DIRECTO
 11000000030 | Mariana López Morales     | UMF No. 20 Vallejo        | TITULAR_DIRECTO
 11000000045 | Sebastián Ramírez Treviño | HGZ No. 24 Insurgentes    | TITULAR_DIRECTO
 11000000060 | Mariana Morales Quintanar | UMF No. 41 Magdalena      | TITULAR_DIRECTO
 11000000075 | Juan Mendoza Torres       | HGR No. 2 Villa Coapa     | TITULAR_DIRECTO
 11000000090 | Camila Ruiz Vega          | UMF No. 41 Magdalena      | TITULAR_DIRECTO
 11000000105 | Diego Vega Ramírez        | HGZ No. 24 Insurgentes    | TITULAR_DIRECTO
 11000000120 | Sebastián Torres Palma    | HGR No. 2 Villa Coapa     | TITULAR_DIRECTO
(8 rows)
```
4. **Comprobación de exactitud:** En SQL tres-valuado 'nss_titular = NULL' devolvería UNKNOWN (0 filas); usar IS NULL recupera exactamente los 8 titulares sin vigencia (múltiplos de 15 entre 001 y 120: 015, 030, 045, 060, 075, 090, 105 y 120).

---

### Consulta 06 — Funciones agregadas y efecto de NULL (1/2)
1. **Pregunta del dominio:** ¿Cuántos pacientes totales existen frente a cuántos tienen nss_titular no nulo, y cuántos titulares únicos aseguran a esos beneficiarios?
2. **Archivo ejecutable:** [`consultas/06-agregadas-conteo-y-nulos.sql`](./consultas/06-agregadas-conteo-y-nulos.sql)
```sql
SELECT COUNT(*) AS total_filas_paciente,
       COUNT(nss_titular) AS beneficiarios_con_titular_no_nulo,
       COUNT(*) - COUNT(nss_titular) AS titulares_con_null_ignorado,
       COUNT(DISTINCT nss_titular) AS titulares_distintos_referenciados
FROM paciente;
```
3. **Resultado devuelto por PostgreSQL (`(1 row)`):**
```text
total_filas_paciente | beneficiarios_con_titular_no_nulo | titulares_con_null_ignorado | titulares_distintos_referenciados 
----------------------+-----------------------------------+-----------------------------+-----------------------------------
                  220 |                               100 |                         120 |                               100
(1 row)
```
4. **Comprobación de exactitud:** Comprobado a mano: de 220 pacientes, 120 son titulares (nss_titular IS NULL) y 100 son beneficiarios (nss_titular no nulo); COUNT(*) cuenta las 220 filas mientras COUNT(nss_titular) ignora los 120 NULL y devuelve exactamente 100.

---

### Consulta 07 — Funciones agregadas y efecto de NULL (2/2)
1. **Pregunta del dominio:** ¿Cuál es la suma total, el promedio, el mínimo y el máximo de horas de ayuno requeridas en el catálogo de pruebas de sangre?
2. **Archivo ejecutable:** [`consultas/07-agregadas-estadisticas-ayuno.sql`](./consultas/07-agregadas-estadisticas-ayuno.sql)
```sql
SELECT COUNT(*) AS estudios_sangre,
       SUM(ayuno_horas) AS suma_horas_ayuno,
       ROUND(AVG(ayuno_horas), 2) AS promedio_horas_ayuno,
       MIN(ayuno_horas) AS minimo_horas_ayuno,
       MAX(ayuno_horas) AS maximo_horas_ayuno
FROM prueba_sangre;
```
3. **Resultado devuelto por PostgreSQL (`(1 row)`):**
```text
estudios_sangre | suma_horas_ayuno | promedio_horas_ayuno | minimo_horas_ayuno | maximo_horas_ayuno 
-----------------+------------------+----------------------+--------------------+--------------------
               6 |               36 |                 6.00 |                  0 |                 12
(1 row)
```
4. **Comprobación de exactitud:** Verificado a mano sobre las 6 tuplas {8, 0, 12, 0, 8, 8}: suma = 36, promedio = 36/6 = 6.00, mínimo = 0 y máximo = 12.

---

### Consulta 08 — Agrupación GROUP BY y HAVING vs. WHERE (1/3)
1. **Pregunta del dominio:** ¿Qué unidades médicas concentran más de 35 pacientes vigentes (filtrando la vigencia fila por fila en WHERE y el tamaño del grupo en HAVING)?
2. **Archivo ejecutable:** [`consultas/08-agrupacion-having-unidades.sql`](./consultas/08-agrupacion-having-unidades.sql)
```sql
SELECT unidad_medica_adscripcion,
       COUNT(*) AS pacientes_vigentes
FROM paciente
WHERE estatus_vigencia = TRUE
GROUP BY unidad_medica_adscripcion
HAVING COUNT(*) > 35
ORDER BY pacientes_vigentes DESC, unidad_medica_adscripcion ASC;
```
3. **Resultado devuelto por PostgreSQL (`(3 rows)`):**
```text
unidad_medica_adscripcion | pacientes_vigentes 
---------------------------+--------------------
 HGR No. 2 Villa Coapa     |                 42
 HGZ No. 1 Gabriel Mancera |                 39
 HGZ No. 24 Insurgentes    |                 39
(3 rows)
```
4. **Comprobación de exactitud:** WHERE descarta primero a los 14 pacientes no vigentes antes de agrupar; luego HAVING conserva únicamente las 3 unidades hospitalarias (HGR 2, HGZ 24 y HGZ 1) que superan 35 vigentes.

---

### Consulta 09 — Agrupación GROUP BY y HAVING vs. WHERE (2/3)
1. **Pregunta del dominio:** ¿Qué médicos emisores acumulan al menos 85 estudios individuales prescritos y cuál es su primera y última fecha de consulta programada?
2. **Archivo ejecutable:** [`consultas/09-agrupacion-having-medicos.sql`](./consultas/09-agrupacion-having-medicos.sql)
```sql
SELECT o.medico_emisor,
       COUNT(DISTINCT o.folio_orden) AS total_ordenes,
       COUNT(oe.id_estudio) AS total_estudios_prescritos,
       MIN(o.fecha_cita_medico) AS primera_consulta,
       MAX(o.fecha_cita_medico) AS ultima_consulta
FROM orden_medica o
JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
GROUP BY o.medico_emisor
HAVING COUNT(oe.id_estudio) >= 85
ORDER BY total_estudios_prescritos DESC;
```
3. **Resultado devuelto por PostgreSQL (`(3 rows)`):**
```text
medico_emisor             | total_ordenes | total_estudios_prescritos | primera_consulta | ultima_consulta 
---------------------------------------+---------------+---------------------------+------------------+-----------------
 Dr. Alejandro Navarro (Ced. 34567890) |            52 |                       104 | 2026-09-18       | 2026-11-18
 Dr. Roberto Gómez (Ced. 12345678)     |            45 |                        90 | 2026-09-24       | 2026-11-10
 Dra. Elena Martínez (Ced. 23456789)   |            43 |                        86 | 2026-09-18       | 2026-11-10
(3 rows)
```
4. **Comprobación de exactitud:** Cada orden tiene exactamente 2 estudios en orden_estudio; por tanto solo los médicos con >= 43 órdenes (>= 86 estudios: Navarro 104, Gómez 90, Martínez 86) superan el umbral HAVING >= 85, quedando fuera Castillo (84) y Morales (76).

---

### Consulta 10 — Agrupación GROUP BY y HAVING vs. WHERE (3/3)
1. **Pregunta del dominio:** ¿Qué tipos de tubo de recolección para estudios con ayuno obligatorio (WHERE ayuno_horas > 0) se emplean en 2 o más pruebas distintas (HAVING COUNT(*) >= 2)?
2. **Archivo ejecutable:** [`consultas/10-agrupacion-having-tubos.sql`](./consultas/10-agrupacion-having-tubos.sql)
```sql
SELECT tipo_tubo,
       COUNT(*) AS cantidad_estudios,
       SUM(ayuno_horas) AS horas_ayuno_acumuladas
FROM prueba_sangre
WHERE ayuno_horas > 0
GROUP BY tipo_tubo
HAVING COUNT(*) >= 2
ORDER BY cantidad_estudios DESC;
```
3. **Resultado devuelto por PostgreSQL (`(1 row)`):**
```text
tipo_tubo        | cantidad_estudios | horas_ayuno_acumuladas 
------------------------+-------------------+------------------------
 Tubo con gel separador |                 2 |                     16
(1 row)
```
4. **Comprobación de exactitud:** Verificado a mano en las 6 filas de prueba_sangre: WHERE descarta primero los 2 tubos EDTA de 0 h; de los 4 restantes, solo 'Tubo con gel separador' agrupa 2 estudios (claves 1 y 5, sumando 8+8 = 16 horas).

---

### Consulta 11 — Reuniones: interna, externa, autorreunión y multitabla (1/4)
1. **Pregunta del dominio:** ¿Cuál es el detalle técnico (tipo de frasco y volumen mínimo) de cada estudio urológico uniendo internamente estudio y prueba_orina?
2. **Archivo ejecutable:** [`consultas/11-reunion-interna.sql`](./consultas/11-reunion-interna.sql)
```sql
SELECT e.id_estudio,
       e.nombre_estudio,
       po.tipo_frasco,
       po.volumen_minimo
FROM estudio e
INNER JOIN prueba_orina po ON e.id_estudio = po.id_estudio
ORDER BY e.id_estudio ASC;
```
3. **Resultado devuelto por PostgreSQL (`(5 rows)`):**
```text
id_estudio |        nombre_estudio         |        tipo_frasco        | volumen_minimo 
------------+-------------------------------+---------------------------+----------------
          7 | Examen General de Orina (EGO) | Frasco estéril boca ancha | 30 ml
          8 | Urocultivo con Antibiograma   | Frasco estéril sellado    | 20 ml
          9 | Depuración de Creatinina 24h  | Garrafón recolector 3L    | 500 ml
         10 | Microalbuminuria en Orina     | Frasco estéril 100 ml     | 15 ml
         11 | Prueba de Embarazo en Orina   | Frasco limpio             | 10 ml
(5 rows)
```
4. **Comprobación de exactitud:** La reunión interna descarta los 10 estudios de sangre y heces y conserva exactamente las 5 pruebas de orina (id_estudio 7 al 11).

---

### Consulta 12 — Reuniones: interna, externa, autorreunión y multitabla (2/4)
1. **Pregunta del dominio:** ¿Cuántos estudios prescritos en orden_estudio tienen resultado emitido y cuántos quedarían ocultos si se usara INNER JOIN en vez de LEFT OUTER JOIN contra resultado?
2. **Archivo ejecutable:** [`consultas/12-reunion-externa-vs-interna.sql`](./consultas/12-reunion-externa-vs-interna.sql)
```sql
SELECT COUNT(*) AS total_prescripciones_con_left_join,
       COUNT(r.id_resultado) AS prescripciones_que_veria_inner_join,
       COUNT(*) - COUNT(r.id_resultado) AS filas_que_perderia_inner_join
FROM cita c
INNER JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
LEFT OUTER JOIN resultado r  ON c.id_cita = r.id_cita AND oe.id_estudio = r.id_estudio;
```
3. **Resultado devuelto por PostgreSQL (`(1 row)`):**
```text
total_prescripciones_con_left_join | prescripciones_que_veria_inner_join | filas_que_perderia_inner_join 
------------------------------------+-------------------------------------+-------------------------------
                                440 |                                 220 |                           220
(1 row)
```
4. **Comprobación de exactitud:** Demostración exacta de pérdida en INNER JOIN: existen 440 pares (cita, estudio prescrito), pero solo 220 resultados capturados; un INNER JOIN con resultado perdería exactamente las 220 prescripciones aún pendientes.

---

### Consulta 13 — Reuniones: interna, externa, autorreunión y multitabla (3/4)
1. **Pregunta del dominio:** ¿Qué parejas de titular vigente y beneficiario vigente comparten exactamente la misma unidad médica de adscripción?
2. **Archivo ejecutable:** [`consultas/13-autorreunion-misma-clinica.sql`](./consultas/13-autorreunion-misma-clinica.sql)
```sql
SELECT t.nss AS nss_titular,
       t.nombre AS nombre_titular,
       b.nss AS nss_beneficiario,
       b.nombre AS nombre_beneficiario,
       t.unidad_medica_adscripcion AS unidad_compartida
FROM paciente t
INNER JOIN paciente b ON b.nss_titular = t.nss
WHERE t.estatus_vigencia = TRUE
  AND b.estatus_vigencia = TRUE
  AND t.unidad_medica_adscripcion = b.unidad_medica_adscripcion
ORDER BY t.nss ASC, b.nss ASC;
```
3. **Resultado devuelto por PostgreSQL (`(17 rows)`):**
```text
nss_titular |      nombre_titular      | nss_beneficiario |    nombre_beneficiario    |     unidad_compartida     
-------------+--------------------------+------------------+---------------------------+---------------------------
 11000000006 | Diego López Mendoza      | 11000000126      | Fernanda Treviño Aguilar  | HGR No. 2 Villa Coapa
 11000000016 | Alondra Pérez Flores     | 11000000136      | Mateo Flores Sánchez      | UMF No. 10 Chuviscar
 11000000025 | Fernanda Ruiz Pérez      | 11000000145      | Alondra Palma López       | HGZ No. 1 Gabriel Mancera
 11000000031 | Sofía Cruz Morales       | 11000000151      | Valeria Palma García      | HGR No. 2 Villa Coapa
 11000000035 | Mariana Mendoza Ramírez  | 11000000155      | Fernanda Vega Pérez       | UMF No. 20 Vallejo
 11000000038 | Diego Flores Cruz        | 11000000158      | Alondra Quintanar Ruiz    | HGZ No. 24 Insurgentes
 11000000044 | Carlos Aguilar Mendoza   | 11000000164      | Diego Flores Sánchez      | HGR No. 2 Villa Coapa
 11000000046 | Joel Treviño López       | 11000000166      | Camila Palma Palma        | HGR No. 2 Villa Coapa
 11000000058 | Sofía Ramírez Torres     | 11000000178      | Juan Torres Aguilar       | UMF No. 20 Vallejo
 11000000062 | Lucía Sánchez Mendoza    | 11000000182      | Mateo Sánchez Sánchez     | HGZ No. 1 Gabriel Mancera
 11000000063 | Andrés García Quintanar  | 11000000183      | Valeria Torres Palma      | HGZ No. 24 Insurgentes
 11000000070 | Camila Pérez García      | 11000000190      | Andrés Torres Quintanar   | HGR No. 2 Villa Coapa
 11000000071 | Fernanda Sánchez Flores  | 11000000191      | Valeria Cruz Mendoza      | HGZ No. 24 Insurgentes
 11000000074 | Camila Sánchez Morales   | 11000000194      | Sebastián Morales Aguilar | HGZ No. 1 Gabriel Mancera
 11000000089 | Carlos Quintanar Ramírez | 11000000209      | Alondra Ruiz Cruz         | UMF No. 10 Chuviscar
 11000000097 | Juan Sánchez Aguilar     | 11000000217      | Lucía Palma Vega          | UMF No. 41 Magdalena
 11000000098 | Valeria Quintanar Ruiz   | 11000000218      | Carlos Ruiz Torres        | UMF No. 41 Magdalena
(17 rows)
```
4. **Comprobación de exactitud:** Autorreunión de paciente consigo misma (roles titular t y beneficiario b); comprobado verificando que en cada fila devuelta unidad_medica_adscripcion coincide en ambos registros.

---

### Consulta 14 — Reuniones: interna, externa, autorreunión y multitabla (4/4)
1. **Pregunta del dominio:** ¿Cuáles son los resultados emitidos para pruebas coprológicas en citas donde el paciente sí asistió, reuniendo 5 tablas (resultado, cita, orden_medica, estudio y prueba_fecal)?
2. **Archivo ejecutable:** [`consultas/14-reunion-cuatro-tablas.sql`](./consultas/14-reunion-cuatro-tablas.sql)
```sql
SELECT r.id_resultado,
       c.id_cita,
       o.folio_orden,
       e.nombre_estudio,
       pf.tipo_frasco,
       r.valor_obtenido
FROM resultado r
INNER JOIN cita c         ON r.id_cita = c.id_cita
INNER JOIN orden_medica o ON c.folio_orden = o.folio_orden
INNER JOIN estudio e      ON r.id_estudio = e.id_estudio
INNER JOIN prueba_fecal pf ON e.id_estudio = pf.id_estudio
WHERE c.estatus_asistencia = 'ASISTIO'
ORDER BY r.id_resultado ASC;
```
3. **Resultado devuelto por PostgreSQL (`(14 rows)`):**
```text
id_resultado | id_cita |  folio_orden  |              nombre_estudio               |          tipo_frasco           | valor_obtenido 
--------------+---------+---------------+-------------------------------------------+--------------------------------+----------------
           12 |      12 | ORD-2026-0012 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
           27 |      27 | ORD-2026-0027 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
           42 |      42 | ORD-2026-0042 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
           57 |      57 | ORD-2026-0057 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
           72 |      72 | ORD-2026-0072 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
           87 |      87 | ORD-2026-0087 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          102 |     102 | ORD-2026-0102 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          117 |     117 | ORD-2026-0117 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          132 |     132 | ORD-2026-0132 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          147 |     147 | ORD-2026-0147 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          162 |     162 | ORD-2026-0162 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          177 |     177 | ORD-2026-0177 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          192 |     192 | ORD-2026-0192 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
          207 |     207 | ORD-2026-0207 | Coproparasitoscópico Seriado (3 muestras) | Frasco estéril con conservador | 185
(14 rows)
```
4. **Comprobación de exactitud:** Cruza 5 relaciones por claves primarias/foráneas y filtra únicamente estatus 'ASISTIO' dentro del subconjunto de estudios fecales (claves 12 a 15).

---

### Consulta 15 — Operaciones de conjuntos (1/2)
1. **Pregunta del dominio:** ¿Qué asegurados titulares vigentes NO tienen ningún beneficiario registrado a su cargo (diferencia de conjuntos EXCEPT)?
2. **Archivo ejecutable:** [`consultas/15-conjuntos-except.sql`](./consultas/15-conjuntos-except.sql)
```sql
SELECT nss
FROM paciente
WHERE nss_titular IS NULL
  AND estatus_vigencia = TRUE
EXCEPT
SELECT nss_titular AS nss
FROM paciente
WHERE nss_titular IS NOT NULL
ORDER BY nss ASC;
```
3. **Resultado devuelto por PostgreSQL (`(18 rows)`):**
```text
nss     
-------------
 11000000101
 11000000102
 11000000103
 11000000104
 11000000106
 11000000107
 11000000108
 11000000109
 11000000110
 11000000111
 11000000112
 11000000113
 11000000114
 11000000115
 11000000116
 11000000117
 11000000118
 11000000119
(18 rows)
```
4. **Comprobación de exactitud:** De los 120 titulares, los primeros 100 tienen beneficiario asignado y los últimos 20 (101..120) no; al excluir en el primer SELECT a los 2 no vigentes de ese tramo (105 y 120), EXCEPT devuelve exactamente 20 - 2 = 18 titulares vigentes sin beneficiarios.

---

### Consulta 16 — Operaciones de conjuntos (2/2)
1. **Pregunta del dominio:** ¿Qué estudios clínicos aparecen prescritos tanto en citas 'CONFIRMADA' como en citas 'ASISTIO' (INTERSECT entre dos proyecciones compatibles)?
2. **Archivo ejecutable:** [`consultas/16-conjuntos-intersect-union.sql`](./consultas/16-conjuntos-intersect-union.sql)
```sql
(
    SELECT oe.id_estudio, e.nombre_estudio
    FROM cita c
    JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
    JOIN estudio e ON oe.id_estudio = e.id_estudio
    WHERE c.estatus_asistencia = 'CONFIRMADA'
)
INTERSECT
(
    SELECT oe.id_estudio, e.nombre_estudio
    FROM cita c
    JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
    JOIN estudio e ON oe.id_estudio = e.id_estudio
    WHERE c.estatus_asistencia = 'ASISTIO'
)
ORDER BY id_estudio ASC;
```
3. **Resultado devuelto por PostgreSQL (`(3 rows)`):**
```text
id_estudio |              nombre_estudio               
------------+-------------------------------------------
          2 | Biometría Hemática Completa
          7 | Examen General de Orina (EGO)
         12 | Coproparasitoscópico Seriado (3 muestras)
(3 rows)
```
4. **Comprobación de exactitud:** Como el estatus cicla cada 5 citas y los estudios ciclan cada 15 órdenes (MCD(15,5) = 5), las citas 'CONFIRMADA' y 'ASISTIO' solo coinciden en los estudios frontera {2, 7, 12}, devolviendo exactamente esas 3 filas.

---

### Consulta 17 — Subconsultas en WHERE (1/3)
1. **Pregunta del dominio:** ¿Qué citas se agendaron con el número máximo exacto de días de anticipación permitido observado en toda la base (subconsulta escalar de una sola fila)?
2. **Archivo ejecutable:** [`consultas/17-subconsulta-where-escalar.sql`](./consultas/17-subconsulta-where-escalar.sql)
```sql
SELECT c.id_cita,
       c.folio_orden,
       (o.fecha_cita_medico - (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE) AS dias_anticipacion
FROM cita c
JOIN orden_medica o ON c.folio_orden = o.folio_orden
WHERE (o.fecha_cita_medico - (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE) = (
    SELECT MAX(o2.fecha_cita_medico - (c2.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE)
    FROM cita c2
    JOIN orden_medica o2 ON c2.folio_orden = o2.folio_orden
)
ORDER BY c.id_cita ASC;
```
3. **Resultado devuelto por PostgreSQL (`(13 rows)`):**
```text
id_cita |  folio_orden  | dias_anticipacion 
---------+---------------+-------------------
      15 | ORD-2026-0015 |                30
      31 | ORD-2026-0031 |                30
      47 | ORD-2026-0047 |                30
      63 | ORD-2026-0063 |                30
      79 | ORD-2026-0079 |                30
      95 | ORD-2026-0095 |                30
     111 | ORD-2026-0111 |                30
     127 | ORD-2026-0127 |                30
     143 | ORD-2026-0143 |                30
     159 | ORD-2026-0159 |                30
     175 | ORD-2026-0175 |                30
     191 | ORD-2026-0191 |                30
     207 | ORD-2026-0207 |                30
(13 rows)
```
4. **Comprobación de exactitud:** La subconsulta escalar devuelve un único entero (30 días, tope superior de la regla de negocio 15..30) y la consulta externa recupera todas las citas empatadas en 30 días.

---

### Consulta 18 — Subconsultas en WHERE (2/3)
1. **Pregunta del dominio:** ¿Qué resultados clínicos corresponden a estudios que requieren tubo con gel separador (subconsulta multifila con IN)?
2. **Archivo ejecutable:** [`consultas/18-subconsulta-where-in.sql`](./consultas/18-subconsulta-where-in.sql)
```sql
SELECT id_resultado, id_cita, id_estudio, valor_obtenido, unidad_medida
FROM resultado
WHERE id_estudio IN (
    SELECT id_estudio
    FROM prueba_sangre
    WHERE tipo_tubo = 'Tubo con gel separador'
)
ORDER BY id_resultado ASC;
```
3. **Resultado devuelto por PostgreSQL (`(30 rows)`):**
```text
id_resultado | id_cita | id_estudio | valor_obtenido | unidad_medida 
--------------+---------+------------+----------------+---------------
            1 |       1 |          1 | 14.3           | g/dL
            5 |       5 |          5 | 94.2           | mg/dL
           16 |      16 |          1 | 14.3           | g/dL
           20 |      20 |          5 | 94.2           | mg/dL
           31 |      31 |          1 | 14.3           | g/dL
           35 |      35 |          5 | 94.2           | mg/dL
           46 |      46 |          1 | 14.3           | g/dL
           50 |      50 |          5 | 94.2           | mg/dL
           61 |      61 |          1 | 14.3           | g/dL
           65 |      65 |          5 | 94.2           | mg/dL
           76 |      76 |          1 | 14.3           | g/dL
           80 |      80 |          5 | 94.2           | mg/dL
           91 |      91 |          1 | 14.3           | g/dL
           95 |      95 |          5 | 94.2           | mg/dL
          106 |     106 |          1 | 14.3           | g/dL
          110 |     110 |          5 | 94.2           | mg/dL
 ... [14 filas intermedias omitidas por brevedad] ...
(30 rows)
```
4. **Comprobación de exactitud:** La subconsulta devuelve el conjunto de 2 filas {1, 5} (Química Sanguínea y Función Hepática); cada uno tiene 15 resultados en la base, sumando exactamente 30 filas.

---

### Consulta 19 — Subconsultas en WHERE (3/3)
1. **Pregunta del dominio:** ¿Qué estudios de sangre exigen un ayuno mayor o igual que TODOS los demás estudios sanguíneos del catálogo (cuantificador ALL respetando empates)?
2. **Archivo ejecutable:** [`consultas/19-subconsulta-where-all.sql`](./consultas/19-subconsulta-where-all.sql)
```sql
SELECT e.id_estudio, e.nombre_estudio, ps.ayuno_horas
FROM estudio e
JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
WHERE ps.ayuno_horas >= ALL (
    SELECT ps2.ayuno_horas
    FROM prueba_sangre ps2
)
ORDER BY e.id_estudio ASC;
```
3. **Resultado devuelto por PostgreSQL (`(1 row)`):**
```text
id_estudio |      nombre_estudio      | ayuno_horas 
------------+--------------------------+-------------
          3 | Perfil Lipídico Completo |          12
(1 row)
```
4. **Comprobación de exactitud:** Comparar >= ALL ({8, 0, 12, 0, 8, 8}) selecciona únicamente el máximo global (12 horas: estudio 3, Perfil Lipídico Completo) y seguiría devolviendo todos los empatados si hubiera más de uno.

---

### Consulta 20 — Subconsultas en FROM — Tablas derivadas (1/2)
1. **Pregunta del dominio:** ¿Cuál es el promedio y el máximo de estudios prescritos por paciente dentro de cada unidad médica (agregación de segundo nivel sobre tabla derivada)?
2. **Archivo ejecutable:** [`consultas/20-subconsulta-from-resumen-clinica.sql`](./consultas/20-subconsulta-from-resumen-clinica.sql)
```sql
SELECT conteo_por_paciente.unidad_medica_adscripcion,
       COUNT(*) AS pacientes_evaluados,
       ROUND(AVG(conteo_por_paciente.estudios_paciente), 2) AS promedio_estudios_por_paciente,
       MAX(conteo_por_paciente.estudios_paciente) AS max_estudios_en_un_paciente
FROM (
    SELECT p.nss,
           p.unidad_medica_adscripcion,
           COUNT(oe.id_estudio) AS estudios_paciente
    FROM paciente p
    LEFT JOIN orden_medica o   ON p.nss = o.nss_paciente
    LEFT JOIN orden_estudio oe ON o.folio_orden = oe.folio_orden
    GROUP BY p.nss, p.unidad_medica_adscripcion
) AS conteo_por_paciente
GROUP BY conteo_por_paciente.unidad_medica_adscripcion
ORDER BY pacientes_evaluados DESC;
```
3. **Resultado devuelto por PostgreSQL (`(6 rows)`):**
```text
unidad_medica_adscripcion | pacientes_evaluados | promedio_estudios_por_paciente | max_estudios_en_un_paciente 
---------------------------+---------------------+--------------------------------+-----------------------------
 HGR No. 2 Villa Coapa     |                  45 |                           2.00 |                           2
 HGZ No. 24 Insurgentes    |                  43 |                           2.00 |                           2
 HGZ No. 1 Gabriel Mancera |                  40 |                           2.00 |                           2
 UMF No. 41 Magdalena      |                  34 |                           2.00 |                           2
 UMF No. 10 Chuviscar      |                  31 |                           2.00 |                           2
 UMF No. 20 Vallejo        |                  27 |                           2.00 |                           2
(6 rows)
```
4. **Comprobación de exactitud:** SQL estándar no permite anidar AVG(COUNT(*)) en un solo nivel; la tabla derivada calcula primero estudios por paciente (2 por cada uno de los 220 pacientes) y el nivel externo verifica promedio = 2.00 y suma de pacientes = 220.

---

### Consulta 21 — Subconsultas en FROM — Tablas derivadas (2/2)
1. **Pregunta del dominio:** ¿Cuántas citas tienen cobertura parcial de resultados (50%) frente a cobertura total (100%), calculando primero el avance por cita en una tabla derivada?
2. **Archivo ejecutable:** [`consultas/21-subconsulta-from-cobertura-orden.sql`](./consultas/21-subconsulta-from-cobertura-orden.sql)
```sql
SELECT avance_cita.porcentaje_cobertura,
       COUNT(*) AS total_citas
FROM (
    SELECT c.id_cita,
           COUNT(DISTINCT oe.id_estudio) AS prescritos,
           COUNT(DISTINCT r.id_resultado) AS emitidos,
           ROUND(100.0 * COUNT(DISTINCT r.id_resultado) / COUNT(DISTINCT oe.id_estudio), 0) AS porcentaje_cobertura
    FROM cita c
    JOIN orden_estudio oe ON c.folio_orden = oe.folio_orden
    LEFT JOIN resultado r ON c.id_cita = r.id_cita AND oe.id_estudio = r.id_estudio
    GROUP BY c.id_cita
) AS avance_cita
GROUP BY avance_cita.porcentaje_cobertura
ORDER BY avance_cita.porcentaje_cobertura ASC;
```
3. **Resultado devuelto por PostgreSQL (`(1 row)`):**
```text
porcentaje_cobertura | total_citas 
----------------------+-------------
                   50 |         220
(1 row)
```
4. **Comprobación de exactitud:** Cada una de las 220 citas tiene 2 estudios prescritos y exactamente 1 resultado emitido en los datos semilla, por lo que el 100% de las 220 citas se agrupa en 50% de cobertura (1 fila: 50% -> 220 citas).

---

### Consulta 22 — Subconsultas correlacionadas (1/3)
1. **Pregunta del dominio:** ¿Qué pacientes vigentes cuentan con al menos una cita 'CONFIRMADA' que incluye algún estudio urológico (EXISTS correlacionado)?
2. **Archivo ejecutable:** [`consultas/22-correlacionada-exists.sql`](./consultas/22-correlacionada-exists.sql)
```sql
SELECT p.nss, p.nombre, p.unidad_medica_adscripcion
FROM paciente p
WHERE p.estatus_vigencia = TRUE
  AND EXISTS (
      SELECT 1
      FROM orden_medica o
      JOIN cita c           ON c.folio_orden = o.folio_orden
      JOIN orden_estudio oe ON oe.folio_orden = o.folio_orden
      JOIN prueba_orina po  ON po.id_estudio = oe.id_estudio
      WHERE o.nss_paciente = p.nss
        AND c.estatus_asistencia = 'CONFIRMADA'
  )
ORDER BY p.nss ASC;
```
3. **Resultado devuelto por PostgreSQL (`(29 rows)`):**
```text
nss     |          nombre           | unidad_medica_adscripcion 
-------------+---------------------------+---------------------------
 11000000006 | Diego López Mendoza       | HGR No. 2 Villa Coapa
 11000000011 | Juan Mendoza Flores       | UMF No. 20 Vallejo
 11000000021 | Sebastián Aguilar Flores  | HGZ No. 24 Insurgentes
 11000000026 | Kevin Sánchez Vega        | UMF No. 20 Vallejo
 11000000036 | Diego López Flores        | UMF No. 41 Magdalena
 11000000041 | Fernanda Mendoza García   | HGZ No. 1 Gabriel Mancera
 11000000051 | Sofía Vega Morales        | UMF No. 41 Magdalena
 11000000056 | Kevin Pérez Ruiz          | UMF No. 41 Magdalena
 11000000066 | Joel Aguilar Torres       | HGR No. 2 Villa Coapa
 11000000071 | Fernanda Sánchez Flores   | HGZ No. 24 Insurgentes
 11000000081 | Joel Pérez Torres         | HGZ No. 1 Gabriel Mancera
 11000000086 | Lucía Cruz López          | HGZ No. 1 Gabriel Mancera
 11000000096 | Lucía Ruiz Treviño        | HGZ No. 1 Gabriel Mancera
 11000000101 | Sofía Ruiz Aguilar        | UMF No. 20 Vallejo
 11000000111 | Mateo Quintanar Ruiz      | UMF No. 20 Vallejo
 11000000116 | Juan Aguilar Ramírez      | UMF No. 20 Vallejo
 ... [13 filas intermedias omitidas por brevedad] ...
(29 rows)
```
4. **Comprobación de exactitud:** Evalúa por cada paciente vigente si posee alguna cita CONFIRMADA ligada a prueba_orina (id_estudio 7..11) sin duplicar al paciente aunque la orden tenga dos estudios de orina.

---

### Consulta 23 — Subconsultas correlacionadas (2/3)
1. **Pregunta del dominio:** ¿Qué pacientes con teléfono registrado NO son titulares de ningún otro derechohabiente en el sistema (NOT EXISTS correlacionado)?
2. **Archivo ejecutable:** [`consultas/23-correlacionada-not-exists.sql`](./consultas/23-correlacionada-not-exists.sql)
```sql
SELECT p.nss, p.nombre, p.unidad_medica_adscripcion
FROM paciente p
WHERE EXISTS (
    SELECT 1 FROM paciente_telefono pt WHERE pt.nss = p.nss
)
AND NOT EXISTS (
    SELECT 1 FROM paciente b WHERE b.nss_titular = p.nss
)
ORDER BY p.nss ASC;
```
3. **Resultado devuelto por PostgreSQL (`(120 rows)`):**
```text
nss     |          nombre           | unidad_medica_adscripcion 
-------------+---------------------------+---------------------------
 11000000101 | Sofía Ruiz Aguilar        | UMF No. 20 Vallejo
 11000000102 | Luis Ruiz Vega            | HGR No. 2 Villa Coapa
 11000000103 | Diego López López         | HGR No. 2 Villa Coapa
 11000000104 | Alondra Treviño Sánchez   | HGZ No. 24 Insurgentes
 11000000105 | Diego Vega Ramírez        | HGZ No. 24 Insurgentes
 11000000106 | Alondra Treviño Pérez     | HGR No. 2 Villa Coapa
 11000000107 | Diego López Pérez         | HGR No. 2 Villa Coapa
 11000000108 | Kevin García Vega         | HGZ No. 1 Gabriel Mancera
 11000000109 | Sofía Ruiz Palma          | HGZ No. 24 Insurgentes
 11000000110 | Mateo Cruz López          | UMF No. 20 Vallejo
 11000000111 | Mateo Quintanar Ruiz      | UMF No. 20 Vallejo
 11000000112 | Diego Torres Flores       | HGZ No. 24 Insurgentes
 11000000113 | Andrés Sánchez Pérez      | HGR No. 2 Villa Coapa
 11000000114 | Andrés Pérez López        | UMF No. 20 Vallejo
 11000000115 | Fernanda Torres Palma     | HGZ No. 1 Gabriel Mancera
 11000000116 | Juan Aguilar Ramírez      | UMF No. 20 Vallejo
 ... [104 filas intermedias omitidas por brevedad] ...
(120 rows)
```
4. **Comprobación de exactitud:** Los primeros 100 pacientes sí son titulares de un beneficiario; los 120 pacientes restantes (titulares 101..120 sin carga familiar + beneficiarios 121..220) tienen teléfono y no son titulares de nadie, dando exactamente 20 + 100 = 120 filas.

---

### Consulta 24 — Subconsultas correlacionadas — Universal «todos» (3/3)
1. **Pregunta del dominio:** ¿Qué órdenes médicas prescriben TODOS los estudios fecales que requieren medio de transporte especial (división relacional con doble NOT EXISTS)?
2. **Archivo ejecutable:** [`consultas/24-correlacionada-universal-todos.sql`](./consultas/24-correlacionada-universal-todos.sql)
```sql
SELECT o.folio_orden, o.nss_paciente, o.medico_emisor
FROM orden_medica o
WHERE NOT EXISTS (
    SELECT 1
    FROM prueba_fecal pf
    WHERE pf.requiere_medio_transporte = TRUE
      AND NOT EXISTS (
          SELECT 1
          FROM orden_estudio oe
          WHERE oe.folio_orden = o.folio_orden
            AND oe.id_estudio = pf.id_estudio
      )
)
ORDER BY o.folio_orden ASC;
```
3. **Resultado devuelto por PostgreSQL (`(14 rows)`):**
```text
folio_orden  | nss_paciente |             medico_emisor             
---------------+--------------+---------------------------------------
 ORD-2026-0012 | 11000000012  | Dra. Elena Martínez (Ced. 23456789)
 ORD-2026-0027 | 11000000027  | Dr. Héctor Castillo (Ced. 56789012)
 ORD-2026-0042 | 11000000042  | Dr. Héctor Castillo (Ced. 56789012)
 ORD-2026-0057 | 11000000057  | Dr. Roberto Gómez (Ced. 12345678)
 ORD-2026-0072 | 11000000072  | Dr. Héctor Castillo (Ced. 56789012)
 ORD-2026-0087 | 11000000087  | Dra. Elena Martínez (Ced. 23456789)
 ORD-2026-0102 | 11000000102  | Dr. Roberto Gómez (Ced. 12345678)
 ORD-2026-0117 | 11000000117  | Dr. Roberto Gómez (Ced. 12345678)
 ORD-2026-0132 | 11000000132  | Dr. Alejandro Navarro (Ced. 34567890)
 ORD-2026-0147 | 11000000147  | Dr. Alejandro Navarro (Ced. 34567890)
 ORD-2026-0162 | 11000000162  | Dr. Alejandro Navarro (Ced. 34567890)
 ORD-2026-0177 | 11000000177  | Dra. Elena Martínez (Ced. 23456789)
 ORD-2026-0192 | 11000000192  | Dr. Héctor Castillo (Ced. 56789012)
 ORD-2026-0207 | 11000000207  | Dr. Alejandro Navarro (Ced. 34567890)
(14 rows)
```
4. **Comprobación de exactitud:** Los estudios fecales con medio de transporte son exactamente {12, 13}; en la carga semilla las órdenes con índice congruente a 12 módulo 15 (0012, 0027, ..., 0207) tienen el par {12, 13}, devolviendo exactamente 14 filas.

---

### Consulta 25 — Consultas analíticas: CTE y funciones de ventana (1/3)
1. **Pregunta del dominio:** ¿Cuál es la tasa porcentual de asistencia efectiva frente a citas perdidas en cada unidad médica, estructurada mediante una expresión común de tabla (WITH / CTE)?
2. **Archivo ejecutable:** [`consultas/25-analitica-cte-with.sql`](./consultas/25-analitica-cte-with.sql)
```sql
WITH resumen_unidad AS (
    SELECT p.unidad_medica_adscripcion,
           COUNT(c.id_cita) AS total_citas,
           COUNT(*) FILTER (WHERE c.estatus_asistencia = 'ASISTIO') AS citas_asistidas,
           COUNT(*) FILTER (WHERE c.estatus_asistencia IN ('CANCELADA', 'NO_ASISTIO')) AS citas_perdidas
    FROM paciente p
    JOIN orden_medica o ON o.nss_paciente = p.nss
    JOIN cita c         ON c.folio_orden = o.folio_orden
    GROUP BY p.unidad_medica_adscripcion
)
SELECT unidad_medica_adscripcion,
       total_citas,
       citas_asistidas,
       citas_perdidas,
       ROUND(100.0 * citas_asistidas / total_citas, 2) AS pct_asistencia,
       ROUND(100.0 * citas_perdidas / total_citas, 2) AS pct_perdida
FROM resumen_unidad
ORDER BY pct_asistencia DESC, unidad_medica_adscripcion ASC;
```
3. **Resultado devuelto por PostgreSQL (`(6 rows)`):**
```text
unidad_medica_adscripcion | total_citas | citas_asistidas | citas_perdidas | pct_asistencia | pct_perdida 
---------------------------+-------------+-----------------+----------------+----------------+-------------
 UMF No. 41 Magdalena      |          34 |               9 |             15 |          26.47 |       44.12
 UMF No. 10 Chuviscar      |          31 |               7 |             12 |          22.58 |       38.71
 HGR No. 2 Villa Coapa     |          45 |               9 |             16 |          20.00 |       35.56
 HGZ No. 1 Gabriel Mancera |          40 |               8 |             16 |          20.00 |       40.00
 HGZ No. 24 Insurgentes    |          43 |               7 |             19 |          16.28 |       44.19
 UMF No. 20 Vallejo        |          27 |               4 |             10 |          14.81 |       37.04
(6 rows)
```
4. **Comprobación de exactitud:** La suma de total_citas de las 6 unidades médicas en la CTE es 45+43+40+34+31+27 = 220 citas exactas, y total_citas asistidas en toda la red suma 44.

---

### Consulta 26 — Consultas analíticas: CTE y funciones de ventana (2/3)
1. **Pregunta del dominio:** ¿Cuáles son los 2 estudios más prescritos dentro de cada categoría clínica (Sangre, Orina, Fecal) usando funciones de ventana particionadas (DENSE_RANK y ROW_NUMBER)?
2. **Archivo ejecutable:** [`consultas/26-analitica-ventana-ranking.sql`](./consultas/26-analitica-ventana-ranking.sql)
```sql
WITH demanda_categoria AS (
    SELECT CASE
               WHEN ps.id_estudio IS NOT NULL THEN 'Sangre'
               WHEN po.id_estudio IS NOT NULL THEN 'Orina'
               WHEN pf.id_estudio IS NOT NULL THEN 'Fecal'
               ELSE 'General'
           END AS categoria,
           e.id_estudio,
           e.nombre_estudio,
           COUNT(oe.folio_orden) AS prescripciones
    FROM estudio e
    LEFT JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
    LEFT JOIN prueba_orina po  ON e.id_estudio = po.id_estudio
    LEFT JOIN prueba_fecal pf  ON e.id_estudio = pf.id_estudio
    LEFT JOIN orden_estudio oe ON e.id_estudio = oe.id_estudio
    GROUP BY categoria, e.id_estudio, e.nombre_estudio
),
clasificados AS (
    SELECT categoria,
           id_estudio,
           nombre_estudio,
           prescripciones,
           DENSE_RANK() OVER (PARTITION BY categoria ORDER BY prescripciones DESC) AS rango_denso,
           ROW_NUMBER() OVER (PARTITION BY categoria ORDER BY prescripciones DESC, id_estudio ASC) AS pos_categoria
    FROM demanda_categoria
)
SELECT categoria, id_estudio, nombre_estudio, prescripciones, rango_denso, pos_categoria
FROM clasificados
WHERE pos_categoria <= 2
ORDER BY categoria ASC, pos_categoria ASC;
```
3. **Resultado devuelto por PostgreSQL (`(6 rows)`):**
```text
categoria | id_estudio |              nombre_estudio               | prescripciones | rango_denso | pos_categoria 
-----------+------------+-------------------------------------------+----------------+-------------+---------------
 Fecal     |         12 | Coproparasitoscópico Seriado (3 muestras) |             28 |           1 |             1
 Fecal     |         13 | Coprocultivo                              |             28 |           1 |             2
 Orina     |          7 | Examen General de Orina (EGO)             |             30 |           1 |             1
 Orina     |          8 | Urocultivo con Antibiograma               |             30 |           1 |             2
 Sangre    |          2 | Biometría Hemática Completa               |             30 |           1 |             1
 Sangre    |          3 | Perfil Lipídico Completo                  |             30 |           1 |             2
(6 rows)
```
4. **Comprobación de exactitud:** ROW_NUMBER() particionado por las 3 categorías (Fecal, Orina, Sangre) y filtrado a pos_categoria <= 2 devuelve exactamente 3 * 2 = 6 filas, mostrando además cómo DENSE_RANK conserva el rango 1 en los empates.

---

### Consulta 27 — Consultas analíticas: CTE y funciones de ventana (3/3)
1. **Pregunta del dominio:** ¿Cómo evoluciona el acumulado diario y la variación respecto al día previo (SUM OVER y LAG OVER) de consultas médicas programadas durante los primeros 10 días de octubre de 2026?
2. **Archivo ejecutable:** [`consultas/27-analitica-ventana-acumulado.sql`](./consultas/27-analitica-ventana-acumulado.sql)
```sql
WITH diario AS (
    SELECT fecha_cita_medico,
           COUNT(*) AS ordenes_dia
    FROM orden_medica
    WHERE fecha_cita_medico BETWEEN DATE '2026-10-01' AND DATE '2026-10-10'
    GROUP BY fecha_cita_medico
)
SELECT fecha_cita_medico,
       ordenes_dia,
       LAG(ordenes_dia) OVER (ORDER BY fecha_cita_medico ASC) AS ordenes_dia_anterior,
       ordenes_dia - COALESCE(LAG(ordenes_dia) OVER (ORDER BY fecha_cita_medico ASC), ordenes_dia) AS variacion_diaria,
       SUM(ordenes_dia) OVER (
           ORDER BY fecha_cita_medico ASC
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS acumulado_octubre
FROM diario
ORDER BY fecha_cita_medico ASC;
```
3. **Resultado devuelto por PostgreSQL (`(9 rows)`):**
```text
fecha_cita_medico | ordenes_dia | ordenes_dia_anterior | variacion_diaria | acumulado_octubre 
-------------------+-------------+----------------------+------------------+-------------------
 2026-10-02        |           6 |                      |                0 |                 6
 2026-10-03        |           3 |                    6 |               -3 |                 9
 2026-10-04        |           6 |                    3 |                3 |                15
 2026-10-05        |           6 |                    6 |                0 |                21
 2026-10-06        |           3 |                    6 |               -3 |                24
 2026-10-07        |           6 |                    3 |                3 |                30
 2026-10-08        |           6 |                    6 |                0 |                36
 2026-10-09        |           3 |                    6 |               -3 |                39
 2026-10-10        |           6 |                    3 |                3 |                45
(9 rows)
```
4. **Comprobación de exactitud:** En cada fila el acumulado_octubre es exactamente la suma parcial de ordenes_dia desde el 2026-10-01 hasta la fecha actual, y LAG devuelve NULL únicamente en la primera fila.

---

## Ejercicio 3.4. Tres Consultas Analíticas sobre el Almacén Asignado (*Sismos*)

Archivo ejecutable: [`consultas-sismos/sismos-analiticas.sql`](./consultas-sismos/sismos-analiticas.sql), evaluado sobre el almacén dimensional `sismos_p4_5` en PostgreSQL 15 (`319,592` eventos en `dim_sismos` / `dim_tiempo`, `196,576` hechos en `fact_impacto_sismos_imputed` y `32` entidades en `dim_zonas` / `dim_economia`) y contrastado contra las cifras oficiales del **Manuscrito R3** (*Villa Vargas & Hurtado Avilés, 2026, `Seismic_Data_Geosciences`*) y del artículo de divulgación *AZCATL*.

---

### Consulta Sismos 1: Serie Anual 2016–2025 para Magnitud ≥ 3.5 con Acumulado Móvil y Variación Interanual (`SUM OVER` y `LAG OVER`)

* **Pregunta analítica:** ¿Cuántos sismos con magnitud $\ge 3.5$ registró el catálogo del SSN por año entre `2016` y `2025`, cuál es la variación respecto al año inmediato anterior y cuánto suma el acumulado progresivo del periodo?
* **Sentencia SQL:**
```sql
WITH sismos_anuales AS (
    SELECT t.anio,
           COUNT(*) AS eventos_m35,
           ROUND(AVG(s.magnitud)::NUMERIC, 2) AS mag_promedio,
           MAX(s.magnitud) AS mag_maxima
    FROM dim_sismos s
    JOIN dim_tiempo t ON s.id_sismo = t.id_tiempo
    WHERE t.anio BETWEEN 2016 AND 2025
      AND s.magnitud >= 3.5
    GROUP BY t.anio
)
SELECT anio,
       eventos_m35,
       LAG(eventos_m35) OVER (ORDER BY anio) AS anio_previo,
       eventos_m35 - COALESCE(LAG(eventos_m35) OVER (ORDER BY anio), eventos_m35) AS variacion_anual,
       SUM(eventos_m35) OVER (ORDER BY anio ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS acumulado_2016_2025,
       mag_promedio,
       mag_maxima
FROM sismos_anuales
ORDER BY anio ASC;
```
* **Resultado real en `sismos_p4_5` (`10 filas`):**
```text
 anio | eventos_m35 | anio_previo | variacion_anual | acumulado_2016_2025 | mag_promedio | mag_maxima 
------+-------------+-------------+-----------------+---------------------+--------------+------------
 2016 |        9903 |             |               0 |                9903 |         3.74 |        6.6
 2017 |       20968 |        9903 |           11065 |               30871 |         3.80 |        8.2
 2018 |       20337 |       20968 |            -631 |               51208 |         3.76 |        7.2
 2019 |       18562 |       20337 |           -1775 |               69770 |         3.77 |        6.5
 2020 |       21685 |       18562 |            3123 |               91455 |         3.74 |        7.4
 2021 |       18848 |       21685 |           -2837 |              110303 |         3.74 |        7.1
 2022 |       18539 |       18848 |            -309 |              128842 |         3.73 |        7.7
 2023 |       15846 |       18539 |           -2693 |              144688 |         3.74 |        6.5
 2024 |       14380 |       15846 |           -1466 |              159068 |         3.76 |        6.3
 2025 |        3824 |       14380 |          -10556 |              162892 |         3.74 |        6.1
(10 rows)
```
* **Comparación con el Manuscrito R3 y explicación de la diferencia:**  
  El Manuscrito R3 reporta exactamente **`170,880` eventos del SSN** para México en la ventana `2016–2025` con $M \ge 3.5$, mientras que nuestro almacén `sismos_p4_5` acumula **`162,892` eventos** (una diferencia de `7,988` sismos). La causa exacta está en la fecha de corte del proceso ETL: `sismos_p4_5` (derivado del repositorio de 1er parcial `Seismic-Data-Visualization-System`) termina el **`2025-04-03`** (`3,824` sismos en los primeros `3.1` meses de 2025), mientras que el paquete congelado del Manuscrito R3 (`Seismic_Data_Geosciences`) cubre hasta finales de **`2025`** (`8.9` meses adicionales de actividad sísmica). Además, el salto de `+11,065` eventos en `2017` (`mag_maxima = 8.2`) coincide plenamente con la secuencia de réplicas del terremoto de Tehuantepec del 7 de septiembre de 2017 descrita en ambos artículos.

---

### Consulta Sismos 2: Clasificación Estatal por Sismicidad Imputada e Impacto Económico (`DENSE_RANK OVER` y Participación Porcentual `SUM OVER ()`)

* **Pregunta analítica:** ¿Cuáles son las 10 entidades federativas con mayor concentración de eventos en `fact_impacto_sismos_imputed`, qué porcentaje nacional representa cada una y cuál es su impacto económico promedio y puntaje Z máximo?
* **Sentencia SQL:**
```sql
WITH impacto_estatal AS (
    SELECT z.nom_ent AS entidad_federativa,
           z.pobtot AS poblacion_censo,
           COUNT(*) AS eventos_con_impacto,
           ROUND(AVG(f.impacto_economico)::NUMERIC, 2) AS impacto_econ_promedio,
           ROUND(SUM(f.impacto_economico)::NUMERIC, 2) AS impacto_econ_total,
           ROUND(MAX(f.indice_zscore)::NUMERIC, 3) AS max_zscore
    FROM fact_impacto_sismos_imputed f
    JOIN dim_zonas z    ON f.id_zonas = z.id_zonas
    JOIN dim_economia e ON f.id_economia = e.id_economia
    GROUP BY z.nom_ent, z.pobtot
)
SELECT DENSE_RANK() OVER (ORDER BY eventos_con_impacto DESC) AS ranking_sismico,
       entidad_federativa,
       eventos_con_impacto,
       ROUND(100.0 * eventos_con_impacto / SUM(eventos_con_impacto) OVER (), 2) AS pct_nacional,
       impacto_econ_promedio,
       max_zscore
FROM impacto_estatal
ORDER BY ranking_sismico ASC
LIMIT 10;
```
* **Resultado real en `sismos_p4_5` (`10 filas`):**
```text
 ranking_sismico | entidad_federativa  | eventos_con_impacto | pct_nacional | impacto_econ_promedio | max_zscore 
-----------------+---------------------+---------------------+--------------+-----------------------+------------
               1 | Oaxaca              |              112905 |        57.44 |            1333011.04 |     -0.033
               2 | Guerrero            |               50596 |        25.74 |             845426.59 |     -0.348
               3 | Jalisco             |               11101 |         5.65 |           10854723.37 |      3.533
               4 | Colima              |                9244 |         4.70 |             597219.92 |     -1.397
               5 | Baja California Sur |                4642 |         2.36 |             846963.78 |     -1.319
               6 | Sonora              |                2651 |         1.35 |            4086788.04 |      0.147
               7 | Puebla              |                1443 |         0.73 |            5256714.70 |      1.689
               8 | Sinaloa             |                1325 |         0.67 |            2229810.66 |     -0.229
               9 | Hidalgo             |                 824 |         0.42 |            2573586.18 |     -0.134
              10 | Zacatecas           |                 574 |         0.29 |             771667.06 |     -1.043
(10 rows)
```
* **Comparación con el artículo / tablero y explicación de diferencias:**  
  Tan solo **Oaxaca (`57.44%`) y Guerrero (`25.74%`) concentran el `83.18%`** de los hechos imputados, confirmando la hegemonía de la trinchera de subducción de la placa de Cocos documentada en el artículo *AZCATL* y en el tablero. La diferencia notable frente al catálogo crudo del SSN (`dim_sismos`, `319,592` filas) es la ausencia de **Chiapas y Michoacán** en el Top 10 de `fact_impacto_sismos_imputed` (`196,576` filas): en el ETL original del almacén dimensional, las abreviaturas estatales que no cruzaron de forma exacta con las claves censales de `dim_zonas`/`dim_economia` quedaron fuera de la tabla de hechos imputada (`319,592 - 196,576 = 123,016` eventos descartados), mientras que **Jalisco** alcanza el mayor `indice_zscore` (`3.533`) por su elevada producción bruta industrial expuesta.

---

### Consulta Sismos 3: Distribución Trimestral por Régimen Tectónico de Profundidad para Sismos Fuertes (M ≥ 4.5, 2016–2025, `RANK OVER PARTITION`)

* **Pregunta analítica:** ¿Cómo se distribuyen los sismos fuertes ($M \ge 4.5$, `2016–2025`) entre regímenes corticales someros ($< 40\text{ km}$), de subducción intermedia ($40\text{–}100\text{ km}$) e intraplaca profundos ($> 100\text{ km}$), y qué trimestre ocupa el primer rango de actividad dentro de cada régimen?
* **Sentencia SQL:**
```sql
WITH fuertes_regimen AS (
    SELECT CASE
               WHEN s.profundidad < 40.0 THEN '1_Somero_Cortical (<40 km)'
               WHEN s.profundidad <= 100.0 THEN '2_Subduccion_Intermedia (40-100 km)'
               ELSE '3_Intraplaca_Profundo (>100 km)'
           END AS regimen_profundidad,
           t.trimestre,
           COUNT(*) AS eventos_m45,
           ROUND(AVG(s.profundidad)::NUMERIC, 1) AS prof_media_km,
           MAX(s.magnitud) AS mag_pico
    FROM dim_sismos s
    JOIN dim_tiempo t ON s.id_sismo = t.id_tiempo
    WHERE t.anio BETWEEN 2016 AND 2025
      AND s.magnitud >= 4.5
    GROUP BY regimen_profundidad, t.trimestre
)
SELECT regimen_profundidad,
       trimestre,
       eventos_m45,
       SUM(eventos_m45) OVER (PARTITION BY regimen_profundidad) AS subtotal_regimen,
       SUM(eventos_m45) OVER () AS total_m45_2016_2025,
       RANK() OVER (PARTITION BY regimen_profundidad ORDER BY eventos_m45 DESC) AS rango_trimestral,
       prof_media_km,
       mag_pico
FROM fuertes_regimen
ORDER BY regimen_profundidad ASC, trimestre ASC;
```
* **Resultado real en `sismos_p4_5` (`12 filas`):**
```text
         regimen_profundidad         | trimestre | eventos_m45 | subtotal_regimen | total_m45_2016_2025 | rango_trimestral | prof_media_km | mag_pico 
-------------------------------------+-----------+-------------+------------------+---------------------+------------------+---------------+----------
 1_Somero_Cortical (<40 km)          |         1 |         317 |             1344 |                1781 |                3 |          14.6 |      7.2
 1_Somero_Cortical (<40 km)          |         2 |         318 |             1344 |                1781 |                2 |          13.6 |      7.4
 1_Somero_Cortical (<40 km)          |         3 |         398 |             1344 |                1781 |                1 |          15.6 |      7.7
 1_Somero_Cortical (<40 km)          |         4 |         311 |             1344 |                1781 |                4 |          14.9 |      6.4
 2_Subduccion_Intermedia (40-100 km) |         1 |          69 |              284 |                1781 |                2 |          67.2 |      6.5
 2_Subduccion_Intermedia (40-100 km) |         2 |          52 |              284 |                1781 |                4 |          67.4 |      5.4
 2_Subduccion_Intermedia (40-100 km) |         3 |         109 |              284 |                1781 |                1 |          66.6 |      8.2
 2_Subduccion_Intermedia (40-100 km) |         4 |          54 |              284 |                1781 |                3 |          70.0 |      5.7
 3_Intraplaca_Profundo (>100 km)     |         1 |          40 |              153 |                1781 |                2 |         139.4 |      5.7
 3_Intraplaca_Profundo (>100 km)     |         2 |          32 |              153 |                1781 |                4 |         134.6 |      6.9
 3_Intraplaca_Profundo (>100 km)     |         3 |          39 |              153 |                1781 |                3 |         131.9 |      5.8
 3_Intraplaca_Profundo (>100 km)     |         4 |          42 |              153 |                1781 |                1 |         132.4 |      6.0
(12 rows)
```
* **Comparación con el Manuscrito R3 y explicación de diferencias:**  
  1. El trimestre 3 (julio–septiembre) ocupa el `rango_trimestral = 1` tanto en el régimen somero (`398` eventos, pico $M = 7.7$ Coalcomán 19-sep-2022) como en el de subducción intermedia (`109` eventos, pico $M = 8.2$ Tehuantepec 07-sep-2017).  
  2. Nuestro conteo total del SSN para $M \ge 4.5$ (`2016–2025`) es de **`1,781` sismos** (`75.5%` someros $< 40\text{ km}$), mientras que el Manuscrito R3 evalúa un subconjunto de **`889` eventos emparejados** con $M \ge 4.5$ (`772 / 889 = 86.84%` de concordancia de rol padre/réplica). La diferencia entre `1,781` y `889` se debe a que el Manuscrito R3 restringe esa tabla comparativa exclusivamente a los eventos **co-detectados en la intersección espacio-temporal entre dos agencias (`SSN ∩ USGS ComCat`)**, descartando los eventos $M \ge 4.5$ registrados por el SSN que no tuvieron par unívoco dentro de la ventana de emparejamiento de ComCat.
