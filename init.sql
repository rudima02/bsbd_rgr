BEGIN;
SET LOCAL search_path=pg_catalog,pg_temp;
DO $setup$
DECLARE r record;
BEGIN
 IF current_user <> 'postgres' OR current_database() IN ('postgres','template0','template1')
    OR EXISTS (SELECT FROM pg_namespace WHERE nspname IN ('ref','app','stg','audit'))
    OR EXISTS (SELECT FROM pg_class WHERE relnamespace='public'::regnamespace AND relkind IN ('r','p','v','m','f'))
 THEN RAISE EXCEPTION 'Выберите пустую учебную базу и подключитесь как postgres'; END IF;

 -- роли общие для всего кластера
 FOR r IN SELECT * FROM (VALUES
   ('app_reader',false,true),
   ('app_writer',false,true),
   ('app_owner',false,true),
   ('auditor',false,true),
   ('ddl_admin',false,true),
   ('dml_admin',false,true),
   ('security_admin',false,true),
   ('audit_owner',false,true),
   ('lab3_ctx_owner',false,true),
   ('lab2_function_owner',false,false),
   ('lab2_writer',false,false),
   ('lab2_auditor',false,false),
   ('lab4_view_owner',false,false),
   ('lab4_reporter',false,false),
   ('lab4_audit_writer',false,false),
   ('lab1_reader',true,false),
   ('lab1_writer',true,false),
   ('lab1_auditor',true,false),
   ('lab1_ddl_admin',true,false),
   ('lab1_dml_admin',true,false),
   ('lab1_security_admin',true,false),
   ('lab2_reader',true,false),
   ('lab2_ddl_admin',true,false),
   ('lab2_dml_admin',true,false),
   ('lab2_security_admin',true,false),
   ('lab3_user1',true,false),
   ('lab3_user2',true,false)
 ) AS x(n,can_login,inherits) LOOP
   IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname=r.n) THEN
     EXECUTE format('CREATE ROLE %I %s %s NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS',r.n,
       CASE WHEN r.can_login THEN 'LOGIN' ELSE 'NOLOGIN' END,
       CASE WHEN r.inherits THEN 'INHERIT' ELSE 'NOINHERIT' END);
   ELSIF EXISTS (SELECT FROM pg_roles WHERE rolname=r.n AND
     (rolcanlogin<>r.can_login OR rolinherit<>r.inherits OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls))
   THEN RAISE EXCEPTION 'Несовместимая роль %',r.n; END IF;
 END LOOP;
 FOR r IN SELECT * FROM (VALUES
   ('app_reader','app_writer',true),
   ('app_writer','dml_admin',true),
   ('app_owner','ddl_admin',true),
   ('app_reader','lab1_reader',false),
   ('app_writer','lab1_writer',false),
   ('auditor','lab1_auditor',false),
   ('ddl_admin','lab1_ddl_admin',false),
   ('dml_admin','lab1_dml_admin',false),
   ('security_admin','lab1_security_admin',false)
 ) AS x(parent_role,child_role,inh) LOOP
   IF NOT EXISTS (SELECT FROM pg_auth_members WHERE roleid=r.parent_role::regrole AND member=r.child_role::regrole) THEN
     EXECUTE format('GRANT %I TO %I WITH INHERIT %s',r.parent_role,r.child_role,r.inh::text);
   ELSIF NOT EXISTS (SELECT FROM pg_auth_members WHERE roleid=r.parent_role::regrole AND member=r.child_role::regrole
       AND inherit_option=r.inh AND set_option AND NOT admin_option)
   THEN RAISE EXCEPTION 'Несовместимое членство %',r.child_role; END IF;
 END LOOP;
 EXECUTE format('REVOKE ALL ON DATABASE %I FROM PUBLIC',current_database());
 EXECUTE format('GRANT CONNECT ON DATABASE %I TO lab1_reader, lab1_writer, lab1_auditor, lab1_ddl_admin, lab1_dml_admin, lab1_security_admin, lab2_reader, lab2_ddl_admin, lab2_dml_admin, lab2_security_admin, lab3_user1, lab3_user2, lab2_writer, lab2_auditor, auditor',current_database());
END $setup$;
--
-- PostgreSQL database dump
--



-- Dumped from database version 17.11 (Ubuntu 17.11-1.pgdg24.04+2)
-- Dumped by pg_dump version 17.11 (Ubuntu 17.11-1.pgdg24.04+2)

SET LOCAL statement_timeout = 0;
SET LOCAL lock_timeout = 0;
SET LOCAL idle_in_transaction_session_timeout = 0;
SET LOCAL transaction_timeout = 0;
SET LOCAL client_encoding = 'UTF8';
SET LOCAL standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', true);
SET LOCAL check_function_bodies = false;
SET LOCAL xmloption = content;
SET LOCAL client_min_messages = warning;
SET LOCAL row_security = on;

--
-- Name: app; Type: SCHEMA; Schema: -; Owner: app_owner
--

CREATE SCHEMA app;


ALTER SCHEMA app OWNER TO app_owner;

--
-- Name: SCHEMA app; Type: COMMENT; Schema: -; Owner: app_owner
--

COMMENT ON SCHEMA app IS 'Основные данные образовательного учреждения';


--
-- Name: audit; Type: SCHEMA; Schema: -; Owner: audit_owner
--

CREATE SCHEMA audit;


ALTER SCHEMA audit OWNER TO audit_owner;

--
-- Name: SCHEMA audit; Type: COMMENT; Schema: -; Owner: audit_owner
--

COMMENT ON SCHEMA audit IS 'Данные аудита и журналирования событий безопасности';


--
-- Name: ref; Type: SCHEMA; Schema: -; Owner: app_owner
--

CREATE SCHEMA ref;


ALTER SCHEMA ref OWNER TO app_owner;

--
-- Name: SCHEMA ref; Type: COMMENT; Schema: -; Owner: app_owner
--

COMMENT ON SCHEMA ref IS 'Справочные данные';


--
-- Name: stg; Type: SCHEMA; Schema: -; Owner: dml_admin
--

CREATE SCHEMA stg;


ALTER SCHEMA stg OWNER TO dml_admin;

--
-- Name: SCHEMA stg; Type: COMMENT; Schema: -; Owner: dml_admin
--

COMMENT ON SCHEMA stg IS 'Временные, импортируемые и служебные данные';


--
-- Дополнительные расширения исходного сервера. Для функций РГР достаточно ядра PG 17.
DO $ext$
BEGIN
 IF EXISTS (SELECT FROM pg_available_extensions WHERE name='pgcrypto') THEN
   CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;
 END IF;
 IF 'pgaudit'=ANY(regexp_split_to_array(current_setting('shared_preload_libraries'), ', *'))
 AND EXISTS (SELECT FROM pg_available_extensions WHERE name='pgaudit') THEN
   CREATE EXTENSION IF NOT EXISTS pgaudit WITH SCHEMA public;
 END IF;
END $ext$;

-- 
-- Name: assign_grade(bigint, smallint, numeric, text); Type: FUNCTION; Schema: app; Owner: lab2_function_owner
--

CREATE FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric DEFAULT NULL::numeric, p_text text DEFAULT NULL::text) RETURNS TABLE(success boolean, grade_id bigint, message text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    v_scale text;
    v_segment_id bigint;
    v_id bigint;
    v_success boolean := false;
    v_message text;
BEGIN
    BEGIN
        IF p_enrollment_id IS NULL OR p_enrollment_id <= 0 THEN
            RAISE EXCEPTION 'Некорректный идентификатор зачисления';
        END IF;

        SELECT e.segment_id INTO v_segment_id
        FROM app.enrollment AS e
        WHERE e.enrollment_id = p_enrollment_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Зачисление не найдено';
        END IF;

        SELECT a.grading_scale INTO v_scale
        FROM ref.assessment_type a
        WHERE a.assessment_type_id = p_type_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Тип оценивания не найден';
        END IF;

        IF (
            (v_scale = 'FIVE_POINT' AND p_number IN (2,3,4,5) AND p_text IS NULL)
            OR (v_scale = 'PASS_FAIL' AND p_number IS NULL
                AND p_text IN ('Зачтено', 'Не зачтено'))
            OR (v_scale = 'PERCENT' AND p_number BETWEEN 0 AND 100
                AND p_text IS NULL)
        ) IS NOT TRUE THEN
            RAISE EXCEPTION 'Оценка не соответствует шкале';
        END IF;

        INSERT INTO app.grade AS g (
            enrollment_id, assessment_type_id, numeric_value, text_value, segment_id
        )
        VALUES (p_enrollment_id, p_type_id, p_number, p_text, v_segment_id)
        RETURNING g.grade_id INTO v_id;

        v_success := true;
        v_message := 'Оценка успешно выставлена';

    EXCEPTION
        WHEN raise_exception THEN v_message := SQLERRM;
        WHEN OTHERS THEN v_message := 'Ошибка сохранения оценки';
    END;

    INSERT INTO audit.function_calls (
        function_name, caller_role, input_params, success, message
    )
    VALUES (
        'app.assign_grade',
        session_user,
        jsonb_build_object(
            'enrollment_id', p_enrollment_id,
            'type_id', p_type_id
        ),
        v_success, v_message
    );

    RETURN QUERY SELECT v_success, v_id, v_message;
END;
$$;


ALTER FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric, p_text text) OWNER TO lab2_function_owner;

--
-- Name: current_segment_id(); Type: FUNCTION; Schema: app; Owner: lab3_ctx_owner
--

CREATE FUNCTION app.current_segment_id() RETURNS bigint
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
    SELECT rs.segment_id
    FROM ref.role_segment AS rs
    WHERE rs.role_name = COALESCE(
        NULLIF(current_setting('role', true), 'none'),
        session_user::text
    )::name
    AND (
        (
            NULLIF(current_setting('app.segment_id', true), '') IS NULL
            AND
            NULLIF(current_setting('app.actor_id', true), '') IS NULL
        )
        OR
        (
            current_setting('app.segment_id', true) = rs.segment_id::text
            AND
            current_setting('app.actor_id', true) = rs.actor_id::text
        )
    );
$$;


ALTER FUNCTION app.current_segment_id() OWNER TO lab3_ctx_owner;

--
-- Name: enroll_student(bigint, bigint); Type: FUNCTION; Schema: app; Owner: lab2_function_owner
--

CREATE FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) RETURNS TABLE(success boolean, enrollment_id bigint, message text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    v_group_id bigint;
    v_status varchar(30);
    v_offering_group_id bigint;
    v_segment_id bigint;
    v_error text;
BEGIN
    success := false;
    enrollment_id := NULL;

    BEGIN
        IF p_student_id IS NULL OR p_student_id <= 0 THEN
            RAISE EXCEPTION 'Некорректный идентификатор студента';
        END IF;

        IF p_offering_id IS NULL OR p_offering_id <= 0 THEN
            RAISE EXCEPTION 'Некорректный идентификатор занятия';
        END IF;

        SELECT group_id, status, segment_id
        INTO v_group_id, v_status, v_segment_id
        FROM app.student
        WHERE student_id = p_student_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Студент не найден';
        END IF;

        IF v_status <> 'ACTIVE' THEN
            RAISE EXCEPTION 'Зачисление разрешено только активным студентам';
        END IF;

        SELECT group_id
        INTO v_offering_group_id
        FROM app.course_offering
        WHERE offering_id = p_offering_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Учебное занятие не найдено';
        END IF;

        IF v_group_id <> v_offering_group_id THEN
            RAISE EXCEPTION 'Группа студента не соответствует группе занятия';
        END IF;

        INSERT INTO app.enrollment AS e (
            student_id, offering_id, segment_id
        )
        VALUES (
            p_student_id, p_offering_id, v_segment_id
        )
        RETURNING e.enrollment_id INTO enrollment_id;

        success := true;
        message := 'Студент успешно зачислен';

    EXCEPTION
        WHEN raise_exception THEN
            message := SQLERRM;
        WHEN unique_violation THEN
            message := 'Студент уже зачислен на занятие';
        WHEN OTHERS THEN
            v_error := SQLERRM;
            message := 'Внутренняя ошибка зачисления';
    END;

    INSERT INTO audit.function_calls (
        function_name, caller_role, input_params,
        success, message
    )
    VALUES (
        'app.enroll_student',
        session_user,
        jsonb_build_object(
            'student_id', p_student_id,
            'offering_id', p_offering_id
        ),
        success,
        COALESCE(v_error, message)
    );

    RETURN NEXT;
END;
$$;


ALTER FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) OWNER TO lab2_function_owner;

--
-- Name: FUNCTION enroll_student(p_student_id bigint, p_offering_id bigint); Type: COMMENT; Schema: app; Owner: lab2_function_owner
--

COMMENT ON FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) IS 'Безопасное зачисление студента на учебное занятие';


--
-- Name: guard_grade_delete(); Type: FUNCTION; Schema: app; Owner: lab3_ctx_owner
--

CREATE FUNCTION app.guard_grade_delete() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
 who name:=coalesce(nullif(current_setting('role'),'none'),session_user::text);
 seg bigint:=app.current_segment_id();
BEGIN
 IF who='postgres' AND session_user='postgres' THEN
   IF TG_LEVEL='ROW' THEN RETURN OLD; END IF;
   RETURN NULL;
 END IF;
 IF who <> 'app_writer' OR NOT EXISTS (
   SELECT FROM audit.temp_access_log l
   WHERE l.request_id=nullif(current_setting('app.jit_id',true),'')::uuid
   AND l.caller_role=who AND l.operation='delete_grade'
   AND l.login_role=session_user AND l.backend_pid=pg_backend_pid()
   AND l.segment_id=seg AND l.expires_at>clock_timestamp()
   AND l.expires_at=nullif(current_setting('app.temp_privilege_until',true),'')::timestamptz
 ) THEN
   RAISE EXCEPTION 'DELETE запрещён: временное право отсутствует или истекло'
     USING ERRCODE='42501';
 END IF;
 IF TG_LEVEL='ROW' THEN
   IF OLD.segment_id IS DISTINCT FROM seg THEN
     RAISE EXCEPTION 'Чужой сегмент' USING ERRCODE='42501';
   END IF;
   RETURN OLD;
 END IF;
 RETURN NULL;
END $$;


ALTER FUNCTION app.guard_grade_delete() OWNER TO lab3_ctx_owner;

--
-- Name: request_temp_privilege(text, integer); Type: FUNCTION; Schema: app; Owner: lab3_ctx_owner
--

CREATE FUNCTION app.request_temp_privilege(operation_name text, duration_min integer) RETURNS timestamp with time zone
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
 who name:=coalesce(nullif(current_setting('role'),'none'),session_user::text);
 t timestamptz:=clock_timestamp();
 deadline timestamptz;
 seg bigint:=app.current_segment_id();
 token uuid;
BEGIN
 IF who <> 'app_writer' OR operation_name IS DISTINCT FROM 'delete_grade'
    OR seg IS NULL THEN
   RAISE EXCEPTION 'Операция запрещена для роли %',who USING ERRCODE='42501';
 END IF;
 IF duration_min IS NULL OR duration_min NOT BETWEEN 1 AND 60 THEN
   RAISE EXCEPTION 'Допустимый срок от 1 до 60 минут' USING ERRCODE='22023';
 END IF;
 deadline:=t+make_interval(mins=>duration_min);
 INSERT INTO audit.temp_access_log(request_time,caller_role,operation,
   expires_at,login_role,backend_pid,segment_id)
 VALUES(t,who,operation_name,deadline,session_user,pg_backend_pid(),seg)
 RETURNING request_id INTO token;
 PERFORM set_config('app.temp_privilege_until',deadline::text,false);
 PERFORM set_config('app.jit_id',token::text,false);
 RETURN deadline;
END $$;


