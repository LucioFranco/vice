.PHONY: all windows windows-run docker

CONTAINER_ID = $(shell docker ps -alq)

all:
	go build -o vice ./cmd/vice

# Build Windows binary from WSL using MinGW cross-compiler
# Uses Nix to provide Go, MinGW, and SDL2 for Windows
windows:
	nix-shell -p go pkgsCross.mingwW64.buildPackages.gcc pkgsCross.mingwW64.SDL2 --run ' \
		export CGO_ENABLED=1; \
		export GOOS=windows; \
		export GOARCH=amd64; \
		export CC=x86_64-w64-mingw32-gcc; \
		export CXX=x86_64-w64-mingw32-g++; \
		export CGO_CFLAGS="-I$$NIX_CC/../x86_64-w64-mingw32/include/SDL2"; \
		export CGO_LDFLAGS="-L$$NIX_CC/../x86_64-w64-mingw32/lib -lmingw32 -lSDL2main -lSDL2 -lwinmm -lole32 -loleaut32 -limm32 -lversion -lsetupapi"; \
		go build -ldflags "-H=windowsgui" -o vice.exe ./cmd/vice'

# Build and run Windows binary (via WSL interop)
windows-run: windows
	./vice.exe

docker:
	docker build . -t vice
	docker run -d vice
	docker cp $(CONTAINER_ID):/usr/local/src/vice/vice .
