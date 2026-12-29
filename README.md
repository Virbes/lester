<p align="center">
  <img src="docs/assets/banner.svg" alt="Lester: real-time transaction fraud detection" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Python-3.13-3776AB?logo=python&logoColor=white" alt="Python 3.13">
  <img src="https://img.shields.io/badge/XGBoost-3.5-EC6B23" alt="XGBoost 3.5">
  <img src="https://img.shields.io/badge/FastAPI-0.170-009688?logo=fastapi&logoColor=white" alt="FastAPI 0.170">
  <img src="https://img.shields.io/badge/MLflow-3.19-0194E2?logo=mlflow&logoColor=white" alt="MLflow 3.19">
  <img src="https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white" alt="Docker Compose">
  <img src="https://img.shields.io/badge/status-in%20development-F5B84B" alt="Status: in development">
</p>

<p align="center">
  <a href="#how-it-works">How it works</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#tech-stack">Tech stack</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#roadmap">Roadmap</a>
</p>

Lester scores card transactions as they happen and decides whether to approve them, send them to review or decline them. It covers the full life of a production model: data, features, training, serving, monitoring and retraining.

> [!NOTE]
> Lester is under active development. This README describes the target design; the [roadmap](#roadmap) shows what is already built.

## How it works

<p align="center">
  <img src="docs/assets/how-it-works.svg" alt="A transaction becomes features, then a calibrated probability, then a cost-based decision: approve, review or decline" width="100%">
</p>

The model only estimates a probability. A separate policy turns it into a decision by comparing what each option would cost, so thresholds can change without retraining.

**Request**

```json
{
  "transaction_id": "tx_01J9Z8",
  "card_id": "c_7f3a91",
  "timestamp": "2020-10-14T02:31:07Z",
  "amount": 842.50,
  "merchant_id": "m_4411",
  "category": "shopping_net",
  "card_location": { "lat": 40.71, "lon": -74.00 },
  "merchant_location": { "lat": 41.88, "lon": -87.63 }
}
```

**Response** (illustrative values)

```json
{
  "transaction_id": "tx_01J9Z8",
  "fraud_probability": 0.87,
  "decision": "decline",
  "reasons": ["HIGH_VELOCITY_1H", "UNUSUAL_AMOUNT", "NIGHT_TIME"],
  "model_version": "12",
  "policy_version": "2026-01",
  "degraded": false
}
```

## Key features

- **Real-time behavior:** spending velocity, unusual amounts and new merchants, computed per card.
- **Built for imbalance:** fraud is well under 1% of the main dataset, so models are compared on PR-AUC and cost, never accuracy.
- **No peeking at the future:** time-based splits, delayed labels and tests for data leakage.
- **Same features everywhere:** a parity test checks that training and serving compute identical values.
- **Safe releases:** challengers run in shadow mode, and rollback is a single alias change.
- **Full monitoring:** service health, data quality, drift and model performance.

## Architecture

```mermaid
flowchart LR
    C[Client / Simulator] -->|transactions and labels| A[FastAPI]
    A <-->|card history| R[(Redis)]
    A -->|predictions| P[(PostgreSQL)]
    K[Kaggle dataset] --> T[Prefect flows]
    T -->|runs and models| M[MLflow]
    M -->|champion model| A
    P --> E[Evidently]
    E -.->|suggests retraining| T
    A -->|metrics| O[Prometheus + Grafana]
    P --> O
```

## Tech stack

| Area | Tools |
|---|---|
| Modeling | XGBoost, LightGBM, scikit-learn, Optuna, SHAP |
| Serving | FastAPI, Redis, PostgreSQL |
| MLOps | MLflow, Prefect, SeaweedFS |
| Monitoring | Evidently, Prometheus, Grafana |
| Quality | Pandera, pytest, Testcontainers, Ruff, mypy |
| Environment | Docker Compose, uv, GitHub Actions |

## Getting started

> [!IMPORTANT]
> These commands describe the planned workflow and will work as each roadmap phase lands.

You need Docker with Compose, Git, Make and a Kaggle account. Python, uv and every library run inside Docker. On Windows, work from WSL2.

```bash
make setup      # create .env, build the dev image and enable pre-commit
make up         # start the core services
make data       # download, validate and clean the dataset
make train      # train and register a candidate model
make promote VERSION=1
```

| Service | URL |
|---|---|
| API docs | http://localhost:8000/docs |
| MLflow | http://localhost:5000 |
| Prefect | http://localhost:4200 |
| Grafana | http://localhost:3000 |

Prefect and Grafana start with `make up-all`.

## Project structure

```text
lester/
├── configs/          # Features, training, policy and monitoring settings
├── docker/           # Dockerfiles and service configuration
├── docs/             # Decisions, model card, data card and runbook
├── migrations/       # Database migrations
├── notebooks/        # Exploration and error analysis
├── src/lester/
│   ├── domain/       # Decision policy and fallback rules
│   ├── data/         # Download, validation and time-based splits
│   ├── features/     # Shared offline and online features
│   ├── training/     # Tuning, calibration, evaluation and registry
│   ├── serving/      # Scoring API
│   ├── monitoring/   # Drift, performance and alerts
│   ├── pipelines/    # Prefect flows
│   └── simulator/    # Traffic replay with delayed labels
└── tests/            # Unit, integration, parity, model and load tests
```

## Data

The main dataset is a public, simulated set of card transactions generated with Sparkov, so its results will look better than real-world ones. [IEEE-CIS](https://www.kaggle.com/competitions/ieee-fraud-detection/overview) is used later to test the modeling approach on real data. No dataset is stored in this repository.

Lester is a learning project. It is not PCI DSS compliant and should not process real card data.