ALTER FUNCTION app.request_temp_privilege(operation_name text, duration_min integer) OWNER TO lab3_ctx_owner;

--
-- Name: set_session_ctx(bigint, bigint); Type: FUNCTION; Schema: app; Owner: lab3_ctx_owner
--

CREATE FUNCTION app.set_session_ctx(p_segment_id bigint, p_actor_id bigint) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    v_role name := COALESCE(NULLIF(current_setting('role', true), 'none'),
                            session_user::text)::name;
BEGIN
    IF p_segment_id IS NULL OR p_segment_id <= 0
       OR p_actor_id IS NULL OR p_actor_id <= 0 THEN
        RAISE EXCEPTION 'Идентификаторы сегмента и субъекта должны быть положительными'
            USING ERRCODE = '22023';
    END IF;
    IF NOT EXISTS (
        SELECT FROM ref.role_segment AS rs
        WHERE rs.role_name = v_role AND rs.segment_id = p_segment_id
          AND rs.actor_id = p_actor_id
    ) THEN
        RAISE EXCEPTION 'Роль % не может установить контекст (сегмент %, субъект %)',
            v_role, p_segment_id, p_actor_id USING ERRCODE = '42501';
    END IF;
    PERFORM set_config('app.segment_id', p_segment_id::text, true);
    PERFORM set_config('app.actor_id', p_actor_id::text, true);
END
$$;


ALTER FUNCTION app.set_session_ctx(p_segment_id bigint, p_actor_id bigint) OWNER TO lab3_ctx_owner;

--
-- Name: update_student_status(bigint, character varying); Type: FUNCTION; Schema: app; Owner: lab2_function_owner
--

CREATE FUNCTION app.update_student_status(p_student_id bigint, p_new_status character varying) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    v_old_status varchar(30);
    v_success boolean := false;
    v_message text;
BEGIN
    BEGIN
        IF p_student_id IS NULL OR p_student_id <= 0 THEN
            RAISE EXCEPTION 'Некорректный идентификатор студента';
        END IF;

        IF p_new_status IS NULL OR p_new_status NOT IN
            ('ACTIVE', 'ACADEMIC_LEAVE', 'GRADUATED', 'EXPELLED') THEN
            RAISE EXCEPTION 'Недопустимый статус студента';
        END IF;

        SELECT s.status INTO v_old_status
        FROM app.student AS s
        WHERE s.student_id = p_student_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Студент не найден';
        END IF;

        IF NOT (
            (v_old_status = 'ACTIVE'
                AND p_new_status IN
                ('ACADEMIC_LEAVE', 'GRADUATED', 'EXPELLED'))
            OR
            (v_old_status = 'ACADEMIC_LEAVE'
                AND p_new_status IN ('ACTIVE', 'EXPELLED'))
        ) THEN
            RAISE EXCEPTION 'Переход между статусами запрещён';
        END IF;

        UPDATE app.student
        SET status = p_new_status
        WHERE student_id = p_student_id;

        v_success := true;
        v_message := 'Статус студента успешно изменён';

    EXCEPTION
        WHEN raise_exception THEN v_message := SQLERRM;
        WHEN OTHERS THEN v_message := 'Ошибка изменения статуса';
    END;

    INSERT INTO audit.function_calls (
        function_name, caller_role, input_params, success, message
    )
    VALUES (
        'app.update_student_status',
        session_user,
        jsonb_build_object(
            'student_id', p_student_id,
            'new_status', p_new_status
        ),
        v_success, v_message
    );

    RETURN QUERY SELECT v_success, v_message;
END;
$$;


ALTER FUNCTION app.update_student_status(p_student_id bigint, p_new_status character varying) OWNER TO lab2_function_owner;

--
-- Name: validate_grade_scale(); Type: FUNCTION; Schema: app; Owner: lab2_function_owner
--

CREATE FUNCTION app.validate_grade_scale() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    v_scale text;
BEGIN
    SELECT a.grading_scale INTO v_scale
    FROM ref.assessment_type AS a
    WHERE a.assessment_type_id = NEW.assessment_type_id;

    IF NOT FOUND THEN
        -- Существующие FK и NOT NULL проверяют сам идентификатор типа.
        RETURN NEW;
    END IF;

    IF (
        (v_scale = 'FIVE_POINT' AND NEW.numeric_value IN (2,3,4,5) AND NEW.text_value IS NULL)
        OR (v_scale = 'PERCENT' AND NEW.numeric_value BETWEEN 0 AND 100 AND NEW.text_value IS NULL)
        OR (v_scale = 'PASS_FAIL' AND NEW.numeric_value IS NULL
            AND NEW.text_value IN ('Зачтено','Не зачтено'))
    ) IS NOT TRUE THEN
        RAISE EXCEPTION 'Оценка не соответствует шкале %', v_scale
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION app.validate_grade_scale() OWNER TO lab2_function_owner;

--
-- Name: backup_audit_logs(integer); Type: FUNCTION; Schema: audit; Owner: audit_owner
--

CREATE FUNCTION audit.backup_audit_logs(days_interval integer) RETURNS bigint
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    moved bigint;
BEGIN
    IF days_interval IS NULL OR days_interval < 1 THEN
        RAISE EXCEPTION 'Срок хранения должен быть положительным числом дней'
            USING ERRCODE = '22023';
    END IF;
    WITH removed AS (
        DELETE FROM audit.row_change_log
        WHERE changed_at < statement_timestamp() - make_interval(days => days_interval)
        RETURNING log_id, changed_at, login_role, session_role, schema_name,
                  table_name, operation, row_id, segment_id, old_data,
                  new_data, changed_fields
    )
    INSERT INTO audit.row_change_log_archive
        (log_id, changed_at, login_role, session_role, schema_name,
         table_name, operation, row_id, segment_id, old_data, new_data, changed_fields)
    SELECT log_id, changed_at, login_role, session_role, schema_name,
           table_name, operation, row_id, segment_id, old_data, new_data, changed_fields
    FROM removed;
    GET DIAGNOSTICS moved = ROW_COUNT;
    RETURN moved;
END
$$;


ALTER FUNCTION audit.backup_audit_logs(days_interval integer) OWNER TO audit_owner;

--
-- Name: FUNCTION backup_audit_logs(days_interval integer); Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON FUNCTION audit.backup_audit_logs(days_interval integer) IS 'Атомарный перенос журнала по сроку хранения';


--
-- Name: log_grade_change(); Type: FUNCTION; Schema: audit; Owner: audit_owner
--

CREATE FUNCTION audit.log_grade_change() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'audit', 'pg_temp'
    AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF OLD.numeric_value IS NOT DISTINCT FROM NEW.numeric_value
           AND OLD.text_value IS NOT DISTINCT FROM NEW.text_value THEN
            RETURN NEW;
        END IF;
    END IF;
    INSERT INTO audit.grade_change_log(grade_id, operation, changed_by, changed_at)
    VALUES (CASE WHEN TG_OP = 'DELETE' THEN OLD.grade_id ELSE NEW.grade_id END,
            TG_OP, session_user, clock_timestamp());
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION audit.log_grade_change() OWNER TO audit_owner;

--
-- Name: FUNCTION log_grade_change(); Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON FUNCTION audit.log_grade_change() IS 'Регистрирует добавление, изменение и удаление оценок студентов';


--
-- Name: log_login_event(); Type: FUNCTION; Schema: audit; Owner: audit_owner
--

CREATE FUNCTION audit.log_login_event() RETURNS event_trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'audit', 'pg_temp'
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


ALTER FUNCTION audit.log_login_event() OWNER TO audit_owner;

--
-- Name: FUNCTION log_login_event(); Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON FUNCTION audit.log_login_event() IS 'Автоматически регистрирует подключение пользователя к базе данных';


--
-- Name: log_row_change(); Type: FUNCTION; Schema: audit; Owner: lab4_audit_writer
--

CREATE FUNCTION audit.log_row_change() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
    id_key text;
    safe_keys text[];
    old_row jsonb := to_jsonb(OLD);
    new_row jsonb;
    old_snapshot jsonb;
    new_snapshot jsonb;
    changed text[] := ARRAY[]::text[];
BEGIN
    IF TG_TABLE_SCHEMA <> 'app' OR TG_OP NOT IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'Unexpected audit trigger context';
    END IF;
    CASE TG_TABLE_NAME
        WHEN 'student' THEN
            id_key := 'student_id';
            safe_keys := ARRAY[id_key, 'segment_id', 'group_id'];
        WHEN 'personal_file' THEN
            id_key := 'personal_file_id';
            safe_keys := ARRAY[id_key, 'segment_id', 'created_at'];
        WHEN 'grade' THEN
            id_key := 'grade_id';
            safe_keys := ARRAY[id_key, 'segment_id', 'enrollment_id',
                               'assessment_type_id', 'graded_at'];
        ELSE RAISE EXCEPTION 'Unexpected audited table: %', TG_TABLE_NAME;
    END CASE;

    -- Только поля из разрешённого списка попадают в снимок.
    SELECT jsonb_object_agg(k, old_row -> k) INTO old_snapshot
    FROM unnest(safe_keys) AS allowed(k);
    IF TG_OP = 'UPDATE' THEN
        new_row := to_jsonb(NEW);
        SELECT jsonb_object_agg(k, new_row -> k) INTO new_snapshot
        FROM unnest(safe_keys) AS allowed(k);
        SELECT ARRAY(SELECT k FROM jsonb_object_keys(old_row) AS fields(k)
                     WHERE (old_row -> k) IS DISTINCT FROM (new_row -> k)
                     ORDER BY k) INTO changed;
    END IF;

    -- SECURITY DEFINER меняет current_user. SET ROLE остаётся свойством сессии.
    INSERT INTO audit.row_change_log
        (login_role, session_role, schema_name, table_name, operation,
         row_id, segment_id, old_data, new_data, changed_fields)
    VALUES (session_user,
            COALESCE(NULLIF(current_setting('role'), 'none'), session_user::text)::name,
            TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP, (old_row ->> id_key)::bigint,
            (old_row ->> 'segment_id')::bigint, old_snapshot, new_snapshot, changed);
    RETURN NULL;
END
$$;


ALTER FUNCTION audit.log_row_change() OWNER TO lab4_audit_writer;

--
-- Name: FUNCTION log_row_change(); Type: COMMENT; Schema: audit; Owner: lab4_audit_writer
--

COMMENT ON FUNCTION audit.log_row_change() IS 'Построчный аудит с разрешённым списком полей';


--
-- Name: lab2_validate_grade(); Type: FUNCTION; Schema: stg; Owner: postgres
--

CREATE FUNCTION stg.lab2_validate_grade() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
BEGIN
    IF NOT (
        (NEW.numeric_value IS NOT NULL
         AND NEW.text_value IS NULL
         AND NEW.numeric_value BETWEEN 0 AND 100)
        OR
        (NEW.numeric_value IS NULL
         AND NEW.text_value IS NOT NULL
         AND btrim(NEW.text_value) <> '')
    ) THEN
        RAISE EXCEPTION 'Некорректное значение оценки'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION stg.lab2_validate_grade() OWNER TO postgres;

SET LOCAL default_tablespace = '';

SET LOCAL default_table_access_method = heap;

--
-- Name: course_offering; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.course_offering (
    offering_id bigint NOT NULL,
    discipline_id bigint NOT NULL,
    teacher_id bigint NOT NULL,
    group_id bigint NOT NULL,
    semester smallint NOT NULL,
    academic_year_start smallint NOT NULL,
    segment_id bigint NOT NULL,
    CONSTRAINT ck_course_offering_academic_year CHECK (((academic_year_start >= 2000) AND (academic_year_start <= 2100))),
    CONSTRAINT ck_course_offering_semester CHECK (((semester >= 1) AND (semester <= 12)))
);

ALTER TABLE ONLY app.course_offering FORCE ROW LEVEL SECURITY;


ALTER TABLE app.course_offering OWNER TO app_owner;

--
-- Name: TABLE course_offering; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.course_offering IS 'Проведение дисциплины для конкретной группы преподавателем в определённом семестре';


--
-- Name: COLUMN course_offering.offering_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.course_offering.offering_id IS 'Уникальный идентификатор проведения дисциплины';


--
-- Name: COLUMN course_offering.discipline_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.course_offering.discipline_id IS 'Идентификатор дисциплины';


--
-- Name: COLUMN course_offering.teacher_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.course_offering.teacher_id IS 'Идентификатор преподавателя';


--
-- Name: COLUMN course_offering.group_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.course_offering.group_id IS 'Идентификатор учебной группы';


--
-- Name: COLUMN course_offering.semester; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.course_offering.semester IS 'Номер семестра';


--
-- Name: COLUMN course_offering.academic_year_start; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.course_offering.academic_year_start IS 'Год начала учебного года';


--
-- Name: course_offering_offering_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.course_offering ALTER COLUMN offering_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.course_offering_offering_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: department; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.department (
    department_id bigint NOT NULL,
    institution_id bigint NOT NULL,
    name character varying(255) NOT NULL,
    code character varying(30) NOT NULL,
    email character varying(254),
    segment_id bigint NOT NULL,
    CONSTRAINT ck_seg_department CHECK ((segment_id = department_id))
);

ALTER TABLE ONLY app.department FORCE ROW LEVEL SECURITY;


ALTER TABLE app.department OWNER TO app_owner;

--
-- Name: TABLE department; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.department IS 'Подразделения образовательных учреждений';


--
-- Name: COLUMN department.department_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.department.department_id IS 'Уникальный идентификатор подразделения';


--
-- Name: COLUMN department.institution_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.department.institution_id IS 'Идентификатор образовательного учреждения';


--
-- Name: COLUMN department.name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.department.name IS 'Наименование подразделения';


--
-- Name: COLUMN department.code; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.department.code IS 'Код подразделения внутри образовательного учреждения';


--
-- Name: COLUMN department.email; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.department.email IS 'Контактный адрес электронной почты подразделения';


--
-- Name: department_department_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.department ALTER COLUMN department_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.department_department_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: discipline; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.discipline (
    discipline_id bigint NOT NULL,
    code character varying(30) NOT NULL,
    name character varying(255) NOT NULL,
    hours_total integer NOT NULL,
    credits numeric(4,1),
    CONSTRAINT ck_discipline_credits CHECK (((credits IS NULL) OR (credits > (0)::numeric))),
    CONSTRAINT ck_discipline_hours_total CHECK ((hours_total > 0))
);


ALTER TABLE app.discipline OWNER TO app_owner;

--
-- Name: TABLE discipline; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.discipline IS 'Учебные дисциплины';


--
-- Name: COLUMN discipline.discipline_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.discipline.discipline_id IS 'Уникальный идентификатор дисциплины';


--
-- Name: COLUMN discipline.code; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.discipline.code IS 'Уникальный код дисциплины';


--
-- Name: COLUMN discipline.name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.discipline.name IS 'Наименование дисциплины';


--
-- Name: COLUMN discipline.hours_total; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.discipline.hours_total IS 'Общее количество академических часов';


--
-- Name: COLUMN discipline.credits; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.discipline.credits IS 'Количество зачётных единиц';


--
-- Name: discipline_discipline_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.discipline ALTER COLUMN discipline_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.discipline_discipline_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: educational_institution; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.educational_institution (
    institution_id bigint NOT NULL,
    name character varying(255) NOT NULL,
    short_name character varying(100),
    address text NOT NULL,
    email character varying(254),
    phone character varying(32)
);


ALTER TABLE app.educational_institution OWNER TO app_owner;

--
-- Name: TABLE educational_institution; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.educational_institution IS 'Образовательные учреждения';


--
-- Name: COLUMN educational_institution.institution_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.educational_institution.institution_id IS 'Уникальный идентификатор образовательного учреждения';


--
-- Name: COLUMN educational_institution.name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.educational_institution.name IS 'Полное наименование образовательного учреждения';


