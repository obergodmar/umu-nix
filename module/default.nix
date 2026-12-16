{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.programs.umu;
  stringList = types.listOf types.str;
  nameType = types.strMatching "[a-z][a-z0-9_-]*";
  program = types.submodule (
    { name, ... }: {
      options = {
        title = mkOption {
          type = types.str;
          default = name;
        };
        executable = mkOption {
          type = types.addCheck types.str (
            p: p != "" && !(lib.hasPrefix "/" p) && !(builtins.elem ".." (lib.splitString "/" p))
          );
          description = "Unix path relative to the prefix's drive_c.";
        };
        arguments = mkOption {
          type = stringList;
          default = [ ];
        };
        installer = mkOption {
          type = types.nullOr types.package;
          default = null;
          description = "Store derivation containing a single Windows installer executable.";
        };
        installerArguments = mkOption {
          type = stringList;
          default = [ ];
        };
        launchAfterInstall = lib.mkEnableOption "starting the executable after setup completes";
        reinstallOnChange = lib.mkEnableOption "rerunning setup when the pinned installer changes";
        autoStart = lib.mkEnableOption "starting this program with the graphical session";
        categories = mkOption {
          type = stringList;
          default = [ "Game" ];
        };
      };
    }
  );
  prefix = types.submodule {
    options = {
      path = mkOption {
        type = types.strMatching "/.+";
        description = "Persistent, user-writable prefix directory.";
      };
      protonPackage = mkOption {
        type = types.package;
        default = pkgs.proton-ge-bin.steamcompattool;
      };
      gameId = mkOption {
        type = types.str;
        default = "umu-default";
      };
      environment = mkOption {
        type = types.attrsOf types.str;
        default = { };
        description = "Additional non-secret environment variables, e.g. DXVK_HUD.";
      };
      commandPrefix = mkOption {
        type = stringList;
        default = [ ];
        description = "Optional outer command and arguments, e.g. the absolute gamescope executable and its flags ending in --.";
      };
      dpi = mkOption {
        type = types.nullOr (types.either (types.enum [ "auto" ]) (types.ints.between 96 480));
        default = "auto";
        description = "Wine DPI. Auto follows the primary enabled KDE display scale and preserves the current DPI when detection fails. Set null to leave DPI unmanaged.";
      };
      programs = mkOption {
        type = types.attrsOf program;
        default = { };
      };
    };
  };
  entries = lib.concatLists (
    lib.mapAttrsToList (
      _: p: lib.mapAttrsToList (name: app: { inherit name app p; }) p.programs
    ) cfg.prefixes
  );
  build =
    {
      name,
      app,
      p,
    }:
    let
      launcher = pkgs.writeShellApplication {
        inherit name;
        runtimeInputs = [
          pkgs.coreutils
          pkgs.util-linux
          pkgs.umu-launcher
        ]
        ++ lib.optionals (p.dpi == "auto") [
          pkgs.kdePackages.libkscreen
          pkgs.jq
        ];
        runtimeEnv = p.environment // {
          WINEPREFIX = p.path;
          PROTONPATH = toString p.protonPackage;
          GAMEID = p.gameId;
        };
        text = ''
          app_name=${lib.escapeShellArg name}
          executable=${lib.escapeShellArg app.executable}
          installer=${lib.escapeShellArg (if app.installer == null then "" else toString app.installer)}
          dpi=${lib.escapeShellArg (if p.dpi == null then "" else toString p.dpi)}
          launch_after_install=${lib.boolToString app.launchAfterInstall}
          reinstall_on_change=${lib.boolToString app.reinstallOnChange}
          arguments=(${lib.escapeShellArgs app.arguments})
          installer_arguments=(${lib.escapeShellArgs app.installerArguments})
          outer=(${lib.escapeShellArgs p.commandPrefix})
        ''
        + builtins.readFile ./launch.sh;
      };
      exe = lib.getExe' launcher name;
    in
    {
      inherit name launcher;
      desktop = {
        name = app.title;
        exec = exe;
        inherit (app) categories;
      };
      service = {
        Unit = {
          Description = app.title;
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = exe;
          UMask = "0077";
        };
        Install.WantedBy = lib.optional app.autoStart "graphical-session.target";
      };
    };
  launchers = map build entries;
in
{
  options.programs.umu.prefixes = mkOption {
    type = types.attrsOf prefix;
    default = { };
    description = "Named UMU prefixes. Programs in a prefix share its runtime and data.";
  };
  config = {
    home.packages = map (x: x.launcher) launchers;
    xdg.desktopEntries = builtins.listToAttrs (map (x: lib.nameValuePair x.name x.desktop) launchers);
    systemd.user.services = builtins.listToAttrs (
      map (x: lib.nameValuePair x.name x.service) launchers
    );
    assertions = [
      {
        assertion = entries == [ ] || pkgs.stdenv.hostPlatform.system == "x86_64-linux";
        message = "UMU launchers require x86_64-linux.";
      }
      {
        assertion = lib.all (e: nameType.check e.name) entries && lib.allUnique (map (e: e.name) entries);
        message = "UMU program names must be globally unique lowercase command names.";
      }
      {
        assertion = lib.all (
          p:
          lib.all (
            k:
            builtins.match "[A-Za-z_][A-Za-z_0-9]*" k != null
            && !(builtins.elem k [
              "WINEPREFIX"
              "PROTONPATH"
              "GAMEID"
              "PATH"
              "HOME"
            ])
          ) (builtins.attrNames p.environment)
        ) (builtins.attrValues cfg.prefixes);
        message = "UMU environment keys must be valid and must not override prefix, Proton, game ID, PATH or HOME.";
      }
    ];
  };
}
