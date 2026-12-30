{
  description = "Arkive Web Interface";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-22.05";
    nix-filter.url = "github:numtide/nix-filter";

    # TODO: add flake utils system attrset for multiple arch support
    # flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, nix-filter }:
    let
      system = "x86_64-linux";
      # pkgs = import nixpkgs { inherit system; overlays = [ nix-filter.lib ]; };
      pkgs = import nixpkgs { inherit system; };
      nodejs = pkgs.nodejs-16_x;
      filter = nix-filter.lib.filter;

      node_modules = pkgs.stdenv.mkDerivation {
        __noChroot = true;
        name = "node_modules";

        src = filter {
          root = ./.;
          include = [
            ./package.json
            ./package-lock.json
          ];
        };

        configurePhase = ''
          export HOME=$TMP
        '';

        buildInputs = [ nodejs ];

        buildPhase = ''
          ${nodejs}/bin/npm ci
        '';

        installPhase = ''
          mkdir $out
          mv node_modules $out/node_modules
        '';
      };

      arkive-web = pkgs.stdenv.mkDerivation {
        name = "arkive-web";

        src = filter {
          root = ./.;
          exclude = [
            # ./.svelte-kit
            ./node_modules
          ];
        };

        nativeBuildInputs = [ nodejs ];
        buildPhase = "npm run build";
        configurePhase = ''
          ln -sf ${node_modules}/node_modules node_modules
          export HOME=$TMP
        '';

        # doCheck = true;
        # checkPhase = ''
        #   npm run check
        # '';

        installPhase = ''
          mkdir $out;
          cp -r build $out/build

          # Copy non-generated static files
          cp -R static $out/build/static

          # Wrap the script
          cat <<ENTRYPOINT > $out/entrypoint
          #!${pkgs.stdenv.shell}
          exec "$(type -p node)" "$out/build/index.js" "$$@"
          ENTRYPOINT
          chmod +x $out/entrypoint
        '';

      };

      devShell = pkgs.mkShell {
        buildInputs = [
          nodejs
        ];

        shellHook = ''
          rm -rf ./node_modules
          ln -s ${node_modules}/lib/node_modules ./node_modules
          export PATH="${node_modules}/bin:$PATH"
          zsh
        '';
      };
    in
    {
      defaultPackage.${system} = arkive-web;
      devShells.default = devShell;
    };
}
