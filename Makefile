# =============================================================================
#  Makefile — Curso Terraform
# =============================================================================
#
#  Objetivo
#  --------
#  Automatizar el flujo de trabajo de Terraform para las clases del curso.
#  Cada clase (01-intro, 02-outputs, ...) es un "root module" independiente,
#  por lo que se selecciona con la variable DIR.
#
#  Uso rápido
#  ----------
#    make help                     # Lista todos los comandos disponibles
#    make init  DIR=01-intro       # Inicializa la clase 01
#    make plan  DIR=06-ec2         # Genera plan.out para la clase 06
#    make apply DIR=06-ec2         # Aplica el plan guardado de la clase 06
#    make fmt                      # Formatea todo el repositorio
#    make check DIR=03-almacenamiento
#    make destroy DIR=03-almacenamiento
#
#  Variables configurables (se pueden pasar por CLI o exportar)
#  -----------------------------------------------------------
#    DIR   Clase/directorio sobre el que se opera        (default: 01-intro)
#    TF    Binario de Terraform                          (default: terraform)
#    PLAN  Nombre del archivo de plan                    (default: plan.out)
#    ARGS  Argumentos extra para el subcomando de TF     (ej: ARGS='-var=x=y')
#    NAME  Nombre del workspace                          (workspace-new)
#    ADDR  Dirección del recurso en HCL                  (import/taint/untaint)
#    ID    ID remoto del recurso o lock id               (import/force-unlock)
#    SKIP  Clases a excluir en los targets "all-*"       (ver sección Calidad)
#
#  Requisitos
#  ----------
#    - terraform en el PATH
#    - make
#    - (opcional) graphviz para `make graph`
#
#  Notas
#  -----
#    - Los targets son delgados a propósito: cada uno ejecuta un único
#      subcomando de Terraform, así el Makefile documenta el flujo sin
#      esconder comportamiento.
#    - Los comandos destructivos (destroy, apply-auto) piden confirmación o
#      están marcados como ⚠️ en la ayuda.
#    - Ojo: en este repositorio los plan.out están versionados (git tracked).
#      `make clean-plan` los borra del disco; úsalo solo si vas a actualizar
#      el commit correspondiente.
#    - Los comandos que dependen de herramientas externas o que son muy
#      destructivos están al final, comentados, listos para descomentar.
#
# =============================================================================


# =============================================================================
#  1. Configuración
# =============================================================================

SHELL := /bin/bash

# --- Entradas del usuario ---------------------------------------------------
TF   ?= terraform
DIR  ?= 01-intro
PLAN ?= plan.out
ARGS ?=
NAME ?=
ADDR ?=
ID   ?=
SKIP ?=

# --- Derivados --------------------------------------------------------------
# Prefijo común: -chdir evita tener que hacer `cd` en cada receta y mantiene
# las rutas relativas (plan.out, tfvars, etc.) dentro del directorio de la clase.
TF_CMD = $(TF) -chdir=$(DIR)

# Detecta automáticamente las clases: directorios de primer nivel con main.tf.
# `SKIP` permite excluirlas de los targets masivos, por ejemplo clases cuyo
# backend remoto aún no está configurado.
DIRS := $(filter-out $(SKIP),$(patsubst %/,%,$(sort $(dir $(wildcard */main.tf)))))

# `make` sin argumentos muestra la ayuda en lugar de intentar construir algo.
.DEFAULT_GOAL := help

.PHONY: help version check-dir init init-backend get fmt fmt-check validate \
        plan apply apply-auto destroy output show state-list console providers \
        modules refresh test graph import taint untaint workspace-list \
        workspace-new workspace-select check all-init all-validate all-check \
        clean-plan clean


# =============================================================================
#  2. Ayuda
# =============================================================================

##@ Ayuda

