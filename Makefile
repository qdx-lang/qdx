OCAMLOPT ?= ocamlopt
SEED_MODULES = ast diag lexer parser check linux codegen elf main
SEED_SRC = $(SEED_MODULES:%=seed/%.ml)
QDX_SRC = $(sort $(wildcard std/*.qdx)) $(sort $(wildcard compiler/*.qdx))

.PHONY: all test clean

all: build/qdx3

build/qdx0: $(SEED_SRC)
	mkdir -p build/seed
	cp $(SEED_SRC) build/seed/
	cd build/seed && $(OCAMLOPT) -warn-error +a -o ../qdx0 $(SEED_MODULES:%=%.ml)

build/qdx1: build/qdx0 $(QDX_SRC)
	build/qdx0 $(QDX_SRC) -o build/qdx1

build/qdx2: build/qdx1
	build/qdx1 $(QDX_SRC) -o build/qdx2

build/qdx3: build/qdx2
	build/qdx2 $(QDX_SRC) -o build/qdx3

test: build/qdx3
	./tests/run.sh build/qdx0
	cmp build/qdx1 build/qdx2
	cmp build/qdx2 build/qdx3
	./tests/run.sh build/qdx3

clean:
	rm -rf build
