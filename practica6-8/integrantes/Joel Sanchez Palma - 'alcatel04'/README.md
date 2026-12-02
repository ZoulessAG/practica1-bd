# Reporte de Trabajo Individual - Prácticas 6, 7 y 8
## Bases de Datos (ISC / IIA - ESCOM IPN)
**Alumno:** Joel Sanchez Palma  
**Usuario de GitHub:** `alcatel04`  
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  

---

## 1. Consultas Propias en Álgebra Relacional

### Consulta Individual 1: Reunión de Catálogo y Especificación (⋈ ∘ σ)
* **Pregunta clínica:** ¿Cuáles son los estudios de sangre que usan tubo con gel separador y cuál es su tapón?
* **Expresión en Álgebra Relacional:**
  $$\pi_{\text{id}\textunderscore\text{estudio}, \text{nombre}\textunderscore\text{estudio}, \text{color}\textunderscore\text{tapon}}(\text{estudio} \bowtie \sigma_{\text{tipo}\textunderscore\text{tubo} = \text{'Tubo con gel separador'}}(\text{prueba}\textunderscore\text{sangre}))$$
* **Sintaxis RelaX:**
  ```text
  pi id_estudio, nombre_estudio, color_tapon (
  estudio join (sigma tipo_tubo = 'Tubo con gel separador' (prueba_sangre))
  )
  ```
* **Captura de RelaX (Árbol y Resultado):**
  ![Consulta Individual 1](../../evidencias/relax/individual-joel-01.png)
* **Árbol Sintáctico Relacional:**
 ```text
π (id_estudio, nombre_estudio, color_tapon)
                           │
                   ⋈ (Natural Join)
               ┌───────────┴───────────┐
            estudio         σ (tipo_tubo = 'Tubo con gel separador')
                                       │
                                 prueba_sangre
```
* **Consulta SQL Equivalente en PostgreSQL:**
```sql
SELECT e.id_estudio, e.nombre_estudio, ps.color_tapon
FROM estudio e
JOIN prueba_sangre ps ON e.id_estudio = ps.id_estudio
WHERE ps.tipo_tubo = 'Tubo con gel separador';
```
* **Análisis de comportamiento:** Al aplicar la selección directamente sobre prueba_sangre, únicamente sobreviven los estudios hematológicos que requieren tubo con gel separador, los cuales se cruzan por id_estudio con estudio para recuperar su nombre descriptivo en el catálogo.

### Consulta Individual 2: Reunión Externa Izquierda (⟕)
* **Pregunta clínica:** ¿Cuáles son todas las órdenes médicas registradas, preservando aquellas que aún no tienen una cita de laboratorio agendada?
* **Expresión en Álgebra Relacional:**
  $$\pi_{\text{folio}\textunderscore\text{orden}, \text{fecha}\textunderscore\text{orden}, \text{medico}\textunderscore\text{emisor}, \text{id}\textunderscore\text{cita}, \text{estatus}}(\text{orden}\textunderscore\text{medica} \mathbin{⟕} \text{cita})$$
* **Sintaxis RelaX:**
  ```text
  pi folio_orden, fecha_orden, medico_emisor, id_cita, estatus (
  orden_medica left outer join cita
  )
  ```
* **Captura de RelaX (Árbol y Resultado):**
 ![Consulta Individual 2](../../evidencias/relax/individual-joel-02.png)
* **Árbol Sintáctico Relacional:**
 ```text
π (folio_orden, fecha_orden, medico_emisor, id_cita, estatus)
                                   │
                          ⟕ (Left Outer Join)
                        ┌──────────┴──────────┐
                  orden_medica              cita
```
* **Consulta SQL Equivalente en PostgreSQL:**
```sql
SELECT om.folio_orden, om.fecha_orden, om.medico_emisor,
       c.id_cita, c.estatus_asistencia AS estatus
FROM orden_medica om
LEFT JOIN cita c ON om.folio_orden = c.folio_orden;
```
* **Análisis de comportamiento:** En una reunión interna ($\bowtie$), cualquier orden médica emitida por un facultativo que todavía no tenga cita programada en laboratorio quedaría excluida del listado. Con $\mathbin{⟕}$ se conservan todas las órdenes médicas registradas y se rellenan con NULL las columnas id_cita y estatus cuando aún no existe cita asociada.

### Consulta Individual 3: Agrupación de Catálogo por Categoría (γ)
* **Pregunta clínica:** ¿Cuántos estudios existen en el catálogo general agrupados por su tipo de categoría clínica?
* **Expresión en Álgebra Relacional:**
  $$\gamma_{\text{tipo}\textunderscore\text{categoria}; \text{count}(\text{id}\textunderscore\text{estudio}) \rightarrow \text{total}\textunderscore\text{estudios}}(\text{estudio})$$
