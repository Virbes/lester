FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM python:3.13.18-slim AS builder
COPY --from=uv /uv /bin/uv
ENV UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy
WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --only-group mlflow-server

FROM python:3.13.18-slim
RUN useradd --create-home --uid 1000 mlflow
ENV PYTHONUNBUFFERED=1 \
    PATH=/opt/venv/bin:$PATH
COPY --from=builder /opt/venv /opt/venv
USER mlflow
WORKDIR /home/mlflow
EXPOSE 5000
