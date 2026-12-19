BEGIN;


CREATE ROLE lab1_reader
    LOGIN
    NOINHERIT
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    CONNECTION LIMIT 10;

CREATE ROLE lab1_writer
    LOGIN
    NOINHERIT
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    CONNECTION LIMIT 10;

CREATE ROLE lab1_auditor
    LOGIN
    NOINHERIT
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    CONNECTION LIMIT 10;

CREATE ROLE lab1_ddl_admin
    LOGIN
    NOINHERIT
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    CONNECTION LIMIT 10;

CREATE ROLE lab1_dml_admin
    LOGIN
    NOINHERIT
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    CONNECTION LIMIT 10;

CREATE ROLE lab1_security_admin
    LOGIN
    NOINHERIT
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS
    CONNECTION LIMIT 10;


COMMENT ON ROLE lab1_reader IS
    'Тестовая login-роль пользователя с правами app_reader';

COMMENT ON ROLE lab1_writer IS
    'Тестовая login-роль пользователя с правами app_writer';

COMMENT ON ROLE lab1_auditor IS
    'Тестовая login-роль пользователя с правами auditor';

COMMENT ON ROLE lab1_ddl_admin IS
    'Тестовая login-роль пользователя с правами ddl_admin';

COMMENT ON ROLE lab1_dml_admin IS
    'Тестовая login-роль пользователя с правами dml_admin';

COMMENT ON ROLE lab1_security_admin IS
    'Тестовая login-роль пользователя с правами security_admin';


GRANT app_reader
TO lab1_reader
WITH INHERIT FALSE, SET TRUE;

GRANT app_writer
TO lab1_writer
WITH INHERIT FALSE, SET TRUE;

GRANT auditor
TO lab1_auditor
WITH INHERIT FALSE, SET TRUE;

GRANT ddl_admin
TO lab1_ddl_admin
WITH INHERIT FALSE, SET TRUE;

GRANT dml_admin
TO lab1_dml_admin
WITH INHERIT FALSE, SET TRUE;

GRANT security_admin
TO lab1_security_admin
WITH INHERIT FALSE, SET TRUE;


REVOKE ALL
ON DATABASE bsbd
FROM PUBLIC;

GRANT CONNECT
ON DATABASE bsbd
TO
    lab1_reader,
    lab1_writer,
    lab1_auditor,
    lab1_ddl_admin,
    lab1_dml_admin,
    lab1_security_admin;


COMMIT;