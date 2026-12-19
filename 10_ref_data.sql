BEGIN;

SET LOCAL ROLE app_owner;


INSERT INTO ref.study_form (
    code,
    name,
    description
)
VALUES
    (
        'FULL_TIME',
        'Очная',
        'Обучение с регулярным посещением занятий в образовательном учреждении'
    ),
    (
        'PART_TIME',
        'Очно-заочная',
        'Обучение, сочетающее очные занятия и самостоятельную работу'
    ),
    (
        'EXTRAMURAL',
        'Заочная',
        'Обучение преимущественно в форме самостоятельной работы'
    );


INSERT INTO ref.assessment_type (
    code,
    name,
    grading_scale
)
VALUES
    (
        'EXAM',
        'Экзамен',
        'FIVE_POINT'
    ),
    (
        'CREDIT',
        'Зачёт',
        'PASS_FAIL'
    ),
    (
        'TEST',
        'Контрольная работа',
        'PERCENT'
    ),
    (
        'COURSEWORK',
        'Курсовая работа',
        'FIVE_POINT'
    );


COMMIT;