{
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
