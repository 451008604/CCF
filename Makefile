.PHONY: run build test race proto test-proto godot pack check
run:
	cd backend && go run .
build:
	cd backend && go build -o bin/ccf .
test:
	cd backend && go test ./...
race:
	cd backend && go test -race ./...
proto:
	cd backend && go run ./cmd/gdschema
test-proto:
	bash tools/check-godot.sh --proto
pack:
	bash tools/check-godot.sh --pack
godot:
	bash tools/check-godot.sh
check: build test godot
