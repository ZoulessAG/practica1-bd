# Parte 1: Cálculo Relacional sobre Datos Reales
## Práctica 9 (ISC): "Cálculo Relacional"
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Equipo de Trabajo:** Ian Andrew Aguilar García, Kevin Edú Vega Treviño, Alondra Quintanar Sánchez, Joel Sánchez Palma  
**Grupo:** `3CV2` — Ingeniería en Sistemas Computacionales (ESCOM IPN)  
**Semestre:** `2027-1`

---

## Introducción y Seguridad de Expresiones

El **cálculo relacional** es un lenguaje formal de consulta **declarativo** basado en la lógica de predicados de primer orden (Codd, 1972): describe *qué* propiedades deben cumplir las tuplas buscadas sin indicar la secuencia de operaciones físicas para obtenerlas.

Para que una expresión en Cálculo Relacional de Tuplas (TRC) sea **segura** (*domain-independent*), su resultado debe ser finito y depender únicamente de las tuplas presentes en las relaciones de la instancia activa, nunca del dominio infinito de cadenas o enteros. Por ello, en las expresiones siguientes **toda variable de tupla libre o cuantificada queda explícitamente atada a su relación** (por ejemplo, $\text{estudio}(e)$, $\text{paciente}(p)$, $\text{orden}\textunderscore\text{medica}(o)$).

Las expresiones se verificaron en dos niveles complementarios:
1. **Pestaña TRC de RelaX** (`https://dbis-uibk.github.io/relax/calc`) cargando el grupo `CitasMed_Laboratorio` (`117` tuplas en `10` relaciones generado por `practica6-8/relax/exportar-grupo.py`), donde `∀` se expresa mediante la equivalencia de De Morgan `¬∃…¬` (`not exists ... not exists ...`).
2. **PostgreSQL 15**, comprobando tanto la paridad exacta tupla por tupla sobre las `117` tuplas de la muestra exportada a RelaX como la ejecución completa sobre la base poblada `citas_medicas_p4` (`220` pacientes, `220` órdenes, `220` citas, `440` asignaciones `orden_estudio`, `15` estudios y `220` resultados).

---

## Ejercicio 1.1. Cinco Consultas en Cálculo Relacional de Tuplas (TRC)

### Consulta TRC 1: Pruebas Fecales que Exigen Medio de Transporte Especial (Cuantificador Existencial ∃ → `EXISTS`)

* **Pregunta del dominio:** ¿Cuál es el identificador y el nombre de los estudios clínicos del catálogo institucional que corresponden a pruebas fecales y requieren medio de transporte especial para preservar la muestra?
* **Expresión formal en TRC (variables seguras y atadas):**

$$\{ e.\text{id}\textunderscore\text{estudio},\, e.\text{nombre}\textunderscore\text{estudio} \mid \text{estudio}(e) \land \exists pf\, (\text{prueba}\textunderscore\text{fecal}(pf) \land pf.\text{id}\textunderscore\text{estudio} = e.\text{id}\textunderscore\text{estudio} \land pf.\text{requiere}\textunderscore\text{medio}\textunderscore\text{transporte} = \text{true}) \}$$

* **Expresión ejecutada en la pestaña TRC de RelaX:**
```text
{ e.id_estudio, e.nombre_estudio |
  estudio(e) and exists pf (
    prueba_fecal(pf) and pf.id_estudio = e.id_estudio
    and pf.requiere_medio_transporte = 'true'
  )
}
```

* **Captura de RelaX (Pestaña TRC, traducción algebraica y resultado):**

![Consulta TRC 1](evidencias/relax-trc/trc-01.png)

* **Consulta SQL equivalente en PostgreSQL:**
```sql
SELECT e.id_estudio,
       e.nombre_estudio
FROM estudio e
WHERE EXISTS (
    SELECT 1
    FROM prueba_fecal pf
    WHERE pf.id_estudio = e.id_estudio
      AND pf.requiere_medio_transporte = TRUE
)
ORDER BY e.id_estudio;
```

* **Comprobación de resultados idénticos en el gestor (`2 filas` en RelaX y `2 filas` en PostgreSQL):**

| id_estudio | nombre_estudio (RelaX / PostgreSQL) |
| ---: | :--- |
| 12 | Coproparasitoscópico Seriado (3 muestras) |
| 13 | Coprocultivo |

