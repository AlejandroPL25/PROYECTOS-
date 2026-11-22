-- Las contraseñas se guardan como hash de werkzeug (scrypt), que ocupa ~160 caracteres.
-- Ampliar la columna antes de correr hashear_contrasenas.py.
ALTER TABLE administradores
    MODIFY COLUMN contrasena VARCHAR(255) NOT NULL COMMENT 'Hash de la contraseña (werkzeug/scrypt)';

ALTER TABLE operadores
    MODIFY COLUMN contrasena VARCHAR(255) NOT NULL COMMENT 'Hash de la contraseña (werkzeug/scrypt)';
