BEGIN;
SET LOCAL lc_messages = 'C';

DO $check$
BEGIN
    IF to_regprocedure('app.set_session_ctx(bigint,bigint)') IS NULL
       OR to_regprocedure('app.validate_grade_scale()') IS NULL THEN
        RAISE EXCEPTION 'Сначала разверните ЛР3 через deploy.sh';
    END IF;
END
$check$;

CREATE TEMP TABLE lab3_test_baseline (table_name name, digest text) ON COMMIT DROP;

DO $catalog$
DECLARE
    t text;
    pk text;
    definition text;
    digest text;
BEGIN
    FOR t, pk IN SELECT * FROM (VALUES
        ('department','department_id'), ('study_group','group_id'),
        ('teacher','teacher_id'), ('student','student_id'),
        ('course_offering','offering_id'), ('enrollment','enrollment_id'),
        ('grade','grade_id'), ('personal_file','personal_file_id')
    ) AS v(table_name, key_name)
    LOOP
        IF NOT EXISTS (
            SELECT FROM pg_class
            WHERE oid = format('app.%I',t)::regclass
              AND relrowsecurity AND relforcerowsecurity
        ) OR (SELECT count(*) FROM pg_policies
              WHERE schemaname = 'app' AND tablename = t
                AND (policyname, cmd) IN (('rls_select','SELECT'),('rls_insert','INSERT'),
                  ('rls_update','UPDATE'),('rls_delete','DELETE'),('rls_auditor','SELECT'))) <> 5 THEN
            RAISE EXCEPTION 'Не настроена RLS: %', t;
        END IF;
        SELECT pg_get_indexdef(i.indexrelid) INTO definition
        FROM pg_index AS i
        WHERE i.indrelid = format('app.%I',t)::regclass
          AND i.indexrelid = to_regclass(format('app.%I','idx_rls_' || t))
          AND i.indisvalid;
        IF definition IS NULL
           OR definition NOT LIKE format('%%USING btree (segment_id, %I)', pk) THEN
            RAISE EXCEPTION 'Неверное определение индекса для %: %', t, definition;
        END IF;
        EXECUTE format('SELECT encode(sha256(convert_to(COALESCE(jsonb_agg(to_jsonb(r) ORDER BY %I)::text, ''''), ''UTF8'')), ''hex'') FROM app.%I r', pk,t)
            INTO digest;
        INSERT INTO lab3_test_baseline VALUES (t,digest);
    END LOOP;

    IF EXISTS (
        SELECT FROM pg_roles WHERE
        (rolname IN ('lab3_user1','lab3_user2') AND
            (NOT rolcanlogin OR rolinherit OR rolsuper OR rolbypassrls OR rolcreaterole OR rolcreatedb))
        OR (rolname IN ('lab3_ctx_owner','lab2_function_owner','auditor') AND (rolsuper OR rolbypassrls))
    ) OR EXISTS (
        SELECT FROM pg_auth_members
        WHERE member IN ('lab3_user1'::regrole,'lab3_user2'::regrole)
    ) THEN
        RAISE EXCEPTION 'Неверные атрибуты или членство ролей';
    END IF;
    IF EXISTS (
        SELECT FROM unnest(ARRAY['lab3_user1','lab3_user2']) AS u(role_name)
        WHERE has_table_privilege(u.role_name,'ref.role_segment','INSERT,UPDATE,DELETE,TRUNCATE')
           OR has_any_column_privilege(u.role_name,'ref.role_segment','INSERT,UPDATE')
           OR has_any_column_privilege(u.role_name,'ref.role_segment','SELECT')
    ) OR NOT has_table_privilege('lab3_ctx_owner','ref.role_segment','SELECT')
      OR has_table_privilege('lab3_ctx_owner','ref.role_segment','INSERT,UPDATE,DELETE,TRUNCATE')
    THEN
        RAISE EXCEPTION 'Неверные права на ref.role_segment';
    END IF;
    IF EXISTS (
        SELECT FROM pg_proc p
        CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl, acldefault('f',p.proowner))) acl
        WHERE p.oid IN ('app.current_segment_id()'::regprocedure,
                         'app.set_session_ctx(bigint,bigint)'::regprocedure,
                         'app.validate_grade_scale()'::regprocedure,
                         'app.enroll_student(bigint,bigint)'::regprocedure,
                         'app.assign_grade(bigint,smallint,numeric,text)'::regprocedure,
                         'app.update_student_status(bigint,character varying)'::regprocedure)
          AND acl.grantee = 0 AND acl.privilege_type = 'EXECUTE'
    ) THEN
        RAISE EXCEPTION 'PUBLIC имеет EXECUTE на защищённой функции';
    END IF;
    RAISE NOTICE 'RLS, 8 индексов, атрибуты ролей, права на сопоставление и EXECUTE проверены';
END
$catalog$;

SELECT set_config('lab3_test.five', min(assessment_type_id)::text, true)
FROM ref.assessment_type WHERE grading_scale = 'FIVE_POINT';
SELECT set_config('lab3_test.foreign_enrollment', min(enrollment_id)::text, true)
FROM app.enrollment WHERE segment_id = 2;
SELECT set_config('lab3_test.foreign_grade', min(grade_id)::text, true)
FROM app.grade WHERE segment_id = 2;

SELECT set_config('lab3_test.student_segments', count(DISTINCT segment_id)::text, true)
FROM app.student;
SELECT set_config('lab3_test.grade_segments', count(DISTINCT segment_id)::text, true)
FROM app.grade;

SAVEPOINT before_tests;
SET LOCAL ROLE lab3_user1;
DO $user1$
DECLARE
    own_enrollment bigint;
    foreign_enrollment bigint := current_setting('lab3_test.foreign_enrollment')::bigint;
    foreign_grade bigint := current_setting('lab3_test.foreign_grade')::bigint;
    test_grade bigint;
    rating smallint := current_setting('lab3_test.five')::smallint;
    affected integer;
    fk_name text;
BEGIN
    IF app.current_segment_id() IS DISTINCT FROM 1
       OR NOT EXISTS (SELECT FROM app.student WHERE segment_id = 1)
       OR EXISTS (SELECT FROM app.student WHERE segment_id <> 1)
       OR EXISTS (SELECT FROM app.grade WHERE segment_id <> 1) THEN
        RAISE EXCEPTION 'Чтение сегментов от lab3_user1';
    END IF;
    SELECT min(enrollment_id) INTO STRICT own_enrollment FROM app.enrollment;
    INSERT INTO app.grade (enrollment_id,assessment_type_id,numeric_value,segment_id)
    VALUES (own_enrollment,rating,4,1) RETURNING grade_id INTO STRICT test_grade;
    UPDATE app.grade SET numeric_value = 5 WHERE grade_id = test_grade;
    IF NOT FOUND THEN RAISE EXCEPTION 'Своя оценка не обновлена'; END IF;

    BEGIN
        INSERT INTO app.grade (enrollment_id,assessment_type_id,numeric_value,segment_id)
        VALUES (foreign_enrollment,rating,4,2);
        RAISE EXCEPTION 'Чужой сегмент принят';
    EXCEPTION WHEN insufficient_privilege THEN
        IF SQLERRM NOT LIKE '%row-level security%' THEN RAISE; END IF;
    END;
    BEGIN
        UPDATE app.grade SET segment_id = 2 WHERE grade_id = test_grade;
        RAISE EXCEPTION 'Перенос оценки в чужой сегмент принят';
    EXCEPTION WHEN insufficient_privilege THEN
        IF SQLERRM NOT LIKE '%row-level security%' THEN RAISE; END IF;
    END;
    UPDATE app.grade SET numeric_value = 5 WHERE grade_id = foreign_grade;
    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 0 THEN RAISE EXCEPTION 'Чужая оценка обновлена'; END IF;
    DELETE FROM app.grade WHERE grade_id = foreign_grade;
    IF FOUND THEN RAISE EXCEPTION 'Чужая оценка удалена'; END IF;

    BEGIN
        INSERT INTO app.grade (enrollment_id,assessment_type_id,numeric_value,segment_id)
        VALUES (foreign_enrollment,rating,4,1);
        RAISE EXCEPTION 'Чужое зачисление принято';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS fk_name = CONSTRAINT_NAME;
        IF fk_name <> 'fk_seg_grade_enrollment' THEN RAISE; END IF;
    END;
    BEGIN
        INSERT INTO app.grade (enrollment_id,assessment_type_id,numeric_value,segment_id)
        VALUES (own_enrollment,rating,6,1);
        RAISE EXCEPTION 'Недопустимый балл вставлен';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Оценка не соответствует шкале%' THEN RAISE; END IF;
    END;
    BEGIN
        UPDATE app.grade SET numeric_value = 7 WHERE grade_id = test_grade;
        RAISE EXCEPTION 'Недопустимый балл сохранён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Оценка не соответствует шкале%' THEN RAISE; END IF;
    END;
    DELETE FROM app.grade WHERE grade_id = test_grade;
    IF NOT FOUND THEN RAISE EXCEPTION 'Своя оценка не удалена'; END IF;
    IF (SELECT success FROM app.assign_grade(own_enrollment,rating,4,NULL)) IS DISTINCT FROM true
       OR (SELECT success FROM app.assign_grade(foreign_enrollment,rating,4,NULL)) IS DISTINCT FROM false THEN
        RAISE EXCEPTION 'Не пройдена проверка assign_grade';
    END IF;
    PERFORM app.set_session_ctx(1,1);
    IF app.current_segment_id() IS DISTINCT FROM 1
       OR current_setting('app.actor_id',true) IS DISTINCT FROM '1'
       OR current_setting('app.segment_id',true) IS DISTINCT FROM '1' THEN
        RAISE EXCEPTION 'Свой контекст не установлен';
    END IF;
    BEGIN
        PERFORM app.set_session_ctx(2,1);
        RAISE EXCEPTION 'Чужой сегмент принят';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        PERFORM app.set_session_ctx(1,2);
        RAISE EXCEPTION 'Чужой субъект принят';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    PERFORM set_config('app.segment_id','2',true);
    PERFORM set_config('app.actor_id','2',true);
    IF app.current_segment_id() IS NOT NULL OR EXISTS (SELECT FROM app.student) THEN
        RAISE EXCEPTION 'Ручная подмена открыла доступ';
    END IF;
    RAISE NOTICE 'Чтение, INSERT, UPDATE, DELETE, FK, шкала, assign_grade и контекст проверены';
END
$user1$;

ROLLBACK TO SELECT set_config('lab3_test.student_segments', count(DISTINCT segment_id)::text, true)
FROM app.student;
SELECT set_config('lab3_test.grade_segments', count(DISTINCT segment_id)::text, true)
FROM app.grade;

SAVEPOINT before_tests;
SET LOCAL ROLE lab3_user1;
DO $context$
BEGIN
    IF NULLIF(current_setting('app.segment_id',true),'') IS NOT NULL
       OR NULLIF(current_setting('app.actor_id',true),'') IS NOT NULL
       OR app.current_segment_id() IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Контекст не сброшен после отката';
    END IF;
END
$context$;

SET LOCAL ROLE lab3_user2;
DO $user2$
BEGIN
    IF app.current_segment_id() IS DISTINCT FROM 2
       OR NOT EXISTS (SELECT FROM app.student WHERE segment_id = 2)
       OR EXISTS (SELECT FROM app.student WHERE segment_id <> 2)
       OR EXISTS (SELECT FROM app.grade WHERE segment_id <> 2) THEN
        RAISE EXCEPTION 'Чтение сегментов от lab3_user2';
    END IF;
END
$user2$;

SET LOCAL ROLE auditor;
DO $auditor$
BEGIN
    IF (SELECT count(DISTINCT segment_id) FROM app.student) <> current_setting('lab3_test.student_segments')::bigint
       OR (SELECT count(DISTINCT segment_id) FROM app.grade) <> current_setting('lab3_test.grade_segments')::bigint
       OR has_any_column_privilege('app.grade','UPDATE')
       OR has_column_privilege('app.personal_file','passport_number','SELECT') THEN
        RAISE EXCEPTION 'Неверный доступ аудитора';
    END IF;
    RAISE NOTICE 'Аудитор видит все заполненные сегменты, прав записи оценок нет';
END
$auditor$;

RESET ROLE;
DO $compare$
DECLARE
    t name;
    expected text;
    actual text;
    pk name;
BEGIN
    FOR t, expected IN SELECT table_name,digest FROM lab3_test_baseline LOOP
        SELECT att.attname INTO STRICT pk
        FROM pg_index idx
        JOIN pg_attribute att ON att.attrelid = idx.indrelid AND att.attnum = idx.indkey[0]
        WHERE idx.indrelid = format('app.%I',t)::regclass AND idx.indisprimary;
        EXECUTE format('SELECT encode(sha256(convert_to(COALESCE(jsonb_agg(to_jsonb(r) ORDER BY %I)::text, ''''), ''UTF8'')), ''hex'') FROM app.%I r', pk,t)
            INTO actual;
        IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'Данные изменились: %',t; END IF;
    END LOOP;
    RAISE NOTICE 'Содержимое 8 таблиц совпадает после отката тестов';
END
$compare$;
ROLLBACK;

SELECT 'Все проверки пройдены' AS result;
