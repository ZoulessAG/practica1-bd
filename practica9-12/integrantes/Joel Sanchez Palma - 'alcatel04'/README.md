# Reporte de Trabajo Individual — Prácticas 9, 10, 11 y 12
## Bases de Datos (ISC — ESCOM IPN)

**Alumno:** Sánchez Palma Joel  
**Boleta:** `2026630122`  
**Grupo:** `3CV2`  
**Usuario de GitHub:** `alcatel04`  
**Proyecto:** CitasMed (Citas Médicas y Laboratorio Clínico)  
**Fecha:** Diciembre de 2026

---

## Consulta 1: Inasistencias con estudios de sangre en ayuno (correlacionada, EXISTS)

* **Pregunta del dominio:** ¿Qué pacientes no asistieron a una cita que incluía un estudio de sangre con 8 horas o más de ayuno?

* **Cálculo relacional de tuplas:**

```math
\{ c.id\_cita, o.folio\_orden, p.nombre, o.medico\_emisor \mid cita(c) \land orden\_medica(o) \land paciente(p) \land c.folio\_orden = o.folio\_orden \land o.nss\_paciente = p.nss \land c.estatus\_asistencia = \text{'NO\_ASISTIO'} \land \exists oe\, \exists ps\, (orden\_estudio(oe) \land prueba\_sangre(ps) \land oe.folio\_orden = o.folio\_orden \land ps.id\_estudio = oe.id\_estudio \land ps.ayuno\_horas \geq 8) \}
```

* **Sentencia SQL en PostgreSQL:**

```sql
SELECT c.id_cita, o.folio_orden, p.nombre, o.medico_emisor
FROM cita c JOIN orden_medica o ON o.folio_orden=c.folio_orden JOIN paciente p ON p.nss=o.nss_paciente
WHERE c.estatus_asistencia='NO_ASISTIO' AND EXISTS (SELECT 1 FROM orden_estudio oe JOIN prueba_sangre ps ON ps.id_estudio=oe.id_estudio WHERE oe.folio_orden=o.folio_orden AND ps.ayuno_horas>=8)
ORDER BY c.id_cita;
```

* **Resultado (15 filas):**

| id_cita | folio_orden | nombre | medico_emisor |
| --- | --- | --- | --- |
| 4 | ORD-2026-0004 | Sofía Treviño Morales | Dr. Roberto Gómez (Ced. 12345678) |
| 19 | ORD-2026-0019 | Alondra Pérez Aguilar | Dra. Elena Martínez (Ced. 23456789) |
| 34 | ORD-2026-0034 | Camila Quintanar García | Dra. Elena Martínez (Ced. 23456789) |
| 49 | ORD-2026-0049 | Diego Mendoza Flores | Dr. Alejandro Navarro (Ced. 34567890) |
| 64 | ORD-2026-0064 | Diego Aguilar Vega | Dra. Elena Martínez (Ced. 23456789) |
| 79 | ORD-2026-0079 | Carlos Mendoza Ramírez | Dra. Patricia Morales (Ced. 45678901) |
| 94 | ORD-2026-0094 | Mateo Mendoza Flores | Dr. Héctor Castillo (Ced. 56789012) |
| 109 | ORD-2026-0109 | Sofía Ruiz Palma | Dr. Roberto Gómez (Ced. 12345678) |
| 124 | ORD-2026-0124 | Sofía Torres Torres | Dr. Roberto Gómez (Ced. 12345678) |
| 139 | ORD-2026-0139 | Andrés Vega Flores | Dr. Alejandro Navarro (Ced. 34567890) |
| 154 | ORD-2026-0154 | Andrés García Sánchez | Dr. Alejandro Navarro (Ced. 34567890) |
| 169 | ORD-2026-0169 | Diego Aguilar Palma | Dr. Roberto Gómez (Ced. 12345678) |
| 184 | ORD-2026-0184 | Carlos Treviño Vega | Dr. Alejandro Navarro (Ced. 34567890) |
| 199 | ORD-2026-0199 | Fernanda Ramírez Palma | Dra. Patricia Morales (Ced. 45678901) |
| 214 | ORD-2026-0214 | Fernanda Torres Torres | Dra. Elena Martínez (Ced. 23456789) |

* **Explicación:** La subconsulta usa `o.folio_orden` de la consulta externa, por eso es correlacionada. `EXISTS` evita repetir la cita si la orden tiene varios estudios con ayuno.

---

## Consulta 2: Citas perdidas por unidad médica (agrupación)

* **Pregunta del dominio:** ¿Cuántas citas de laboratorio se perdieron (canceladas o sin asistencia) en cada unidad de adscripción del paciente?

* **Álgebra relacional extendida:**

```math
P \leftarrow \sigma_{estatus\_asistencia = \text{'CANCELADA'} \lor estatus\_asistencia = \text{'NO\_ASISTIO'}}(cita)
```

```math
R \leftarrow \gamma_{unidad\_medica\_adscripcion;\ count(id\_cita) \rightarrow citas\_perdidas}(paciente \bowtie_{nss = nss\_paciente} orden\_medica \bowtie P)
```

* **Sentencia SQL en PostgreSQL:**