* **Sintaxis RelaX:**
  ```text
  gamma tipo_categoria; count(id_estudio)->total_estudios (estudio)
  ```
* **Captura de RelaX (Árbol y Resultado):**
   ![Consulta Individual 3](../../evidencias/relax/individual-joel-03.png)
* **Árbol Sintáctico Relacional:**
 ```text
γ (tipo_categoria; count(id_estudio) -> total_estudios)
                                │
                             estudio
```
* **Consulta SQL Equivalente en PostgreSQL:**
```sql
SELECT tipo_categoria, COUNT(id_estudio) AS total_estudios
FROM estudio
GROUP BY tipo_categoria;
```
* **Análisis de comportamiento:** Agrupa las tuplas de estudio según el atributo tipo_categoria (Sangre, Orina, Fecal) y aplica la función agregada COUNT sobre la clave primaria id_estudio para contabilizar cuántos estudios distintos pertenecen a cada rama clínica

## 2. Explicación de la Descomposición Relacional (Parte 1) en Mis Propias Palabras

En el diseño del catálogo clínico del proyecto *CitasMed*, si se almacenaran en una sola tabla plana todos los estudios junto con sus especificaciones técnicas de toma de muestra (`tipo_tubo`, `color_tapon`, `ayuno_horas`, `tipo_frasco`, `volumen_minimo`, `requiere_medio_transporte`), se produciría una fuerte dispersión de valores nulos y dependencias parciales respecto al subtipo de análisis.

### ¿Por qué el diseño sin descomponer violaba las pautas de diseño y formas normales?
1. **Anomalía por exceso de valores nulos (Pauta 3):** Un estudio de orina o fecal nunca utiliza tubo de extracción sanguínea ni color de tapón, mientras que una prueba de sangre no requiere volumen mínimo de frasco ni medio de transporte fecal. Mantener todos los atributos en una sola relación obligaría a dejar múltiples columnas en `NULL` en cada fila.
2. **Anomalías de actualización e integridad:** Las reglas técnicas dependen del subtipo de prueba (`Sangre`, `Orina` o `Fecal`) identificado por `id_estudio`. Mezclar atributos específicos de subtipos distintos en la misma tabla dificulta aplicar restricciones `NOT NULL` y `CHECK` propias de cada tipo de muestra.

### La Solución: Descomposición por Especialización en BCNF
Descompusimos la entidad general en una tabla base con los atributos comunes y tres tablas de subtipo en Forma Normal de Boyce-Codd (BCNF):
- `estudio(id_estudio, nombre_estudio, tipo_categoria, indicaciones)`: Almacena los datos generales aplicables a cualquier prueba del laboratorio, con `id_estudio` como clave primaria.
- `prueba_sangre(id_estudio, tipo_tubo, color_tapon, ayuno_horas)`: Almacena únicamente los requerimientos de flebotomía para pruebas hematológicas, con `id_estudio` como clave primaria y foránea hacia `estudio`.
- `prueba_orina(id_estudio, tipo_frasco, volumen_minimo)`: Almacena los requisitos de recolección urinaria, con `id_estudio` como clave primaria y foránea hacia `estudio`.
- `prueba_fecal(id_estudio, tipo_frasco, requiere_medio_transporte)`: Almacena las especificaciones de muestras coprológicas, con `id_estudio` como clave primaria y foránea hacia `estudio`.

### ¿Por qué esta descomposición es correcta? (Reunión sin pérdida y preservación)
1. **Reunión sin pérdida (*Lossless Join*):** Al reunir `estudio` con cualquiera de sus subtipos (por ejemplo, $\text{estudio} \cap \text{prueba}\textunderscore\text{sangre} = \{\text{id}\textunderscore\text{estudio}\}$), el atributo común `id_estudio` es clave primaria en ambas relaciones, lo que garantiza que la reunión natural reconstruye la información exacta del estudio sin generar tuplas espurias.
2. **Preservación de dependencias funcionales:** Todas las dependencias del negocio ($\text{id}\textunderscore\text{estudio} \rightarrow \text{nombre}\textunderscore\text{estudio}, \text{tipo}\textunderscore\text{categoria}, \text{indicaciones}$ y las determinaciones propias de cada subtipo) se conservan íntegramente dentro de cada tabla resultante, permitiendo validar las reglas del negocio directamente mediante claves primarias y foráneas sin requerir reuniones previas.

---
**Firma:** Joel Sanchez Palma (`alcatel04`)
