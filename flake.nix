{
  description = "ajmx — agent-first JMX CLI";

  nixConfig = {
    extra-substituters = [ "https://ajmx.cachix.org" ];
    extra-trusted-public-keys = [
      "ajmx.cachix.org-1:GIHBWC7DAYdQHwsuTKF6ouPF0ziSXtxRcktMOr4xXMk="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.treefmt-nix.flakeModule
        inputs.git-hooks.flakeModule
      ];

      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      perSystem =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          graalvm = pkgs.graalvmPackages.graalvm-ce;
          pnpm = pkgs.callPackage ./nix/pnpm.nix { };
        in
        {
          packages = rec {
            ajmx = pkgs.callPackage ./nix/ajmx.nix { };
            default = ajmx;
          };

          checks = {
            inherit (config.packages) ajmx;
          };

          treefmt = {
            projectRootFile = "flake.nix";
            flakeCheck = false;
            programs.nixfmt.enable = true;
          };

          pre-commit.settings.hooks = {
            treefmt.enable = true;

            gitleaks.enable = true;

            convco.enable = true;

            end-of-file-fixer.enable = true;
            trim-trailing-whitespace.enable = true;
            check-merge-conflicts = {
              enable = true;
              args = [ "--assume-in-merge" ];
            };
            check-added-large-files = {
              enable = true;
              args = [ "--enforce-all" ];
            };
            detect-private-keys.enable = true;

            typos = {
              enable = true;
              files = "\\.md$";
              settings.ignored-words = [
                "Cahce"
                "patern"
                "writeable"
              ];
            };
            markdownlint = {
              enable = true;
              settings.configuration = {
                default = true;
                MD013 = false;
                MD031.list_items = false;
                MD033 = false;
                MD060 = false;
              };
            };

            arbitre = {
              # nixpkgs has no arbitre 3.2.0 for aarch64-linux: a test with a time limit fails there.
              # CI still runs this hook on x86_64-linux and aarch64-darwin.
              enable = pkgs.stdenv.hostPlatform.system != "aarch64-linux";
              package = pkgs.arbitre;
              entry = "${lib.getExe pkgs.arbitre} --shellcheck=${lib.getExe pkgs.shellcheck} --pyflakes=${lib.getExe pkgs.python3Packages.pyflakes}";
              files = "^\\.github/|(^|/)action\\.ya?ml$";
              pass_filenames = false;
            };
          };

          devShells.default = pkgs.mkShell {
            packages = [
              graalvm
              pkgs.hyperfine
            ]
            ++ config.pre-commit.settings.enabledPackages;

            JAVA_HOME = graalvm.home;
            GRAALVM_HOME = graalvm.home;

            shellHook = config.pre-commit.shellHook;
          };

          devShells.docs = pkgs.mkShellNoCC {
            packages = [
              pkgs.nodejs_26
              (lib.warnIf (lib.versionAtLeast pkgs.pnpm.version pnpm.version)
                "nixpkgs has caught up with pnpm ${pnpm.version}: use pkgs.pnpm and delete nix/pnpm.nix"
                pnpm
              )
            ]
            ++ config.pre-commit.settings.enabledPackages;

            shellHook = config.pre-commit.shellHook;
          };
        };
    };
}
