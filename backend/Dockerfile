FROM python:3.13.18-slim-trixie AS build
WORKDIR /build
COPY requirements.txt .
RUN python -m venv --without-pip /venv \
 && pip --python /venv/bin/python install --no-cache-dir -r requirements.txt

FROM python:3.13.18-slim-trixie
ARG APP_VERSION=dev
ENV PATH=/venv/bin:$PATH \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    APP_VERSION=$APP_VERSION
# The app never installs packages, and pip bundles libraries of its own that need patching.
RUN pip uninstall --yes --root-user-action=ignore pip \
 && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
WORKDIR /srv
COPY --from=build /venv /venv
COPY alembic.ini .
COPY migrations migrations
COPY app app
# Numeric UID, so Kubernetes can verify runAsNonRoot.
USER 10001
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
