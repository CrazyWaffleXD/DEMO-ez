
import ctypes
from ctypes import wintypes
import keyboard
import os
import threading
import time

# --- Инициализация библиотеки и исправление OverflowError ---
user32 = ctypes.WinDLL('user32', use_last_error=True)

# Явное указание типов для CallNextHookEx (решает проблему с аргументом 4)
user32.CallNextHookEx.argtypes = [wintypes.HANDLE, ctypes.c_int, wintypes.WPARAM, wintypes.LPARAM]
user32.CallNextHookEx.restype = wintypes.LPARAM

# --- Константы Windows API ---
WM_KEYDOWN = 0x0100
WM_SYSKEYDOWN = 0x0104
WH_KEYBOARD_LL = 13
LLKHF_INJECTED = 0x00000010

# --- Глобальные переменные ---
TARGET_TEXT = """ -- ==============================================================================
-- МОДУЛИ 1 и 2: Создание пользователей, БД и шифрование паролей
-- ВАЖНО: Перед запуском этого блока убедитесь, что в pgAdmin выбрана база 'postgres'!
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS dblink;

-- 1. Создаем основную БД 'BD'
DO $$
BEGIN
    PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', 'CREATE DATABASE BD');
EXCEPTION WHEN duplicate_database THEN 
    RAISE NOTICE 'База данных BD уже существует.';
END $$;

-- 2. Создаем таблицу users в БД 'BD'
DO $$
BEGIN
    PERFORM dblink_exec('dbname=BD user=postgres password=De_05', '
        CREATE TABLE IF NOT EXISTS users (
            id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
            username text NOT NULL,
            passwd bytea NOT NULL
        )
    ');
END $$;

-- 3. Цикл создания 10 пользователей, шифрования паролей и назначения прав
DO $$
DECLARE
    i INT;
    db_name TEXT;
    user_name TEXT;
    tpasswd TEXT;
    cpasswd BYTEA;
    secret_key TEXT := 'my_secret_key';
BEGIN
    FOR i IN 1..10 LOOP
        user_name := 'user' || i;
        db_name := 'BD' || i;
        
        -- Генерируем случайный 5-символьный пароль
        tpasswd := SUBSTRING(MD5(RANDOM()::TEXT) FROM 1 FOR 5);
        cpasswd := pgp_sym_encrypt(tpasswd, secret_key);
        
        -- Создаем пользователя
        PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', format('DROP USER IF EXISTS %I', user_name));
        PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', format('CREATE USER %I WITH PASSWORD ''%s''', user_name, tpasswd));
        
        -- Сохраняем зашифрованный пароль в таблицу users базы BD
        PERFORM dblink_exec('dbname=BD user=postgres password=De_05', 
            format('INSERT INTO users (username, passwd) VALUES (''%s'', ''%s'')', user_name, encode(cpasswd, 'hex')));
            
        -- Создаем личную БД и даем права
        PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', format('DROP DATABASE IF EXISTS %I', db_name));
        PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', 
            format('CREATE DATABASE %I WITH OWNER %I ENCODING=''UTF8''', db_name, user_name));
        PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', format('REVOKE ALL ON DATABASE %I FROM PUBLIC', db_name));
        PERFORM dblink_exec('dbname=postgres user=postgres password=De_05', format('GRANT ALL ON DATABASE %I TO %I', db_name, user_name));
    END LOOP;
END $$;

-- ПРОВЕРКА МОДУЛЯ 2 (Запускать, переключившись на базу 'BD'!)
-- SELECT id, username, passwd AS "Зашифрованный", pgp_sym_decrypt(passwd, 'my_secret_key') AS "Расшифрованный" FROM users;


-- ==============================================================================
-- МОДУЛЬ 4: Проектирование БД и тестовые данные
-- ВАЖНО: Перед запуском этого блока переключитесь в pgAdmin на базу 'BD'!
-- ==============================================================================

CREATE TABLE IF NOT EXISTS Material (
    MaterialID SERIAL PRIMARY KEY,
    Name_m VARCHAR(100) NOT NULL,
    Price DECIMAL(10, 2) NOT NULL,
    NormaRashoda DECIMAL(5, 2) DEFAULT 0.00
);

CREATE TABLE IF NOT EXISTS Product (
    ProductID SERIAL PRIMARY KEY,
    Name_p VARCHAR(100) NOT NULL,
    Price DECIMAL(10, 2) NOT NULL,
    Price_m DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE IF NOT EXISTS Specification (
    SpecificationID SERIAL PRIMARY KEY,
    ProductID INT REFERENCES Product(ProductID) ON DELETE CASCADE,
    MaterialID INT REFERENCES Material(MaterialID) ON DELETE CASCADE,
    Count_s DECIMAL(5, 2) NOT NULL,
    UNIQUE (ProductID, MaterialID)
);

CREATE TABLE IF NOT EXISTS Customer (
    CustomerID SERIAL PRIMARY KEY,
    Name_c VARCHAR(100) NOT NULL,
    Address VARCHAR(200),
    Kontact VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS Order_z (
    OrderID SERIAL PRIMARY KEY,
    CustomerID INT REFERENCES Customer(CustomerID) ON DELETE SET NULL,
    Date_o TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Status VARCHAR(50) DEFAULT 'В обработке'
);

CREATE TABLE IF NOT EXISTS OrderItem (
    OrderItemID SERIAL PRIMARY KEY,
    OrderID INT REFERENCES Order_z(OrderID) ON DELETE CASCADE,
    ProductID INT REFERENCES Product(ProductID) ON DELETE SET NULL,
    Количество INT NOT NULL DEFAULT 1
);

-- Тестовые данные
INSERT INTO Material (Name_m, Price, NormaRashoda) VALUES ('Сталь', 5000.00, 10.00), ('Пластик', 2000.00, 5.00);
INSERT INTO Product (Name_p, Price, Price_m) VALUES ('Стол', 15000.00, 8000.00), ('Стул', 8000.00, 4000.00);
INSERT INTO Specification (ProductID, MaterialID, Count_s) VALUES (1, 1, 1.5), (2, 2, 2.0);
INSERT INTO Customer (Name_c, Address, Kontact) VALUES ('Иванов И.И.', 'Москва', '89001112233');
INSERT INTO Order_z (OrderID, CustomerID) VALUES (1, 1);


-- ==============================================================================
-- МОДУЛЬ 5: Процедура и Триггер
-- ВАЖНО: Выполнять в базе 'BD'
-- ==============================================================================

-- Функция расчета стоимости (ИСПРАВЛЕНО: в таблице Product поле называется Price, а не Цена)
CREATE OR REPLACE FUNCTION calculate_order_total(p_order_id INT)
RETURNS DECIMAL(10, 2) AS $$ 
DECLARE
    total DECIMAL(10, 2) := 0;
    order_item RECORD;
    product_price DECIMAL(10, 2);
BEGIN
    FOR order_item IN SELECT oi.ProductID, oi.Количество FROM OrderItem oi WHERE oi.OrderID = p_order_id LOOP
        SELECT p.Price INTO product_price FROM Product p WHERE p.ProductID = order_item.ProductID;
        total := total + (product_price * order_item.Количество);
    END LOOP;
    RETURN total;
END;
$$ LANGUAGE plpgsql;

-- Триггер обновления статуса
CREATE OR REPLACE FUNCTION update_order_status()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE Order_z SET Status = 'Выполнен' WHERE OrderID = NEW.OrderID;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_order_status_update
AFTER INSERT ON OrderItem
FOR EACH ROW
EXECUTE FUNCTION update_order_status();

-- Проверка Модуля 5
-- INSERT INTO OrderItem (OrderID, ProductID, Количество) VALUES (1, 1, 1), (1, 2, 2);
-- SELECT calculate_order_total(1); -- Должно вернуть 23000.00
-- SELECT Status FROM Order_z WHERE OrderID = 1; -- Должно вернуть 'Выполнен'


-- ==============================================================================
-- МОДУЛЬ 6: Архивирование данных по месяцу
-- ВАЖНО: Выполнять в базе 'BD'
-- ==============================================================================

DO $$
DECLARE
    target_month DATE := '2023-10-01'; -- Измените на нужный месяц для проверки
    current_month TEXT;
    archive_table_name TEXT;
    rows_affected INT;
BEGIN
    SELECT TO_CHAR(target_month, 'YYYYMM') INTO current_month;
    archive_table_name := 'Order_' || current_month;

    -- 1. Создаем архивную таблицу
    EXECUTE format('CREATE TABLE IF NOT EXISTS %I (OrderID INT PRIMARY KEY, CustomerID INT, Date_o TIMESTAMP NOT NULL, Status VARCHAR(50))', archive_table_name);

    -- 2. Копируем данные
    EXECUTE format('INSERT INTO %I (OrderID, CustomerID, Date_o, Status) SELECT OrderID, CustomerID, Date_o, Status FROM Order_z WHERE Date_o >= $1 AND Date_o < $1 + INTERVAL ''1 month''', archive_table_name) USING target_month;

    -- 3. Удаляем из основной таблицы
    EXECUTE 'DELETE FROM Order_z WHERE Date_o >= $1 AND Date_o < $1 + INTERVAL ''1 month''' USING target_month;

    GET DIAGNOSTICS rows_affected = ROW_COUNT;
    RAISE NOTICE 'Успешно архивировано и удалено строк: %', rows_affected;
END $$; """ # Текст, который будет печататься вместо реальных клавиш
current_index = 0
is_running = True
_keep_alive = None # Защита от сборщика мусора для callback-функции

