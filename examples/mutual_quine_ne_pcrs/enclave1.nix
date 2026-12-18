{ host, start, hold, assets, bootstrap, rebuild }:
let
  reflection = rec {
    selfSource = __ENCLAVE1;
    peerSource = __ENCLAVE2;
    peerSourceSha256 = builtins.hashString "sha256" peerSource;
  };

  # Build the auditor from its complete project and publish its measurements.
  image = {
    name = "measurement-publisher";
    version = "1.0.0";
    entrypoint = "/app/measure";
    run = start + rebuild + ''
      build_image "$OUT/peer-node.nix" "$OUT/peer-sha256"
      echo "Reference measurements for the auditor"
      cat "$OUT/peer-pcr.json"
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