En el catálogo de `prueba_fecal` existen cuatro estudios (`12, 13, 14, 15`); únicamente los estudios `12` y `13` tienen `requiere_medio_transporte = TRUE`, devolviendo exactamente las mismas `2` filas en RelaX y en PostgreSQL.

---

### Consulta TRC 2: Derechohabientes con Múltiples Líneas Telefónicas Registradas (Doble Cuantificador Existencial ∃ → `EXISTS`)

* **Pregunta del dominio:** ¿Qué derechohabientes tienen registrados dos o más números telefónicos distintos de contacto en su expediente?
* **Expresión formal en TRC:**

$$\{ p.\text{nss},\, p.\text{nombre},\, p.\text{unidad}\textunderscore\text{medica}\textunderscore\text{adscripcion} \mid \text{paciente}(p) \land \exists t_1\, (\text{paciente}\textunderscore\text{telefono}(t_1) \land t_1.\text{nss} = p.\text{nss} \land \exists t_2\, (\text{paciente}\textunderscore\text{telefono}(t_2) \land t_2.\text{nss} = p.\text{nss} \land t_1.\text{telefono} \neq t_2.\text{telefono})) \}$$

* **Expresión ejecutada en la pestaña TRC de RelaX:**
```text
{ p.nss, p.nombre, p.unidad_medica |
  paciente(p) and exists t1 (
    paciente_telefono(t1) and t1.nss = p.nss and exists t2 (
      paciente_telefono(t2) and t2.nss = p.nss and t1.telefono <> t2.telefono
    )
  )
}
```

* **Captura de RelaX:**

![Consulta TRC 2](evidencias/relax-trc/trc-02.png)

* **Consulta SQL equivalente en PostgreSQL:**
```sql
SELECT p.nss,
       p.nombre,
       p.unidad_medica_adscripcion
FROM paciente p
WHERE EXISTS (
    SELECT 1
    FROM paciente_telefono t1
    WHERE t1.nss = p.nss
      AND EXISTS (
          SELECT 1
          FROM paciente_telefono t2
          WHERE t2.nss = p.nss
            AND t1.telefono <> t2.telefono
      )
)
ORDER BY p.nss;
```

* **Comprobación de paridad con el gestor:**
  * Sobre las `117` tuplas del grupo de RelaX cargadas en PostgreSQL: devuelve exactamente las mismas **`2 filas`** (`11000000001 | Sofia Vega Torres` y `11000000002 | Diego Lopez Trevino`).
  * Sobre la base completa `citas_medicas_p4` (`220` pacientes y `250` teléfonos, donde los primeros `30` titulares registran teléfono principal y secundario): devuelve exactamente **`30 filas`** (`11000000001` a `11000000030`) sin duplicar ningún paciente gracias a la semántica de predicado booleano de `EXISTS`.

| nss | nombre | unidad_medica_adscripcion |
| :--- | :--- | :--- |
| 11000000001 | Sofía Vega Torres | HGR No. 2 Villa Coapa |
| 11000000002 | Diego López Treviño | HGZ No. 1 Gabriel Mancera |
| 11000000003 | Sebastián García Morales | UMF No. 41 Magdalena |
| ... | *(27 filas intermedias del rango 11000000004..11000000029)* | ... |
| 11000000030 | Mariana López Morales | UMF No. 20 Vallejo |

---

### Consulta TRC 3: Titulares Vigentes con Beneficiarios Adscritos a Distinta Unidad Médica (Autorreferencia con ∃ → `EXISTS`)

* **Pregunta del dominio:** ¿Qué asegurados titulares con vigencia activa tienen al menos un beneficiario adscrito a una unidad médica distinta de la unidad médica del propio titular?
* **Expresión formal en TRC:**

$$\{ t.\text{nss},\, t.\text{nombre},\, t.\text{unidad}\textunderscore\text{medica}\textunderscore\text{adscripcion} \mid \text{paciente}(t) \land t.\text{estatus}\textunderscore\text{vigencia} = \text{true} \land \exists b\, (\text{paciente}(b) \land b.\text{nss}\textunderscore\text{titular} = t.\text{nss} \land b.\text{unidad}\textunderscore\text{medica}\textunderscore\text{adscripcion} \neq t.\text{unidad}\textunderscore\text{medica}\textunderscore\text{adscripcion}) \}$$

