{
  description = "Initial Blood-language bootstrap for Barman (incomplete rewrite)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${system};
      bloodVersion = "0.0.25";
      bloodArchive = pkgs.fetchurl {
        url = "https://github.com/anomalyco/blood/releases/download/v${bloodVersion}/blood-${bloodVersion}-macos-arm64.tar.gz";
        hash = "sha256-1IDxPIBaEagpKX/V3MnLDO9x+8u6yuh3Jd0+2qvb5WY=";
      };
      bloodSource = pkgs.fetchFromGitHub {
        owner = "anomalyco";
        repo = "blood";
        rev = "427981f4d5a53da52eaa1f70b75170bd23c2de46";
        hash = "sha256-2u4qny62ikTgKrgdQzO0ZXVj7nXwHL4GJCtEB6c1bFE=";
      };
      # Nix stages the locked TOML source as a workspace member so builds do not
      # rely on Blood's mutable Git/package cache or network access.
      nixBuildSource = pkgs.runCommand "barman-blood-nix-source" {} ''
        mkdir -p "$out/vendor"
        cp -R ${self}/. "$out/"
        cp -R ${bloodSource}/pkg/toml "$out/vendor/toml"
        chmod -R u+w "$out"
        cat > "$out/workspace.blood" <<'EOF'
        Workspace { members: [".", "vendor/toml"] }
        EOF
        grep -Fq 'name: "toml", source: .Blood' "$out/package.blood"
        sed -i 's|name: "toml", source: \.Blood|name: "toml", source: .Path { path: "vendor/toml" }|' "$out/package.blood"
        rm -f "$out/package.lock"
      '';
      bloodToolchain = pkgs.runCommand "blood-${bloodVersion}-macos-arm64" {
        nativeBuildInputs = [ pkgs.gnutar pkgs.gzip ];
      } ''
        mkdir -p "$out"
        tar -xzf ${bloodArchive} -C "$out"
        test -x "$out/blood"
        test -s "$out/std-store/sysroot.k2"
      '';
      barmanBlood = pkgs.stdenv.mkDerivation {
        pname = "barman-blood";
        version = "0.1.0";
        src = nixBuildSource;
        nativeBuildInputs = [ pkgs.clang ];
        buildInputs = [ pkgs.lua5_4 ];
        dontConfigure = true;
        buildPhase = ''
          runHook preBuild
          export BLOOD_CC=${pkgs.clang}/bin/clang
          export HOME="$TMPDIR/home"
          export BLOOD_PKG_CACHE="$TMPDIR/blood-pkg-cache"
          export BLOOD_OFFLINE=1
          mkdir -p "$HOME" "$BLOOD_PKG_CACHE" lib
          cp ${pkgs.lua5_4}/lib/liblua.dylib lib/liblua.dylib
          ${bloodToolchain}/blood pkg lock --offline
          ${bloodToolchain}/blood --frozen check
          ${bloodToolchain}/blood --frozen test
          mkdir -p "$out/bin"
          ${bloodToolchain}/blood --frozen build barman_blood.main -o "$out/bin/barman"
          ln -s barman "$out/bin/barman-blood"
          runHook postBuild
        '';
        doCheck = false;
        meta = {
          description = "Barman Blood rewrite bootstrap; full functionality is not implemented";
          homepage = "https://github.com/olisikh/barman-blood";
          mainProgram = "barman";
          platforms = [ system ];
        };
      };
    in {
      packages.${system} = {
        default = barmanBlood;
        barman-blood = barmanBlood;
        barman = barmanBlood;
      };

      overlays.default = final: prev: {
        barman-blood = barmanBlood;
        barman = barmanBlood;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [ pkgs.clang pkgs.lua5_4 ];
        shellHook = ''
          export PATH="${bloodToolchain}:$PATH"
          export BLOOD_CC=${pkgs.clang}/bin/clang
          mkdir -p lib
          lua_tmp=$(mktemp lib/.lua.XXXXXX)
          cp ${pkgs.lua5_4}/lib/liblua.dylib "$lua_tmp"
          mv -f "$lua_tmp" lib/liblua.dylib
        '';
      };
    };
}
