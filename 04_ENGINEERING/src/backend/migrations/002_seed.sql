INSERT INTO categories (name)
VALUES
    ('Пицца'),
    ('Бургеры'),
    ('Боулы')
ON CONFLICT (name) DO NOTHING;

INSERT INTO products (
    name,
    description,
    price,
    image_url,
    category_id
)
SELECT
    'Пицца Маргарита',
    'Сочные томаты, моцарелла и свежий базилик',
    590.00,
    'https://images.unsplash.com/photo-1574071318508-1cdbab80d002',
    id
FROM categories
WHERE name = 'Пицца'
  AND NOT EXISTS (
      SELECT 1
      FROM products
      WHERE name = 'Пицца Маргарита'
  );

INSERT INTO products (
    name,
    description,
    price,
    image_url,
    category_id
)
SELECT
    'Бургер Чизбургер',
    'Говяжья котлета, сыр чеддер, соленые огурчики и соус',
    450.00,
    'https://images.unsplash.com/photo-1568901346375-23c9450c58cd',
    id
FROM categories
WHERE name = 'Бургеры'
  AND NOT EXISTS (
      SELECT 1
      FROM products
      WHERE name = 'Бургер Чизбургер'
  );

INSERT INTO products (
    name,
    description,
    price,
    image_url,
    category_id
)
SELECT
    'Поке с лососем',
    'Свежий лосось, рис, авокадо, бобы эдамаме и соус понзу',
    680.00,
    'https://images.unsplash.com/photo-1546069901-ba9599a7e63c',
    id
FROM categories
WHERE name = 'Боулы'
  AND NOT EXISTS (
      SELECT 1
      FROM products
      WHERE name = 'Поке с лососем'
  );
