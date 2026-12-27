ROOT := experiments/first-scene
SRC := $(ROOT)/Sources
BIN := .build
APP := $(BIN)/LingQi.app/Contents
EXE := $(APP)/MacOS/LingQi
ACTORS := $(ROOT)/Resources/actors.json
SWIFTC := xcrun swiftc -O -module-cache-path $(BIN)/cache
SECONDS_PER_CASE ?= 600

.PHONY: build run demo test preview baseline profile
build: $(EXE)

$(EXE): $(wildcard $(SRC)/*.swift) $(ACTORS) $(ROOT)/Resources/Info.plist Makefile
	mkdir -p $(APP)/MacOS $(APP)/Resources
	cp $(ACTORS) $(APP)/Resources/
	cp $(ROOT)/Resources/Info.plist $(APP)/
	$(SWIFTC) $(SRC)/*.swift -o $@

run: build
	$(EXE)

demo: build
	$(EXE) --demo completed

$(BIN)/tests: $(SRC)/Scene.swift $(SRC)/Motion.swift $(ROOT)/Tests/main.swift
	mkdir -p $(BIN)
	$(SWIFTC) $^ -o $@

test: $(BIN)/tests
	$(BIN)/tests $(ACTORS)

preview: build
	$(EXE) --preview $(BIN)/preview

$(BIN)/baseline: $(SRC)/Meter.swift $(ROOT)/Baseline/main.swift
	mkdir -p $(BIN)
	$(SWIFTC) $^ -o $@

baseline: $(BIN)/baseline
	$(BIN)/baseline $(SECONDS_PER_CASE)

profile: build
	$(EXE) --profile $(SECONDS_PER_CASE)
