{ host, start, hold, assets, bootstrap, rebuild }:
let
  reflection = rec {
    selfSource = __ENCLAVE2;
    peerSource = __ENCLAVE1;
    peerSourceSha256 = builtins.hashString "sha256" peerSource;
  };

  # Only measure a publisher that references this exact auditor project.
  image = {
    name = "measurement-auditor";
    version = "1.0.0";
    entrypoint = "/app/audit";
    run = start + rebuild + ''
      evaluate peerSource "$OUT/peer-node.nix" | jq -j . | cmp - "$ROOT/app/default.nix"
      echo "Publisher references this auditor byte for byte"
      build_image "$OUT/peer-node.nix" "$OUT/peer-sha256"
      jq -r 'to_entries[] | select(.key | startswith("PCR")) | "\(.key)=\(.value)"' "$OUT/peer-pcr.json"
    '' + hold;
  };

  build = inputs:
    let
      platform = host inputs;
      inherit (platform) nitro pkgs blobs tools eifBuild arch cmdline mkRootfs;
      appEnv = pkgs.buildEnv {
        name = "eif-tools";
        paths = tools ++ [ pkgs.findutils pkgs.cpio pkgs.gzip eifBuild ];
      };
      env = "PATH=${appEnv}/bin";
      rootfs = mkRootfs {
        inherit image appEnv;
        source = reflection.selfSource;
        assets = assets platform env;
      };
    in {
      inherit rootfs;
      eif = nitro.mkEif {
        inherit (image) name version;
        inherit arch cmdline;
        inherit (blobs) kernel kernelConfig;
        ramdisks = [
          (bootstrap platform reflection.selfSource)
          (nitro.mkUserRamdisk { inherit env rootfs; inherit (image) entrypoint; })
        ];
      };
    };
in reflection // { inherit reflection image build; eif = (build {}).eif; }
