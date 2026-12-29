-- 1. Расширяем categories и products для витрины "Самокат" и интеграции с 1С / СБИС / Эвотор
ALTER TABLE categories
    ADD COLUMN IF NOT EXISTS sort_order INTEGER NOT NULL DEFAULT 100,
    ADD COLUMN IF NOT EXISTS image_url TEXT NOT NULL DEFAULT '';

ALTER TABLE products
    ADD COLUMN IF NOT EXISTS external_id TEXT,
    ADD COLUMN IF NOT EXISTS barcode TEXT NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS old_price NUMERIC(12, 2),
    ADD COLUMN IF NOT EXISTS unit TEXT NOT NULL DEFAULT '1 шт',
    ADD COLUMN IF NOT EXISTS brand TEXT NOT NULL DEFAULT '';

CREATE UNIQUE INDEX IF NOT EXISTS uq_products_external_id
    ON products(external_id) WHERE external_id IS NOT NULL AND external_id <> '';

CREATE INDEX IF NOT EXISTS idx_products_barcode
    ON products(barcode) WHERE barcode <> '';

-- 2. Создаём 12 категорий в стиле "Самокат"
INSERT INTO categories (name, sort_order) VALUES
    ('Акции', 10),
    ('Выгодная полка', 20),
    ('Готовая еда', 30),
    ('Овощи и фрукты', 40),
    ('Молоко, яйца, сыр', 50),
    ('Хлеб и выпечка', 60),
    ('Мясо и рыба', 70),
    ('Заморозка', 80),
    ('Вода и напитки', 90),
    ('Сладкое', 100),
    ('Снеки', 110),
    ('Бакалея', 120)
ON CONFLICT (name) DO UPDATE SET sort_order = EXCLUDED.sort_order;

-- 3. Генерируем 360 реалистичных товарных позиций (по 30 в каждой из 12 категорий) с ценами г. Мирный и кодами 1С
DO $$
DECLARE
    cat_rec RECORD;
    i INT;
    seq INT := 1;
    base_names TEXT[];
    brands TEXT[];
    units TEXT[];
    base_price NUMERIC(12,2);
    calc_price NUMERIC(12,2);
    calc_old_price NUMERIC(12,2);
    p_name TEXT;
    p_brand TEXT;
    p_unit TEXT;
    p_ext_id TEXT;
    p_barcode TEXT;
    p_img TEXT;
