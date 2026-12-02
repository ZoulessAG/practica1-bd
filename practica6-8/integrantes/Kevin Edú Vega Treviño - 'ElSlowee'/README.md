# Reporte de Trabajo Individual - Prácticas 6, 7 y 8
## Bases de Datos (ISC / IIA - ESCOM IPN)
*Alumno:* Kevin Edú Vega Treviño  
*Usuario de GitHub:* ElSlowee  
*Proyecto Propio:* Sistema de Citas Médicas y Laboratorio Clínico (CitasMed)  
*Fecha de Entrega:* 02 de Diciembre de 2026

---

## 1. Consultas Propias en Álgebra Relacional

Las siguientes tres consultas son de autoría individual, no repiten las 13 consultas generales del equipo y resuelven necesidades operativas del laboratorio clínico.

---

### Consulta Individual 1: Selección Booleana Compuesta y Proyección (π ∘ σ)
* *Pregunta clínica:* ¿Cuáles citas fueron programadas con 5 o más días de anticipación y su estatus actual es 'CONFIRMADA'?
* *Justificación del operador:* Combina un predicado conjuntivo (∧) sobre un atributo numérico y uno categórico antes de proyectar los datos operativos de agenda.
* *Expresión en Álgebra Relacional:*
  $$\pi_{\text{id}\textunderscore\text{cita}, \text{folio}\textunderscore\text{orden}, \text{fecha}\textunderscore\text{laboratorio}, \text{dias}\textunderscore\text{anticipacion}}(\sigma_{\text{dias}\textunderscore\text{anticipacion} \ge 5 \land \text{estatus} = \text{'CONFIRMADA'}}(\text{cita}))$$
* *Sintaxis RelaX:*
  text
  pi id_cita, folio_orden, fecha_laboratorio, dias_anticipacion (
  sigma dias_anticipacion >= 5 and estatus = 'CONFIRMADA' (cita)
  )

* *Captura de RelaX (Árbol y Resultado):*

![Consulta Individual 1](../../evidencias/relax/individual-kevin-01.png)

* *Árbol Sintáctico Relacional:*
  text
  π (id_cita, folio_orden, fecha_laboratorio, dias_anticipacion)
  │
  σ (dias_anticipacion >= 5 ∧ estatus = 'CONFIRMADA')
  │
  cita

* *Consulta SQL Equivalente en PostgreSQL:*
  sql
  SELECT id_cita,
  folio_orden,
  fecha_hora_laboratorio,
  EXTRACT(DAY FROM (fecha_hora_laboratorio - fecha_hora_agendamiento)) AS dias_anticipacion
  FROM cita
  WHERE EXTRACT(DAY FROM (fecha_hora_laboratorio - fecha_hora_agendamiento)) >= 5
  AND estatus_asistencia = 'CONFIRMADA';

* *Análisis de comportamiento:* El operador σ descarta primero todas las citas canceladas, pendientes o con menor margen de planeación, entregando a la proyección únicamente las tuplas confirmadas con al menos cinco días previos a la toma de muestra.

---

### Consulta Individual 2: Unión de Recipientes Compatibles (∪)
* *Pregunta clínica:* ¿Cuáles son todos los tipos de recipientes y frascos recolectores requeridos entre pruebas de orina y fecales?
* *Justificación del operador:* Demuestra compatibilidad de esquemas (mismo grado y dominio de texto) y eliminación automática de duplicados en la teoría de conjuntos.
* *Expresión en Álgebra Relacional:*
  $$\pi_{\text{tipo}\textunderscore\text{frasco}}(\text{prueba}\textunderscore\text{orina}) \cup \pi_{\text{tipo}\textunderscore\text{frasco}}(\text{prueba}\textunderscore\text{fecal})$$
* *Sintaxis RelaX:*
  text
  (pi tipo_frasco (prueba_orina)) union (pi tipo_frasco (prueba_fecal))

* *Captura de RelaX (Árbol y Resultado):*

![Consulta Individual 2](../../evidencias/relax/individual-kevin-02.png)

* *Árbol Sintáctico Relacional:*
  text
  ∪ (Union)
  ┌────────────┴────────────┐
  π (tipo_frasco)           π (tipo_frasco)
  │                         │
  prueba_orina              prueba_fecal

* *Consulta SQL Equivalente en PostgreSQL:*
  sql
  SELECT tipo_frasco FROM prueba_orina
  UNION
  SELECT tipo_frasco FROM prueba_fecal;

* *Análisis de comportamiento:* Si un mismo insumo (por ejemplo, frasco estéril de boca ancha) se emplea tanto en estudios urológicos como coprológicos, el operador ∪ (y UNION sin ALL en SQL) unifica ambas proyecciones y conserva una sola aparición por cada tipo de recipiente para control de almacén.

---

### Consulta Individual 3: Agrupación Multitabla con Conteo de Resultados (γ)
* *Pregunta clínica:* ¿Cuántos resultados emitidos tiene registrados cada estudio clínico en el laboratorio?
* *Justificación del operador:* Reúne el catálogo general estudio con resultado mediante id_estudio y aplica agregación particionada por nombre del estudio.
* *Expresión en Álgebra Relacional:*
  $$\gamma_{\text{nombre}\textunderscore\text{estudio}; \text{count}(\text{id}\textunderscore\text{resultado}) \rightarrow \text{total}\textunderscore\text{resultados}}(\text{estudio} \bowtie \text{resultado})$$
* *Sintaxis RelaX:*
  text
  gamma nombre_estudio; count(id_resultado)->total_resultados (estudio join resultado)

* *Captura de RelaX (Árbol y Resultado):*

![Consulta Individual 3](../../evidencias/relax/individual-kevin-03.png)

* *Árbol Sintáctico Relacional:*
```text