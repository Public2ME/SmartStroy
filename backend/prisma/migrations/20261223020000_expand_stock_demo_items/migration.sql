DROP TABLE IF EXISTS "_StockDemoItems";

CREATE TEMP TABLE "_StockDemoItems" AS
WITH category_templates (
    "categoryNameKey",
    "namePrefix",
    "nameSuffix",
    "parameterKey",
    "parameterUnit",
    "parameterValues",
    "brand",
    "standard",
    "unit"
) AS (
    VALUES
        ('металлопрокат', 'Демо: лист горячекатаный ', ' мм', 'Толщина', 'мм', ARRAY['4', '2', '3', '5', '6', '8', '10', '12', '16', '20']::text[], 'Ст3сп', 'ГОСТ 19903-2015', 'т'),
        ('вус, ппу и пи', 'Демо: труба с ВУС-изоляцией ', ' мм', 'Диаметр', 'мм', ARRAY['325', '57', '76', '89', '108', '159', '219', '273', '426', '530']::text[], 'Сталь 20', 'ГОСТ 10704-91', 'м'),
        ('арматура', 'Демо: арматура А500С ', ' мм', 'Диаметр', 'мм', ARRAY['12', '6', '8', '10', '14', '16', '18', '20', '22', '25']::text[], 'А500С', 'ГОСТ 34028-2016', 'т'),
        ('рельсы', 'Демо: рельс ', '', 'Типоразмер', '', ARRAY['Р-65', 'Р-18', 'Р-24', 'Р-33', 'Р-38', 'Р-43', 'Р-50', 'Р-60', 'Р-75', 'Р-80']::text[], 'Сталь марки 76Ф', 'ГОСТ 51685-2013', 'т'),
        ('балка', 'Демо: балка двутавровая ', '', 'Типоразмер', '', ARRAY['20Б1', '10Б1', '12Б1', '14Б1', '16Б1', '18Б1', '25Б1', '30Б1', '35Б1', '40Б1']::text[], 'С245', 'ГОСТ 26020-83', 'т'),
        ('детали трубопроводов', 'Демо: отвод стальной 90 градусов Ду', '', 'Диаметр условный', 'мм', ARRAY['100', '50', '65', '80', '125', '150', '200', '250', '300', '350']::text[], 'Сталь 20', 'ГОСТ 17375-2001', 'шт.'),
        ('спецтрубы', 'Демо: труба профильная ', ' мм', 'Сечение', 'мм', ARRAY['60x40x3', '20x20x2', '25x25x2', '30x20x2', '40x20x2', '40x40x3', '50x25x2', '50x50x3', '60x40x2', '80x40x3']::text[], 'Сталь 3', 'ГОСТ 8645-68', 'м'),
        ('трубы малого диаметра', 'Демо: труба стальная Ду', '', 'Диаметр', 'мм', ARRAY['25', '10', '15', '20', '32', '40', '50', '57', '76', '89']::text[], 'Сталь 20', 'ГОСТ 3262-75', 'м'),
        ('промышленное и б/у сырьё', 'Демо: труба б/у ', ' мм', 'Диаметр и стенка', 'мм', ARRAY['219x6', '108x4', '133x4', '159x5', '219x8', '273x7', '325x8', '426x8', '530x8', '630x10']::text[], 'Б/у', 'ТУ поставщика', 'м'),
        ('шпунт', 'Демо: шпунт Ларсена ', '', 'Профиль', '', ARRAY['Л5-УМ', 'Л4', 'Л5', 'Л5-У', 'Л6', 'Л7', 'ЛК-1', 'ЛК-2', 'VL 603', 'VL 604']::text[], 'Ст3сп', 'ГОСТ 4781-85', 'т'),
        ('скользящие опоры', 'Демо: опора скользящая ', ' мм', 'Диаметр', 'мм', ARRAY['325', '57', '76', '89', '108', '159', '219', '273', '426', '530']::text[], 'Сталь 20', 'ОСТ 36-146-88', 'шт.'),
        ('труба электросварная', 'Демо: труба электросварная ', ' мм', 'Диаметр и стенка', 'мм', ARRAY['219x6', '89x4', '108x4', '133x4', '159x4', '273x6', '325x6', '426x7', '530x8', '630x8']::text[], 'Сталь 20', 'ГОСТ 10704-91', 'м'),
        ('труба б/у', 'Демо: труба б/у ', ' мм', 'Диаметр и стенка', 'мм', ARRAY['530x8', '108x4', '133x4', '159x5', '219x6', '273x7', '325x8', '426x8', '630x10', '720x10']::text[], 'Б/у', 'ТУ поставщика', 'м')
),
products AS (
    SELECT
        category."id" AS "categoryId",
        template."categoryNameKey",
        variant.ordinality::integer AS "variant",
        template."namePrefix" || variant.value || template."nameSuffix" AS "name",
        template."unit",
        jsonb_build_object(
            template."parameterKey",
            variant.value,
            'Марка',
            template."brand",
            'Стандарт',
            template."standard"
        ) AS "attributes",
        CASE
            WHEN template."parameterUnit" = '' THEN '{}'::jsonb
            ELSE jsonb_build_object(
                template."parameterKey",
                template."parameterUnit"
            )
        END AS "attributeUnits"
    FROM category_templates AS template
    JOIN "StockCategory" AS category
        ON category."nameKey" = template."categoryNameKey"
    CROSS JOIN LATERAL unnest(template."parameterValues")
        WITH ORDINALITY AS variant(value, ordinality)
),
serialized AS (
    SELECT
        product.*,
        encode(
            sha256(
                convert_to(
                    '{"categoryId":' || to_json(product."categoryId")::text ||
                    ',"name":' || to_json(
                        lower(translate(
                            product."name",
                            'АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ',
                            'абвгдеёжзийклмнопрстуфхцчшщъыьэюя'
                        ))
                    )::text ||
                    ',"unit":' || to_json(product."unit")::text ||
                    ',"attributes":{' || COALESCE((
                        SELECT string_agg(
                            to_json(attribute.key)::text || ':' || attribute.value::text,
                            ',' ORDER BY CASE attribute.key
                                WHEN 'Диаметр' THEN 1
                                WHEN 'Диаметр и стенка' THEN 2
                                WHEN 'Диаметр условный' THEN 3
                                WHEN 'Марка' THEN 4
                                WHEN 'Профиль' THEN 5
                                WHEN 'Сечение' THEN 6
                                WHEN 'Стандарт' THEN 7
                                WHEN 'Типоразмер' THEN 8
                                WHEN 'Толщина' THEN 9
                            END
                        )
                        FROM jsonb_each(product."attributes") AS attribute
                    ), '') || '}' ||
                    CASE
                        WHEN product."attributeUnits" = '{}'::jsonb THEN ''
                        ELSE ',"attributeUnits":{' || COALESCE((
                            SELECT string_agg(
                                to_json(attribute_unit.key)::text || ':' || attribute_unit.value::text,
                                ',' ORDER BY attribute_unit.key
                            )
                            FROM jsonb_each(product."attributeUnits") AS attribute_unit
                        ), '') || '}'
                    END ||
                    '}',
                    'UTF8'
                )
            ),
            'hex'
        ) AS "identityKey"
    FROM products AS product
)
SELECT
    "categoryId",
    "categoryNameKey",
    "variant",
    "name",
    "unit",
    "attributes",
    "attributeUnits",
    "identityKey"
