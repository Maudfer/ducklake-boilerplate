"""One-shot seed job.

Attaches the DuckLake catalog and runs seed.sql. Each top-level statement
in seed.sql commits as its own transaction, so DuckLake records a snapshot
for each one -- which is what makes time travel interesting out of the box.

The inserts/updates in seed.sql are guarded so re-running the job against
an already-seeded lake is a no-op.
"""

import pathlib
import subprocess
import sys
import tempfile

from lake_config import connection_sql

seed_sql = pathlib.Path("/app/seed.sql").read_text()
full_sql = "\n".join(connection_sql()) + "\n" + seed_sql

with tempfile.NamedTemporaryFile(
    mode="w", suffix=".sql", delete=False
) as script:
    script.write(full_sql)
    script_path = script.name

result = subprocess.run(
    ["duckdb", "-bail", ":memory:", "-c", f".read {script_path}"],
)

if result.returncode != 0:
    print("Seeding failed.", file=sys.stderr)
    sys.exit(result.returncode)

print("DuckLake seeded. Open the DuckDB UI and start querying.")
