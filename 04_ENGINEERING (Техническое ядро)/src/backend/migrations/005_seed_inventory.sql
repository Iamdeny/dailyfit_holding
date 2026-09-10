INSERT INTO inventory (
    dark_store_id,
    product_id,
    quantity,
    reserved_quantity
)
SELECT
    ds.id,
    p.id,
    CASE p.name
        WHEN 'Пицца Маргарита' THEN 20
        WHEN 'Бургер Чизбургер' THEN 15
        WHEN 'Поке с лососем' THEN 10
        ELSE 0
    END,
    0
FROM dark_stores ds
CROSS JOIN products p
WHERE ds.name = 'DailyFood Dark Store #1'
  AND p.name IN (
      'Пицца Маргарита',
      'Бургер Чизбургер',
      'Поке с лососем'
  )
  AND NOT EXISTS (
      SELECT 1
      FROM inventory i
      WHERE i.dark_store_id = ds.id
        AND i.product_id = p.id
  );