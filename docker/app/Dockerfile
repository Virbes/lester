FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM python:3.13.18-slim AS base
# libgomp1: requerido por XGBoost y LightGBM
RUN apt-get update \
    && apt-get install -y --no-install-recommends libgomp1 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 1000 lester
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PATH=/opt/venv/bin:$PATH
WORKDIR /app

# Dependencias comunes. Cada stage de abajo añade sus grupos.
FROM base AS builder
COPY --from=uv /uv /bin/uv
ENV UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy
COPY pyproject.toml uv.lock ./

FROM builder AS builder-api
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-install-project --no-default-groups --group serving
COPY src ./src
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-default-groups --group serving

FROM builder AS builder-worker
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-install-project --no-default-groups \
        --group training --group monitoring --group pipelines
COPY src ./src
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-default-groups \
        --group training --group monitoring --group pipelines

FROM builder AS builder-dev
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-install-project --no-group mlflow-server
COPY src ./src
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-group mlflow-server

FROM base AS api
COPY --from=builder-api /opt/venv /opt/venv
COPY . .
USER lester
EXPOSE 8000
CMD ["uvicorn", "lester.serving.main:app", "--host", "0.0.0.0", "--port", "8000"]

FROM base AS worker
COPY --from=builder-worker /opt/venv /opt/venv
COPY . .
RUN install -d -o lester -g lester data
USER lester
CMD ["prefect", "worker", "start", "--pool", "lester", "--type", "process"]

# Herramientas de desarrollo: uv, git (pre-commit) y todos los grupos.
FROM base AS dev
RUN apt-get update \
    && apt-get install -y --no-install-recommends git \
    && rm -rf /var/lib/apt/lists/*
COPY --from=uv /uv /bin/uv
ENV UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    GIT_CONFIG_COUNT=1 \
    GIT_CONFIG_KEY_0=safe.directory \
    GIT_CONFIG_VALUE_0=/app
COPY --from=builder-dev /opt/venv /opt/venv
COPY . .
RUN install -d -o lester -g lester data notebooks
USER lester
EXPOSE 8888
CMD ["jupyter", "lab", "--ip=0.0.0.0", "--port=8888", "--no-browser"]