--
-- Name: COLUMN educational_institution.short_name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.educational_institution.short_name IS 'Сокращённое наименование образовательного учреждения';


--
-- Name: COLUMN educational_institution.address; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.educational_institution.address IS 'Почтовый адрес образовательного учреждения';


--
-- Name: COLUMN educational_institution.email; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.educational_institution.email IS 'Контактный адрес электронной почты образовательного учреждения';


--
-- Name: COLUMN educational_institution.phone; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.educational_institution.phone IS 'Контактный телефон образовательного учреждения';


--
-- Name: educational_institution_institution_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.educational_institution ALTER COLUMN institution_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.educational_institution_institution_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: enrollment; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.enrollment (
    enrollment_id bigint NOT NULL,
    student_id bigint NOT NULL,
    offering_id bigint NOT NULL,
    enrolled_at date DEFAULT CURRENT_DATE NOT NULL,
    segment_id bigint NOT NULL
);

ALTER TABLE ONLY app.enrollment FORCE ROW LEVEL SECURITY;


ALTER TABLE app.enrollment OWNER TO app_owner;

--
-- Name: TABLE enrollment; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.enrollment IS 'Запись студентов на конкретные проведения дисциплин';


--
-- Name: COLUMN enrollment.enrollment_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.enrollment.enrollment_id IS 'Уникальный идентификатор записи на дисциплину';


--
-- Name: COLUMN enrollment.student_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.enrollment.student_id IS 'Идентификатор студента';


--
-- Name: COLUMN enrollment.offering_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.enrollment.offering_id IS 'Идентификатор проведения дисциплины';


--
-- Name: COLUMN enrollment.enrolled_at; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.enrollment.enrolled_at IS 'Дата записи студента на дисциплину';


--
-- Name: enrollment_enrollment_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.enrollment ALTER COLUMN enrollment_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.enrollment_enrollment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: grade; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.grade (
    grade_id bigint NOT NULL,
    enrollment_id bigint NOT NULL,
    assessment_type_id smallint NOT NULL,
    numeric_value numeric(5,2),
    text_value character varying(50),
    graded_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    comment text,
    segment_id bigint NOT NULL,
    CONSTRAINT ck_grade_exactly_one_value CHECK ((((numeric_value IS NOT NULL) AND (text_value IS NULL)) OR ((numeric_value IS NULL) AND (text_value IS NOT NULL)))),
    CONSTRAINT ck_grade_numeric_value CHECK (((numeric_value IS NULL) OR ((numeric_value >= (0)::numeric) AND (numeric_value <= (100)::numeric))))
);

ALTER TABLE ONLY app.grade FORCE ROW LEVEL SECURITY;


ALTER TABLE app.grade OWNER TO app_owner;

--
-- Name: TABLE grade; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.grade IS 'Оценки студентов по видам контроля';


--
-- Name: COLUMN grade.grade_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.grade_id IS 'Уникальный идентификатор оценки';


--
-- Name: COLUMN grade.enrollment_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.enrollment_id IS 'Идентификатор записи студента на проведение дисциплины';


--
-- Name: COLUMN grade.assessment_type_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.assessment_type_id IS 'Идентификатор вида контроля';


--
-- Name: COLUMN grade.numeric_value; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.numeric_value IS 'Числовое значение оценки';


--
-- Name: COLUMN grade.text_value; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.text_value IS 'Текстовое значение оценки';


--
-- Name: COLUMN grade.graded_at; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.graded_at IS 'Дата и время выставления оценки';


--
-- Name: COLUMN grade.comment; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.grade.comment IS 'Комментарий к оценке';


--
-- Name: grade_grade_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.grade ALTER COLUMN grade_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.grade_grade_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: personal_file; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.personal_file (
    personal_file_id bigint NOT NULL,
    last_name character varying(100) NOT NULL,
    first_name character varying(100) NOT NULL,
    middle_name character varying(100),
    birth_date date NOT NULL,
    passport_series character varying(20),
    passport_number character varying(30),
    registration_address text,
    phone character varying(32),
    email character varying(254),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    segment_id bigint NOT NULL,
    CONSTRAINT ck_personal_file_birth_date CHECK ((birth_date >= '1900-01-01'::date)),
    CONSTRAINT ck_personal_file_passport_pair CHECK ((((passport_series IS NULL) AND (passport_number IS NULL)) OR ((passport_series IS NOT NULL) AND (passport_number IS NOT NULL))))
);

ALTER TABLE ONLY app.personal_file FORCE ROW LEVEL SECURITY;


ALTER TABLE app.personal_file OWNER TO app_owner;

--
-- Name: TABLE personal_file; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.personal_file IS 'Личные дела студентов и преподавателей с персональными данными';


--
-- Name: COLUMN personal_file.personal_file_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.personal_file_id IS 'Уникальный идентификатор личного дела';


--
-- Name: COLUMN personal_file.last_name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.last_name IS 'Фамилия';


--
-- Name: COLUMN personal_file.first_name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.first_name IS 'Имя';


--
-- Name: COLUMN personal_file.middle_name; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.middle_name IS 'Отчество';


--
-- Name: COLUMN personal_file.birth_date; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.birth_date IS 'Дата рождения';


--
-- Name: COLUMN personal_file.passport_series; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.passport_series IS 'Серия документа, удостоверяющего личность';


--
-- Name: COLUMN personal_file.passport_number; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.passport_number IS 'Номер документа, удостоверяющего личность';


--
-- Name: COLUMN personal_file.registration_address; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.registration_address IS 'Адрес регистрации';


--
-- Name: COLUMN personal_file.phone; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.phone IS 'Контактный телефон';


--
-- Name: COLUMN personal_file.email; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.email IS 'Адрес электронной почты';


--
-- Name: COLUMN personal_file.created_at; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.personal_file.created_at IS 'Дата и время создания личного дела';


--
-- Name: personal_file_personal_file_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.personal_file ALTER COLUMN personal_file_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.personal_file_personal_file_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: student; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.student (
    student_id bigint NOT NULL,
    personal_file_id bigint NOT NULL,
    group_id bigint NOT NULL,
    student_card_number character varying(50) NOT NULL,
    admission_date date NOT NULL,
    status character varying(30) NOT NULL,
    segment_id bigint NOT NULL,
    CONSTRAINT ck_student_status CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'ACADEMIC_LEAVE'::character varying, 'GRADUATED'::character varying, 'EXPELLED'::character varying])::text[])))
);

ALTER TABLE ONLY app.student FORCE ROW LEVEL SECURITY;


ALTER TABLE app.student OWNER TO app_owner;

--
-- Name: TABLE student; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.student IS 'Учётные данные студентов';


--
-- Name: COLUMN student.student_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.student.student_id IS 'Уникальный идентификатор студента';


--
-- Name: COLUMN student.personal_file_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.student.personal_file_id IS 'Идентификатор личного дела студента';


--
-- Name: COLUMN student.group_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.student.group_id IS 'Идентификатор учебной группы студента';


--
-- Name: COLUMN student.student_card_number; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.student.student_card_number IS 'Номер студенческого билета';


--
-- Name: COLUMN student.admission_date; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.student.admission_date IS 'Дата поступления';


--
-- Name: COLUMN student.status; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.student.status IS 'Текущий статус студента';


--
-- Name: student_student_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.student ALTER COLUMN student_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.student_student_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: study_group; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.study_group (
    group_id bigint NOT NULL,
    department_id bigint NOT NULL,
    study_form_id smallint NOT NULL,
    group_code character varying(30) NOT NULL,
    admission_year smallint NOT NULL,
    graduation_year smallint,
    segment_id bigint NOT NULL,
    CONSTRAINT ck_seg_study_group CHECK ((segment_id = department_id)),
    CONSTRAINT ck_study_group_admission_year CHECK (((admission_year >= 2000) AND (admission_year <= 2100))),
    CONSTRAINT ck_study_group_graduation_year CHECK (((graduation_year IS NULL) OR ((graduation_year >= admission_year) AND (graduation_year <= 2110))))
);

ALTER TABLE ONLY app.study_group FORCE ROW LEVEL SECURITY;


ALTER TABLE app.study_group OWNER TO app_owner;

--
-- Name: TABLE study_group; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.study_group IS 'Учебные группы';


--
-- Name: COLUMN study_group.group_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.study_group.group_id IS 'Уникальный идентификатор учебной группы';


--
-- Name: COLUMN study_group.department_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.study_group.department_id IS 'Идентификатор подразделения, к которому относится группа';


--
-- Name: COLUMN study_group.study_form_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.study_group.study_form_id IS 'Идентификатор формы обучения';


--
-- Name: COLUMN study_group.group_code; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.study_group.group_code IS 'Уникальный код учебной группы';


--
-- Name: COLUMN study_group.admission_year; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.study_group.admission_year IS 'Год набора учебной группы';


--
-- Name: COLUMN study_group.graduation_year; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.study_group.graduation_year IS 'Плановый или фактический год выпуска учебной группы';


--
-- Name: study_group_group_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.study_group ALTER COLUMN group_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.study_group_group_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: teacher; Type: TABLE; Schema: app; Owner: app_owner
--

CREATE TABLE app.teacher (
    teacher_id bigint NOT NULL,
    personal_file_id bigint NOT NULL,
    department_id bigint NOT NULL,
    personnel_number character varying(50) NOT NULL,
    "position" character varying(150) NOT NULL,
    hire_date date NOT NULL,
    segment_id bigint NOT NULL,
    CONSTRAINT ck_seg_teacher CHECK ((segment_id = department_id))
);

ALTER TABLE ONLY app.teacher FORCE ROW LEVEL SECURITY;


ALTER TABLE app.teacher OWNER TO app_owner;

--
-- Name: TABLE teacher; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TABLE app.teacher IS 'Учётные данные преподавателей';


--
-- Name: COLUMN teacher.teacher_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.teacher.teacher_id IS 'Уникальный идентификатор преподавателя';


--
-- Name: COLUMN teacher.personal_file_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.teacher.personal_file_id IS 'Идентификатор личного дела преподавателя';


--
-- Name: COLUMN teacher.department_id; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.teacher.department_id IS 'Идентификатор подразделения преподавателя';


--
-- Name: COLUMN teacher.personnel_number; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.teacher.personnel_number IS 'Табельный номер преподавателя';


--
-- Name: COLUMN teacher."position"; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.teacher."position" IS 'Должность преподавателя';


--
-- Name: COLUMN teacher.hire_date; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON COLUMN app.teacher.hire_date IS 'Дата приёма на работу';


--
-- Name: teacher_teacher_id_seq; Type: SEQUENCE; Schema: app; Owner: app_owner
--

ALTER TABLE app.teacher ALTER COLUMN teacher_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME app.teacher_teacher_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: v_grade_work; Type: VIEW; Schema: app; Owner: lab4_view_owner
--

CREATE VIEW app.v_grade_work WITH (security_barrier='true') AS
 SELECT grade_id,
    enrollment_id,
    assessment_type_id,
    graded_at,
    segment_id
   FROM app.grade
  WHERE (graded_at <= CURRENT_TIMESTAMP)
  WITH CASCADED CHECK OPTION;


ALTER VIEW app.v_grade_work OWNER TO lab4_view_owner;

--
-- Name: VIEW v_grade_work; Type: COMMENT; Schema: app; Owner: lab4_view_owner
--

COMMENT ON VIEW app.v_grade_work IS 'Неконфиденциальные реквизиты оценок;
     запрет даты выставления в будущем';


--
-- Name: v_student_statistics; Type: VIEW; Schema: app; Owner: lab4_view_owner
--

CREATE VIEW app.v_student_statistics WITH (security_barrier='true') AS
 SELECT segment_id,
    count(student_id) AS student_count
   FROM app.student
  GROUP BY segment_id;


ALTER VIEW app.v_student_statistics OWNER TO lab4_view_owner;

--
-- Name: VIEW v_student_statistics; Type: COMMENT; Schema: app; Owner: lab4_view_owner
--

COMMENT ON VIEW app.v_student_statistics IS 'Количество студентов по доступному сегменту';


--
-- Name: function_calls; Type: TABLE; Schema: audit; Owner: audit_owner
--

CREATE TABLE audit.function_calls (
    call_id bigint NOT NULL,
    call_time timestamp with time zone DEFAULT clock_timestamp() NOT NULL,
    function_name text NOT NULL,
    caller_role name NOT NULL,
    input_params jsonb NOT NULL,
    success boolean NOT NULL,
    message text
);


ALTER TABLE audit.function_calls OWNER TO audit_owner;

--
-- Name: TABLE function_calls; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON TABLE audit.function_calls IS 'Журнал вызовов функций SECURITY DEFINER';


--
-- Name: function_calls_call_id_seq; Type: SEQUENCE; Schema: audit; Owner: audit_owner
--

ALTER TABLE audit.function_calls ALTER COLUMN call_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME audit.function_calls_call_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: grade_change_log; Type: TABLE; Schema: audit; Owner: audit_owner
--

CREATE TABLE audit.grade_change_log (
    grade_change_log_id bigint NOT NULL,
    grade_id bigint NOT NULL,
    operation character varying(10) NOT NULL,
    old_numeric_value numeric(5,2),
    new_numeric_value numeric(5,2),
    old_text_value character varying(50),
    new_text_value character varying(50),
    changed_by name NOT NULL,
    changed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT ck_grade_change_log_operation CHECK (((operation)::text = ANY ((ARRAY['INSERT'::character varying, 'UPDATE'::character varying, 'DELETE'::character varying])::text[])))
);


ALTER TABLE audit.grade_change_log OWNER TO audit_owner;

--
-- Name: TABLE grade_change_log; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON TABLE audit.grade_change_log IS 'Журнал изменений оценок студентов';


--
-- Name: COLUMN grade_change_log.grade_change_log_id; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.grade_change_log_id IS 'Уникальный идентификатор записи журнала изменения оценки';


--
-- Name: COLUMN grade_change_log.grade_id; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.grade_id IS 'Идентификатор изменённой оценки';


--
-- Name: COLUMN grade_change_log.operation; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.operation IS 'Тип операции над оценкой';


--
-- Name: COLUMN grade_change_log.old_numeric_value; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.old_numeric_value IS 'Предыдущее числовое значение оценки';


--
-- Name: COLUMN grade_change_log.new_numeric_value; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.new_numeric_value IS 'Новое числовое значение оценки';


--
-- Name: COLUMN grade_change_log.old_text_value; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.old_text_value IS 'Предыдущее текстовое значение оценки';


--
-- Name: COLUMN grade_change_log.new_text_value; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.new_text_value IS 'Новое текстовое значение оценки';


--
-- Name: COLUMN grade_change_log.changed_by; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.changed_by IS 'Пользователь PostgreSQL, выполнивший изменение';


--
-- Name: COLUMN grade_change_log.changed_at; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.grade_change_log.changed_at IS 'Дата и время изменения оценки';


--
-- Name: grade_change_log_grade_change_log_id_seq; Type: SEQUENCE; Schema: audit; Owner: audit_owner
--

ALTER TABLE audit.grade_change_log ALTER COLUMN grade_change_log_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME audit.grade_change_log_grade_change_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: login_log; Type: TABLE; Schema: audit; Owner: audit_owner
--

CREATE TABLE audit.login_log (
    login_log_id bigint NOT NULL,
    login_time timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    username name NOT NULL,
    client_ip inet
);


ALTER TABLE audit.login_log OWNER TO audit_owner;

--
-- Name: TABLE login_log; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON TABLE audit.login_log IS 'Журнал подключений пользователей к базе данных';


--
-- Name: COLUMN login_log.login_log_id; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.login_log.login_log_id IS 'Уникальный идентификатор записи журнала подключений';


--
-- Name: COLUMN login_log.login_time; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.login_log.login_time IS 'Дата и время регистрации подключения';


