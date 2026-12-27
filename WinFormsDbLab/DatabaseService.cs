using System.Data;
using Npgsql;

namespace DemoEz.WinFormsDbLab;

internal sealed class QueryResult
{
    public DataTable? Table { get; init; }

    public int AffectedRows { get; init; }
}

internal static class DatabaseService
{
    public static QueryResult Execute(string connectionString, string sql)
    {
        using var connection = new NpgsqlConnection(connectionString);
        using var command = new NpgsqlCommand(sql, connection)
        {
            CommandTimeout = 30
        };
        using var adapter = new NpgsqlDataAdapter(command);
        var table = new DataTable();

        connection.Open();
        int affectedRows = adapter.Fill(table);

        return new QueryResult
        {
            Table = table.Columns.Count > 0 ? table : null,
            AffectedRows = affectedRows
        };
    }
}
