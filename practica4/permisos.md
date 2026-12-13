# Ejercicio 1.6: Usuarios, Roles y Permisos

Script ejecutado: [002-permisos.sql](./migraciones/002-permisos.sql) (contraseñas pasadas por variables de `psql` desde variables de entorno, nunca en el repositorio).

## 1. Roles definidos
- `rol_app` (usuario `usr_app`): usado por el backend y el script de carga; lee los catálogos (`estudio`, subtipos) y lee/inserta/actualiza en tablas operativas (`paciente`, `paciente_telefono`, `orden_medica`, `cita`, `orden_estudio`, `resultado`), sin `DELETE` ni DDL.
- `rol_consulta` (usuario `usr_consulta`): usado para reportes y auditoría; únicamente `SELECT` en todas las tablas.
- `rol_admin_bd` (usuario `usr_admin`): administración completa (`ALL PRIVILEGES` sobre esquema, tablas y secuencias).

## 2. Pruebas reales de operaciones permitidas, negadas y `REVOKE`

```text
=== usr_consulta: SELECT permitido ===
 total_pacientes 
-----------------
             220

=== usr_consulta: INSERT denegado ===
ERROR:  permission denied for table paciente

=== usr_app: SELECT en catalogo permitido, DELETE denegado ===
 total_estudios 
----------------
             15
ERROR:  permission denied for table paciente

=== usr_admin: CREATE TABLE permitido ===
CREATE TABLE
DROP TABLE

=== REVOKE UPDATE ON resultado FROM rol_app ===
REVOKE
SET
ERROR:  permission denied for table resultado
```

## 3. Matriz de permisos

| Tabla | `rol_consulta` (`usr_consulta`) | `rol_app` (`usr_app`) | `rol_admin_bd` (`usr_admin`) |
| :--- | :--- | :--- | :--- |
| `paciente` | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `paciente_telefono` | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `orden_medica` | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `cita` | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `orden_estudio` | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `resultado` | `SELECT` | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `estudio` | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` |
| `prueba_sangre` | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` |
| `prueba_orina` | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` |
| `prueba_fecal` | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` |

---

## 4. Actualización de la Matriz en Prácticas 9–12 (Vistas de Seguridad y `SECURITY DEFINER`)

Con las migraciones `004-vistas.sql`, `005-archivo-historico.sql`, `007-disparadores.sql` y `008-procedimientos-y-permisos.sql` de [`practica9-12`](../practica9-12/procedimientos.md):
- Se revocó `SELECT` directo sobre `paciente` y `paciente_telefono` a `rol_consulta`, otorgándole en su lugar `SELECT` sobre la vista enmascarada `vw_padron_pacientes_publico` y `vw_reporte_expediente_laboratorio`.
- Se revocaron `INSERT, UPDATE, DELETE` directos sobre `resultado` a `rol_app`, otorgándole únicamente `EXECUTE` sobre el procedimiento `SECURITY DEFINER` `sp_registrar_resultado_validado` (además de `EXECUTE` en `sp_agendar_orden_y_cita`).

| Objeto Nuevo o Modificado (P9–12) | `rol_consulta` (`usr_consulta`) | `rol_app` (`usr_app`) | `rol_admin_bd` (`usr_admin`) |
| :--- | :--- | :--- | :--- |
| `paciente` / `paciente_telefono` | *(Acceso directo revocado)* | `SELECT, INSERT, UPDATE` | `ALL PRIVILEGES` |
| `resultado` | `SELECT` | `SELECT` *(escritura directa revocada)* | `ALL PRIVILEGES` |
| `cita_historico_archivo` | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` |
| `bitacora_auditoria_resultados` | `SELECT` | `SELECT, INSERT` | `ALL PRIVILEGES` |
| `vw_padron_pacientes_publico` | `SELECT` | `SELECT` | `ALL PRIVILEGES` |
| `vw_reporte_expediente_laboratorio` | `SELECT` | `SELECT` | `ALL PRIVILEGES` |
| `vw_citas_ventanilla` | *(Sin acceso)* | `SELECT, UPDATE` | `ALL PRIVILEGES` |
| `sp_agendar_orden_y_cita` | *(Sin acceso)* | `EXECUTE` | `EXECUTE` |
| `sp_registrar_resultado_validado` (`SECURITY DEFINER`) | *(Sin acceso)* | `EXECUTE` | `EXECUTE` |
