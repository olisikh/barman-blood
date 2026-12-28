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
        src = self;
        nativeBuildInputs = [ pkgs.clang ];
        dontConfigure = true;
        buildPhase = ''
          runHook preBuild
          export BLOOD_CC=${pkgs.clang}/bin/clang
          ${bloodToolchain}/blood check
          ${bloodToolchain}/blood test
          mkdir -p "$out/bin"
          ${bloodToolchain}/blood build barman_blood.main -o "$out/bin/barman"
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
    };
}
