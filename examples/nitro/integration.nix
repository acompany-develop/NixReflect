# Repository integration only. Each project defines its own build and runs
# without this file, the other project, or the transpiler.
{ nitroUtil, system }:
let
  pkgs = nitroUtil.lib.${system}.pkgs;

  # Import just one generated file. No import-from-derivation for NixReflect.
  project = path:
    let
      source = path + "/default.nix";
      program = import source;
    in program.build { inherit nitroUtil system; } // {
      inherit source;
      inherit (program.image) entrypoint;
    };

  nodes = dir: pkgs.runCommand "nixreflect-projects"
    { nativeBuildInputs = [ pkgs.python312 ]; } ''
      export PYTHONPATH=${../../src}
      python3 -m nixreflect ${dir + "/template.json"} "$out"
      mkdir -p "$out/enclave1" "$out/enclave2"
      cp "$out/node___ENCLAVE1.nix" "$out/enclave1/default.nix"
      cp "$out/node___ENCLAVE2.nix" "$out/enclave2/default.nix"
    '';

  verify = current: peer: extra: pkgs.runCommand "verify-${current.rootfs.name}" { } ''
    export NIXREFLECT_ROOT=${current.rootfs}
    export NIXREFLECT_OUT=$PWD/out
    export NIXREFLECT_HOLD=0
    cmp "$NIXREFLECT_ROOT/app/default.nix" ${current.source}
    "$NIXREFLECT_ROOT${current.entrypoint}"
    cmp out/peer-node.nix ${peer.source}
    sha256sum < ${peer.source} | cut -d" " -f1 | cmp - out/peer-sha256
    ${extra}
    touch $out
  '';
in {
  inherit project nodes;

  checkHashes = current: peer: verify current peer ''
    sha384sum < ${peer.source} | cut -d" " -f1 | cmp - out/peer-sha384
  '';

  checkImage = current: peer: verify current peer ''
    diff out/peer-pcr.json ${peer.eif}/pcr.json
    cmp out/peer.eif ${peer.eif}/image.eif
    echo "Reconstructed PCRs and EIF match the independent build."
  '';
}
