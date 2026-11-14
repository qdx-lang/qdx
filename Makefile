OCAMLOPT ?= ocamlopt
SEED_MODULES = ast diag lexer parser check linux codegen elf main
SEED_SRC = $(SEED_MODULES:%=seed/%.ml)

.PHONY: all test clean

all: build/qdx0

build/qdx0: $(SEED_SRC)
	mkdir -p build/seed
	cp $(SEED_SRC) build/seed/
	cd build/seed && $(OCAMLOPT) -warn-error +a -o ../qdx0 $(SEED_MODULES:%=%.ml)

test: build/qdx0
	./tests/run.sh

clean:
	rm -rf build
