BEGIN;

SET LOCAL ROLE app_owner;


CREATE INDEX idx_study_group_department_id
    ON app.study_group (department_id);

CREATE INDEX idx_study_group_study_form_id
    ON app.study_group (study_form_id);


CREATE INDEX idx_student_group_id
    ON app.student (group_id);


CREATE INDEX idx_teacher_department_id
    ON app.teacher (department_id);


CREATE INDEX idx_course_offering_teacher_id
    ON app.course_offering (teacher_id);

CREATE INDEX idx_course_offering_group_id
    ON app.course_offering (group_id);


CREATE INDEX idx_enrollment_offering_id
    ON app.enrollment (offering_id);


CREATE INDEX idx_grade_enrollment_id
    ON app.grade (enrollment_id);

CREATE INDEX idx_grade_assessment_type_id
    ON app.grade (assessment_type_id);


CREATE INDEX idx_personal_file_full_name
    ON app.personal_file (
        last_name,
        first_name,
        middle_name
    );


COMMIT;


BEGIN;

SET LOCAL ROLE audit_owner;


CREATE INDEX idx_login_log_login_time
    ON audit.login_log (login_time);

CREATE INDEX idx_login_log_username
    ON audit.login_log (username);


CREATE INDEX idx_grade_change_log_grade_id
    ON audit.grade_change_log (grade_id);

CREATE INDEX idx_grade_change_log_changed_at
    ON audit.grade_change_log (changed_at);


COMMIT;