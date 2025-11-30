CREATE TABLE IF NOT EXISTS customer (
    customer_id INT PRIMARY KEY,
    first_name VARCHAR(255),
    last_name VARCHAR(255),
    gender VARCHAR(50),
    DOB DATE,
    job_title VARCHAR(255),
    job_industry_category VARCHAR(255),
    wealth_segment VARCHAR(100),
    deceased_indicator VARCHAR(10),
    owns_car VARCHAR(10),
    address VARCHAR(500),
    postcode VARCHAR(10),
    state VARCHAR(100),
    country VARCHAR(100),
    property_valuation INT
);

CREATE TABLE IF NOT EXISTS product (
    product_id INT PRIMARY KEY,
    brand VARCHAR(255),
    product_line VARCHAR(255),
    product_class VARCHAR(100),
    product_size VARCHAR(100),
    list_price DECIMAL(10, 2),
    standard_cost DECIMAL(10, 2)
);

CREATE TABLE IF NOT EXISTS orders (
    order_id INT PRIMARY KEY,
    customer_id INT NOT NULL,
    order_date DATE,
    online_order VARCHAR(10),
    order_status VARCHAR(100),
    FOREIGN KEY (customer_id) REFERENCES customer(customer_id)
);

CREATE TABLE IF NOT EXISTS order_items (
    order_item_id INT PRIMARY KEY,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity DECIMAL(10, 2),
    item_list_price_at_sale DECIMAL(10, 2),
    item_standard_cost_at_sale DECIMAL(10, 2),
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES product(product_id)
);


COPY customer FROM 'C:\mipt_DBases\customer.csv' WITH (FORMAT csv, DELIMITER ';', HEADER true)
COPY product FROM 'C:\mipt_DBases\product_fixed.csv' WITH (FORMAT csv, DELIMITER ',', HEADER true)
COPY orders FROM 'C:\mipt_DBases\orders_cleaned.csv' WITH (FORMAT csv, DELIMITER ',', HEADER true)
COPY order_items FROM 'C:\mipt_DBases\order_items_final.csv' WITH (FORMAT csv, DELIMITER ',', HEADER true)



-- ЗАПРОС 1: Вывести распределение клиентов по сферам деятельности, отсортировав результат по убыванию количества.

SELECT 
    job_industry_category,
    COUNT(DISTINCT customer_id) as customer_count
FROM customer
WHERE job_industry_category IS NOT NULL
    AND job_industry_category != ''
GROUP BY job_industry_category
ORDER BY customer_count DESC;



-- ЗАПРОС 2: Найти общую сумму дохода (list_price*quantity) по всем подтвержденным заказам 
-- за каждый месяц по сферам деятельности клиентов. Отсортировать по году, месяцу и сфере деятельности.

SELECT 
    EXTRACT(YEAR FROM o.order_date)::INT as year,
    EXTRACT(MONTH FROM o.order_date)::INT as month,
    c.job_industry_category,
    SUM(oi.item_list_price_at_sale * oi.quantity) as total_revenue
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
JOIN customer c ON o.customer_id = c.customer_id
WHERE o.order_status = 'Approved'
    AND c.job_industry_category IS NOT NULL
    AND c.job_industry_category != ''
GROUP BY 
    EXTRACT(YEAR FROM o.order_date),
    EXTRACT(MONTH FROM o.order_date),
    c.job_industry_category
ORDER BY year, month, job_industry_category;


-- ЗАПРОС 3: Вывести количество уникальных онлайн-заказов для всех брендов в рамках подтвержденных заказов 
-- клиентов из сферы IT. Включить бренды, у которых нет онлайн-заказов от IT-клиентов (количество 0).

SELECT 
    p.brand,
    COUNT(DISTINCT CASE 
        WHEN o.online_order = 'True' THEN o.order_id 
    END) as online_orders_count
FROM product p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o ON oi.order_id = o.order_idы
LEFT JOIN customer c ON o.customer_id = c.customer_id
WHERE o.order_status = 'Approved' 
    OR (o.order_id IS NULL)
    AND (c.job_industry_category = 'IT' OR c.job_industry_category IS NULL)
GROUP BY p.brand
ORDER BY online_orders_count DESC, p.brand;


-- ЗАПРОС 4а: (GROUP BY)
-- Найти по всем клиентам: сумму всех заказов (общего дохода), максимум, минимум и количество заказов, а также среднюю сумму заказа по каждому клиенту. 
-- Отсортировать результат по убыванию суммы всех заказов и количества заказов. 

SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    SUM(oi.item_list_price_at_sale * oi.quantity) as total_revenue,
    MAX(oi.item_list_price_at_sale * oi.quantity) as max_order_value,
    MIN(oi.item_list_price_at_sale * oi.quantity) as min_order_value,
    COUNT(DISTINCT o.order_id) as order_count,
    ROUND(AVG(oi.item_list_price_at_sale * oi.quantity), 2) as avg_order_value
FROM customer c
LEFT JOIN orders o ON c.customer_id = o.customer_id
LEFT JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_revenue DESC NULLS LAST, order_count DESC NULLS LAST;