* **Expresión ejecutada en la pestaña TRC de RelaX:**
```text
{ t.nss, t.nombre, t.unidad_medica |
  paciente(t) and t.estatus_vigencia = 'true' and exists b (
    paciente(b) and b.nss_titular = t.nss and b.unidad_medica <> t.unidad_medica
  )
}
```

* **Captura de RelaX:**

![Consulta TRC 3](evidencias/relax-trc/trc-03.png)

* **Consulta SQL equivalente en PostgreSQL:**
```sql
SELECT t.nss,
       t.nombre,
       t.unidad_medica_adscripcion
FROM paciente t
WHERE t.estatus_vigencia = TRUE
  AND EXISTS (
      SELECT 1
      FROM paciente b
      WHERE b.nss_titular = t.nss
        AND b.unidad_medica_adscripcion <> t.unidad_medica_adscripcion
  )
ORDER BY t.nss;
```

* **Comprobación de paridad con el gestor:**
  * Sobre el conjunto de muestra de RelaX (`15` pacientes): tanto RelaX como PostgreSQL devuelven exactamente **`1 fila`**: `11000000001 | Sofia Vega Torres | HGR No. 2 Villa Coapa` (cuya beneficiaria `11000000011 | Camila Flores Vega` está adscrita a `UMF No. 20 Vallejo`, mientras que los otros tres pares titular-beneficiario de la muestra comparten clínica).
  * Sobre la base completa `citas_medicas_p4`: devuelve exactamente **`77 filas`** correspondientes a los titulares vigentes cuyos beneficiarios tienen otra clínica asignada.

---

### Consulta TRC 4: Órdenes Médicas Libres de Estudios Coprológicos (Negación Existencial ¬∃ → `NOT EXISTS`)

* **Pregunta del dominio:** ¿Cuáles son las órdenes médicas expedidas que no incluyen ninguna prueba fecal dentro de los estudios prescritos?
* **Expresión formal en TRC:**

$$\{ o.\text{folio}\textunderscore\text{orden},\, o.\text{medico}\textunderscore\text{emisor},\, o.\text{nss}\textunderscore\text{paciente} \mid \text{orden}\textunderscore\text{medica}(o) \land \neg \exists oe\, (\text{orden}\textunderscore\text{estudio}(oe) \land oe.\text{folio}\textunderscore\text{orden} = o.\text{folio}\textunderscore\text{orden} \land \exists pf\, (\text{prueba}\textunderscore\text{fecal}(pf) \land pf.\text{id}\textunderscore\text{estudio} = oe.\text{id}\textunderscore\text{estudio})) \}$$

* **Expresión ejecutada en la pestaña TRC de RelaX:**
```text
{ o.folio_orden, o.medico_emisor, o.nss_paciente |
  orden_medica(o) and not exists oe (
    orden_estudio(oe) and oe.folio_orden = o.folio_orden and exists pf (
      prueba_fecal(pf) and pf.id_estudio = oe.id_estudio
    )
  )
}
```

* **Captura de RelaX:**

![Consulta TRC 4](evidencias/relax-trc/trc-04.png)

* **Consulta SQL equivalente en PostgreSQL:**
```sql
SELECT o.folio_orden,
       o.medico_emisor,
       o.nss_paciente
FROM orden_medica o
WHERE NOT EXISTS (
    SELECT 1
    FROM orden_estudio oe
    WHERE oe.folio_orden = o.folio_orden
      AND EXISTS (
          SELECT 1
          FROM prueba_fecal pf
          WHERE pf.id_estudio = oe.id_estudio
      )
)
ORDER BY o.folio_orden;
```

* **Comprobación de paridad con el gestor:**
  * Sobre la muestra de RelaX (`15` órdenes): solo `ORD-2026-0009` (`id_estudio = 12`), `ORD-2026-0013` (`13`) y `ORD-2026-0015` (`14`) contienen pruebas fecales; tanto RelaX como PostgreSQL sobre dicha muestra devuelven exactamente las **`12 filas`** restantes (`ORD-2026-0001` a `0008`, `0010`, `0011`, `0012` y `0014`).
  * Sobre `citas_medicas_p4` (`220` órdenes): exactamente `70` órdenes incluyen al menos un estudio del rango fecal `{12, 13, 14, 15}`, por lo que PostgreSQL retorna exactamente **`150 filas`**.