--
-- Name: COLUMN login_log.username; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.login_log.username IS 'Имя пользователя PostgreSQL, выполнившего подключение';


--
-- Name: COLUMN login_log.client_ip; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.login_log.client_ip IS 'IP-адрес клиента, выполнившего подключение';


--
-- Name: login_log_login_log_id_seq; Type: SEQUENCE; Schema: audit; Owner: audit_owner
--

ALTER TABLE audit.login_log ALTER COLUMN login_log_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME audit.login_log_login_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: row_change_log; Type: TABLE; Schema: audit; Owner: audit_owner
--

CREATE TABLE audit.row_change_log (
    log_id bigint NOT NULL,
    changed_at timestamp with time zone DEFAULT clock_timestamp() NOT NULL,
    login_role name NOT NULL,
    session_role name NOT NULL,
    schema_name name NOT NULL,
    table_name name NOT NULL,
    operation text NOT NULL,
    row_id bigint NOT NULL,
    segment_id bigint NOT NULL,
    old_data jsonb NOT NULL,
    new_data jsonb,
    changed_fields text[] NOT NULL,
    CONSTRAINT row_change_log_check CHECK (((operation = 'DELETE'::text) = (new_data IS NULL))),
    CONSTRAINT row_change_log_operation_check CHECK ((operation = ANY (ARRAY['UPDATE'::text, 'DELETE'::text])))
);


ALTER TABLE audit.row_change_log OWNER TO audit_owner;

--
-- Name: TABLE row_change_log; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON TABLE audit.row_change_log IS 'История UPDATE и DELETE с исключением чувствительных значений';


--
-- Name: COLUMN row_change_log.login_role; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.row_change_log.login_role IS 'Роль, открывшая сессию';


--
-- Name: COLUMN row_change_log.session_role; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.row_change_log.session_role IS 'Роль SET ROLE либо роль входа';


--
-- Name: COLUMN row_change_log.changed_fields; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON COLUMN audit.row_change_log.changed_fields IS 'Имена полей, значения которых изменились';


--
-- Name: row_change_log_archive; Type: TABLE; Schema: audit; Owner: audit_owner
--

CREATE TABLE audit.row_change_log_archive (
    log_id bigint NOT NULL,
    changed_at timestamp with time zone NOT NULL,
    login_role name NOT NULL,
    session_role name NOT NULL,
    schema_name name NOT NULL,
    table_name name NOT NULL,
    operation text NOT NULL,
    row_id bigint NOT NULL,
    segment_id bigint NOT NULL,
    old_data jsonb NOT NULL,
    new_data jsonb,
    changed_fields text[] NOT NULL,
    archived_at timestamp with time zone DEFAULT clock_timestamp() NOT NULL,
    CONSTRAINT row_change_log_check CHECK (((operation = 'DELETE'::text) = (new_data IS NULL))),
    CONSTRAINT row_change_log_operation_check CHECK ((operation = ANY (ARRAY['UPDATE'::text, 'DELETE'::text])))
);


ALTER TABLE audit.row_change_log_archive OWNER TO audit_owner;

--
-- Name: TABLE row_change_log_archive; Type: COMMENT; Schema: audit; Owner: audit_owner
--

COMMENT ON TABLE audit.row_change_log_archive IS 'Архив записей построчного аудита';


--
-- Name: row_change_log_log_id_seq; Type: SEQUENCE; Schema: audit; Owner: audit_owner
--

ALTER TABLE audit.row_change_log ALTER COLUMN log_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME audit.row_change_log_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: temp_access_log; Type: TABLE; Schema: audit; Owner: postgres
--

CREATE TABLE audit.temp_access_log (
    request_time timestamp with time zone NOT NULL,
    caller_role name NOT NULL,
    operation text NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    login_role name NOT NULL,
    backend_pid integer NOT NULL,
    segment_id bigint NOT NULL,
    request_id uuid DEFAULT gen_random_uuid() NOT NULL,
    CONSTRAINT temp_access_log_check CHECK ((expires_at > request_time)),
    CONSTRAINT temp_access_log_operation_check CHECK ((operation = 'delete_grade'::text))
);


ALTER TABLE audit.temp_access_log OWNER TO postgres;

--
-- Name: assessment_type; Type: TABLE; Schema: ref; Owner: app_owner
--

CREATE TABLE ref.assessment_type (
    assessment_type_id smallint NOT NULL,
    code character varying(30) NOT NULL,
    name character varying(100) NOT NULL,
    grading_scale character varying(20) NOT NULL,
    CONSTRAINT ck_assessment_type_grading_scale CHECK (((grading_scale)::text = ANY ((ARRAY['FIVE_POINT'::character varying, 'PASS_FAIL'::character varying, 'PERCENT'::character varying])::text[])))
);


ALTER TABLE ref.assessment_type OWNER TO app_owner;

--
-- Name: TABLE assessment_type; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON TABLE ref.assessment_type IS 'Справочник видов контроля и используемых шкал оценивания';


--
-- Name: COLUMN assessment_type.assessment_type_id; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.assessment_type.assessment_type_id IS 'Уникальный идентификатор вида контроля';


--
-- Name: COLUMN assessment_type.code; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.assessment_type.code IS 'Код вида контроля';


--
-- Name: COLUMN assessment_type.name; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.assessment_type.name IS 'Наименование вида контроля';


--
-- Name: COLUMN assessment_type.grading_scale; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.assessment_type.grading_scale IS 'Код шкалы оценивания';


--
-- Name: assessment_type_assessment_type_id_seq; Type: SEQUENCE; Schema: ref; Owner: app_owner
--

ALTER TABLE ref.assessment_type ALTER COLUMN assessment_type_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME ref.assessment_type_assessment_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: role_segment; Type: TABLE; Schema: ref; Owner: postgres
--

CREATE TABLE ref.role_segment (
    role_name name NOT NULL,
    segment_id bigint NOT NULL,
    actor_id bigint NOT NULL,
    CONSTRAINT role_segment_actor_id_check CHECK ((actor_id > 0))
);


ALTER TABLE ref.role_segment OWNER TO postgres;

--
-- Name: segment; Type: TABLE; Schema: ref; Owner: postgres
--

CREATE TABLE ref.segment (
    segment_id bigint NOT NULL,
    code character varying(30) NOT NULL,
    name character varying(255) NOT NULL
);


ALTER TABLE ref.segment OWNER TO postgres;

--
-- Name: study_form; Type: TABLE; Schema: ref; Owner: app_owner
--

CREATE TABLE ref.study_form (
    study_form_id smallint NOT NULL,
    code character varying(20) NOT NULL,
    name character varying(100) NOT NULL,
    description text
);


ALTER TABLE ref.study_form OWNER TO app_owner;

--
-- Name: TABLE study_form; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON TABLE ref.study_form IS 'Справочник форм обучения';


--
-- Name: COLUMN study_form.study_form_id; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.study_form.study_form_id IS 'Уникальный идентификатор формы обучения';


--
-- Name: COLUMN study_form.code; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.study_form.code IS 'Код формы обучения';


--
-- Name: COLUMN study_form.name; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.study_form.name IS 'Наименование формы обучения';


--
-- Name: COLUMN study_form.description; Type: COMMENT; Schema: ref; Owner: app_owner
--

COMMENT ON COLUMN ref.study_form.description IS 'Описание формы обучения';


--
-- Name: study_form_study_form_id_seq; Type: SEQUENCE; Schema: ref; Owner: app_owner
--

ALTER TABLE ref.study_form ALTER COLUMN study_form_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME ref.study_form_study_form_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: lab2_grade_check; Type: TABLE; Schema: stg; Owner: postgres
--

CREATE TABLE stg.lab2_grade_check (
    grade_id bigint NOT NULL,
    numeric_value numeric(5,2),
    text_value character varying(50),
    CONSTRAINT ck_lab2_grade_value CHECK ((((numeric_value IS NOT NULL) AND (text_value IS NULL) AND ((numeric_value >= (0)::numeric) AND (numeric_value <= (100)::numeric))) OR ((numeric_value IS NULL) AND (text_value IS NOT NULL) AND (btrim((text_value)::text) <> ''::text))))
);


ALTER TABLE stg.lab2_grade_check OWNER TO postgres;

--
-- Name: lab2_grade_check_grade_id_seq; Type: SEQUENCE; Schema: stg; Owner: postgres
--

ALTER TABLE stg.lab2_grade_check ALTER COLUMN grade_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME stg.lab2_grade_check_grade_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: lab2_grade_trigger; Type: TABLE; Schema: stg; Owner: postgres
--

CREATE TABLE stg.lab2_grade_trigger (
    grade_id bigint NOT NULL,
    numeric_value numeric(5,2),
    text_value character varying(50)
);


ALTER TABLE stg.lab2_grade_trigger OWNER TO postgres;

--
-- Name: lab2_grade_trigger_grade_id_seq; Type: SEQUENCE; Schema: stg; Owner: postgres
--

ALTER TABLE stg.lab2_grade_trigger ALTER COLUMN grade_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME stg.lab2_grade_trigger_grade_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: student_import; Type: TABLE; Schema: stg; Owner: dml_admin
--

CREATE TABLE stg.student_import (
    import_id bigint NOT NULL,
    external_student_id character varying(100),
    full_name character varying(300) NOT NULL,
    group_code character varying(30) NOT NULL,
    email character varying(254),
    source_file character varying(255),
    loaded_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    processed boolean DEFAULT false NOT NULL
);


ALTER TABLE stg.student_import OWNER TO dml_admin;

--
-- Name: TABLE student_import; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON TABLE stg.student_import IS 'Промежуточная таблица для импорта данных студентов';


--
-- Name: COLUMN student_import.import_id; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.import_id IS 'Уникальный идентификатор импортированной записи';


--
-- Name: COLUMN student_import.external_student_id; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.external_student_id IS 'Идентификатор студента во внешней системе';


--
-- Name: COLUMN student_import.full_name; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.full_name IS 'ФИО студента в исходном виде';


--
-- Name: COLUMN student_import.group_code; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.group_code IS 'Код учебной группы из импортируемых данных';


--
-- Name: COLUMN student_import.email; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.email IS 'Адрес электронной почты из импортируемых данных';


--
-- Name: COLUMN student_import.source_file; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.source_file IS 'Наименование файла или источника импорта';


--
-- Name: COLUMN student_import.loaded_at; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.loaded_at IS 'Дата и время загрузки записи в промежуточную таблицу';


--
-- Name: COLUMN student_import.processed; Type: COMMENT; Schema: stg; Owner: dml_admin
--

COMMENT ON COLUMN stg.student_import.processed IS 'Признак обработки импортированной записи';


--
-- Name: student_import_import_id_seq; Type: SEQUENCE; Schema: stg; Owner: dml_admin
--

ALTER TABLE stg.student_import ALTER COLUMN import_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME stg.student_import_import_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Data for Name: course_offering; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (1, 1, 1, 1, 1, 2026, 1);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (2, 4, 2, 2, 1, 2026, 2);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (3, 3, 3, 3, 1, 2026, 3);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (4, 2, 4, 4, 1, 2026, 4);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (5, 10, 5, 5, 1, 2026, 5);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (6, 5, 6, 6, 1, 2026, 6);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (7, 7, 7, 7, 1, 2026, 7);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (8, 9, 8, 8, 1, 2026, 8);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (9, 6, 9, 9, 1, 2026, 9);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (10, 8, 10, 10, 1, 2026, 10);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (16, 1, 1, 1, 2, 2026, 1);
INSERT INTO app.course_offering OVERRIDING SYSTEM VALUE VALUES (17, 1, 1, 1, 2, 2027, 1);


--
-- Data for Name: department; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (1, 1, 'Кафедра информационной безопасности', 'IB', 'ib@stu.example', 1);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (2, 2, 'Кафедра программного обеспечения', 'SE', 'se@niit.example', 2);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (3, 3, 'Кафедра телекоммуникаций', 'TC', 'tc@sut.example', 3);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (4, 4, 'Кафедра защиты информации', 'IS', 'is@icb.example', 4);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (5, 5, 'Кафедра прикладной информатики', 'AI', 'ai@sapn.example', 5);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (6, 6, 'Кафедра вычислительной техники', 'CE', 'ce@tis.example', 6);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (7, 7, 'Кафедра цифровых технологий', 'DT', 'dt@aict.example', 7);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (8, 8, 'Кафедра инженерных систем', 'ES', 'es@kiu.example', 8);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (9, 9, 'Кафедра информационных систем', 'IT', 'it@ouis.example', 9);
INSERT INTO app.department OVERRIDING SYSTEM VALUE VALUES (10, 10, 'Кафедра управления данными', 'DM', 'dm@siud.example', 10);


