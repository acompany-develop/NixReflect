# Mutual Quine as two AWS Nitro Enclaves — source digests

Each enclave reconstructs the other enclave's Nix program from its own source and prints the SHA-256 and SHA-384 digests of that program.
The two enclaves can run at different times, without a network connection or shared storage.

## Two independent projects

| Source | Standalone output | Executable |
| --- | --- | --- |
| [enclave1.nix](enclave1.nix) | [Publisher](projects/enclave1/default.nix) | `/app/publish` prints the SHA-256 and SHA-384 checksums of the auditor's `default.nix`. |
| [enclave2.nix](enclave2.nix) | [Auditor](projects/enclave2/default.nix) | `/app/audit` verifies the return reference and independently checks SHA-256 before printing a JSON report. |

The publisher sets `peerSource = __ENCLAVE2;` and the auditor sets `peerSource = __ENCLAVE1;`.
[template.nix](template.nix) pairs each definition with the [platform library](../nitro/platform.nix) before NixReflect expands those references.
The input to each hash includes the other project's build recipe, entrypoint and reference back to the original project.

Each project defines `image.run` and `build`. Its EIF contains its own executable and `/app/default.nix`.
On boot, the executable checks that `selfSource` reproduces the installed file exactly.
The auditor also evaluates `peerSource` **on the reconstructed publisher** and checks that this second step reproduces the installed auditor.
Both projects use the same kernel and bootstrap ramdisk, so PCR1 is the same.

The [PCR example](../mutual_quine_ne_pcrs/README.md) additionally builds and measures the referenced EIF.

## Prerequisites

