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
REVOKE ALL ON FUNCTION app.current_segment_id() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.current_segment_id()
    TO lab3_user1, lab3_user2, lab2_function_owner;

CREATE OR REPLACE FUNCTION app.enroll_student(p_student_id bigint, p_offering_id bigint) RETURNS TABLE(success boolean, enrollment_id bigint, message text)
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

CREATE OR REPLACE FUNCTION app.assign_grade(p_enrollment_id bigint, p_type_id smallint, p_number numeric DEFAULT NULL::numeric, p_text text DEFAULT NULL::text) RETURNS TABLE(success boolean, grade_id bigint, message text)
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
            'type_id', p_type_id,
            'number', p_number,
            'text', p_text
        ),
        v_success, v_message
    );

    RETURN QUERY SELECT v_success, v_id, v_message;
END;
$$;

CREATE FUNCTION app.set_session_ctx(p_segment_id bigint, p_actor_id bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $ctx$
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
$ctx$;
ALTER FUNCTION app.set_session_ctx(bigint,bigint) OWNER TO lab3_ctx_owner;
REVOKE ALL ON FUNCTION app.set_session_ctx(bigint,bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.set_session_ctx(bigint,bigint) TO lab3_user1, lab3_user2;