FROM serialized;

UPDATE "StockItem" AS item
SET
    "identityKey" = sample."identityKey",
    "attributes" = sample."attributes",
    "attributeUnits" = sample."attributeUnits",
    "updatedAt" = CURRENT_TIMESTAMP
FROM "_StockDemoItems" AS sample
WHERE sample."variant" = 1
  AND item."categoryId" = sample."categoryId"
  AND item."name" = sample."name"
  AND NOT EXISTS (
      SELECT 1
      FROM "StockItem" AS existing
      WHERE existing."identityKey" = sample."identityKey"
        AND existing."id" <> item."id"
  );

INSERT INTO "StockItem" (
    "id",
    "identityKey",
    "categoryId",
    "name",
    "unit",
    "quantity",
    "attributes",
    "attributeUnits",
    "updatedAt"
)
SELECT
    gen_random_uuid()::text,
    sample."identityKey",
    sample."categoryId",
    sample."name",
    sample."unit",
    0,
    sample."attributes",
    sample."attributeUnits",
    CURRENT_TIMESTAMP
FROM "_StockDemoItems" AS sample
WHERE NOT EXISTS (
    SELECT 1
    FROM "StockItem" AS existing
    WHERE existing."categoryId" = sample."categoryId"
      AND existing."name" = sample."name"
)
ON CONFLICT ("identityKey") DO NOTHING;

DROP TABLE "_StockDemoItems";
