{ lib, ... }:

{
  services.aerospace.settings.workspace-to-monitor-force-assignment = {
    G = lib.mkBefore [ "^LG ULTRAGEAR$" ];
    D = lib.mkBefore [ "^LG IPS FULLHD$" ];
    M = lib.mkBefore [ "^LG ULTRAGEAR$" ];
  };
}
