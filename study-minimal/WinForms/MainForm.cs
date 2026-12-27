using System;
using System.Data;
using System.Drawing;
using System.Threading.Tasks;
using System.Windows.Forms;
using Npgsql;

namespace StudyWinForms;

public sealed class MainForm : Form
{
    private readonly TextBox connectionBox = new()
    {
        Dock = DockStyle.Fill
    };

    private readonly TextBox sqlBox = new()
    {
        Dock = DockStyle.Fill,
        Multiline = true,
        AcceptsReturn = true,
        ScrollBars = ScrollBars.Vertical,
        Font = new Font(FontFamily.GenericMonospace, 10F)
    };

    private readonly Button runButton = new()
    {
        Text = "Выполнить",
        AutoSize = true,
        MinimumSize = new Size(120, 32),
        Margin = new Padding(0, 4, 12, 4)
    };

    private readonly Label statusLabel = new()
    {
        Text = "Используйте только тестовую базу данных.",
        AutoSize = true,
        Margin = new Padding(12, 10, 0, 0)
    };

    private readonly DataGridView grid = new()
    {
        Dock = DockStyle.Fill,
        ReadOnly = true,
        AllowUserToAddRows = false,
        AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill,
        SelectionMode = DataGridViewSelectionMode.FullRowSelect,
        MultiSelect = false,
        BorderStyle = BorderStyle.FixedSingle
    };

    public MainForm()
    {
        Text = "Минимальный учебный клиент PostgreSQL";
        StartPosition = FormStartPosition.CenterScreen;
        Width = 1000;
        Height = 700;
        MinimumSize = new Size(760, 560);
        AutoScaleMode = AutoScaleMode.Dpi;

        var layout = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            ColumnCount = 1,
            RowCount = 7,
            Padding = new Padding(16)
        };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 34F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 170F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 46F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));

        layout.Controls.Add(CreateLabel("Строка подключения PostgreSQL:"), 0, 0);
        layout.Controls.Add(connectionBox, 0, 1);
        layout.Controls.Add(CreateLabel("SQL-команда:"), 0, 2);
        layout.Controls.Add(sqlBox, 0, 3);

        var commandPanel = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            FlowDirection = FlowDirection.LeftToRight,
            WrapContents = false
        };
        commandPanel.Controls.Add(runButton);
        commandPanel.Controls.Add(statusLabel);
        layout.Controls.Add(commandPanel, 0, 4);

        layout.Controls.Add(CreateLabel("Результат:"), 0, 5);
        layout.Controls.Add(grid, 0, 6);
        Controls.Add(layout);

        connectionBox.Text = Environment.GetEnvironmentVariable("PG_CONNECTION_STRING") ?? string.Empty;
        sqlBox.Text = "SELECT OrderID, Status, TotalPrice FROM Order_z ORDER BY OrderID;";
        runButton.Click += RunButton_Click;
    }

    private static Label CreateLabel(string text) => new()
    {
        Text = text,
        Dock = DockStyle.Fill,
        TextAlign = ContentAlignment.MiddleLeft
    };

    private async void RunButton_Click(object? sender, EventArgs e)
    {
        if (string.IsNullOrWhiteSpace(connectionBox.Text) || string.IsNullOrWhiteSpace(sqlBox.Text))
        {
            MessageBox.Show("Заполните строку подключения и SQL-команду.");
            return;
        }

        runButton.Enabled = false;
        statusLabel.Text = "Выполняется запрос...";

        try
        {
            DataTable result = await Task.Run(() => Execute(connectionBox.Text, sqlBox.Text));
            grid.DataSource = result;
            statusLabel.Text = $"Получено строк: {result.Rows.Count}";
        }
        catch (Exception ex)
        {
            statusLabel.Text = "Ошибка выполнения.";
            MessageBox.Show(ex.Message, "Ошибка PostgreSQL");
        }
        finally
        {
            runButton.Enabled = true;
        }
    }

    private static DataTable Execute(string connectionString, string sql)
    {
        using var connection = new NpgsqlConnection(connectionString);
        using var command = new NpgsqlCommand(sql, connection);
        using var adapter = new NpgsqlDataAdapter(command);
        var table = new DataTable();

        connection.Open();
        adapter.Fill(table);
        return table;
    }
}
