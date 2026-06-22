.PHONY: build run setup check-secrets clean

# Build the app (ensures Last.fm credentials exist first).
build: check-secrets
	swift build

# Build and run.
run: check-secrets
	swift run

# (Re)configure Last.fm credentials interactively.
setup:
	@bash scripts/setup-secrets.sh

# Create/validate Sources/nanodi/Secrets.swift before building.
check-secrets:
	@bash scripts/setup-secrets.sh

clean:
	swift package clean
