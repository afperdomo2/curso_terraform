# =============================================================================
#  Makefile — Curso Terraform
# =============================================================================
#
#  Solo comandos que operan sobre todo el repositorio. Cada clase es un root
#  module independiente, así que init/plan/apply/destroy se ejecutan dentro de
#  su directorio con Terraform directamente:
#
#    cd 06-ec2
#    terraform init
#    terraform plan -out=plan.out
#    terraform apply plan.out
#
#  Uso rápido
#  ----------
#    make help          # Lista los comandos disponibles
#    make fmt           # Formatea todo el repositorio
#    make all-init      # Inicializa todas las clases detectadas
#    make all-validate  # Valida todas las clases detectadas
#    make all-check     # Init + formato + validación de todas las clases
#    make clean         # Elimina .terraform (libera espacio; no toca el estado)
#    make clean-all     # Limpieza total: .terraform + plan.out (artefactos locales)
#
#  Variables
#  ---------
#    TF    Binario de Terraform                  (default: terraform)
#    PLAN  Nombre del archivo de plan             (default: plan.out)
#    SKIP  Clases a excluir de los targets all-*  (default: clases con backend
#          remoto pendiente de configurar)
#
# =============================================================================

SHELL := /bin/bash

TF   ?= terraform
PLAN ?= plan.out
SKIP ?= 04-estado-remoto 09-ci-cd

# Clases detectadas: directorios de primer nivel con main.tf.
DIRS := $(filter-out $(SKIP),$(patsubst %/,%,$(sort $(dir $(wildcard */main.tf)))))

.DEFAULT_GOAL := help

.PHONY: help version fmt fmt-check all-init all-validate all-check clean clean-plan clean-all


# =============================================================================
#  Ayuda
# =============================================================================

##@ Repositorio

help: ## Muestra esta ayuda
	@echo ""
	@echo "Curso Terraform — comandos de repositorio"
	@echo "=========================================="
	@awk 'BEGIN {FS = ":.*##"} \
		/^[a-zA-Z0-9_-]+:.*?##/ { printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2 } \
		/^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) }' $(MAKEFILE_LIST)
	@echo ""
	@echo "Clases para all-* : $(DIRS)"
	@echo "Excluidas (SKIP)  : $(SKIP)"
	@echo ""
	@echo "Una clase se trabaja desde su directorio: cd 06-ec2 && terraform plan"
	@echo ""

version: ## Muestra la versión de Terraform instalada
	$(TF) version

fmt: ## Formatea recursivamente los .tf y .tfvars del repositorio
	$(TF) fmt -recursive

fmt-check: ## Verifica el formato sin modificar archivos
	$(TF) fmt -recursive -check -diff


# =============================================================================
#  Clases
# =============================================================================

##@ Clases

# Para inicializar una clase con backend remoto (04 y 09) hay que pasarle
# -backend-config desde su directorio; por eso quedan fuera de SKIP por defecto.
all-init: ## Inicializa todas las clases detectadas
	@for d in $(DIRS); do \
		echo ">> init: $$d"; \
		$(TF) -chdir=$$d init -input=false || exit 1; \
	done

all-validate: ## Valida todas las clases detectadas (requiere all-init)
	@for d in $(DIRS); do \
		echo ">> validate: $$d"; \
		$(TF) -chdir=$$d validate || exit 1; \
	done

all-check: all-init fmt-check all-validate ## Inicializa, verifica formato y valida todas las clases


# =============================================================================
#  Limpieza
# =============================================================================

##@ Limpieza

# `.terraform` guarda los providers descargados (el provider AWS ocupa ~830 MB
# por clase) y los módulos. Es regenerable con `terraform init`; borrarlo no
# afecta al estado ni a los recursos de AWS.
clean: ## Elimina .terraform y artefactos locales (no toca el estado)
	@echo ">> Eliminando directorios .terraform..."
	@find . -type d -name ".terraform" -prune -exec rm -rf {} +
	@find . -type f \( -name ".terraform.tfstate.lock.info" -o -name "crash.log" \) -delete
	@echo ">> Espacio liberado. Ejecuta 'terraform init' en cada clase que vuelvas a usar."

clean-plan: ## Borra los plan.out (artefactos locales ignorados por git)
	@find . -name "$(PLAN)" -not -path "*/.terraform/*" -delete
	@echo ">> Planes eliminados. Se regeneran con 'terraform plan -out=$(PLAN)'."

clean-all: clean clean-plan ## ⚠️ Limpieza total: .terraform + plan.out
