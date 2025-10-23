{
  description = "Vice - An ATC simulator";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    systems.url = "github:nix-systems/default";
  };

  outputs = inputs @ {
    flake-parts,
    systems,
    ...
  }:
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = import systems;

      perSystem = {
        config,
        self',
        inputs',
        pkgs,
        system,
        ...
      }: let
        # Common build inputs for all platforms
        commonBuildInputs = with pkgs; [
          pkg-config
        ];

        # Native Linux build inputs
        nativeBuildInputs = with pkgs; [
          SDL2
          xorg.libX11
          xorg.libXcursor
          xorg.libXrandr
          xorg.libXinerama
          xorg.libXi
          xorg.libXxf86vm
          libGL
          systemd
        ];

        # Windows cross-compilation setup
        windowsPkgs = pkgs.pkgsCross.mingwW64;

        # Build Vice for a specific platform
        buildVice = {
          pname,
          targetPkgs,
          buildInputs,
          CGO_ENABLED ? "1",
          GOOS ? "",
          GOARCH ? "",
          CC ? "",
          extraLdflags ? "",
          outputName ? "vice",
        }:
          targetPkgs.buildGoModule rec {
            inherit pname;
            version = "0.1.0-dev";

            src = ./.;

            # Use Go module proxy instead of vendoring to avoid vendor directory issues
            proxyVendor = true;
            vendorHash = "sha256-6NuxzdkksIfBXI3xjgvwpl35j89Frdm+lsiakVl/TZM=";

            # Ensure we use go 1.24
            nativeBuildInputs = commonBuildInputs ++ buildInputs;

            # Set environment variables for cross-compiling and CGO
            env = {
              # CGO is required for SDL2 and OpenGL bindings
              CGO_ENABLED = CGO_ENABLED;
            }
            // pkgs.lib.optionalAttrs (buildInputs != []) {
              # Use SDL2 from buildInputs (could be native or cross-compiled)
              NIX_CFLAGS_COMPILE = pkgs.lib.concatStringsSep " " (
                map (dep: "-I${pkgs.lib.getDev dep}/include")
                (builtins.filter (dep: dep ? dev || dep ? out) buildInputs)
              );
            }
            // pkgs.lib.optionalAttrs (GOOS == "windows") {
              # Windows-specific: Link required system libraries for SDL2
              CGO_LDFLAGS = "-lwinmm -lole32 -loleaut32 -limm32 -lversion -lsetupapi";
            }
            // pkgs.lib.optionalAttrs (GOOS != "") {inherit GOOS;}
            // pkgs.lib.optionalAttrs (GOARCH != "") {inherit GOARCH;}
            // pkgs.lib.optionalAttrs (CC != "") {inherit CC;};

            # Remove vendor directory before building to avoid Go 1.24 inconsistencies
            preBuild = ''
              if [ -d vendor ]; then
                echo "Removing vendor directory to avoid vendoring inconsistencies"
                rm -rf vendor
              fi
            '';

            # Build flags - force Go to use mod mode, not vendor
            buildFlags = ["-mod=mod"];

            ldflags =
              [
                "-s"
                "-w"
              ]
              ++ pkgs.lib.optionals (extraLdflags != "") [extraLdflags];

            # Build the main vice executable
            subPackages = ["cmd/vice"];

            # Post-install: rename binary if needed
            postInstall = ''
              if [ -f "$out/bin/vice" ] && [ "${outputName}" != "vice" ]; then
                mv $out/bin/vice $out/bin/${outputName}
              fi
            '';

            meta = with pkgs.lib; {
              description = "A fun ATC simulator";
              homepage = "https://pharr.org/vice";
              license = licenses.gpl3;
              maintainers = [];
              mainProgram = outputName;
              # Allow cross-compilation to platforms not in default list
              platforms = platforms.all;
            };
          };

        # Build additional tools
        buildTool = toolName:
          pkgs.buildGoModule {
            pname = "vice-${toolName}";
            version = "0.1.0-dev";
            src = ./.;
            vendorHash = null;
            subPackages = ["cmd/${toolName}"];
            meta.mainProgram = toolName;
          };
      in {
        packages = {
          # Default package: native Linux build
          default = self'.packages.vice-native;

          # Native Linux build
          vice-native = buildVice {
            pname = "vice";
            targetPkgs = pkgs;
            buildInputs = nativeBuildInputs;
            outputName = "vice";
          };

          # Windows cross-compilation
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
          };

          # Additional tools
          crc2vice = buildTool "crc2vice";
          crc2vice-eram = buildTool "crc2vice-eram";
          dat2vice = buildTool "dat2vice";
          wxscrape = buildTool "wxscrape";
          wxpackage = buildTool "wxpackage";
          wxingest = buildTool "wxingest";
          bundleresources = buildTool "bundleresources";

          # Bundle all tools together
          vice-tools = pkgs.symlinkJoin {
            name = "vice-tools";
            paths = with self'.packages; [
              crc2vice
              crc2vice-eram
              dat2vice
              wxscrape
              wxpackage
              wxingest
              bundleresources
            ];
          };

          # Complete package with vice and all tools
          vice-full = pkgs.symlinkJoin {
            name = "vice-full";
            paths = [
              self'.packages.vice-native
              self'.packages.vice-tools
            ];
          };
        };

        # Development shell
        devShells.default = pkgs.mkShell {
          packages = with pkgs;
            [
              # Go toolchain
              go_1_24
              gopls
              gotools
              go-tools

              # Build tools
              pkg-config
              gnumake

              # Native dependencies
              SDL2
              xorg.libX11
              xorg.libXcursor
              xorg.libXrandr
              xorg.libXinerama
              xorg.libXi
              xorg.libXxf86vm
              libGL
              systemd
            ]
            ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
              # Linux-specific tools
              xorg.xorgserver
            ];

          shellHook = ''
            echo "🎮 Vice ATC Simulator Development Environment"
            echo ""
            echo "Available commands:"
            echo "  make all                  - Build native Linux binary"
            echo "  go test ./...             - Run tests"
            echo "  gofmt -l .                - Check formatting"
            echo "  staticcheck ./...         - Run linter"
            echo ""
            echo "Nix packages:"
            echo "  nix build .#vice-native   - Build native Linux"
            echo "  nix build .#vice-windows  - Build Windows (cross-compile)"
            echo "  nix build .#vice-tools    - Build all tools"
            echo "  nix build .#vice-full     - Build everything"
            echo ""
            echo "Go version: $(go version)"
            echo "SDL2 version: $(pkg-config --modversion sdl2 2>/dev/null || echo 'installed')"
          '';

          # CGO environment
          CGO_ENABLED = 1;
          NIX_CFLAGS_COMPILE = "-I${pkgs.lib.getDev pkgs.SDL2}/include/SDL2";
          NIX_LDFLAGS = "-L${pkgs.lib.getLib pkgs.SDL2}/lib";
        };

        # Formatter for nix files
        formatter = pkgs.alejandra;
      };

      flake = {
        # Additional flake-level outputs can go here
      };
    };
}
