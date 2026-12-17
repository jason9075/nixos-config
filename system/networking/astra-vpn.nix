{ pkgs, ... }:

# Astra office VPN: Cisco IKEv1 + XAUTH through NetworkManager + libreswan.
# networkmanager-vpnc was removed from nixpkgs (2026-09). libreswan's NM plugin
# drives the pluto daemon, so services.libreswan must run. The overlay in
# flake.nix rebuilds libreswan with DH2 (modp1024), which this gateway requires.
#
# The NM profile itself is stateful (not managed here). Observed negotiation:
# Aggressive Mode, Phase 1 3des-md5/modp1024, Phase 2 aes128-sha1. The group
# must go out as ID_KEY_ID (`@[VPN]`); plain `VPN` is sent as FQDN and rejected.
# Recreate it with (vpn.data is a single argument; `\,` escapes commas inside a value):
#   nmcli connection add type vpn vpn-type libreswan con-name Astra-IPsec vpn.data "$(printf %s \
#     'ikev2=never, right=officevpn.astra.cloud, leftid=@[VPN], leftxauthusername=<user>, ' \
#     'aggrmode=yes, remote-peer-type=cisco, cisco-unity=yes, ike=3des-md5;modp1024, ' \
#     'esp=aes128-sha1\,3des-md5, pskinputmodes=save, xauthpasswordinputmodes=save')"
#   nmcli connection modify Astra-IPsec +vpn.secrets "pskvalue=..." +vpn.secrets "xauthpassword=..."
{
  networking.networkmanager.plugins = [ pkgs.networkmanager-libreswan ];

  services.libreswan = {
    enable = true;
    # Libreswan 5 drops IKEv1 globally (RFC 9395); the Astra gateway is IKEv1-only.
    # Replaces the module default, whose virtual_private= is obsolete in 5.x.
    configSetup = ''
      protostack=netkey
      ikev1-policy=accept
    '';
  };
}
