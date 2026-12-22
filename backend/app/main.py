from fastapi import FastAPI, HTTPException, Response
from prometheus_client import CONTENT_TYPE_LATEST, generate_latest
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.config import get_settings
from app.db import engine
from app.observability import instrument, logger, setup_logging
from app.tasks import router

settings = get_settings()
setup_logging(settings.log_level)

app = FastAPI(
    title="Task Manager API",
    version=settings.version,
    docs_url="/api/docs",
    openapi_url="/api/openapi.json",
)
instrument(app)
app.include_router(router)


@app.get("/health", tags=["ops"])
def health():
    """Liveness: the process answers. It does not check the database on purpose,
    because restarting this pod cannot fix a database outage."""
    return {"status": "ok"}


@app.get("/ready", tags=["ops"])
def ready():
    """Readiness: this pod can serve traffic, which needs the database."""
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    except SQLAlchemyError as exc:
        logger.warning("readiness check failed: %s", type(exc).__name__)
        raise HTTPException(503, "Database unavailable") from exc
    return {"status": "ready"}


@app.get("/metrics", include_in_schema=False)
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/version", tags=["ops"])
def version():
    return {"version": settings.version}
