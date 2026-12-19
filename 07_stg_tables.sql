BEGIN;

SET LOCAL ROLE dml_admin;

CREATE TABLE stg.student_import (
    import_id BIGINT GENERATED ALWAYS AS IDENTITY,
    external_student_id VARCHAR(100),
    full_name VARCHAR(300) NOT NULL,
    group_code VARCHAR(30) NOT NULL,
    email VARCHAR(254),
    source_file VARCHAR(255),
    loaded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    processed BOOLEAN NOT NULL DEFAULT FALSE,

    CONSTRAINT pk_student_import
        PRIMARY KEY (import_id)
);

COMMENT ON TABLE stg.student_import IS
    'Промежуточная таблица для импорта данных студентов';

COMMENT ON COLUMN stg.student_import.import_id IS
    'Уникальный идентификатор импортированной записи';

COMMENT ON COLUMN stg.student_import.external_student_id IS
    'Идентификатор студента во внешней системе';

COMMENT ON COLUMN stg.student_import.full_name IS
    'ФИО студента в исходном виде';

COMMENT ON COLUMN stg.student_import.group_code IS
    'Код учебной группы из импортируемых данных';

COMMENT ON COLUMN stg.student_import.email IS
    'Адрес электронной почты из импортируемых данных';

COMMENT ON COLUMN stg.student_import.source_file IS
    'Наименование файла или источника импорта';

COMMENT ON COLUMN stg.student_import.loaded_at IS
    'Дата и время загрузки записи в промежуточную таблицу';

COMMENT ON COLUMN stg.student_import.processed IS
    'Признак обработки импортированной записи';

COMMIT;