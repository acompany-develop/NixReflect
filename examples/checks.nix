# The first three examples have committed output files. Check for drift and
# evaluate their generated programs to verify the claimed quine properties.
# For Nitro, check that adding a node preserves both explicit references.
# The Linux checks in nitro/integration.nix also run the entrypoints.
{ pkgs }:
let
  # >= 3.12 for PEP 695; keep in sync with nitro/integration.nix
  transpile = name: template: pkgs.runCommand "nixreflect-${name}-transpiled"
    { nativeBuildInputs = [ pkgs.python312 ]; } ''
    export PYTHONPATH=${../src}
    mkdir -p $out
    python3 -m nixreflect ${template} $out
  '';

  templateFile = name: ./. + "/${name}/template.json";
  transpiled = name: transpile name (templateFile name);

  # nix-instantiate performs pure evaluation only, but still wants writable
  # state and cache locations (same trick as nitro/platform.nix)
  check = name: script: pkgs.runCommand "nixreflect-e2e-${name}"
    { nativeBuildInputs = [ pkgs.nix pkgs.jq ]; } ''
    export HOME="$TMPDIR/home" XDG_CACHE_HOME="$TMPDIR/cache" \
      NIX_STATE_DIR="$TMPDIR/nix/state" NIX_LOG_DIR="$TMPDIR/nix/log" \
      NIX_CONF_DIR="$TMPDIR/nix/conf"
    mkdir -p "$HOME" "$XDG_CACHE_HOME" "$TMPDIR/nix/state" \
      "$TMPDIR/nix/log" "$TMPDIR/nix/conf"
    evalRaw() { nix-instantiate --eval --strict --json "$1" | jq -j .; }
    digest() { sha256sum "$1" | cut -d" " -f1; }
    ${script}
    touch $out
  '';

  # With only two nodes, selecting the first other ID would also pass.
  # A third, unrelated program must leave both references intact.
  explicitPeers = name:
    let
      programs = builtins.fromJSON (builtins.readFile (templateFile name));
      template = [ { node-id = "__UNRELATED"; code = "null"; } ] ++ programs;
      nodes = transpile name (pkgs.writeText "template.json" (builtins.toJSON template));
    in check name ''
      checkPeer() {
        nix-instantiate --eval --strict --json -A reflection "$1" > node.json
        jq -j .selfSource node.json | cmp - "$1"
        jq -j .peerSource node.json | cmp - "$2"
        [ "$(jq -r .peerSourceSha256 node.json)" = "$(digest "$2")" ]
      }
      checkPeer ${nodes}/node___ENCLAVE1.nix ${nodes}/node___ENCLAVE2.nix
      checkPeer ${nodes}/node___ENCLAVE2.nix ${nodes}/node___ENCLAVE1.nix
    '';

  # The generated default.nix must be the exact source that a peer renders.
  projectCheck = name: check "${name}-projects" ''
    for n in 1 2; do
      mkdir "isolated$n"
      file="isolated$n/default.nix"
      cp ${./. + "/${name}/projects"}/enclave$n/default.nix "$file"
      cmp ${transpiled name}/node___ENCLAVE$n.nix "$file"
      nix-instantiate --eval --strict --json -A selfSource "$file" | jq -j . | cmp - "$file"
      nix-instantiate --eval --strict --json -A image "$file" > image$n.json
      jq -j .run image$n.json > run$n.sh
      bash -n run$n.sh
    done
    [ "$(jq -r .entrypoint image1.json)" != "$(jq -r .entrypoint image2.json)" ]
    if cmp -s run1.sh run2.sh; then
      echo "Expected distinct executables"
      exit 1
    fi
  '';

  driftCheck = name: pkgs.runCommand "nixreflect-drift-${name}" { } ''
    cd ${transpiled name}
    for f in *; do
      echo "comparing $f against the committed copy"
      diff "$f" ${./. + "/${name}"}/"$f"
    done
    touch $out
  '';
in
{
  # Regenerate every template in memory and compare it with its CLI input.
  template-drift = check "templates" ''
    bash ${./.}/generate-templates.sh --check
  '';

  # the node evaluates to its own exact source
  example-quine = check "quine" ''
    d=${transpiled "quine"}
    evalRaw "$d/node___NODE.nix" | cmp - "$d/node___NODE.nix"
  '';

  # each node evaluates to the SHA-256 digest of its peer's source
  example-mutual-quine = check "mutual-quine" ''
    d=${transpiled "mutual_quine"}
    [ "$(evalRaw $d/node___NODE1.nix)" = "$(digest $d/node___NODE2.nix)" ]
    [ "$(evalRaw $d/node___NODE2.nix)" = "$(digest $d/node___NODE1.nix)" ]
  '';

  # three nodes in a cycle: 1 -> 2 -> 3 -> 1
  example-trinity-quine = check "trinity-quine" ''
    d=${transpiled "trinity_quine"}
    [ "$(evalRaw $d/node___NODE1.nix)" = "$(digest $d/node___NODE2.nix)" ]
    [ "$(evalRaw $d/node___NODE2.nix)" = "$(digest $d/node___NODE3.nix)" ]
    [ "$(evalRaw $d/node___NODE3.nix)" = "$(digest $d/node___NODE1.nix)" ]
  '';

  projects-sha = projectCheck "mutual_quine_ne_sha";
  projects-pcrs = projectCheck "mutual_quine_ne_pcrs";
  explicit-peers-sha = explicitPeers "mutual_quine_ne_sha";
  explicit-peers-pcrs = explicitPeers "mutual_quine_ne_pcrs";

  # the committed example outputs are exactly what the transpiler emits today
  transpile-drift-quine = driftCheck "quine";
  transpile-drift-mutual-quine = driftCheck "mutual_quine";
  transpile-drift-trinity-quine = driftCheck "trinity_quine";
}
