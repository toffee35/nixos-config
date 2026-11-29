{ lib, ... }:

{
  options.modules.user.name = lib.mkOption {
    type = lib.types.str;
    default = "n";
    description = "Primary user account name";
  };
}
