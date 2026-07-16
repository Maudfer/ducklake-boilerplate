import os
import tempfile

from lake_config import connection_sql

ui_port = os.getenv("DUCKDB_UI_BACKEND_PORT", "4214")
db_path = os.getenv("DUCKDB_UI_DATABASE", "/var/lib/duckdb/ui.duckdb")

init_sql = "\n".join(
    [
        "LOAD ui;",
        f"SET ui_local_port = {ui_port};",
        *connection_sql(),
    ]
)

with tempfile.NamedTemporaryFile(mode="w", suffix=".sql", delete=False) as init_file:
    init_file.write(init_sql)
    init_path = init_file.name

os.execvp(
    "duckdb",
    [
        "duckdb",
        "-init",
        init_path,
        "-ui",
        "-interactive",
        db_path,
    ],
)
