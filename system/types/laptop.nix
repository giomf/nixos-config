{
  inputs,
  ...
}:
{
  flake.modules.nixos.system-laptop =
    { pkgs, lib, ... }:
    {
      imports = with inputs.self.modules.nixos; [
        system-base

        cosmic
        fonts
        steam
        stylix
        templates
      ];

      # sshd only creates the host key agenix decrypts with, nobody logs in here
      services.openssh.openFirewall = false;

      xdg.portal = {
        config.common.default = "*";
        enable = true;
        wlr.enable = true;
      };

      programs = {
        virt-manager.enable = true;
        wireshark = {
          enable = true;
          dumpcap.enable = true;
          package = pkgs.wireshark;
        };
      };

      virtualisation = {
        docker.enable = true;
        libvirtd.enable = true;
      };

      # Security
      security = {
        # Enable sound
        rtkit.enable = true;
      };

      services = {
        # WORKAROUND(https://github.com/github/copilot-cli/issues/3392): drop once fixed
        envfs.enable = true;
        printing = {
          enable = true;
          drivers = [
            pkgs.brlaser
          ];
        };
        # blueman.enable = true;
        fwupd.enable = true;
        pipewire = {
          enable = true;
          alsa.enable = true;
          alsa.support32Bit = true;
          pulse.enable = true;
        };
        # Not needed for fw13: https://community.frame.work/t/guide-fw13-ryzen-power-management/42988
        # auto-cpufreq.enale = true:
        upower.enable = true;
        # Caches DNS answers, so bursts of identical lookups do not hit the Pi-hole rate limit
        resolved = {
          enable = true;
          # Avahi already answers mDNS, two responders on port 5353 clash
          settings.Resolve.MulticastDNS = false;
        };

        avahi = {
          enable = true;
          nssmdns4 = true;
          openFirewall = true;
        };
      };

      networking = {
        networkmanager.enable = true;
      };

      hardware = {
        printers.ensurePrinters = [
          {
            name = "Brother_HL-2035";
            # HL-2035 reports itself as "HL-2030 series"; check with `lpinfo -v` when plugged in
            deviceUri = "usb://Brother/HL-2030%20series";
            model = "drv:///brlaser.drv/br2030.ppd";
            ppdOptions.PageSize = "A4";
          }
        ];
        bluetooth = {
          enable = true;
          powerOnBoot = lib.mkDefault false;
        };
      };
    };

  flake.modules.homeManager.system-laptop = {
    imports = with inputs.self.modules.homeManager; [
      system-base

      browsers
      cad
      claude-code
      cli-extra
      cosmic
      mitos
      office
      rustel
      social
      terminal
    ];
  };
}
