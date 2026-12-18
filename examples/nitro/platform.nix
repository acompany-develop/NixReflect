{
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
