{ ... }:
{

  flake.modules.nixos.ssh = {
    services.openssh = {
      enable = true;
      # ed25519 only, also the key agenix decrypts with
      hostKeys = [
        {
          type = "ed25519";
          path = "/etc/ssh/ssh_host_ed25519_key";
        }
      ];
      settings = {
        AuthenticationMethods = "publickey";
        LoginGraceTime = 20;
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AllowGroups = [ "ssh" ];
        LogLevel = "INFO";
      };
    };
  };
}
