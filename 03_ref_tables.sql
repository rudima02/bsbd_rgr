BEGIN;

SET LOCAL ROLE app_owner;

CREATE TABLE ref.study_form (
    study_form_id SMALLINT GENERATED ALWAYS AS IDENTITY,
    code VARCHAR(20) NOT NULL,
    name VARCHAR(100) NOT NULL,
    description TEXT,

    CONSTRAINT pk_study_form
        PRIMARY KEY (study_form_id),

    CONSTRAINT uq_study_form_code
        UNIQUE (code),

    CONSTRAINT uq_study_form_name
        UNIQUE (name)
);

COMMENT ON TABLE ref.study_form IS
    'Справочник форм обучения';

COMMENT ON COLUMN ref.study_form.study_form_id IS
    'Уникальный идентификатор формы обучения';

COMMENT ON COLUMN ref.study_form.code IS
    'Код формы обучения';

COMMENT ON COLUMN ref.study_form.name IS
    'Наименование формы обучения';

COMMENT ON COLUMN ref.study_form.description IS
    'Описание формы обучения';

CREATE TABLE ref.assessment_type (
    assessment_type_id SMALLINT GENERATED ALWAYS AS IDENTITY,
    code VARCHAR(30) NOT NULL,
    name VARCHAR(100) NOT NULL,
    grading_scale VARCHAR(20) NOT NULL,

    CONSTRAINT pk_assessment_type
        PRIMARY KEY (assessment_type_id),

    CONSTRAINT uq_assessment_type_code
        UNIQUE (code),

    CONSTRAINT uq_assessment_type_name
        UNIQUE (name),

    CONSTRAINT ck_assessment_type_grading_scale
        CHECK (grading_scale IN ('FIVE_POINT', 'PASS_FAIL', 'PERCENT'))
);

COMMENT ON TABLE ref.assessment_type IS
    'Справочник видов контроля и используемых шкал оценивания';

COMMENT ON COLUMN ref.assessment_type.assessment_type_id IS
    'Уникальный идентификатор вида контроля';

COMMENT ON COLUMN ref.assessment_type.code IS
    'Код вида контроля';

COMMENT ON COLUMN ref.assessment_type.name IS
    'Наименование вида контроля';

COMMENT ON COLUMN ref.assessment_type.grading_scale IS
    'Код шкалы оценивания';

COMMIT;