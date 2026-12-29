.DEFAULT_GOAL := help

COMPOSE := docker compose
ALL_PROFILES := --profile pipelines --profile observability --profile tools
WORKER := $(COMPOSE) --profile pipelines run --rm --no-deps prefect-worker
# Con tu usuario, para que los archivos creados en el repositorio sean tuyos.
DEV := $(COMPOSE) run --rm --no-deps --user "$$(id -u):$$(id -g)" -e HOME=/tmp
SPEED ?= 100

.PHONY: help setup env build lock add up up-all start stop down restart ps logs clean-volumes \
	migrate migration psql redis-cli shell data train promote simulate monitor \
	lint format types test check test-all dev-shell

help: ## Mostrar esta ayuda
	@awk 'BEGIN {FS = ":.*##"; printf "\nTargets:\n"} \
		/^[a-zA-Z0-9_-]+:.*?##/ { printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2 } \
		/^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) }' $(MAKEFILE_LIST)
	@echo ""

##@ Entorno
setup: env ## Crear .env, construir la imagen de desarrollo y activar pre-commit
	$(COMPOSE) build dev
	git config core.hooksPath .githooks

env: ## Crear .env desde .env.example si no existe
	@test -f .env || { cp .env.example .env; echo "Creado .env: cambia los valores change-me"; }

build: env ## Construir todas las imágenes
	$(COMPOSE) $(ALL_PROFILES) build

lock: ## Actualizar uv.lock tras editar pyproject.toml
	$(DEV) dev uv lock

add: ## Añadir una dependencia (P="paquete" G=grupo, G es opcional)
	@test -n "$(P)" || { echo 'Uso: make add P="paquete" G=serving'; exit 1; }
	$(DEV) dev uv add --no-sync $(if $(G),--group $(G)) "$(P)"
	$(COMPOSE) build dev

##@ Docker
up: env ## Levantar los servicios base
	$(COMPOSE) up -d --build

up-all: env ## Levantar todos los perfiles
	$(COMPOSE) $(ALL_PROFILES) up -d --build --scale simulator=0

start: ## Iniciar los contenedores detenidos con make stop
	@ids=$$($(COMPOSE) $(ALL_PROFILES) ps -aq); \
		[ -n "$$ids" ] || { echo "No hay contenedores: usa make up o make up-all"; exit 1; }
	$(COMPOSE) $(ALL_PROFILES) start $$($(COMPOSE) $(ALL_PROFILES) ps -a --services)

stop: ## Detener los contenedores sin eliminarlos
	$(COMPOSE) $(ALL_PROFILES) stop

down: ## Detener y eliminar los contenedores (conserva los datos)
	$(COMPOSE) $(ALL_PROFILES) down

restart: ## Reiniciar un servicio (S=api)
	$(COMPOSE) $(ALL_PROFILES) restart $(S)

ps: ## Ver el estado de los servicios
	$(COMPOSE) $(ALL_PROFILES) ps -a

logs: ## Seguir los logs (S=api para uno solo)
	$(COMPOSE) $(ALL_PROFILES) logs -f --tail=100 $(S)

clean-volumes: ## Detener todo y BORRAR los datos (pide confirmación)
	@read -p "Se borran las bases, modelos y artefactos. Escribe 'borrar': " r; [ "$$r" = "borrar" ]
	$(COMPOSE) $(ALL_PROFILES) down -v

##@ Base de datos y consolas
migrate: ## Aplicar las migraciones pendientes
	$(COMPOSE) run --rm migrate

migration: ## Crear una migración (M="descripción")
	@test -n "$(M)" || { echo 'Uso: make migration M="descripción"'; exit 1; }
	$(COMPOSE) run --rm --user "$$(id -u):$$(id -g)" migrate alembic revision --autogenerate -m "$(M)"

psql: ## Abrir psql en la base lester
	$(COMPOSE) exec postgres sh -c 'psql -U "$$POSTGRES_USER" -d lester'

redis-cli: ## Abrir redis-cli
	$(COMPOSE) exec redis redis-cli

shell: ## Abrir una terminal en el contenedor de la API
	$(COMPOSE) exec api bash

##@ Modelo
data: ## Descargar, validar y limpiar el dataset
	$(WORKER) python -m lester.pipelines.prepare_data

train: ## Lanzar el flow de entrenamiento
	$(WORKER) python -m lester.pipelines.train_model

promote: ## Promover una versión a champion (VERSION=n)
	@test -n "$(VERSION)" || { echo "Uso: make promote VERSION=n"; exit 1; }
	$(WORKER) python -m lester.training.registry promote $(VERSION)

simulate: ## Reproducir tráfico acelerado (SPEED=100)
	$(COMPOSE) --profile tools run --rm simulator python -m lester.simulator.replay --speed $(SPEED)

monitor: ## Ejecutar el monitoreo a demanda
	$(WORKER) python -m lester.pipelines.monitor_model

##@ Calidad
lint: ## Revisar estilo y formato con Ruff
	$(DEV) dev ruff check .
	$(DEV) dev ruff format --check .

format: ## Corregir estilo y formato con Ruff
	$(DEV) dev ruff check --fix .
	$(DEV) dev ruff format .

types: ## Revisar tipos con mypy
	$(DEV) dev mypy

test: ## Ejecutar los tests unitarios
	$(DEV) dev pytest tests/unit

check: lint types test ## Lint, tipos y tests unitarios

test-all: ## Todos los tests: unitarios, integración, paridad y modelo
	# Testcontainers crea contenedores: necesita el socket de Docker y root dentro del contenedor.
	$(COMPOSE) run --rm --no-deps --user root -v /var/run/docker.sock:/var/run/docker.sock \
		dev pytest -p no:cacheprovider

dev-shell: ## Abrir una terminal con todas las herramientas
	$(DEV) dev bash
