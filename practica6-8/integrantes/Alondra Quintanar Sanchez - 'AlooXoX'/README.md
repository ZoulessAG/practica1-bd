# Reporte de Trabajo Individual - Prácticas 6, 7 y 8
## Bases de Datos (ISC / IIA - ESCOM IPN)
**Alumna:** Alondra Quintanar Sánchez  
**Usuario de GitHub:** `AlooXoX`  
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Fecha de Entrega:** 02 de Diciembre de 2026  

---

## 1. Consultas Propias en Álgebra Relacional

Las siguientes tres consultas son de autoría individual, no repiten las 13 consultas generales del equipo ni las de las consultas de mis compañeros de equipo, y resuelven preguntas operativas del laboratorio clínico.

---

### Consulta Individual 1: Reunión Externa Izquierda de Catálogo y Solicitudes (⟕)
* **Pregunta clínica del dominio:** ¿Cuáles son todos los estudios registrados en el catálogo del laboratorio junto con los folios donde han sido prescritos, conservando aquellos análisis que aún no han sido solicitados en ninguna orden médica?
* **Justificación del operador:** Permite auditar la demanda del catálogo clínico sin perder los estudios con cero solicitudes, rellenando con `NULL` el atributo `folio_orden` cuando no existe correspondencia en `orden_estudio`.
* **Expresión formal en Álgebra Relacional:**
  $$\pi_{\text{id}\textunderscore\text{estudio},\, \text{nombre}\textunderscore\text{estudio},\, \text{folio}\textunderscore\text{orden}}(\text{estudio} \mathbin{⟕} \text{orden}\textunderscore\text{estudio})$$
* **Sintaxis compatible con RelaX:**
```text
pi id_estudio, nombre_estudio, folio_orden (
  estudio left outer join orden_estudio
)
```
* **Captura de RelaX (Árbol y Resultado):**

![Consulta Individual 1](../../evidencias/relax/individual-alondra-01.png)

* **Árbol Sintáctico Relacional:**
```text
        π (id_estudio, nombre_estudio, folio_orden)
                             │
                    ⟕ (Left Outer Join)
                  ┌──────────┴──────────┐
               estudio            orden_estudio
```
* **Consulta SQL Equivalente en PostgreSQL:**
```sql
SELECT e.id_estudio, e.nombre_estudio, oe.folio_orden
FROM estudio e
LEFT JOIN orden_estudio oe ON e.id_estudio = oe.id_estudio;
```
* **Análisis de comportamiento:** Con una reunión natural interna ($\bowtie$), los estudios sin demanda (como *Depuración de Creatinina 24h*, *Microalbuminuria*, *Prueba de Embarazo* o *Rotavirus en Heces* en la muestra) desaparecerían del listado. Al usar $\mathbin{⟕}$ sobre `id_estudio`, se preservan los 15 estudios del catálogo y se rellena `folio_orden` con `NULL` cuando no existen órdenes asociadas.

---

### Consulta Individual 2: Diferencia de Conjuntos entre Áreas Clínicas (−)
* **Pregunta clínica del dominio:** ¿Qué folios de órdenes médicas solicitan al menos una prueba de sangre, pero ningún análisis de orina?
* **Justificación del operador:** Reúne `orden_estudio` con los subtipos `prueba_sangre` y `prueba_orina` para formar dos conjuntos unarios compatibles en grado y dominio (`folio_orden`), aplicando la diferencia relacional ($-$).
* **Expresión formal en Álgebra Relacional:**
  $$\pi_{\text{folio}\textunderscore\text{orden}}(\text{orden}\textunderscore\text{estudio} \bowtie \text{prueba}\textunderscore\text{sangre}) - \pi_{\text{folio}\textunderscore\text{orden}}(\text{orden}\textunderscore\text{estudio} \bowtie \text{prueba}\textunderscore\text{orina})$$
* **Sintaxis compatible con RelaX:**
```text
(pi folio_orden (orden_estudio join prueba_sangre)) - (pi folio_orden (orden_estudio join prueba_orina))
```
* **Captura de RelaX (Árbol y Resultado):**

