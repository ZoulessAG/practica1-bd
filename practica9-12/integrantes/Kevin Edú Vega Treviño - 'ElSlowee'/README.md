# Reporte de Trabajo Individual — Prácticas 9, 10, 11 y 12
## Bases de Datos (ISC — ESCOM IPN)

*Alumno:* Kevin Edú Vega Treviño  
*Boleta:* 2026630108  
*Grupo:* 3CV2  
*Usuario de GitHub:* ElSlowee  
*Proyecto Propio:* Sistema de Citas Médicas y Laboratorio Clínico (CitasMed)  
*Fecha:* Diciembre de 2026  

---

## 1. Consultas Propias sobre CitasMed

Las siguientes tres consultas responden preguntas operativas reales del laboratorio clínico, *no repiten* ninguna de las 27 consultas grupales ni las individuales de mis compañeros, e incluyen dos subconsultas correlacionadas (EXISTS + NOT EXISTS y AVG correlacionado por médico), cálculo relacional de tuplas (TRC) con variables atadas y álgebra relacional extendida. Todos los resultados provienen de ejecutarlas sobre la base poblada citas_medicas_p4 (220 pacientes, 250 teléfonos, 220 órdenes, 220 citas, 440 estudios prescritos y 220 resultados).

---

### Consulta Individual 1: Citas Programadas de Pacientes con Doble Teléfono que No Requieren Muestra de Orina (Correlacionada con ∃ y ¬∃)

* *Pregunta del dominio:* ¿Cuáles son las órdenes médicas con cita en estatus 'PROGRAMADA' cuyos pacientes tienen al menos dos números telefónicos registrados de contacto, pero cuya orden no incluye ningún estudio urológico (prueba_orina), para enviarles indicaciones exclusivas de sangre o coprología?
* *Por qué es correlacionada:* Tanto el bloque EXISTS (que verifica en paciente_telefono que ese p.nss tenga dos líneas distintas) como el bloque NOT EXISTS (que comprueba que para ese o.folio_orden no exista ningún estudio en prueba_orina) dependen de atributos de la fila externa actual.

* *Expresión en Cálculo Relacional de Tuplas (TRC con variables atadas):*

$$
\{ o.\mathrm{folio\_orden},\, p.\mathrm{nss},\, p.\mathrm{nombre},\, o.\mathrm{medico\_emisor} \mid \mathrm{orden\_medica}(o) \land \mathrm{paciente}(p) \land \mathrm{cita}(c) \land p.\mathrm{nss} = o.\mathrm{nss\_paciente} \land c.\mathrm{folio\_orden} = o.\mathrm{folio\_orden} \land c.\mathrm{estatus\_asistencia} = \text{'PROGRAMADA'} \land \exists t_1\, (\mathrm{paciente\_telefono}(t_1) \land t_1.\mathrm{nss} = p.\mathrm{nss} \land \exists t_2\, (\mathrm{paciente\_telefono}(t_2) \land t_2.\mathrm{nss} = p.\mathrm{nss} \land t_1.\mathrm{telefono} \neq t_2.\mathrm{telefono})) \land \neg \exists oe\, (\mathrm{orden\_estudio}(oe) \land oe.\mathrm{folio\_orden} = o.\mathrm{folio\_orden} \land \exists po\, (\mathrm{prueba\_orina}(po) \land po.\mathrm{id\_estudio} = oe.\mathrm{id\_estudio})) \}
$$

* *Sentencia SQL en PostgreSQL:*

sql
SELECT o.folio_orden,
       p.nss,
       p.nombre,
       o.medico_emisor
