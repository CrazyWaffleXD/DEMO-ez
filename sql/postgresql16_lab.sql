-- Учебный SQL-скрипт для PostgreSQL 16 / pgAdmin 4.
-- Модули 4-5: схема БД, тестовые данные, функции, процедура и триггер.
-- Выполняйте только в отдельной тестовой базе данных.
-- Скрипт не создаёт пользователей, не шифрует пароли и не удаляет базы данных.
-- Имена объектов сохранены как в задании; кавычки нужны из-за регистра.

BEGIN;

-- ============================================================
-- Таблицы и связи
-- ============================================================

CREATE TABLE IF NOT EXISTS "Material" (
    "MaterialID" integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "Name_m" varchar(100) NOT NULL,
    "Price" numeric(12, 2) NOT NULL CHECK ("Price" >= 0),
    "NormaRashoda" numeric(10, 4) NOT NULL DEFAULT 1 CHECK ("NormaRashoda" >= 0),
    CONSTRAINT "UQ_Material_Name" UNIQUE ("Name_m")
);

CREATE TABLE IF NOT EXISTS "Product" (
    "ProductID" integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "Name_p" varchar(100) NOT NULL,
    "Price" numeric(12, 2) NOT NULL CHECK ("Price" >= 0),
    "Price_m" numeric(12, 2) NOT NULL DEFAULT 0 CHECK ("Price_m" >= 0),
    CONSTRAINT "UQ_Product_Name" UNIQUE ("Name_p")
);

CREATE TABLE IF NOT EXISTS "Specification" (
    "SpecificationID" integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "ProductID" integer NOT NULL REFERENCES "Product"("ProductID") ON DELETE CASCADE,
    "MaterialID" integer NOT NULL REFERENCES "Material"("MaterialID") ON DELETE CASCADE,
    "Count_s" numeric(10, 4) NOT NULL CHECK ("Count_s" > 0),
    CONSTRAINT "UQ_Specification_Product_Material" UNIQUE ("ProductID", "MaterialID")
);

CREATE TABLE IF NOT EXISTS "Customer" (
    "CustomerID" integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "Name_c" varchar(100) NOT NULL,
    "Address" varchar(200),
    "Kontact" varchar(50),
    CONSTRAINT "UQ_Customer_Name" UNIQUE ("Name_c")
);

CREATE TABLE IF NOT EXISTS "Order_z" (
    "OrderID" integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "CustomerID" integer REFERENCES "Customer"("CustomerID") ON DELETE SET NULL,
    "Date_o" timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "Status" varchar(50) NOT NULL DEFAULT 'В обработке',
    "TotalPrice" numeric(12, 2) NOT NULL DEFAULT 0 CHECK ("TotalPrice" >= 0),
    CONSTRAINT "UQ_Order_Customer_Date" UNIQUE ("CustomerID", "Date_o")
);

CREATE TABLE IF NOT EXISTS "OrderItem" (
    "OrderItemID" integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "OrderID" integer NOT NULL REFERENCES "Order_z"("OrderID") ON DELETE CASCADE,
    "ProductID" integer REFERENCES "Product"("ProductID") ON DELETE SET NULL,
    "Количество" integer NOT NULL DEFAULT 1 CHECK ("Количество" > 0),
    CONSTRAINT "UQ_OrderItem_Order_Product" UNIQUE ("OrderID", "ProductID")
);

-- ============================================================
-- Функции расчёта стоимости и себестоимости
-- ============================================================

-- Стоимость материалов продукта: цена материала * количество * норма расхода.
CREATE OR REPLACE FUNCTION calculate_product_material_cost(p_product_id integer)
RETURNS numeric(12, 2)
LANGUAGE sql
AS $$
    SELECT COALESCE(SUM(m."Price" * s."Count_s" * m."NormaRashoda"), 0)::numeric(12, 2)
    FROM "Specification" AS s
    JOIN "Material" AS m ON m."MaterialID" = s."MaterialID"
    WHERE s."ProductID" = p_product_id;
$$;

-- Продажная стоимость заказа.
CREATE OR REPLACE FUNCTION calculate_order_total(p_order_id integer)
RETURNS numeric(12, 2)
LANGUAGE sql
AS $$
    SELECT COALESCE(SUM(p."Price" * oi."Количество"), 0)::numeric(12, 2)
    FROM "OrderItem" AS oi
    LEFT JOIN "Product" AS p ON p."ProductID" = oi."ProductID"
    WHERE oi."OrderID" = p_order_id;
$$;

-- Себестоимость заказа по сохранённой стоимости материалов продукта.
CREATE OR REPLACE FUNCTION calculate_order_cost(p_order_id integer)
RETURNS numeric(12, 2)
LANGUAGE sql
AS $$
    SELECT COALESCE(SUM(p."Price_m" * oi."Количество"), 0)::numeric(12, 2)
    FROM "OrderItem" AS oi
    LEFT JOIN "Product" AS p ON p."ProductID" = oi."ProductID"
    WHERE oi."OrderID" = p_order_id;
$$;

