{
  lib,
  pkgs,
  pkgs-unstable,
  ...
}:

let
  authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHRHH7u+Q8iK3E/jYz97Nmb8w8rI4g8O0D9KX6EW4ACC rain@macbook"
  ];
  authorizedKeysFile = pkgs.writeText "rain-authorized-keys" (
    lib.concatStringsSep "\n" authorizedKeys + "\n"
  );
in
{
  system.stateVersion = 5;

  nix.enable = false;

  programs.zsh.enable = true;
  environment.shells = with pkgs; [
    bashInteractive
    zsh
  ];
  environment.systemPackages = with pkgs; [
    mosh
  ];
  homebrew.casks = [
    "plex-media-server"
  ];
  homebrew.masApps = {
    "Amphetamine" = 937984704;
  };

  services.tailscale = {
    enable = true;
    package = pkgs-unstable.tailscale;
  };
  environment.etc."resolver/ts.net".enable = false;

  networking.hostName = "mac-mini";
  networking.computerName = "mac-mini";
  services.openssh = {
    enable = true;
    extraConfig = ''
      PasswordAuthentication no
      KbdInteractiveAuthentication no
      PermitRootLogin no
      X11Forwarding no

      AllowUsers rain
      MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,umac-128-etm@openssh.com,hmac-sha2-256,hmac-sha2-512
    '';
  };

  power.restartAfterPowerFailure = true;
  power.restartAfterFreeze = true;

  system.defaults.SoftwareUpdate = {
    AutomaticallyInstallMacOSUpdates = false;
  };
  system.defaults.loginwindow = {
    autoLoginUser = "rain";
    SleepDisabled = true;
  };
  system.defaults.screensaver = {
    askForPassword = true;
    askForPasswordDelay = 0;
  };
  launchd.daemons.caffeinate = {
    serviceConfig = {
      ProgramArguments = [
        "/usr/bin/caffeinate"
        "-s"
        "-i"
      ];
      RunAtLoad = true;
      KeepAlive = true;
    };
  };
  launchd.user.agents.lockAfterAutologin = {
    script = ''
      /bin/sleep 30
      "/System/Library/CoreServices/Menu Extras/User.menu/Contents/Resources/CGSession" -suspend
    '';
    serviceConfig.RunAtLoad = true;
  };
  system.activationScripts.postActivation.text = ''
    # Never sleep automatically
    /usr/bin/pmset -a sleep 0

    # Let display sleep separately; minutes
    /usr/bin/pmset -a displaysleep 90

    # Wake on network access
    /usr/bin/pmset -a womp 1

    # Restart after power failure
    /usr/bin/pmset -a autorestart 1

    # Don't spin disks down aggressively
    /usr/bin/pmset -a disksleep 0

    # Allow the Nix tailscaled binary through the application firewall.
    for bin in ${pkgs-unstable.tailscale}/bin/tailscaled ${pkgs-unstable.tailscale}/bin/.tailscaled-wrapped; do
      if [ -e "$bin" ]; then
        /usr/libexec/ApplicationFirewall/socketfilterfw --add "$bin" || true
        /usr/libexec/ApplicationFirewall/socketfilterfw --unblockapp "$bin" || true
      fi
    done

    # Keep a regular authorized_keys copy
    /usr/bin/install -d -m 700 -o rain -g staff /Users/rain/.ssh
    /usr/bin/install -m 600 -o rain -g staff ${authorizedKeysFile} /Users/rain/.ssh/authorized_keys

    # Symlink ~/Datasets to DAS 2.
    if [ -d "/Volumes/DAS 2" ]; then
      /usr/bin/install -d -m 755 -o rain -g staff "/Volumes/DAS 2/Datasets"
      if [ ! -e "/Users/rain/Datasets" ] || [ -L "/Users/rain/Datasets" ]; then
        /bin/ln -sfn "/Volumes/DAS 2/Datasets" "/Users/rain/Datasets"
        /usr/sbin/chown -h rain:staff "/Users/rain/Datasets"
      fi
    fi
    # Create DAS 3 scratch dir.
    if [ -d "/Volumes/DAS 3" ]; then
      /usr/bin/install -d -m 755 -o rain -g staff "/Volumes/DAS 3/Scratch"
    fi
  '';

  users.users.rain.openssh.authorizedKeys.keys = authorizedKeys;
}
