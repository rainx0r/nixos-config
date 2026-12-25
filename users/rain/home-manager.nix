{
  config,
  lib,
  pkgs,
  inputs,
  pkgs-unstable,
  currentSystemName,
  ...
}:

let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  isMacbook = currentSystemName != "mac-mini";
in
{
  imports = [
    inputs.hunk.homeManagerModules.default
  ];

  home.stateVersion = "24.11";

  home.packages =
    with pkgs;
    [

      # vcs
      git
      git-crypt
      gh
      ghq
      jujutsu
      lazygit
      lazyjj

      # python
      python3
      pkgs-unstable.uv

      # rust
      rustc
      cargo
      rustfmt

      # js
      nodejs
      pnpm

      # devops
      lazydocker
      terraform

      # misc
      bat
      lsd
      ripgrep
      fastfetch
      rsync
      jq

      # typesetting
      pkgs-unstable.typst

      # llm clis
      pkgs-unstable.codex
      poppler-utils # codex pdf utils
      pkgs-unstable.antigravity-cli
      pkgs-unstable.pi-coding-agent

      # mlops
      clifton
    ]
    ++ (lib.optionals isDarwin [
      cmake
      xcodegen
      pkgs-unstable.obsidian
    ]);

  targets.darwin = lib.mkIf isDarwin {
    linkApps.enable = false;
  };

  home.activation = {
    linkZedIntoApplications = lib.mkIf (isDarwin && isMacbook) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        mkdir -p "$HOME/Applications"
        ln -sfn "${pkgs-unstable.zed-editor}/Applications/Zed.app" "$HOME/Applications/Zed.app"
      ''
    );
    mergeAntigravitySettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      target="$HOME/.gemini/antigravity-cli/settings.json"
      managed="${./antigravity/settings.json}"
      mkdir -p "$(dirname "$target")"
      if [ -f "$target" ] && ${pkgs.jq}/bin/jq empty "$target" 2>/dev/null; then
        tmp="$(mktemp "$(dirname "$target")/settings.json.XXXXXX")"
        ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$target" "$managed" > "$tmp"
        mv "$tmp" "$target"
      else
        cp "$managed" "$target"
        chmod 644 "$target"
      fi
    '';
    syncAntigravityThemes = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      target="$HOME/.gemini/config/plugins/rainx0r-themes"
      managed="${./antigravity/plugins/rainx0r-themes}"
      mkdir -p "$(dirname "$target")"
      rm -rf "$target"
      cp -R "$managed" "$target"
      chmod -R u+w "$target"
    '';
    writeKarabinerConfig = lib.mkIf (isDarwin && isMacbook) (
      lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        target="${config.xdg.configHome}/karabiner/karabiner.json"
        mkdir -p "$(dirname "$target")"
        tmp="$(mktemp "$(dirname "$target")/karabiner.json.XXXXXX")"
        cp "${./karabiner/karabiner.json}" "$tmp"
        chmod 600 "$tmp"
        mv -f "$tmp" "$target"
      ''
    );
  };

  home.sessionVariables = {
    LANG = "en_GB.UTF-8";
    LC_CTYPE = "en_GB.UTF-8";
    LC_ALL = "en_GB.UTF-8";
    EDITOR = "nvim";
    PAGER = "less -FirSwX";
    NIX = if !isDarwin then "1" else "";
    RUST_SRC_PATH = "${pkgs.rust.packages.stable.rustPlatform.rustLibSrc}";
    CLAUDE_CODE_TMUX_TRUECOLOR = "1";
    # Global caches
    TFDS_DATA_DIR = "${config.home.homeDirectory}/Datasets/tfds";
    HF_HOME = "${config.home.homeDirectory}/Datasets/hf";
    JAX_COMPILATION_CACHE_DIR = "${config.home.homeDirectory}/.cache/jax";
  };

  home.sessionPath = [
    "${config.home.homeDirectory}/.local/bin"
  ];

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion = {
      enable = true;
      highlight = "fg=243";
    };
    syntaxHighlighting.enable = true;
    defaultKeymap = "viins";

    antidote = {
      enable = true;
      plugins = [
        "Aloxaf/fzf-tab"
        "romkatv/powerlevel10k"
        "getantidote/use-omz"
        "ohmyzsh/ohmyzsh path:plugins/git"
        "ohmyzsh/ohmyzsh path:plugins/sudo"
        "ohmyzsh/ohmyzsh path:plugins/command-not-found"
        "ohmyzsh/ohmyzsh path:plugins/python"
        "ohmyzsh/ohmyzsh path:plugins/docker"
        "ohmyzsh/ohmyzsh path:plugins/docker-compose"
      ]
      ++ (lib.optionals isDarwin [
        "ohmyzsh/ohmyzsh path:plugins/macos"
        "ohmyzsh/ohmyzsh path:plugins/xcode"
      ]);
    };

    history = {
      save = 5000;
      ignoreAllDups = true;
      saveNoDups = true;
      findNoDups = true;
      append = true;
      share = true;
    };

    shellAliases = {
      ls = "lsd";
      lt = "ls --tree";
      l = "ls -l";
      lla = "ls -la";
      la = "ls -a";
      cat = "bat --paging=never";
    };

    initContent = ''
      bindkey '^p' history-search-backward
      bindkey '^n' history-search-forward
      bindkey '^f' autosuggest-accept
      bindkey '^g' tmux-sessionizer
      bindkey '^e' tmux-worktree-switcher

      # fzf-tab
      zstyle ':fzf-tab:*' fzf-flags $(echo $FZF_DEFAULT_OPTS)
      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
      zstyle ':completion:*' list-colors $LS_COLORS
      zstyle ':completion:*' menu no
      zstyle ':completion:*:git-checkout:*' sort false
      zstyle ':fzf-tab:*' fzf-command ftb-tmux-popup
      zstyle ':fzf-tab:complete:cd:*' fzf-preview 'lsd --color always $realpath'

      # home-manager session vars in every shell including tmux panes
      . "/etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh"

      # Custom
      source ${config.xdg.configHome}/zsh/widgets.zsh
      source ${config.xdg.configHome}/zsh/p10k.zsh
      unset ZSH_AUTOSUGGEST_USE_ASYNC  # Needed to fix p10k x OMZP::git

      # Rex, keep last
      if [[ -n $REX_BIN_DIR ]]; then
        export PATH="$REX_BIN_DIR:$PATH"
      fi
    '';
  };

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    colors = {
      pointer = "2";
      hl = "6";
      "hl+" = "14";
      border = "12";
      label = "3";
      prompt = "4";
      "bg+" = "16";
    };
    defaultOptions = [ "-e" ];
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
    options = [ "--cmd cd" ];
  };

  programs.claude-code = {
    enable = true;
    package = pkgs-unstable.claude-code;
    settings = {
      theme = "custom:rainx0r";
      tui = "fullscreen";
      env = {
        _ZO_DOCTOR = "0";
        # Mods loaded from disk; the desktop app's sessions read this too.
        CLAUDE_CODE_PLUGIN_DIRS = "${./claude/mods/rainx0r-theme}";
      };
      attribution = false;
      extraKnownMarketplaces.rainx0r.source = {
        source = "git";
        url = "https://github.com/rainx0r/rstack.git";
      };
      enabledPlugins."rstack@rainx0r" = true;
      hooks.SessionStart = [
        {
          hooks = [
            {
              type = "command";
              # Session naming off: the project picker names sessions after the project.
              command = "/bin/sh -c 'rex __internal session-start --agent claude --feature-session-naming=false 2>/dev/null || true'";
              timeout = 5;
              statusMessage = "Loading Rex terminal context";
            }
          ];
        }
      ];
    };
  };

  programs.git = {
    enable = true;
    settings = {
      branch.autosetuprebase = "always";
      color.ui = true;
      credential.helper = "store";
      github.user = "rainx0r";
      push.default = "tracking";
      push.recurseSubmodules = "on-demand";
      init.defaultBranch = "main";
      ghq.root = "~/Repositories";
      status.submoduleSummary = true;
      diff.submodule = "log";
      submodule.recurse = true;
      fetch.recurseSubmodules = "on-demand";
      user = {
        name = "rain";
        email = "angel@latent.dev";
      };
      alias = {
        github-clone = "!sh ${config.xdg.configHome}/zsh/git/github-clone.zsh";
        wta = "!sh ${config.xdg.configHome}/zsh/git/worktree-add.zsh";
      };
    };
  };

  programs.jujutsu = {
    enable = true;
    settings = {
      user = {
        name = "rainx0r";
        email = "evan@latent.dev";
      };
    };
  };

  programs.hunk = {
    enable = true;
    enableGitIntegration = true;
    enableJujutsuIntegration = true;
    enableClaudeIntegration = true;
  };

  programs.btop = {
    enable = true;
    settings = {
      color_theme = "rainx0r";
      vim_keys = true;
    };
  };

  programs.tmux = {
    enable = true;
    mouse = true;
    baseIndex = 1;
    aggressiveResize = true;
    escapeTime = 0;
    plugins = with pkgs; [
      tmuxPlugins.vim-tmux-navigator
      tmuxPlugins.sensible
      tmuxPlugins.yank
    ];
    extraConfig = ''
      set-option -g renumber-windows on
      set-option -g repeat-time 1000
      set -g extended-keys on

      set-option -s set-clipboard on
      set -g allow-passthrough on

      bind '"' split-window -v -c "#{pane_current_path}"
      bind % split-window -h -c "#{pane_current_path}"
      bind g run-shell "zsh -c 'source ${config.xdg.configHome}/zsh/widgets.zsh ; tmux-sessionizer'"
      bind e run-shell "cd #{q:pane_current_path} && zsh -c 'source ${config.xdg.configHome}/zsh/widgets.zsh ; tmux-worktree-switcher'"

      # Styling
      set -g status-left '''
      setw -g status-left ""
      setw -g status-left-style fg=green,bg=default
      setw -g status-style fg=green,bg=default
      set -g status-right '''
      setw -g status-right " %H:%M #h "
      setw -g status-right-style fg=green,bg=default
      setw -g window-status-current-format " #{bold}#{window_index}:#{window_name}"
      setw -g window-status-current-style fg=4,bg=default
      setw -g window-status-format " #{window_index}:#{window_name}"
      setw -g window-status-style fg=colour250,bg=default
      set -g pane-border-style fg=colour239,bg=default
      set -g pane-active-border-style fg=colour15,bg=default

      # https://github.com/nix-community/home-manager/issues/5952
      set -gu default-command
      set -g default-shell "$SHELL"
    '';
  };

  xdg.configFile = {
    "fastfetch" = {
      source = ./fastfetch;
      recursive = true;
    };
    "zsh/widgets.zsh".source = if isDarwin then ./zsh/widgets-darwin.zsh else ./zsh/widgets.zsh;
    "zsh/p10k.zsh".source = ./zsh/p10k.zsh;
    "zsh/git" = {
      source = ./zsh/git;
      recursive = true;
    };
    "btop/themes/rainx0r.theme".text = builtins.readFile ./themes/btop;
    "nvim" = {
      source = inputs.nvim-config-rain;
      recursive = true;
    };
    "nixpkgs" = {
      # Needed for nix-shell to use unfree packages
      source = ./nixpkgs;
      recursive = true;
    };
    "uv" = {
      source = ./uv;
      recursive = true;
    };
    "ghostty" = {
      source = ./ghostty;
      recursive = true;
    };
    "hunk/config.toml".source = ./hunk/config.toml;
    "rex" = {
      source = ./rex;
      recursive = true;
    };
  };

  home.file.".codex/themes/rainx0r.tmTheme".source = ./codex/themes/rainx0r.tmTheme;
  home.file.".claude/themes/rainx0r.json".source = ./claude/themes/rainx0r.json;
  home.file.".agents/skills/hunk-review".source =
    "${config.programs.hunk.package}/skills/hunk-review";
  home.file.".agents/skills/hunk-extensions".source =
    "${config.programs.hunk.package}/skills/hunk-extensions";
  home.file.".claude/skills/hunk-extensions".source =
    "${config.programs.hunk.package}/skills/hunk-extensions";
  home.file.".gemini/antigravity-cli/keybindings.json".source = ./antigravity/keybindings.json;
  home.file.".gemini/antigravity-cli/themes/rainx0r.json".source = ./antigravity/themes/rainx0r.json;
  home.file.".gemini/config/GEMINI.md".text =
    builtins.readFile ./antigravity/GEMINI.md
    + lib.optionalString (!isMacbook) ''
      - Put large scratch data (e.g., ML checkpoints, downloaded run artifacts, or experiment outputs) in a descriptive subdirectory under `/Volumes/DAS 3/Scratch/` rather than on the internal SSD.
    '';
  home.file.".codex/AGENTS.md" = lib.mkIf (!isMacbook) {
    text = ''
      - Put large scratch data (e.g., ML checkpoints, downloaded run artifacts, or experiment outputs) in a descriptive subdirectory under `/Volumes/DAS 3/Scratch/` rather than on the internal SSD.
    '';
  };
  home.file.".gemini/antigravity-cli/title.sh" = {
    source = ./antigravity/title.sh;
    executable = true;
  };
  home.file.".sky/config.yaml".source = ./sky/config.yaml;
  # Rex
  home.file.".local/bin/rex" = lib.mkIf isDarwin {
    source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex";
  };

  programs.neovim = {
    enable = true;
    package = pkgs-unstable.neovim-unwrapped;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    withPython3 = false;
    withRuby = false;
    extraPackages = with pkgs-unstable; [
      # lsps
      lua-language-server
      bash-language-server
      stylua
      nixd
      nixfmt
      pyrefly
      ruff
      taplo
      rust-analyzer
      zls
      markdownlint-cli
      clang-tools
      shfmt
      shellcheck
      terraform-ls
      vscode-langservers-extracted
      tinymist
      typstyle

      # deps
      tree-sitter
      nodejs
      gnumake
      gcc
      luarocks # lazy
      packer # terraform
    ];
  };

  programs.zed-editor = {
    enable = isMacbook;
    package = pkgs-unstable.zed-editor;
    extraPackages = with pkgs-unstable; [
      nixd
      nil
      nixfmt
    ];
    installRemoteServer = !isDarwin;
    mutableUserKeymaps = true;
    mutableUserSettings = true;
    mutableUserTasks = true;
    mutableUserDebug = true;
    userSettings = lib.recursiveUpdate (lib.importJSON ./zed/settings.json) {
      lsp.nixd.binary.path = "${pkgs-unstable.nixd}/bin/nixd";
      lsp.nil.binary.path = "${pkgs-unstable.nil}/bin/nil";
    };
    userKeymaps = lib.importJSON ./zed/keymap.json;
    themes = {
      rainx0r = ./zed/themes/rainx0r.json;
    };
    extensions = [
      "html"
      "nix"
      "toml"
    ];
  };

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv = {
      enable = true;
      package = pkgs-unstable.nix-direnv;
    };
  };
}
