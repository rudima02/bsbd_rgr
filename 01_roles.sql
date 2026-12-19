BEGIN;


CREATE ROLE app_reader
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE app_writer
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE app_owner
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE audit_owner
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE auditor
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE ddl_admin
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE dml_admin
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE ROLE security_admin
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;


COMMENT ON ROLE app_reader IS
    'Роль для чтения разрешённых данных приложения';

COMMENT ON ROLE app_writer IS
    'Роль для чтения и изменения рабочих данных приложения';

COMMENT ON ROLE app_owner IS
    'Роль-владелец объектов схем app и ref';

COMMENT ON ROLE audit_owner IS
    'Техническая роль-владелец объектов аудита';

COMMENT ON ROLE auditor IS
    'Роль для чтения журналов аудита';

COMMENT ON ROLE ddl_admin IS
    'Административная роль для выполнения DDL-операций';

COMMENT ON ROLE dml_admin IS
    'Административная роль для выполнения DML-операций';

COMMENT ON ROLE security_admin IS
    'Административная роль для управления объектами безопасности и аудита';


COMMIT;