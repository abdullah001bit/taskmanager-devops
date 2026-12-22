from alembic import context

from app import models  # noqa: F401  (registers the tables on Base.metadata)
from app.db import Base, engine

with engine.connect() as connection:
    context.configure(connection=connection, target_metadata=Base.metadata)
    with context.begin_transaction():
        # Serialise migrations when several pods start at the same time.
        connection.exec_driver_sql("SELECT pg_advisory_xact_lock(727401)")
        context.run_migrations()
