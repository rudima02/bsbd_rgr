BEGIN;

SET LOCAL ROLE audit_owner;


CREATE TABLE audit.login_log (
    login_log_id BIGINT GENERATED ALWAYS AS IDENTITY,
    login_time TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    username NAME NOT NULL,
    client_ip INET,

    CONSTRAINT pk_login_log
        PRIMARY KEY (login_log_id)
);

COMMENT ON TABLE audit.login_log IS
    'Журнал подключений пользователей к базе данных';

COMMENT ON COLUMN audit.login_log.login_log_id IS
    'Уникальный идентификатор записи журнала подключений';

COMMENT ON COLUMN audit.login_log.login_time IS
    'Дата и время регистрации подключения';

COMMENT ON COLUMN audit.login_log.username IS
    'Имя пользователя PostgreSQL, выполнившего подключение';

COMMENT ON COLUMN audit.login_log.client_ip IS
    'IP-адрес клиента, выполнившего подключение';


CREATE TABLE audit.grade_change_log (
    grade_change_log_id BIGINT GENERATED ALWAYS AS IDENTITY,
    grade_id BIGINT NOT NULL,
    operation VARCHAR(10) NOT NULL,
    old_numeric_value NUMERIC(5,2),
    new_numeric_value NUMERIC(5,2),
    old_text_value VARCHAR(50),
    new_text_value VARCHAR(50),
    changed_by NAME NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_grade_change_log
        PRIMARY KEY (grade_change_log_id),

    CONSTRAINT ck_grade_change_log_operation
        CHECK (
            operation IN (
                'INSERT',
                'UPDATE',
                'DELETE'
            )
        )
);

COMMENT ON TABLE audit.grade_change_log IS
    'Журнал изменений оценок студентов';

COMMENT ON COLUMN audit.grade_change_log.grade_change_log_id IS
    'Уникальный идентификатор записи журнала изменения оценки';

COMMENT ON COLUMN audit.grade_change_log.grade_id IS
    'Идентификатор изменённой оценки';

COMMENT ON COLUMN audit.grade_change_log.operation IS
    'Тип операции над оценкой';

COMMENT ON COLUMN audit.grade_change_log.old_numeric_value IS
    'Предыдущее числовое значение оценки';

COMMENT ON COLUMN audit.grade_change_log.new_numeric_value IS
    'Новое числовое значение оценки';

COMMENT ON COLUMN audit.grade_change_log.old_text_value IS
    'Предыдущее текстовое значение оценки';

COMMENT ON COLUMN audit.grade_change_log.new_text_value IS
    'Новое текстовое значение оценки';

COMMENT ON COLUMN audit.grade_change_log.changed_by IS
    'Пользователь PostgreSQL, выполнивший изменение';

COMMENT ON COLUMN audit.grade_change_log.changed_at IS
    'Дата и время изменения оценки';


COMMIT;