![Consulta Individual 2](../../evidencias/relax/individual-alondra-02.png)

* **Árbol Sintáctico Relacional:**
```text
                        - (Diferencia)
              ┌────────────────┴────────────────┐
      π (folio_orden)                   π (folio_orden)
              │                                 │
       ⋈ (Natural Join)                  ⋈ (Natural Join)
      ┌───────┴───────┐                 ┌───────┴───────┐
orden_estudio   prueba_sangre     orden_estudio   prueba_orina
```
* **Consulta SQL Equivalente en PostgreSQL:**
```sql
SELECT oe.folio_orden
FROM orden_estudio oe
JOIN prueba_sangre ps ON oe.id_estudio = ps.id_estudio
EXCEPT
SELECT oe.folio_orden
FROM orden_estudio oe
JOIN prueba_orina po ON oe.id_estudio = po.id_estudio;
```
* **Análisis de comportamiento:** Identifica las órdenes que requieren flebotomía y les resta las que también incluyen estudios uroanalíticos. Por ejemplo, una orden mixta como `ORD-2026-0001` (que prescribe Química Sanguínea y Examen General de Orina simultáneamente) queda descartada por la sustracción, dejando únicamente las órdenes exclusivas de hematología frente a uroanálisis.

---

### Consulta Individual 3: Agrupación por Clínica con Filtro Post-Agregación (σ ∘ γ ∘ ⋈ ∘ ρ)
* **Pregunta clínica del dominio:** ¿Cuáles son los hospitales o unidades médicas de adscripción cuyos derechohabientes acumulan 3 o más órdenes médicas expedidas, y cuántas órdenes registra cada uno?
* **Justificación del operador:** Compone renombramiento ($\rho$) para homologar el atributo de enlace del derechohabiente, reunión natural ($\bowtie$), agrupación con conteo ($\gamma$) y selección posterior ($\sigma$) equivalente a `HAVING`.
* **Expresión formal en Álgebra Relacional:**
  $$P\textunderscore O \leftarrow \text{paciente} \bowtie \rho_{\text{nss}\textunderscore\text{paciente} \rightarrow \text{nss}}(\text{orden}\textunderscore\text{medica})$$
  $$\text{Resumen} \leftarrow \gamma_{\text{unidad}\textunderscore\text{medica};\, \text{count}(\text{folio}\textunderscore\text{orden}) \rightarrow \text{total}\textunderscore\text{ordenes}}(P\textunderscore O)$$
  $$\text{Resultado} = \sigma_{\text{total}\textunderscore\text{ordenes} \ge 3}(\text{Resumen})$$
* **Sintaxis compatible con RelaX:**
```text
sigma total_ordenes >= 3 (
  gamma unidad_medica; count(folio_orden)->total_ordenes (
    paciente join (rho nss_paciente->nss orden_medica)
  )
)
```
* **Captura de RelaX (Árbol y Resultado):**

![Consulta Individual 3](../../evidencias/relax/individual-alondra-03.png)

* **Árbol Sintáctico Relacional:**
```text
             σ (total_ordenes >= 3)
                        │
γ (unidad_medica; count(folio_orden) -> total_ordenes)
                        │
                 ⋈ (Natural Join)
               ┌────────┴────────┐
           paciente     ρ (nss_paciente->nss)
                                 │
                            orden_medica
```
* **Consulta SQL Equivalente en PostgreSQL:**
```sql
SELECT p.unidad_medica_adscripcion AS unidad_medica,
       COUNT(om.folio_orden) AS total_ordenes
FROM paciente p
JOIN orden_medica om ON p.nss = om.nss_paciente
GROUP BY p.unidad_medica_adscripcion
HAVING COUNT(om.folio_orden) >= 3;
```
* **Análisis de comportamiento:** Primero enlaza a cada paciente con sus órdenes médicas mediante su NSS. Luego $\gamma$ particiona las prescripciones según la clínica de adscripción y contabiliza los folios emitidos; por último, $\sigma$ filtra los grupos resultantes conservando únicamente las unidades hospitalarias con mayor carga de demanda ($\ge 3$ órdenes).

