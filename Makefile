QDX_SRC = $(sort $(wildcard std/*.qdx)) $(sort $(wildcard compiler/*.qdx))

.PHONY: all test seed clean

all: build/qdx3

build/qdx1: bootstrap/qdx $(QDX_SRC)
	mkdir -p build
	bootstrap/qdx $(QDX_SRC) -o build/qdx1

build/qdx2: build/qdx1
	build/qdx1 $(QDX_SRC) -o build/qdx2

build/qdx3: build/qdx2
	build/qdx2 $(QDX_SRC) -o build/qdx3

test: build/qdx3
	cmp build/qdx2 build/qdx3
	./tests/run.sh build/qdx3

seed: test
	cp build/qdx3 bootstrap/qdx

clean:
	rm -rf build