--
-- Data for Name: discipline; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (2, 'IS', 'Информационная безопасность', 144, 4.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (3, 'NET', 'Компьютерные сети', 108, 3.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (4, 'PROG', 'Программирование', 180, 5.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (5, 'OS', 'Операционные системы', 144, 4.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (6, 'CRYPTO', 'Криптографические методы защиты информации', 108, 3.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (7, 'WEB', 'Веб-технологии', 108, 3.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (8, 'DATA', 'Управление данными', 144, 4.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (9, 'ALG', 'Алгоритмы и структуры данных', 144, 4.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (10, 'SE', 'Проектирование программных систем', 108, 3.0);
INSERT INTO app.discipline OVERRIDING SYSTEM VALUE VALUES (1, 'DB', 'Базы данных', 144, 4.0);


--
-- Data for Name: educational_institution; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (1, 'Сибирский технический университет', 'СТУ', 'г. Новосибирск, ул. Техническая, д. 1', 'info@stu.example', '+7-383-200-00-01');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (2, 'Новосибирский институт информационных технологий', 'НИИТ', 'г. Новосибирск, ул. Информационная, д. 15', 'info@niit.example', '+7-383-200-00-02');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (3, 'Сибирский университет телекоммуникаций', 'СУТ', 'г. Новосибирск, ул. Связи, д. 8', 'info@sut.example', '+7-383-200-00-03');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (4, 'Институт цифровой безопасности', 'ИЦБ', 'г. Новосибирск, ул. Защиты, д. 12', 'info@icb.example', '+7-383-200-00-04');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (5, 'Сибирская академия прикладных наук', 'САПН', 'г. Новосибирск, пр. Научный, д. 20', 'info@sapn.example', '+7-383-200-00-05');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (6, 'Технологический институт Сибири', 'ТИС', 'г. Томск, ул. Технологическая, д. 5', 'info@tis.example', '+7-382-200-00-06');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (7, 'Алтайский институт цифровых технологий', 'АИЦТ', 'г. Барнаул, ул. Цифровая, д. 11', 'info@aict.example', '+7-385-200-00-07');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (8, 'Кузбасский инженерный университет', 'КИУ', 'г. Кемерово, ул. Инженерная, д. 7', 'info@kiu.example', '+7-384-200-00-08');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (9, 'Омский университет информационных систем', 'ОУИС', 'г. Омск, ул. Системная, д. 16', 'info@ouis.example', '+7-381-200-00-09');
INSERT INTO app.educational_institution OVERRIDING SYSTEM VALUE VALUES (10, 'Сибирский институт управления данными', 'СИУД', 'г. Красноярск, ул. Данных, д. 21', 'info@siud.example', '+7-391-200-00-10');


--
-- Data for Name: enrollment; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (1, 1, 1, '2026-09-01', 1);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (2, 2, 2, '2026-09-01', 2);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (3, 3, 3, '2026-09-01', 3);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (4, 4, 4, '2026-09-01', 4);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (5, 5, 5, '2026-09-01', 5);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (6, 6, 6, '2026-09-01', 6);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (7, 7, 7, '2026-09-01', 7);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (8, 8, 8, '2026-09-01', 8);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (9, 9, 9, '2026-09-01', 9);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (10, 10, 10, '2026-09-01', 10);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (11, 1, 16, '2026-10-24', 1);
INSERT INTO app.enrollment OVERRIDING SYSTEM VALUE VALUES (13, 1, 17, '2026-10-24', 1);


--
-- Data for Name: grade; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (2, 2, 1, 4.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 2);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (3, 3, 3, 87.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 3);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (4, 4, 2, NULL, 'Зачтено', '2026-10-06 13:47:07.318311+07', NULL, 4);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (5, 5, 4, 5.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 5);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (6, 6, 1, 4.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 6);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (7, 7, 2, NULL, 'Зачтено', '2026-10-06 13:47:07.318311+07', NULL, 7);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (8, 8, 3, 91.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 8);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (9, 9, 1, 5.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 9);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (10, 10, 4, 4.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 10);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (1, 1, 1, 5.00, NULL, '2026-10-06 13:47:07.318311+07', NULL, 1);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (11, 13, 3, 87.00, NULL, '2026-10-24 01:25:15.231107+07', NULL, 1);
INSERT INTO app.grade OVERRIDING SYSTEM VALUE VALUES (12, 13, 3, 87.00, NULL, '2026-10-24 01:25:20.030263+07', NULL, 1);


--
-- Data for Name: personal_file; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (1, 'Иванов', 'Алексей', 'Сергеевич', '2008-02-14', 'ST-01', '000001', 'г. Новосибирск, ул. Тестовая, д. 1', '+7-900-100-00-01', 'student01@example.com', '2026-10-06 13:44:02.390841+07', 1);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (7, 'Морозов', 'Илья', 'Денисович', '2007-12-02', 'ST-07', '000007', 'г. Барнаул, ул. Учебная, д. 7', '+7-900-100-00-07', 'student07@example.com', '2026-10-06 13:44:02.390841+07', 7);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (6, 'Волкова', 'Екатерина', 'Романовна', '2008-03-11', 'ST-06', '000006', 'г. Томск, ул. Учебная, д. 6', '+7-900-100-00-06', 'student06@example.com', '2026-10-06 13:44:02.390841+07', 6);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (15, 'Павлов', 'Виктор', 'Ильич', '1975-06-18', 'TC-05', '100005', 'г. Новосибирск, ул. Преподавательская, д. 5', '+7-900-200-00-05', 'teacher05@example.com', '2026-10-06 13:44:02.390841+07', 5);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (16, 'Семёнова', 'Ольга', 'Александровна', '1982-09-09', 'TC-06', '100006', 'г. Томск, ул. Преподавательская, д. 6', '+7-900-200-00-06', 'teacher06@example.com', '2026-10-06 13:44:02.390841+07', 6);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (14, 'Зайцева', 'Елена', 'Сергеевна', '1987-12-04', 'TC-04', '100004', 'г. Новосибирск, ул. Преподавательская, д. 4', '+7-900-200-00-04', 'teacher04@example.com', '2026-10-06 13:44:02.390841+07', 4);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (18, 'Николаева', 'Ирина', 'Викторовна', '1986-05-15', 'TC-08', '100008', 'г. Кемерово, ул. Преподавательская, д. 8', '+7-900-200-00-08', 'teacher08@example.com', '2026-10-06 13:44:02.390841+07', 8);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (9, 'Лебедев', 'Артём', 'Викторович', '2007-10-25', 'ST-09', '000009', 'г. Омск, ул. Учебная, д. 9', '+7-900-100-00-09', 'student09@example.com', '2026-10-06 13:44:02.390841+07', 9);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (11, 'Орлов', 'Сергей', 'Владимирович', '1980-04-12', 'TC-01', '100001', 'г. Новосибирск, ул. Преподавательская, д. 1', '+7-900-200-00-01', 'teacher01@example.com', '2026-10-06 13:44:02.390841+07', 1);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (17, 'Васильев', 'Михаил', 'Николаевич', '1984-02-27', 'TC-07', '100007', 'г. Барнаул, ул. Преподавательская, д. 7', '+7-900-200-00-07', 'teacher07@example.com', '2026-10-06 13:44:02.390841+07', 7);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (2, 'Петрова', 'Мария', 'Андреевна', '2008-05-23', 'ST-02', '000002', 'г. Новосибирск, ул. Тестовая, д. 2', '+7-900-100-00-02', 'student02@example.com', '2026-10-06 13:44:02.390841+07', 2);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (12, 'Фёдорова', 'Наталья', 'Михайловна', '1985-08-21', 'TC-02', '100002', 'г. Новосибирск, ул. Преподавательская, д. 2', '+7-900-200-00-02', 'teacher02@example.com', '2026-10-06 13:44:02.390841+07', 2);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (19, 'Григорьев', 'Александр', 'Романович', '1979-11-29', 'TC-09', '100009', 'г. Омск, ул. Преподавательская, д. 9', '+7-900-200-00-09', 'teacher09@example.com', '2026-10-06 13:44:02.390841+07', 9);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (13, 'Макаров', 'Андрей', 'Петрович', '1978-01-16', 'TC-03', '100003', 'г. Новосибирск, ул. Преподавательская, д. 3', '+7-900-200-00-03', 'teacher03@example.com', '2026-10-06 13:44:02.390841+07', 3);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (3, 'Сидоров', 'Дмитрий', 'Олегович', '2007-11-08', 'ST-03', '000003', 'г. Новосибирск, ул. Тестовая, д. 3', '+7-900-100-00-03', 'student03@example.com', '2026-10-06 13:44:02.390841+07', 3);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (8, 'Соколова', 'Полина', 'Максимовна', '2008-07-19', 'ST-08', '000008', 'г. Кемерово, ул. Учебная, д. 8', '+7-900-100-00-08', 'student08@example.com', '2026-10-06 13:44:02.390841+07', 8);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (5, 'Смирнов', 'Никита', 'Алексеевич', '2007-09-17', 'ST-05', '000005', 'г. Новосибирск, ул. Тестовая, д. 5', '+7-900-100-00-05', 'student05@example.com', '2026-10-06 13:44:02.390841+07', 5);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (20, 'Беляева', 'Татьяна', 'Олеговна', '1983-03-07', 'TC-10', '100010', 'г. Красноярск, ул. Преподавательская, д. 10', '+7-900-200-00-10', 'teacher10@example.com', '2026-10-06 13:44:02.390841+07', 10);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (4, 'Кузнецова', 'Анна', 'Игоревна', '2008-01-30', 'ST-04', '000004', 'г. Новосибирск, ул. Тестовая, д. 4', '+7-900-100-00-04', 'student04@example.com', '2026-10-06 13:44:02.390841+07', 4);
INSERT INTO app.personal_file OVERRIDING SYSTEM VALUE VALUES (10, 'Новикова', 'Софья', 'Павловна', '2008-06-06', 'ST-10', '000010', 'г. Красноярск, ул. Учебная, д. 10', '+7-900-100-00-10', 'student10@example.com', '2026-10-06 13:44:02.390841+07', 10);


--
-- Data for Name: student; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (2, 2, 2, '2026-0002', '2026-09-01', 'ACTIVE', 2);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (3, 3, 3, '2026-0003', '2026-09-01', 'ACTIVE', 3);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (4, 4, 4, '2026-0004', '2026-09-01', 'ACTIVE', 4);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (5, 5, 5, '2026-0005', '2026-09-01', 'ACTIVE', 5);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (6, 6, 6, '2026-0006', '2026-09-01', 'ACTIVE', 6);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (7, 7, 7, '2026-0007', '2026-09-01', 'ACTIVE', 7);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (8, 8, 8, '2026-0008', '2026-09-01', 'ACTIVE', 8);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (9, 9, 9, '2026-0009', '2026-09-01', 'ACTIVE', 9);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (10, 10, 10, '2026-0010', '2026-09-01', 'ACTIVE', 10);
INSERT INTO app.student OVERRIDING SYSTEM VALUE VALUES (1, 1, 1, '2026-0001', '2026-09-01', 'ACADEMIC_LEAVE', 1);


--
-- Data for Name: study_group; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (1, 1, 1, 'ИБ-26-01', 2026, 2030, 1);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (2, 2, 1, 'ПИ-26-01', 2026, 2030, 2);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (3, 3, 1, 'ТК-26-01', 2026, 2030, 3);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (4, 4, 1, 'ЗИ-26-01', 2026, 2030, 4);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (5, 5, 2, 'ПИ-26-02', 2026, 2031, 5);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (6, 6, 1, 'ВТ-26-01', 2026, 2030, 6);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (7, 7, 3, 'ЦТ-26-01', 2026, 2031, 7);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (8, 8, 1, 'ИС-26-01', 2026, 2030, 8);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (9, 9, 2, 'ИТ-26-01', 2026, 2031, 9);
INSERT INTO app.study_group OVERRIDING SYSTEM VALUE VALUES (10, 10, 1, 'УД-26-01', 2026, 2030, 10);


--
-- Data for Name: teacher; Type: TABLE DATA; Schema: app; Owner: app_owner
--

INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (1, 11, 1, 'T-0001', 'Доцент', '2012-09-01', 1);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (2, 12, 2, 'T-0002', 'Старший преподаватель', '2015-09-01', 2);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (3, 13, 3, 'T-0003', 'Профессор', '2008-09-01', 3);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (4, 14, 4, 'T-0004', 'Доцент', '2016-02-01', 4);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (5, 15, 5, 'T-0005', 'Профессор', '2005-09-01', 5);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (6, 16, 6, 'T-0006', 'Доцент', '2013-09-01', 6);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (7, 17, 7, 'T-0007', 'Старший преподаватель', '2017-09-01', 7);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (8, 18, 8, 'T-0008', 'Доцент', '2014-09-01', 8);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (9, 19, 9, 'T-0009', 'Профессор', '2010-09-01', 9);
INSERT INTO app.teacher OVERRIDING SYSTEM VALUE VALUES (10, 20, 10, 'T-0010', 'Доцент', '2011-09-01', 10);


--
-- Data for Name: assessment_type; Type: TABLE DATA; Schema: ref; Owner: app_owner
--

INSERT INTO ref.assessment_type OVERRIDING SYSTEM VALUE VALUES (1, 'EXAM', 'Экзамен', 'FIVE_POINT');
INSERT INTO ref.assessment_type OVERRIDING SYSTEM VALUE VALUES (2, 'CREDIT', 'Зачёт', 'PASS_FAIL');
INSERT INTO ref.assessment_type OVERRIDING SYSTEM VALUE VALUES (3, 'TEST', 'Контрольная работа', 'PERCENT');
INSERT INTO ref.assessment_type OVERRIDING SYSTEM VALUE VALUES (4, 'COURSEWORK', 'Курсовая работа', 'FIVE_POINT');


--
-- Data for Name: role_segment; Type: TABLE DATA; Schema: ref; Owner: postgres
--

INSERT INTO ref.role_segment VALUES ('lab3_user1', 1, 1);
INSERT INTO ref.role_segment VALUES ('lab3_user2', 2, 2);
INSERT INTO ref.role_segment VALUES ('lab4_reporter', 1, 3);
INSERT INTO ref.role_segment VALUES ('app_writer', 1, 4);


--
-- Data for Name: segment; Type: TABLE DATA; Schema: ref; Owner: postgres
--

INSERT INTO ref.segment VALUES (1, 'IB', 'Кафедра информационной безопасности');
INSERT INTO ref.segment VALUES (2, 'SE', 'Кафедра программного обеспечения');
INSERT INTO ref.segment VALUES (3, 'TC', 'Кафедра телекоммуникаций');
INSERT INTO ref.segment VALUES (4, 'IS', 'Кафедра защиты информации');
INSERT INTO ref.segment VALUES (5, 'AI', 'Кафедра прикладной информатики');
INSERT INTO ref.segment VALUES (6, 'CE', 'Кафедра вычислительной техники');
INSERT INTO ref.segment VALUES (7, 'DT', 'Кафедра цифровых технологий');
INSERT INTO ref.segment VALUES (8, 'ES', 'Кафедра инженерных систем');
INSERT INTO ref.segment VALUES (9, 'IT', 'Кафедра информационных систем');
INSERT INTO ref.segment VALUES (10, 'DM', 'Кафедра управления данными');


--
-- Data for Name: study_form; Type: TABLE DATA; Schema: ref; Owner: app_owner
--

INSERT INTO ref.study_form OVERRIDING SYSTEM VALUE VALUES (1, 'FULL_TIME', 'Очная', 'Обучение с регулярным посещением занятий в образовательном учреждении');
INSERT INTO ref.study_form OVERRIDING SYSTEM VALUE VALUES (2, 'PART_TIME', 'Очно-заочная', 'Обучение, сочетающее очные занятия и самостоятельную работу');
INSERT INTO ref.study_form OVERRIDING SYSTEM VALUE VALUES (3, 'EXTRAMURAL', 'Заочная', 'Обучение преимущественно в форме самостоятельной работы');


--
-- Data for Name: lab2_grade_check; Type: TABLE DATA; Schema: stg; Owner: postgres
--

INSERT INTO stg.lab2_grade_check OVERRIDING SYSTEM VALUE 
SELECT i, i % 101, NULL FROM generate_series(1,10000) AS g(i);


--
-- Data for Name: lab2_grade_trigger; Type: TABLE DATA; Schema: stg; Owner: postgres
--

INSERT INTO stg.lab2_grade_trigger OVERRIDING SYSTEM VALUE 
SELECT i, i % 101, NULL FROM generate_series(1,10000) AS g(i);


--
-- Data for Name: student_import; Type: TABLE DATA; Schema: stg; Owner: dml_admin
--



--
-- Name: course_offering_offering_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.course_offering_offering_id_seq', 20, true);


--
-- Name: department_department_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.department_department_id_seq', 10, true);


--
-- Name: discipline_discipline_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.discipline_discipline_id_seq', 10, true);


--
-- Name: educational_institution_institution_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.educational_institution_institution_id_seq', 10, true);


--
-- Name: enrollment_enrollment_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.enrollment_enrollment_id_seq', 18, true);


--
-- Name: grade_grade_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.grade_grade_id_seq', 26, true);


--
-- Name: personal_file_personal_file_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.personal_file_personal_file_id_seq', 20, true);


--
-- Name: student_student_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.student_student_id_seq', 10, true);


--
-- Name: study_group_group_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.study_group_group_id_seq', 10, true);


--
-- Name: teacher_teacher_id_seq; Type: SEQUENCE SET; Schema: app; Owner: app_owner
--

SELECT pg_catalog.setval('app.teacher_teacher_id_seq', 10, true);


--
-- Name: assessment_type_assessment_type_id_seq; Type: SEQUENCE SET; Schema: ref; Owner: app_owner
--

SELECT pg_catalog.setval('ref.assessment_type_assessment_type_id_seq', 4, true);


--
-- Name: study_form_study_form_id_seq; Type: SEQUENCE SET; Schema: ref; Owner: app_owner
--

SELECT pg_catalog.setval('ref.study_form_study_form_id_seq', 4, true);


--
-- Name: lab2_grade_check_grade_id_seq; Type: SEQUENCE SET; Schema: stg; Owner: postgres
--

SELECT pg_catalog.setval('stg.lab2_grade_check_grade_id_seq', 10000, true);


--
-- Name: lab2_grade_trigger_grade_id_seq; Type: SEQUENCE SET; Schema: stg; Owner: postgres
--

SELECT pg_catalog.setval('stg.lab2_grade_trigger_grade_id_seq', 10000, true);


--
-- Name: student_import_import_id_seq; Type: SEQUENCE SET; Schema: stg; Owner: dml_admin
--

SELECT pg_catalog.setval('stg.student_import_import_id_seq', 1, false);


--
-- Name: course_offering pk_course_offering; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT pk_course_offering PRIMARY KEY (offering_id);


--
-- Name: department pk_department; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.department
    ADD CONSTRAINT pk_department PRIMARY KEY (department_id);


--
-- Name: discipline pk_discipline; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.discipline
    ADD CONSTRAINT pk_discipline PRIMARY KEY (discipline_id);


--
-- Name: educational_institution pk_educational_institution; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.educational_institution
    ADD CONSTRAINT pk_educational_institution PRIMARY KEY (institution_id);


--
-- Name: enrollment pk_enrollment; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT pk_enrollment PRIMARY KEY (enrollment_id);


--
-- Name: grade pk_grade; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.grade
    ADD CONSTRAINT pk_grade PRIMARY KEY (grade_id);


--
-- Name: personal_file pk_personal_file; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.personal_file
    ADD CONSTRAINT pk_personal_file PRIMARY KEY (personal_file_id);


--
-- Name: student pk_student; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT pk_student PRIMARY KEY (student_id);


--
-- Name: study_group pk_study_group; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.study_group
    ADD CONSTRAINT pk_study_group PRIMARY KEY (group_id);


--
-- Name: teacher pk_teacher; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT pk_teacher PRIMARY KEY (teacher_id);


--
-- Name: course_offering uq_course_offering; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT uq_course_offering UNIQUE (discipline_id, teacher_id, group_id, semester, academic_year_start);


--
-- Name: department uq_department_institution_code; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.department
    ADD CONSTRAINT uq_department_institution_code UNIQUE (institution_id, code);


--
-- Name: department uq_department_institution_name; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.department
    ADD CONSTRAINT uq_department_institution_name UNIQUE (institution_id, name);


--
-- Name: discipline uq_discipline_code; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.discipline
    ADD CONSTRAINT uq_discipline_code UNIQUE (code);


--
-- Name: educational_institution uq_educational_institution_name; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.educational_institution
    ADD CONSTRAINT uq_educational_institution_name UNIQUE (name);


--
-- Name: enrollment uq_enrollment_student_offering; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT uq_enrollment_student_offering UNIQUE (student_id, offering_id);


--
-- Name: personal_file uq_personal_file_passport; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.personal_file
    ADD CONSTRAINT uq_personal_file_passport UNIQUE (passport_series, passport_number);


--
-- Name: student uq_student_card_number; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT uq_student_card_number UNIQUE (student_card_number);


--
-- Name: student uq_student_personal_file; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT uq_student_personal_file UNIQUE (personal_file_id);


--
-- Name: study_group uq_study_group_code; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.study_group
    ADD CONSTRAINT uq_study_group_code UNIQUE (group_code);


--
-- Name: teacher uq_teacher_personal_file; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT uq_teacher_personal_file UNIQUE (personal_file_id);


--
-- Name: teacher uq_teacher_personnel_number; Type: CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT uq_teacher_personnel_number UNIQUE (personnel_number);


--
-- Name: function_calls function_calls_pkey; Type: CONSTRAINT; Schema: audit; Owner: audit_owner
--

ALTER TABLE ONLY audit.function_calls
    ADD CONSTRAINT function_calls_pkey PRIMARY KEY (call_id);


--
-- Name: grade_change_log pk_grade_change_log; Type: CONSTRAINT; Schema: audit; Owner: audit_owner
--

ALTER TABLE ONLY audit.grade_change_log
    ADD CONSTRAINT pk_grade_change_log PRIMARY KEY (grade_change_log_id);


--
-- Name: login_log pk_login_log; Type: CONSTRAINT; Schema: audit; Owner: audit_owner
--

ALTER TABLE ONLY audit.login_log
    ADD CONSTRAINT pk_login_log PRIMARY KEY (login_log_id);


--
-- Name: row_change_log_archive row_change_log_archive_pkey; Type: CONSTRAINT; Schema: audit; Owner: audit_owner
--

ALTER TABLE ONLY audit.row_change_log_archive
    ADD CONSTRAINT row_change_log_archive_pkey PRIMARY KEY (log_id);


--
-- Name: row_change_log row_change_log_pkey; Type: CONSTRAINT; Schema: audit; Owner: audit_owner
--

ALTER TABLE ONLY audit.row_change_log
    ADD CONSTRAINT row_change_log_pkey PRIMARY KEY (log_id);


--
-- Name: temp_access_log temp_access_log_pkey; Type: CONSTRAINT; Schema: audit; Owner: postgres
--

ALTER TABLE ONLY audit.temp_access_log
    ADD CONSTRAINT temp_access_log_pkey PRIMARY KEY (request_id);


--
-- Name: assessment_type pk_assessment_type; Type: CONSTRAINT; Schema: ref; Owner: app_owner
--

ALTER TABLE ONLY ref.assessment_type
    ADD CONSTRAINT pk_assessment_type PRIMARY KEY (assessment_type_id);


--
-- Name: study_form pk_study_form; Type: CONSTRAINT; Schema: ref; Owner: app_owner
--

ALTER TABLE ONLY ref.study_form
    ADD CONSTRAINT pk_study_form PRIMARY KEY (study_form_id);


--
-- Name: role_segment role_segment_actor_id_key; Type: CONSTRAINT; Schema: ref; Owner: postgres
--

ALTER TABLE ONLY ref.role_segment
    ADD CONSTRAINT role_segment_actor_id_key UNIQUE (actor_id);


--
-- Name: role_segment role_segment_pkey; Type: CONSTRAINT; Schema: ref; Owner: postgres
--

ALTER TABLE ONLY ref.role_segment
    ADD CONSTRAINT role_segment_pkey PRIMARY KEY (role_name);


--
-- Name: segment segment_pkey; Type: CONSTRAINT; Schema: ref; Owner: postgres
--

ALTER TABLE ONLY ref.segment
    ADD CONSTRAINT segment_pkey PRIMARY KEY (segment_id);


--
-- Name: assessment_type uq_assessment_type_code; Type: CONSTRAINT; Schema: ref; Owner: app_owner
--

ALTER TABLE ONLY ref.assessment_type
    ADD CONSTRAINT uq_assessment_type_code UNIQUE (code);


--
-- Name: assessment_type uq_assessment_type_name; Type: CONSTRAINT; Schema: ref; Owner: app_owner
--

ALTER TABLE ONLY ref.assessment_type
    ADD CONSTRAINT uq_assessment_type_name UNIQUE (name);


--
-- Name: study_form uq_study_form_code; Type: CONSTRAINT; Schema: ref; Owner: app_owner
--

ALTER TABLE ONLY ref.study_form
    ADD CONSTRAINT uq_study_form_code UNIQUE (code);


--
-- Name: study_form uq_study_form_name; Type: CONSTRAINT; Schema: ref; Owner: app_owner
--

ALTER TABLE ONLY ref.study_form
    ADD CONSTRAINT uq_study_form_name UNIQUE (name);


--
-- Name: lab2_grade_check lab2_grade_check_pkey; Type: CONSTRAINT; Schema: stg; Owner: postgres
--

ALTER TABLE ONLY stg.lab2_grade_check
    ADD CONSTRAINT lab2_grade_check_pkey PRIMARY KEY (grade_id);


--
-- Name: lab2_grade_trigger lab2_grade_trigger_pkey; Type: CONSTRAINT; Schema: stg; Owner: postgres
--

ALTER TABLE ONLY stg.lab2_grade_trigger
    ADD CONSTRAINT lab2_grade_trigger_pkey PRIMARY KEY (grade_id);


--
-- Name: student_import pk_student_import; Type: CONSTRAINT; Schema: stg; Owner: dml_admin
--

ALTER TABLE ONLY stg.student_import
    ADD CONSTRAINT pk_student_import PRIMARY KEY (import_id);


--
-- Name: idx_course_offering_group_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_course_offering_group_id ON app.course_offering USING btree (group_id);


--
-- Name: idx_course_offering_teacher_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_course_offering_teacher_id ON app.course_offering USING btree (teacher_id);


--
-- Name: idx_enrollment_offering_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_enrollment_offering_id ON app.enrollment USING btree (offering_id);


--
-- Name: idx_grade_assessment_type_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_grade_assessment_type_id ON app.grade USING btree (assessment_type_id);


--
-- Name: idx_grade_enrollment_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_grade_enrollment_id ON app.grade USING btree (enrollment_id);


--
-- Name: idx_personal_file_full_name; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_personal_file_full_name ON app.personal_file USING btree (last_name, first_name, middle_name);


--
-- Name: idx_rls_course_offering; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE UNIQUE INDEX idx_rls_course_offering ON app.course_offering USING btree (segment_id, offering_id);


--
-- Name: idx_rls_department; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE UNIQUE INDEX idx_rls_department ON app.department USING btree (segment_id, department_id);


--
-- Name: idx_rls_enrollment; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE UNIQUE INDEX idx_rls_enrollment ON app.enrollment USING btree (segment_id, enrollment_id);


--
-- Name: idx_rls_grade; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_rls_grade ON app.grade USING btree (segment_id, grade_id);


--
-- Name: idx_rls_personal_file; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE UNIQUE INDEX idx_rls_personal_file ON app.personal_file USING btree (segment_id, personal_file_id);


--
-- Name: idx_rls_student; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE UNIQUE INDEX idx_rls_student ON app.student USING btree (segment_id, student_id);


--
-- Name: idx_rls_study_group; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE UNIQUE INDEX idx_rls_study_group ON app.study_group USING btree (segment_id, group_id);


--
-- Name: idx_rls_teacher; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_rls_teacher ON app.teacher USING btree (segment_id, teacher_id);


--
-- Name: idx_student_group_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_student_group_id ON app.student USING btree (group_id);


--
-- Name: idx_study_group_department_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_study_group_department_id ON app.study_group USING btree (department_id);


--
-- Name: idx_study_group_study_form_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_study_group_study_form_id ON app.study_group USING btree (study_form_id);


--
-- Name: idx_teacher_department_id; Type: INDEX; Schema: app; Owner: app_owner
--

CREATE INDEX idx_teacher_department_id ON app.teacher USING btree (department_id);


--
-- Name: idx_grade_change_log_changed_at; Type: INDEX; Schema: audit; Owner: audit_owner
--

CREATE INDEX idx_grade_change_log_changed_at ON audit.grade_change_log USING btree (changed_at);


--
-- Name: idx_grade_change_log_grade_id; Type: INDEX; Schema: audit; Owner: audit_owner
--

CREATE INDEX idx_grade_change_log_grade_id ON audit.grade_change_log USING btree (grade_id);


--
-- Name: idx_login_log_login_time; Type: INDEX; Schema: audit; Owner: audit_owner
--

CREATE INDEX idx_login_log_login_time ON audit.login_log USING btree (login_time);


--
-- Name: idx_login_log_username; Type: INDEX; Schema: audit; Owner: audit_owner
--

CREATE INDEX idx_login_log_username ON audit.login_log USING btree (username);


--
-- Name: grade jit_delete_row; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER jit_delete_row BEFORE DELETE ON app.grade FOR EACH ROW EXECUTE FUNCTION app.guard_grade_delete();


--
-- Name: grade jit_delete_stmt; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER jit_delete_stmt BEFORE DELETE ON app.grade FOR EACH STATEMENT EXECUTE FUNCTION app.guard_grade_delete();


--
-- Name: grade trg_grade_change_audit; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER trg_grade_change_audit AFTER INSERT OR DELETE OR UPDATE OF numeric_value, text_value ON app.grade FOR EACH ROW EXECUTE FUNCTION audit.log_grade_change();


--
-- Name: grade trg_grade_validate_scale; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER trg_grade_validate_scale BEFORE INSERT OR UPDATE ON app.grade FOR EACH ROW EXECUTE FUNCTION app.validate_grade_scale();


--
-- Name: grade trg_lab4_grade_history; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER trg_lab4_grade_history AFTER DELETE OR UPDATE ON app.grade FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();


--
-- Name: TRIGGER trg_lab4_grade_history ON grade; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TRIGGER trg_lab4_grade_history ON app.grade IS 'История изменений оценки';


--
-- Name: personal_file trg_lab4_personal_file_history; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER trg_lab4_personal_file_history AFTER DELETE OR UPDATE ON app.personal_file FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();


--
-- Name: TRIGGER trg_lab4_personal_file_history ON personal_file; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TRIGGER trg_lab4_personal_file_history ON app.personal_file IS 'История изменений личного дела';


--
-- Name: student trg_lab4_student_history; Type: TRIGGER; Schema: app; Owner: app_owner
--

CREATE TRIGGER trg_lab4_student_history AFTER DELETE OR UPDATE ON app.student FOR EACH ROW EXECUTE FUNCTION audit.log_row_change();


--
-- Name: TRIGGER trg_lab4_student_history ON student; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON TRIGGER trg_lab4_student_history ON app.student IS 'История изменений студента';


--
-- Name: lab2_grade_trigger trg_lab2_validate_grade; Type: TRIGGER; Schema: stg; Owner: postgres
--

CREATE TRIGGER trg_lab2_validate_grade BEFORE INSERT OR UPDATE ON stg.lab2_grade_trigger FOR EACH ROW EXECUTE FUNCTION stg.lab2_validate_grade();


--
-- Name: course_offering course_offering_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT course_offering_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: department department_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.department
    ADD CONSTRAINT department_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: enrollment enrollment_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT enrollment_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: course_offering fk_course_offering_discipline; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT fk_course_offering_discipline FOREIGN KEY (discipline_id) REFERENCES app.discipline(discipline_id) ON DELETE RESTRICT;


--
-- Name: course_offering fk_course_offering_group; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT fk_course_offering_group FOREIGN KEY (group_id) REFERENCES app.study_group(group_id) ON DELETE RESTRICT;


--
-- Name: course_offering fk_course_offering_teacher; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT fk_course_offering_teacher FOREIGN KEY (teacher_id) REFERENCES app.teacher(teacher_id) ON DELETE RESTRICT;


--
-- Name: department fk_department_institution; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.department
    ADD CONSTRAINT fk_department_institution FOREIGN KEY (institution_id) REFERENCES app.educational_institution(institution_id) ON DELETE RESTRICT;


--
-- Name: enrollment fk_enrollment_offering; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT fk_enrollment_offering FOREIGN KEY (offering_id) REFERENCES app.course_offering(offering_id) ON DELETE RESTRICT;


--
-- Name: enrollment fk_enrollment_student; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT fk_enrollment_student FOREIGN KEY (student_id) REFERENCES app.student(student_id) ON DELETE RESTRICT;


--
-- Name: grade fk_grade_assessment_type; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.grade
    ADD CONSTRAINT fk_grade_assessment_type FOREIGN KEY (assessment_type_id) REFERENCES ref.assessment_type(assessment_type_id) ON DELETE RESTRICT;


--
-- Name: grade fk_grade_enrollment; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.grade
    ADD CONSTRAINT fk_grade_enrollment FOREIGN KEY (enrollment_id) REFERENCES app.enrollment(enrollment_id) ON DELETE RESTRICT;


--
-- Name: enrollment fk_seg_enrollment_offering; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT fk_seg_enrollment_offering FOREIGN KEY (segment_id, offering_id) REFERENCES app.course_offering(segment_id, offering_id);


--
-- Name: enrollment fk_seg_enrollment_student; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.enrollment
    ADD CONSTRAINT fk_seg_enrollment_student FOREIGN KEY (segment_id, student_id) REFERENCES app.student(segment_id, student_id);


--
-- Name: grade fk_seg_grade_enrollment; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.grade
    ADD CONSTRAINT fk_seg_grade_enrollment FOREIGN KEY (segment_id, enrollment_id) REFERENCES app.enrollment(segment_id, enrollment_id);


--
-- Name: course_offering fk_seg_offering_group; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.course_offering
    ADD CONSTRAINT fk_seg_offering_group FOREIGN KEY (segment_id, group_id) REFERENCES app.study_group(segment_id, group_id);


--
-- Name: student fk_seg_student_file; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT fk_seg_student_file FOREIGN KEY (segment_id, personal_file_id) REFERENCES app.personal_file(segment_id, personal_file_id);


--
-- Name: student fk_seg_student_group; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT fk_seg_student_group FOREIGN KEY (segment_id, group_id) REFERENCES app.study_group(segment_id, group_id);


--
-- Name: teacher fk_seg_teacher_file; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT fk_seg_teacher_file FOREIGN KEY (segment_id, personal_file_id) REFERENCES app.personal_file(segment_id, personal_file_id);


--
-- Name: student fk_student_group; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT fk_student_group FOREIGN KEY (group_id) REFERENCES app.study_group(group_id) ON DELETE RESTRICT;


--
-- Name: student fk_student_personal_file; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT fk_student_personal_file FOREIGN KEY (personal_file_id) REFERENCES app.personal_file(personal_file_id) ON DELETE RESTRICT;


--
-- Name: study_group fk_study_group_department; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.study_group
    ADD CONSTRAINT fk_study_group_department FOREIGN KEY (department_id) REFERENCES app.department(department_id) ON DELETE RESTRICT;


--
-- Name: study_group fk_study_group_study_form; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.study_group
    ADD CONSTRAINT fk_study_group_study_form FOREIGN KEY (study_form_id) REFERENCES ref.study_form(study_form_id) ON DELETE RESTRICT;


--
-- Name: teacher fk_teacher_department; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT fk_teacher_department FOREIGN KEY (department_id) REFERENCES app.department(department_id) ON DELETE RESTRICT;


--
-- Name: teacher fk_teacher_personal_file; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT fk_teacher_personal_file FOREIGN KEY (personal_file_id) REFERENCES app.personal_file(personal_file_id) ON DELETE RESTRICT;


--
-- Name: grade grade_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.grade
    ADD CONSTRAINT grade_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: personal_file personal_file_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.personal_file
    ADD CONSTRAINT personal_file_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: student student_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.student
    ADD CONSTRAINT student_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: study_group study_group_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.study_group
    ADD CONSTRAINT study_group_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: teacher teacher_segment_id_fkey; Type: FK CONSTRAINT; Schema: app; Owner: app_owner
--

ALTER TABLE ONLY app.teacher
    ADD CONSTRAINT teacher_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: role_segment role_segment_segment_id_fkey; Type: FK CONSTRAINT; Schema: ref; Owner: postgres
--

ALTER TABLE ONLY ref.role_segment
    ADD CONSTRAINT role_segment_segment_id_fkey FOREIGN KEY (segment_id) REFERENCES ref.segment(segment_id);


--
-- Name: course_offering; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.course_offering ENABLE ROW LEVEL SECURITY;

--
-- Name: department; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.department ENABLE ROW LEVEL SECURITY;

--
-- Name: enrollment; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.enrollment ENABLE ROW LEVEL SECURITY;

--
-- Name: grade; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.grade ENABLE ROW LEVEL SECURITY;

--
-- Name: grade jit_writer_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY jit_writer_delete ON app.grade FOR DELETE TO app_writer USING ((segment_id = app.current_segment_id()));


--
-- Name: grade jit_writer_read; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY jit_writer_read ON app.grade FOR SELECT TO app_writer USING ((segment_id = app.current_segment_id()));


--
-- Name: grade lab4_grade_view_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY lab4_grade_view_select ON app.grade FOR SELECT TO lab4_view_owner USING ((segment_id = app.current_segment_id()));


--
-- Name: grade lab4_grade_view_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY lab4_grade_view_update ON app.grade FOR UPDATE TO lab4_view_owner USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: student lab4_student_view_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY lab4_student_view_select ON app.student FOR SELECT TO lab4_view_owner USING ((segment_id = app.current_segment_id()));


--
-- Name: POLICY lab4_student_view_select ON student; Type: COMMENT; Schema: app; Owner: app_owner
--

COMMENT ON POLICY lab4_student_view_select ON app.student IS 'Студенты сегмента вызывающей роли для агрегирующего представления';


--
-- Name: personal_file; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.personal_file ENABLE ROW LEVEL SECURITY;

--
-- Name: course_offering rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.course_offering FOR SELECT TO auditor USING (true);


--
-- Name: department rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.department FOR SELECT TO auditor USING (true);


--
-- Name: enrollment rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.enrollment FOR SELECT TO auditor USING (true);


--
-- Name: grade rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.grade FOR SELECT TO auditor USING (true);


--
-- Name: personal_file rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.personal_file FOR SELECT TO auditor USING (true);


--
-- Name: student rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.student FOR SELECT TO auditor USING (true);


--
-- Name: study_group rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.study_group FOR SELECT TO auditor USING (true);


--
-- Name: teacher rls_auditor; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_auditor ON app.teacher FOR SELECT TO auditor USING (true);


--
-- Name: course_offering rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.course_offering FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: department rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.department FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: enrollment rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.enrollment FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: grade rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.grade FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: personal_file rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.personal_file FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: student rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.student FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: study_group rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.study_group FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: teacher rls_delete; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_delete ON app.teacher FOR DELETE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: course_offering rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.course_offering FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: department rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.department FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: enrollment rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.enrollment FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: grade rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.grade FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: personal_file rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.personal_file FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: student rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.student FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: study_group rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.study_group FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: teacher rls_insert; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_insert ON app.teacher FOR INSERT TO lab2_function_owner, lab3_user1, lab3_user2 WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: course_offering rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.course_offering FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: department rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.department FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: enrollment rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.enrollment FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: grade rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.grade FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: personal_file rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.personal_file FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: student rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.student FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: study_group rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.study_group FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: teacher rls_select; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_select ON app.teacher FOR SELECT TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id()));


--
-- Name: course_offering rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.course_offering FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: department rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.department FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: enrollment rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.enrollment FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: grade rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.grade FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: personal_file rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.personal_file FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: student rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.student FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: study_group rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.study_group FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: teacher rls_update; Type: POLICY; Schema: app; Owner: app_owner
--

CREATE POLICY rls_update ON app.teacher FOR UPDATE TO lab2_function_owner, lab3_user1, lab3_user2 USING ((segment_id = app.current_segment_id())) WITH CHECK ((segment_id = app.current_segment_id()));


--
-- Name: student; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.student ENABLE ROW LEVEL SECURITY;

--
-- Name: study_group; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.study_group ENABLE ROW LEVEL SECURITY;

--
-- Name: teacher; Type: ROW SECURITY; Schema: app; Owner: app_owner
--

ALTER TABLE app.teacher ENABLE ROW LEVEL SECURITY;

--
-- Name: SCHEMA app; Type: ACL; Schema: -; Owner: app_owner
--

GRANT USAGE ON SCHEMA app TO app_reader;
GRANT USAGE ON SCHEMA app TO security_admin;
GRANT USAGE ON SCHEMA app TO audit_owner;
GRANT USAGE ON SCHEMA app TO lab2_reader;
GRANT USAGE ON SCHEMA app TO lab2_writer;
GRANT USAGE ON SCHEMA app TO lab2_function_owner;
GRANT USAGE ON SCHEMA app TO lab3_ctx_owner;
GRANT USAGE ON SCHEMA app TO lab3_user1;
GRANT USAGE ON SCHEMA app TO lab3_user2;
GRANT USAGE ON SCHEMA app TO auditor;
GRANT USAGE ON SCHEMA app TO lab4_view_owner;
GRANT USAGE ON SCHEMA app TO lab4_reporter;
GRANT USAGE ON SCHEMA app TO app_writer;


--
-- Name: SCHEMA audit; Type: ACL; Schema: -; Owner: audit_owner
--

GRANT USAGE ON SCHEMA audit TO auditor;
GRANT USAGE ON SCHEMA audit TO lab2_auditor;
GRANT USAGE ON SCHEMA audit TO lab2_function_owner;
GRANT USAGE ON SCHEMA audit TO lab4_audit_writer;
GRANT USAGE ON SCHEMA audit TO lab3_ctx_owner;


--
-- Name: SCHEMA ref; Type: ACL; Schema: -; Owner: app_owner
--

GRANT USAGE ON SCHEMA ref TO app_reader;
GRANT USAGE ON SCHEMA ref TO lab2_function_owner;
GRANT USAGE ON SCHEMA ref TO lab3_ctx_owner;


--
-- Name: FUNCTION assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric, p_text text); Type: ACL; Schema: app; Owner: lab2_function_owner
--

REVOKE ALL ON FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric, p_text text) FROM PUBLIC;
GRANT ALL ON FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric, p_text text) TO lab2_writer;
GRANT ALL ON FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric, p_text text) TO lab3_user1;
GRANT ALL ON FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric, p_text text) TO lab3_user2;


--
-- Name: FUNCTION current_segment_id(); Type: ACL; Schema: app; Owner: lab3_ctx_owner
--

REVOKE ALL ON FUNCTION app.current_segment_id() FROM PUBLIC;
GRANT ALL ON FUNCTION app.current_segment_id() TO lab3_user1;
GRANT ALL ON FUNCTION app.current_segment_id() TO lab3_user2;
GRANT ALL ON FUNCTION app.current_segment_id() TO lab2_function_owner;
GRANT ALL ON FUNCTION app.current_segment_id() TO lab4_view_owner;
GRANT ALL ON FUNCTION app.current_segment_id() TO lab4_reporter;
GRANT ALL ON FUNCTION app.current_segment_id() TO app_writer;


--
-- Name: FUNCTION enroll_student(p_student_id bigint, p_offering_id bigint); Type: ACL; Schema: app; Owner: lab2_function_owner
--

REVOKE ALL ON FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) TO lab2_writer;
GRANT ALL ON FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) TO lab3_user1;
GRANT ALL ON FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) TO lab3_user2;


