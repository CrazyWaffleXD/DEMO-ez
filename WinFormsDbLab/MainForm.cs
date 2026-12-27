using System;
using System.Data;
using System.Drawing;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace DemoEz.WinFormsDbLab;

public sealed class MainForm : Form
{
    private readonly TextBox _connectionTextBox = new()
    {
        Dock = DockStyle.Fill
    };

    private readonly TextBox _sqlTextBox = new()
    {
        Dock = DockStyle.Fill,
        Multiline = true,
        AcceptsReturn = true,
        ScrollBars = ScrollBars.Vertical,
        Font = new Font(FontFamily.GenericMonospace, 10F)
    };

    private readonly DataGridView _resultsGrid = new()
    {
        Dock = DockStyle.Fill,
        ReadOnly = true,
        AllowUserToAddRows = false,
        AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill
    };

    private readonly Button _executeButton = new()
    {
        Text = "Выполнить",
        AutoSize = true,
        Margin = new Padding(0, 4, 12, 4)
    };

    private readonly Label _statusLabel = new()
    {
        Text = "Используйте только тестовую базу данных.",
        AutoSize = true,
        Margin = new Padding(0, 10, 0, 0)
    };

    public MainForm()
    {
        Text = "Учебный клиент PostgreSQL";
        StartPosition = FormStartPosition.CenterScreen;
        Width = 1100;
        Height = 750;
        MinimumSize = new Size(800, 600);

        var layout = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            ColumnCount = 1,
            RowCount = 6,
            Padding = new Padding(10)
        };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 32F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 170F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 44F));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));

        var connectionLabel = new Label
        {
            Text = "Строка подключения PostgreSQL:",
            Dock = DockStyle.Fill,
            TextAlign = ContentAlignment.MiddleLeft
        };
        var sqlLabel = new Label
        {
            Text = "SQL-команда:",
            Dock = DockStyle.Fill,
            TextAlign = ContentAlignment.MiddleLeft
        };

        layout.Controls.Add(connectionLabel, 0, 0);
        layout.Controls.Add(_connectionTextBox, 0, 1);
        layout.Controls.Add(sqlLabel, 0, 2);
        layout.Controls.Add(_sqlTextBox, 0, 3);

        var commandPanel = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            FlowDirection = FlowDirection.LeftToRight,
            WrapContents = false
        };
        commandPanel.Controls.Add(_executeButton);
        commandPanel.Controls.Add(_statusLabel);
        layout.Controls.Add(commandPanel, 0, 4);
        layout.Controls.Add(_resultsGrid, 0, 5);

        Controls.Add(layout);

        _connectionTextBox.Text = Environment.GetEnvironmentVariable("PG_CONNECTION_STRING") ?? string.Empty;
        _sqlTextBox.Text = "SELECT current_database(), current_user, version();";
        _executeButton.Click += ExecuteButton_Click;
    }

    private async void ExecuteButton_Click(object? sender, EventArgs e)
    {
        string connectionString = _connectionTextBox.Text.Trim();
        string sql = _sqlTextBox.Text.Trim();

        if (connectionString.Length == 0 || sql.Length == 0)
        {
            MessageBox.Show(
                this,
                "Введите строку подключения и SQL-команду.",
                "Необходимо заполнить поля",
                MessageBoxButtons.OK,
                MessageBoxIcon.Information);
            return;
        }

        _executeButton.Enabled = false;
        _statusLabel.Text = "Выполняется запрос...";

        try
        {
            QueryResult result = await Task.Run(() => DatabaseService.Execute(connectionString, sql));

            if (result.Table is not null)
            {
                _resultsGrid.DataSource = result.Table;
                _statusLabel.Text = $"Получено строк: {result.Table.Rows.Count}";
            }
            else
            {
                _resultsGrid.DataSource = null;
                _statusLabel.Text = $"Команда выполнена. Затронуто строк: {result.AffectedRows}";
            }
        }
        catch (Exception ex)
        {
            _statusLabel.Text = "Ошибка выполнения.";
            MessageBox.Show(
                this,
                ex.Message,
                "Ошибка PostgreSQL",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
        }
        finally
        {
            _executeButton.Enabled = true;
        }
    }
}
