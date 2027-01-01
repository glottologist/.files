_:
{
  security = {
    acme = {
      acceptTerms = true;
      defaults.email = "jason@glottologist.co.uk";
      certs."bebop.ts.home.glottologist.co.uk" = {
        dnsProvider = "ionos";
        # Bypass Headscale MagicDNS so lego verifies the public IONOS TXT record.
        dnsResolver = "9.9.9.9:53";
        credentialFiles = {
          IONOS_API_KEY_FILE = "/etc/acme/ionos-api-key";
        };
        group = "users";
      };
    };
    rtkit.enable = true;
    tpm2.enable = true;
    pam.services.omnixy-lock-password = { };
    polkit = {
      enable = true;
      enablePkexecWrapper = true;
      extraConfig = ''
        polkit.addRule(function(action, subject) {
          if ( subject.isInGroup("users") && (
           action.id == "org.freedesktop.login1.reboot" ||
           action.id == "org.freedesktop.login1.reboot-multiple-sessions" ||
           action.id == "org.freedesktop.login1.power-off" ||
           action.id == "org.freedesktop.login1.power-off-multiple-sessions"
          ))
          { return polkit.Result.YES; }
        })
      '';
    };
  };
}