---

### Consulta TRC 5: Médicos que Han Prescrito TODOS los Estudios Sanguíneos sin Ayuno (Cuantificador Universal ∀ expresado como ¬∃…¬ → `NOT EXISTS`)

* **Pregunta del dominio («todos»):** ¿Qué médicos emisores han prescrito, a través de sus órdenes médicas, **todos** los estudios de sangre del catálogo que no requieren horas de ayuno (`ayuno_horas = 0`)?
* **Transformación lógica de cuantificación universal ($\forall$) a doble negación existencial ($\neg\exists\dots\neg$):**
  * Con $\forall$:

$$\{ o.\text{medico}\textunderscore\text{emisor} \mid \text{orden}\textunderscore\text{medica}(o) \land \forall ps\, \big((\text{prueba}\textunderscore\text{sangre}(ps) \land ps.\text{ayuno}\textunderscore\text{horas} = 0) \Rightarrow \exists o_2\, (\text{orden}\textunderscore\text{medica}(o_2) \land o_2.\text{medico}\textunderscore\text{emisor} = o.\text{medico}\textunderscore\text{emisor} \land \exists oe\, (\text{orden}\textunderscore\text{estudio}(oe) \land oe.\text{folio}\textunderscore\text{orden} = o_2.\text{folio}\textunderscore\text{orden} \land oe.\text{id}\textunderscore\text{estudio} = ps.\text{id}\textunderscore\text{estudio}))\big) \}$$

  * Aplicando $\forall x\,(P(x) \Rightarrow Q(x)) \equiv \neg\exists x\,(P(x) \land \neg Q(x))$:

$$\{ o.\text{medico}\textunderscore\text{emisor} \mid \text{orden}\textunderscore\text{medica}(o) \land \neg \exists ps\, \big(\text{prueba}\textunderscore\text{sangre}(ps) \land ps.\text{ayuno}\textunderscore\text{horas} = 0 \land \neg \exists o_2\, (\text{orden}\textunderscore\text{medica}(o_2) \land o_2.\text{medico}\textunderscore\text{emisor} = o.\text{medico}\textunderscore\text{emisor} \land \exists oe\, (\text{orden}\textunderscore\text{estudio}(oe) \land oe.\text{folio}\textunderscore\text{orden} = o_2.\text{folio}\textunderscore\text{orden} \land oe.\text{id}\textunderscore\text{estudio} = ps.\text{id}\textunderscore\text{estudio}))\big) \}$$

* **Expresión ejecutada en la pestaña TRC de RelaX:**
```text
{ o.medico_emisor |
  orden_medica(o) and not exists ps (
    prueba_sangre(ps) and ps.ayuno_horas = 0 and not exists o2 (
      orden_medica(o2) and o2.medico_emisor = o.medico_emisor and exists oe (
        orden_estudio(oe) and oe.folio_orden = o2.folio_orden and oe.id_estudio = ps.id_estudio
      )
    )
  )
}
```

* **Captura de RelaX:**

![Consulta TRC 5](evidencias/relax-trc/trc-05.png)

* **Consulta SQL equivalente en PostgreSQL:**
```sql
SELECT DISTINCT o.medico_emisor
FROM orden_medica o
WHERE NOT EXISTS (
    SELECT 1
    FROM prueba_sangre ps
    WHERE ps.ayuno_horas = 0
      AND NOT EXISTS (
          SELECT 1
          FROM orden_medica o2
          WHERE o2.medico_emisor = o.medico_emisor
            AND EXISTS (
                SELECT 1
                FROM orden_estudio oe
                WHERE oe.folio_orden = o2.folio_orden
                  AND oe.id_estudio = ps.id_estudio
            )
      )
)
ORDER BY o.medico_emisor;
```

* **Comprobación de paridad con el gestor:**
  * Los estudios de `prueba_sangre` con `ayuno_horas = 0` son exactamente dos: `id_estudio = 2` (*Biometría Hemática Completa*) e `id_estudio = 4` (*Hemoglobina Glucosilada HbA1c*).
  * En la muestra de RelaX (`15` órdenes), únicamente **`Dra. Laura Mendez`** prescribió ambos estudios (`4` en `ORD-2026-0006` y `2` en `ORD-2026-0012`); tanto RelaX como PostgreSQL sobre dicha muestra devuelven exactamente **`1 fila`** (`Dra. Laura Mendez`).
  * En la base completa `citas_medicas_p4` (`220` órdenes), los `5` médicos adscritos han prescrito ambos estudios `{2, 4}`, devolviendo las **`5 filas`** verificadas:

