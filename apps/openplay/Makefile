WASM := target/wasm32-unknown-unknown/release/kiteyard.wasm
PORT ?= 8174
PYTHON ?= python3

.PHONY: build serve check playtest

build:
	cargo build --release --target wasm32-unknown-unknown --locked
	mkdir -p dist
	cp $(WASM) dist/
	cp -R web/. dist/
	cp ../../scripts/games/gamepad.js dist/

serve: build
	$(PYTHON) -m http.server $(PORT) --bind 127.0.0.1 --directory dist

check:
	cargo fmt --check
	cargo clippy --all-targets --locked -- -D warnings
	cargo test --locked

playtest: build
	$(PYTHON) tests/play.py
