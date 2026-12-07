{
  description = "jlox — Crafting Interpreters tree-walk Lox in Haskell (Nix flakes)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };

        haskellPackages = pkgs.haskellPackages;

        # Library + executable + test suite from the local Cabal project.
        jlox = haskellPackages.callCabal2nix "jlox" ./. { };

        # Development tools that newcomers need inside `nix develop`.
        devTools = with pkgs; [
          cabal-install
          haskell-language-server
          hlint
          ormolu
          nixpkgs-fmt
        ];

      in
      {
        packages = {
          default = jlox;
          jlox = jlox;
        };

        apps.default = {
          type = "app";
          program = "${jlox}/bin/jlox";
        };

        # `nix flake check` builds the package (Cabal test suite), smokes the
        # binary, and verifies ormolu formatting against the pinned tool.
        checks = {
          jlox = jlox;
          jlox-smoke = pkgs.runCommand "jlox-smoke"
            {
              buildInputs = [ jlox ];
            }
            ''
              # Cabal already ran the Hspec/QuickCheck suite while building
              # `jlox`. This check only smokes the installed executable on a
              # tiny program (file mode — not the REPL, which prints prompts).
              cat > prog.lox <<'EOF'
              print "ok";
              EOF
              ${jlox}/bin/jlox prog.lox > out.txt
              grep -qx 'ok' out.txt
              touch $out
            '';
          ormolu = pkgs.runCommand "ormolu-check"
            {
              nativeBuildInputs = [ pkgs.ormolu pkgs.findutils ];
              src = self;
            }
            ''
              # Use the flake source (Git-tracked files). Inline ormolu so the
              # check does not depend on scripts/ being present in odd checkouts.
              cp -r "$src" ./tree
              chmod -R u+w ./tree
              cd tree
              mapfile -t files < <(find app src test -type f -name '*.hs' | sort)
              echo "ormolu --mode check (''${#files[@]} files)"
              ormolu --version
              ormolu --mode check --color never "''${files[@]}"
              touch $out
            '';
        };

        devShells.default = pkgs.mkShell {
          inputsFrom = [ jlox.env ];
          packages = devTools ++ [
            # Handy for running examples without installing globally.
            jlox
          ];
          shellHook = ''
            echo "jlox-haskell Nix shell"
            echo "  cabal build                        # build the interpreter"
            echo "  cabal run jlox                     # REPL (no args) or run a .lox file"
            echo "  cabal test                         # Hspec + QuickCheck"
            echo "  bash scripts/format.sh             # ormolu inplace (flake-pinned)"
            echo "  bash scripts/check-format.sh       # ormolu --mode check"
            echo "  nix build / nix flake check        # package, smoke, ormolu"
          '';
        };
      });
}