help: ## Muestra esta ayuda agrupada por secciones
	@echo ""
	@echo "Curso Terraform — comandos disponibles"
	@echo "======================================"
	@awk 'BEGIN {FS = ":.*##"} \
		/^[a-zA-Z0-9_-]+:.*?##/ { printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2 } \
		/^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) }' $(MAKEFILE_LIST)
	@echo ""
	@echo "Clases detectadas : $(DIRS)"
	@echo "Valores actuales  : DIR=$(DIR)  TF=$(TF)  PLAN=$(PLAN)"
	@echo ""
	@echo "Ejemplo           : make plan DIR=06-ec2"
	@echo ""

version: ## Muestra la versión de Terraform instalada
	$(TF) version

# Guardia reutilizable: falla con un mensaje claro si DIR no es una clase
# válida (por ejemplo, un typo en el nombre del directorio).
check-dir:
	@test -f "$(DIR)/main.tf" || { \
		echo "ERROR: '$(DIR)/main.tf' no existe."; \
		echo "       Clases disponibles: $(DIRS)"; \
		exit 1; \
	}


# =============================================================================
#  3. Flujo principal (init → validate → plan → apply → destroy)
# =============================================================================

##@ Flujo principal

init: check-dir ## Inicializa el directorio de trabajo (descarga providers/módulos)
	$(TF_CMD) init $(ARGS)

init-backend: check-dir ## Reconfigura el backend remoto (ej: ARGS='-backend-config=bucket=mi-bucket')
	$(TF_CMD) init -reconfigure $(ARGS)

get: check-dir ## Instala o actualiza los módulos remotos declarados
	$(TF_CMD) get $(ARGS)

validate: check-dir ## Valida sintaxis y referencias internas (requiere `init`)
	$(TF_CMD) validate

plan: check-dir ## Genera un plan y lo guarda en $(DIR)/$(PLAN)
	$(TF_CMD) plan -out=$(PLAN) $(ARGS)

# Nota: `apply` aplica el plan guardado tal cual. Si modificaste los .tf
# después de generarlo, Terraform rechazará el plan (o aplicarás cambios
# viejos), así que vuelve a ejecutar `make plan` antes de aplicar.
apply: check-dir ## Aplica el plan guardado; si no existe, lo genera primero
	@if [ -f "$(DIR)/$(PLAN)" ]; then \
		echo ">> Aplicando plan guardado: $(DIR)/$(PLAN)"; \
		$(TF_CMD) apply "$(PLAN)"; \
	else \
		echo ">> No existe $(DIR)/$(PLAN): generando plan y aplicando"; \
		$(TF_CMD) plan -out=$(PLAN) $(ARGS) && $(TF_CMD) apply "$(PLAN)"; \
	fi

apply-auto: check-dir ## ⚠️ Aplica sin revisar el plan (útil solo en laboratorios)
	$(TF_CMD) apply -auto-approve $(ARGS)

destroy: check-dir ## ⚠️ Destruye la infraestructura de la clase (pide confirmación)
	$(TF_CMD) destroy $(ARGS)


# =============================================================================
#  4. Estado y recursos existentes
# =============================================================================

##@ Estado y recursos existentes

state-list: check-dir ## Lista los recursos registrados en el estado
	$(TF_CMD) state list

refresh: check-dir ## Sincroniza el estado con la infraestructura real de AWS
	$(TF_CMD) refresh $(ARGS)

import: check-dir ## Importa un recurso existente: ADDR=aws_s3_bucket.x ID=mi-bucket
	@if [ -z "$(ADDR)" ] || [ -z "$(ID)" ]; then \
		echo "Uso: make import DIR=<clase> ADDR=<recurso> ID=<id-remoto>"; \
		exit 1; \
	fi
	$(TF_CMD) import "$(ADDR)" "$(ID)"

taint: check-dir ## Marca un recurso para que se recree en el próximo apply
	@if [ -z "$(ADDR)" ]; then \
		echo "Uso: make taint DIR=<clase> ADDR=<recurso>"; \
		exit 1; \
	fi
	$(TF_CMD) taint "$(ADDR)"