--
-- Name: FUNCTION guard_grade_delete(); Type: ACL; Schema: app; Owner: lab3_ctx_owner
--

REVOKE ALL ON FUNCTION app.guard_grade_delete() FROM PUBLIC;


--
-- Name: FUNCTION request_temp_privilege(operation_name text, duration_min integer); Type: ACL; Schema: app; Owner: lab3_ctx_owner
--

REVOKE ALL ON FUNCTION app.request_temp_privilege(operation_name text, duration_min integer) FROM PUBLIC;
GRANT ALL ON FUNCTION app.request_temp_privilege(operation_name text, duration_min integer) TO app_writer;


--
-- Name: FUNCTION set_session_ctx(p_segment_id bigint, p_actor_id bigint); Type: ACL; Schema: app; Owner: lab3_ctx_owner
--

REVOKE ALL ON FUNCTION app.set_session_ctx(p_segment_id bigint, p_actor_id bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION app.set_session_ctx(p_segment_id bigint, p_actor_id bigint) TO lab3_user1;
GRANT ALL ON FUNCTION app.set_session_ctx(p_segment_id bigint, p_actor_id bigint) TO lab3_user2;


--
-- Name: FUNCTION update_student_status(p_student_id bigint, p_new_status character varying); Type: ACL; Schema: app; Owner: lab2_function_owner
--

REVOKE ALL ON FUNCTION app.update_student_status(p_student_id bigint, p_new_status character varying) FROM PUBLIC;
GRANT ALL ON FUNCTION app.update_student_status(p_student_id bigint, p_new_status character varying) TO lab2_writer;
GRANT ALL ON FUNCTION app.update_student_status(p_student_id bigint, p_new_status character varying) TO lab3_user1;
GRANT ALL ON FUNCTION app.update_student_status(p_student_id bigint, p_new_status character varying) TO lab3_user2;


--
-- Name: FUNCTION validate_grade_scale(); Type: ACL; Schema: app; Owner: lab2_function_owner
--

REVOKE ALL ON FUNCTION app.validate_grade_scale() FROM PUBLIC;


--
-- Name: FUNCTION backup_audit_logs(days_interval integer); Type: ACL; Schema: audit; Owner: audit_owner
--

REVOKE ALL ON FUNCTION audit.backup_audit_logs(days_interval integer) FROM PUBLIC;


--
-- Name: FUNCTION log_grade_change(); Type: ACL; Schema: audit; Owner: audit_owner
--

REVOKE ALL ON FUNCTION audit.log_grade_change() FROM PUBLIC;


--
-- Name: FUNCTION log_login_event(); Type: ACL; Schema: audit; Owner: audit_owner
--

REVOKE ALL ON FUNCTION audit.log_login_event() FROM PUBLIC;


--
-- Name: FUNCTION log_row_change(); Type: ACL; Schema: audit; Owner: lab4_audit_writer
--

REVOKE ALL ON FUNCTION audit.log_row_change() FROM PUBLIC;


--
-- Name: TABLE course_offering; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.course_offering FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE app.course_offering TO app_owner;
GRANT SELECT ON TABLE app.course_offering TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.course_offering TO dml_admin;
GRANT SELECT ON TABLE app.course_offering TO lab2_reader;


--
-- Name: COLUMN course_offering.offering_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT UPDATE(offering_id) ON TABLE app.course_offering TO app_owner;
GRANT SELECT(offering_id) ON TABLE app.course_offering TO lab2_function_owner;
GRANT SELECT(offering_id) ON TABLE app.course_offering TO lab3_user1;
GRANT SELECT(offering_id) ON TABLE app.course_offering TO lab3_user2;
GRANT SELECT(offering_id) ON TABLE app.course_offering TO auditor;


--
-- Name: COLUMN course_offering.group_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(group_id) ON TABLE app.course_offering TO lab2_function_owner;


--
-- Name: COLUMN course_offering.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.course_offering TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.course_offering TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.course_offering TO auditor;


--
-- Name: SEQUENCE course_offering_offering_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.course_offering_offering_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.course_offering_offering_id_seq TO dml_admin;


--
-- Name: TABLE department; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.department FROM app_owner;
GRANT REFERENCES,TRIGGER,MAINTAIN ON TABLE app.department TO app_owner;
GRANT SELECT ON TABLE app.department TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.department TO dml_admin;


--
-- Name: COLUMN department.department_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(department_id) ON TABLE app.department TO lab3_user1;
GRANT SELECT(department_id) ON TABLE app.department TO lab3_user2;
GRANT SELECT(department_id) ON TABLE app.department TO auditor;


--
-- Name: COLUMN department.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.department TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.department TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.department TO auditor;


--
-- Name: SEQUENCE department_department_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.department_department_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.department_department_id_seq TO dml_admin;


--
-- Name: TABLE discipline; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.discipline FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE app.discipline TO app_owner;
GRANT SELECT ON TABLE app.discipline TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.discipline TO dml_admin;


--
-- Name: COLUMN discipline.discipline_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT UPDATE(discipline_id) ON TABLE app.discipline TO app_owner;


--
-- Name: SEQUENCE discipline_discipline_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.discipline_discipline_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.discipline_discipline_id_seq TO dml_admin;


--
-- Name: TABLE educational_institution; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.educational_institution FROM app_owner;
GRANT REFERENCES,TRIGGER,MAINTAIN ON TABLE app.educational_institution TO app_owner;
GRANT SELECT ON TABLE app.educational_institution TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.educational_institution TO dml_admin;


--
-- Name: SEQUENCE educational_institution_institution_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.educational_institution_institution_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.educational_institution_institution_id_seq TO dml_admin;


--
-- Name: TABLE enrollment; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.enrollment FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE app.enrollment TO app_owner;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.enrollment TO app_writer;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.enrollment TO dml_admin;
GRANT INSERT ON TABLE app.enrollment TO lab2_function_owner;


--
-- Name: COLUMN enrollment.enrollment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT UPDATE(enrollment_id) ON TABLE app.enrollment TO app_owner;
GRANT SELECT(enrollment_id) ON TABLE app.enrollment TO lab2_function_owner;
GRANT SELECT(enrollment_id) ON TABLE app.enrollment TO lab3_user1;
GRANT SELECT(enrollment_id) ON TABLE app.enrollment TO lab3_user2;
GRANT SELECT(enrollment_id) ON TABLE app.enrollment TO auditor;


--
-- Name: COLUMN enrollment.student_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(student_id) ON TABLE app.enrollment TO lab2_function_owner;


--
-- Name: COLUMN enrollment.offering_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(offering_id) ON TABLE app.enrollment TO lab2_function_owner;


--
-- Name: COLUMN enrollment.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.enrollment TO lab2_function_owner;
GRANT SELECT(segment_id) ON TABLE app.enrollment TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.enrollment TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.enrollment TO auditor;


--
-- Name: SEQUENCE enrollment_enrollment_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.enrollment_enrollment_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.enrollment_enrollment_id_seq TO dml_admin;


--
-- Name: TABLE grade; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.grade FROM app_owner;
GRANT REFERENCES,TRIGGER,MAINTAIN ON TABLE app.grade TO app_owner;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.grade TO app_writer;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.grade TO dml_admin;
GRANT TRIGGER ON TABLE app.grade TO security_admin;
GRANT TRIGGER ON TABLE app.grade TO audit_owner;
GRANT INSERT ON TABLE app.grade TO lab2_function_owner;
GRANT DELETE ON TABLE app.grade TO lab3_user1;
GRANT DELETE ON TABLE app.grade TO lab3_user2;


--
-- Name: COLUMN grade.grade_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(grade_id) ON TABLE app.grade TO lab2_function_owner;
GRANT SELECT(grade_id) ON TABLE app.grade TO lab3_user1;
GRANT SELECT(grade_id) ON TABLE app.grade TO lab3_user2;
GRANT SELECT(grade_id) ON TABLE app.grade TO auditor;
GRANT SELECT(grade_id) ON TABLE app.grade TO lab4_view_owner;


--
-- Name: COLUMN grade.enrollment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(enrollment_id),INSERT(enrollment_id) ON TABLE app.grade TO lab3_user1;
GRANT SELECT(enrollment_id),INSERT(enrollment_id) ON TABLE app.grade TO lab3_user2;
GRANT SELECT(enrollment_id) ON TABLE app.grade TO lab4_view_owner;


--
-- Name: COLUMN grade.assessment_type_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(assessment_type_id),INSERT(assessment_type_id) ON TABLE app.grade TO lab3_user1;
GRANT SELECT(assessment_type_id),INSERT(assessment_type_id) ON TABLE app.grade TO lab3_user2;
GRANT SELECT(assessment_type_id) ON TABLE app.grade TO lab4_view_owner;


--
-- Name: COLUMN grade.numeric_value; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(numeric_value),INSERT(numeric_value),UPDATE(numeric_value) ON TABLE app.grade TO lab3_user1;
GRANT SELECT(numeric_value),INSERT(numeric_value),UPDATE(numeric_value) ON TABLE app.grade TO lab3_user2;


--
-- Name: COLUMN grade.text_value; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(text_value),INSERT(text_value),UPDATE(text_value) ON TABLE app.grade TO lab3_user1;
GRANT SELECT(text_value),INSERT(text_value),UPDATE(text_value) ON TABLE app.grade TO lab3_user2;


--
-- Name: COLUMN grade.graded_at; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(graded_at),UPDATE(graded_at) ON TABLE app.grade TO lab4_view_owner;


--
-- Name: COLUMN grade.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id),INSERT(segment_id),UPDATE(segment_id) ON TABLE app.grade TO lab3_user1;
GRANT SELECT(segment_id),INSERT(segment_id),UPDATE(segment_id) ON TABLE app.grade TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.grade TO auditor;
GRANT SELECT(segment_id) ON TABLE app.grade TO lab4_view_owner;


