# DEMO-ez

## Безопасный учебный вариант

- `sql/postgresql16_lab.sql` — схема, связи, тестовые данные, функции, процедура и триггер для PostgreSQL 16.
- `sql/archive_orders.sql` — необязательная процедура архивирования месяца. Она удаляет строки из исходной таблицы, поэтому использовать её только в тестовой базе.
- `WinFormsDbLab/` — отдельное Windows Forms приложение на C# для выполнения SQL-запросов к PostgreSQL через `Npgsql`.
- `study-minimal/` — компактный вариант SQL и C# для практики и объяснения кода.

В проекте нет перехвата клавиатуры, маскировки файлов и автоматизации ввода. Для запуска C# приложения откройте `WinFormsDbLab/WinFormsDbLab.csproj` или `study-minimal/WinForms/StudyWinForms.csproj` в Visual Studio 2022 с поддержкой .NET 8.