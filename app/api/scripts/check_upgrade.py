"""
Check that a release can upgrade the live database: the last release's PostgreSQL schema, with data in it.

    python -m scripts.check_upgrade count --file before.json     # rows per table, before the upgrade
    python -m scripts.check_upgrade verify --file before.json    # upgrade, then check nothing is missing or lost

CI runs it (job "Database upgrade" in .github/workflows/ci.yml). Refuses any database that isn't on this machine.
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlalchemy import inspect, select, text  # noqa: E402

from app.core.config import settings  # noqa: E402
from app.core.database import Base, SessionLocal, engine  # noqa: E402

if engine.url.host not in ("localhost", "127.0.0.1") or settings.ENVIRONMENT.lower() in ("production", "prod", "staging"):
    raise SystemExit("check_upgrade only runs against a throwaway PostgreSQL database on this machine.")


def counts() -> dict[str, int]:
    with engine.connect() as conn:
        names = inspect(conn).get_table_names()
        return {n: conn.execute(text(f'SELECT count(*) FROM "{n}"')).scalar() for n in names}


def enum_labels(conn) -> dict[str, set[str]]:
    rows = conn.execute(text("SELECT t.typname, e.enumlabel FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid"))
    found: dict[str, set[str]] = {}
    for name, label in rows:
        found.setdefault(name, set()).add(label)
    return found


def problems(before: dict[str, int]) -> list[str]:
    import app.models  # noqa: F401
    from app.core.migrations import run_database_migrations

    run_database_migrations()
    first = counts()
    run_database_migrations()  # every start of the server runs it again
    out = [f"{t}: {n} rows before, {first.get(t, 0)} after" for t, n in before.items() if first.get(t, 0) < n]
    out += [f"{t}: a second run changed the row count" for t, n in counts().items() if n != first[t]]
    with engine.connect() as conn:
        db, labels = inspect(conn), enum_labels(conn)
        for table in Base.metadata.sorted_tables:
            if not db.has_table(table.name):
                out.append(f"{table.name}: table missing")
                continue
            have = {c["name"]: getattr(c["type"], "length", None) for c in db.get_columns(table.name)}
            for col in table.columns:
                if col.name not in have:
                    out.append(f"{table.name}.{col.name}: column missing")
                elif not getattr(col.type, "enums", None) and (have[col.name] or 10**9) < (getattr(col.type, "length", None) or 0):
                    out.append(f"{table.name}.{col.name}: holds {have[col.name]} characters, needs {col.type.length}")
                name = getattr(col.type, "name", None)
                missing = set(getattr(col.type, "enums", None) or ()) - labels.get(name, set()) if name in labels else set()
                if missing:
                    out.append(f"{table.name}.{col.name}: values missing: {', '.join(sorted(missing))}")
    if not out:
        with SessionLocal() as session:  # every model can read what the last release wrote
            for mapper in Base.registry.mappers:
                session.scalars(select(mapper.class_).limit(5)).unique().all()
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("step", choices=["count", "verify"])
    parser.add_argument("--file", required=True, type=Path)
    args = parser.parse_args()
    if args.step == "count":
        rows = counts()
        args.file.write_text(json.dumps(rows))
        print(f"{len(rows)} tables, {sum(rows.values())} rows")
        return 0 if sum(rows.values()) else 1
    found = problems(json.loads(args.file.read_text()))
    for p in found:
        print(f"::error title=Database upgrade::{p}")
    print("Upgrade problems: " + str(len(found)))
    return 1 if found else 0


if __name__ == "__main__":
    raise SystemExit(main())