untaint: check-dir ## Quita la marca "tainted" de un recurso
	@if [ -z "$(ADDR)" ]; then \
		echo "Uso: make untaint DIR=<clase> ADDR=<recurso>"; \
		exit 1; \
	fi
	$(TF_CMD) untaint "$(ADDR)"


# =============================================================================
#  5. Inspección y utilidades
# =============================================================================

##@ Inspección y utilidades

output: check-dir ## Muestra los valores de salida del módulo raíz
	$(TF_CMD) output $(ARGS)

show: check-dir ## Muestra el estado actual (o un plan: ARGS=plan.out)
	$(TF_CMD) show $(ARGS)

console: check-dir ## Abre la consola interactiva para probar expresiones
	$(TF_CMD) console

providers: check-dir ## Lista los providers requeridos por la configuración
	$(TF_CMD) providers

modules: check-dir ## Lista los módulos declarados en el directorio
	$(TF_CMD) modules

test: check-dir ## Ejecuta los tests de Terraform (*.tftest.hcl)
	$(TF_CMD) test $(ARGS)

graph: check-dir ## Genera un diagrama del plan en $(DIR)/graph.png (requiere graphviz)
	$(TF_CMD) graph -type=plan | dot -Tpng > $(DIR)/graph.png
	@echo ">> Generado: $(DIR)/graph.png"


# =============================================================================
#  6. Workspaces
# =============================================================================

##@ Workspaces

workspace-list: check-dir ## Lista los workspaces existentes
	$(TF_CMD) workspace list

workspace-new: check-dir ## Crea un workspace: NAME=dev
	@if [ -z "$(NAME)" ]; then \
		echo "Uso: make workspace-new DIR=<clase> NAME=<nombre>"; \
		exit 1; \
	fi
	$(TF_CMD) workspace new "$(NAME)"

workspace-select: check-dir ## Cambia al workspace indicado: NAME=dev
	@if [ -z "$(NAME)" ]; then \
		echo "Uso: make workspace-select DIR=<clase> NAME=<nombre>"; \
		exit 1; \
	fi
	$(TF_CMD) workspace select "$(NAME)"


# =============================================================================
#  7. Calidad
# =============================================================================

##@ Calidad

# `fmt`/`fmt-check` también procesan los .tfvars, incluidos los locales
# (gitignored) como 01-intro/terraform.tfvars. Si `fmt-check` falla por un
# tfvars local, ejecuta `make fmt` para alinearlo.
fmt: ## Formatea todos los archivos .tf del repositorio (recursivo)
	$(TF) fmt -recursive

# La CI de este repo corre `terraform fmt --check` dentro de 09-ci-cd; aquí se
# usa `-recursive` para cubrir todas las clases desde la raíz. Ambos fallan si
# hay archivos sin formatear, solo cambia el alcance.
fmt-check: ## Verifica el formato sin modificar nada (falla si hay diferencias)
	$(TF) fmt -recursive -check -diff

check: fmt-check validate ## Verifica formato y valida (equivale a lo que corre la CI)

# Targets masivos: recorren todas las clases detectadas. Útiles para CI local.
# Si alguna clase usa un backend remoto sin configurar, exclúyela, por ejemplo:
#   make all-validate SKIP="04-estado-remoto 09-ci-cd"
all-init: ## Ejecuta `init` en todas las clases detectadas
	@for d in $(DIRS); do \
		echo ">> init: $$d"; \
		$(TF) -chdir=$$d init -input=false || exit 1; \
	done

all-validate: ## Valida todas las clases detectadas (requiere `all-init`)
	@for d in $(DIRS); do \
		echo ">> validate: $$d"; \
		$(TF) -chdir=$$d validate || exit 1; \
	done

all-check: fmt-check all-validate ## Verifica formato y valida todas las clases


# =============================================================================
#  8. Limpieza
# =============================================================================

