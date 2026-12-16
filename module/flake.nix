{
  description = "Declarative UMU prefixes and launchers for Home Manager";
  outputs = _: { homeManagerModules.default = import ./default.nix; };
}
