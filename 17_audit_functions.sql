BEGIN;

SET LOCAL ROLE audit_owner;


CREATE FUNCTION audit.log_login_event()
RETURNS EVENT_TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit, pg_temp
AS $$
BEGIN
    IF pg_is_in_recovery() THEN
        RETURN;
    END IF;

    INSERT INTO audit.login_log (
        login_time,
        username,
        client_ip
    )
    VALUES (
        clock_timestamp(),
        session_user,
        inet_client_addr()
    );
END;
$$;

COMMENT ON FUNCTION audit.log_login_event() IS
    'Автоматически регистрирует подключение пользователя к базе данных';

REVOKE ALL
ON FUNCTION audit.log_login_event()
FROM PUBLIC;


CREATE FUNCTION audit.log_grade_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit, pg_temp
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN

        INSERT INTO audit.grade_change_log (
            grade_id,
            operation,
            old_numeric_value,
            new_numeric_value,
            old_text_value,
            new_text_value,
            changed_by,
            changed_at
        )
        VALUES (
            NEW.grade_id,
            TG_OP,
            NULL,
            NEW.numeric_value,
            NULL,
            NEW.text_value,
            session_user,
            clock_timestamp()
        );

        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' THEN

        IF OLD.numeric_value IS NOT DISTINCT FROM NEW.numeric_value
           AND OLD.text_value IS NOT DISTINCT FROM NEW.text_value THEN
            RETURN NEW;
        END IF;

        INSERT INTO audit.grade_change_log (
            grade_id,
            operation,
            old_numeric_value,
            new_numeric_value,
            old_text_value,
            new_text_value,
            changed_by,
            changed_at
        )
        VALUES (
            NEW.grade_id,
            TG_OP,
            OLD.numeric_value,
            NEW.numeric_value,
            OLD.text_value,
            NEW.text_value,
            session_user,
            clock_timestamp()
        );

        RETURN NEW;

    ELSIF TG_OP = 'DELETE' THEN

        INSERT INTO audit.grade_change_log (
            grade_id,
            operation,
            old_numeric_value,
            new_numeric_value,
            old_text_value,
            new_text_value,
            changed_by,
            changed_at
        )
        VALUES (
            OLD.grade_id,
            TG_OP,
            OLD.numeric_value,
            NULL,
            OLD.text_value,
            NULL,
            session_user,
            clock_timestamp()
        );

        RETURN OLD;
    END IF;

    RAISE EXCEPTION
        'Неподдерживаемая операция триггера: %',
        TG_OP;
END;
$$;

COMMENT ON FUNCTION audit.log_grade_change() IS
    'Регистрирует добавление, изменение и удаление оценок студентов';

REVOKE ALL
ON FUNCTION audit.log_grade_change()
FROM PUBLIC;


CREATE TRIGGER trg_grade_change_audit
AFTER INSERT
    OR UPDATE OF numeric_value, text_value
    OR DELETE
ON app.grade
FOR EACH ROW
EXECUTE FUNCTION audit.log_grade_change();


COMMIT;


BEGIN;

CREATE EVENT TRIGGER trg_login_audit
ON login
EXECUTE FUNCTION audit.log_login_event();

ALTER EVENT TRIGGER trg_login_audit
ENABLE ALWAYS;

COMMENT ON EVENT TRIGGER trg_login_audit IS
    'Автоматическое журналирование подключений пользователей';

COMMIT;