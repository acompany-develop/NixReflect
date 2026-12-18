{ host, start, hold }:
let
  reflection = rec {
    selfSource = __ENCLAVE1;
    peerSource = __ENCLAVE2;
    peerSourceSha256 = builtins.hashString "sha256" peerSource;
  };

  # Publish a checksum list that can be used with sha256sum/sha384sum.
  image = {
    name = "checksum-publisher";
    version = "1.0.0";
    entrypoint = "/app/publish";
    run = start + ''
      echo "Checksums for the auditor project"
      sha384sum "$OUT/peer-node.nix" | cut -d" " -f1 > "$OUT/peer-sha384"
      printf '%s  default.nix\n' "$(cat "$OUT/peer-sha256")"
      printf '%s  default.nix\n' "$(cat "$OUT/peer-sha384")"
    '' + hold;
  };

  build = inputs:
    let
      inherit (host inputs) nitro pkgs blobs init tools arch cmdline mkRootfs;
      appEnv = pkgs.buildEnv { name = "publisher-tools"; paths = tools; };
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
