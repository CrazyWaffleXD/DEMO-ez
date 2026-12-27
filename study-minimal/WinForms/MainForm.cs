using System;
using System.Data;
using System.Threading.Tasks;
using System.Windows.Forms;
using Npgsql;

namespace StudyWinForms;

public sealed class MainForm : Form
{
    private readonly TextBox connectionBox = new() { Left = 10, Top = 30, Width = 900 };
    private readonly TextBox sqlBox = new()
    {
        Left = 10,
        Top = 80,
        Width = 900,
        Height = 140,
        Multiline = true,
        ScrollBars = ScrollBars.Vertical
    };
    private readonly Button runButton = new() { Left = 10, Top = 230, Width = 110, Text = "Выполнить" };
    private readonly DataGridView grid = new()
    {
        Left = 10,
        Top = 270,
        Width = 900,
        Height = 350,
        ReadOnly = true,
        AllowUserToAddRows = false
    };

    public MainForm()
    {
        Text = "Минимальный учебный клиент PostgreSQL";
        Width = 940;
        Height = 650;

        Controls.Add(new Label { Text = "Строка подключения:", Left = 10, Top = 10, Width = 900 });
        Controls.Add(connectionBox);
        Controls.Add(new Label { Text = "SQL-команда:", Left = 10, Top = 60, Width = 900 });
        Controls.Add(sqlBox);
        Controls.Add(runButton);
        Controls.Add(grid);

        connectionBox.Text = Environment.GetEnvironmentVariable("PG_CONNECTION_STRING") ?? string.Empty;
        sqlBox.Text = "SELECT OrderID, Status, TotalPrice FROM Order_z ORDER BY OrderID;";
        runButton.Click += RunButton_Click;
    }

    private async void RunButton_Click(object? sender, EventArgs e)
    {
        if (string.IsNullOrWhiteSpace(connectionBox.Text) || string.IsNullOrWhiteSpace(sqlBox.Text))
        {
            MessageBox.Show("Заполните строку подключения и SQL-команду.");
            return;
        }

        runButton.Enabled = false;
        try
        {
            DataTable result = await Task.Run(() => Execute(connectionBox.Text, sqlBox.Text));
            grid.DataSource = result;
        }
        catch (Exception ex)
        {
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
