{
  pkgs,
  username,
  ...
}: {
  # Enable virtualization services
  virtualisation = {
    libvirtd = {
      enable = true;
      qemu = {
        swtpm.enable = true; 
        package = pkgs.qemu;
      };
      onBoot = "ignore";
      onShutdown = "shutdown";
    };
    spiceUSBRedirection.enable = true;
    docker = {
      enable = true;
    };
  };

  # Required system packages for VM management
  environment.systemPackages = with pkgs; [
    virt-viewer
    virtiofsd
    spice
    spice-gtk
    spice-protocol
    virtio-win
    win-spice
    swtpm
    OVMFFull
  ];

  # Add user to required groups
  users.groups.libvirtd.members = [ "root" username ];
  users.groups.kvm.members = [ "root" username ];

  # Enable dconf - required for saving virt-manager settings
  programs.dconf.enable = true;

  # Enable IOMMU
  # AMD-Vi is on by default; amd_iommu has no "on" value
  boot.kernelParams = [
    "vfio-pci.ids=10de:2786,10de:22bc"  # NVIDIA RTX 4070 GPU and its audio controller
    #"video=efifb:off"  # Disable EFI framebuffer to prevent conflicts
  ];

  boot.kernelModules = [
    "kvm-amd"
  ];

  # Load VFIO related modules
  boot.initrd.kernelModules = [
    "vfio_pci"
    "vfio"
    "vfio_iommu_type1"
  ];

    # Optional: Enable nested virtualization
  boot.extraModprobeConfig = ''
    options kvm_intel nested=1
    options kvm_amd nested=1
  '';
} 
