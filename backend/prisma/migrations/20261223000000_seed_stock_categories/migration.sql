INSERT INTO "StockCategory" (
    "id",
    "name",
    "nameKey",
    "description",
    "imageUrl",
    "updatedAt"
)
VALUES
    (gen_random_uuid()::text, 'Металлопрокат', 'металлопрокат', 'Трубы, листы, балки и профильный прокат для объектов.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'ВУС, ППУ и ПИ', 'вус, ппу и пи', 'Изоляция и трубы для инженерных сетей.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Арматура', 'арматура', 'Арматурный прокат для железобетонных конструкций.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Рельсы', 'рельсы', 'Рельсовый прокат для промышленных задач.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Балка', 'балка', 'Двутавры и балки для несущих конструкций.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Детали трубопроводов', 'детали трубопроводов', 'Отводы, переходы, тройники и фасонный прокат.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Спецтрубы', 'спецтрубы', 'Специальные трубы и полимерные системы.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Трубы малого диаметра', 'трубы малого диаметра', 'Трубный прокат для инженерных и производственных задач.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Промышленное и б/у сырьё', 'промышленное и б/у сырьё', 'Трубы б/у, лом и материалы вторичного рынка.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Шпунт', 'шпунт', 'Шпунтовой прокат для котлованов и укрепления грунта.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Скользящие опоры', 'скользящие опоры', 'Опоры и элементы для прокладки трубопроводов.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Труба электросварная', 'труба электросварная', 'Стальные электросварные трубы для строительства и производства.', '', CURRENT_TIMESTAMP),
    (gen_random_uuid()::text, 'Труба б/у', 'труба б/у', 'Лежалые и восстановленные трубы для строительных задач.', '', CURRENT_TIMESTAMP)
ON CONFLICT ("nameKey") DO NOTHING;