BEGIN
    FOR cat_rec IN SELECT id, name FROM categories ORDER BY sort_order LOOP
        CASE cat_rec.name
            WHEN 'Акции' THEN
                base_names := ARRAY['Кофе молотый Жокей Классический', 'Масло сливочное Крестьянское 82.5%', 'Сыр Российский фасованный', 'Пельмени Сибирские отборные', 'Шоколад молочный с фундуком', 'Сок яблочный осветлённый', 'Чай чёрный листовой Цейлон', 'Колбаса Докторская ГОСТ', 'Макароны Спагетти твердые сорта', 'Йогурт питьевой клубничный'];
                brands := ARRAY['Северокат Выгода', 'Мирнинский молочный', 'Алмазный край', 'Сибирский гурман', 'Якутские традиции'];
                units := ARRAY['250 г', '180 г', '200 г', '800 г', '100 г', '1 л', '200 г', '400 г', '450 г', '290 г'];
                base_price := 149.00;
                p_img := 'https://severokat.ru';
            WHEN 'Выгодная полка' THEN
                base_names := ARRAY['Сахар-песок белый', 'Соль поваренная пищевая', 'Крупа гречневая ядрица', 'Рис круглозёрный шлифованный', 'Масло подсолнечное рафинированное', 'Мука пшеничная высший сорт', 'Чай чёрный пакетированный 25 пак.', 'Вермишель яичная', 'Горох колотый шлифованный', 'Овсяные хлопья Геркулес'];
                brands := ARRAY['Северокат Базовый', 'Народная марка', 'Алтайская сказка', 'Увелка', 'Макфа'];
                units := ARRAY['1 кг', '1 кг', '800 г', '800 г', '1 л', '2 кг', '50 г', '400 г', '800 г', '500 г'];
                base_price := 89.00;
                p_img := 'https://severokat.ru';
            WHEN 'Готовая еда' THEN
                base_names := ARRAY['Бургер Чизбургер фирменный', 'Пицца Маргарита на тонком тесте', 'Поке с лососем и авокадо', 'Салат Цезарь с курицей гриль', 'Ролл Филадельфия классик', 'Сэндвич с ветчиной и сыром', 'Котлета по-киевски с пюре', 'Паста Карбонара с беконом', 'Блинчики с мясом 2 шт.', 'Сырники творожные со сметаной'];
                brands := ARRAY['Северокат Кухня', 'Шеф Мирный', 'Свежий выбор'];
                units := ARRAY['280 г', '450 г', '320 г', '220 г', '240 г', '190 г', '350 г', '300 г', '200 г', '210 г'];
                base_price := 290.00;
                p_img := 'https://unsplash.com';
            WHEN 'Овощи и фрукты' THEN
                base_names := ARRAY['Яблоки Гала свежие', 'Бананы спелые отборные', 'Томаты сливовидные', 'Огурцы среднеплодные гладкие', 'Картофель мытый отборный', 'Морковь мытая сладкая', 'Лук репчатый золотистый', 'Перец сладкий красный', 'Апельсины сочные', 'Зелень укроп и петрушка микс'];
                brands := ARRAY['Свежий урожай', 'Теплицы Якутии', 'Фруктовый сад'];
                units := ARRAY['1 кг', '1 кг', '500 г', '500 г', '1 кг', '1 кг', '1 кг', '500 г', '1 кг', '100 г'];
                base_price := 185.00;
                p_img := 'https://severokat.ru';
            WHEN 'Молоко, яйца, сыр' THEN
                base_names := ARRAY['Молоко пастеризованное 3.2%', 'Молоко отборное 2.5%', 'Яйцо куриное С1', 'Творог рассыпчатый 5%', 'Сметана 20% густая', 'Кефир 2.5% свежий', 'Сыр Голландский брусок', 'Сыр Моцарелла для пиццы', 'Ряженка термостатная 4%', 'Масло сливочное Традиционное'];
                brands := ARRAY['Мирнинский молочный', 'Простоквашино', 'ЭкоНива', 'Село Зелёное'];
                units := ARRAY['1 л', '1 л', '10 шт', '200 г', '300 г', '1 л', '200 г', '250 г', '450 г', '180 г'];
                base_price := 135.00;
                p_img := 'https://severokat.ru';
            WHEN 'Хлеб и выпечка' THEN
                base_names := ARRAY['Хлеб Мирнинский пшеничный', 'Батон Нарезной классический', 'Хлеб Бородинский заварной', 'Круассан сливочный свежий', 'Лаваш армянский тонкий', 'Булочка с корицей и глазурью', 'Лепёшка тандырная', 'Слойка с яблоком и корицей', 'Хлеб зерновой с семечками', 'Багет французский хрустящий'];
                brands := ARRAY['Мирнинский хлебозавод', 'Пекарня Северокат', 'Каравай'];
                units := ARRAY['450 г', '400 г', '350 г', '85 г', '200 г', '110 г', '300 г', '100 г', '380 г', '250 г'];
                base_price := 72.00;
                p_img := 'https://severokat.ru';
            WHEN 'Мясо и рыба' THEN
                base_names := ARRAY['Филе грудки цыплёнка охлаждённое', 'Фарш домашний свино-говяжий', 'Стейк лосося охлаждённый', 'Омуль якутский слабосолёный', 'Сосиски Молочные ГОСТ', 'Бедро цыплёнка без кости', 'Говядина мякоть для тушения', 'Форель радужная филе-кусок', 'Грудинка копчёно-варёная', 'Котлеты куриные рубленые'];
                brands := ARRAY['Якутские деликатесы', 'Петелинка', 'Мираторг', 'Рыбный край'];
                units := ARRAY['600 г', '500 г', '300 г', '250 г', '420 г', '700 г', '500 г', '200 г', '350 г', '450 г'];
                base_price := 380.00;
                p_img := 'https://unsplash.com';
            WHEN 'Заморозка' THEN
                base_names := ARRAY['Пельмени Домашние ручной лепки', 'Вареники с картофелем и грибами', 'Котлеты из говядины классические', 'Брокколи соцветия свежемороженые', 'Смесь овощная Мексиканская', 'Мороженое Пломбир на сливках', 'Ягода брусника северная', 'Пицца Пепперони замороженная', 'Наггетсы куриные хрустящие', 'Креветки королевские варёно-мороженые'];
                brands := ARRAY['Сибирская коллекция', '4 Сезона', 'Коровка из Кореновки', 'Дары Севера'];
                units := ARRAY['800 г', '450 г', '480 г', '400 г', '400 г', '450 г', '300 г', '380 г', '300 г', '500 г'];
                base_price := 260.00;
                p_img := 'https://unsplash.com';
            WHEN 'Вода и напитки' THEN
                base_names := ARRAY['Вода питьевая негазированная', 'Вода минеральная лечебно-столовая', 'Морс брусничный натуральный', 'Сок апельсиновый 100%', 'Лимонад Тархун классический', 'Чай холодный зелёный с лимоном', 'Напиток газированный Кола', 'Нектар вишнёвый с мякотью', 'Квас хлебный живого брожения', 'Энергетический напиток ягодный'];
                brands := ARRAY['Святой Источник', 'Якутский морс', 'Добрый', 'Черноголовка'];
                units := ARRAY['1.5 л', '1.5 л', '1 л', '1 л', '0.5 л', '0.5 л', '1 л', '1 л', '1.5 л', '0.45 л'];
                base_price := 95.00;
                p_img := 'https://severokat.ru';
            WHEN 'Сладкое' THEN
                base_names := ARRAY['Шоколад молочный классический', 'Печенье овсяное с изюмом', 'Конфеты Птичье молоко', 'Вафли сливочные хрустящие', 'Зефир ванильный воздушный', 'Пастила яблочная натуральная', 'Пряники тульские с начинкой', 'Пирожное Медовик домашний', 'Мармелад жевательный фруктовый', 'Паста шоколадно-ореховая'];
                brands := ARRAY['Алёнка', 'Яшкино', 'Рот Фронт', 'Ударница'];
                units := ARRAY['90 г', '300 г', '200 г', '200 г', '250 г', '180 г', '140 г', '150 г', '120 г', '350 г'];
                base_price := 115.00;
                p_img := 'https://severokat.ru';
            WHEN 'Снеки' THEN
                base_names := ARRAY['Чипсы картофельные со вкусом сметаны', 'Орехи кешью жареные', 'Миндаль калифорнийский обжаренный', 'Сухарики ржаные с чесноком', 'Семечки подсолнечные отборные', 'Арахис солёный к напиткам', 'Кукурузные палочки сладкие', 'Хлебцы хрустящие гречневые', 'Фисташки жареные солёные', 'Смесь орехов и сухофруктов'];
                brands := ARRAY['Lays', 'Джаз', 'Семушка', 'Хрустим'];
                units := ARRAY['140 г', '150 г', '150 г', '100 г', '200 г', '180 г', '120 г', '100 г', '150 г', '200 г'];
                base_price := 140.00;
                p_img := 'https://severokat.ru';
            ELSE -- 'Бакалея'
                base_names := ARRAY['Макароны Пенне из твёрдых сортов', 'Рис басмати пропаренный', 'Кетчуп томатный классический', 'Майонез Провансаль 67%', 'Горошек зелёный консервированный', 'Кукуруза сладкая в зёрнах', 'Тушёнка говяжья высший сорт ГОСТ', 'Кофе растворимый сублимированный', 'Чай зелёный с жасмином', 'Соус соевый классический'];
                brands := ARRAY['Barilla', 'Heinz', 'Слобода', 'Бондюэль', 'Главпродукт'];
