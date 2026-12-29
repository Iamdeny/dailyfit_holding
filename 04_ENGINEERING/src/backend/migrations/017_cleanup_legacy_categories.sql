-- Переносим 8 первоначальных товаров из старых категорий в новые разделы "Самокат"
UPDATE products SET category_id = (SELECT id FROM categories WHERE name = 'Готовая еда')
WHERE category_id IN (SELECT id FROM categories WHERE name IN ('Бургеры', 'Пицца', 'Боулы'));

UPDATE products SET category_id = (SELECT id FROM categories WHERE name = 'Молоко, яйца, сыр')
WHERE category_id IN (SELECT id FROM categories WHERE name IN ('Молочка', 'Сыры'));

UPDATE products SET category_id = (SELECT id FROM categories WHERE name = 'Хлеб и выпечка')
WHERE category_id IN (SELECT id FROM categories WHERE name IN ('Выпечка'));

UPDATE products SET category_id = (SELECT id FROM categories WHERE name = 'Овощи и фрукты')
WHERE category_id IN (SELECT id FROM categories WHERE name IN ('Фрукты'));

-- Удаляем старые дублирующие категории
DELETE FROM categories
WHERE name IN ('Молочка', 'Выпечка', 'Бургеры', 'Пицца', 'Сыры', 'Боулы', 'Фрукты');