| medico_emisor |
| :--- |
| Dr. Alejandro Navarro (Ced. 34567890) |
| Dr. Héctor Castillo (Ced. 56789012) |
| Dr. Roberto Gómez (Ced. 12345678) |
| Dra. Elena Martínez (Ced. 23456789) |
| Dra. Patricia Morales (Ced. 45678901) |

---

## Ejercicio 1.2. Cálculo Relacional de Dominios (DRC) y Comparación frente a TRC

Tomamos la **Consulta 1** (*identificador y nombre de los estudios clínicos que corresponden a pruebas fecales y requieren medio de transporte especial*) sobre los esquemas de `citas_medicas_p4`:
* `estudio(id_estudio, nombre_estudio, indicaciones_previas)` — aridad `3`.
* `prueba_fecal(id_estudio, tipo_frasco, requiere_medio_transporte)` — aridad `3`.

### 1. Expresión en Cálculo Relacional de Dominios (DRC)

$$\{ \langle id,\, nom \rangle \mid \exists ind\, \big(\text{estudio}(id, nom, ind) \land \exists frasco\, \exists transp\, (\text{prueba}\textunderscore\text{fecal}(id, frasco, transp) \land transp = \text{true})\big) \}$$

O sustituyendo directamente la constante $\text{true}$ en la tercera posición del predicado de `prueba_fecal`:

$$\{ \langle id,\, nom \rangle \mid \exists ind\, \exists frasco\, \big(\text{estudio}(id, nom, ind) \land \text{prueba}\textunderscore\text{fecal}(id, frasco, \text{true})\big) \}$$

### 2. Comparación entre DRC y TRC

| Criterio | Cálculo de Tuplas (TRC) | Cálculo de Dominios (DRC) |
| :--- | :--- | :--- |
| **Variables que intervienen** | **2 variables de tupla:** $e$ (ligada a `estudio`) y $pf$ (cuantificada sobre `prueba_fecal`). | **4 a 5 variables de dominio:** $id, nom$ (libres) e $ind, frasco$ ( más $transp$ si no se sustituye la constante), una por cada posición de columna. |
| **Cómo se expresa la reunión** | Igualdad explícita por nombre de atributo: $pf.\text{id}\textunderscore\text{estudio} = e.\text{id}\textunderscore\text{estudio}$. | Compartiendo la misma variable de dominio $id$ en la primera coordenada de ambos predicados: $\text{estudio}(id, \dots) \land \text{prueba}\textunderscore\text{fecal}(id, \dots)$. |
| **Sensibilidad a cambios en el esquema** | **Baja:** si se agrega una cuarta columna a `estudio`, la fórmula TRC no cambia. | **Alta:** al ser posicional, agregar una columna a `estudio` invalida el predicado $\text{estudio}(id, nom, ind)$ y obliga a introducir otra variable existencial. |

**¿Cuál resulta más clara?**  
**El Cálculo de Tuplas (TRC)** resulta sustancialmente más claro y mantenible para esquemas reales como *CitasMed* (donde `paciente` tiene 5 columnas y `resultado` tiene 8 columnas). En DRC hay que cuantificar existencialmente variables «mudas» ($\exists ind, \exists frasco$) para todas las columnas que ni siquiera participan en la consulta y recordar el orden posicional exacto de cada atributo; en cambio, TRC referencia atributos por nombre (`e.nombre_estudio`, `pf.requiere_medio_transporte`), razón por la cual SQL adoptó directamente el modelo de variables de tupla (`FROM estudio e ...`) y no el posicional de DRC (que inspiró a *Query-By-Example*, QBE).

---

## Ejercicio 1.3. Una Pregunta en Tres Lenguajes (División Relacional ÷)

Retomamos la **Consulta 13 de División** de las Prácticas 6, 7 y 8:
* **Pregunta del dominio:** *¿Qué órdenes médicas prescriben **todos** los estudios del catálogo de orina (`prueba_orina`)?*