-- Сводка по клиентам за период [p_start, p_end).
CREATE OR REPLACE FUNCTION order_period_summary(p_start timestamp, p_end timestamp)
RETURNS TABLE (
    customer_id integer,
    customer_name varchar(100),
    orders_count bigint,
    products_count bigint,
    total_amount numeric(12, 2),
    total_cost numeric(12, 2)
)
LANGUAGE sql
AS $$
    SELECT
        c."CustomerID" AS customer_id,
        c."Name_c" AS customer_name,
        COUNT(DISTINCT o."OrderID") AS orders_count,
        COALESCE(SUM(oi."Количество"), 0)::bigint AS products_count,
        COALESCE(SUM(oi."Количество" * p."Price"), 0)::numeric(12, 2) AS total_amount,
        COALESCE(SUM(oi."Количество" * p."Price_m"), 0)::numeric(12, 2) AS total_cost
    FROM "Order_z" AS o
    JOIN "Customer" AS c ON c."CustomerID" = o."CustomerID"
    LEFT JOIN "OrderItem" AS oi ON oi."OrderID" = o."OrderID"
    LEFT JOIN "Product" AS p ON p."ProductID" = oi."ProductID"
    WHERE o."Date_o" >= p_start
      AND o."Date_o" < p_end
    GROUP BY c."CustomerID", c."Name_c"
    ORDER BY c."CustomerID";
$$;

-- Процедура для вывода сводки через RAISE NOTICE.
CREATE OR REPLACE PROCEDURE order_period_summary_notice(p_start timestamp, p_end timestamp)
LANGUAGE plpgsql
AS $$
DECLARE
    r record;
BEGIN
    FOR r IN SELECT * FROM order_period_summary(p_start, p_end) LOOP
        RAISE NOTICE 'Клиент: %, заказов: %, продукции: %, сумма: %, себестоимость: %',
            r.customer_name, r.orders_count, r.products_count, r.total_amount, r.total_cost;
    END LOOP;
END;
$$;

-- ============================================================
-- Триггер пересчитывает итоговую сумму заказа
-- ============================================================

CREATE OR REPLACE FUNCTION recalculate_order_total()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        UPDATE "Order_z"
        SET "TotalPrice" = calculate_order_total(OLD."OrderID")
        WHERE "OrderID" = OLD."OrderID";
        RETURN OLD;
    END IF;

    UPDATE "Order_z"
    SET
        "TotalPrice" = calculate_order_total(NEW."OrderID"),
        "Status" = 'Выполнен'
    WHERE "OrderID" = NEW."OrderID";

    IF TG_OP = 'UPDATE' AND NEW."OrderID" IS DISTINCT FROM OLD."OrderID" THEN
        UPDATE "Order_z"
        SET "TotalPrice" = calculate_order_total(OLD."OrderID")
        WHERE "OrderID" = OLD."OrderID";
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_recalculate_order_total ON "OrderItem";

CREATE TRIGGER tr_recalculate_order_total
AFTER INSERT OR UPDATE OR DELETE ON "OrderItem"
FOR EACH ROW
EXECUTE FUNCTION recalculate_order_total();

-- ============================================================
-- Тестовые данные: не менее трёх записей в каждой таблице
-- ============================================================

DO $$
DECLARE
    v_steel_id integer;
    v_plastic_id integer;
    v_wood_id integer;
    v_table_id integer;
    v_chair_id integer;
    v_shelf_id integer;
    v_customer1_id integer;
    v_customer2_id integer;
    v_customer3_id integer;
    v_order1_id integer;
    v_order2_id integer;
    v_order3_id integer;
