BEGIN;

SET LOCAL ROLE app_owner;

CREATE TABLE app.discipline (
    discipline_id BIGINT GENERATED ALWAYS AS IDENTITY,
    code VARCHAR(30) NOT NULL,
    name VARCHAR(255) NOT NULL,
    hours_total INTEGER NOT NULL,
    credits NUMERIC(4,1),

    CONSTRAINT pk_discipline
        PRIMARY KEY (discipline_id),

    CONSTRAINT uq_discipline_code
        UNIQUE (code),

    CONSTRAINT ck_discipline_hours_total
        CHECK (
            hours_total > 0
        ),

    CONSTRAINT ck_discipline_credits
        CHECK (
            credits IS NULL
            OR credits > 0
        )
);

COMMENT ON TABLE app.discipline IS
    'Учебные дисциплины';

COMMENT ON COLUMN app.discipline.discipline_id IS
    'Уникальный идентификатор дисциплины';

COMMENT ON COLUMN app.discipline.code IS
    'Уникальный код дисциплины';

COMMENT ON COLUMN app.discipline.name IS
    'Наименование дисциплины';

COMMENT ON COLUMN app.discipline.hours_total IS
    'Общее количество академических часов';

COMMENT ON COLUMN app.discipline.credits IS
    'Количество зачётных единиц';


CREATE TABLE app.course_offering (
    offering_id BIGINT GENERATED ALWAYS AS IDENTITY,
    discipline_id BIGINT NOT NULL,
    teacher_id BIGINT NOT NULL,
    group_id BIGINT NOT NULL,
    semester SMALLINT NOT NULL,
    academic_year_start SMALLINT NOT NULL,

    CONSTRAINT pk_course_offering
        PRIMARY KEY (offering_id),

    CONSTRAINT fk_course_offering_discipline
        FOREIGN KEY (discipline_id)
        REFERENCES app.discipline (discipline_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_course_offering_teacher
        FOREIGN KEY (teacher_id)
        REFERENCES app.teacher (teacher_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_course_offering_group
        FOREIGN KEY (group_id)
        REFERENCES app.study_group (group_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_course_offering
        UNIQUE (
            discipline_id,
            teacher_id,
            group_id,
            semester,
            academic_year_start
        ),

    CONSTRAINT ck_course_offering_semester
        CHECK (
            semester BETWEEN 1 AND 12
        ),

    CONSTRAINT ck_course_offering_academic_year
        CHECK (
            academic_year_start BETWEEN 2000 AND 2100
        )
);

COMMENT ON TABLE app.course_offering IS
    'Проведение дисциплины для конкретной группы преподавателем в определённом семестре';

COMMENT ON COLUMN app.course_offering.offering_id IS
    'Уникальный идентификатор проведения дисциплины';

COMMENT ON COLUMN app.course_offering.discipline_id IS
    'Идентификатор дисциплины';

COMMENT ON COLUMN app.course_offering.teacher_id IS
    'Идентификатор преподавателя';

COMMENT ON COLUMN app.course_offering.group_id IS
    'Идентификатор учебной группы';

COMMENT ON COLUMN app.course_offering.semester IS
    'Номер семестра';

COMMENT ON COLUMN app.course_offering.academic_year_start IS
    'Год начала учебного года';


CREATE TABLE app.enrollment (
    enrollment_id BIGINT GENERATED ALWAYS AS IDENTITY,
    student_id BIGINT NOT NULL,
    offering_id BIGINT NOT NULL,
    enrolled_at DATE NOT NULL DEFAULT CURRENT_DATE,

    CONSTRAINT pk_enrollment
        PRIMARY KEY (enrollment_id),

    CONSTRAINT fk_enrollment_student
        FOREIGN KEY (student_id)
        REFERENCES app.student (student_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_enrollment_offering
        FOREIGN KEY (offering_id)
        REFERENCES app.course_offering (offering_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_enrollment_student_offering
        UNIQUE (student_id, offering_id)
);

COMMENT ON TABLE app.enrollment IS
    'Запись студентов на конкретные проведения дисциплин';

COMMENT ON COLUMN app.enrollment.enrollment_id IS
    'Уникальный идентификатор записи на дисциплину';

COMMENT ON COLUMN app.enrollment.student_id IS
    'Идентификатор студента';

COMMENT ON COLUMN app.enrollment.offering_id IS
    'Идентификатор проведения дисциплины';

COMMENT ON COLUMN app.enrollment.enrolled_at IS
    'Дата записи студента на дисциплину';


CREATE TABLE app.grade (
    grade_id BIGINT GENERATED ALWAYS AS IDENTITY,
    enrollment_id BIGINT NOT NULL,
    assessment_type_id SMALLINT NOT NULL,
    numeric_value NUMERIC(5,2),
    text_value VARCHAR(50),
    graded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    comment TEXT,

    CONSTRAINT pk_grade
        PRIMARY KEY (grade_id),

    CONSTRAINT fk_grade_enrollment
        FOREIGN KEY (enrollment_id)
        REFERENCES app.enrollment (enrollment_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_grade_assessment_type
        FOREIGN KEY (assessment_type_id)
        REFERENCES ref.assessment_type (assessment_type_id)
        ON DELETE RESTRICT,

    CONSTRAINT ck_grade_exactly_one_value
        CHECK (
            (
                numeric_value IS NOT NULL
                AND text_value IS NULL
            )
            OR
            (
                numeric_value IS NULL
                AND text_value IS NOT NULL
            )
        ),

    CONSTRAINT ck_grade_numeric_value
        CHECK (
            numeric_value IS NULL
            OR numeric_value BETWEEN 0 AND 100
        )
);

COMMENT ON TABLE app.grade IS
    'Оценки студентов по видам контроля';

COMMENT ON COLUMN app.grade.grade_id IS
    'Уникальный идентификатор оценки';

COMMENT ON COLUMN app.grade.enrollment_id IS
    'Идентификатор записи студента на проведение дисциплины';

COMMENT ON COLUMN app.grade.assessment_type_id IS
    'Идентификатор вида контроля';

COMMENT ON COLUMN app.grade.numeric_value IS
    'Числовое значение оценки';

COMMENT ON COLUMN app.grade.text_value IS
    'Текстовое значение оценки';

COMMENT ON COLUMN app.grade.graded_at IS
    'Дата и время выставления оценки';

COMMENT ON COLUMN app.grade.comment IS
    'Комментарий к оценке';

COMMIT;
