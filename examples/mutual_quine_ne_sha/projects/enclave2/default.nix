# auto-generated mutually-referential attestation node -- do not edit
let
  __nixreflect_SELF__ = "__ENCLAVE2";
  __nixreflect_DATA__ = "{\"bodies\":{\"__ENCLAVE1\":\"({ host, start, hold }:\\nlet\\n  reflection = rec {\\n    selfSource = (__nixreflect_render__ \\\"__ENCLAVE1\\\");\\n    peerSource = (__nixreflect_render__ \\\"__ENCLAVE2\\\");\\n    peerSourceSha256 = builtins.hashString \\\"sha256\\\" peerSource;\\n  };\\n\\n  # Publish a checksum list that can be used with sha256sum/sha384sum.\\n  image = {\\n    name = \\\"checksum-publisher\\\";\\n    version = \\\"1.0.0\\\";\\n    entrypoint = \\\"/app/publish\\\";\\n    run = start + ''\\n      echo \\\"Checksums for the auditor project\\\"\\n      sha384sum \\\"$OUT/peer-node.nix\\\" | cut -d\\\" \\\" -f1 > \\\"$OUT/peer-sha384\\\"\\n      printf '%s  default.nix\\\\n' \\\"$(cat \\\"$OUT/peer-sha256\\\")\\\"\\n      printf '%s  default.nix\\\\n' \\\"$(cat \\\"$OUT/peer-sha384\\\")\\\"\\n    '' + hold;\\n  };\\n\\n  build = inputs:\\n    let\\n      inherit (host inputs) nitro pkgs blobs init tools arch cmdline mkRootfs;\\n      appEnv = pkgs.buildEnv { name = \\\"publisher-tools\\\"; paths = tools; };\\n      rootfs = mkRootfs { inherit image appEnv; source = reflection.selfSource; };\\n    in {\\n      inherit rootfs;\\n      eif = nitro.mkEif {\\n        inherit (image) name version;\\n        inherit arch cmdline;\\n        inherit (blobs) kernel kernelConfig;\\n        ramdisks = nitro.mkRamdisksFrom {\\n          inherit init rootfs;\\n          inherit (blobs) nsmKo;\\n          inherit (image) entrypoint;\\n          env = \\\"PATH=\${appEnv}/bin\\\";\\n        };\\n      };\\n    };\\nin reflection // { inherit reflection image build; eif = (build {}).eif; }\\n)\\n({\\n  # This library is included in the generated source. Only the host build\\n  # forces the pinned flake. In the enclave, image and reflection are pure data.\\n  host = {\\n    system ? builtins.currentSystem,\\n    nitroUtil ? builtins.getFlake \\\"github:monzo/aws-nitro-util/b529ed6299a49ebe362d3cf618b21d6dac4a2e48\\\"\\n  }:\\n    let\\n      nitro = nitroUtil.lib.\${system};\\n      inherit (nitro) pkgs;\\n      arch = pkgs.stdenv.hostPlatform.uname.processor;\\n      blobs = nitro.blobs.\${arch};\\n      init = \\\"\${nitroUtil.packages.\${system}.eif-init}/bin/init\\\";\\n      eifBuild = nitroUtil.packages.\${system}.eif_build;\\n      tools = with pkgs; [ bash coreutils diffutils jq nix ];\\n      cmdline = \\\"reboot=k panic=30 pci=off nomodules console=ttyS0 random.trust_cpu=on root=/dev/ram0\\\";\\n\\n      # A rootfs contains one project and its own executable. Only platform\\n      # inputs go into the tool closure, never a second project's files.\\n      mkRootfs = { appEnv, source, image, assets ? null }:\\n        let\\n          closure = pkgs.closureInfo { rootPaths = [ appEnv ]; };\\n          header = pkgs.writeText \\\"header\\\" \\\"#!\${appEnv}/bin/bash\\\\nexport PATH=\${appEnv}/bin\\\\n\\\";\\n          program = pkgs.writeText \\\"program\\\" image.run;\\n        in pkgs.runCommand \\\"\${image.name}-rootfs\\\" { } ''\\n          mkdir -p \\\"$out/nix/store\\\" \\\"$out/app\\\"\\n          while IFS= read -r path; do\\n            cp -r \\\"$path\\\" \\\"$out/nix/store/\\\"\\n          done < \${closure}/store-paths\\n          cp \${pkgs.writeText \\\"default.nix\\\" source} \\\"$out/app/default.nix\\\"\\n          cat \${header} \${program} > \\\"$out\${image.entrypoint}\\\"\\n          chmod +x \\\"$out\${image.entrypoint}\\\"\\n          \${pkgs.lib.optionalString (assets != null) ''\\n            cp -r \${assets} \\\"$out/app/platform\\\"\\n            chmod u+w \\\"$out/app/platform\\\"\\n            cp \${closure}/store-paths \\\"$out/app/platform/closure.txt\\\"\\n            cp \${header} \\\"$out/app/platform/header\\\"\\n          ''}\\n        '';\\n    in {\\n      inherit nitro pkgs arch blobs init eifBuild tools cmdline mkRootfs;\\n    };\\n\\n  # Both the Nitro boot process and the sandbox checks execute this script.\\n  start = ''\\n    set -euo pipefail\\n    umask 0022\\n    export LC_ALL=C\\n    ROOT=\\\"''\${NIXREFLECT_ROOT:-}\\\"\\n    OUT=\\\"''\${NIXREFLECT_OUT:-/tmp/nixreflect}\\\"\\n    work=\\\"$(mktemp -d)\\\"\\n    export HOME=\\\"$work/home\\\" XDG_CACHE_HOME=\\\"$work/cache\\\"\\n    export NIX_STATE_DIR=\\\"$work/state\\\" NIX_LOG_DIR=\\\"$work/log\\\" NIX_CONF_DIR=\\\"$work/conf\\\"\\n    mkdir -p \\\"$OUT\\\" \\\"$HOME\\\" \\\"$XDG_CACHE_HOME\\\" \\\"$NIX_STATE_DIR\\\" \\\"$NIX_LOG_DIR\\\" \\\"$NIX_CONF_DIR\\\"\\n\\n    evaluate() {\\n      nix-instantiate --eval --strict --json -A \\\"$1\\\" \\\"$2\\\"\\n    }\\n    evaluate reflection \\\"$ROOT/app/default.nix\\\" > \\\"$work/reflection.json\\\"\\n    jq -j .selfSource \\\"$work/reflection.json\\\" | cmp - \\\"$ROOT/app/default.nix\\\"\\n    echo \\\"self-render is byte-identical to /app/default.nix\\\"\\n    jq -j .peerSource \\\"$work/reflection.json\\\" > \\\"$OUT/peer-node.nix\\\"\\n    jq -r .peerSourceSha256 \\\"$work/reflection.json\\\" > \\\"$OUT/peer-sha256\\\"\\n  '';\\n\\n  hold = ''\\n    if [ \\\"''\${NIXREFLECT_HOLD:-1}\\\" = 1 ]; then\\n      while true; do sleep 3600; done\\n    fi\\n  '';\\n}\\n)\\n\",\"__ENCLAVE2\":\"({ host, start, hold }:\\nlet\\n  reflection = rec {\\n    selfSource = (__nixreflect_render__ \\\"__ENCLAVE2\\\");\\n    peerSource = (__nixreflect_render__ \\\"__ENCLAVE1\\\");\\n    peerSourceSha256 = builtins.hashString \\\"sha256\\\" peerSource;\\n  };\\n\\n  # Audit the return reference before reporting the publisher's digests.\\n  image = {\\n    name = \\\"reference-auditor\\\";\\n    version = \\\"1.0.0\\\";\\n    entrypoint = \\\"/app/audit\\\";\\n    run = start + ''\\n      evaluate peerSource \\\"$OUT/peer-node.nix\\\" | jq -j . | cmp - \\\"$ROOT/app/default.nix\\\"\\n      sha256sum \\\"$OUT/peer-node.nix\\\" | cut -d\\\" \\\" -f1 | cmp - \\\"$OUT/peer-sha256\\\"\\n      sha384sum \\\"$OUT/peer-node.nix\\\" | cut -d\\\" \\\" -f1 > \\\"$OUT/peer-sha384\\\"\\n      jq -n --arg sha256 \\\"$(cat \\\"$OUT/peer-sha256\\\")\\\" --arg sha384 \\\"$(cat \\\"$OUT/peer-sha384\\\")\\\" \\\\\\n        '{reciprocal: true, sha256: $sha256, sha384: $sha384}'\\n    '' + hold;\\n  };\\n\\n  build = inputs:\\n    let\\n      inherit (host inputs) nitro pkgs blobs init tools arch cmdline mkRootfs;\\n      appEnv = pkgs.buildEnv { name = \\\"auditor-tools\\\"; paths = tools; };\\n      rootfs = mkRootfs { inherit image appEnv; source = reflection.selfSource; };\\n    in {\\n      inherit rootfs;\\n      eif = nitro.mkEif {\\n        inherit (image) name version;\\n        inherit arch cmdline;\\n        inherit (blobs) kernel kernelConfig;\\n        ramdisks = nitro.mkRamdisksFrom {\\n          inherit init rootfs;\\n          inherit (blobs) nsmKo;\\n          inherit (image) entrypoint;\\n          env = \\\"PATH=\${appEnv}/bin\\\";\\n        };\\n      };\\n    };\\nin reflection // { inherit reflection image build; eif = (build {}).eif; }\\n)\\n({\\n  # This library is included in the generated source. Only the host build\\n  # forces the pinned flake. In the enclave, image and reflection are pure data.\\n  host = {\\n    system ? builtins.currentSystem,\\n    nitroUtil ? builtins.getFlake \\\"github:monzo/aws-nitro-util/b529ed6299a49ebe362d3cf618b21d6dac4a2e48\\\"\\n  }:\\n    let\\n      nitro = nitroUtil.lib.\${system};\\n      inherit (nitro) pkgs;\\n      arch = pkgs.stdenv.hostPlatform.uname.processor;\\n      blobs = nitro.blobs.\${arch};\\n      init = \\\"\${nitroUtil.packages.\${system}.eif-init}/bin/init\\\";\\n      eifBuild = nitroUtil.packages.\${system}.eif_build;\\n      tools = with pkgs; [ bash coreutils diffutils jq nix ];\\n      cmdline = \\\"reboot=k panic=30 pci=off nomodules console=ttyS0 random.trust_cpu=on root=/dev/ram0\\\";\\n\\n      # A rootfs contains one project and its own executable. Only platform\\n      # inputs go into the tool closure, never a second project's files.\\n      mkRootfs = { appEnv, source, image, assets ? null }:\\n        let\\n          closure = pkgs.closureInfo { rootPaths = [ appEnv ]; };\\n          header = pkgs.writeText \\\"header\\\" \\\"#!\${appEnv}/bin/bash\\\\nexport PATH=\${appEnv}/bin\\\\n\\\";\\n          program = pkgs.writeText \\\"program\\\" image.run;\\n        in pkgs.runCommand \\\"\${image.name}-rootfs\\\" { } ''\\n          mkdir -p \\\"$out/nix/store\\\" \\\"$out/app\\\"\\n          while IFS= read -r path; do\\n            cp -r \\\"$path\\\" \\\"$out/nix/store/\\\"\\n          done < \${closure}/store-paths\\n          cp \${pkgs.writeText \\\"default.nix\\\" source} \\\"$out/app/default.nix\\\"\\n          cat \${header} \${program} > \\\"$out\${image.entrypoint}\\\"\\n          chmod +x \\\"$out\${image.entrypoint}\\\"\\n          \${pkgs.lib.optionalString (assets != null) ''\\n            cp -r \${assets} \\\"$out/app/platform\\\"\\n            chmod u+w \\\"$out/app/platform\\\"\\n            cp \${closure}/store-paths \\\"$out/app/platform/closure.txt\\\"\\n            cp \${header} \\\"$out/app/platform/header\\\"\\n          ''}\\n        '';\\n    in {\\n      inherit nitro pkgs arch blobs init eifBuild tools cmdline mkRootfs;\\n    };\\n\\n  # Both the Nitro boot process and the sandbox checks execute this script.\\n  start = ''\\n    set -euo pipefail\\n    umask 0022\\n    export LC_ALL=C\\n    ROOT=\\\"''\${NIXREFLECT_ROOT:-}\\\"\\n    OUT=\\\"''\${NIXREFLECT_OUT:-/tmp/nixreflect}\\\"\\n    work=\\\"$(mktemp -d)\\\"\\n    export HOME=\\\"$work/home\\\" XDG_CACHE_HOME=\\\"$work/cache\\\"\\n    export NIX_STATE_DIR=\\\"$work/state\\\" NIX_LOG_DIR=\\\"$work/log\\\" NIX_CONF_DIR=\\\"$work/conf\\\"\\n    mkdir -p \\\"$OUT\\\" \\\"$HOME\\\" \\\"$XDG_CACHE_HOME\\\" \\\"$NIX_STATE_DIR\\\" \\\"$NIX_LOG_DIR\\\" \\\"$NIX_CONF_DIR\\\"\\n\\n    evaluate() {\\n      nix-instantiate --eval --strict --json -A \\\"$1\\\" \\\"$2\\\"\\n    }\\n    evaluate reflection \\\"$ROOT/app/default.nix\\\" > \\\"$work/reflection.json\\\"\\n    jq -j .selfSource \\\"$work/reflection.json\\\" | cmp - \\\"$ROOT/app/default.nix\\\"\\n    echo \\\"self-render is byte-identical to /app/default.nix\\\"\\n    jq -j .peerSource \\\"$work/reflection.json\\\" > \\\"$OUT/peer-node.nix\\\"\\n    jq -r .peerSourceSha256 \\\"$work/reflection.json\\\" > \\\"$OUT/peer-sha256\\\"\\n  '';\\n\\n  hold = ''\\n    if [ \\\"''\${NIXREFLECT_HOLD:-1}\\\" = 1 ]; then\\n      while true; do sleep 3600; done\\n    fi\\n  '';\\n}\\n)\\n\"},\"framework\":\"  # ========== NixReflect FRAMEWORK ==========\\n\\n  __nixreflect_blob__ = builtins.fromJSON __nixreflect_DATA__;\\n\\n  # Nix double-quoted string literal for `s`; mirrors nixreflect.transpiler.nix_str.\\n  __nixreflect_nix_str__ = s: \\\"\\\\\\\"\\\" + builtins.replaceStrings\\n    [ \\\"\\\\\\\\\\\" \\\"\\\\\\\"\\\" \\\"\\\\\${\\\" ] [ \\\"\\\\\\\\\\\\\\\\\\\" \\\"\\\\\\\\\\\\\\\"\\\" \\\"\\\\\\\\\\\\\${\\\" ] s + \\\"\\\\\\\"\\\";\\n\\n  # Exact source code (string) of node `target`, reconstructed from embedded data.\\n  __nixreflect_render__ = target:\\n    __nixreflect_blob__.header\\n    + \\\"  __nixreflect_SELF__ = \\\" + __nixreflect_nix_str__ target + \\\";\\\\n\\\"\\n    + \\\"  __nixreflect_DATA__ = \\\" + __nixreflect_nix_str__ __nixreflect_DATA__ + \\\";\\\\n\\\"\\n    + \\\"\\\\n\\\"\\n    + __nixreflect_blob__.framework + \\\"\\\\n\\\"\\n    + __nixreflect_blob__.bodies.\${target};\\n\\n  __nixreflect_node_ids__ = __nixreflect_blob__.nodes;\\n\\n  __nixreflect_self_id__ = __nixreflect_SELF__;\\nin\",\"header\":\"# auto-generated mutually-referential attestation node -- do not edit\\nlet\\n\",\"nodes\":[\"__ENCLAVE1\",\"__ENCLAVE2\"]}";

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
({ host, start, hold }:
let
  reflection = rec {
    selfSource = (__nixreflect_render__ "__ENCLAVE2");
    peerSource = (__nixreflect_render__ "__ENCLAVE1");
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
)
