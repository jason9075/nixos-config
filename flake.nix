{
  description = "Jason Kuan's flake file";

  outputs = inputs@{ self, ... }:
    let
      # Shared settings for all machines
      defaultSettings = {
        timezone = "Asia/Taipei";
        locale = "zh_TW.UTF-8";
        bootMountPath = "/boot";
        grubDevice = "";
        bootMode = "uefi";
      };
      users = {
        clawbot = {
          username = "clawbot";
          name = "Jason Kuan";
          email = "jason9075@gmail.com";
          term = "kitty";
        };
        taipei = {
          username = "jason9075";
          name = "Jason Kuan";
          email = "jason9075@gmail.com";
          term = "kitty";
          editor = "nvim";
          browser = "firefox";
        };
        vbox = {
          username = "vbox";
          name = "Hello VirtualBox";
          email = "vbox@localhost";
        };
        home-msi = {
          username = "kuan";
          name = "Hello Kuan";
          email = "kuan@localhost";
        };
        taoyuan = {
          username = "kuan";
          name = "Kuan";
          email = "kuan@localhost";
          term = "kitty";
          editor = "nvim";
        };
        taoyuan-dad = {
          username = "jason9075";
          name = "Kuan";
          email = "kuan@localhost";
          term = "kitty";
          editor = "nvim";
        };
        sahisi = {
          username = "sahisi";
          name = "上海興";
          email = "sahisi@localhost";
        };
      };
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        config = { allowUnfree = true; };
        overlays = [
          inputs.claude-code.overlays.default
          inputs.opencode-nix.overlays.default
          (final: prev: {
            # Sculta (formerly Forma): pure-Rust headless 3D modeling engine
            # (CLI + MCP server). Upstream ships no flake and isn't in nixpkgs;
            # build only the `sculta` and `sculta-mcp` binaries
            # (server/wasm/cad crates are opt-in).
            sculta = final.rustPlatform.buildRustPackage rec {
              pname = "sculta";
              version = "0.4.7";
              src = final.fetchFromGitHub {
                owner = "wrong-nebula";
                repo = "sculta";
                tag = "v${version}";
                hash = "sha256-Sv9iPdXVYE4Zd2V4Jokvp388y4xrLvawy7nSg+D/LfE=";
              };
              cargoHash = "sha256-sALel87L/uyPORFIxBDBq9iakhQ1xzxLqWj7Igp6mhw=";
              cargoBuildFlags = [ "-p" "sculta-cli" "-p" "sculta-mcp" ];
              cargoTestFlags = cargoBuildFlags;
              meta = {
                description = "Headless 3D polyhedral modeling engine for AI agents";
                homepage = "https://github.com/wrong-nebula/sculta";
                license = final.lib.licenses.gpl3Plus;
                mainProgram = "sculta";
              };
            };

            # k3d3/claude-desktop-linux-flake is unmaintained since 2025-11 and
            # still takes `nodePackages.asar`, which nixpkgs has since removed.
            # Reuse its package files with our pkgs and feed top-level `asar`;
            # the FHS env mirrors upstream's `claude-desktop-with-fhs` so MCP
            # servers launched by the app find node/uv/docker.
            claude-desktop =
              let
                src = inputs.claude-desktop;
                unwrapped = final.callPackage "${src}/pkgs/claude-desktop.nix" {
                  nodePackages = { inherit (final) asar; };
                  patchy-cnb = final.callPackage "${src}/pkgs/patchy-cnb.nix" { };
                };
              in
              final.buildFHSEnv {
                name = "claude-desktop";
                targetPkgs = p: with p; [ docker glibc openssl nodejs uv ];
                runScript = "${unwrapped}/bin/claude-desktop";
                extraInstallCommands = ''
                  mkdir -p $out/share/applications $out/share/icons
                  cp ${unwrapped}/share/applications/claude.desktop $out/share/applications/
                  cp -r ${unwrapped}/share/icons/* $out/share/icons/
                '';
              };

            # nixpkgs builds libreswan without DH group 2 (modp1024), but the
            # legacy Cisco IKEv1 gateway behind the Astra VPN (formerly reached
            # via the removed networkmanager-vpnc) still negotiates it.
            # networkmanager-libreswan picks this up through `final`.
            # The USE_DH2 block itself bit-rotted upstream (5.4.2): it still
            # uses pre-rename field/enum names, so patch them to match modp1536.
            libreswan = prev.libreswan.overrideAttrs (old: {
              makeFlags = (old.makeFlags or [ ]) ++ [ "USE_DH2=true" ];
              postPatch = (old.postPatch or "") + ''
                substituteInPlace lib/libswan/ike_alg_ke.c \
                  --replace-fail '.type = IKE_ALG_KEM,' '.type = &ike_alg_ke,' \
                  --replace-fail 'IKEv2_KEM_MODP1024' 'IKEv2_KE_MODP1024' \
                  --replace-fail '.kem_ops = &ike_alg_ke_modp_nss_ops,' \
                    '.ke_ops = &ike_alg_ke_modp_nss_ops,'
              '';
            });

            # nixpkgs bumped rustdesk 1.4.6 -> 1.4.9 upstream (2026-09), and
            # the Sciter UI's native translate() bridge broke somewhere in
            # that range: buttons render with blank labels while layout/CSS
            # stays intact. Pin back to the last known-good release until
            # nixpkgs/rustdesk sort out the Sciter regression.
            rustdesk = prev.rustdesk.overrideAttrs (old: rec {
              version = "1.4.6";
              src = prev.fetchFromGitHub {
                owner = "rustdesk";
                repo = "rustdesk";
                tag = version;
                fetchSubmodules = true;
                hash = "sha256-2MZOM+SHDrjFhCIHcFB7zABpwC7hNtS0XNFx2FpaqIE=";
              };
              cargoDeps = prev.rustPlatform.fetchCargoVendor {
                inherit src;
                name = "rustdesk-${version}-vendor";
                hash = "sha256-BYVqeuARE+B1AZLH0s5KlYz2/4qTB18LzzgiGBLXRYg=";
              };
            });
          })
        ];
      };
      pkgs-stable = import inputs.nixpkgs-stable {
        system = "x86_64-linux";
        config = { allowUnfree = true; };
      };

      supportedSystems = [ "aarch64-linux" "i686-linux" "x86_64-linux" ];
      forAllSystems = inputs.nixpkgs.lib.genAttrs supportedSystems;
      nixpkgsFor =
        forAllSystems (system: import inputs.nixpkgs { inherit system; });
    in {
      nixosConfigurations = {
        clawbot = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/clawbot/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.clawbot;
          };
        };
        taipei = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/taipei/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.taipei;
          };
        };
        vbox = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/vbox/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.vbox;
          };
        };
        home-msi = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/home-msi/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.home-msi;
          };
        };
        taoyuan = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/taoyuan/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.taoyuan;
          };
        };
        taoyuan-dad = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/taoyuan-dad/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.taoyuan-dad;
          };
        };
        sahisi = inputs.nixpkgs.lib.nixosSystem {
          inherit pkgs;
          modules = [
            ./machines/sahisi/configuration.nix
            inputs.stylix.nixosModules.stylix
          ];
          specialArgs = {
            inherit inputs pkgs-stable;
            systemSettings = defaultSettings;
            userSettings = users.sahisi;
          };
        };
      };
      homeConfigurations = let
        mkHome = machineName: userConf:
          inputs.home-manager-unstable.lib.homeManagerConfiguration {
            inherit pkgs;
            extraSpecialArgs = {
              inherit inputs pkgs pkgs-stable;
              userSettings = userConf;
            };
            modules = [ ./machines/${machineName}/home.nix ];
          };
      in {
        "jason9075@taipei" = mkHome "taipei" users.taipei;
        "vbox@vbox" = mkHome "vbox" users.vbox;
        "kuan@home-msi" = mkHome "home-msi" users.home-msi;
        "kuan@taoyuan" = mkHome "taoyuan" users.taoyuan;
        "jason9075@taoyuan-dad" = mkHome "taoyuan-dad" users.taoyuan-dad;
        "sahisi@sahisi" = mkHome "sahisi" users.sahisi;
        "clawbot@clawbot" = mkHome "clawbot" users.clawbot;
      };
      packages = forAllSystems (system:
        let pkgs = nixpkgsFor.${system};
        in {
          default = self.packages.${system}.install;

          install = pkgs.writeShellApplication {
            name = "install";
            runtimeInputs = with pkgs; [ git vim ];
            text = ''${./install.sh} "$@"'';
          };
        });
      # scratch: iterate on overlay hashes with
      # `nix build .#legacyPackages.x86_64-linux.rustdesk`
      legacyPackages.x86_64-linux = pkgs;
    };

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "nixpkgs/nixos-26.11";

    home-manager-unstable = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager-stable = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };

    hyprland.url = "github:hyprwm/hyprland";
    hyprland-plugins = {
      url = "github:hyprwm/hyprland-plugins";
      inputs.hyprland.follows = "hyprland";
    };
    hyprland-contrib = {
      url = "github:hyprwm/contrib";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hyprshutdown = {
      url = "github:hyprwm/hyprshutdown";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Taipei uses AGS v3 as its status bar. Pin the API because AGS releases
    # have intentionally introduced incompatible configuration changes.
    ags = {
      url = "github:Aylur/ags/v3.1.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };


    fabric = {
      url = "github:danielmiessler/fabric";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix.url = "github:danth/stylix";

    # coding agent
    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opencode-nix = {
      url = "github:jason9075/opencode-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    codex-nix = {
      url = "github:sadjow/codex-cli-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Computer-use MCP server for Hyprland, shared by Claude Code and Codex
    hypr-computer-use-mcp = {
      url = "github:jason9075/hypr-computer-use-mcp";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    # Terminal workspace manager for AI coding agents (not in nixpkgs)
    herdr = {
      url = "github:herdrdev/herdr";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-utils.url = "github:numtide/flake-utils";

    claude-desktop = {
      url = "github:k3d3/claude-desktop-linux-flake";
      inputs.nixpkgs.follows = "nixpkgs-stable";
      inputs.flake-utils.follows = "flake-utils";
    };
  };
}
