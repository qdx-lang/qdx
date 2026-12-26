{
  description = "Documentation site of the qdx programming language";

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

      docsSite =
        pkgs:
        pkgs.runCommand "qdx-docs" { nativeBuildInputs = [ pkgs.hugo ]; } ''
          cp -r ${./docs} $TMPDIR/docs
          chmod -R u+w $TMPDIR/docs
          hugo --source $TMPDIR/docs \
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
        };
      });
    };
}
