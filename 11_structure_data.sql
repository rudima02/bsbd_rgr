BEGIN;

SET LOCAL ROLE app_owner;


INSERT INTO app.educational_institution (
    name,
    short_name,
    address,
    email,
    phone
)
VALUES
    (
        'Сибирский технический университет',
        'СТУ',
        'г. Новосибирск, ул. Техническая, д. 1',
        'info@stu.example',
        '+7-383-200-00-01'
    ),
    (
        'Новосибирский институт информационных технологий',
        'НИИТ',
        'г. Новосибирск, ул. Информационная, д. 15',
        'info@niit.example',
        '+7-383-200-00-02'
    ),
    (
        'Сибирский университет телекоммуникаций',
        'СУТ',
        'г. Новосибирск, ул. Связи, д. 8',
        'info@sut.example',
        '+7-383-200-00-03'
    ),
    (
        'Институт цифровой безопасности',
        'ИЦБ',
        'г. Новосибирск, ул. Защиты, д. 12',
        'info@icb.example',
        '+7-383-200-00-04'
    ),
    (
        'Сибирская академия прикладных наук',
        'САПН',
        'г. Новосибирск, пр. Научный, д. 20',
        'info@sapn.example',
        '+7-383-200-00-05'
    ),
    (
        'Технологический институт Сибири',
        'ТИС',
        'г. Томск, ул. Технологическая, д. 5',
        'info@tis.example',
        '+7-382-200-00-06'
    ),
    (
        'Алтайский институт цифровых технологий',
        'АИЦТ',
        'г. Барнаул, ул. Цифровая, д. 11',
        'info@aict.example',
        '+7-385-200-00-07'
    ),
    (
        'Кузбасский инженерный университет',
        'КИУ',
        'г. Кемерово, ул. Инженерная, д. 7',
        'info@kiu.example',
        '+7-384-200-00-08'
    ),
    (
        'Омский университет информационных систем',
        'ОУИС',
        'г. Омск, ул. Системная, д. 16',
        'info@ouis.example',
        '+7-381-200-00-09'
    ),
    (
        'Сибирский институт управления данными',
        'СИУД',
        'г. Красноярск, ул. Данных, д. 21',
        'info@siud.example',
        '+7-391-200-00-10'
    );


INSERT INTO app.department (
    institution_id,
    name,
    code,
    email
)
VALUES
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'СТУ'
        ),
        'Кафедра информационной безопасности',
        'IB',
        'ib@stu.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'НИИТ'
        ),
        'Кафедра программного обеспечения',
        'SE',
        'se@niit.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'СУТ'
        ),
        'Кафедра телекоммуникаций',
        'TC',
        'tc@sut.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'ИЦБ'
        ),
        'Кафедра защиты информации',
        'IS',
        'is@icb.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'САПН'
        ),
        'Кафедра прикладной информатики',
        'AI',
        'ai@sapn.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'ТИС'
        ),
        'Кафедра вычислительной техники',
        'CE',
        'ce@tis.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'АИЦТ'
        ),
        'Кафедра цифровых технологий',
        'DT',
        'dt@aict.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'КИУ'
        ),
        'Кафедра инженерных систем',
        'ES',
        'es@kiu.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'ОУИС'
        ),
        'Кафедра информационных систем',
        'IT',
        'it@ouis.example'
    ),
    (
        (
            SELECT institution_id
            FROM app.educational_institution
            WHERE short_name = 'СИУД'
        ),
        'Кафедра управления данными',
        'DM',
        'dm@siud.example'
    );


INSERT INTO app.study_group (
    department_id,
    study_form_id,
    group_code,
    admission_year,
    graduation_year
)
VALUES
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'IB'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'ИБ-26-01',
        2026,
        2030
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'SE'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'ПИ-26-01',
        2026,
        2030
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'TC'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'ТК-26-01',
        2026,
        2030
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'IS'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'ЗИ-26-01',
        2026,
        2030
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'AI'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'PART_TIME'
        ),
        'ПИ-26-02',
        2026,
        2031
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'CE'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'ВТ-26-01',
        2026,
        2030
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'DT'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'EXTRAMURAL'
        ),
        'ЦТ-26-01',
        2026,
        2031
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'ES'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'ИС-26-01',
        2026,
        2030
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'IT'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'PART_TIME'
        ),
        'ИТ-26-01',
        2026,
        2031
    ),
    (
        (
            SELECT department_id
            FROM app.department
            WHERE code = 'DM'
        ),
        (
            SELECT study_form_id
            FROM ref.study_form
            WHERE code = 'FULL_TIME'
        ),
        'УД-26-01',
        2026,
        2030
    );


COMMIT;