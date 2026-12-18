# auto-generated mutually-referential attestation node -- do not edit
let
  __nixreflect_SELF__ = "__ENCLAVE2";
  __nixreflect_DATA__ = "{\"bodies\":{\"__ENCLAVE1\":\"({ host, start, hold, assets, bootstrap, rebuild }:\\nlet\\n  reflection = rec {\\n    selfSource = (__nixreflect_render__ \\\"__ENCLAVE1\\\");\\n    peerSource = (__nixreflect_render__ \\\"__ENCLAVE2\\\");\\n    peerSourceSha256 = builtins.hashString \\\"sha256\\\" peerSource;\\n  };\\n\\n  # Build the auditor from its complete project and publish its measurements.\\n  image = {\\n    name = \\\"measurement-publisher\\\";\\n    version = \\\"1.0.0\\\";\\n    entrypoint = \\\"/app/measure\\\";\\n    run = start + rebuild + ''\\n      build_image \\\"$OUT/peer-node.nix\\\" \\\"$OUT/peer-sha256\\\"\\n      echo \\\"Reference measurements for the auditor\\\"\\n      cat \\\"$OUT/peer-pcr.json\\\"\\n    '' + hold;\\n  };\\n\\n  build = inputs:\\n    let\\n      platform = host inputs;\\n      inherit (platform) nitro pkgs blobs tools eifBuild arch cmdline mkRootfs;\\n      appEnv = pkgs.buildEnv {\\n        name = \\\"eif-tools\\\";\\n        paths = tools ++ [ pkgs.findutils pkgs.cpio pkgs.gzip eifBuild ];\\n      };\\n      env = \\\"PATH=\${appEnv}/bin\\\";\\n      rootfs = mkRootfs {\\n        inherit image appEnv;\\n        source = reflection.selfSource;\\n        assets = assets platform env;\\n      };\\n    in {\\n      inherit rootfs;\\n      eif = nitro.mkEif {\\n        inherit (image) name version;\\n        inherit arch cmdline;\\n        inherit (blobs) kernel kernelConfig;\\n        ramdisks = [\\n          (bootstrap platform reflection.selfSource)\\n          (nitro.mkUserRamdisk { inherit env rootfs; inherit (image) entrypoint; })\\n        ];\\n      };\\n    };\\nin reflection // { inherit reflection image build; eif = (build {}).eif; }\\n)\\n({\\n  # This library is included in the generated source. Only the host build\\n  # forces the pinned flake. In the enclave, image and reflection are pure data.\\n  host = {\\n    system ? builtins.currentSystem,\\n    nitroUtil ? builtins.getFlake \\\"github:monzo/aws-nitro-util/b529ed6299a49ebe362d3cf618b21d6dac4a2e48\\\"\\n  }:\\n    let\\n      nitro = nitroUtil.lib.\${system};\\n      inherit (nitro) pkgs;\\n      arch = pkgs.stdenv.hostPlatform.uname.processor;\\n      blobs = nitro.blobs.\${arch};\\n      init = \\\"\${nitroUtil.packages.\${system}.eif-init}/bin/init\\\";\\n      eifBuild = nitroUtil.packages.\${system}.eif_build;\\n      tools = with pkgs; [ bash coreutils diffutils jq nix ];\\n      cmdline = \\\"reboot=k panic=30 pci=off nomodules console=ttyS0 random.trust_cpu=on root=/dev/ram0\\\";\\n\\n      # A rootfs contains one project and its own executable. Only platform\\n      # inputs go into the tool closure, never a second project's files.\\n      mkRootfs = { appEnv, source, image, assets ? null }:\\n        let\\n          closure = pkgs.closureInfo { rootPaths = [ appEnv ]; };\\n          header = pkgs.writeText \\\"header\\\" \\\"#!\${appEnv}/bin/bash\\\\nexport PATH=\${appEnv}/bin\\\\n\\\";\\n          program = pkgs.writeText \\\"program\\\" image.run;\\n        in pkgs.runCommand \\\"\${image.name}-rootfs\\\" { } ''\\n          mkdir -p \\\"$out/nix/store\\\" \\\"$out/app\\\"\\n          while IFS= read -r path; do\\n            cp -r \\\"$path\\\" \\\"$out/nix/store/\\\"\\n          done < \${closure}/store-paths\\n          cp \${pkgs.writeText \\\"default.nix\\\" source} \\\"$out/app/default.nix\\\"\\n          cat \${header} \${program} > \\\"$out\${image.entrypoint}\\\"\\n          chmod +x \\\"$out\${image.entrypoint}\\\"\\n          \${pkgs.lib.optionalString (assets != null) ''\\n            cp -r \${assets} \\\"$out/app/platform\\\"\\n            chmod u+w \\\"$out/app/platform\\\"\\n            cp \${closure}/store-paths \\\"$out/app/platform/closure.txt\\\"\\n            cp \${header} \\\"$out/app/platform/header\\\"\\n          ''}\\n        '';\\n    in {\\n      inherit nitro pkgs arch blobs init eifBuild tools cmdline mkRootfs;\\n    };\\n\\n  # Both the Nitro boot process and the sandbox checks execute this script.\\n  start = ''\\n    set -euo pipefail\\n    umask 0022\\n    export LC_ALL=C\\n    ROOT=\\\"''\${NIXREFLECT_ROOT:-}\\\"\\n    OUT=\\\"''\${NIXREFLECT_OUT:-/tmp/nixreflect}\\\"\\n    work=\\\"$(mktemp -d)\\\"\\n    export HOME=\\\"$work/home\\\" XDG_CACHE_HOME=\\\"$work/cache\\\"\\n    export NIX_STATE_DIR=\\\"$work/state\\\" NIX_LOG_DIR=\\\"$work/log\\\" NIX_CONF_DIR=\\\"$work/conf\\\"\\n    mkdir -p \\\"$OUT\\\" \\\"$HOME\\\" \\\"$XDG_CACHE_HOME\\\" \\\"$NIX_STATE_DIR\\\" \\\"$NIX_LOG_DIR\\\" \\\"$NIX_CONF_DIR\\\"\\n\\n    evaluate() {\\n      nix-instantiate --eval --strict --json -A \\\"$1\\\" \\\"$2\\\"\\n    }\\n    evaluate reflection \\\"$ROOT/app/default.nix\\\" > \\\"$work/reflection.json\\\"\\n    jq -j .selfSource \\\"$work/reflection.json\\\" | cmp - \\\"$ROOT/app/default.nix\\\"\\n    echo \\\"self-render is byte-identical to /app/default.nix\\\"\\n    jq -j .peerSource \\\"$work/reflection.json\\\" > \\\"$OUT/peer-node.nix\\\"\\n    jq -r .peerSourceSha256 \\\"$work/reflection.json\\\" > \\\"$OUT/peer-sha256\\\"\\n  '';\\n\\n  hold = ''\\n    if [ \\\"''\${NIXREFLECT_HOLD:-1}\\\" = 1 ]; then\\n      while true; do sleep 3600; done\\n    fi\\n  '';\\n}\\n // {\\n  # Raw, architecture-dependent inputs to the deterministic image builder.\\n  assets = host: env:\\n    let inherit (host) pkgs arch cmdline init blobs;\\n    in pkgs.runCommand \\\"eif-inputs\\\" { } ''\\n      mkdir -p $out\\n      cp \${blobs.kernel} $out/kernel\\n      cp \${blobs.kernelConfig} $out/kernel-config\\n      cp \${blobs.nsmKo} $out/nsm.ko\\n      cp \${init} $out/init\\n      cp \${pkgs.writeText \\\"env\\\" env} $out/env\\n      cp \${pkgs.writeText \\\"cmdline\\\" cmdline} $out/cmdline\\n      echo \${arch} > $out/arch\\n    '';\\n\\n  bootstrap = host: source:\\n    let inherit (host) nitro pkgs blobs init;\\n    in nitro.mkCpioArchive {\\n      name = \\\"bootstrap\\\";\\n      src = pkgs.runCommand \\\"bootstrap-fs\\\" { } ''\\n        mkdir -p $out/dev\\n        cp \${blobs.nsmKo} $out/nsm.ko\\n        cp \${init} $out/init\\n        echo \${builtins.hashString \\\"sha256\\\" source} > $out/node.sha256\\n      '';\\n    };\\n\\n  # Materialise a project's own image description. No executable from the\\n  # running application is copied into the reconstructed image.\\n  rebuild = ''\\n    pack() {\\n      chmod -R a-w \\\"$1\\\"\\n      find \\\"$1\\\" -exec touch -h --date=@1 {} +\\n      (\\n        cd \\\"$1\\\"\\n        find -- * -print0 | sort -z | cpio --quiet -o -H newc -R +0:+0 --reproducible --null | gzip -n\\n      ) > \\\"$2\\\"\\n    }\\n\\n    build_image() {\\n      local project=\\\"$1\\\" digest=\\\"$2\\\" inputs=\\\"$ROOT/app/platform\\\"\\n      local sys=\\\"$work/sys\\\" user=\\\"$work/user\\\" rootfs=\\\"$work/user/rootfs\\\"\\n      local image=\\\"$work/image.json\\\" entrypoint\\n      evaluate image \\\"$project\\\" > \\\"$image\\\"\\n      entrypoint=$(jq -er .entrypoint \\\"$image\\\")\\n      [[ \\\"$entrypoint\\\" =~ ^/app/[a-zA-Z0-9_-]+$ ]]\\n\\n      mkdir -p \\\"$sys/dev\\\" \\\"$rootfs/app\\\" \\\"$rootfs/nix/store\\\"\\n      cp \\\"$inputs/init\\\" \\\"$inputs/nsm.ko\\\" \\\"$sys/\\\"\\n      cp \\\"$digest\\\" \\\"$sys/node.sha256\\\"\\n      while IFS= read -r path; do\\n        cp -r \\\"$path\\\" \\\"$rootfs/nix/store/\\\"\\n      done < \\\"$inputs/closure.txt\\\"\\n      cp -r \\\"$inputs\\\" \\\"$rootfs/app/platform\\\"\\n      cp \\\"$project\\\" \\\"$rootfs/app/default.nix\\\"\\n      cat \\\"$inputs/header\\\" > \\\"$rootfs$entrypoint\\\"\\n      jq -j .run \\\"$image\\\" >> \\\"$rootfs$entrypoint\\\"\\n      chmod +x \\\"$rootfs$entrypoint\\\"\\n      cp \\\"$inputs/env\\\" \\\"$user/env\\\"\\n      printf '%s' \\\"$entrypoint\\\" > \\\"$user/cmd\\\"\\n      (cd \\\"$rootfs\\\" && mkdir -p dev run sys var proc tmp)\\n\\n      pack \\\"$sys\\\" \\\"$work/sys.cpio.gz\\\"\\n      pack \\\"$user\\\" \\\"$work/user.cpio.gz\\\"\\n      eif_build --arch \\\"$(cat \\\"$inputs/arch\\\")\\\" \\\\\\n        --kernel \\\"$inputs/kernel\\\" --kernel_config \\\"$inputs/kernel-config\\\" \\\\\\n        --cmdline \\\"$(cat \\\"$inputs/cmdline\\\")\\\" \\\\\\n        --ramdisk \\\"$work/sys.cpio.gz\\\" --ramdisk \\\"$work/user.cpio.gz\\\" \\\\\\n        --name \\\"$(jq -er .name \\\"$image\\\")\\\" --version \\\"$(jq -er .version \\\"$image\\\")\\\" \\\\\\n        --build-tool=monzo-aws-nitro-util --build-time=1970-01-01T00:00:00.000000+00:00 \\\\\\n        --output \\\"$OUT/peer.eif\\\" > \\\"$work/build.log\\\"\\n      tail -6 \\\"$work/build.log\\\" > \\\"$OUT/peer-pcr.json\\\"\\n    }\\n  '';\\n}\\n)\\n\",\"__ENCLAVE2\":\"({ host, start, hold, assets, bootstrap, rebuild }:\\nlet\\n  reflection = rec {\\n    selfSource = (__nixreflect_render__ \\\"__ENCLAVE2\\\");\\n    peerSource = (__nixreflect_render__ \\\"__ENCLAVE1\\\");\\n    peerSourceSha256 = builtins.hashString \\\"sha256\\\" peerSource;\\n  };\\n\\n  # Only measure a publisher that references this exact auditor project.\\n  image = {\\n    name = \\\"measurement-auditor\\\";\\n    version = \\\"1.0.0\\\";\\n    entrypoint = \\\"/app/audit\\\";\\n    run = start + rebuild + ''\\n      evaluate peerSource \\\"$OUT/peer-node.nix\\\" | jq -j . | cmp - \\\"$ROOT/app/default.nix\\\"\\n      echo \\\"Publisher references this auditor byte for byte\\\"\\n      build_image \\\"$OUT/peer-node.nix\\\" \\\"$OUT/peer-sha256\\\"\\n      jq -r 'to_entries[] | select(.key | startswith(\\\"PCR\\\")) | \\\"\\\\(.key)=\\\\(.value)\\\"' \\\"$OUT/peer-pcr.json\\\"\\n    '' + hold;\\n  };\\n\\n  build = inputs:\\n    let\\n      platform = host inputs;\\n      inherit (platform) nitro pkgs blobs tools eifBuild arch cmdline mkRootfs;\\n      appEnv = pkgs.buildEnv {\\n        name = \\\"eif-tools\\\";\\n        paths = tools ++ [ pkgs.findutils pkgs.cpio pkgs.gzip eifBuild ];\\n      };\\n      env = \\\"PATH=\${appEnv}/bin\\\";\\n      rootfs = mkRootfs {\\n        inherit image appEnv;\\n        source = reflection.selfSource;\\n        assets = assets platform env;\\n      };\\n    in {\\n      inherit rootfs;\\n      eif = nitro.mkEif {\\n        inherit (image) name version;\\n        inherit arch cmdline;\\n        inherit (blobs) kernel kernelConfig;\\n        ramdisks = [\\n          (bootstrap platform reflection.selfSource)\\n          (nitro.mkUserRamdisk { inherit env rootfs; inherit (image) entrypoint; })\\n        ];\\n      };\\n    };\\nin reflection // { inherit reflection image build; eif = (build {}).eif; }\\n)\\n({\\n  # This library is included in the generated source. Only the host build\\n  # forces the pinned flake. In the enclave, image and reflection are pure data.\\n  host = {\\n    system ? builtins.currentSystem,\\n    nitroUtil ? builtins.getFlake \\\"github:monzo/aws-nitro-util/b529ed6299a49ebe362d3cf618b21d6dac4a2e48\\\"\\n  }:\\n    let\\n      nitro = nitroUtil.lib.\${system};\\n      inherit (nitro) pkgs;\\n      arch = pkgs.stdenv.hostPlatform.uname.processor;\\n      blobs = nitro.blobs.\${arch};\\n      init = \\\"\${nitroUtil.packages.\${system}.eif-init}/bin/init\\\";\\n      eifBuild = nitroUtil.packages.\${system}.eif_build;\\n      tools = with pkgs; [ bash coreutils diffutils jq nix ];\\n      cmdline = \\\"reboot=k panic=30 pci=off nomodules console=ttyS0 random.trust_cpu=on root=/dev/ram0\\\";\\n\\n      # A rootfs contains one project and its own executable. Only platform\\n      # inputs go into the tool closure, never a second project's files.\\n      mkRootfs = { appEnv, source, image, assets ? null }:\\n        let\\n          closure = pkgs.closureInfo { rootPaths = [ appEnv ]; };\\n          header = pkgs.writeText \\\"header\\\" \\\"#!\${appEnv}/bin/bash\\\\nexport PATH=\${appEnv}/bin\\\\n\\\";\\n          program = pkgs.writeText \\\"program\\\" image.run;\\n        in pkgs.runCommand \\\"\${image.name}-rootfs\\\" { } ''\\n          mkdir -p \\\"$out/nix/store\\\" \\\"$out/app\\\"\\n          while IFS= read -r path; do\\n            cp -r \\\"$path\\\" \\\"$out/nix/store/\\\"\\n          done < \${closure}/store-paths\\n          cp \${pkgs.writeText \\\"default.nix\\\" source} \\\"$out/app/default.nix\\\"\\n          cat \${header} \${program} > \\\"$out\${image.entrypoint}\\\"\\n          chmod +x \\\"$out\${image.entrypoint}\\\"\\n          \${pkgs.lib.optionalString (assets != null) ''\\n            cp -r \${assets} \\\"$out/app/platform\\\"\\n            chmod u+w \\\"$out/app/platform\\\"\\n            cp \${closure}/store-paths \\\"$out/app/platform/closure.txt\\\"\\n            cp \${header} \\\"$out/app/platform/header\\\"\\n          ''}\\n        '';\\n    in {\\n      inherit nitro pkgs arch blobs init eifBuild tools cmdline mkRootfs;\\n    };\\n\\n  # Both the Nitro boot process and the sandbox checks execute this script.\\n  start = ''\\n    set -euo pipefail\\n    umask 0022\\n    export LC_ALL=C\\n    ROOT=\\\"''\${NIXREFLECT_ROOT:-}\\\"\\n    OUT=\\\"''\${NIXREFLECT_OUT:-/tmp/nixreflect}\\\"\\n    work=\\\"$(mktemp -d)\\\"\\n    export HOME=\\\"$work/home\\\" XDG_CACHE_HOME=\\\"$work/cache\\\"\\n    export NIX_STATE_DIR=\\\"$work/state\\\" NIX_LOG_DIR=\\\"$work/log\\\" NIX_CONF_DIR=\\\"$work/conf\\\"\\n    mkdir -p \\\"$OUT\\\" \\\"$HOME\\\" \\\"$XDG_CACHE_HOME\\\" \\\"$NIX_STATE_DIR\\\" \\\"$NIX_LOG_DIR\\\" \\\"$NIX_CONF_DIR\\\"\\n\\n    evaluate() {\\n      nix-instantiate --eval --strict --json -A \\\"$1\\\" \\\"$2\\\"\\n    }\\n    evaluate reflection \\\"$ROOT/app/default.nix\\\" > \\\"$work/reflection.json\\\"\\n    jq -j .selfSource \\\"$work/reflection.json\\\" | cmp - \\\"$ROOT/app/default.nix\\\"\\n    echo \\\"self-render is byte-identical to /app/default.nix\\\"\\n    jq -j .peerSource \\\"$work/reflection.json\\\" > \\\"$OUT/peer-node.nix\\\"\\n    jq -r .peerSourceSha256 \\\"$work/reflection.json\\\" > \\\"$OUT/peer-sha256\\\"\\n  '';\\n\\n  hold = ''\\n    if [ \\\"''\${NIXREFLECT_HOLD:-1}\\\" = 1 ]; then\\n      while true; do sleep 3600; done\\n    fi\\n  '';\\n}\\n // {\\n  # Raw, architecture-dependent inputs to the deterministic image builder.\\n  assets = host: env:\\n    let inherit (host) pkgs arch cmdline init blobs;\\n    in pkgs.runCommand \\\"eif-inputs\\\" { } ''\\n      mkdir -p $out\\n      cp \${blobs.kernel} $out/kernel\\n      cp \${blobs.kernelConfig} $out/kernel-config\\n      cp \${blobs.nsmKo} $out/nsm.ko\\n      cp \${init} $out/init\\n      cp \${pkgs.writeText \\\"env\\\" env} $out/env\\n      cp \${pkgs.writeText \\\"cmdline\\\" cmdline} $out/cmdline\\n      echo \${arch} > $out/arch\\n    '';\\n\\n  bootstrap = host: source:\\n    let inherit (host) nitro pkgs blobs init;\\n    in nitro.mkCpioArchive {\\n      name = \\\"bootstrap\\\";\\n      src = pkgs.runCommand \\\"bootstrap-fs\\\" { } ''\\n        mkdir -p $out/dev\\n        cp \${blobs.nsmKo} $out/nsm.ko\\n        cp \${init} $out/init\\n        echo \${builtins.hashString \\\"sha256\\\" source} > $out/node.sha256\\n      '';\\n    };\\n\\n  # Materialise a project's own image description. No executable from the\\n  # running application is copied into the reconstructed image.\\n  rebuild = ''\\n    pack() {\\n      chmod -R a-w \\\"$1\\\"\\n      find \\\"$1\\\" -exec touch -h --date=@1 {} +\\n      (\\n        cd \\\"$1\\\"\\n        find -- * -print0 | sort -z | cpio --quiet -o -H newc -R +0:+0 --reproducible --null | gzip -n\\n      ) > \\\"$2\\\"\\n    }\\n\\n    build_image() {\\n      local project=\\\"$1\\\" digest=\\\"$2\\\" inputs=\\\"$ROOT/app/platform\\\"\\n      local sys=\\\"$work/sys\\\" user=\\\"$work/user\\\" rootfs=\\\"$work/user/rootfs\\\"\\n      local image=\\\"$work/image.json\\\" entrypoint\\n      evaluate image \\\"$project\\\" > \\\"$image\\\"\\n      entrypoint=$(jq -er .entrypoint \\\"$image\\\")\\n      [[ \\\"$entrypoint\\\" =~ ^/app/[a-zA-Z0-9_-]+$ ]]\\n\\n      mkdir -p \\\"$sys/dev\\\" \\\"$rootfs/app\\\" \\\"$rootfs/nix/store\\\"\\n      cp \\\"$inputs/init\\\" \\\"$inputs/nsm.ko\\\" \\\"$sys/\\\"\\n      cp \\\"$digest\\\" \\\"$sys/node.sha256\\\"\\n      while IFS= read -r path; do\\n        cp -r \\\"$path\\\" \\\"$rootfs/nix/store/\\\"\\n      done < \\\"$inputs/closure.txt\\\"\\n      cp -r \\\"$inputs\\\" \\\"$rootfs/app/platform\\\"\\n      cp \\\"$project\\\" \\\"$rootfs/app/default.nix\\\"\\n      cat \\\"$inputs/header\\\" > \\\"$rootfs$entrypoint\\\"\\n      jq -j .run \\\"$image\\\" >> \\\"$rootfs$entrypoint\\\"\\n      chmod +x \\\"$rootfs$entrypoint\\\"\\n      cp \\\"$inputs/env\\\" \\\"$user/env\\\"\\n      printf '%s' \\\"$entrypoint\\\" > \\\"$user/cmd\\\"\\n      (cd \\\"$rootfs\\\" && mkdir -p dev run sys var proc tmp)\\n\\n      pack \\\"$sys\\\" \\\"$work/sys.cpio.gz\\\"\\n      pack \\\"$user\\\" \\\"$work/user.cpio.gz\\\"\\n      eif_build --arch \\\"$(cat \\\"$inputs/arch\\\")\\\" \\\\\\n        --kernel \\\"$inputs/kernel\\\" --kernel_config \\\"$inputs/kernel-config\\\" \\\\\\n        --cmdline \\\"$(cat \\\"$inputs/cmdline\\\")\\\" \\\\\\n        --ramdisk \\\"$work/sys.cpio.gz\\\" --ramdisk \\\"$work/user.cpio.gz\\\" \\\\\\n        --name \\\"$(jq -er .name \\\"$image\\\")\\\" --version \\\"$(jq -er .version \\\"$image\\\")\\\" \\\\\\n        --build-tool=monzo-aws-nitro-util --build-time=1970-01-01T00:00:00.000000+00:00 \\\\\\n        --output \\\"$OUT/peer.eif\\\" > \\\"$work/build.log\\\"\\n      tail -6 \\\"$work/build.log\\\" > \\\"$OUT/peer-pcr.json\\\"\\n    }\\n  '';\\n}\\n)\\n\"},\"framework\":\"  # ========== NixReflect FRAMEWORK ==========\\n\\n  __nixreflect_blob__ = builtins.fromJSON __nixreflect_DATA__;\\n\\n  # Nix double-quoted string literal for `s`; mirrors nixreflect.transpiler.nix_str.\\n  __nixreflect_nix_str__ = s: \\\"\\\\\\\"\\\" + builtins.replaceStrings\\n    [ \\\"\\\\\\\\\\\" \\\"\\\\\\\"\\\" \\\"\\\\\${\\\" ] [ \\\"\\\\\\\\\\\\\\\\\\\" \\\"\\\\\\\\\\\\\\\"\\\" \\\"\\\\\\\\\\\\\${\\\" ] s + \\\"\\\\\\\"\\\";\\n\\n  # Exact source code (string) of node `target`, reconstructed from embedded data.\\n  __nixreflect_render__ = target:\\n    __nixreflect_blob__.header\\n    + \\\"  __nixreflect_SELF__ = \\\" + __nixreflect_nix_str__ target + \\\";\\\\n\\\"\\n    + \\\"  __nixreflect_DATA__ = \\\" + __nixreflect_nix_str__ __nixreflect_DATA__ + \\\";\\\\n\\\"\\n    + \\\"\\\\n\\\"\\n    + __nixreflect_blob__.framework + \\\"\\\\n\\\"\\n    + __nixreflect_blob__.bodies.\${target};\\n\\n  __nixreflect_node_ids__ = __nixreflect_blob__.nodes;\\n\\n  __nixreflect_self_id__ = __nixreflect_SELF__;\\nin\",\"header\":\"# auto-generated mutually-referential attestation node -- do not edit\\nlet\\n\",\"nodes\":[\"__ENCLAVE1\",\"__ENCLAVE2\"]}";

  # ========== NixReflect FRAMEWORK ==========

  __nixreflect_blob__ = builtins.fromJSON __nixreflect_DATA__;

  # Nix double-quoted string literal for `s`; mirrors nixreflect.transpiler.nix_str.
  __nixreflect_nix_str__ = s: "\"" + builtins.replaceStrings
    [ "\\" "\"" "\${" ] [ "\\\\" "\\\"" "\\\${" ] s + "\"";

  # Exact source code (string) of node `target`, reconstructed from embedded data.
  __nixreflect_render__ = target:
    __nixreflect_blob__.header
    + "  __nixreflect_SELF__ = " + __nixreflect_nix_str__ target + ";\n"
    + "  __nixreflect_DATA__ = " + __nixreflect_nix_str__ __nixreflect_DATA__ + ";\n"
    + "\n"
    + __nixreflect_blob__.framework + "\n"
    + __nixreflect_blob__.bodies.${target};

  __nixreflect_node_ids__ = __nixreflect_blob__.nodes;

  __nixreflect_self_id__ = __nixreflect_SELF__;
