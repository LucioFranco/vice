.PHONY: all windows docker

CONTAINER_ID = $(shell docker ps -alq)

all:
	go build -o vice ./cmd/vice

windows:
	nix build .#vice-windows
	cp result/bin/vice.exe ./vice.exe

docker:
	docker build . -t vice
	docker run -d vice
	docker cp $(CONTAINER_ID):/usr/local/src/vice/vice .
