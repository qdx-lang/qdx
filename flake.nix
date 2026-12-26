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

      docsPagesInReadingOrder = [
        "_index"
        "learn/_index"
        "learn/tour"
        "learn/start"
        "learn/values"
        "learn/records"
        "learn/errors"
        "learn/tests"
        "learn/modules"
        "learn/capabilities"
        "learn/generics"
        "learn/memory"
        "guides/_index"
        "guides/differences"
        "guides/patterns"
        "language/_index"
        "language/programs"
        "language/types"
        "language/functions"
        "language/operators"
        "language/records"
        "language/lists"
        "language/modules"
        "language/tests"
        "language/generics"
        "language/macros"
        "language/ambients"
        "language/regions"
        "language/builtins"
        "language/grammar"
        "library/_index"
        "library/builtin"
        "library/bytes"
        "library/text"
        "library/traits"
        "library/collections"
        "library/io"
        "library/json"
        "library/testing"
        "library/system"
        "errors/_index"
        "errors/source"
        "errors/names"
        "errors/types"
        "errors/records"
        "errors/type-parameters"
        "errors/modules"
        "errors/tests"
        "errors/opaque-types"
        "errors/constants"
        "errors/ambients"
        "errors/closures"
        "errors/os"
        "errors/runtime"
        "errors/loops"
        "tools/_index"
        "tools/commands"
        "internals/_index"
        "internals/compiler"
        "internals/generated-code"
        "internals/bootstrapping"
        "internals/adding-tests"
        "internals/reasons"
        "internals/numbers"
        "internals/mathematics"
        "project/_index"
        "project/status"
        "project/building"
      ];

      docsSite =
        pkgs:
        pkgs.runCommand "qdx-docs" { nativeBuildInputs = [ pkgs.hugo ]; } ''
          cp -r ${./docs} $TMPDIR/docs
          chmod -R u+w $TMPDIR/docs
          hugo --source $TMPDIR/docs \
            --cacheDir $TMPDIR/hugo-cache --destination $out --minify --panicOnWarning
          for page in ${toString docsPagesInReadingOrder}; do
            test -f $TMPDIR/docs/content/$page.md
            awk 'NR == 1 && $0 == "---" { front = 1; next }
                 front && /^title: / { print "# " substr($0, 8); print ""; next }
                 front && $0 == "---" { front = 0; next }
                 !front' $TMPDIR/docs/content/$page.md \
              | sed -E 's/\(\{\{< relref "([^"]*)" >\}\}\)/(\1)/g'
            echo
          done > $out/qdx.md
          test "$(find $TMPDIR/docs/content -name '*.md' | wc -l)" = "${toString (builtins.length docsPagesInReadingOrder)}"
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