--
-- Name: SEQUENCE grade_grade_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.grade_grade_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.grade_grade_id_seq TO dml_admin;


--
-- Name: TABLE personal_file; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.personal_file FROM app_owner;
GRANT REFERENCES,TRIGGER,MAINTAIN ON TABLE app.personal_file TO app_owner;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.personal_file TO app_writer;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.personal_file TO dml_admin;


--
-- Name: COLUMN personal_file.personal_file_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(personal_file_id) ON TABLE app.personal_file TO lab3_user1;
GRANT SELECT(personal_file_id) ON TABLE app.personal_file TO lab3_user2;
GRANT SELECT(personal_file_id) ON TABLE app.personal_file TO auditor;


--
-- Name: COLUMN personal_file.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.personal_file TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.personal_file TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.personal_file TO auditor;


--
-- Name: SEQUENCE personal_file_personal_file_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.personal_file_personal_file_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.personal_file_personal_file_id_seq TO dml_admin;


--
-- Name: TABLE student; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.student FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE app.student TO app_owner;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.student TO app_writer;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.student TO dml_admin;


--
-- Name: COLUMN student.student_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT UPDATE(student_id) ON TABLE app.student TO app_owner;
GRANT SELECT(student_id) ON TABLE app.student TO lab2_function_owner;
GRANT SELECT(student_id) ON TABLE app.student TO lab3_user1;
GRANT SELECT(student_id) ON TABLE app.student TO lab3_user2;
GRANT SELECT(student_id) ON TABLE app.student TO auditor;
GRANT SELECT(student_id) ON TABLE app.student TO lab4_view_owner;