### 1. En Álgebra Relacional (`R ÷ S` con operadores primitivos)

Sean $R = \pi_{\text{folio}\textunderscore\text{orden},\, \text{id}\textunderscore\text{estudio}}(\text{orden}\textunderscore\text{estudio})$ y $S = \pi_{\text{id}\textunderscore\text{estudio}}(\text{prueba}\textunderscore\text{orina})$. La división $R \div S$ expresada paso a paso es:

$$\text{Candidatos} \leftarrow \pi_{\text{folio}\textunderscore\text{orden}}(R)$$

$$\text{Ideales} \leftarrow \text{Candidatos} \times S$$

$$\text{Descalificados} \leftarrow \pi_{\text{folio}\textunderscore\text{orden}}(\text{Ideales} - R)$$

$$\text{Resultado} \leftarrow (\text{Candidatos} - \text{Descalificados}) \bowtie \pi_{\text{folio}\textunderscore\text{orden},\, \text{nss}\textunderscore\text{paciente},\, \text{medico}\textunderscore\text{emisor}}(\text{orden}\textunderscore\text{medica})$$

### 2. En Cálculo Relacional de Tuplas (TRC con ∀ expresado como ¬∃…¬)

$$\{ o.\text{folio}\textunderscore\text{orden},\, o.\text{nss}\textunderscore\text{paciente},\, o.\text{medico}\textunderscore\text{emisor} \mid \text{orden}\textunderscore\text{medica}(o) \land \neg \exists po\, \big(\text{prueba}\textunderscore\text{orina}(po) \land \neg \exists oe\, (\text{orden}\textunderscore\text{estudio}(oe) \land oe.\text{folio}\textunderscore\text{orden} = o.\text{folio}\textunderscore\text{orden} \land oe.\text{id}\textunderscore\text{estudio} = po.\text{id}\textunderscore\text{estudio})\big) \}$$

Expresión verificada en la pestaña TRC de RelaX:
```text
{ o.folio_orden, o.nss_paciente, o.medico_emisor |
  orden_medica(o) and not exists po (
    prueba_orina(po) and not exists oe (
      orden_estudio(oe) and oe.folio_orden = o.folio_orden and oe.id_estudio = po.id_estudio
    )
  )
}
```

![División en TRC RelaX](evidencias/relax-trc/trc-06-division.png)

### 3. En SQL (PostgreSQL)

```sql
SELECT o.folio_orden,
       o.nss_paciente,
       o.medico_emisor
FROM orden_medica o
WHERE NOT EXISTS (
    SELECT 1
    FROM prueba_orina po
    WHERE NOT EXISTS (
        SELECT 1
        FROM orden_estudio oe
        WHERE oe.folio_orden = o.folio_orden
          AND oe.id_estudio = po.id_estudio
    )
)
ORDER BY o.folio_orden;
```

### 4. Paradigma Procedimental vs. Declarativo y Comprobación de Equivalencia

* **¿Qué lenguaje dice *cómo* obtener el resultado?**  
  **El Álgebra Relacional** es **procedimental**: prescribe un algoritmo explícito de evaluación (primero proyectar candidatos, luego construir el producto cartesiano con todos los estudios de orina, restar las parejas reales para aislar órdenes incompletas y restarlas del universo de órdenes).
* **¿Cuáles dicen solo *qué* se quiere?**  
  **El Cálculo Relacional de Tuplas (TRC)** y **SQL** son **declarativos**: enuncian únicamente la condición lógica que define a una orden válida (*«una orden $o$ para la cual no existe ningún estudio de orina $po$ que no esté asignado a $o$»*), dejando al motor (RelaX o el optimizador de PostgreSQL) la tarea de compilar dicha fórmula en un árbol de operadores físicos (`Anti Join`).
* **Comprobación de que los tres devuelven exactamente lo mismo:**  
  El catálogo `prueba_orina` consta de `5` estudios (`id_estudio` $\in \{7, 8, 9, 10, 11\}$), mientras que en `orden_estudio` cada orden médica tiene asignados a lo sumo `2` estudios clínicos (`2 < 5`). Por tanto, ninguna orden cubre los `5` estudios urológicos simultáneamente y **los tres lenguajes devuelven exactamente la relación vacía (`0 filas`, $\emptyset$)** tanto en RelaX como en PostgreSQL.
