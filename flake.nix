{
  description = "Blood-language rewrite of Barman (in progress)";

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
      # Lua's source is architecture-independent. Build its shared library for
      # Intel here instead of asking nixpkgs for x86_64-darwin (which is no
      # longer supported on the unstable input).
      luaX86 = pkgs.runCommand "lua-5.4-x86_64-darwin" {
        nativeBuildInputs = [ pkgs.clang pkgs.gnutar pkgs.gzip ];
        src = pkgs.lua5_4.src;
      } ''
        mkdir -p "$out/lib" "$TMPDIR/lua"
        export SDKROOT=${pkgs.apple-sdk.sdkroot}
        tar -xzf "$src" -C "$TMPDIR/lua"
        cd "$TMPDIR/lua"/lua-*/src
        ${pkgs.clang}/bin/clang -target x86_64-apple-macos10.15 -isysroot "$SDKROOT" -dynamiclib \
          -DLUA_USE_MACOSX -Wl,-install_name,@rpath/liblua.dylib -o "$out/lib/liblua.dylib" \
          -I. lapi.c lcode.c lctype.c ldebug.c ldo.c ldump.c lfunc.c lgc.c llex.c \
          lmem.c lobject.c lopcodes.c lparser.c lstate.c lstring.c ltable.c \
          ltm.c lundump.c lvm.c lzio.c lauxlib.c lbaselib.c ldblib.c liolib.c \
          lmathlib.c loadlib.c loslib.c lstrlib.c ltablib.c lutf8lib.c lcorolib.c linit.c \
          -lm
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
          app="$out/Applications/Barman.app"
          mkdir -p "$app/Contents/MacOS"
          cp "$out/bin/barman" "$app/Contents/MacOS/barman"
          cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleDisplayName</key><string>Barman</string>
  <key>CFBundleExecutable</key><string>barman</string>
  <key>CFBundleIdentifier</key><string>com.olisikh.barman</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Barman</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>0.1.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Barman controls media apps such as Spotify for its status-bar widgets.</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
          runHook postBuild
        '';
        postFixup = ''
          /usr/bin/codesign --force --sign - --identifier com.olisikh.barman -r='designated => identifier "com.olisikh.barman"' "$out/Applications/Barman.app"
          /usr/bin/codesign --force --sign - --identifier com.olisikh.barman -r='designated => identifier "com.olisikh.barman"' "$out/bin/barman"
        '';
        doCheck = false;
        meta = {
          description = "Barman Blood rewrite bootstrap; full functionality is not implemented";
          homepage = "https://github.com/olisikh/barman-blood";
          mainProgram = "barman";
          platforms = [ system ];
        };
      };
      barmanBloodX86 = pkgs.stdenv.mkDerivation {
        pname = "barman-blood";
        version = "0.1.0";
        src = nixBuildSource;
        nativeBuildInputs = [ pkgs.clang ];
        dontConfigure = true;
        # The resulting Mach-O is Intel, but the build itself runs on arm64.
        # Don't execute it here: use Rosetta (or an Intel Mac) for runtime tests.
        buildPhase = ''
          runHook preBuild
          export BLOOD_CC=${pkgs.clang}/bin/clang
          export MACOSX_DEPLOYMENT_TARGET=10.15
          export SDKROOT=${pkgs.apple-sdk.sdkroot}
          export HOME="$TMPDIR/home"
          export BLOOD_PKG_CACHE="$TMPDIR/blood-pkg-cache"
          export BLOOD_OFFLINE=1
          mkdir -p "$HOME" "$BLOOD_PKG_CACHE" lib
          cp ${luaX86}/lib/liblua.dylib lib/liblua.dylib
          ${bloodToolchain}/blood pkg lock --offline
          ${bloodToolchain}/blood --frozen check
          mkdir -p "$out/bin"
          ${bloodToolchain}/blood --frozen build barman_blood.main --target x86_64-apple-darwin -o "$out/bin/barman"
          mkdir -p "$out/lib"
          cp ${luaX86}/lib/liblua.dylib "$out/lib/liblua.dylib"
          ln -s barman "$out/bin/barman-blood"
          app="$out/Applications/Barman.app"
          mkdir -p "$app/Contents/MacOS"
          cp "$out/bin/barman" "$app/Contents/MacOS/barman"
          cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleDisplayName</key><string>Barman</string>
  <key>CFBundleExecutable</key><string>barman</string>
  <key>CFBundleIdentifier</key><string>com.olisikh.barman</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Barman</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>0.1.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Barman controls media apps such as Spotify for its status-bar widgets.</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
          install_name_tool -add_rpath "$out/lib" "$app/Contents/MacOS/barman"
          runHook postBuild
        '';
        postFixup = ''
          /usr/bin/codesign --force --sign - --identifier com.olisikh.barman -r='designated => identifier "com.olisikh.barman"' "$out/Applications/Barman.app"
          /usr/bin/codesign --force --sign - --identifier com.olisikh.barman -r='designated => identifier "com.olisikh.barman"' "$out/bin/barman"
        '';
        doCheck = false;
        meta = {
          description = "Barman Blood rewrite for Intel macOS (cross-built on arm64)";
          homepage = "https://github.com/olisikh/barman-blood";
          mainProgram = "barman";
          # Built by an arm64 Darwin host; output is x86_64-apple-darwin.
          platforms = [ "aarch64-darwin" ];
        };
      };
    in {
      packages.${system} = {
        default = barmanBlood;
        barman-blood = barmanBlood;
        barman = barmanBlood;
      };
      packages.x86_64-darwin = {
        default = barmanBloodX86;
        barman-blood = barmanBloodX86;
        barman = barmanBloodX86;
      };

      darwinModules.default = import ./nix/darwin-module.nix { inherit self; };
      darwinModules.barman = self.darwinModules.default;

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
