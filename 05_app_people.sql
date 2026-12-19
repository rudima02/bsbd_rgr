BEGIN;

SET LOCAL ROLE app_owner;

CREATE TABLE app.personal_file (
    personal_file_id BIGINT GENERATED ALWAYS AS IDENTITY,
    last_name VARCHAR(100) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    birth_date DATE NOT NULL,
    passport_series VARCHAR(20),
    passport_number VARCHAR(30),
    registration_address TEXT,
    phone VARCHAR(32),
    email VARCHAR(254),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_personal_file
        PRIMARY KEY (personal_file_id),

    CONSTRAINT uq_personal_file_passport
        UNIQUE (passport_series, passport_number),

    CONSTRAINT ck_personal_file_birth_date
        CHECK (
            birth_date >= DATE '1900-01-01'
        ),

    CONSTRAINT ck_personal_file_passport_pair
        CHECK (
            (
                passport_series IS NULL
                AND passport_number IS NULL
            )
            OR
            (
                passport_series IS NOT NULL
                AND passport_number IS NOT NULL
            )
        )
);

COMMENT ON TABLE app.personal_file IS
    'Личные дела студентов и преподавателей с персональными данными';

COMMENT ON COLUMN app.personal_file.personal_file_id IS
    'Уникальный идентификатор личного дела';

COMMENT ON COLUMN app.personal_file.last_name IS
    'Фамилия';

COMMENT ON COLUMN app.personal_file.first_name IS
    'Имя';

COMMENT ON COLUMN app.personal_file.middle_name IS
    'Отчество';

COMMENT ON COLUMN app.personal_file.birth_date IS
    'Дата рождения';

COMMENT ON COLUMN app.personal_file.passport_series IS
    'Серия документа, удостоверяющего личность';

COMMENT ON COLUMN app.personal_file.passport_number IS
    'Номер документа, удостоверяющего личность';

COMMENT ON COLUMN app.personal_file.registration_address IS
    'Адрес регистрации';

COMMENT ON COLUMN app.personal_file.phone IS
    'Контактный телефон';

COMMENT ON COLUMN app.personal_file.email IS
    'Адрес электронной почты';

COMMENT ON COLUMN app.personal_file.created_at IS
    'Дата и время создания личного дела';


CREATE TABLE app.student (
    student_id BIGINT GENERATED ALWAYS AS IDENTITY,
    personal_file_id BIGINT NOT NULL,
    group_id BIGINT NOT NULL,
    student_card_number VARCHAR(50) NOT NULL,
    admission_date DATE NOT NULL,
    status VARCHAR(30) NOT NULL,

    CONSTRAINT pk_student
        PRIMARY KEY (student_id),

    CONSTRAINT fk_student_personal_file
        FOREIGN KEY (personal_file_id)
        REFERENCES app.personal_file (personal_file_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_student_group
        FOREIGN KEY (group_id)
        REFERENCES app.study_group (group_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_student_personal_file
        UNIQUE (personal_file_id),

    CONSTRAINT uq_student_card_number
        UNIQUE (student_card_number),

    CONSTRAINT ck_student_status
        CHECK (
            status IN (
                'ACTIVE',
                'ACADEMIC_LEAVE',
                'GRADUATED',
                'EXPELLED'
            )
        )
);

COMMENT ON TABLE app.student IS
    'Учётные данные студентов';

COMMENT ON COLUMN app.student.student_id IS
    'Уникальный идентификатор студента';

COMMENT ON COLUMN app.student.personal_file_id IS
    'Идентификатор личного дела студента';

COMMENT ON COLUMN app.student.group_id IS
    'Идентификатор учебной группы студента';

COMMENT ON COLUMN app.student.student_card_number IS
    'Номер студенческого билета';

COMMENT ON COLUMN app.student.admission_date IS
    'Дата поступления';

COMMENT ON COLUMN app.student.status IS
    'Текущий статус студента';


CREATE TABLE app.teacher (
    teacher_id BIGINT GENERATED ALWAYS AS IDENTITY,
    personal_file_id BIGINT NOT NULL,
    department_id BIGINT NOT NULL,
    personnel_number VARCHAR(50) NOT NULL,
    position VARCHAR(150) NOT NULL,
    hire_date DATE NOT NULL,

    CONSTRAINT pk_teacher
        PRIMARY KEY (teacher_id),

    CONSTRAINT fk_teacher_personal_file
        FOREIGN KEY (personal_file_id)
        REFERENCES app.personal_file (personal_file_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_teacher_department
        FOREIGN KEY (department_id)
        REFERENCES app.department (department_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_teacher_personal_file
        UNIQUE (personal_file_id),

    CONSTRAINT uq_teacher_personnel_number
        UNIQUE (personnel_number)
);

COMMENT ON TABLE app.teacher IS
    'Учётные данные преподавателей';

COMMENT ON COLUMN app.teacher.teacher_id IS
    'Уникальный идентификатор преподавателя';

COMMENT ON COLUMN app.teacher.personal_file_id IS
    'Идентификатор личного дела преподавателя';

COMMENT ON COLUMN app.teacher.department_id IS
    'Идентификатор подразделения преподавателя';

COMMENT ON COLUMN app.teacher.personnel_number IS
    'Табельный номер преподавателя';

COMMENT ON COLUMN app.teacher.position IS
    'Должность преподавателя';

COMMENT ON COLUMN app.teacher.hire_date IS
    'Дата приёма на работу';

COMMIT;
