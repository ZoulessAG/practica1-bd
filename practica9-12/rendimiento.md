# Parte 3 (Ejercicio 3.3): Rendimiento y Planificador Físico con Índices
## Prácticas 10 y 11 (ISC) — Evaluación Experimental en PostgreSQL 15
**Proyecto Propio:** Sistema de Citas Médicas y Laboratorio Clínico (*CitasMed*)  
**Equipo de Trabajo:** Ian Andrew Aguilar García, Kevin Edú Vega Treviño, Alondra Quintanar Sánchez, Joel Sánchez Palma  
**Grupo:** `3CV2` — Ingeniería en Sistemas Computacionales (ESCOM IPN)  
**Semestre:** `2027-1`

---

## Diseño del Experimento (`150,000` renglones del dominio)

Para evaluar el impacto físico de un índice B-Tree sobre lecturas selectivas y escrituras masivas en *CitasMed*, se construyó el script reproducible [`pruebas/02-rendimiento-150k.sql`](./pruebas/02-rendimiento-150k.sql) (además de los índices operativos permanentes en [`migraciones/006-indices.sql`](./migraciones/006-indices.sql)).

El script genera la tabla `bitacora_lectura_equipo` con **`150,000` renglones** ($\ge 100,000$ requeridos) que modelan las lecturas crudas emitidas por 8 analizadores automatizados de hematología y química clínica (`EQ-LAB-01` a `EQ-LAB-08`) sobre `5,000` derechohabientes (`30` mediciones por paciente a lo largo de 2025):

```sql
CREATE TABLE bitacora_lectura_equipo (
    id_lectura BIGSERIAL PRIMARY KEY,
    nss_paciente VARCHAR(15) NOT NULL,
    id_estudio INT NOT NULL,
    codigo_analizador VARCHAR(20) NOT NULL,
    fecha_lectura TIMESTAMP WITH TIME ZONE NOT NULL,
    valor_numerico NUMERIC(10,2) NOT NULL,
    alerta_calibracion BOOLEAN NOT NULL DEFAULT FALSE
);
```

Consulta clínica de prueba con filtro compuesto y ordenamiento:
```sql
SELECT id_lectura, nss_paciente, id_estudio, codigo_analizador, fecha_lectura, valor_numerico
FROM bitacora_lectura_equipo
WHERE nss_paciente = '11000000042'
  AND fecha_lectura >= TIMESTAMPTZ '2025-01-10 00:00:00-06'
ORDER BY fecha_lectura DESC;
```

---

## 1. Plan de Ejecución Real ANTES de Crear el Índice (`EXPLAIN ANALYZE`)

Tras poblar las `150,000` filas y ejecutar `ANALYZE bitacora_lectura_equipo;`:

```text
 Sort  (cost=3797.64..3797.71 rows=27 width=48) (actual time=9.715..9.717 rows=27 loops=1)
   Sort Key: fecha_lectura DESC
   Sort Method: quicksort  Memory: 27kB
   Buffers: shared hit=1547
   ->  Seq Scan on bitacora_lectura_equipo  (cost=0.00..3797.00 rows=27 width=48) (actual time=0.754..9.693 rows=27 loops=1)
         Filter: ((fecha_lectura >= '2025-01-10 00:00:00-06'::timestamp with time zone) AND ((nss_paciente)::text = '11000000042'::text))
         Rows Removed by Filter: 149973
         Buffers: shared hit=1547
 Planning:
   Buffers: shared hit=43
 Planning Time: 0.277 ms
 Execution Time: 9.745 ms
```

* **Diagnóstico sin índice:** PostgreSQL recorrió secuencialmente el 100% de las `1,547` páginas de 8 KB de la tabla (`12 MB`), evaluó el predicado fila por fila, descartó `149,973` filas para rescatar solo `27` y reportó un tiempo de ejecución de **`9.745 ms`**.

---

## 2. Creación del Índice, `ANALYZE` y Plan DESPUÉS del Índice

```sql
CREATE INDEX idx_bitacora_nss_fecha
    ON bitacora_lectura_equipo (nss_paciente, fecha_lectura DESC);

ANALYZE bitacora_lectura_equipo;
```

Plan físico medido inmediatamente después de `ANALYZE`:

```text
 Sort  (cost=103.04..103.11 rows=27 width=48) (actual time=0.161..0.163 rows=27 loops=1)
   Sort Key: fecha_lectura DESC
   Sort Method: quicksort  Memory: 27kB
   Buffers: shared hit=27 read=3
   ->  Bitmap Heap Scan on bitacora_lectura_equipo  (cost=4.70..102.40 rows=27 width=48) (actual time=0.067..0.103 rows=27 loops=1)
         Recheck Cond: (((nss_paciente)::text = '11000000042'::text) AND (fecha_lectura >= '2025-01-10 00:00:00-06'::timestamp with time zone))
         Heap Blocks: exact=27
         Buffers: shared hit=27 read=3
         ->  Bitmap Index Scan on idx_bitacora_nss_fecha  (cost=0.00..4.69 rows=27 width=0) (actual time=0.058..0.058 rows=27 loops=1)
               Index Cond: (((nss_paciente)::text = '11000000042'::text) AND (fecha_lectura >= '2025-01-10 00:00:00-06'::timestamp with time zone))
               Buffers: shared read=3
 Planning:
   Buffers: shared hit=20 read=1
 Planning Time: 0.316 ms
 Execution Time: 0.218 ms
```

