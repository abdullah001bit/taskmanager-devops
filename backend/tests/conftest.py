"""Tests run against a real PostgreSQL, configured with the APP_DB_* variables."""

import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient
from sqlalchemy import text

from app.db import engine
from app.main import app


@pytest.fixture(scope="session", autouse=True)
def migrated_database():
    config = Config("alembic.ini")
    command.upgrade(config, "head")
    yield
    command.downgrade(config, "base")


@pytest.fixture(autouse=True)
def empty_tasks(migrated_database):
    with engine.begin() as connection:
        connection.execute(text("TRUNCATE tasks RESTART IDENTITY"))


@pytest.fixture
def client():
    with TestClient(app) as test_client:
        yield test_client