##@ Limpieza

clean-plan: ## ⚠️ Borra los plan.out (están versionados: revisa git status después)
	@find . -name "$(PLAN)" -not -path "*/.terraform/*" -delete
	@echo ">> Planes eliminados (revisa 'git status': en este repo están versionados)"

clean: clean-plan ## Elimina .terraform y planes (NO toca terraform.tfstate)
	@find . -type d -name ".terraform" -prune -exec rm -rf {} +
	@echo ">> Directorios .terraform eliminados"


# =============================================================================
#  9. Comandos que podríamos agregar
# =============================================================================
#
#  Estos targets quedan comentados porque dependen de herramientas externas o
#  porque son destructivos. Para usarlos: descomenta el target y agrégalo a
#  .PHONY. Están agrupados por temática.
#
#  ---------------------------------------------------------------------------
#  A. Análisis estático y seguridad (requiere: tflint, trivy | tfsec)
#  ---------------------------------------------------------------------------
#  lint: ## Análisis estático con tflint
#  	tflint --chdir=$(DIR)
#
#  security: ## Escaneo de configuraciones inseguras con trivy
#  	trivy config $(DIR)
#
#  security-tfsec: ## Alternativa con tfsec
#  	tfsec $(DIR)
#
#  ---------------------------------------------------------------------------
#  B. Documentación y costos (requiere: terraform-docs, infracost)
#  ---------------------------------------------------------------------------
#  docs: ## Genera/actualiza el README de la clase desde los .tf
#  	terraform-docs markdown table --output-file README.md $(DIR)
#
#  cost: ## Estimación de costos del plan con infracost
#  	infracost breakdown --path $(DIR)
#
#  ---------------------------------------------------------------------------
#  C. Estado avanzado (⚠️ destructivos para el estado)
#  ---------------------------------------------------------------------------
#  plan-destroy: ## Previsualiza qué se eliminaría sin borrar nada
#  	$(TF_CMD) plan -destroy -out=$(PLAN) $(ARGS)
#
#  state-rm: ## Quita un recurso del estado sin destruirlo en AWS
#  	$(TF_CMD) state rm "$(ADDR)"
#
#  state-mv: ## Renombra/mueve un recurso dentro del estado
#  	$(TF_CMD) state mv "$(ADDR)" "$(ID)"
#
#  force-unlock: ## Libera un lock atascado: DIR=09-ci-cd ID=<lock-id>
#  	$(TF_CMD) force-unlock "$(ID)"
#
#  ---------------------------------------------------------------------------
#  D. Backend y credenciales
#  ---------------------------------------------------------------------------
#  backend-migrate: ## Migra el estado local a un backend remoto
#  	$(TF_CMD) init -migrate-state $(ARGS)
#
#  login: ## Guarda credenciales para un host remoto (Terraform Cloud/Enterprise)
#  	$(TF) login $(ARGS)
#
#  logout: ## Elimina las credenciales locales de un host remoto
#  	$(TF) logout $(ARGS)
#
#  ---------------------------------------------------------------------------
#  E. Otros subcomandos de Terraform (1.14+)
#  ---------------------------------------------------------------------------
#  query: ## Consulta infraestructura remota (List/query resources)
#  	$(TF_CMD) query $(ARGS)
#
#  metadata: ## Subcomandos de metadatos (ej: metadata functions)
#  	$(TF_CMD) metadata $(ARGS)
#
#  metadata-functions: ## Lista las funciones disponibles en HCL
#  	$(TF_CMD) metadata functions
#
#  ---------------------------------------------------------------------------
#  F. Integración con el repositorio
#  ---------------------------------------------------------------------------
#  pre-commit: ## Ejecuta los hooks de pre-commit sobre todo el repo
#  	pre-commit run --all-files
#
#  ci: all-check ## Alias de verificación completa para pipelines locales
#  	@echo ">> Verificación completa OK"
#
# =============================================================================