---

## 2. Explicación de la Descomposición Relacional (Parte 1) en Mis Propias Palabras

Dado que las diez tablas originales del proyecto *CitasMed* ya se encontraban en Forma Normal de Boyce-Codd (BCNF), en el Ejercicio 1.3 construimos y normalizamos la relación plana `RECEPCION_PLANA`, donde se concentraban en un mismo renglón los datos del paciente y sus teléfonos, el encabezado de la orden médica, las especificaciones del estudio y el resultado obtenido.

### ¿Qué anomalías presentaba `RECEPCION_PLANA` antes de dividirla?
1. **Violación a 1FN (atributo multivaluado):** Incluir `telefono` en la misma fila obligaba a repetir todo el renglón del paciente y de su orden médica por cada línea telefónica registrada.
2. **Violación a 2FN (dependencias parciales):** Una vez separado el teléfono, la clave compuesta del resto era `(folio_orden, id_estudio)`, pero los datos de la orden (`nss`, `nombre_paciente`, `unidad_medica`, `fecha_orden`, `medico_emisor`) dependían solo de `folio_orden`, mientras que los datos del catálogo (`nombre_estudio`, `tipo_categoria`, `tipo_tubo`, `ayuno_horas`) dependían solo de `id_estudio`. Esto impedía registrar un estudio nuevo o una orden sin tener ambos elementos juntos, además de repetir nombres en cada renglón.
3. **Violación a 3FN (dependencias transitivas y nulos por subtipo):** Dentro de la tabla de órdenes quedaba la cadena `folio_orden` $\rightarrow$ `nss` $\rightarrow$ `{nombre_paciente, unidad_medica}`: si un derechohabiente cambiaba de clínica de adscripción, había que actualizar todas sus órdenes históricas. Asimismo, mezclar `tipo_tubo` y `ayuno_horas` en el catálogo general generaba valores nulos para los análisis de orina o fecales.

### Cómo quedó la descomposición y por qué es segura
Fuimos separando cada grupo de atributos según su verdadero determinante hasta llevar todas las relaciones a BCNF:
* **Paso a 1FN:** Extrajimos `R_tel(nss, telefono)` para aislar las líneas de contacto.
* **Paso a 2FN:** Dividimos la relación compuesta en `R_orden`, `R_estudio` y la tabla puente `R_resultado_puente(folio_orden, id_estudio, valor_resultado)`.
* **Paso a 3FN y BCNF:** Separamos `R_orden` en `R_paciente(nss, nombre_paciente, unidad_medica)` y `R_orden_p(folio_orden, fecha_orden, medico_emisor, nss)`, y dividimos `R_estudio` en el catálogo general `R_estudio_gen` más el subtipo `R_sangre` enlazados por `id_estudio`.

Esta descomposición es formalmente correcta por dos razones:
1. **Reunión sin pérdida (*Lossless Join*):** En cada división, el atributo común que conecta a las dos tablas nuevas es superclave de al menos una de ellas (`nss` es clave primaria en `R_paciente`, `folio_orden` en `R_orden_p` e `id_estudio` tanto en `R_estudio_gen` como en `R_sangre`). Por eso, al hacer `JOIN` recuperamos exactamente los registros reales sin inventar tuplas espurias.
2. **Preservación de dependencias funcionales:** Todas las reglas del negocio quedaron resguardadas dentro de tablas individuales, de modo que PostgreSQL puede hacerlas cumplir directamente con restricciones `PRIMARY KEY` y `FOREIGN KEY` sin cruzar tablas para validar cada inserción o cambio.

---
**Firma:** Alondra Quintanar Sánchez (`AlooXoX`)  
Estudiante de Licenciatura en Ciencia de Datos - ESCOM IPN