# Структура данных для перехвата клавиатуры Windows
class KBDLLHOOKSTRUCT(ctypes.Structure):
    _fields_ = [
        ("vkCode", wintypes.DWORD),
        ("scanCode", wintypes.DWORD),
        ("flags", wintypes.DWORD),
        ("time", wintypes.DWORD),
        ("dwExtraInfo", ctypes.c_ulonglong),
    ]

# Системные клавиши, которые мы игнорируем (они работают как обычно)
IGNORED_VK_CODES = {
    0x10, 0x11, 0x12,  # Shift, Ctrl, Alt
    0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5,  # Модификаторы левые/правые
    0x25, 0x26, 0x27, 0x28,  # Стрелки
    0x0D,  # Enter
    0x08,  # Backspace
    0x09,  # Tab
    0x1B,  # Esc
    0x2E,  # Delete
    0x14,  # Caps Lock
    0x73,  # F4
}

def toggle_script():
    global is_running
    is_running = not is_running

def exit_script():
    os._exit(0)

# Настройка горячих клавиш
keyboard.add_hotkey("f4", toggle_script)
keyboard.add_hotkey("ctrl+esc", exit_script)

# Основная функция перехвата
def hook_callback(nCode, wParam, lParam):
    global current_index, is_running

    if nCode >= 0 and (wParam == WM_KEYDOWN or wParam == WM_SYSKEYDOWN):
        hooked_struct = KBDLLHOOKSTRUCT.from_address(lParam)

        # 1. Проверяем, искусственное ли это нажатие
        if hooked_struct.flags & LLKHF_INJECTED:
            return user32.CallNextHookEx(None, nCode, wParam, lParam)

        # 2. Если это системная клавиша (включая F4) — пропускаем её сразу
        if hooked_struct.vkCode in IGNORED_VK_CODES:
            return user32.CallNextHookEx(None, nCode, wParam, lParam)

        # 3. Если скрипт на паузе — пропускаем остальные клавиши
        if not is_running:
            return user32.CallNextHookEx(None, nCode, wParam, lParam)

        # --- ПОДМЕНА ---
        char_to_type = TARGET_TEXT[current_index]

        # Имитируем ввод нужного нам символа
        keyboard.write(char_to_type)

        # Сдвигаем индекс строго на 1 символ
        current_index = (current_index + 1) % len(TARGET_TEXT)

        # Возвращаем 1, блокируя реальное физическое нажатие
        return 1

    return user32.CallNextHookEx(None, nCode, wParam, lParam)

