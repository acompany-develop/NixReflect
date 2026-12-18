{
  description = "NixReflect -- a transpiler for mutually-referential reflective programming in Nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    # NOTE: nitro-util's own nixpkgs pin is deliberately NOT overridden with
    # `follows`: the mutual_quine_ne_{sha,pcrs} examples take every tool that
    # ends up inside the enclaves from nitro-util's pkgs, so the binaries that
    # pack the ramdisks at build time and the binaries that re-pack them
    # inside the enclaves (mutual_quine_ne_pcrs) are the exact same store
    # paths.
    nitro-util.url = "github:monzo/aws-nitro-util";
  };

  outputs = { self, nixpkgs, flake-utils, nitro-util }:
    nixpkgs.lib.recursiveUpdate

      # the transpiler itself runs anywhere
      (flake-utils.lib.eachDefaultSystem (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          nixreflect = pkgs.python3Packages.buildPythonApplication {
            pname = "nixreflect";
            version = "0.1.0";
            pyproject = true;
            src = ./.;
            build-system = [ pkgs.python3Packages.hatchling ];
          };
        in
        {
          packages.default = nixreflect;
          packages.nixreflect = nixreflect;
          devShells.default = pkgs.mkShell { packages = [ pkgs.python3 pkgs.jq ]; };
          # transpile every example and assert its quine property end to end
          checks = import ./examples/checks.nix { inherit pkgs; };
        }))

      # EIFs boot Linux kernels; build them on (or via a remote builder for)
      # the Linux system matching the enclave's architecture
      (flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" ] (system:
        let
          inherit (import ./examples/nitro/integration.nix {
            inherit system;
            nitroUtil = nitro-util;
          }) nodes project checkHashes checkImage;
          sha = ./examples/mutual_quine_ne_sha;
          pcrs = ./examples/mutual_quine_ne_pcrs;
          publisher = project (sha + "/projects/enclave1");
          auditor = project (sha + "/projects/enclave2");
          measurer = project (pcrs + "/projects/enclave1");
          verifier = project (pcrs + "/projects/enclave2");
        in
        {
          packages = {
            mutual-quine-ne-sha-nodes = nodes sha;
            mutual-quine-ne-sha-eif1 = publisher.eif;
            mutual-quine-ne-sha-eif2 = auditor.eif;
            mutual-quine-ne-pcrs-nodes = nodes pcrs;
            mutual-quine-ne-pcrs-eif1 = measurer.eif;
            mutual-quine-ne-pcrs-eif2 = verifier.eif;
          };
          checks = {
            mutual-quine-ne-sha-verify-1-hashes-2 = checkHashes publisher auditor;
            mutual-quine-ne-sha-verify-2-hashes-1 = checkHashes auditor publisher;
            mutual-quine-ne-pcrs-verify-1-rebuilds-2 = checkImage measurer verifier;
            mutual-quine-ne-pcrs-verify-2-rebuilds-1 = checkImage verifier measurer;
          };
        }));
}
