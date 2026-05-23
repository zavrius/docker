/*
 * Данный скрипт разработан
 * в компании Диасофт
 * для предварительного показа функционала
 * продукта Digital Q.DataBase
 * посредством соединения через протокол TDS (MSSQL)
 *
 * Адаптирован для PostgreSQL (PL/pgSQL)
 */

-- =========================================
-- Шаг 1. Проверка подключения и системного слоя
-- =========================================

-- Получение информации о версии и типе СУБД
SELECT version() AS VersionInfo;

-- Определение текущей базы данных
SELECT current_database() AS CurrentDatabase;

-- Определение текущей схемы
SELECT current_schema() AS CurrentSchema;

-- Просмотр системных объектов (аналог sys.objects)
SELECT 
    table_name AS name,
    table_schema || '.' || table_name AS object_id,
    'TABLE' AS type_desc
FROM information_schema.tables
WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
LIMIT 10;


-- =========================================
-- Шаг 2. Подготовка окружения
-- =========================================

-- Установка формата дат (в PostgreSQL через конфигурацию)
SET datestyle = 'DMY';

-- Удаление объектов, если они уже существуют
DROP FUNCTION IF EXISTS get_sales_report(DATE, DATE) CASCADE;
DROP FUNCTION IF EXISTS calculate_manager_bonus(DECIMAL) CASCADE;
DROP TABLE IF EXISTS sales CASCADE;


-- =========================================
-- Шаг 3. Создание прикладной таблицы
-- =========================================

CREATE TABLE sales (
    sale_id SERIAL PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    sale_date DATE DEFAULT CURRENT_DATE,
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    total_amount DECIMAL(12,2) GENERATED ALWAYS AS (quantity * unit_price) STORED
);

-- Создаём индекс для быстрой фильтрации по дате
CREATE INDEX idx_sales_date ON sales (sale_date);


-- =========================================
-- Шаг 4. Проверка созданного объекта через метаданные
-- =========================================

-- Проверка наличия таблицы через информацию о схемах
SELECT 
    'sales'::regclass::oid AS sales_object_id;

-- Проверка таблицы через системный каталог
SELECT 
    relname AS name,
    CASE relkind
        WHEN 'r' THEN 'TABLE'
        WHEN 'v' THEN 'VIEW'
        WHEN 'p' THEN 'PARTITIONED TABLE'
    END AS type_desc
FROM pg_class
WHERE relname = 'sales';

-- Проверка структуры таблицы через INFORMATION_SCHEMA
SELECT 
    column_name,
    data_type
FROM information_schema.columns
WHERE table_name = 'sales'
ORDER BY ordinal_position;


-- =========================================
-- Шаг 5. Заполнение тестовыми данными
-- =========================================

INSERT INTO sales (product_name, sale_date, quantity, unit_price) VALUES
    ('Ноутбук ASUS VivoBook', '15.01.2024', 2, 45000.00),
    ('Мышь беспроводная', '18.01.2024', 5, 1200.00),
    ('Монитор 24"', '22.01.2024', 1, 18000.00),
    ('Клавиатура механическая', '15.02.2024', 3, 3500.00),
    ('Ноутбук Lenovo IdeaPad', '28.02.2024', 1, 52000.00),
    ('Коврик для мыши', '05.03.2024', 10, 500.00);

-- Просмотр загруженных данных
SELECT *
FROM sales
ORDER BY sale_id;


-- =========================================
-- Шаг 6. Создание процедуры анализа продаж
-- =========================================

CREATE OR REPLACE FUNCTION get_sales_report(
    p_start_date DATE,
    p_end_date DATE
)
RETURNS TABLE(
    metric_name TEXT,
    metric_value TEXT
) AS $$
DECLARE
    total_sales_count BIGINT;
    total_revenue DECIMAL;
    avg_check DECIMAL;
    max_sale DECIMAL;
    min_sale DECIMAL;
