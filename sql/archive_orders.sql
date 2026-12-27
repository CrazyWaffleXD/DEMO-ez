-- OPTIONAL: module 6 archive procedure for PostgreSQL 16.
-- WARNING: this procedure copies orders and then DELETES them from "Order_z".
-- Run only in a disposable test database. It is not executed by postgresql16_lab.sql.

CREATE OR REPLACE PROCEDURE archive_orders(p_month date)
LANGUAGE plpgsql
AS $$
DECLARE
    v_start date := date_trunc('month', p_month)::date;
    v_end date := (date_trunc('month', p_month) + interval '1 month')::date;
    v_archive text := 'Order_' || to_char(v_start, 'YYYYMM');
BEGIN
    EXECUTE format(
        'CREATE TABLE IF NOT EXISTS %I (
            "OrderID" integer PRIMARY KEY,
            "CustomerID" integer,
            "Date_o" timestamp NOT NULL,
            "Status" varchar(50),
            "TotalPrice" numeric(12, 2)
        )',
        v_archive);

    -- Copy and delete in one statement. Only rows returned by the archive
    -- insert/update are deleted from the source table.
    EXECUTE format(
        'WITH moved AS (
            INSERT INTO %I ("OrderID", "CustomerID", "Date_o", "Status", "TotalPrice")
            SELECT "OrderID", "CustomerID", "Date_o", "Status", "TotalPrice"
            FROM "Order_z"
            WHERE "Date_o" >= $1 AND "Date_o" < $2
            ON CONFLICT ("OrderID") DO UPDATE SET
                "CustomerID" = EXCLUDED."CustomerID",
                "Date_o" = EXCLUDED."Date_o",
                "Status" = EXCLUDED."Status",
                "TotalPrice" = EXCLUDED."TotalPrice"
            RETURNING "OrderID"
        )
        DELETE FROM "Order_z" AS o
        USING moved AS m
        WHERE o."OrderID" = m."OrderID"',
        v_archive)
    USING v_start, v_end;

    RAISE NOTICE 'Orders for % archived into %', v_start, v_archive;
END;
$$;

-- Example (uncomment only in a disposable test database):
-- CALL archive_orders(DATE '2026-12-01');

-- Verification examples:
-- SELECT * FROM "Order_z" ORDER BY "OrderID";
-- SELECT * FROM "Order_202612" ORDER BY "OrderID";
