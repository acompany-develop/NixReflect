# Mutual Quine as two AWS Nitro Enclaves — PCRs edition

This tutorial builds **two Nitro Enclave image files (EIFs)** such that, at runtime, *each enclave prints the reference PCR values of the other* — without ever talking to the other enclave, the host, or the network.
Everything an enclave needs to know about its peer is embedded in its own image.
It is established by combining:

- **NixReflect** (this repo) — resolves the mutual-reference fixed point à la Kleene's second recursion theorem, exactly like the `mutual_quine` example in [PyReflect](https://github.com/acompany-develop/PyReflect); and
- **[monzo/aws-nitro-util](https://github.com/monzo/aws-nitro-util)** — builds EIFs *bit-for-bit reproducibly* with Nix, which is what makes "compute the peer's PCRs yourself" meaningful.

## Background

In Nitro Enclaves remote attestation, the attester (an enclave) has the **Nitro Security Module (NSM)** issue an **attestation document**.
The verifier first checks the document's authenticity against the **AWS Nitro root CA certificate**, then matches the PCRs it carries against **reference values** to confirm that the expected image is running; PCR0–2 are the measurements (SHA-384 digests) of the EIF.
(See [Humane-RAFW-NE](https://github.com/acompany-develop/Humane-RAFW-NE) for a detailed walk-through of this flow.)
The verifier must therefore hold the attester's reference PCR values in advance.

Now let several enclaves attest *each other*: each peer must hold the other's reference PCRs.
The naïve hardcoding approach cannot realise this:

- embedding B's PCR values in A's image changes A's contents, hence A's PCRs;
- that forces an update of the values embedded in B, changing B's PCRs;
- that forces an update of the values embedded in A — *ad infinitum*.

Existing approaches therefore delegate the problem to a **trusted third party (TTP)** entrusted with recording and delivering each peer's reference PCRs — a *reference value provider* in [RATS (RFC 9334)](https://doi.org/10.17487/RFC9334) terms.

This example is a **PoC that drops the TTP**: by combining **Kleene's second recursion theorem** with **reproducible builds**, each node *recomputes* its peers' reference PCR values by itself.
An image embeds neither the peer's PCRs nor the peer's image.
Instead, each embeds the *generator* of the Nix source.
The generator reconstructs the exact source of both nodes.
Each enclave builds the peer's EIF from its recomputed source *reproducibly*, and measures the EIF at runtime:

```mermaid
graph TD
  OwnNix["own /app/default.nix"]
  --"nix eval (Kleene's trick)"--> PeerNix["peer's default.nix"]
  --"reproducible build"--> PeerEif["peer's rootfs → ramdisk → EIF"]
  --"eif_build measurement"--> PeerPcrs["peer's reference PCR[0-2]"]

```

## Two independent projects

| Source | Standalone output | Executable |
| --- | --- | --- |
| [enclave1.nix](enclave1.nix) | [Publisher](projects/enclave1/default.nix) | `/app/measure` rebuilds the auditor and prints its reference PCRs as JSON. |
| [enclave2.nix](enclave2.nix) | [Auditor](projects/enclave2/default.nix) | `/app/audit` checks the publisher's return reference before rebuilding it and printing one line per PCR. |

Each source defines its own `build`, `image.entrypoint`, `image.run` and `reflection`.
In the publisher, `peerSource = __ENCLAVE2;` refers to the auditor's **whole generated project**.
The auditor contains `peerSource = __ENCLAVE1;`. Evaluating this expression on the reconstructed auditor returns the original publisher's complete `default.nix`.

[template.nix](template.nix) includes [platform.nix](../nitro/platform.nix) and [rebuild.nix](rebuild.nix) as source text in each program.
The generated files contain these libraries and pin the Nitro utility dependency themselves.
They can be copied to unrelated directories and built separately. Neither project imports the other or reads a role setting.

### How the publisher rebuilds the auditor

1. The publisher evaluates its own `/app/default.nix` and checks that `reflection.selfSource` reproduces the file byte for byte.
2. It writes `reflection.peerSource` to a new file. That file is the auditor's standalone `default.nix`.
3. It evaluates just the auditor's `image` attribute to obtain the name, version, entrypoint and executable text. This evaluation works offline inside the enclave.
4. It packs both ramdisks and runs `eif_build` to measure the reconstructed EIF.

| Image input | Publisher running now | Reconstructed auditor |
| --- | --- | --- |
| `/app/default.nix` | Publisher project | Auditor project |
| `/cmd` | `/app/measure` | `/app/audit` |
| Executable | Publisher's `image.run` | Auditor's `image.run` with the platform shell header |
| Bootstrap `/node.sha256` | Publisher source digest | Auditor source digest |

The auditor first checks that the reconstructed publisher points back to the exact installed auditor. It then performs the same image reconstruction in the opposite direction.
The bootstrap digest makes PCR1 depend on the program source. The PCRs themselves use SHA-384.

### Reproducibility and scope

The two projects target the same architecture, kernel, boot arguments, tool closure and ramdisk layout.
`/app/platform` carries the pinned kernel, kernel config, `init`, `nsm.ko`, shell header, environment and closure list.
The offline builder implements this layout with `cpio`, `gzip` and `eif_build`. It can reproduce different programs on that platform. A project that requires different system dependencies or a new layout also needs the corresponding inputs and build steps inside its peer.

The standalone dependency pin in [platform.nix](../nitro/platform.nix) and the repository's `flake.lock` select the same revision of `aws-nitro-util`.
Keep them aligned when upgrading. The full image comparison in Step 3 catches differences in the reconstructed bytes.

## Prerequisites

- **Build machine**: any `x86_64-linux` or `aarch64-linux` machine (or VM) with [Nix](https://nixos.org/download) and flakes enabled.
  Building on the Nitro EC2 host itself is simplest — the enclave architecture then matches automatically.
  On macOS, use a [linux-builder](https://nixos.org/manual/nixpkgs/stable/#sec-darwin-builder).
- **Run machine**: an EC2 instance with Nitro Enclaves enabled.
  The instance's architecture must match the EIF's (`x86_64` EIF ⇔ `x86_64` instance).

### Host setup

1. Install Nix (multi-user) and enable flakes:

   ```bash
   curl -fsSL https://install.determinate.systems/nix | sh -s -- install
   # or the official installer:
   #   sh <(curl -fsSL https://nixos.org/nix/install) --daemon
   #   echo 'experimental-features = nix-command flakes' | sudo tee -a /etc/nix/nix.conf
   #   sudo systemctl restart nix-daemon
   ```

2. Install Docker, the Nitro Enclaves driver, and `nitro-cli` **v1.4.5, pinned to commit `18a5f6f35f110c0f235f193ae3caff9434d64ee1`** (adapted from [Humane-RAFW-NE's setup scripts](https://github.com/acompany-develop/Humane-RAFW-NE/tree/main/scripts)):

   ```bash
   ./scripts/setup-nitro-cli.sh   # runs ./scripts/setup-docker.sh as its first step
   ```

   The script is idempotent and leaves a state that survives reboots: the driver auto-loads (`modules-load.d`), `/run/nitro_enclaves` is recreated at boot (`tmpfiles.d`, otherwise `nitro-cli` fails with `E07`), the allocator service is enabled, and `/dev/nitro_enclaves` is opened to the `ne` group — after re-login, no `sudo` is needed for `nitro-cli`.

   It also reserves allocator resources for this demo (the enclaves rebuild an EIF in RAM, so be generous): 8192 MiB / 2 CPUs by default, tunable via `ALLOCATOR_MEMORY_MIB` / `ALLOCATOR_CPU_COUNT` environment variables.

   The host side is deliberately a shell script, not Nix: it manages kernel modules, udev, and systemd units on a foreign distro, which Nix cannot do declaratively outside NixOS.
   Everything after this point — building the EIFs and their in-enclave reconstruction — is pure, pinned Nix.

### Tested environment

The console samples below come from the x86_64 host.
Both enclaves printed the peer's build-time PCRs. In non-debug mode, `nitro-cli describe-enclaves --metadata` also reported each image's own build-time PCRs.
The AArch64 configuration records an earlier version of this example.

#### x86\_64 host

| item | value |
| --- | --- |
| Instance type | `m6a.xlarge` (4 vCPU / 16 GiB RAM; AMD EPYC 7R13, 2 threads/core), **Nitro Enclaves: enabled** |
| AMI | `ubuntu/images/hvm-ssd-gp3/ubuntu-resolute-26.04-amd64-server-20260604` (`ami-0e5497a77ef21b5ac`, us-east-2) |
| OS / Kernel | Ubuntu 26.04 LTS / 7.0.0-1009-aws |
| Storage | 64 GiB |
| Enclave allocator pool | `memory_mib: 8192`, `cpu_count: 2` |
| Per-enclave allocation | `--memory 8192 --cpu-count 2` |
| nitro-cli | 1.4.5 (commit `18a5f6f35f110c0f235f193ae3caff9434d64ee1`) |
| Docker | 29.1.3 (`docker.io` 29.1.3-0ubuntu4.1) |
| Nix (host) | Determinate Nix 3.21.8 (Nix 2.34.8), flakes enabled |

#### AArch64 host

| item | value |
| --- | --- |
| Instance type | `m6g.xlarge` (4 vCPU / 16 GiB RAM; AWS Graviton2, Neoverse-N1, 1 thread/core), **Nitro Enclaves: enabled** |
| AMI | `ubuntu/images/hvm-ssd-gp3/ubuntu-resolute-26.04-arm64-server-20260604` (`ami-04d0f56e9ce314a8e`, us-east-2) |
| OS / Kernel | Ubuntu 26.04 LTS / 7.0.0-1010-aws |
| Storage | 64 GiB |
| Enclave allocator pool | `memory_mib: 8192`, `cpu_count: 2` |
| Per-enclave allocation | `--memory 2048 --cpu-count 2` |
| nitro-cli | 1.4.5 (commit `18a5f6f35f110c0f235f193ae3caff9434d64ee1`) |
| Docker | 29.1.3 (`docker.io` 29.1.3-0ubuntu4.1) |
| Nix (host) | Determinate Nix 3.21.8 (Nix 2.34.8), flakes enabled |

#### Enclaves

The standalone projects pin [monzo/aws-nitro-util](https://github.com/monzo/aws-nitro-util) at `b529ed6`.
Its lock pins the Nix packages at `d8fe5e6` for the build and runtime tools.
Python is needed only when regenerating the projects from their inputs.

## Run

### Step 1 — inspect the standalone projects

Run from the repository root. The `-nodes` package transpiles [template.json](template.json) and puts each output in its own directory.

```bash
nix build .#mutual-quine-ne-pcrs-nodes -o nodes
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

The root flake also exposes `.#mutual-quine-ne-pcrs-eif1` and `.#mutual-quine-ne-pcrs-eif2` from the committed projects.

Inspect the reference measurements from the two host builds.

```bash
cat eif1/pcr.json
cat eif2/pcr.json
```

### Step 3 — hardware-free verification

The checks re-run the enclave entrypoint against each image's pristine rootfs and compare the reconstructed project, PCRs and exact EIF bytes with the peer's independent build.

```bash
nix build .#checks.$(nix eval --raw --impure --expr builtins.currentSystem).mutual-quine-ne-pcrs-verify-1-rebuilds-2
nix build .#checks.$(nix eval --raw --impure --expr builtins.currentSystem).mutual-quine-ne-pcrs-verify-2-rebuilds-1
# or simply:
nix flake check
```

If these pass, what the enclaves will print on real hardware is already determined to be correct.

### Step 4 — run on Nitro Enclaves

These measurements depend on the two programs, the transpiler, the image build inputs and the architecture.
Compare them with your own `eif1/pcr.json` and `eif2/pcr.json`.

Boot **enclave 1** and attach to its console. After reading the output, press Ctrl+C to leave the console.

```bash
enclave_id=$(nitro-cli run-enclave \
  --eif-path eif1/image.eif \
  --memory 8192 --cpu-count 2 \
  --debug-mode | jq -r .EnclaveID)

nitro-cli console --enclave-id "$enclave_id"
```

Enclave 1 prints the measurements of enclave 2.

```console
launched cmd=/app/measure
warning: the group 'nixbld' specified in 'build-users-group' does not exist
self-render is byte-identical to /app/default.nix
warning: the group 'nixbld' specified in 'build-users-group' does not exist
Reference measurements for the auditor
{
  "HashAlgorithm": "Sha384 { ... }",
  "PCR0": "bd8c9892b904a52b98756dae721c130be56f317bd11d8f2a91b771ee42ab06785ed19b6ed3da2cb8400effc06feddcf5",
  "PCR1": "c4010586716e5af223a1f2236730e820f43de1afe6fa4cdfaa1ce2d668df19a095bf1b0a6a3d4009e0fb45988f02a1e7",
  "PCR2": "2052c1a5520f2f10bbe34f817b3fd6fc5405019dc5ef031004f6ff760ae3d8bcabacdd7bcafdc132fb02309ef8b01b8e"
}
```

These values match `eif2/pcr.json`. Stop enclave 1 before starting enclave 2.

```bash
nitro-cli terminate-enclave --enclave-id "$enclave_id"
```

Repeat with **enclave 2**.

```bash
enclave_id=$(nitro-cli run-enclave \
  --eif-path eif2/image.eif \
  --memory 8192 --cpu-count 2 \
  --debug-mode | jq -r .EnclaveID)

nitro-cli console --enclave-id "$enclave_id"
```

```console
launched cmd=/app/audit
warning: the group 'nixbld' specified in 'build-users-group' does not exist
self-render is byte-identical to /app/default.nix
warning: the group 'nixbld' specified in 'build-users-group' does not exist
Publisher references this auditor byte for byte
warning: the group 'nixbld' specified in 'build-users-group' does not exist
PCR0=189690452dc0c798b420f17e4df2ad99c89862c41761c07a3a099b912b4bf98d48d6c4f00766c78b2ba40fc7fca27531
PCR1=c34356055b03fb65ebae1f063fc6eae8c7b2c728a3ddddf35b2993870ea486bd295741c7d9b79b9c7b1d1a05ea2e58b4
PCR2=866ac8f837530ac89d0df824b2e88bc0379755b275887838ee6b4c01565f532874f8c32ce60f210423dfe6e20b3f533e
```

These values match `eif1/pcr.json`. The programs differ in all three measurements, including PCR1 because of `/node.sha256`.

```bash
nitro-cli terminate-enclave --enclave-id "$enclave_id"
```

## Next steps

The printed values are *reference* PCRs — precisely what you need to verify an **attestation document**.
A natural next step is to connect the two enclaves over vsock, exchange NSM attestation documents, and have each enclave verify the other's document against the PCRs it computed for itself here: mutual remote attestation with no externally provisioned measurement policy at all.

## Notes

- **`--debug-mode`** lets you read the console, but the *attestation document* of a debug enclave reports zeroed PCRs.
  The console output (the peer's reference values) is unaffected; run without `--debug-mode` for real attestation.
- **Memory**: the enclave copies its tool closure, restages the peer's rootfs and packs an EIF in RAM.
  8 GiB is comfortable; shrink `appEnv` if you need less.
- When editing the image format, update [rebuild.nix](rebuild.nix) and regenerate the two projects. Run `nix flake check` to verify both directions.

## References

- Acompany Co., Ltd., *PyReflect*, GitHub repository.
  <https://github.com/acompany-develop/PyReflect>
- Acompany Co., Ltd., *Humane-RAFW-NE*, GitHub repository.
  <https://github.com/acompany-develop/Humane-RAFW-NE>
- AWS. *User Guide - AWS Nitro Enclaves*.
  <https://docs.aws.amazon.com/pdfs/enclaves/latest/user/enclaves-user.pdf>
- D.-P. Dornseifer and B. Liderman, *Verify enclave counterparties with reproducible builds and cryptographic attestation using AWS Nitro Enclaves*, AWS Web3 Blog.
  <https://aws.amazon.com/blogs/web3/verify-enclave-counterparties-with-reproducible-builds-and-cryptographic-attestation-using-aws-nitro-enclaves/>
- IETF, *RFC 9334: Remote ATtestation procedureS (RATS) Architecture*.
  <https://doi.org/10.17487/RFC9334>
- Monzo. *AWS Nitro utilities*, GitHub repository.
  <https://github.com/monzo/aws-nitro-util>
