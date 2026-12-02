# Ejercicio 2.6: Cambio de Acción Referencial — Kevin Edú Vega Treviño (ElSlowee)

- *Relación elegida:* estudio (1) — resultado (N) y orden_estudio (N), restricciones fk_resultado_estudio y fk_oe_estudio
- *Cambio probado (sobre copia en transacción):* ON DELETE RESTRICT → ON DELETE CASCADE

## Prueba comparativa con datos reales (citas_medicas_p4)

Antes de borrar el estudio id_estudio = 1 (Química Sanguínea 6 Elementos):
- Órdenes médicas que lo incluyen (orden_estudio): 29
- Resultados clínicos emitidos (resultado): 15
- Registro de subtipo (prueba_sangre): 1

### 1. Con ON DELETE RESTRICT (esquema original)
sql
BEGIN;

DELETE FROM estudio WHERE id_estudio = 1;
-- ERROR: update or delete on table "estudio" violates foreign key constraint "fk_oe_estudio" on table "orden_estudio"

ROLLBACK;

- *Qué se pierde:* Nada; PostgreSQL impide eliminar un estudio del catálogo mientras existan órdenes médicas o resultados clínicos que hagan referencia a él.
- *Qué se conserva:* Las 29 prescripciones en orden_estudio, los 15 resultados emitidos en resultado y su definición técnica en prueba_sangre.

### 2. Con ON DELETE CASCADE (cambio temporal de prueba)
sql
BEGIN;

ALTER TABLE orden_estudio DROP CONSTRAINT fk_oe_estudio;
ALTER TABLE orden_estudio ADD CONSTRAINT fk_oe_estudio
FOREIGN KEY (id_estudio) REFERENCES estudio (id_estudio)
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE resultado DROP CONSTRAINT fk_resultado_estudio;
ALTER TABLE resultado ADD CONSTRAINT fk_resultado_estudio
FOREIGN KEY (id_estudio) REFERENCES estudio (id_estudio)
ON DELETE CASCADE ON UPDATE CASCADE;

DELETE FROM estudio WHERE id_estudio = 1;
-- Resultado: DELETE 1

ROLLBACK;

- *Qué se pierde:* Se elimina el estudio 1 de estudio y se borran en cascada su registro en prueba_sangre (1), las 29 filas en orden_estudio y los 15 diagnósticos históricos en resultado.
- *Qué se conserva:* Los pacientes (paciente), órdenes (orden_medica) y citas (cita), pero quedan mutiladas e inconsistentes al desaparecer los estudios y valores reportados.

## Conclusión para el dominio
La opción correcta para un laboratorio clínico es *ON DELETE RESTRICT*: si el laboratorio deja de ofrecer un estudio clínico en el futuro, jamás debe borrarse físicamente en cascada porque destruiría resultados históricos ya entregados en expedientes de pacientes; en su lugar debe desactivarse de forma lógica en el catálogo.
