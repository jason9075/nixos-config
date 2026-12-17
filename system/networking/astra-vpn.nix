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

  # Policy-based IPsec has no tunnel interface to carry an MTU, and ESP-in-UDP
  # leaves ~1350 bytes of path MTU while ICMP frag-needed never makes it back:
  # SSH stalls at KEX_ECDH_REPLY. Clamp the MSS we advertise to office hosts so
  # they never send segments that would not fit (old vpnc profile used MTU 1350).
  networking.firewall.extraCommands = ''
    iptables -t mangle -N astra-mss 2>/dev/null || true
    iptables -t mangle -F astra-mss
    iptables -t mangle -A astra-mss -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1300
    iptables -t mangle -C OUTPUT -d 192.168.0.0/16 -j astra-mss 2>/dev/null \
      || iptables -t mangle -A OUTPUT -d 192.168.0.0/16 -j astra-mss
  '';
  networking.firewall.extraStopCommands = ''
    iptables -t mangle -D OUTPUT -d 192.168.0.0/16 -j astra-mss 2>/dev/null || true
    iptables -t mangle -F astra-mss 2>/dev/null || true
    iptables -t mangle -X astra-mss 2>/dev/null || true
  '';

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
