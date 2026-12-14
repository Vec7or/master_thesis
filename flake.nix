{
  description = "Master thesis: reproducible Typst build";
  inputs.nixpkgs.url = "github:nixos/nixpkgs?ref=26.11";
  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      lib = pkgs.lib;

      # Typst with every package the thesis imports. The packages come from
      # nixpkgs and are therefore pinned by hash through flake.lock. Transitive
      # dependencies (e.g. cetz for timeliney) are pulled in automatically.
      typstEnv = pkgs.typst.withPackages (ps: with ps; [
        arkheion_0_1_2
        glossarium_0_5_10
        timeliney_0_4_0
      ]);
      packagePath = "${typstEnv}/lib/typst/packages";

      # Only the files the document reads, so unrelated changes do not
      # trigger a rebuild.
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions [
          ./main.typ
          ./chapters
          ./glossary
          ./bibliography
          ./assets
        ];
      };
    in {
      # `nix build` compiles the thesis in the sandbox without network access.
      # A package missing from typstEnv makes the build fail instead of being
      # downloaded, so the result depends on flake.lock only.
      packages.${system}.default = pkgs.stdenvNoCC.mkDerivation {
        name = "master-thesis";
        inherit src;
        nativeBuildInputs = [ typstEnv ];
        buildPhase = ''
          runHook preBuild
          typst compile --ignore-system-fonts --creation-timestamp 0 main.typ main.pdf
          runHook postBuild
        '';
        installPhase = ''
          runHook preInstall
          install -Dm644 main.pdf $out/main.pdf
          runHook postInstall
        '';
      };

      devShells.${system}.default = pkgs.mkShell {
        name = "master-thesis";
        buildInputs = [
          typstEnv
          pkgs.tinymist
          pkgs.bashInteractive
        ];
        shellHook = ''
          # Lets tinymist and editors resolve @preview imports from the pinned
          # store copies instead of downloading them.
          export TYPST_PACKAGE_CACHE_PATH=${packagePath}
          export PS1=($name)$PS1
          echo "Welcome to the $name devShell!"
        '';
      };
    };
}
