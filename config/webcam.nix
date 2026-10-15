{ pkgs, ... }:
let
  # This C270's firmware emits a horizontally mirrored stream and the device
  # exposes no V4L2 flip control, so the correction happens in a loopback
  # device that applications consume instead of the raw camera.
  source = "/dev/v4l/by-id/usb-046d_0825_03CF66E0-video-index0";
  sink = "/dev/video10";
  size = "1280x720";
  fps = "30";

  # A single hop, kept attached for the lifetime of the service.
  #
  # Releasing the sink is not an option: exclusive_caps=1 revokes the device's
  # capture capability whenever the loopback has no writer, which kills an
  # in-flight browser stream and leaves the page showing black. Feeding the
  # sink indirectly so the camera could be released while idle costs a second
  # ffmpeg, and the buffering between the two is visible as lag, so the camera
  # is simply held open and its LED stays lit.
  feed = pkgs.writeShellScript "webcam-flip" ''
    exec ${pkgs.ffmpeg}/bin/ffmpeg -hide_banner -loglevel error -nostdin \
      -fflags nobuffer -flags low_delay \
      -f v4l2 -input_format mjpeg -video_size ${size} -framerate ${fps} -i ${source} \
      -vf hflip -pix_fmt yuv420p \
      -f v4l2 ${sink}
  '';
in
{
  # video10 carries the corrected camera; video11 is left free so OBS's own
  # virtual camera still has a device to claim.
  boot.extraModprobeConfig = ''
    options v4l2loopback devices=2 video_nr=10,11 card_label=Webcam,OBS exclusive_caps=1,1 keep_format=1,1
  '';

  # Keep the mirrored raw nodes away from applications so the corrected
  # loopback is the only camera they can open. The service runs as root and is
  # unaffected.
  #
  # Ownership alone is not enough: 70-uaccess.rules tags video4linux devices
  # for uaccess and 73-seat-late.rules then grants the logged-in user an ACL,
  # which overrides the mode. The tag has to be dropped in between, so this
  # ships as a numbered rules file rather than going through extraRules (which
  # lands in 99-local.rules, long after the ACL is applied).
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "hide-raw-webcam-rules";
      destination = "/etc/udev/rules.d/71-hide-raw-webcam.rules";
      text = ''
        SUBSYSTEM=="video4linux", ATTRS{idVendor}=="046d", ATTRS{idProduct}=="0825", TAG-="uaccess", OWNER="root", GROUP="root", MODE="0600"
      '';
    })
  ];

  systemd.services.webcam-flip = {
    description = "Mirror-corrected virtual webcam";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = feed;
      Restart = "always";
      RestartSec = 5;
    };
  };
}
