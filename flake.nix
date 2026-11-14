{
  description = "quadx (qdx): documentation site";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      docsThemes =
        pkgs:
        pkgs.linkFarm "qdx-docs-themes" [
          {
            name = "hextra";
            path = pkgs.fetchFromGitHub {
              owner = "imfing";
              repo = "hextra";
              rev = "v0.13.0";
              hash = "sha256-7wS2xUnpSkWfc0aJ9YBc7VasXZDS0m/xX3F0+cbZzeA=";
            };
          }
        ];

      docsSite =
        pkgs:
        pkgs.runCommand "qdx-docs" { nativeBuildInputs = [ pkgs.hugo ]; } ''
          cp -r ${./docs} $TMPDIR/docs
          chmod -R u+w $TMPDIR/docs
          hugo --source $TMPDIR/docs --themesDir ${docsThemes pkgs} \
            --cacheDir $TMPDIR/hugo-cache --destination $out --minify --panicOnWarning
        '';
    in
    {
      packages = forEachSystem (pkgs: {
        docs = docsSite pkgs;
      });

      devShells = forEachSystem (pkgs: {
        default = pkgs.mkShell {
          packages = [ pkgs.hugo ];
          HUGO_THEMESDIR = docsThemes pkgs;
        };
      });
    };
}
