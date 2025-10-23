# Nix Flake for Vice

This flake provides reproducible builds for the Vice ATC simulator using Nix with flake-parts.

## Features

- **Native Linux builds** with all required dependencies (SDL2, OpenGL, systemd)
- **Windows cross-compilation** using MinGW
- **Development shell** with Go 1.24, build tools, and all dependencies
- **Additional tools** (crc2vice, dat2vice, weather tools, etc.)

## Quick Start

### Building

```bash
# Build native Linux version (default)
nix build

# Build native Linux version (explicit)
nix build .#vice-native

# Build Windows cross-compiled version
nix build .#vice-windows

# Build all command-line tools
nix build .#vice-tools

# Build everything (vice + all tools)
nix build .#vice-full
```

### Running

```bash
# Run directly without installing
nix run

# Run the built binary
./result/bin/vice
```

### Development

```bash
# Enter development shell with all dependencies
nix develop

# Inside the dev shell, you can use:
make all          # Build native
make windows      # Build Windows (if cross-compile tools available)
go test ./...     # Run tests
gofmt -l .        # Check formatting
staticcheck ./... # Run linter
```

## Available Packages

All packages are available for `x86_64-linux`, `aarch64-linux`, `x86_64-darwin`, and `aarch64-darwin`:

- `vice-native` - Native Linux build of vice
- `vice-windows` - Windows cross-compiled build (x86_64, with `-H=windowsgui`)
- `crc2vice` - CRC to VICE converter
- `crc2vice-eram` - CRC to VICE ERAM converter
- `dat2vice` - Data conversion tool
- `wxscrape` - Weather scraper
- `wxpackage` - Weather packager
- `wxingest` - Weather ingestion tool
- `bundleresources` - Resource bundling tool
- `vice-tools` - All tools bundled together
- `vice-full` - Vice + all tools

## Windows Cross-Compilation

The flake includes full Windows cross-compilation support:

```bash
# Build Windows executable
nix build .#vice-windows

# The result will be at:
./result/bin/vice.exe
```

The Windows build includes:
- MinGW64 cross-compiler
- SDL2 for Windows
- Windows pthread support
- Proper GUI flags (`-H=windowsgui`)

### Using Custom SDL2 for Windows

If you have a custom SDL2 build on your Windows drive, you can modify the flake to use it:

1. Edit `flake.nix` in the `vice-windows` package section
2. Add your custom SDL2 path to `buildInputs`
3. Update `NIX_CFLAGS_COMPILE` and `NIX_LDFLAGS` to point to your SDL2 installation

Example modification:

```nix
vice-windows = buildVice {
  pname = "vice-windows";
  targetPkgs = windowsPkgs;
  buildInputs = with windowsPkgs; [
    SDL2
    windows.pthreads
  ];
  GOOS = "windows";
  GOARCH = "amd64";
  CC = "${windowsPkgs.stdenv.cc}/bin/${windowsPkgs.stdenv.cc.targetPrefix}cc";
  extraLdflags = "-H=windowsgui";
  outputName = "vice.exe";
  # Add custom paths here if needed
  env = {
    # Example: Point to custom SDL2
    # NIX_CFLAGS_COMPILE = "-I/path/to/your/SDL2/include";
    # NIX_LDFLAGS = "-L/path/to/your/SDL2/lib";
  };
};
```

## Development Shell

The development shell (`nix develop`) includes:

**Go toolchain:**
- Go 1.24
- gopls (Go language server)
- gotools
- go-tools

**Build tools:**
- pkg-config
- GNU Make

**Code quality:**
- gofmt
- staticcheck

**Native dependencies:**
- SDL2
- OpenGL (libGL)
- X11 libraries (libX11, libXcursor, libXrandr, etc.)
- systemd

**Cross-compilation tools:**
- MinGW64 cross-compiler
- Windows pthread support

## Updating Dependencies

If you update `go.mod` or `go.sum`, you'll need to update the `vendorHash`:

1. Change the `vendorHash` in `flake.nix` to a dummy value:
   ```nix
   vendorHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
   ```

2. Run the build:
   ```bash
   nix build .#vice-native
   ```

3. Nix will show the actual hash in the error message:
   ```
   got:    sha256-<actual-hash>
   ```

4. Update the `vendorHash` in `flake.nix` with the actual hash

5. Rebuild to verify

## Architecture

The flake uses **flake-parts** for modular configuration:

```
flake.nix
├── perSystem (per-system configuration)
│   ├── packages (buildable outputs)
│   │   ├── vice-native (Linux native)
│   │   ├── vice-windows (Windows cross-compiled)
│   │   └── tools (crc2vice, dat2vice, etc.)
│   ├── devShells (development environments)
│   │   └── default (with Go, SDL2, build tools)
│   └── formatter (alejandra for nix files)
└── buildVice (shared build function)
    ├── CGO support
    ├── SDL2 integration
    ├── Cross-compilation support
    └── Platform-specific flags
```

## CGO and C Dependencies

Vice requires CGO for:
- SDL2 bindings (`github.com/veandco/go-sdl2`)
- OpenGL bindings (`github.com/go-gl/gl`)
- GLFW bindings (`github.com/go-gl/glfw`)
- ImGui bindings (`github.com/AllenDang/cimgui-go`)

The flake properly configures:
- `CGO_ENABLED=1`
- `NIX_CFLAGS_COMPILE` with SDL2 include paths
- `NIX_LDFLAGS` with SDL2 library paths
- All required C libraries in `buildInputs`

## Troubleshooting

### Build fails with "inconsistent vendoring"

This happens when the `vendor/` directory is out of sync with `go.mod`. The flake is configured with `vendorHash = null` to avoid vendoring issues.

**Solution**: Delete the vendor directory if it exists:
```bash
rm -rf vendor
git add -A
git commit -m "Remove vendor directory"
```

The Nix build will fetch dependencies directly without using the vendor directory.

### Windows build fails

Ensure you're building on a Linux system with cross-compilation support:
```bash
nix build .#vice-windows --show-trace
```

### Missing dependencies

Enter the dev shell and check what's available:
```bash
nix develop
pkg-config --list-all | grep -i sdl
go version
```

### Dirty git tree warning

The warning `Git tree is dirty` is normal during development. It means you have uncommitted changes. To suppress it, commit your changes or use `jj` commands to track files.

## CI/CD Integration

This flake can be used in CI/CD:

```yaml
# Example GitHub Actions workflow
- uses: cachix/install-nix-action@v24
  with:
    extra_nix_config: |
      experimental-features = nix-command flakes

- name: Build native Linux
  run: nix build .#vice-native

- name: Build Windows
  run: nix build .#vice-windows

- name: Run tests
  run: nix develop --command go test ./...
```

## License

Vice is licensed under GPL-3.0. See LICENSE.txt for details.