Same as [`mutual_quine_ne_pcrs`](../mutual_quine_ne_pcrs/README.md#prerequisites): a build machine with Nix + flakes, and an EC2 instance with Nitro Enclaves enabled whose architecture matches the EIF's.
The host setup scripts live in the sibling example:

```bash
ALLOCATOR_MEMORY_MIB=2048 ../mutual_quine_ne_pcrs/scripts/setup-nitro-cli.sh
```

Since nothing is rebuilt in RAM here, a much smaller allocator suffices — 2048 MiB is plenty for the tool closure plus `nix-instantiate` (raise it if `nitro-cli run-enclave` reports insufficient memory).

### Tested environment

Both programs ran on the [x86_64 host](../mutual_quine_ne_pcrs/README.md#tested-environment) with 2048 MiB and 2 CPUs each.
Both printed the expected SHA-256 and SHA-384 digests. For each non-debug run, `nitro-cli describe-enclaves --metadata` reported the PCR0–2 values in that image's `pcr.json`.

## Run

### Step 1 — inspect the standalone projects

Run from the repository root. The `-nodes` package transpiles [template.json](template.json) and puts each output in its own directory.

```bash
nix build .#mutual-quine-ne-sha-nodes -o nodes
nix eval --raw -f nodes/enclave1/default.nix image.run
nix eval --raw -f nodes/enclave1/default.nix peerSource | cmp - nodes/enclave2/default.nix
nix eval --raw -f nodes/enclave2/default.nix peerSource | cmp - nodes/enclave1/default.nix
```

The same files are committed under [projects/](projects/).
To modify either program, [regenerate both projects](../../README.md#standalone-nitro-projects) after editing.

### Step 2 — build each EIF independently

The host needs Nix with flakes enabled and access to the pinned dependencies.
Each command uses just one generated `default.nix`. You can run it from a separate checkout containing only that file.

```bash
nix build -f nodes/enclave1/default.nix eif -o eif1
nix build -f nodes/enclave2/default.nix eif -o eif2
```

The root flake also exposes `.#mutual-quine-ne-sha-eif1` and `.#mutual-quine-ne-sha-eif2` from the committed projects.

Compare the publisher's output with the digests for enclave 2 and the auditor's output with those for enclave 1.

```bash
sha256sum nodes/enclave*/default.nix
sha384sum nodes/enclave*/default.nix
```

### Step 3 — hardware-free verification

The checks run the enclave entrypoint against each image's pristine rootfs and compare the reconstructed source and both digests with the peer's actual node file.

```bash
nix build .#checks.$(nix eval --raw --impure --expr builtins.currentSystem).mutual-quine-ne-sha-verify-1-hashes-2
nix build .#checks.$(nix eval --raw --impure --expr builtins.currentSystem).mutual-quine-ne-sha-verify-2-hashes-1
# or simply:
nix flake check
```

If these pass, what the enclaves will print on real hardware is already determined to be correct.

### Step 4 — run on Nitro Enclaves

Boot **enclave 1** and attach to its console. After reading the output, press Ctrl+C to leave the console.

```bash
enclave_id=$(nitro-cli run-enclave \
  --eif-path eif1/image.eif \
  --memory 2048 --cpu-count 2 \
  --debug-mode | jq -r .EnclaveID)

nitro-cli console --enclave-id "$enclave_id"
```

The publisher reports the digests of `nodes/enclave2/default.nix`.

```console
launched cmd=/app/publish
warning: the group 'nixbld' specified in 'build-users-group' does not exist
self-render is byte-identical to /app/default.nix
Checksums for the auditor project
059efae2f6ffbe881cc85f78cb3f594d28a9a4420438c87cd83c7cef6ea71edb  default.nix
037ed6f9636ac2d32d7947111f81fe6bf762f6f576c84ec3d1c4f57615a0389b8043650f61fa44c4b52a37ffc18acb0e  default.nix
```

Terminate the publisher, then repeat the boot and console commands with `eif2/image.eif`.

```bash
nitro-cli terminate-enclave --enclave-id "$enclave_id"
```

The auditor reports the return-reference check and the digests of `nodes/enclave1/default.nix`.

```console
launched cmd=/app/audit
warning: the group 'nixbld' specified in 'build-users-group' does not exist
self-render is byte-identical to /app/default.nix
warning: the group 'nixbld' specified in 'build-users-group' does not exist
{
  "reciprocal": true,
  "sha256": "2f27bfebcac31daa45b1b565bf681d3c2a24b0f250d33ec0ca01b5f84408dfca",
  "sha384": "2de978120ccbf2e12e404353b3ed02e74ef527879667ae6e0f9640a972783a1e0845143c19f2bb17365eee232408afbf"
}
```

```bash
nitro-cli terminate-enclave --enclave-id "$enclave_id"
```

## Comparison with `mutual_quine_ne_pcrs`

| | `mutual_quine_ne_sha` (this) | [`mutual_quine_ne_pcrs`](../mutual_quine_ne_pcrs/README.md) |
| --- | --- | --- |
| printed for the peer | SHA-256 and SHA-384 of its *source* | its reference *PCRs* (SHA-384 of its EIF sections) |
| in-enclave work | `nix-instantiate` + `sha384sum` | `nix-instantiate` + rebuild both ramdisks + `eif_build` |
| tools packed into the image | `bash`, `coreutils`, `diffutils`, `jq`, `nix` | those + `findutils`, `cpio`, `gzip`, `eif_build`, and byte-copies of every EIF build input |
| bootstrap ramdisk | shared (PCR1 equal) | `/node.sha256` (PCR1 differs) |
| enclave memory | ~2 GiB | ~8 GiB |
| output depends on | template + transpiler only | additionally `flake.lock` and architecture |
| usable against an attestation document | no — sources are not measured | **yes** — PCRs are what the NSM attests |

## Notes

- **`--debug-mode`** lets you read the console; run without it for real attestation experiments (irrelevant here — this example never touches the NSM).
- Hardware-free `verify` checks (Step 3) prove the printed output correct without an EC2 instance; booting the enclaves only demonstrates that the same computation runs under the Nitro hypervisor.

## References

See [`mutual_quine_ne_pcrs`'s references](../mutual_quine_ne_pcrs/README.md#references); background on Nitro Enclaves attestation and the TTP-free mutual-attestation motivation is there.
