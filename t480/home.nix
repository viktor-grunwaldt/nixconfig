{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  username = "vi";
  catppuccinPackages = (import "${inputs.catppuccin}/default.nix" { inherit pkgs; }).packages;
  cursorFlavor = config.catppuccin.cursors.flavor;
  cursorAccent = config.catppuccin.cursors.accent;
  cursorOutput = "${cursorFlavor}${lib.toSentenceCase cursorAccent}";
  inputConf = builtins.readFile ./dotfiles/mpv/input.conf;
  waybarCSS = ./dotfiles/waybar/style.css;
  zathurarc = builtins.readFile ./dotfiles/zathura/zathurarc;
  wallpaper = {
    external = ./assets/cat.svg;
    default = ./assets/aleksey-lopatin-manga-FHD.png;
  };
  fastfetchConf =
    with builtins;
    readFile ./dotfiles/fastfetch/config.jsonc
    # strips end-of-line "//" comments from multiline strings
    |> (split "\/\/[^\"\n]*\n")
    |> (filter isString)
    |> (concatStringsSep "")
    |> fromJSON;
  wrapScript =
    {
      name,
      path,
      deps,
    }:
    (
      let
        src = builtins.readFile path;
        bin = (pkgs.writeScriptBin name src).overrideAttrs (old: {
          buildCommand = "${old.buildCommand}\n patchShebangs $out";
        });
      in
      pkgs.symlinkJoin rec {
        inherit name;
        paths = (lib.singleton bin) ++ deps;
        buildInputs = lib.singleton pkgs.makeWrapper;
        postBuild = "wrapProgram $out/bin/${name} --prefix PATH : $out/bin";
      }
    );
  presentation-mode = wrapScript {
    name = "presentation-mode";
    path = ./assets/presentation-mode.sh;
    deps = [ pkgs.jq ];
  };
  fish-functions =
    with builtins;
    with lib.fileset;
    foldl' (
      acc: path:
      acc
      // {
        "fish/functions/${baseNameOf path}".text = readFile path;
      }
    ) { } (toList (fileFilter (file: file.hasExt "fish") ./dotfiles/fish/functions));
  font-path = "${pkgs.nerd-fonts.hack}/share/fonts/truetype/NerdFonts/Hack/HackNerdFontMono-Regular.ttf";