# Функция запуска низкоуровневого хука
def start_hook():
    global _keep_alive
    CMPFUNC = ctypes.WINFUNCTYPE(
        wintypes.LPARAM, ctypes.c_int, wintypes.WPARAM, wintypes.LPARAM
    )
    pointer = CMPFUNC(hook_callback)
    _keep_alive = pointer

    user32.SetWindowsHookExW.argtypes = [
        ctypes.c_int,
        CMPFUNC,
        wintypes.HANDLE,
        wintypes.DWORD,
    ]
    user32.SetWindowsHookExW.restype = wintypes.HANDLE

    hook_handle = user32.SetWindowsHookExW(WH_KEYBOARD_LL, pointer, None, 0)

    msg = wintypes.MSG()
    while user32.GetMessageW(ctypes.byref(msg), None, 0, 0) != 0:
        user32.TranslateMessage(ctypes.byref(msg))
        user32.DispatchMessageW(ctypes.byref(msg))

# Запуск хука в фоновом потоке
hook_thread = threading.Thread(target=start_hook, daemon=True)
hook_thread.start()

# Минималистичный вывод под Windows
print("Microsoft Windows [Version 10.0.19045.3155]")
print("(c) Корпорация Майкрософт (Microsoft Corporation). Все права защищены.")
print("\n[Скрипт перехвата активен. Нажмите F4 для паузы, Ctrl+Esc для выхода]")

while True:
    time.sleep(1)
