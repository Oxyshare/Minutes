CFLAGS = -std=gnu11 -Wall -Wextra -Werror -Ibuild -Isrc
CORE = src/powerlog.c src/clock.c src/draw.c src/art.S
DEPS = Makefile src/clock.h src/powerlog.h build/art.h build/art.bin
# Zig 0.13 does not track the assembler's .incbin input in its cache key.
ART_HASH = $(shell sha256sum build/art.bin | cut -d' ' -f1)
ARM = zig cc -DART_SHA256=$(ART_HASH) -target arm-linux-musleabi -mcpu=arm926ej_s -static -Os -UNDEBUG
ART = $(if $(wildcard tools/base),tools/base,../k3clock/k3clock.koplugin)
.PHONY: all check arm-check package
all: build/k3clock
build/art.h build/art.bin &: tools/art.py tools/labels.gray tools/labels.txt $(ART)/art.gray $(ART)/k3art.lua
	python3 tools/art.py
build/k3clock: $(CORE) src/main.c $(DEPS)
	$(ARM) $(CFLAGS) $(CORE) src/main.c -lm -o $@
build/test: $(CORE) tests/test.c $(DEPS) src/main.c
	$(CC) $(CFLAGS) -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -no-pie $(CORE) tests/test.c -lm -o $@
build/arm-test: $(CORE) tests/test.c $(DEPS) src/main.c
	$(ARM) $(CFLAGS) $(CORE) tests/test.c -lm -o $@
check: build/test build/power-test
	cd build && TZ=UTC0 ./test && sha256sum preview-*.bin > host.sha
	python3 tests/preview.py
	python3 tests/launcher.py
	TZ=UTC0 python3 tests/powerlog.py build/power-test
arm-check: check build/k3clock build/arm-test build/device-test build/power-test-arm
	cd build && TZ=UTC0 qemu-arm -cpu arm1136 ./arm-test && sha256sum -c host.sha
	TZ=UTC0 python3 tests/powerlog.py qemu-arm -cpu arm1136 build/power-test-arm
	cd build && for mode in probe run busy unsupported; do qemu-arm -cpu arm1136 ./device-test $$mode || exit 1; done
package: all
	python3 tools/package.py
build/device-test: $(CORE) tests/device.c $(DEPS) src/main.c
	$(ARM) $(CFLAGS) $(CORE) tests/device.c -lm -o $@
build/power-test: tests/powerlog.c src/powerlog.c $(DEPS)
	$(CC) $(CFLAGS) -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -no-pie src/powerlog.c tests/powerlog.c -lm -o $@
build/power-test-arm: tests/powerlog.c src/powerlog.c $(DEPS)
	$(ARM) $(CFLAGS) src/powerlog.c tests/powerlog.c -lm -o $@
