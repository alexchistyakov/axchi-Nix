{
  lib,
  pkgs,
  config,
  ...
}:
with lib;
let
  cfg = config.local.azure-vpn-client;
  pname = "microsoft-azurevpnclient";
  version = "3.0.0";

  runtimeLibs = with pkgs; [
    atk
    cairo
    curl
    fontconfig
    freetype
    glib
    gtk3
    harfbuzz
    libcap
    libepoxy
    libsecret
    openssl
    pango
    sqlite
    stdenv.cc.cc.lib
    systemd
    zlib
  ];

  package = pkgs.stdenv.mkDerivation {
    inherit pname version;

    # Microsoft retired the Linux client on 2026-08-31 and pulled the binaries
    # from packages.microsoft.com; this is the original 3.0.0 .deb, archived.
    src = pkgs.fetchurl {
      url = "https://web.archive.org/web/20250417050639id_/https://packages.microsoft.com/ubuntu/22.04/prod/pool/main/m/${pname}/${pname}_${version}_amd64.deb";
      hash = "sha256-nl02BDPR03TZoQUbspplED6BynTr6qNRVdHw6fyUV3s=";
    };

    nativeBuildInputs = with pkgs; [
      dpkg
      autoPatchelfHook
      # security.wrappers refuses non-ELF targets
      makeBinaryWrapper
    ];

    buildInputs = runtimeLibs;

    unpackPhase = ''
      dpkg-deb -x $src .
    '';

    installPhase = ''
      mkdir -p $out/bin
      install -d $out/opt/microsoft/${pname}
      cp -r opt/microsoft/${pname}/* $out/opt/microsoft/${pname}/

      patchelf --set-rpath "${makeLibraryPath runtimeLibs}:$out/opt/microsoft/${pname}/lib" \
        $out/opt/microsoft/${pname}/${pname}

      makeWrapper $out/opt/microsoft/${pname}/${pname} $out/bin/azurevpnclient-unprivileged \
        --set GTK_USE_PORTAL 1 \
        --prefix PATH : "${makeBinPath (with pkgs; [ zenity xdg-utils ])}" \
        --prefix LD_LIBRARY_PATH : "$out/opt/microsoft/${pname}/lib"

      install -Dm644 usr/share/icons/${pname}.png $out/share/icons/hicolor/64x64/apps/${pname}.png

      install -Dm644 /dev/stdin $out/share/applications/${pname}.desktop <<EOF
      [Desktop Entry]
      Name=Azure VPN Client
      Exec=azurevpnclient
      Icon=${pname}
      Type=Application
      Categories=Network;
      StartupWMClass=${pname}
      EOF
    '';

    meta = {
      description = "Microsoft Azure VPN Client for Linux";
      license = licenses.unfree;
      platforms = [ "x86_64-linux" ];
    };
  };

  # Registers the profile in the client's Flutter shared_preferences the same
  # way the GUI Import button does. Existing entries are left alone so the
  # cached Entra sign-in survives rebuilds.
  deployProfile = pkgs.writeShellScript "azure-vpn-client-deploy-profile" ''
    set -eu
    PROFILE_SRC="$1"; PROFILE_NAME="$2"; HOME_DIR="$3"; OWNER="$4"
    DATA_DIR="$HOME_DIR/.local/share/${pname}"
    CONFIG_DIR="$HOME_DIR/.config/${pname}"
    PREFS="$DATA_DIR/shared_preferences.json"
    XML="$DATA_DIR/profiles/$PROFILE_NAME"

    xpath() {
      ${pkgs.libxml2}/bin/xmllint --xpath "$1" "$XML" 2>/dev/null || true
    }
    field() {
      xpath "//*[local-name()='$1']/*[local-name()='$2']/text()"
    }

    mkdir -p "$DATA_DIR/profiles" "$CONFIG_DIR/profiles"
    cp -f "$PROFILE_SRC" "$XML"

    name=$(xpath "//*[local-name()='AzVpnProfile']/*[local-name()='name']/text()")
    fqdn=$(xpath "(//*[local-name()='ServerEntry'])[1]/*[local-name()='fqdn']/text()")
    count=$(xpath "count(//*[local-name()='ServerEntry'])")
    if [ "''${count:-1}" -gt 1 ]; then ha=true; else ha=false; fi

    entry="{server_name: $name, fqdn: $fqdn, profile_file_path: $XML, profile_file_name: $PROFILE_NAME,"
    entry+=" server_secret: $(field servervalidation serversecret), auth_type: $(field clientauth type),"
    entry+=" tenant: $(field aad tenant), audience: $(field aad audience), issuer: $(field aad issuer),"
    entry+=" cert_hash: $(field Cert hash), cert_public_data_file_path: , cert_public_data_file_name: ,"
    entry+=" cert_private_key_file_path: , cert_private_key_file_name: , is_highly_available: $ha,"
    entry+=" last_logged_user: , msal_cache: , cert_passphrase: , profile_data: , status: }"

    [ -f "$PREFS" ] || echo '{}' > "$PREFS"
    ${pkgs.jq}/bin/jq --arg entry "$entry" --arg pfn "$PROFILE_NAME" '
      if any(."flutter.profiles"[]?; contains("profile_file_name: " + $pfn + ","))
      then .
      else ."flutter.profiles" = ((."flutter.profiles" // []) + [$entry])
      end' "$PREFS" > "$PREFS.tmp"
    mv "$PREFS.tmp" "$PREFS"

    cp -f "$XML" "$CONFIG_DIR/profiles/$name"
    chown -R "$OWNER:$(id -gn "$OWNER")" "$DATA_DIR" "$CONFIG_DIR"
  '';
in
{
  options.local.azure-vpn-client = {
    enable = mkEnableOption "Microsoft Azure VPN Client (Entra ID point-to-site)";

    profileFile = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = ''
        Absolute path to an azurevpnconfig.xml profile, read at activation time
        so it never lands in the (public) Nix store or repo.
      '';
    };

    profileName = mkOption {
      type = types.str;
      default = "azurevpnconfig.xml";
    };

    profileUsers = mkOption {
      type = types.listOf types.str;
      default = [ ];
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [
      package
      pkgs.zenity
    ];

    services.resolved.enable = true;

    # Creating the tun device needs CAP_NET_ADMIN; the GUI's Import file picker
    # breaks under it, so azurevpnclient-unprivileged is kept for importing.
    security.wrappers.azurevpnclient = {
      source = "${package}/bin/azurevpnclient-unprivileged";
      owner = "root";
      group = "root";
      capabilities = "cap_net_admin+eip";
    };

    security.polkit.enable = true;
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id.indexOf("org.freedesktop.resolve1.") == 0 && subject.isInGroup("wheel")) {
          return polkit.Result.YES;
        }
      });
    '';

    environment.etc."ssl/certs/DigiCert_Global_Root_G2.pem".source =
      pkgs.runCommand "azure-vpn-client-digicert-global-root-g2.pem" { } ''
        sed -n '/-----BEGIN CERTIFICATE-----/,/-----END CERTIFICATE-----/p' \
          ${pkgs.cacert.unbundled}/etc/ssl/certs/DigiCert_Global_Root_G2:*.crt > "$out"
      '';

    system.activationScripts.azure-vpn-client-profile = mkIf (cfg.profileFile != null) {
      deps = [ "users" ];
      text = concatMapStringsSep "\n" (user: ''
        ${deployProfile} "${cfg.profileFile}" "${cfg.profileName}" "${config.users.users.${user}.home}" "${user}"
      '') cfg.profileUsers;
    };
  };
}
