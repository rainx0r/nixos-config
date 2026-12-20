{ lib, ... }:

{
  services.aerospace.settings.workspace-to-monitor-force-assignment = {
    D = lib.mkBefore [ "^LG IPS FULLHD$" ];
    M = lib.mkBefore [ "^LG ULTRAGEAR$" ];
  };
}
