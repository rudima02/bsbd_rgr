BEGIN;

SET LOCAL ROLE app_owner;

CREATE TABLE app.educational_institution (
    institution_id BIGINT GENERATED ALWAYS AS IDENTITY,
    name VARCHAR(255) NOT NULL,
    short_name VARCHAR(100),
    address TEXT NOT NULL,
    email VARCHAR(254),
    phone VARCHAR(32),

    CONSTRAINT pk_educational_institution
        PRIMARY KEY (institution_id),

    CONSTRAINT uq_educational_institution_name
        UNIQUE (name)
);

COMMENT ON TABLE app.educational_institution IS
    'Образовательные учреждения';

COMMENT ON COLUMN app.educational_institution.institution_id IS
    'Уникальный идентификатор образовательного учреждения';

COMMENT ON COLUMN app.educational_institution.name IS
    'Полное наименование образовательного учреждения';

COMMENT ON COLUMN app.educational_institution.short_name IS
    'Сокращённое наименование образовательного учреждения';

COMMENT ON COLUMN app.educational_institution.address IS
    'Почтовый адрес образовательного учреждения';

COMMENT ON COLUMN app.educational_institution.email IS
    'Контактный адрес электронной почты образовательного учреждения';

COMMENT ON COLUMN app.educational_institution.phone IS
    'Контактный телефон образовательного учреждения';


CREATE TABLE app.department (
    department_id BIGINT GENERATED ALWAYS AS IDENTITY,
    institution_id BIGINT NOT NULL,
    name VARCHAR(255) NOT NULL,
    code VARCHAR(30) NOT NULL,
    email VARCHAR(254),

    CONSTRAINT pk_department
        PRIMARY KEY (department_id),

    CONSTRAINT fk_department_institution
        FOREIGN KEY (institution_id)
        REFERENCES app.educational_institution (institution_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_department_institution_code
        UNIQUE (institution_id, code),

    CONSTRAINT uq_department_institution_name
        UNIQUE (institution_id, name)
);

COMMENT ON TABLE app.department IS
    'Подразделения образовательных учреждений';

COMMENT ON COLUMN app.department.department_id IS
    'Уникальный идентификатор подразделения';

COMMENT ON COLUMN app.department.institution_id IS
    'Идентификатор образовательного учреждения';

COMMENT ON COLUMN app.department.name IS
    'Наименование подразделения';

COMMENT ON COLUMN app.department.code IS
    'Код подразделения внутри образовательного учреждения';

COMMENT ON COLUMN app.department.email IS
    'Контактный адрес электронной почты подразделения';


CREATE TABLE app.study_group (
    group_id BIGINT GENERATED ALWAYS AS IDENTITY,
    department_id BIGINT NOT NULL,
    study_form_id SMALLINT NOT NULL,
    group_code VARCHAR(30) NOT NULL,
    admission_year SMALLINT NOT NULL,
    graduation_year SMALLINT,

    CONSTRAINT pk_study_group
        PRIMARY KEY (group_id),

    CONSTRAINT fk_study_group_department
        FOREIGN KEY (department_id)
        REFERENCES app.department (department_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_study_group_study_form
        FOREIGN KEY (study_form_id)
        REFERENCES ref.study_form (study_form_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_study_group_code
        UNIQUE (group_code),

    CONSTRAINT ck_study_group_admission_year
        CHECK (
            admission_year BETWEEN 2000 AND 2100
        ),

    CONSTRAINT ck_study_group_graduation_year
        CHECK (
            graduation_year IS NULL
            OR graduation_year BETWEEN admission_year AND 2110
        )
);

COMMENT ON TABLE app.study_group IS
    'Учебные группы';

COMMENT ON COLUMN app.study_group.group_id IS
    'Уникальный идентификатор учебной группы';

COMMENT ON COLUMN app.study_group.department_id IS
    'Идентификатор подразделения, к которому относится группа';

COMMENT ON COLUMN app.study_group.study_form_id IS
    'Идентификатор формы обучения';

COMMENT ON COLUMN app.study_group.group_code IS
    'Уникальный код учебной группы';

COMMENT ON COLUMN app.study_group.admission_year IS
    'Год набора учебной группы';

COMMENT ON COLUMN app.study_group.graduation_year IS
    'Плановый или фактический год выпуска учебной группы';

COMMIT;