in
{
  # Home Manager needs a bit of information about you and the paths it should
  # manage.
  home.username = username;
  home.homeDirectory = "/home/${username}";

  # This value determines the Home Manager release that your configuration is
  # compatible with. This helps avoid breakage when a new Home Manager release
  # introduces backwards incompatible changes.
  #
  # You should not change this value, even if you update Home Manager. If you do
  # want to update the value, then make sure to first check the Home Manager
  # release notes.
  home.stateVersion = "24.05"; # Please read the comment before changing.

  # Allow unfree for vscode ( in flake )
  # Allow unfree from commandline
  # nixpkgs.config = {
  #   allowUnfreePredicate = _: true;
  #   allowUnfree = true;
  # };

  # The home.packages option allows you to install Nix packages into your
  # environment.
  home.packages = with pkgs; [
    # # Adds the 'hello' command to your environment. It prints a friendly
    # # "Hello, world!" when run.
    # pkgs.hello

    # required for sway
    wlroots
    wl-clipboard
    # autotiling-rs
    sway-contrib.grimshot
    wl-mirror

    keepassxc
    syncthing
    firefox
    vesktop
    transmission_4-gtk
    thunderbird
    swayimg
    imv
    pwvucontrol
    bluetuith

    tokei
    fd
    ripgrep
    # python313
    unzip
    bashmount
    file
    xarchiver
    jq
    distrobox
    pstree
    fzf

    presentation-mode
    # # It is sometimes useful to fine-tune packages, for example, by applying
    # # overrides. You can do that directly here, just don't forget the
    # # parentheses. Maybe you want to install Nerd Fonts with a limited number of
    # # fonts?
    # (pkgs.nerd-fonts.override { fonts = [ "Hack" ]; })
    #
    # # XXX: Since 2024-11-09 this is no longer the way.The `nerdfonts` package has
    # # been split up into `nerd-fonts.<font>` packages
    # https://github.com/NixOS/nixpkgs/commit/de4dbc58fdeb84694d47d6c3f7b9f04a57cc4231
    #
    # # I'll try to fix it by 1. referencting relevant font package and 2. forcing font
    # # cache rebuild through `fc-cache -rv`
    # # UPDATE: cache rebuild wasn't necessary
    nerd-fonts.hack

    # # You can also create simple shell scripts directly inside your
    # # configuration. For example, this adds a command 'my-hello' to your
    # # environment:
    # (pkgs.writeShellScriptBin "my-hello" ''
    #   echo "Hello, ${config.home.username}!"
    # '')
  ];
  # Home Manager is pretty good at managing dotfiles. The primary way to manage
  # plain files is through 'home.file'.
  home.file = {
    # # Building this configuration will create a copy of 'dotfiles/screenrc' in
    # # the Nix store. Activating the configuration will then make '~/.screenrc' a
    # # symlink to the Nix store copy.
    # ".screenrc".source = dotfiles/screenrc;

    # ".ssh/allowed_signers".text = "* ${builtins.readFile "/home/vi/.ssh/id_ed25519.pub}"}";

    # # You can also set the file content immediately.
    # ".gradle/gradle.properties".text = ''
    #   org.gradle.console=verbose
    #   org.gradle.daemon.idletimeout=3600000
    # '';

    # fancy GHCI (haskell REPL) prompt
    ".ghci".text = ''
      :set prompt "\ESC[1;34m%s\n\ESC[0;35mλ> \ESC[m"
    '';
  };

  home.sessionVariables = {
    # EDITOR = "hx";
    NIXOS_OZONE_WL = "1";
    # speech-dispatcher is disabled; keeps Electron wrappers from spawning it
    NIXOS_SPEECH = "False";
    # "dark mode" for ncurses menus like whiptail (nmtui)
    NEWT_COLORS = "root=,black;window=,black;border=blue,black;title=blue,black;textbox=white,black;button=black,blue;actbutton=white,blue;compactbutton=white,black;listbox=white,black;actlistbox=black,white;sellistbox=black,blue;actsellistbox=black,blue;checkbox=white,black;actcheckbox=black,white";
  };

  # Home Manager can also manage your environment variables through
  # 'home.sessionVariables'. These will be explicitly sourced when using a
  # shell provided by Home Manager. If you don't want to manage your shell
  # through Home Manager then you have to manually source 'hm-session-vars.sh'
  # located at either
  #
  #  ~/.nix-profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  ~/.local/state/nix/profiles/profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  /etc/profiles/per-user/vi/etc/profile.d/hm-session-vars.sh
  #
  fonts.fontconfig.enable = true;

  programs = {
    alacritty = {
      enable = true;
      settings = {
        font = {
          size = 14.0;
          normal.family = "Hack Nerd Font Mono";
          bold.family = "Hack Nerd Font Mono";
          italic.family = "Hack Nerd Font Mono";
          bold_italic.family = "Hack Nerd Font Mono";
        };
        window = {
          dynamic_title = true;
          opacity = 0.95;
          title = "Alacritty";
        };
        keyboard = {
          bindings = [
            {
              key = "Return";
              mods = "Control|Shift";
              action = "SpawnNewInstance";
            }
          ];
        };
      };
    };
    zathura = {
      enable = true;
      extraConfig = zathurarc;
    };
    yazi = {
      enable = true;
      enableFishIntegration = true;
      shellWrapperName = "yy";
    };
    fastfetch = {
      enable = true;
      settings = fastfetchConf;
    };
    tmux = {
      enable = true;
      extraConfig = builtins.readFile ./dotfiles/tmux/tmux.conf;
    };
    eza = {
      enable = true;
    };
    btop = {
      enable = true;
      settings = {
        update_ms = 500;
      };
    };
    bat = {
      enable = true;
      config = {
        plain = true;
      };
    };
    direnv = {
      enable = true;
      nix-direnv.enable = true;
      # enableFishIntegration = true; # enabled by default???
      config = {
        global.warn_timeout = "0";
      };
    };
    mpv = import ./dotfiles/mpv.nix pkgs inputConf;
    helix = import ./dotfiles/helix.nix pkgs;
    vscode = {
      enable = true;
      package = pkgs.vscode.fhs;
    };
    git = {
      enable = true;
      signing.format = null;
      settings = {
        user.name = "Viktor Grunwaldt";
        user.email = "v.gruenwaldt@protonmail.com";
        merge.conflictstyle = "zdiff3";
        pull.ff = "only";
        init.defaultBranch = "main";
      };
    };
    fish = {
      enable = true;
      # interactiveShellInit = ''
      #   set fish_greeting # Disable greeting
      # '';
      functions = {
        fish_greeting = "${pkgs.fortune}/bin/fortune";
        mvn-init = "set name $argv; mvn archetype:generate -DgroupId=pl.wroc.uni.$name -DartifactId=$name -DarchetypeArtifactId=maven-archetype-quickstart -DarchetypeVersion=1.5 -DinteractiveMode=false";
        backup-file = "cp -i $argv $argv.bak";
        rust-docs = ''open "$(rustc --print sysroot)/share/doc/rust/html/index.html"'';
      };
      plugins = [
        # Enable a plugin (here grc for colorized command output) from nixpkgs
        # { name = "grc"; src = pkgs.fishPlugins.grc.src; }
        {
          name = "hydro";
          src = pkgs.fishPlugins.hydro.src;
        }
        {
          name = "autopair";
          src = pkgs.fishPlugins.autopair.src;
        }
        {
          name = "done";
          src = pkgs.fishPlugins.done.src;
        }
        # Manually packaging and enable a plugin
        # {
        #   name = "z";
        #   src = pkgs.fetchFromGitHub {
        #     owner = "jethrokuan";
        #     repo = "z";
        #     rev = "e0e1b9dfdba362f8ab1ae8c1afc7ccf62b89f7eb";
        #     sha256 = "0dbnir6jbwjpjalz14snzd3cgdysgcs3raznsijd6savad3qhijc";
        #   };
        # }
      ];
      shellAbbrs = {
        gs = "git status";
        gcm = "git commit --message";
        gclp = "git clone (wl-paste)";
        gdh = "git diff HEAD";
        gdc = "git diff --cached";
        ga = "git add";
        gaa = "git add --all .";
        gb = "git branch";
        gp = "git push";
        gpu = "git pull";
        gco = "git checkout";
        gl = "git log --pretty=format:\"%Cgreen%h%Creset - %Cblue%an%Creset @ %ar : %s\"";
        gl2 = "git log --pretty='format:%Cgreen%h%Creset %an - %s' --graph";
        glv = "git log --stat";
        tree = "eza --tree";
        du-sort = "du -xhla --max-depth 1 | sort -rh";
        z = "zathura --fork *.pdf";
        ff = "firefox";
        py = "python";
        pytohn = "python";
        switch = "sudo nixos-rebuild --flake /home/vi/.config/nixconfig#default --print-build-logs --verbose switch";
      };
      shellAliases = {
        mv = "mv -i";
      };
    };
    delta = {
      enable = true;
      enableGitIntegration = true;
    };
  };

  services.mako = {
    enable = true;
    settings.default-timeout = 3000;
  };
  programs.swaylock.enable = true;
  services.swayidle =
    let
      lock = "${config.programs.swaylock.package}/bin/swaylock -f";
      swaymsg = "${config.wayland.windowManager.sway.package}/bin/swaymsg";
    in
    {
      enable = true;
      events = {
        before-sleep = lock;
        lock = lock;
      };
      timeouts = [
        {
          timeout = 300;
          command = lock;
        }
        {
          timeout = 600;
          # No single quotes: HM puts each command in a single-quoted ExecStart arg.
          command = ''${swaymsg} "output * power off"'';
          resumeCommand = ''${swaymsg} "output * power on"'';
        }
      ];
    };
  programs.waybar = import ./dotfiles/waybar.nix waybarCSS;

  wayland.windowManager.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    # greetd doesn't load home.sessionVariables, only fish does
    extraSessionCommands = ''
      . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
    '';
    config = rec {
      modifier = "Mod4";
      terminal = "alacritty";
      defaultWorkspace = "workspace number 1";
      fonts = {
        names = [ "Hack" ];
        size = 13.0;
      };
      input = {
        "*" = {
          accel_profile = "flat";
        };
        "type:keyboard" = {
          xkb_layout = "pl,de";
          xkb_options = "grp:win_space_toggle";
        };
        "2:10:TPPS/2_IBM_TrackPoint" = {
          accel_profile = "adaptive";
        };
        "1739:0:Synaptics_TM3276-022" = {
          accel_profile = "adaptive";
        };
      };
      output = {
        DP-1 = {
          bg = "${wallpaper.external} fill";
          position = "-2560,-360";
        };
        eDP-1 = {
          bg = "${wallpaper.default} fill";
          position = "0,0";
        };
      };
      assigns = {
        "workspace 1" = [ { app_id = "firefox"; } ];
        "workspace 4" = [ { app_id = "vesktop"; } ];
        # Main window only; dialogs (browser unlock/access) open on the active workspace.
        "workspace 5" = [
          {
            app_id = "org.keepassxc.KeePassXC";
            title = "^(?!Unlock Database - ).*KeePassXC$";
          }
        ];
      };
      # manually injecting catppuccin config
      # nixfmt: off
      colors = {
        focused = {
          childBorder = "$lavender";
          background = "$base";
          text = "$text";
          indicator = "$rosewater";
          border = "$lavender";
        };
        focusedInactive = {
          childBorder = "$overlay0";
          background = "$base";
          text = "$text";
          indicator = "$rosewater";
          border = "$overlay0";
        };
        unfocused = {
          childBorder = "$overlay0";
          background = "$base";
          text = "$text";
          indicator = "$rosewater";
          border = "$overlay0";
        };
        urgent = {
          childBorder = "$peach";
          background = "$base";
          text = "$peach";
          indicator = "$overlay0";
          border = "$peach";
        };
        placeholder = {
          childBorder = "$overlay0";
          background = "$base";
          text = "$text";
          indicator = "$overlay0";
          border = "$overlay0";
        };
        background = "$base";
      };
      # nixfmt: on
      window.titlebar = false;
      bars = [
        { command = "${pkgs.waybar}/bin/waybar"; }
      ];
      startup = [
        {
          command = "keepassxc";
        }
        # doesn't work
        # { command = "autotiling-rs"; always = true; }
      ];
      keybindings =
        with pkgs;
        lib.mkOptionDefault {
          # audio stuff
          "XF86AudioRaiseVolume" = "exec ${wireplumber}/bin/wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%+";
          "XF86AudioLowerVolume" = "exec ${wireplumber}/bin/wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-";
          "XF86AudioMute" = "exec ${wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
          "XF86AudioMicMute" = "exec ${wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle";
          # brightness stuff
          "XF86MonBrightnessUp" = "exec ${brightnessctl}/bin/brightnessctl set 5%+";
          "XF86MonBrightnessDown" = "exec ${brightnessctl}/bin/brightnessctl set 5%-";
          # other Fn keys
          "XF86Bluetooth" = "exec rfkill toggle bluetooth";
          "XF86Wlan" = "exec rfkill toggle wifi";
          # screenshot stuff
          "Print" = "exec ${sway-contrib.grimshot}/bin/grimshot copy screen";
          "Print+alt" = "exec ${sway-contrib.grimshot}/bin/grimshot save screen";
          "Shift+Print" = "exec ${sway-contrib.grimshot}/bin/grimshot copy area";
          # programs stuff
          "${modifier}+d" = "exec ${tofi}/bin/tofi-drun --font ${font-path} | xargs swaymsg exec --";
          "${modifier}+f" = "exec ${firefox}/bin/firefox";
          "${modifier}+t" = "exec ${thunar}/bin/thunar";
          "${modifier}+Shift+v" = "exec ${vesktop}/bin/vesktop";
          "${modifier}+Shift+f" = "fullscreen";
          # exit stuff
          "${modifier}+Shift+e" = "exec ${wlogout}/bin/wlogout";
        };
    };
  };
  /*
    evaluation warning: vi profile: `gtk.catppuccin.enable` and `gtk.catppuccin.gnomeShellTheme` are deprecated and will be removed in a future release.

                    The upstream port has been archived and support will no longer be provided.
                    Please see https://github.com/catppuccin/gtk/issues/262
  */
  # Theme
  # Selecting a derivation output alone still builds all 64 cursor variants.
  # Restrict the outputs and rasterization to the configured flavor/accent.
  catppuccin.sources.cursors = catppuccinPackages.cursors.overrideAttrs {
    outputs = [
      cursorOutput
      "out"
    ];

    buildPhase = ''
      runHook preBuild

      just build ${lib.escapeShellArg cursorFlavor} ${lib.escapeShellArg cursorAccent}

      runHook postBuild
    '';
  };
  home.pointerCursor.enable = true;
  catppuccin = {
    enable = true;
    autoEnable = false;
    enableReleaseCheck = true;
    flavor = "mocha";
    cursors = {
      accent = "light";
      enable = true;
    };
    alacritty.enable = true;
    bat.enable = true;
    btop.enable = true;
    fish.enable = true;
    helix.enable = true;
    tmux.enable = true;

    sway.enable = true;
    mako.enable = true;
    swaylock.enable = true;
    kvantum.enable = true;
    kvantum.apply = true;
    gtk.icon.enable = false;
  };
  gtk = {
    enable = true;

    theme = {
      name = "catppuccin-mocha-mauve-standard";
      package = pkgs.catppuccin-gtk.override {
        size = "standard";
        accents = [ "mauve" ];
        variant = "mocha";
      };
    };
    iconTheme = {
      name = "Papirus-Dark"; # Or whichever specific name the theme expects
      package = pkgs.catppuccin-papirus-folders.override {
        flavor = "mocha"; # Replace with your flavor
        accent = "mauve"; # Replace with your accent
      };
    };
    gtk3.extraConfig = {
      gtk-application-prefer-dark-theme = true;
    };

    gtk4.theme = null;
    gtk4.extraConfig = {
      gtk-application-prefer-dark-theme = true;
    };

  };
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
    };
  };
  qt = {
    enable = true;
    style = {
      name = "kvantum";
    };
    platformTheme.name = "kvantum";
  };

  xdg.configFile =
    # Copy over my fish functions that aren't managed by Nix
    fish-functions;

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
