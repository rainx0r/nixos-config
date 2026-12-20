{
  description = "NixOS systems and tools by rain";

  nixConfig = {
    extra-substituters = [
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpkgs-master.url = "github:nixos/nixpkgs";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:LnL7/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvim-config-rain = {
      url = "github:rainx0r/nvim";
      flake = false;
    };

    llm-agents.url = "github:numtide/llm-agents.nix";
    hunk.url = "github:modem-dev/hunk";

    # Rex server for Linux hosts; preview matches the Mac app's update channel.
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    let
      overlays = [
        (
          final: prev:
          # let
          #   pkgs-master = import inputs.nixpkgs-master {
          #     system = prev.stdenv.hostPlatform.system;
          #     config = {
          #       allowUnfree = true;
          #     };
          #   };
          # in
          {
            clifton = final.callPackage ./packages/clifton/package.nix { };
            codex = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system}.codex;
            claude-code = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system}.claude-code;
            antigravity-cli = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system}.antigravity-cli;
            hunk = inputs.hunk.packages.${prev.stdenv.hostPlatform.system}.default;
          })
      ];

      mkSystem = import ./lib/mksystem.nix {
        inherit overlays inputs;
      };
    in
    {
      templates = {
        wow-dev = {
          path = ./templates/wow-dev;
          description = "WoW Addon dev shell template";
        };
        pytorch = {
          path = ./templates/pytorch;
          description = "PyTorch dev shell template: C toolchain for torch.compile and triton, Python left to uv";
        };
      };

      nixosConfigurations.linux-workstation = mkSystem "linux-workstation" {
        system = "x86_64-linux";
        user = "rain";
      };
      nixosConfigurations.wsl-workstation = mkSystem "wsl-workstation" {
        system = "x86_64-linux";
        user = "rain";
        wsl = true;
      };
      darwinConfigurations.macbook = mkSystem "macbook" {
        system = "aarch64-darwin";
        user = "rain";
        darwin = true;
      };
      darwinConfigurations.macbook-athens = inputs.self.darwinConfigurations.macbook.extendModules {
        modules = [
          ({ lib, ... }: {
            services.aerospace.settings.workspace-to-monitor-force-assignment = {
              D = lib.mkBefore [ "^LG IPS FULLHD$" ];
              M = lib.mkBefore [ "^LG ULTRAGEAR$" ];
            };
          })
        ];
      };
      darwinConfigurations.mac-mini = mkSystem "mac-mini" {
        system = "aarch64-darwin";
        user = "rain";
        darwin = true;
      };
    };
}
