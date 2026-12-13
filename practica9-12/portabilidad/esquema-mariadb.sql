-- ==============================================================================
-- Prácticas 9–12 — Ejercicio 2.3: Esquema de CitasMed Portado a MariaDB 11
-- Traducción desde PostgreSQL 15 (esquema.sql + 001-dominios.sql)
-- ==============================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

DROP TRIGGER IF EXISTS trg_validar_anticipacion_cita;
DROP TRIGGER IF EXISTS trg_dom_paciente_bi;
DROP TRIGGER IF EXISTS trg_dom_orden_bi;
DROP TABLE IF EXISTS resultado;
DROP TABLE IF EXISTS prueba_fecal;
DROP TABLE IF EXISTS prueba_orina;
DROP TABLE IF EXISTS prueba_sangre;
DROP TABLE IF EXISTS orden_estudio;
DROP TABLE IF EXISTS cita;
DROP TABLE IF EXISTS estudio;
DROP TABLE IF EXISTS orden_medica;
DROP TABLE IF EXISTS paciente_telefono;
DROP TABLE IF EXISTS paciente;

SET FOREIGN_KEY_CHECKS = 1;

-- 1. paciente (CREATE DOMAIN dom_nss -> VARCHAR(15); en MariaDB InnoDB las columnas
--    con FOREIGN KEY ON UPDATE CASCADE no admiten CHECK directo [ERROR 1901 HY000],
--    por lo que se valida formato y no-autotitularidad mediante disparador BEFORE)
CREATE TABLE paciente (
    nss VARCHAR(15) NOT NULL,
    nombre VARCHAR(100) NOT NULL,
    estatus_vigencia BOOLEAN NOT NULL DEFAULT TRUE,
    unidad_medica_adscripcion VARCHAR(100) NOT NULL,
    nss_titular VARCHAR(15) NULL,
    CONSTRAINT pk_paciente PRIMARY KEY (nss),
    CONSTRAINT fk_paciente_titular FOREIGN KEY (nss_titular)
        REFERENCES paciente (nss)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_paciente_nombre_valido CHECK (CHAR_LENGTH(TRIM(nombre)) >= 3),
    CONSTRAINT chk_paciente_unidad_valida CHECK (CHAR_LENGTH(TRIM(unidad_medica_adscripcion)) >= 4)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. paciente_telefono (dom_telefono -> REGEXP '^[0-9]{8,15}$' en columna no-FK telefono)
CREATE TABLE paciente_telefono (
    nss VARCHAR(15) NOT NULL,
    telefono VARCHAR(15) NOT NULL,
    CONSTRAINT pk_paciente_telefono PRIMARY KEY (nss, telefono),
    CONSTRAINT fk_telefono_paciente FOREIGN KEY (nss)
        REFERENCES paciente (nss)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_dom_telefono CHECK (telefono REGEXP '^[0-9]{8,15}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. orden_medica (folio_orden validado en trigger BEFORE por participar en ON UPDATE CASCADE)
CREATE TABLE orden_medica (
    folio_orden VARCHAR(20) NOT NULL,
    fecha_cita_medico DATE NOT NULL,
    medico_emisor VARCHAR(100) NOT NULL,
    nss_paciente VARCHAR(15) NOT NULL,
    CONSTRAINT pk_orden_medica PRIMARY KEY (folio_orden),
    CONSTRAINT fk_orden_paciente FOREIGN KEY (nss_paciente)
        REFERENCES paciente (nss)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_orden_fecha_valida CHECK (fecha_cita_medico >= '2020-01-01'),
    CONSTRAINT chk_medico_emisor_valido CHECK (CHAR_LENGTH(TRIM(medico_emisor)) >= 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. cita (SERIAL -> INT AUTO_INCREMENT; CREATE TYPE AS ENUM -> ENUM en columna;
--    TIMESTAMP WITH TIME ZONE -> DATETIME; EXTRACT(... AT TIME ZONE) -> HOUR(...))
CREATE TABLE cita (
    id_cita INT NOT NULL AUTO_INCREMENT,
    fecha_hora_agendamiento DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_hora_laboratorio DATETIME NOT NULL,
    estatus_asistencia ENUM('PROGRAMADA', 'CONFIRMADA', 'ASISTIO', 'CANCELADA', 'NO_ASISTIO')
        NOT NULL DEFAULT 'PROGRAMADA',
    folio_orden VARCHAR(20) NOT NULL,
    CONSTRAINT pk_cita PRIMARY KEY (id_cita),
    CONSTRAINT uq_cita_orden UNIQUE (folio_orden),
    CONSTRAINT fk_cita_orden FOREIGN KEY (folio_orden)
        REFERENCES orden_medica (folio_orden)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_fechas_coherentes CHECK (fecha_hora_laboratorio >= fecha_hora_agendamiento),
    CONSTRAINT chk_cita_horario_laboral CHECK (HOUR(fecha_hora_laboratorio) BETWEEN 6 AND 20)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. estudio
CREATE TABLE estudio (
    id_estudio INT NOT NULL AUTO_INCREMENT,
    nombre_estudio VARCHAR(100) NOT NULL,
    indicaciones_previas TEXT NULL,
    CONSTRAINT pk_estudio PRIMARY KEY (id_estudio),
    CONSTRAINT uq_nombre_estudio UNIQUE (nombre_estudio),
    CONSTRAINT chk_estudio_nombre_valido CHECK (CHAR_LENGTH(TRIM(nombre_estudio)) >= 3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. orden_estudio
CREATE TABLE orden_estudio (
    folio_orden VARCHAR(20) NOT NULL,
    id_estudio INT NOT NULL,
    CONSTRAINT pk_orden_estudio PRIMARY KEY (folio_orden, id_estudio),
    CONSTRAINT fk_oe_orden FOREIGN KEY (folio_orden)
        REFERENCES orden_medica (folio_orden)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_oe_estudio FOREIGN KEY (id_estudio)
        REFERENCES estudio (id_estudio)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. Subtipos de estudio
CREATE TABLE prueba_sangre (
    id_estudio INT NOT NULL,
    tipo_tubo VARCHAR(50) NOT NULL,
    color_tapon VARCHAR(30) NOT NULL,
    ayuno_horas INT NOT NULL DEFAULT 8,
    CONSTRAINT pk_prueba_sangre PRIMARY KEY (id_estudio),
    CONSTRAINT fk_sangre_estudio FOREIGN KEY (id_estudio)
        REFERENCES estudio (id_estudio)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_ayuno_horas CHECK (ayuno_horas >= 0 AND ayuno_horas <= 24),
    CONSTRAINT chk_sangre_tubo_valido CHECK (CHAR_LENGTH(TRIM(tipo_tubo)) >= 3),
    CONSTRAINT chk_sangre_tapon_valido CHECK (CHAR_LENGTH(TRIM(color_tapon)) >= 3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE prueba_orina (
    id_estudio INT NOT NULL,
    tipo_frasco VARCHAR(50) NOT NULL,
    volumen_minimo VARCHAR(30) NOT NULL,
    CONSTRAINT pk_prueba_orina PRIMARY KEY (id_estudio),
    CONSTRAINT fk_orina_estudio FOREIGN KEY (id_estudio)
        REFERENCES estudio (id_estudio)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_orina_volumen_valido CHECK (CHAR_LENGTH(TRIM(volumen_minimo)) >= 2)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE prueba_fecal (
    id_estudio INT NOT NULL,
    tipo_frasco VARCHAR(50) NOT NULL,
    requiere_medio_transporte BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT pk_prueba_fecal PRIMARY KEY (id_estudio),
    CONSTRAINT fk_fecal_estudio FOREIGN KEY (id_estudio)
        REFERENCES estudio (id_estudio)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. resultado
CREATE TABLE resultado (
    id_resultado INT NOT NULL AUTO_INCREMENT,
    valor_obtenido VARCHAR(100) NOT NULL,
    unidad_medida VARCHAR(30) NULL,
    rango_referencia VARCHAR(100) NULL,
    fecha_hora_emision DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    observaciones TEXT NULL,
    id_cita INT NOT NULL,
    id_estudio INT NOT NULL,
    CONSTRAINT pk_resultado PRIMARY KEY (id_resultado),
    CONSTRAINT uq_resultado_cita_estudio UNIQUE (id_cita, id_estudio),
    CONSTRAINT fk_resultado_cita FOREIGN KEY (id_cita)
        REFERENCES cita (id_cita)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_resultado_estudio FOREIGN KEY (id_estudio)
        REFERENCES estudio (id_estudio)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_resultado_valor_no_vacio CHECK (CHAR_LENGTH(TRIM(valor_obtenido)) >= 1),
    CONSTRAINT chk_resultado_fecha_valida CHECK (fecha_hora_emision >= '2020-01-01 00:00:00')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. Disparadores equivalentes a CREATE DOMAIN (por restricción ERROR 1901 en FKs con CASCADE)
--    y regla de anticipación (15 a 30 días) reescrita de PL/pgSQL a SQL/PSM MariaDB
DELIMITER //

CREATE TRIGGER trg_dom_paciente_bi
BEFORE INSERT ON paciente
FOR EACH ROW
BEGIN
    IF NEW.nss NOT REGEXP '^[0-9]{10,11}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Violacion dom_nss: NSS debe tener 10 u 11 digitos';
    END IF;
    IF NEW.nss_titular IS NOT NULL AND (NEW.nss_titular = NEW.nss OR NEW.nss_titular NOT REGEXP '^[0-9]{10,11}$') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Violacion dom_nss o auto-titularidad en nss_titular';
    END IF;
END //

CREATE TRIGGER trg_dom_orden_bi
BEFORE INSERT ON orden_medica
FOR EACH ROW
BEGIN
    IF NEW.folio_orden NOT REGEXP '^ORD-[0-9]{4}-[0-9]{3,6}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Violacion dom_folio_orden: formato ORD-AAAA-NNNN requerido';
    END IF;
END //

CREATE TRIGGER trg_validar_anticipacion_cita
BEFORE INSERT ON cita
FOR EACH ROW
BEGIN
    DECLARE v_fecha_cita_medico DATE;
    DECLARE v_dias_anticipacion INT;

    SELECT fecha_cita_medico
      INTO v_fecha_cita_medico
      FROM orden_medica
     WHERE folio_orden = NEW.folio_orden;

    SET v_dias_anticipacion = DATEDIFF(v_fecha_cita_medico, DATE(NEW.fecha_hora_laboratorio));

    IF v_dias_anticipacion < 15 OR v_dias_anticipacion > 30 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'La cita de laboratorio debe programarse entre 15 y 30 dias antes de la consulta medica';
    END IF;
END //
DELIMITER ;