BEGIN
    INSERT INTO "Material" ("Name_m", "Price", "NormaRashoda")
    VALUES ('Сталь', 5000.00, 1.0)
    ON CONFLICT ("Name_m") DO UPDATE SET
        "Price" = EXCLUDED."Price",
        "NormaRashoda" = EXCLUDED."NormaRashoda"
    RETURNING "MaterialID" INTO v_steel_id;

    INSERT INTO "Material" ("Name_m", "Price", "NormaRashoda")
    VALUES ('Пластик', 2000.00, 1.0)
    ON CONFLICT ("Name_m") DO UPDATE SET
        "Price" = EXCLUDED."Price",
        "NormaRashoda" = EXCLUDED."NormaRashoda"
    RETURNING "MaterialID" INTO v_plastic_id;

    INSERT INTO "Material" ("Name_m", "Price", "NormaRashoda")
    VALUES ('Дерево', 3000.00, 1.0)
    ON CONFLICT ("Name_m") DO UPDATE SET
        "Price" = EXCLUDED."Price",
        "NormaRashoda" = EXCLUDED."NormaRashoda"
    RETURNING "MaterialID" INTO v_wood_id;

    INSERT INTO "Product" ("Name_p", "Price", "Price_m")
    VALUES ('Стол', 15000.00, 0)
    ON CONFLICT ("Name_p") DO UPDATE SET
        "Price" = EXCLUDED."Price",
        "Price_m" = EXCLUDED."Price_m"
    RETURNING "ProductID" INTO v_table_id;

    INSERT INTO "Product" ("Name_p", "Price", "Price_m")
    VALUES ('Стул', 8000.00, 0)
    ON CONFLICT ("Name_p") DO UPDATE SET
        "Price" = EXCLUDED."Price",
        "Price_m" = EXCLUDED."Price_m"
    RETURNING "ProductID" INTO v_chair_id;

    INSERT INTO "Product" ("Name_p", "Price", "Price_m")
    VALUES ('Полка', 12000.00, 0)
    ON CONFLICT ("Name_p") DO UPDATE SET
        "Price" = EXCLUDED."Price",
        "Price_m" = EXCLUDED."Price_m"
    RETURNING "ProductID" INTO v_shelf_id;

    INSERT INTO "Specification" ("ProductID", "MaterialID", "Count_s")
    VALUES
        (v_table_id, v_steel_id, 1.5),
        (v_chair_id, v_plastic_id, 2.0),
        (v_shelf_id, v_wood_id, 1.0)
    ON CONFLICT ("ProductID", "MaterialID") DO UPDATE SET
        "Count_s" = EXCLUDED."Count_s";

    -- Пересчитываем себестоимость продуктов по спецификациям и материалам.
    UPDATE "Product" AS p
    SET "Price_m" = calculate_product_material_cost(p."ProductID");

    INSERT INTO "Customer" ("Name_c", "Address", "Kontact")
    VALUES ('Иванов И.И.', 'Москва', '89001112233')
    ON CONFLICT ("Name_c") DO UPDATE SET
        "Address" = EXCLUDED."Address",
        "Kontact" = EXCLUDED."Kontact"
    RETURNING "CustomerID" INTO v_customer1_id;

    INSERT INTO "Customer" ("Name_c", "Address", "Kontact")
    VALUES ('Петров А.А.', 'Новосибирск', '89001112244')
    ON CONFLICT ("Name_c") DO UPDATE SET
        "Address" = EXCLUDED."Address",
        "Kontact" = EXCLUDED."Kontact"
    RETURNING "CustomerID" INTO v_customer2_id;

    INSERT INTO "Customer" ("Name_c", "Address", "Kontact")
    VALUES ('Сидорова М.В.', 'Омск', '89001112255')
    ON CONFLICT ("Name_c") DO UPDATE SET
        "Address" = EXCLUDED."Address",
        "Kontact" = EXCLUDED."Kontact"
    RETURNING "CustomerID" INTO v_customer3_id;

    INSERT INTO "Order_z" ("CustomerID", "Date_o", "Status", "TotalPrice")
    VALUES (v_customer1_id, TIMESTAMP '2026-12-01 10:00:00', 'В обработке', 0)
    ON CONFLICT ("CustomerID", "Date_o") DO NOTHING;

    SELECT "OrderID" INTO v_order1_id
    FROM "Order_z"
    WHERE "CustomerID" = v_customer1_id
      AND "Date_o" = TIMESTAMP '2026-12-01 10:00:00';

    INSERT INTO "Order_z" ("CustomerID", "Date_o", "Status", "TotalPrice")
    VALUES (v_customer2_id, TIMESTAMP '2026-12-15 10:00:00', 'В обработке', 0)
    ON CONFLICT ("CustomerID", "Date_o") DO NOTHING;

    SELECT "OrderID" INTO v_order2_id
    FROM "Order_z"
    WHERE "CustomerID" = v_customer2_id
      AND "Date_o" = TIMESTAMP '2026-12-15 10:00:00';

    INSERT INTO "Order_z" ("CustomerID", "Date_o", "Status", "TotalPrice")
    VALUES (v_customer3_id, TIMESTAMP '2026-12-26 10:00:00', 'В обработке', 0)
    ON CONFLICT ("CustomerID", "Date_o") DO NOTHING;

    SELECT "OrderID" INTO v_order3_id
    FROM "Order_z"
    WHERE "CustomerID" = v_customer3_id
      AND "Date_o" = TIMESTAMP '2026-12-26 10:00:00';

    INSERT INTO "OrderItem" ("OrderID", "ProductID", "Количество")
    VALUES
        (v_order1_id, v_table_id, 1),
        (v_order1_id, v_chair_id, 2),
        (v_order2_id, v_shelf_id, 1),
        (v_order3_id, v_table_id, 1),
        (v_order3_id, v_chair_id, 1)
    ON CONFLICT ("OrderID", "ProductID") DO UPDATE SET
        "Количество" = EXCLUDED."Количество";
END;
$$;

-- ============================================================
-- Проверки
-- ============================================================

SELECT
    o."OrderID",
    o."Status",
    o."TotalPrice",
    calculate_order_cost(o."OrderID") AS order_cost
FROM "Order_z" AS o
ORDER BY o."OrderID";

SELECT *
FROM order_period_summary(
    TIMESTAMP '2026-12-01 00:00:00',
    TIMESTAMP '2027-01-01 00:00:00'
);

-- Пример вызова процедуры с сообщениями:
-- CALL order_period_summary_notice(
--     TIMESTAMP '2026-12-01 00:00:00',
--     TIMESTAMP '2027-01-01 00:00:00'
-- );

COMMIT;