BEGIN
    -- Общая статистика по периоду
    SELECT 
        COUNT(*),
        SUM(total_amount),
        AVG(total_amount),
        MAX(total_amount),
        MIN(total_amount)
    INTO 
        total_sales_count,
        total_revenue,
        avg_check,
        max_sale,
        min_sale
    FROM sales
    WHERE sale_date BETWEEN p_start_date AND p_end_date;
    
    -- Вывод общей статистики
    RETURN QUERY
    SELECT 'Количество продаж'::TEXT, total_sales_count::TEXT
    UNION ALL
    SELECT 'Общая выручка'::TEXT, total_revenue::TEXT
    UNION ALL
    SELECT 'Средний чек'::TEXT, avg_check::TEXT
    UNION ALL
    SELECT 'Максимальная продажа'::TEXT, max_sale::TEXT
    UNION ALL
    SELECT 'Минимальная продажа'::TEXT, min_sale::TEXT;
    
    -- Разделитель для лучшего отображения
    RETURN NEXT;
    RETURN QUERY SELECT '--- Детализация по товарам ---'::TEXT, ''::TEXT;
    
    -- Детализация по товарам
    RETURN QUERY
    SELECT 
        product_name::TEXT,
        'Кол-во: ' || SUM(quantity) || ', Сумма: ' || SUM(total_amount) || 
        ', Доля: ' || TO_CHAR(SUM(total_amount) * 100.0 / 
            (SELECT SUM(total_amount) FROM sales WHERE sale_date BETWEEN p_start_date AND p_end_date), 'FM999.00') || '%'
    FROM sales
    WHERE sale_date BETWEEN p_start_date AND p_end_date
    GROUP BY product_name
    ORDER BY SUM(total_amount) DESC;
    
    -- Разделитель
    RETURN NEXT;
    RETURN QUERY SELECT '--- Продажи по месяцам ---'::TEXT, ''::TEXT;
    
    -- Продажи по месяцам
    RETURN QUERY
    SELECT 
        TO_CHAR(DATE_TRUNC('month', sale_date), 'YYYY-MM')::TEXT,
        'Кол-во продаж: ' || COUNT(*) || ', Выручка: ' || SUM(total_amount)::TEXT
    FROM sales
    WHERE sale_date BETWEEN p_start_date AND p_end_date
    GROUP BY DATE_TRUNC('month', sale_date)
    ORDER BY metric_name;
END;
$$ LANGUAGE plpgsql;


-- =========================================
-- Шаг 7. Создание процедуры расчёта бонусов
-- =========================================

CREATE OR REPLACE FUNCTION calculate_manager_bonus(
    p_target_amount DECIMAL(10,2) DEFAULT 100000
)
RETURNS TABLE(
    month TEXT,
    actual_revenue DECIMAL,
    target_amount DECIMAL,
    status TEXT,
    bonus DECIMAL
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        TO_CHAR(DATE_TRUNC('month', s.sale_date), 'YYYY-MM')::TEXT AS month,
        SUM(s.total_amount) AS actual_revenue,
        p_target_amount AS target_amount,
        CASE
            WHEN SUM(s.total_amount) >= p_target_amount THEN 'План выполнен'::TEXT
            ELSE 'План не выполнен'::TEXT
        END AS status,
        CASE
            WHEN SUM(s.total_amount) >= p_target_amount THEN SUM(s.total_amount) * 0.05
            ELSE 0
        END AS bonus
    FROM sales s
    GROUP BY DATE_TRUNC('month', s.sale_date)
    ORDER BY month;
END;
$$ LANGUAGE plpgsql;


-- =========================================
-- Шаг 8. Проверка созданных процедур через метаданные
-- =========================================

SELECT 
    proname AS name,
    'FUNCTION' AS type_desc
FROM pg_proc
WHERE proname IN ('get_sales_report', 'calculate_manager_bonus')
ORDER BY proname;


-- =========================================
-- Шаг 9. Демонстрация прикладной логики
-- =========================================

-- Анализ продаж за первый квартал 2024 года
SELECT * FROM get_sales_report('01.01.2024', '31.03.2024');

-- Расчёт бонусов менеджеров (с кастомной плановой суммой)
SELECT * FROM calculate_manager_bonus(50000);

-- Расчёт бонусов менеджеров (с плановой суммой по умолчанию 100000)
SELECT * FROM calculate_manager_bonus();

-- Дополнительная аналитика по демонстрационному периоду
SELECT 
    'Март 2024' AS period,
    COUNT(*) AS sales_count,
    COALESCE(SUM(total_amount), 0) AS revenue
FROM sales
WHERE sale_date >= '01.03.2024'
  AND sale_date < '01.04.2024';


-- =========================================
-- Шаг 10. Очистка окружения (опционально)
-- =========================================

-- Раскомментируйте для очистки:
/*
DROP FUNCTION IF EXISTS get_sales_report(DATE, DATE) CASCADE;
DROP FUNCTION IF EXISTS calculate_manager_bonus(DECIMAL) CASCADE;
DROP TABLE IF EXISTS sales CASCADE;
*/