--
-- Name: COLUMN student.group_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(group_id) ON TABLE app.student TO lab2_function_owner;


--
-- Name: COLUMN student.status; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(status),UPDATE(status) ON TABLE app.student TO lab2_function_owner;


--
-- Name: COLUMN student.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.student TO lab2_function_owner;
GRANT SELECT(segment_id) ON TABLE app.student TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.student TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.student TO auditor;
GRANT SELECT(segment_id) ON TABLE app.student TO lab4_view_owner;


--
-- Name: SEQUENCE student_student_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.student_student_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.student_student_id_seq TO dml_admin;


--
-- Name: TABLE study_group; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.study_group FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE app.study_group TO app_owner;
GRANT SELECT ON TABLE app.study_group TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.study_group TO dml_admin;


--
-- Name: COLUMN study_group.group_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT UPDATE(group_id) ON TABLE app.study_group TO app_owner;
GRANT SELECT(group_id) ON TABLE app.study_group TO lab3_user1;
GRANT SELECT(group_id) ON TABLE app.study_group TO lab3_user2;
GRANT SELECT(group_id) ON TABLE app.study_group TO auditor;


--
-- Name: COLUMN study_group.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.study_group TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.study_group TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.study_group TO auditor;


--
-- Name: SEQUENCE study_group_group_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.study_group_group_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.study_group_group_id_seq TO dml_admin;


--
-- Name: TABLE teacher; Type: ACL; Schema: app; Owner: app_owner
--

REVOKE ALL ON TABLE app.teacher FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE app.teacher TO app_owner;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.teacher TO app_writer;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE app.teacher TO dml_admin;


--
-- Name: COLUMN teacher.teacher_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT UPDATE(teacher_id) ON TABLE app.teacher TO app_owner;
GRANT SELECT(teacher_id) ON TABLE app.teacher TO lab3_user1;
GRANT SELECT(teacher_id) ON TABLE app.teacher TO lab3_user2;
GRANT SELECT(teacher_id) ON TABLE app.teacher TO auditor;


--
-- Name: COLUMN teacher.segment_id; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT(segment_id) ON TABLE app.teacher TO lab3_user1;
GRANT SELECT(segment_id) ON TABLE app.teacher TO lab3_user2;
GRANT SELECT(segment_id) ON TABLE app.teacher TO auditor;


--
-- Name: SEQUENCE teacher_teacher_id_seq; Type: ACL; Schema: app; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE app.teacher_teacher_id_seq TO app_writer;
GRANT SELECT,USAGE ON SEQUENCE app.teacher_teacher_id_seq TO dml_admin;


--
-- Name: TABLE v_grade_work; Type: ACL; Schema: app; Owner: lab4_view_owner
--

GRANT SELECT ON TABLE app.v_grade_work TO lab3_user1;
GRANT SELECT ON TABLE app.v_grade_work TO lab3_user2;


--
-- Name: COLUMN v_grade_work.graded_at; Type: ACL; Schema: app; Owner: lab4_view_owner
--

GRANT UPDATE(graded_at) ON TABLE app.v_grade_work TO lab3_user1;
GRANT UPDATE(graded_at) ON TABLE app.v_grade_work TO lab3_user2;


--
-- Name: TABLE v_student_statistics; Type: ACL; Schema: app; Owner: lab4_view_owner
--

GRANT SELECT ON TABLE app.v_student_statistics TO lab4_reporter;
GRANT SELECT ON TABLE app.v_student_statistics TO lab3_user1;
GRANT SELECT ON TABLE app.v_student_statistics TO lab3_user2;


--
-- Name: TABLE function_calls; Type: ACL; Schema: audit; Owner: audit_owner
--

GRANT SELECT ON TABLE audit.function_calls TO lab2_auditor;
GRANT INSERT ON TABLE audit.function_calls TO lab2_function_owner;


--
-- Name: TABLE grade_change_log; Type: ACL; Schema: audit; Owner: audit_owner
--

GRANT SELECT ON TABLE audit.grade_change_log TO auditor;


--
-- Name: TABLE login_log; Type: ACL; Schema: audit; Owner: audit_owner
--

GRANT SELECT ON TABLE audit.login_log TO auditor;


--
-- Name: TABLE row_change_log; Type: ACL; Schema: audit; Owner: audit_owner
--

GRANT SELECT ON TABLE audit.row_change_log TO auditor;
GRANT INSERT ON TABLE audit.row_change_log TO lab4_audit_writer;


--
-- Name: TABLE row_change_log_archive; Type: ACL; Schema: audit; Owner: audit_owner
--

GRANT SELECT ON TABLE audit.row_change_log_archive TO auditor;


--
-- Name: TABLE temp_access_log; Type: ACL; Schema: audit; Owner: postgres
--

GRANT SELECT ON TABLE audit.temp_access_log TO auditor;
GRANT SELECT,INSERT ON TABLE audit.temp_access_log TO lab3_ctx_owner;


--
-- Name: TABLE assessment_type; Type: ACL; Schema: ref; Owner: app_owner
--

REVOKE ALL ON TABLE ref.assessment_type FROM app_owner;
GRANT SELECT,REFERENCES,TRIGGER,MAINTAIN ON TABLE ref.assessment_type TO app_owner;
GRANT SELECT ON TABLE ref.assessment_type TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE ref.assessment_type TO dml_admin;


--
-- Name: COLUMN assessment_type.assessment_type_id; Type: ACL; Schema: ref; Owner: app_owner
--

GRANT UPDATE(assessment_type_id) ON TABLE ref.assessment_type TO app_owner;
GRANT SELECT(assessment_type_id) ON TABLE ref.assessment_type TO lab2_function_owner;


--
-- Name: COLUMN assessment_type.grading_scale; Type: ACL; Schema: ref; Owner: app_owner
--

GRANT SELECT(grading_scale) ON TABLE ref.assessment_type TO lab2_function_owner;


--
-- Name: SEQUENCE assessment_type_assessment_type_id_seq; Type: ACL; Schema: ref; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE ref.assessment_type_assessment_type_id_seq TO dml_admin;


--
-- Name: TABLE role_segment; Type: ACL; Schema: ref; Owner: postgres
--

GRANT SELECT ON TABLE ref.role_segment TO lab3_ctx_owner;


--
-- Name: TABLE study_form; Type: ACL; Schema: ref; Owner: app_owner
--

REVOKE ALL ON TABLE ref.study_form FROM app_owner;
GRANT REFERENCES,TRIGGER,MAINTAIN ON TABLE ref.study_form TO app_owner;
GRANT SELECT ON TABLE ref.study_form TO app_reader;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE ref.study_form TO dml_admin;


--
-- Name: SEQUENCE study_form_study_form_id_seq; Type: ACL; Schema: ref; Owner: app_owner
--

GRANT SELECT,USAGE ON SEQUENCE ref.study_form_study_form_id_seq TO dml_admin;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: app; Owner: app_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT SELECT,USAGE ON SEQUENCES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT SELECT,USAGE ON SEQUENCES TO dml_admin;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: audit; Owner: audit_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE audit_owner IN SCHEMA audit GRANT SELECT ON TABLES TO auditor;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: audit; Owner: security_admin
--

ALTER DEFAULT PRIVILEGES FOR ROLE security_admin IN SCHEMA audit GRANT SELECT ON TABLES TO auditor;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: ref; Owner: app_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT SELECT,USAGE ON SEQUENCES TO dml_admin;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: ref; Owner: app_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT SELECT ON TABLES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT SELECT,INSERT,DELETE,UPDATE ON TABLES TO dml_admin;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: app_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE app_owner REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: audit_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE audit_owner REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: dml_admin
--

ALTER DEFAULT PRIVILEGES FOR ROLE dml_admin REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: lab2_function_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE lab2_function_owner REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: lab3_ctx_owner
--

ALTER DEFAULT PRIVILEGES FOR ROLE lab3_ctx_owner REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: lab4_audit_writer
--

ALTER DEFAULT PRIVILEGES FOR ROLE lab4_audit_writer REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: -; Owner: security_admin
--

ALTER DEFAULT PRIVILEGES FOR ROLE security_admin REVOKE ALL ON FUNCTIONS FROM PUBLIC;


--
-- Name: trg_login_audit; Type: EVENT TRIGGER; Schema: -; Owner: postgres
--

CREATE EVENT TRIGGER trg_login_audit ON login
   EXECUTE FUNCTION audit.log_login_event();

ALTER EVENT TRIGGER trg_login_audit ENABLE ALWAYS;


ALTER EVENT TRIGGER trg_login_audit OWNER TO postgres;

--
-- Name: EVENT TRIGGER trg_login_audit; Type: COMMENT; Schema: -; Owner: postgres
--

COMMENT ON EVENT TRIGGER trg_login_audit IS 'Автоматическое журналирование подключений пользователей';


--
-- PostgreSQL database dump complete
--




ALTER TABLE audit.grade_change_log ADD CONSTRAINT ck_grade_log_masked
 CHECK (old_numeric_value IS NULL AND new_numeric_value IS NULL
        AND old_text_value IS NULL AND new_text_value IS NULL);
ALTER TABLE audit.function_calls ADD CONSTRAINT ck_call_grade_masked
 CHECK (function_name <> 'app.assign_grade' OR input_params IS NULL OR
        (jsonb_typeof(input_params)='object'
         AND (input_params - 'enrollment_id' - 'type_id')='{}'::jsonb));

-- Контроль комплектности до фиксации транзакции.
DO $verify$
BEGIN
 IF (SELECT count(*) FROM app.grade)<>12 OR (SELECT count(*) FROM app.student)<>10
 OR (SELECT count(*) FROM stg.lab2_grade_check)<>10000
 OR (SELECT count(*) FROM stg.lab2_grade_trigger)<>10000
 OR (SELECT count(*) FROM pg_policies WHERE schemaname='app')<>45
 OR (SELECT count(*) FROM pg_trigger WHERE tgrelid='app.grade'::regclass
     AND tgname IN ('jit_delete_stmt','jit_delete_row') AND tgenabled='O')<>2
 OR NOT has_function_privilege('app_writer','app.request_temp_privilege(text,integer)','EXECUTE')
 THEN RAISE EXCEPTION 'Ошибка проверки структуры или данных'; END IF;
END $verify$;
COMMIT;
SELECT current_database() AS database_name,
 (SELECT count(*) FROM app.student) AS students,
 (SELECT count(*) FROM app.grade) AS grades,
 (SELECT count(*) FROM pg_policies WHERE schemaname='app') AS policies,
 (SELECT count(*) FROM audit.temp_access_log) AS jit_requests;