in
({ host, start, hold, assets, bootstrap, rebuild }:
let
  reflection = rec {
    selfSource = (__nixreflect_render__ "__ENCLAVE2");
    peerSource = (__nixreflect_render__ "__ENCLAVE1");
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
)
({
  # This library is included in the generated source. Only the host build
  # forces the pinned flake. In the enclave, image and reflection are pure data.
  host = {
    system ? builtins.currentSystem,
    nitroUtil ? builtins.getFlake "github:monzo/aws-nitro-util/b529ed6299a49ebe362d3cf618b21d6dac4a2e48"
  }:
    let
      nitro = nitroUtil.lib.${system};
      inherit (nitro) pkgs;
      arch = pkgs.stdenv.hostPlatform.uname.processor;
      blobs = nitro.blobs.${arch};
      init = "${nitroUtil.packages.${system}.eif-init}/bin/init";
      eifBuild = nitroUtil.packages.${system}.eif_build;
      tools = with pkgs; [ bash coreutils diffutils jq nix ];
      cmdline = "reboot=k panic=30 pci=off nomodules console=ttyS0 random.trust_cpu=on root=/dev/ram0";

      # A rootfs contains one project and its own executable. Only platform
      # inputs go into the tool closure, never a second project's files.
      mkRootfs = { appEnv, source, image, assets ? null }:
        let
          closure = pkgs.closureInfo { rootPaths = [ appEnv ]; };
          header = pkgs.writeText "header" "#!${appEnv}/bin/bash\nexport PATH=${appEnv}/bin\n";
          program = pkgs.writeText "program" image.run;
        in pkgs.runCommand "${image.name}-rootfs" { } ''
          mkdir -p "$out/nix/store" "$out/app"
          while IFS= read -r path; do
            cp -r "$path" "$out/nix/store/"
          done < ${closure}/store-paths
          cp ${pkgs.writeText "default.nix" source} "$out/app/default.nix"
          cat ${header} ${program} > "$out${image.entrypoint}"
          chmod +x "$out${image.entrypoint}"
          ${pkgs.lib.optionalString (assets != null) ''
            cp -r ${assets} "$out/app/platform"
            chmod u+w "$out/app/platform"
            cp ${closure}/store-paths "$out/app/platform/closure.txt"
            cp ${header} "$out/app/platform/header"
          ''}
        '';
    in {
      inherit nitro pkgs arch blobs init eifBuild tools cmdline mkRootfs;
    };

  # Both the Nitro boot process and the sandbox checks execute this script.
  start = ''
    set -euo pipefail
    umask 0022
    export LC_ALL=C
    ROOT="''${NIXREFLECT_ROOT:-}"
    OUT="''${NIXREFLECT_OUT:-/tmp/nixreflect}"
    work="$(mktemp -d)"
    export HOME="$work/home" XDG_CACHE_HOME="$work/cache"
    export NIX_STATE_DIR="$work/state" NIX_LOG_DIR="$work/log" NIX_CONF_DIR="$work/conf"
    mkdir -p "$OUT" "$HOME" "$XDG_CACHE_HOME" "$NIX_STATE_DIR" "$NIX_LOG_DIR" "$NIX_CONF_DIR"

    evaluate() {
      nix-instantiate --eval --strict --json -A "$1" "$2"
    }
    evaluate reflection "$ROOT/app/default.nix" > "$work/reflection.json"
    jq -j .selfSource "$work/reflection.json" | cmp - "$ROOT/app/default.nix"
    echo "self-render is byte-identical to /app/default.nix"
    jq -j .peerSource "$work/reflection.json" > "$OUT/peer-node.nix"
    jq -r .peerSourceSha256 "$work/reflection.json" > "$OUT/peer-sha256"
  '';

  hold = ''
    if [ "''${NIXREFLECT_HOLD:-1}" = 1 ]; then
      while true; do sleep 3600; done
    fi
  '';
}
 // {
  # Raw, architecture-dependent inputs to the deterministic image builder.
  assets = host: env:
    let inherit (host) pkgs arch cmdline init blobs;
    in pkgs.runCommand "eif-inputs" { } ''
      mkdir -p $out
      cp ${blobs.kernel} $out/kernel
      cp ${blobs.kernelConfig} $out/kernel-config
      cp ${blobs.nsmKo} $out/nsm.ko
      cp ${init} $out/init
      cp ${pkgs.writeText "env" env} $out/env
      cp ${pkgs.writeText "cmdline" cmdline} $out/cmdline
      echo ${arch} > $out/arch
    '';

  bootstrap = host: source:
    let inherit (host) nitro pkgs blobs init;
    in nitro.mkCpioArchive {
      name = "bootstrap";
      src = pkgs.runCommand "bootstrap-fs" { } ''
        mkdir -p $out/dev
        cp ${blobs.nsmKo} $out/nsm.ko
        cp ${init} $out/init
        echo ${builtins.hashString "sha256" source} > $out/node.sha256
      '';
    };

  # Materialise a project's own image description. No executable from the
  # running application is copied into the reconstructed image.
  rebuild = ''
    pack() {
      chmod -R a-w "$1"
      find "$1" -exec touch -h --date=@1 {} +
      (
        cd "$1"
        find -- * -print0 | sort -z | cpio --quiet -o -H newc -R +0:+0 --reproducible --null | gzip -n
      ) > "$2"
    }

    build_image() {
      local project="$1" digest="$2" inputs="$ROOT/app/platform"
      local sys="$work/sys" user="$work/user" rootfs="$work/user/rootfs"
      local image="$work/image.json" entrypoint
      evaluate image "$project" > "$image"
      entrypoint=$(jq -er .entrypoint "$image")
      [[ "$entrypoint" =~ ^/app/[a-zA-Z0-9_-]+$ ]]

      mkdir -p "$sys/dev" "$rootfs/app" "$rootfs/nix/store"
      cp "$inputs/init" "$inputs/nsm.ko" "$sys/"
      cp "$digest" "$sys/node.sha256"
      while IFS= read -r path; do
        cp -r "$path" "$rootfs/nix/store/"
      done < "$inputs/closure.txt"
      cp -r "$inputs" "$rootfs/app/platform"
      cp "$project" "$rootfs/app/default.nix"
      cat "$inputs/header" > "$rootfs$entrypoint"
      jq -j .run "$image" >> "$rootfs$entrypoint"
      chmod +x "$rootfs$entrypoint"
      cp "$inputs/env" "$user/env"
      printf '%s' "$entrypoint" > "$user/cmd"
      (cd "$rootfs" && mkdir -p dev run sys var proc tmp)

      pack "$sys" "$work/sys.cpio.gz"
      pack "$user" "$work/user.cpio.gz"
      eif_build --arch "$(cat "$inputs/arch")" \
        --kernel "$inputs/kernel" --kernel_config "$inputs/kernel-config" \
        --cmdline "$(cat "$inputs/cmdline")" \
        --ramdisk "$work/sys.cpio.gz" --ramdisk "$work/user.cpio.gz" \
        --name "$(jq -er .name "$image")" --version "$(jq -er .version "$image")" \
        --build-tool=monzo-aws-nitro-util --build-time=1970-01-01T00:00:00.000000+00:00 \
        --output "$OUT/peer.eif" > "$work/build.log"
      tail -6 "$work/build.log" > "$OUT/peer-pcr.json"
    }
  '';
}
)
