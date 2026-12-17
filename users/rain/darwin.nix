{
  pkgs,
  # pkgs-unstable,
  config,
  lib,
  currentSystemName,
  ...
}:

let
  isMacbook = currentSystemName != "mac-mini";
in
{
  system = {
    stateVersion = 5;
    primaryUser = "rain";

    defaults = {
      NSGlobalDomain = {
        KeyRepeat = 2; # 120, 90, 60, 30, 12, 6, 2
        InitialKeyRepeat = 15; # 120, 94, 68, 35, 25, 15
        AppleInterfaceStyle = "Dark";
        AppleIconAppearanceTheme = "TintedDark";
      };
      CustomUserPreferences = {
        NSGlobalDomain = {
          AppleIconAppearanceTintColor = "Other";
          AppleIconAppearanceCustomTintColor = "0.352372 0.839214 0.941210 0.437500";
          AppleAccentColor = 4;
          AppleHighlightColor = "0.698039 0.843137 1.000000 Blue";
        };
        "com.microsoft.VSCode" = {
          ApplePressAndHoldEnabled = false;
        };
        "com.microsoft.VSCodeInsiders" = {
          ApplePressAndHoldEnabled = false;
        };
        "com.visualstudio.code.oss" = {
          ApplePressAndHoldEnabled = false;
        };
        "md.obsidian" = {
          ApplePressAndHoldEnabled = false;
        };
      };
      CustomSystemPreferences = {
        "/Library/Preferences/com.apple.SoftwareUpdate" = {
          AutomaticCheckEnabled = true;
          AutomaticDownload = true;
          AutomaticallyInstallAppUpdates = true;
          ConfigDataInstall = true;
          CriticalUpdateInstall = true;
        };
        "/Library/Preferences/com.apple.commerce" = {
          AutoUpdate = true;
        };
      };
      dock.persistent-apps =
        if isMacbook then
          [
            { app = "/System/Cryptexes/App/System/Applications/Safari.app/"; }
            { app = "/Applications/Rex.app/"; }
            # { app = "${pkgs-unstable.zed-editor}/Applications/Zed.app/"; }
            # { app = "/Applications/Claude.app/"; }
            # { app = "/Applications/Antigravity.app/"; }
            # { app = "/Applications/Zotero.app/"; }
            { app = "/Applications/Notion.app/"; }
            { app = "/Applications/Things3.app/"; }
            { app = "/System/Applications/Calendar.app/"; }
            { app = "/Applications/Discord.app/"; }
            { app = "/Applications/Slack.app/"; }
            # { app = "/Applications/Grok Bot.app/"; }
            { app = "/System/Applications/Mail.app/"; }
            { app = "/System/Applications/Music.app/"; }
          ]
        else
          [
            { app = "/System/Cryptexes/App/System/Applications/Safari.app/"; }
            { app = "/Applications/Rex.app/"; }
            { app = "/Applications/OrbStack.app/"; }
          ];
    };
  };

  networking.applicationFirewall = {
    enable = true;
    allowSigned = true;
    allowSignedApp = true;
    blockAllIncoming = false;
    enableStealthMode = false;
  };

  homebrew = {
    enable = true;
    onActivation.cleanup = "zap";
    onActivation.autoUpdate = true;
    onActivation.upgrade = true;
    onActivation.extraFlags = [ "--force-cleanup" ];
    brews = [
      "mas"
    ]
    ++ lib.optionals isMacbook [
      "ghidra"
    ];
    masApps = {
      # Essentials
      "Things 3" = 904280696;
      # Safari extensions
      "SponsorBlock for Safari" = 1573461917;
      "Userscripts" = 1463298887;
      "Vimlike" = 1584519802;
      "uBlock Origin Lite" = 6745342698;
    }
    // lib.optionalAttrs isMacbook {
      # Dev
      "XCode" = 497799835;
      # Office
      "Microsoft Word" = 462054704;
      "Microsoft Excel" = 462058435;
      "Numbers" = 361304891;
      "Keynote" = 361285480;
      "Pages" = 361309726;
      # Music
      "Logic Pro" = 634148309;
      "forScore" = 363738376;
      # Video
      "Final Cut Pro" = 424389933;
      "Infuse" = 1136220934;
      # 3D
      "Shapr3D" = 1091675654;
      # Utils
      "DaisyDisk" = 411643860;
      "Flighty" = 1358823008;
      "field-kit" = 1612653346;
      "Windows App" = 1295203466;
    }
    // lib.optionalAttrs (!config.services.tailscale.enable) {
      # Use only one Tailscale variant; daemon hosts already provide the CLI.
      "Tailscale" = 1475387142;
    };
    casks = [
      "orbstack"
      "ghostty"
      # browsers
      "firefox"
      "google-chrome"
      # utils
      "unnaturalscrollwheels"
      "mullvad-vpn"
      # ai
      "chatgpt"
      "claude"
      "antigravity"
      "grok-bot"
    ]
    ++ lib.optionals isMacbook [
      # work
      "zotero"
      "figma"
      "paper-design"
      "notion"
      "linear"
      "visual-studio-code"
      # comms
      "discord"
      "microsoft-teams"
      "slack"
      # media
      "plex"
      "anki"
      "iina"
      "obs"
      "transmission"
      # games
      "steam"
      "battle-net"
      # utils
      "blackhole-2ch"
      "karabiner-elements"
      "logitech-g-hub"
      "logi-options+"
      # ai
      "google-gemini"
      "grok-build-app"
    ];
  };

  services.aerospace = {
    enable = true;
    settings = {
      gaps = {
        inner.horizontal = 16;
        inner.vertical = 16;
        outer.left = 16;
        outer.bottom = [
          { monitor.main = 8; }
          16
        ];
        outer.top = 8;
        outer.right = 16;
      };
      on-focus-changed = [ "move-mouse window-lazy-center" ];
      mode.main.binding = {
        alt-slash = "layout tiles horizontal vertical";
        alt-comma = "layout accordion horizontal vertical";
        alt-h = "focus left";
        alt-j = "focus down";
        alt-k = "focus up";
        alt-l = "focus right";
        alt-shift-h = "move left";
        alt-shift-j = "move down";
        alt-shift-k = "move up";
        alt-shift-l = "move right";
        alt-minus = "resize smart -50";
        alt-equal = "resize smart +50";
        alt-w = "workspace W"; # Web
        alt-c = "workspace C"; # Code
        alt-r = "workspace R"; # Research
        alt-f = "workspace F"; # Design
        alt-t = "workspace T"; # Tasks
        alt-m = "workspace M"; # Media
        alt-n = "workspace N"; # Notes
        alt-d = "workspace D"; # Dicord / Comms
        alt-g = "workspace G"; # Games
        alt-i = "workspace I"; # iPad
        alt-shift-w = "move-node-to-workspace W";
        alt-shift-c = "move-node-to-workspace C";
        alt-shift-r = "move-node-to-workspace R";
        alt-shift-f = "move-node-to-workspace F";
        alt-shift-t = "move-node-to-workspace T";
        alt-shift-m = "move-node-to-workspace M";
        alt-shift-n = "move-node-to-workspace N";
        alt-shift-d = "move-node-to-workspace D";
        alt-shift-g = "move-node-to-workspace G";
        alt-shift-i = "move-node-to-workspace I";
        alt-tab = "workspace-back-and-forth";
        alt-shift-tab = "move-workspace-to-monitor --wrap-around next";
        alt-shift-semicolon = "mode service";
        alt-z = "fullscreen";
        alt-shift-z = "fullscreen --no-outer-gaps";
      };
      mode.service.binding = {
        esc = [
          "reload-config"
          "mode main"
        ];
        r = [
          "flatten-workspace-tree"
          "mode main"
        ];
        f = [
          "layout floating tiling"
          "mode main"
        ];
        backspace = [
          "close-all-windows-but-current"
          "mode main"
        ];
        alt-shift-h = [
          "join-with left"
          "mode main"
        ];
        alt-shift-j = [
          "join-with down"
          "mode main"
        ];
        alt-shift-k = [
          "join-with up"
          "mode main"
        ];
        alt-shift-l = [
          "join-with right"
          "mode main"
        ];
      };
      workspace-to-monitor-force-assignment = {
        W = "main";
        C = "main";
        R = "main";
        T = "main";
        F = [
          "main"
          "secondary"
        ];
        D = [
          "secondary"
          "built-in.*"
        ];
        M = [
          "secondary"
          "sidecar.*"
          "main"
        ];
        N = [
          "main"
          "secondary"
          "built-in.*"
        ];
        G = "main";
        I = "sidecar.*";
      };
      on-window-detected = [
        {
          "if" = {
            app-id = "com.mitchellh.ghostty";
          };
          run = [
            "layout floating"
            "move-node-to-workspace C"
          ];
        }
        {
          "if" = {
            app-id = "com.superlogical.rex";
          };
          run = [
            "move-node-to-workspace C"
          ];
        }
        {
          "if" = {
            app-id = "com.apple.Passwords";
          };
          run = [ "layout floating" ];
        }
        {
          "if" = {
            app-id = "com.hnc.Discord";
          };
          run = [ "move-node-to-workspace D" ];
        }
        {
          "if" = {
            app-id = "com.anysphere.sand";
          };
          run = [ "move-node-to-workspace D" ];
        }
        {
          "if" = {
            app-id = "com.openai.chat";
          };
          run = [ "move-node-to-workspace D" ];
        }
        {
          "if" = {
            app-id = "com.tinyspeck.slackmacgap";
          };
          run = [ "move-node-to-workspace D" ];
        }
        {
          "if" = {
            app-id = "com.apple.Music";
          };
          run = [ "move-node-to-workspace M" ];
        }
        {
          "if" = {
            app-id = "tv.plex.desktop";
          };
          run = [ "move-node-to-workspace M" ];
        }

        {
          "if" = {
            app-id = "com.apple.Safari";
          };
          run = [ "move-node-to-workspace W" ];
        }
        {
          "if" = {
            app-id = "com.apple.mail";
          };
          run = [ "move-node-to-workspace D" ];
        }
        {
          "if" = {
            app-id = "com.microsoft.teams2";
          };
          run = [ "move-node-to-workspace D" ];
        }
        {
          "if" = {
            app-id = "com.apple.iCal";
          };
          run = [ "move-node-to-workspace T" ];
        }
        {
          "if" = {
            app-id = "com.linear";
          };
          run = [ "move-node-to-workspace T" ];
        }
        {
          "if" = {
            app-id = "com.culturedcode.ThingsMac";
          };
          run = [ "move-node-to-workspace T" ];
        }
        {
          "if" = {
            app-id = "dev.zed.Zed";
          };
          run = [ "move-node-to-workspace C" ];
        }
        {
          "if" = {
            app-id = "com.openai.codex";
          };
          run = [ "move-node-to-workspace C" ];
        }
        {
          "if" = {
            app-id = "com.anthropic.claudefordesktop";
          };
          run = [ "move-node-to-workspace C" ];
        }
        {
          "if" = {
            app-id = "ai.opencode.desktop";
          };
          run = [ "move-node-to-workspace C" ];
        }
        {
          "if" = {
            app-id = "org.zotero.zotero";
          };
          run = [ "move-node-to-workspace R" ];
        }
        {
          "if" = {
            app-id = "notion.id";
          };
          run = [ "move-node-to-workspace N" ];
        }
        {
          "if" = {
            app-id = "md.obsidian";
          };
          run = [ "move-node-to-workspace N" ];
        }
        {
          "if" = {
            app-id = "com.figma.Desktop";
          };
          run = [ "move-node-to-workspace F" ];
        }
        {
          "if" = {
            app-id = "com.valvesoftware.steam";
          };
          run = [ "move-node-to-workspace M" ];
        }
        {
          "if" = {
            app-id = "net.battle.app";
          };
          run = [ "move-node-to-workspace M" ];
        }
        {
          "if" = {
            app-id = "com.overwolf.curseforge";
          };
          run = [ "move-node-to-workspace M" ];
        }
        {
          "if" = {
            app-id = "com.blizzard.worldofwarcraft";
          };
          run = [ "move-node-to-workspace G" ];
        }
      ];
    };
  };

  # The user should already exist, but we need to set this up so Nix knows
  # what our home directory is (https://github.com/LnL7/nix-darwin/issues/423).
  users.users.rain = {
    home = "/Users/rain";
    shell = pkgs.zsh;
  };

  # Suppress the macOS 27.3+ System & App Protection Override Live Activity pill
  system.activationScripts.postActivation.text = lib.mkAfter ''
    sudo --user=${config.system.primaryUser} --set-home \
      /usr/bin/defaults write com.apple.liveactivitiesd AppAuthorizationRecords \
      -dict-add com.apple.accessibility.AXVisualSupportAgent -int 0
    sudo --user=${config.system.primaryUser} --set-home \
      /usr/bin/defaults -currentHost write com.apple.accessibility.AXVisualSupportAgent \
      "NSStatusItem VisibleCC Item-0" -bool false
  '';
}