FROM orden_medica o
JOIN paciente p ON p.nss = o.nss_paciente
JOIN cita c     ON c.folio_orden = o.folio_orden
WHERE c.estatus_asistencia = 'PROGRAMADA'
  AND EXISTS (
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
  AND NOT EXISTS (
      SELECT 1
      FROM orden_estudio oe
      JOIN prueba_orina po ON po.id_estudio = oe.id_estudio
      WHERE oe.folio_orden = o.folio_orden
  )
ORDER BY o.folio_orden ASC;


* *Resultado obtenido en citas_medicas_p4 (4 filas):*

| folio_orden | nss | nombre | medico_emisor |
| :--- | :--- | :--- | :--- |
| ORD-2026-0005 | 11000000005 | Andrés Sánchez Palma | Dra. Patricia Morales (Ced. 45678901) |
| ORD-2026-0015 | 11000000015 | Mariana Flores Aguilar | Dr. Roberto Gómez (Ced. 12345678) |
| ORD-2026-0020 | 11000000020 | Diego Mendoza Palma | Dr. Héctor Castillo (Ced. 56789012) |
| ORD-2026-0030 | 11000000030 | Mariana López Morales | Dr. Roberto Gómez (Ced. 12345678) |

* *Comprobación:* Los pacientes con dos teléfonos son 11000000001 a 11000000030, de los cuales 6 tienen cita en estatus 'PROGRAMADA' (0005, 0010, 0015, 0020, 0025, 0030). Las órdenes 0010 y 0025 prescriben estudios {10, 11} (ambos de orina) y quedan descartadas por NOT EXISTS, conservándose exactamente las 4 órdenes de sangre/heces.

---

### Consulta Individual 2: Citas Confirmadas de Octubre con Anticipación Mayor al Promedio de su Propio Médico (Subconsulta Correlacionada con AVG)

* *Pregunta del dominio:* ¿Qué citas 'CONFIRMADA' con toma de muestra a partir del 1 de octubre de 2026 se programaron con más días de anticipación respecto a la consulta médica que el promedio de días de anticipación acostumbrado por *ese mismo médico emisor*?
* *Por qué es correlacionada:* La subconsulta calcula AVG(...) filtrando WHERE o2.medico_emisor = o.medico_emisor, de modo que cada cita se compara contra la media histórica del médico que expidió su orden (21.58 a 23.17 días según el médico), y no contra un único promedio global.

* *Expresión en Álgebra Relacional Extendida:*

$$
\mathrm{Base} \leftarrow \pi_{\mathrm{id\_cita},\, \mathrm{folio\_orden},\, \mathrm{medico\_emisor},\, \mathrm{fecha\_lab},\, \mathrm{estatus\_asistencia},\, (\mathrm{fecha\_cita\_medico} - \mathrm{fecha\_lab}) \rightarrow \mathrm{dias}}(\mathrm{cita} \bowtie \mathrm{orden\_medica})
$$

$$
\mathrm{PromMedico} \leftarrow \gamma_{\mathrm{medico\_emisor};\, \mathrm{avg}(\mathrm{dias}) \rightarrow \mathrm{prom\_med}}(\mathrm{Base})
$$

$$
\mathrm{Resultado} \leftarrow \pi_{\mathrm{id\cita},\, \mathrm{folio\_orden},\, \mathrm{medico\_emisor},\, \mathrm{dias}}\big(\sigma{\mathrm{estatus\_asistencia} = \text{'CONFIRMADA'} \land \mathrm{fecha\_lab} \ge \text{'2026-10-01'} \land \mathrm{dias} > \mathrm{prom\_med}}(\mathrm{Base} \bowtie \mathrm{PromMedico})\big)
$$

* *Sentencia SQL en PostgreSQL:*

sql
SELECT c.id_cita,
       o.folio_orden,
       o.medico_emisor,
       (o.fecha_cita_medico - (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE) AS dias_anticipacion
FROM cita c
JOIN orden_medica o ON c.folio_orden = o.folio_orden
WHERE c.estatus_asistencia = 'CONFIRMADA'
  AND (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE >= DATE '2026-10-01'
  AND (o.fecha_cita_medico - (c.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE) > (
      SELECT AVG(o2.fecha_cita_medico - (c2.fecha_hora_laboratorio AT TIME ZONE 'America/Mexico_City')::DATE)
      FROM cita c2
      JOIN orden_medica o2 ON c2.folio_orden = o2.folio_orden
      WHERE o2.medico_emisor = o.medico_emisor
  )
ORDER BY dias_anticipacion DESC, c.id_cita ASC;


* *Resultado obtenido en citas_medicas_p4 (8 filas):*

| id_cita | folio_orden | medico_emisor | dias_anticipacion |
| ---: | :--- | :--- | ---: |
| 31 | ORD-2026-0031 | Dra. Elena Martínez (Ced. 23456789) | 30 |
| 111 | ORD-2026-0111 | Dr. Roberto Gómez (Ced. 12345678) | 30 |
| 191 | ORD-2026-0191 | Dra. Patricia Morales (Ced. 45678901) | 30 |
| 76 | ORD-2026-0076 | Dr. Héctor Castillo (Ced. 56789012) | 27 |
| 156 | ORD-2026-0156 | Dr. Héctor Castillo (Ced. 56789012) | 27 |
| 26 | ORD-2026-0026 | Dr. Roberto Gómez (Ced. 12345678) | 25 |
| 106 | ORD-2026-0106 | Dra. Patricia Morales (Ced. 45678901) | 25 |
| 186 | ORD-2026-0186 | Dr. Alejandro Navarro (Ced. 34567890) | 25 |

* *Comprobación:* Los promedios de anticipación por médico oscilan entre 21.58 días (Dra. Elena Martínez) y 23.17 días (Dr. Héctor Castillo); todas las citas devueltas son 'CONFIRMADA' de octubre y tienen 25, 27 o 30 días, superando la media individual de su médico.

---

### Consulta Individual 3: Médicos con Mayor Emisión de Resultados en Estudios que Exigen Frasco Estéril (Álgebra Extendida γ y HAVING)

* *Pregunta del dominio:* ¿Qué médicos tratantes acumulan 14 o más resultados clínicos emitidos en estudios que requieren recolección en contenedor estéril (Frasco estéril%, ya sea de orina o fecal), y a cuántos pacientes distintos corresponden?
* *Expresión en Álgebra Relacional Extendida:*

$$
\mathrm{Esteriles} \leftarrow \pi_{\mathrm{id\estudio}}\big(\sigma{\mathrm{tipo\frasco} \text{ LIKE 'Frasco esteril\%'}}(\mathrm{prueba\_orina})\big) \cup \pi{\mathrm{id\estudio}}\big(\sigma{\mathrm{tipo\_frasco} \text{ LIKE 'Frasco esteril\%'}}(\mathrm{prueba\_fecal})\big)
$$

$$
\mathrm{Cruces} \leftarrow \mathrm{orden\_medica} \bowtie \mathrm{cita} \bowtie \mathrm{resultado} \bowtie \mathrm{Esteriles}
$$

$$
\mathrm{Resultado} \leftarrow \sigma_{\mathrm{resultados\frasco\_esteril} \ge 14}\big(\gamma{\mathrm{medico\_emisor};\, \mathrm{count}(\mathrm{id\_resultado}) \rightarrow \mathrm{resultados\_frasco\_esteril},\, \mathrm{count\_distinct}(\mathrm{nss\_paciente}) \rightarrow \mathrm{pacientes\_atendidos}}(\mathrm{Cruces})\big)
$$

* *Sentencia SQL en PostgreSQL:*

sql
SELECT o.medico_emisor,
       COUNT(r.id_resultado) AS resultados_frasco_esteril,
       COUNT(DISTINCT o.nss_paciente) AS pacientes_atendidos
FROM orden_medica o
JOIN cita c               ON c.folio_orden = o.folio_orden
JOIN resultado r          ON r.id_cita = c.id_cita
JOIN estudio e            ON e.id_estudio = r.id_estudio
LEFT JOIN prueba_orina po ON po.id_estudio = e.id_estudio
LEFT JOIN prueba_fecal pf ON pf.id_estudio = e.id_estudio
WHERE COALESCE(po.tipo_frasco, pf.tipo_frasco) LIKE 'Frasco estéril%'
GROUP BY o.medico_emisor
HAVING COUNT(r.id_resultado) >= 14
ORDER BY resultados_frasco_esteril DESC, o.medico_emisor ASC;


* *Resultado obtenido en citas_medicas_p4 (3 filas):*

| medico_emisor | resultados_frasco_esteril | pacientes_atendidos |
| :--- | ---: | ---: |
| Dr. Alejandro Navarro (Ced. 34567890) | 18 | 18 |
| Dr. Roberto Gómez (Ced. 12345678) | 16 | 16 |
| Dra. Elena Martínez (Ced. 23456789) | 14 | 14 |

* *Comprobación:* Los estudios con prefijo 'Frasco estéril%' son 7, 8, 10 en orina y 12, 15 en heces (5 estudios que suman 15+15+15+14+14 = 73 resultados emitidos). Al agrupar por médico se obtiene {18, 16, 14, 13, 12} (= 73), y la cláusula HAVING >= 14 descarta a la Dra. Patricia Morales (13) y al Dr. Héctor Castillo (12).

---

## 2. Explicación con Mis Palabras de un Disparador del Equipo: trg_mantener_resultados_cita

Elegí explicar el disparador de mantenimiento de dato derivado *trg_mantener_resultados_cita*, implementado en migraciones/007-disparadores.sql sobre la tabla resultado:

sql
CREATE OR REPLACE FUNCTION fn_mantener_resultados_cita()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE cita
           SET total_resultados_emitidos = total_resultados_emitidos + 1
         WHERE id_cita = NEW.id_cita;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE cita
           SET total_resultados_emitidos = total_resultados_emitidos - 1
         WHERE id_cita = OLD.id_cita;
        RETURN OLD;
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.id_cita <> NEW.id_cita THEN
            UPDATE cita
               SET total_resultados_emitidos = total_resultados_emitidos - 1
             WHERE id_cita = OLD.id_cita;
            UPDATE cita
               SET total_resultados_emitidos = total_resultados_emitidos + 1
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


### ¿Qué problema resuelve y por qué no bastaba una restricción declarativa?
En la tabla cita guardamos la columna total_resultados_emitidos para que recepción y el procedimiento sp_registrar_resultado_validado sepan al instante cuántos estudios de una cita ya tienen dictamen liberado sin tener que hacer un GROUP BY sobre toda la tabla resultado en cada consulta de ventanilla.

Esto no se podía resolver con CHECK, UNIQUE ni FOREIGN KEY, porque esas restricciones solo validan reglas y no modifican contadores en otra tabla. Tampoco servía una columna generada (GENERATED ALWAYS AS ... STORED), ya que PostgreSQL solo permite calcular columnas generadas a partir de atributos de la *misma fila* de cita, nunca contando filas de otra tabla (resultado).

### ¿Cómo trabaja en cada operación?
1. Antes de activar el disparador, la migración recalcula total_resultados_emitidos con un SELECT COUNT(*) real para partir de cero descuadres.
2. El disparador corre *AFTER* y *FOR EACH ROW* en tres casos:
   * *INSERT:* suma +1 a la cita NEW.id_cita.
   * *DELETE:* resta -1 a la cita OLD.id_cita.
   * *UPDATE OF id_cita:* si un resultado cambiara de una cita a otra (OLD.id_cita <> NEW.id_cita), resta -1 en la cita anterior y suma +1 en la nueva. Si solo se corrige valor_obtenido u observaciones, el filtro OF id_cita evita que el disparador se ejecute innecesariamente.

### ¿Qué ocurriría en una carga masiva de 100,000 filas?
Al estar definido FOR EACH ROW, insertar 100,000 resultados ejecutaría 100,000 sentencias UPDATE individuales contra cita. En PostgreSQL cada UPDATE crea una nueva versión física de la fila (MVCC), incrementa el trabajo de AUTOVACUUM y bloquea las filas de cita tocadas hasta confirmar la transacción. Para cargas masivas convendría usar un disparador por sentencia (FOR EACH STATEMENT) con tablas de transición (REFERENCING NEW TABLE) para sumar los conteos agrupados por id_cita en un solo UPDATE.

---

*Firma de autoría:* Kevin Edú Vega Treviño (ElSlowee) — Boleta 2026630108
