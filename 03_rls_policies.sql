DO $migration$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'department','study_group','teacher','student',
        'course_offering','enrollment','grade','personal_file'
    ] LOOP
        EXECUTE format('CREATE POLICY rls_select ON app.%I
            FOR SELECT TO lab3_user1, lab3_user2, lab2_function_owner
            USING (segment_id = app.current_segment_id())', t);
        EXECUTE format('CREATE POLICY rls_insert ON app.%I
            FOR INSERT TO lab3_user1, lab3_user2, lab2_function_owner
            WITH CHECK (segment_id = app.current_segment_id())', t);
        EXECUTE format('CREATE POLICY rls_update ON app.%I
            FOR UPDATE TO lab3_user1, lab3_user2, lab2_function_owner
            USING (segment_id = app.current_segment_id()) WITH CHECK (segment_id = app.current_segment_id())', t);
        EXECUTE format('CREATE POLICY rls_delete ON app.%I
            FOR DELETE TO lab3_user1, lab3_user2, lab2_function_owner
            USING (segment_id = app.current_segment_id())', t);
    END LOOP;
END
$migration$;

DO $connect$
BEGIN
    EXECUTE format('GRANT CONNECT ON DATABASE %I TO lab3_user1, lab3_user2, auditor',
                   current_database());
END
$connect$;
GRANT USAGE ON SCHEMA app TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (segment_id) ON app.student, app.enrollment TO lab2_function_owner;

GRANT SELECT (department_id, segment_id) ON app.department
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (group_id, segment_id) ON app.study_group
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (teacher_id, segment_id) ON app.teacher
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (student_id, segment_id) ON app.student
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (offering_id, segment_id) ON app.course_offering
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (enrollment_id, segment_id) ON app.enrollment
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (grade_id, segment_id) ON app.grade
    TO lab3_user1, lab3_user2, auditor;
GRANT SELECT (personal_file_id, segment_id) ON app.personal_file
    TO lab3_user1, lab3_user2, auditor;

GRANT SELECT (enrollment_id, assessment_type_id, numeric_value, text_value),
      INSERT (enrollment_id, assessment_type_id, numeric_value, text_value, segment_id),
      UPDATE (numeric_value, text_value, segment_id), DELETE ON app.grade
    TO lab3_user1, lab3_user2;

GRANT EXECUTE ON FUNCTION app.enroll_student(bigint,bigint),
    app.assign_grade(bigint,smallint,numeric,text),
    app.update_student_status(bigint,varchar) TO lab3_user1, lab3_user2;

DO $migration$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'department','study_group','teacher','student',
        'course_offering','enrollment','grade','personal_file'
    ] LOOP
        EXECUTE format('ALTER TABLE app.%I ENABLE ROW LEVEL SECURITY', t);
        EXECUTE format('ALTER TABLE app.%I FORCE ROW LEVEL SECURITY', t);
    END LOOP;
END
$migration$;

DO $migration$
DECLARE
    t text;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'department','study_group','teacher','student',
        'course_offering','enrollment','grade','personal_file'
    ] LOOP
        EXECUTE format('CREATE POLICY rls_auditor ON app.%I
            FOR SELECT TO auditor USING (true)', t);
    END LOOP;
END
$migration$;
