-- Минимальный учебный SQL для PostgreSQL 16 / pgAdmin 4.
-- Только для практики на тестовой базе. Без клавиатурного хука и маскировки.

BEGIN;

-- 1. Схема: первичные и внешние ключи.
CREATE TABLE IF NOT EXISTS Material (
    MaterialID serial PRIMARY KEY,
    Name_m text NOT NULL,
    Price numeric(10, 2) NOT NULL,
    NormaRashoda numeric(5, 2) DEFAULT 0
);

CREATE TABLE IF NOT EXISTS Product (
    ProductID serial PRIMARY KEY,
    Name_p text NOT NULL,
    Price numeric(10, 2) NOT NULL,
    Price_m numeric(10, 2) DEFAULT 0
);

CREATE TABLE IF NOT EXISTS Specification (
    SpecificationID serial PRIMARY KEY,
    ProductID int REFERENCES Product(ProductID) ON DELETE CASCADE,
    MaterialID int REFERENCES Material(MaterialID) ON DELETE CASCADE,
    Count_s numeric(5, 2) NOT NULL,
    UNIQUE (ProductID, MaterialID)
);

CREATE TABLE IF NOT EXISTS Customer (
    CustomerID serial PRIMARY KEY,
    Name_c text NOT NULL,
    Address text,
    Kontact text
);

CREATE TABLE IF NOT EXISTS Order_z (
    OrderID serial PRIMARY KEY,
    CustomerID int REFERENCES Customer(CustomerID) ON DELETE SET NULL,
    Date_o timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Status text DEFAULT 'В обработке',
    TotalPrice numeric(12, 2) DEFAULT 0
);

CREATE TABLE IF NOT EXISTS OrderItem (
    OrderItemID serial PRIMARY KEY,
    OrderID int REFERENCES Order_z(OrderID) ON DELETE CASCADE,
    ProductID int REFERENCES Product(ProductID) ON DELETE SET NULL,
    "Количество" int NOT NULL DEFAULT 1,
    UNIQUE (OrderID, ProductID)
);

-- 2. Функция расчёта суммы заказа.
CREATE OR REPLACE FUNCTION calculate_order_total(p_order_id int)
RETURNS numeric(12, 2) LANGUAGE sql AS $$
    SELECT COALESCE(SUM(p.Price * oi."Количество"), 0)::numeric(12, 2)
    FROM OrderItem oi
    LEFT JOIN Product p ON p.ProductID = oi.ProductID
    WHERE oi.OrderID = p_order_id;
$$;

-- 3. Сводка по клиентам за период [p_start, p_end).
CREATE OR REPLACE FUNCTION order_period_summary(p_start timestamp, p_end timestamp)
RETURNS TABLE (
    customer_name text,
    orders_count bigint,
    products_count bigint,
    total_amount numeric(12, 2),
    total_cost numeric(12, 2)
) LANGUAGE sql AS $$
    SELECT
        c.Name_c,
        COUNT(DISTINCT o.OrderID),
        COALESCE(SUM(oi."Количество"), 0)::bigint,
        COALESCE(SUM(oi."Количество" * p.Price), 0)::numeric(12, 2),
        COALESCE(SUM(oi."Количество" * p.Price_m), 0)::numeric(12, 2)
    FROM Order_z o
    JOIN Customer c ON c.CustomerID = o.CustomerID
    LEFT JOIN OrderItem oi ON oi.OrderID = o.OrderID
    LEFT JOIN Product p ON p.ProductID = oi.ProductID
    WHERE o.Date_o >= p_start AND o.Date_o < p_end
    GROUP BY c.Name_c
    ORDER BY c.Name_c;
$$;

-- 4. Процедура для вывода сводки через сообщения.
CREATE OR REPLACE PROCEDURE show_order_period(p_start timestamp, p_end timestamp)
LANGUAGE plpgsql AS $$
DECLARE
    r record;
BEGIN
    FOR r IN SELECT * FROM order_period_summary(p_start, p_end) LOOP
        RAISE NOTICE 'Клиент: %, заказов: %, продукции: %, сумма: %, себестоимость: %',
            r.customer_name, r.orders_count, r.products_count, r.total_amount, r.total_cost;
    END LOOP;
END;
$$;

-- 5. Триггер пересчитывает сумму после изменения позиций заказа.
CREATE OR REPLACE FUNCTION recalculate_order_total()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    UPDATE Order_z
    SET TotalPrice = calculate_order_total(NEW.OrderID),
        Status = 'Выполнен'
    WHERE OrderID = NEW.OrderID;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_recalc_total ON OrderItem;
CREATE TRIGGER tr_recalc_total
AFTER INSERT OR UPDATE ON OrderItem
FOR EACH ROW EXECUTE FUNCTION recalculate_order_total();

-- 6. Тестовые данные: по три записи в основных таблицах.
INSERT INTO Material (MaterialID, Name_m, Price, NormaRashoda) VALUES
    (1, 'Сталь', 5000, 1),
    (2, 'Пластик', 2000, 1),
    (3, 'Дерево', 3000, 1)
ON CONFLICT DO NOTHING;

INSERT INTO Product (ProductID, Name_p, Price, Price_m) VALUES
    (1, 'Стол', 15000, 7500),
    (2, 'Стул', 8000, 4000),
    (3, 'Полка', 12000, 3000)
ON CONFLICT DO NOTHING;

INSERT INTO Specification (SpecificationID, ProductID, MaterialID, Count_s) VALUES
    (1, 1, 1, 1.5),
    (2, 2, 2, 2.0),
    (3, 3, 3, 1.0)
ON CONFLICT DO NOTHING;

INSERT INTO Customer (CustomerID, Name_c, Address, Kontact) VALUES
    (1, 'Иванов И.И.', 'Москва', '89001112233'),
    (2, 'Петров А.А.', 'Новосибирск', '89001112244'),
    (3, 'Сидорова М.В.', 'Омск', '89001112255')
ON CONFLICT DO NOTHING;

INSERT INTO Order_z (OrderID, CustomerID, Date_o, Status, TotalPrice) VALUES
    (1, 1, TIMESTAMP '2026-12-01 10:00:00', 'В обработке', 0),
    (2, 2, TIMESTAMP '2026-12-15 10:00:00', 'В обработке', 0),
    (3, 3, TIMESTAMP '2026-12-26 10:00:00', 'В обработке', 0)
ON CONFLICT DO NOTHING;

INSERT INTO OrderItem (OrderID, ProductID, "Количество") VALUES
    (1, 1, 1),
    (1, 2, 2),
    (2, 3, 1),
    (3, 1, 1),
    (3, 2, 1)
ON CONFLICT DO NOTHING;

-- Проверки: суммы 31000, 12000 и 23000; статусы 'Выполнен'.
SELECT OrderID, Status, TotalPrice FROM Order_z ORDER BY OrderID;
SELECT * FROM order_period_summary(
    TIMESTAMP '2026-12-01 00:00:00',
    TIMESTAMP '2027-01-01 00:00:00'
);

COMMIT;