units := ARRAY['450 г', '800 г', '350 г', '400 г', '400 г', '340 г', '325 г', '95 г', '100 г', '250 мл'];
base_price := 155.00;
p_img := 'severokat.ru';
END CASE;
FOR i IN 1..30 LOOP
p_name := base_names[((i - 1) % array_length(base_names, 1)) + 1];
p_brand := brands[((i - 1) % array_length(brands, 1)) + 1];
p_unit := units[((i - 1) % array_length(units, 1)) + 1];
IF i > 10 THEN
p_name := p_name || ' (' || p_brand || ', ' || p_unit || ')';
ELSE
p_name := p_name || ', ' || p_unit;
END IF;
calc_price := ROUND((base_price + ((i * 17) % 140))::numeric, 2);
IF cat_rec.name = 'Акции' THEN
calc_old_price := ROUND((calc_price * 1.25)::numeric, 2);
ELSE
calc_old_price := NULL;
END IF;
p_ext_id := '1C-' || LPAD(seq::text, 5, '0');
p_barcode := '460700' || LPAD(seq::text, 7, '0');
INSERT INTO products (
name, description, price, old_price, image_url,
category_id, is_active, external_id, barcode, unit, brand
)
VALUES (
p_name,
'Свежий товар из даркстора Северокат (г. Мирный). Бренд: ' || p_brand || '. Фасовка: ' || p_unit || '.',
calc_price,
calc_old_price,
p_img,
cat_rec.id,
TRUE,
p_ext_id,
p_barcode,
p_unit,
p_brand
)
ON CONFLICT (external_id) WHERE external_id IS NOT NULL AND external_id <> ''
DO UPDATE SET
price = EXCLUDED.price,
old_price = EXCLUDED.old_price,
category_id = EXCLUDED.category_id,
unit = EXCLUDED.unit,
brand = EXCLUDED.brand,
updated_at = NOW();
seq := seq + 1;
END LOOP;
END LOOP;
END $$;
-- 4. Начисляем остатки по всем товарам на каждый активный даркстор г. Мирный
INSERT INTO inventory (dark_store_id, product_id, quantity, reserved_quantity)
SELECT ds.id, p.id, 40, 0
FROM dark_stores ds
CROSS JOIN products p
WHERE ds.is_active = TRUE
ON CONFLICT (dark_store_id, product_id)
DO UPDATE SET quantity = GREATEST(inventory.quantity, 40), updated_at = NOW();
