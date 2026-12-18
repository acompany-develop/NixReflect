{ host, start, hold }:
let
  reflection = rec {
    selfSource = __ENCLAVE2;
    peerSource = __ENCLAVE1;
    peerSourceSha256 = builtins.hashString "sha256" peerSource;
  };

  # Audit the return reference before reporting the publisher's digests.
  image = {
    name = "reference-auditor";
    version = "1.0.0";
    entrypoint = "/app/audit";
    run = start + ''
      evaluate peerSource "$OUT/peer-node.nix" | jq -j . | cmp - "$ROOT/app/default.nix"
      sha256sum "$OUT/peer-node.nix" | cut -d" " -f1 | cmp - "$OUT/peer-sha256"
      sha384sum "$OUT/peer-node.nix" | cut -d" " -f1 > "$OUT/peer-sha384"
      jq -n --arg sha256 "$(cat "$OUT/peer-sha256")" --arg sha384 "$(cat "$OUT/peer-sha384")" \
        '{reciprocal: true, sha256: $sha256, sha384: $sha384}'
    '' + hold;
  };

  build = inputs:
    let
      inherit (host inputs) nitro pkgs blobs init tools arch cmdline mkRootfs;
      appEnv = pkgs.buildEnv { name = "auditor-tools"; paths = tools; };
      rootfs = mkRootfs { inherit image appEnv; source = reflection.selfSource; };
    in {
      inherit rootfs;
      eif = nitro.mkEif {
        inherit (image) name version;
        inherit arch cmdline;
        inherit (blobs) kernel kernelConfig;
        ramdisks = nitro.mkRamdisksFrom {
          inherit init rootfs;
          inherit (blobs) nsmKo;
          inherit (image) entrypoint;
          env = "PATH=${appEnv}/bin";
        };
      };
    };
in reflection // { inherit reflection image build; eif = (build {}).eif; }