-- ЗАПРОС 4b: (оконные функции)
-- Найти по всем клиентам: сумму всех заказов (общего дохода), максимум, минимум и количество заказов, а также среднюю сумму заказа по каждому клиенту. 
-- Отсортировать результат по убыванию суммы всех заказов и количества заказов. 

WITH customer_orders AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        oi.item_list_price_at_sale * oi.quantity as order_value
    FROM customer c
    LEFT JOIN orders o ON c.customer_id = o.customer_id
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
)
SELECT DISTINCT
    customer_id,
    first_name,
    last_name,
    SUM(order_value) OVER (PARTITION BY customer_id) as total_revenue,
    MAX(order_value) OVER (PARTITION BY customer_id) as max_order_value,
    MIN(order_value) OVER (PARTITION BY customer_id) as min_order_value,
    COUNT(CASE WHEN order_value IS NOT NULL THEN 1 END) 
        OVER (PARTITION BY customer_id) as order_count,
    ROUND(AVG(order_value) OVER (PARTITION BY customer_id), 2) as avg_order_value
FROM customer_orders
ORDER BY total_revenue DESC NULLS LAST, order_count DESC NULLS LAST;


-- ЗАПРОС 5: Найти имена и фамилии клиентов с топ-3 минимальной и топ-3 максимальной суммой транзакций
-- за весь период (учесть клиентов, у которых нет заказов, приняв их сумму транзакций за 0).

WITH customer_revenue AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        COALESCE(SUM(oi.item_list_price_at_sale * oi.quantity), 0) as total_revenue
    FROM customer c
    LEFT JOIN orders o ON c.customer_id = o.customer_id
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY c.customer_id, c.first_name, c.last_name
),
min_top_3 AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        total_revenue,
        'min' as type
    FROM customer_revenue
    ORDER BY total_revenue ASC
    LIMIT 3
),
max_top_3 AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        total_revenue,
        'max' as type
    FROM customer_revenue
    ORDER BY total_revenue DESC
    LIMIT 3
)
SELECT 
    first_name,
    last_name,
    total_revenue,
    type
FROM (
    SELECT * FROM min_top_3
    UNION ALL
    SELECT * FROM max_top_3
) combined
ORDER BY type DESC, total_revenue;


-- ЗАПРОС 6: Вывести только вторые транзакции клиентов (если они есть) с помощью оконных функций.
-- Если у клиента меньше двух транзакций, он не должен попасть в результат.

WITH ranked_orders AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        o.order_id,
        o.order_date,
        oi.item_list_price_at_sale * oi.quantity as order_value,
        ROW_NUMBER() OVER (PARTITION BY c.customer_id ORDER BY o.order_date) as order_rank
    FROM customer c
    JOIN orders o ON c.customer_id = o.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
)
SELECT 
    customer_id,
    first_name,
    last_name,
    order_id,
    order_date,
    order_value
FROM ranked_orders
WHERE order_rank = 2
ORDER BY customer_id;



-- ЗАПРОС 7: Вывести имена, фамилии и профессии клиентов, а также длительность максимального интервала 
-- (в днях) между двумя последовательными заказами. Исключить клиентов, у которых только один или меньше заказов.

WITH ordered_dates AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        c.job_title,
        o.order_date,
        LAG(o.order_date) OVER (PARTITION BY c.customer_id ORDER BY o.order_date) as prev_order_date,
        ROW_NUMBER() OVER (PARTITION BY c.customer_id ORDER BY o.order_date) as order_rank
    FROM customer c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'Approved'
),
intervals AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        job_title,
        (order_date::DATE - prev_order_date::DATE)::INT as interval_days,
        MAX(order_rank) OVER (PARTITION BY customer_id) as max_rank
    FROM ordered_dates
    WHERE prev_order_date IS NOT NULL
)
SELECT 
    customer_id,
    first_name,
    last_name,
    job_title,
    MAX(interval_days) as max_interval_days
FROM intervals
WHERE max_rank >= 2
GROUP BY customer_id, first_name, last_name, job_title
HAVING MAX(interval_days) IS NOT NULL
ORDER BY max_interval_days DESC;


-- ЗАПРОС 8: Найти топ-5 клиентов (по общему доходу) в каждом сегменте благосостояния (wealth_segment). 
-- Вывести имя, фамилию, сегмент и общий доход. Если в сегменте менее 5 клиентов, вывести всех.

WITH customer_segment_revenue AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        c.wealth_segment,
        SUM(oi.item_list_price_at_sale * oi.quantity) as total_revenue
    FROM customer c
    LEFT JOIN orders o ON c.customer_id = o.customer_id
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY c.customer_id, c.first_name, c.last_name, c.wealth_segment
),
ranked_by_segment AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        wealth_segment,
        total_revenue,
        ROW_NUMBER() OVER (PARTITION BY wealth_segment ORDER BY total_revenue DESC) as segment_rank
    FROM customer_segment_revenue
)
SELECT 
    first_name,
    last_name,
    wealth_segment,
    ROUND(total_revenue, 2) as total_revenue,
    segment_rank
FROM ranked_by_segment
WHERE segment_rank <= 5
ORDER BY wealth_segment, segment_rank;







