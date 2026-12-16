{ pkgs, ... }: {
  packages = with pkgs; [
    nixfmt
    shfmt
    shellcheck
    statix
    deadnix
  ];
  scripts.umu-check.exec = ''
    set -eu
    nixfmt --check ./*.nix module/*.nix
    statix check .
    deadnix --fail .
    shfmt -i 2 -d module/launch.sh tests/runtime.sh
    bash tests/runtime.sh
  '';
}