---

## 3. Cambio de Operador y Factor de Mejora

| Métrica | Sin Índice | Con `idx_bitacora_nss_fecha` | Mejora / Cambio |
| :--- | :--- | :--- | :--- |
| **Operador de acceso en el plan** | `Seq Scan` | `Bitmap Index Scan` + `Bitmap Heap Scan` | Eliminó el barrido completo de tabla. |
| **Costo estimado del planificador** | `3,797.71` | `103.11` | Reducción de costo de **`36.83×`**. |
| **Páginas (buffers de 8 KB) leídas** | `1,547` bloques | `30` bloques (`3` de índice + `27` de heap) | **`51.57×` menos lecturas de memoria/disco**. |
| **Filas descartadas tras leer (`Rows Removed`)** | `149,973` filas | `0` filas | Acceso directo a las `27` tuplas objetivo. |
| **Tiempo real (`Execution Time`)** | **`9.745 ms`** | **`0.218 ms`** | **`44.70×` más rápido** (`9.745 / 0.218 = 44.70`). |

*Nota sobre portabilidad:* `EXPLAIN (ANALYZE, BUFFERS)` es una extensión diagnóstica específica de PostgreSQL (no forma parte de ANSI SQL; MariaDB/MySQL utiliza `EXPLAIN FORMAT=JSON` o `ANALYZE FORMAT=JSON` con nombres de nodos distintos como `ALL` y `range`).

---

## 4. Una Consulta que NO Aprovecha el Índice, y Por Qué

Si un desarrollador busca pacientes por la terminación de su NSS aplicando la función `RIGHT()` directamente sobre la columna indexada:

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_lectura, nss_paciente, valor_numerico
FROM bitacora_lectura_equipo
WHERE RIGHT(nss_paciente, 4) = '0042';
```

Salida real en PostgreSQL 15:
```text
 Seq Scan on bitacora_lectura_equipo  (cost=0.00..3797.00 rows=750 width=26) (actual time=0.017..16.346 rows=30 loops=1)
   Filter: ("right"((nss_paciente)::text, 4) = '0042'::text)
   Rows Removed by Filter: 149970
   Buffers: shared hit=1547
 Planning Time: 0.031 ms
 Execution Time: 16.363 ms
```

* **¿Por qué ignora `idx_bitacora_nss_fecha`?**  
  Un árbol B-Tree ordena lexicográficamente las claves por su **prefijo** de izquierda a derecha (`'11000000042'`). Al envolver la columna en la función `RIGHT(nss_paciente, 4)` (predicado **no SARGable** — *non-Search ARGument ABLE*), el valor buscado depende de los últimos caracteres y rompe el ordenamiento del árbol B-Tree, obligando al motor a regresar a un `Seq Scan` completo de `1,547` bloques (`16.363 ms`). Para acelerar esa búsqueda particular se requeriría un **índice funcional** explícito `CREATE INDEX ON bitacora_lectura_equipo (RIGHT(nss_paciente, 4))`.

---

## 5. El Costo del Índice: Espacio en Disco e Impacto en `INSERT` Masivo

### A. Consumo de Almacenamiento en Disco

```text
 tamano_tabla_datos | tamano_indice_pk | tamano_indice_nuevo | tamano_total_con_indices 
--------------------+------------------+---------------------+--------------------------
 12 MB              | 3312 kB          | 5968 kB             | 21 MB
```

El índice compuesto `idx_bitacora_nss_fecha` consume **`5,968 kB` (`~5.83 MB`)**, equivalente al **`48.6%` del tamaño de la propia tabla de datos (`12 MB`)**, elevando la huella total en disco de `15.2 MB` a `21 MB`.

### B. Penalización en Escritura (`INSERT` masivo de `150,000` filas)

Se midió exactamente la misma sentencia `INSERT INTO ... SELECT ... FROM generate_series(1, 150000)` sobre la tabla vacía antes y después de tener creado `idx_bitacora_nss_fecha`:

| Escenario de Carga Masiva (`150,000` filas) | `Execution Time` (`EXPLAIN ANALYZE`) | Sobrecarga de Escritura |
| :--- | ---: | :--- |
| **Sin `idx_bitacora_nss_fecha`** (solo PK) | **`471.485 ms`** | Línea base (`1.00×`). |
| **Con `idx_bitacora_nss_fecha` activo** | **`794.707 ms`** | **`+323.222 ms` (`+68.55%` más lento, `1.69×`)**. |

**Conclusión de ingeniería:** Cada fila insertada ahora exige dividir, balancear y registrar en el *Write-Ahead Log* (WAL) una entrada adicional en las hojas del árbol B-Tree `idx_bitacora_nss_fecha`. Por ello solo deben indexarse predicados de consulta frecuentes y selectivos, y en cargas ETL históricas masivas conviene eliminar los índices secundarios antes de cargar y reconstruirlos al final.
