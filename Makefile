BINARY := bin/siakad-migrations

.PHONY: build test fmt vet migrate validate info clean

build:
	@mkdir -p bin
	go build -o $(BINARY) ./cmd/migrator

test:
	go test -v ./...

fmt:
	gofmt -w .

vet:
	go vet ./...

migrate: build
	./$(BINARY) migrate

validate: build
	./$(BINARY) validate

info: build
	./$(BINARY) info

clean:
	rm -rf bin
