{
  config,
  pkgs,
  pkgs-unstable,
  ...
}:

let
  sshPort = 4088;
  unstablePkgsForKernel = pkgs-unstable.linuxPackagesFor config.boot.kernelPackages.kernel;
in
{
  imports = [
    ./hardware.nix
  ];

  ### OS
  system.stateVersion = "24.11";
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.config.cudaSupport = true;
  nix.optimise.automatic = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  ### Bootloader
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.loader.limine = {
    enable = true;
    secureBoot.enable = true;
    maxGenerations = 3;
    extraEntries = ''
      /Windows 11
        protocol: efi
        path: guid(765ca34f-751e-4206-88cb-3d4f339867d8):/EFI/Microsoft/Boot/bootmgfw.efi
      /memtest86
        protocol: efi
        path: boot():/limine/efi/memtest86/memtest86.efi
    '';
    additionalFiles = {
      "efi/memtest86/memtest86.efi" = "${pkgs.memtest86-efi}/BOOTX64.efi";
    };
    style = {
      wallpapers = [ ];
      interface = {
        resolution = "2560x1440";
        helpHidden = true;
        branding = "rainx0r's workstation";
      };
    };
  };
  boot.loader.efi.canTouchEfiVariables = true;

  ### Audio
  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };

  ### Video
  hardware.graphics = {
    enable = true;
  };
  hardware.nvidia = {
    open = true;
    nvidiaSettings = true;
    package = unstablePkgsForKernel.nvidiaPackages.latest;
    modesetting.enable = true;
    powerManagement.enable = true;
  };
  hardware.nvidia-container-toolkit.enable = true;
  services.xserver.videoDrivers = [ "nvidia" ];

  ### Locale
  time.timeZone = "Europe/London";
  i18n.defaultLocale = "en_GB.UTF-8";
  console = {
    font = "Lat2-Terminus16";
    keyMap = "us";
  };

  ### System-wide packages
  environment.systemPackages = with pkgs; [
    ghostty.terminfo
    nvtopPackages.nvidia
  ];
  # HACK: for codex desktop
  # remove once https://github.com/openai/codex/issues/55582 is fixed
  systemd.tmpfiles.rules = [
    "L+ /bin/cat - - - - ${pkgs.coreutils}/bin/cat"
  ];

  ### Docker
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
    storageDriver = "btrfs";
    package = pkgs.docker;
    daemon.settings = {
      userland-proxy = false;
    };
  };
  virtualisation.oci-containers = {
    backend = "docker";
    containers = {
      # colab = {
      #   autoStart = true;
      #   image = "us-docker.pkg.dev/colab-images/public/runtime";
      #   ports = [ "127.0.0.1:9000:8080" ];
      #   extraOptions = [ "--device=nvidia.com/gpu=all" ];
      # };
    };
  };

  ### Networking
  networking.hostName = "linux-workstation";
  networking.networkmanager = {
    enable = true;
    ensureProfiles.profiles = {
      "10gbe-static" = {
        connection = {
          id = "10gbe-static";
          type = "ethernet";
          interface-name = "enp16s0f0";
          autoconnect = true;
          autoconnect-priority = 100;
        };
        ipv4 = {
          method = "manual";
          address1 = "192.168.1.226/24,192.168.1.254";
          dns = "192.168.1.123;1.1.1.1;";
          dns-options = "timeout:1;attempts:2;";
        };
        ipv6 = {
          method = "auto";
          ignore-auto-dns = true;
        };
      };

      "eno1-wol" = {
        connection = {
          id = "eno1-wol";
          type = "ethernet";
          interface-name = "eno1";
          autoconnect = true;
          autoconnect-priority = 100;
        };
        ethernet = {
          # 64 (0x40) = magic packet Wake-on-LAN in NetworkManager keyfiles
          wake-on-lan = 64;
        };
        ipv4 = {
          method = "disabled";
        };
        ipv6 = {
          method = "disabled";
        };
      };
    };
  };
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ sshPort ];
  };
  services.tailscale = {
    enable = true;
    package = pkgs-unstable.tailscale;
  };
  systemd.services.tailscaled.environment.TS_DEBUG_MTU = "1100";

  ## SSH Server
  services.openssh = {
    enable = true;
    ports = [ sshPort ];
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ "rain" ];
      Macs = [
        "hmac-sha2-512-etm@openssh.com"
        "hmac-sha2-256-etm@openssh.com"
        "umac-128-etm@openssh.com"
        "hmac-sha2-256"
        "hmac-sha2-512"
      ];
    };
  };
  services.fail2ban.enable = true;
  programs.mosh.enable = true;
  users.users.rain.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHRHH7u+Q8iK3E/jYz97Nmb8w8rI4g8O0D9KX6EW4ACC rain@macbook"
  ];
}