```sql
SELECT p.unidad_medica_adscripcion, COUNT(*) AS citas_perdidas
FROM paciente p JOIN orden_medica o ON o.nss_paciente=p.nss JOIN cita c ON c.folio_orden=o.folio_orden
WHERE c.estatus_asistencia IN ('CANCELADA','NO_ASISTIO') GROUP BY p.unidad_medica_adscripcion
ORDER BY citas_perdidas DESC, p.unidad_medica_adscripcion;
```

* **Resultado (6 filas):**

| unidad_medica_adscripcion | citas_perdidas |
| --- | --- |
| HGZ No. 24 Insurgentes | 19 |
| HGR No. 2 Villa Coapa | 16 |
| HGZ No. 1 Gabriel Mancera | 16 |
| UMF No. 41 Magdalena | 15 |
| UMF No. 10 Chuviscar | 12 |
| UMF No. 20 Vallejo | 10 |

* **Explicación:** Primero se filtran las citas perdidas, se unen con su orden y su paciente, y se cuentan por unidad.

---

## Consulta 3: Titulares vigentes con beneficiarios que faltaron (autorreunión)

* **Pregunta del dominio:** ¿A qué titulares vigentes hay que avisar porque un beneficiario suyo no asistió al laboratorio?

* **Álgebra relacional:**

```math
T \leftarrow \rho_t(\sigma_{estatus\_vigencia = true}(paciente)), \quad B \leftarrow \rho_b(paciente)
```

```math
C \leftarrow \sigma_{estatus\_asistencia = \text{'NO\_ASISTIO'}}(cita)
```

```math
R \leftarrow \pi_{t.nss,\ t.nombre,\ b.nombre,\ id\_cita}(T \bowtie_{t.nss = b.nss\_titular} B \bowtie_{b.nss = nss\_paciente} orden\_medica \bowtie C)
```

* **Sentencia SQL en PostgreSQL:**

```sql
SELECT t.nss AS nss_titular, t.nombre AS titular, b.nombre AS beneficiario, c.id_cita
FROM paciente t JOIN paciente b ON b.nss_titular=t.nss JOIN orden_medica o ON o.nss_paciente=b.nss JOIN cita c ON c.folio_orden=o.folio_orden
WHERE t.estatus_vigencia AND c.estatus_asistencia = 'NO_ASISTIO' ORDER BY c.id_cita;
```

* **Resultado (20 filas):**

| nss_titular | titular | beneficiario | id_cita |
| --- | --- | --- | --- |
| 11000000004 | Sofía Treviño Morales | Sofía Torres Torres | 124 |
| 11000000009 | Mariana Flores Quintanar | Lucía Sánchez Aguilar | 129 |
| 11000000014 | Diego Morales Cruz | Luis Flores Aguilar | 134 |
| 11000000019 | Alondra Pérez Aguilar | Andrés Vega Flores | 139 |
| 11000000024 | Andrés Cruz Palma | Valeria Ramírez Morales | 144 |
| 11000000029 | Luis Palma García | Lucía Ramírez Vega | 149 |
| 11000000034 | Camila Quintanar García | Andrés García Sánchez | 154 |
| 11000000039 | Luis Ruiz Aguilar | Mateo Sánchez Treviño | 159 |
| 11000000044 | Carlos Aguilar Mendoza | Diego Flores Sánchez | 164 |
| 11000000049 | Diego Mendoza Flores | Diego Aguilar Palma | 169 |
| 11000000054 | Mariana Ruiz Torres | Sebastián Vega Sánchez | 174 |
| 11000000059 | Kevin Aguilar López | Mateo Mendoza Cruz | 179 |
| 11000000064 | Diego Aguilar Vega | Carlos Treviño Vega | 184 |
| 11000000069 | Sebastián Torres Vega | Alondra Morales Mendoza | 189 |
| 11000000074 | Camila Sánchez Morales | Sebastián Morales Aguilar | 194 |
| 11000000079 | Carlos Mendoza Ramírez | Fernanda Ramírez Palma | 199 |
| 11000000084 | Fernanda Morales Mendoza | Alondra Pérez Aguilar | 204 |
| 11000000089 | Carlos Quintanar Ramírez | Alondra Ruiz Cruz | 209 |
| 11000000094 | Mateo Mendoza Flores | Fernanda Torres Torres | 214 |
| 11000000099 | Carlos Palma Mendoza | Luis Quintanar Vega | 219 |

* **Explicación:** La tabla `paciente` se usa dos veces: `t` es el titular y `b` el beneficiario.

---

## Explicación del disparador `trg_validar_anticipacion_cita`

**Qué cuida:** que la toma de muestra quede entre 15 y 30 días antes de la consulta con el médico.

**Cuándo se activa:** antes (`BEFORE`) de insertar o actualizar cada fila (`FOR EACH ROW`) de `cita`.

**Qué hace:** con el folio de la fila nueva (`NEW.folio_orden`) busca en `orden_medica` la fecha de la consulta, le resta la fecha del laboratorio (hora de la Ciudad de México) y, si el resultado es menor que 15 o mayor que 30, lanza una excepción y la operación se cancela. Si está en el rango, `RETURN NEW` deja guardar la fila.

**Por qué no un `CHECK`:** la regla necesita leer otra tabla, y un `CHECK` está pensado para validar los datos de la propia fila.

**Limitación:** solo vigila `cita`. Si después se cambia `fecha_cita_medico` en `orden_medica`, el disparador no se ejecuta y la regla puede quedar incumplida.

---

**Firma de autoría:** Sánchez Palma Joel  — Boleta 2026630122
