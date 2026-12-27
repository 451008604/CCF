.PHONY: run build test race proto godot pack check
run:
	cd backend && go run .
build:
	cd backend && go build -o bin/ccf .
test:
	cd backend && go test ./...
race:
	cd backend && go test -race ./...
proto:
	protoc -I protocol --go_out=backend/pb --go_opt=paths=source_relative protocol/room.proto
	cd backend && go run ./cmd/gdschema
pack:
	bash tools/check-godot.sh --pack
godot:
	bash tools/check-godot.sh
check: build test godot
